
------------- MENU STATE ---------------------
    
local MenuLayers = {};
local UIState = {
    deployment = {mode=0,rotation=0};

};
local MoveManager = nil;
local DeploymentOverlay = nil;

function InitUIState()
    UIState.Blue = DefaultPlayer()
    UIState.Red = DefaultPlayer()
    UIState.Black = DefaultPlayer()
end

function DefaultPlayer()
    return {
        active = 'false',
        object_target = nil,
        object_target_guid = '-1',
        menu_layer = "Base",
        selectedCondition = "",
        lockOpen = false,
    }
end

------------- LIFE CICLE EVENTS --------------

function onNumberInput(params)
    local color = params.color;
    local number = params.number;
    if UIState[color] and UIState[color].active then
        -- PlayerPressButtonFlash(color, number)
        PlayerPressButton(color,number) 
    end
end

function onScriptingButtonDown(number, color)
    if UIState[color] and UIState[color].active == 'true' then
        -- PlayerPressButtonFlash(color, number)
        PlayerPressButton(color,number) 
        return true;
    end
end

function onLoad()
    MoveManager = getObjectFromGUID("17aadb");
    DeploymentOverlay = getObjectFromGUID("3550d9");
    
    MoveManager.call("SetMenuManager",{menuManager = self})
    rebuildAssets();
    InitUIState();
    InitMenuLayers();
    MountUI();
    -- One frame later, so every other object (e.g. the strategies told about the
    -- deployment) has finished loading too.
    Wait.frames(ShowDeploymentOnLoad, 1)
end

-- The deployment overlay is shown by default. The overlay object remembers which
-- deployment (its state, 1-4) and rotation it was saved with, so show that one:
-- a fresh mod load shows Corner, and a saved game comes back the way it was.
-- This also puts the right numbers back into UIState, which isn't saved.
function ShowDeploymentOnLoad()
    FindDeploymentOverlay();
    if DeploymentOverlay == nil then print("Menu Manager: deployment overlay not found in this save."); return; end
    local mode = DeploymentOverlay.getStateId()
    if mode < 1 or mode > 4 then mode = 1 end
    -- getRotation gives e.g. 89.99998; round it to the nearest quarter turn (0-3).
    UIState.deployment.rotation = math.floor(DeploymentOverlay.getRotation().y / 90 + 0.5) % 4
    ChangeModeDeployment(mode)
end

-- Append this manager's UI to the Global UI instead of replacing it,
-- so XML defined in Global (e.g. the chess clock) survives.
function MountUI()
    local existing = UI.getXml() or "";
    if string.find(existing, "MenuManager_Root", 1, true) then
        return; -- already mounted (e.g. this object reloaded on its own)
    end
    UI.setXml(existing .. ui());
end

function onUpdate()
    for _, player in ipairs(Player.getPlayers()) do
        if IsPlayerSuscribed(player.color) then
            local hoveredElement = player.getHoverObject();
            local RSS_Class = hoveredElement and hoveredElement.getVar("RSS_Class") or 'no Hover';
            
            if RSS_Class == "Model" or RSS_Class == "Marker" then
                ActiveMenu(player,'true');
            else
                ActiveMenu(player,'false');
            end
        end
    end
end

------------- MENU STATE ACTIONS -------------

function ActiveMenu(player,value)
    if UIState[player.color].lockOpen == false then
        if UIState[player.color].active ~= value or UIState[player.color].object_target ~= player.getHoverObject() then
            -- UI.setAttribute(player.color .. '_Menu','active',value)
            SetMenuLayer(player.color,'Base');
            UIState[player.color].active = value;
            if value == 'true' then Player_AssignTargetObject(player) else Player_CleanTargetObject(player) end
        end
    end
end

function Player_AssignTargetObject(player)
    SetMenuLayer(player.color,"Base")
    UIState[player.color].selectedCondition = "";
    UIState[player.color].object_target = player.getHoverObject();
    UIState[player.color].object_target_guid =  UIState[player.color].object_target.getGUID(); 
end

function Player_CleanTargetObject(player)
    UIState[player.color].object_target = nil;
    UIState[player.color].object_target_guid = '-1';
end

function IsPlayerSuscribed(color)
    return UIState[color] ~= nil;
end

function SelectCondition(color,name)
    if UIState[color].selectedCondition == name then
        ModifySelectedCondition(color,1)
    else
        UIState[color].selectedCondition = name;
    end
end

------------- MODEL COMUNICATION -------------

function ModifySelectedCondition(color,amount)
    if  UIState[color].selectedCondition ~= "" then
        ModifyCondition(color,UIState[color].selectedCondition  , amount);
    end
end


function ModifyCondition(color,name,amount)
    UIState[color].object_target.call("ModifyCondition", {name =name  ,amount = amount});
end


function ModifyHealth(color,amount)
    UIState[color].object_target.call("ModifyHealth", {amount = amount});
end


function ModifyAura(color,amount)
    UIState[color].object_target.call("ModifyAura", {amount = amount});
end

------------- MOVEMENT COMUNICATION ----------

function StartControledMove(color,range)
    SetMenuLayer(color, "Move")
    UIState[color].lockOpen = true;
    MoveManager.call("StartControledMove", {color = color, obj = UIState[color].object_target  });
    if range ~= nil then
        MoveManager.call("SetMoveRange", {color = color, amount = range });
    end
end

function StartFreeMove(color)
    SetMenuLayer(color, "FreeMove")
    UIState[color].lockOpen = true;
    MoveManager.call("StartFreeMove", {color = color, obj = UIState[color].object_target  });
end

function CleanMovement(params)
    local color = params.color;
    SetMenuLayer(color, "Base")
    UIState[color].lockOpen = false;
end


function AbortMove (color)
    SetMenuLayer(color, "Base")
    UIState[color].lockOpen = false;
    MoveManager.call("AbortMove", {color = color, obj = UIState[color].object_target  });
end

function CompleteMove (color)
    SetMenuLayer(color, "Base")
    UIState[color].lockOpen = false;
    MoveManager.call("CompleteMove", {color = color, obj = UIState[color].object_target  });
end

function AddMoveStep (color)
    MoveManager.call("AddMoveStep", {color = color, obj = UIState[color].object_target  });
end

function RemoveMoveStep (color)
    MoveManager.call("RemoveMoveStep", {color = color, obj = UIState[color].object_target  });
end

function ModifyMoveRange(color, amount)
    MoveManager.call("ModifyMoveRange", {color = color, amount = amount });
end


------------- UI FEEDBACK---------------------

function PlayerPressButton(color,number)
    MenuLayers[UIState[color].menu_layer]["_"..number].onSelect(color);
end

-- function PlayerPressButtonFlash(color,number)
--     local buttonId = color .. [[_Option_]] .. number;
--     UI.setAttribute(buttonId,'color',"#995500");
--     Wait.frames(function() PlayerPressButtonFlashEnd(buttonId) end, 4)
-- end

-- function PlayerPressButtonFlashEnd(buttonId)
--     UI.setAttribute(buttonId,'color',"#373737")
-- end


-- function ChangeLayerFlash(color)
--     for i = 0,9,1 do 
--     local buttonId = color .. [[_Option_]] .. i;
--     UI.setAttribute(buttonId,'color',"#cc9900");
--     end
--     Wait.frames(function() ChangeLayerFlashEnd(color) end, 2)
-- end

-- function ChangeLayerFlashEnd(color) 
--     for i = 0,9,1 do 
--         local buttonId = color .. [[_Option_]] .. i;
--         UI.setAttribute(buttonId,'color',"#373737");
--     end

-- end

------------ DEPLOYMENT ----------------------

-- The deployment overlay is shown as an IMAGE on a flat square model.
-- The four images are made by assets/Deployment/make_deployment_overlays.py
-- (red/blue zone 80% + white 6" band 20%, transparent background).
local DEPLOYMENT_IMAGES = {
    [1] = "https://steamusercontent-a.akamaihd.net/ugc/10519191572066359435/D82761DF4C67EDD325640E3AC5CBD19D13837815/", -- Corner
    [2] = "https://steamusercontent-a.akamaihd.net/ugc/10328568181562863203/2B30DFA05E5F578F56777B87D7DB4FA30AB61616/", -- Wedge
    [3] = "https://steamusercontent-a.akamaihd.net/ugc/12483118625305226995/160988430D0D205A8501417066A226B843E44FF1/", -- Standard
    [4] = "https://steamusercontent-a.akamaihd.net/ugc/18113240986690466967/594C259D3D60C6C51F12D272523D070A92724A8C/", -- Flank
}
-- A flat 2 x 2 square (corners at -1..1), image top along +z.
-- This copy is hosted by the Breachside mod; assets/Deployment/Plane.obj is
-- the same shape if you'd rather upload and use your own.
local DEPLOYMENT_PLANE_MESH = "https://steamusercontent-a.akamaihd.net/ugc/1755816788596222432/B98F25BCE5E74E8985D8E448501F7AD53178475E/"
local DEPLOYMENT_IMAGE_NAME = "Deployment Overlay Image" -- how we find it again
-- Height of the image. 0.86 was under the map; Breachside's overlay uses 0.95.
-- If it's still hidden, raise this a little more (e.g. 1.0).
local OVERLAY_HEIGHT = 0.95
local IMAGE_HALF_SIZE = 18    -- plane is 2 wide, so scale 18 = 36" board
-- The images put Red where local z - x > 0. Red/Blue were swapped since, so
-- turn the image half way round (every deployment is symmetric, so turning
-- it 180 degrees just swaps the colours). Set to 0 to swap them back.
local IMAGE_ROTATION_OFFSET = 180
-- Just under 1 so TTS draws the model with transparency (the see-through
-- parts of the image need that). The image itself sets each area's opacity.
local IMAGE_TINT_ALPHA = 0.99
-- Matte surface, so the table's light doesn't glare off it.
-- TTS materials: 0 plastic (shiny), 1 wood, 2 metal, 3 cardboard (matte).
local IMAGE_MATERIAL = 3

local DeploymentImage = nil   -- the image object, once found or spawned
local deploymentImageSpawning = false

function FindDeploymentOverlay()
if DeploymentOverlay == nil then
    for key,guid in pairs {"3550d9" ,"20bee9","a32ed4","b6d707"} do
        DeploymentOverlay = getObjectFromGUID(guid);
        if DeploymentOverlay ~= nil then
            break;
        end
    end
end
end

function StateToDeployment(depState)
if     depState == 1 then return "Corner"
elseif depState == 2 then return "Wedge"
elseif depState == 3 then return "Standard"
elseif depState == 4 then return "Flank"
else   return "????"
end
end
function tellStratsDeployment(mode)
local strats={"bdcaa6","8e625b"}
for index, value in ipairs(strats) do
    local strat = getObjectFromGUID(value)
    if strat ~= nil then strat.call("setDeployment",mode) end
end
end
-- stateId given (Game Setup panel): jump straight to that deployment.
-- stateId nil (top-right screen button): cycle to the next one
-- (Corner -> Wedge -> Standard -> Flank -> hidden -> Corner ...).
function ChangeModeDeployment(stateId)
if stateId == nil then
    UIState.deployment.mode = (UIState.deployment.mode + 1) % 5;
else
    UIState.deployment.mode = stateId;
end
tellStratsDeployment(UIState.deployment.mode)
UpdateBlockOverlay()
ShowDeploymentImage()
ShowDeploymentWalls()
if UIState.deployment.mode ~= 0 then
    print('Deployment set to "' .. StateToDeployment( UIState.deployment.mode) .. '"');
end
end

function RotateDeployment()
UIState.deployment.rotation = (UIState.deployment.rotation +1)%4;
UpdateBlockOverlay()
ShowDeploymentImage()
ShowDeploymentWalls()
end

-- The old overlay made of blocks. It's no longer shown (always kept under the
-- table), but it still follows the deployment and rotation, because strategy
-- scripts such as Informants look it up to read the rotation.
function UpdateBlockOverlay()
    FindDeploymentOverlay();
    if DeploymentOverlay == nil then return end
    DeploymentOverlay.setPosition(Vector(0,-10,0))
    DeploymentOverlay.setRotation(Vector(0, UIState.deployment.rotation * 90,0));
    local mode = UIState.deployment.mode
    -- setState swaps in a different object (new GUID). It returns nil when the
    -- overlay is already in that state, so only replace our reference if we got one.
    if mode ~= 0 and DeploymentOverlay.getStateId() ~= mode then
        local newObj = DeploymentOverlay.setState(mode);
        if newObj ~= nil then
            DeploymentOverlay = newObj
            newObj.setPosition(Vector(0,-10,0))
            newObj.setRotation(Vector(0, UIState.deployment.rotation * 90,0));
        end
    end
end

------------ DEPLOYMENT IMAGE ----------------

-- Find the image object: the one we remember, or else search the table by name
-- (after a reload our remembered reference is gone, but the object was saved).
function FindDeploymentImage()
    -- (In TTS a deleted object compares equal to nil, so this also catches that.)
    if DeploymentImage ~= nil then return DeploymentImage end
    for _, obj in ipairs(getAllObjects()) do
        if obj.getName() == DEPLOYMENT_IMAGE_NAME then
            if DeploymentImage == nil then DeploymentImage = obj else obj.destruct() end
        end
    end
    return DeploymentImage
end

-- Put the image where it belongs, turned with the deployment, and make sure
-- nobody can pick it up or click it (so clicks reach the models underneath).
function PlaceDeploymentImage(img)
    local hidden = UIState.deployment.mode == 0
    img.setLock(true)
    img.interactable = false
    img.setScale(Vector(IMAGE_HALF_SIZE, 1, IMAGE_HALF_SIZE))
    img.setPosition(Vector(0, hidden and -10 or OVERLAY_HEIGHT, 0))
    img.setRotation(Vector(0, UIState.deployment.rotation * 90 + IMAGE_ROTATION_OFFSET, 0))
end

-- Show the image for the current deployment (or hide it for "none").
function ShowDeploymentImage()
    if deploymentImageSpawning then return end  -- the spawn callback calls us again
    local url = DEPLOYMENT_IMAGES[UIState.deployment.mode]
    local img = FindDeploymentImage()

    if img == nil then
        if url ~= nil then SpawnDeploymentImage(url) end
        return
    end
    -- Changing a model's image or material only takes effect after reload(), which
    -- swaps in a fresh copy of the object, so we keep the reference it returns.
    -- (The material check converts overlays saved while it was still plastic.)
    local custom = img.getCustomObject()
    if url ~= nil and (custom.diffuse ~= url or custom.material ~= IMAGE_MATERIAL) then
        img.setCustomObject({ diffuse = url, material = IMAGE_MATERIAL, specular_intensity = 0 })
        img = img.reload()
        DeploymentImage = img
    end
    PlaceDeploymentImage(img)
end

function SpawnDeploymentImage(url)
    deploymentImageSpawning = true
    local obj = spawnObject({
        type = "Custom_Model",
        position = Vector(0, OVERLAY_HEIGHT, 0),
        rotation = Vector(0, UIState.deployment.rotation * 90 + IMAGE_ROTATION_OFFSET, 0),
        scale = Vector(IMAGE_HALF_SIZE, 1, IMAGE_HALF_SIZE),
        sound = false,
        callback_function = function(o)
            deploymentImageSpawning = false
            o.setName(DEPLOYMENT_IMAGE_NAME)
            o.setColorTint(Color(1, 1, 1, IMAGE_TINT_ALPHA))
            DeploymentImage = o
            ShowDeploymentImage() -- in case the deployment changed while spawning
        end,
    })
    -- The model's files have to be given straight after spawnObject.
    obj.setCustomObject({
        mesh = DEPLOYMENT_PLANE_MESH,
        diffuse = url,
        type = 0,          -- generic
        material = IMAGE_MATERIAL,
        specular_intensity = 0, -- no highlights
        cast_shadows = false,
    })
    obj.setLock(true)
end

------------ DEPLOYMENT WALLS ----------------
-- See-through coloured walls standing on the inner edges of each deployment
-- zone, so the zone is still visible when terrain covers the floor image.
-- Each wall is the same flat 2 x 2 square as the image, stood on its edge,
-- with no collider (like the model auras), so models move straight through.

-- Aura rings reach 1.88" above a model's centre, so walls go a bit higher.
local WALL_HEIGHT = 2.2       -- inches above the mat
local WALL_ALPHA = 0.45       -- 0 = invisible, 1 = solid
local WALL_NAME = "Deployment Wall"
-- No-collision model (the same one the aura rings use).
local NULL_COLLIDER = "https://raw.githubusercontent.com/RobMayer/TTSLibrary/master/utility/null_COL.obj"
-- TTS player colours. These name the colour in the IMAGE; the walls are turned
-- with the image, so each wall ends up the same colour as the zone it edges.
local WALL_RED  = {r = 218/255, g = 26/255,  b = 24/255}  -- #DA1A18
local WALL_BLUE = {r = 30/255,  g = 135/255, b = 255/255} -- #1E87FF

local DeploymentWalls = {}    -- walls this script has spawned

-- The inner edges of the RED zone in each image, as lists of corner points
-- (x, z in inches from the board centre, image up = +z). These match the
-- shapes in assets/Deployment/make_deployment_overlays.py. Blue's edges are
-- the same turned 180 degrees. Board edges are left out on purpose.
local function CornerArc()
    local points, steps = {}, 12      -- 12 straight pieces make a smooth curve
    for i = 0, steps do
        local a = math.rad(90 * i / steps)
        table.insert(points, {-18 + 12 * math.cos(a), 18 - 12 * math.sin(a)})
    end
    return points
end
local ZONE_EDGES = {
    [1] = CornerArc(),                                           -- Corner
    [2] = { {-18, 18}, {0, 6}, {18, 18} },                       -- Wedge
    [3] = { {-18, 10}, {18, 10} },                               -- Standard
    [4] = { {0, 18}, {0, 9}, {-9, 9}, {-9, 0}, {-18, 0} },       -- Flank
}

-- Turn a point by `degrees` about the board centre, the way TTS turns an
-- object with that Y rotation (+90 sends +z to +x).
local function TurnPoint(p, degrees)
    local a = math.rad(degrees)
    return p[1] * math.cos(a) + p[2] * math.sin(a), -p[1] * math.sin(a) + p[2] * math.cos(a)
end

function ClearDeploymentWalls()
    for _, wall in ipairs(DeploymentWalls) do
        if wall ~= nil then wall.destruct() end
    end
    DeploymentWalls = {}
    -- Walls saved with the game (from before a reload) are found by name.
    for _, obj in ipairs(getAllObjects()) do
        if obj.getName() == WALL_NAME then obj.destruct() end
    end
end

function ShowDeploymentWalls()
    ClearDeploymentWalls()
    local edges = ZONE_EDGES[UIState.deployment.mode]
    if edges == nil then return end   -- "hidden": no walls
    -- Same turn as the image, so the walls line up with it.
    local turn = UIState.deployment.rotation * 90 + IMAGE_ROTATION_OFFSET
    for _, side in ipairs({ {flip = 1, colour = WALL_RED}, {flip = -1, colour = WALL_BLUE} }) do
        for i = 1, #edges - 1 do
            -- x is negated because TTS (Unity) flips x when it loads an .obj
            -- model, so the image is drawn mirrored left-to-right on the plane.
            local a = {-edges[i][1] * side.flip, edges[i][2] * side.flip}
            local b = {-edges[i + 1][1] * side.flip, edges[i + 1][2] * side.flip}
            local ax, az = TurnPoint(a, turn)
            local bx, bz = TurnPoint(b, turn)
            SpawnWall(ax, az, bx, bz, side.colour)
        end
    end
end

-- One wall from (ax, az) to (bx, bz).
function SpawnWall(ax, az, bx, bz, colour)
    local dx, dz = bx - ax, bz - az
    local length = math.sqrt(dx * dx + dz * dz)
    -- Which way the wall faces: TTS's Y rotation that points the square's
    -- x side along the wall. (Rotation X = 90 stands the square up on edge.)
    local yaw = math.deg(math.atan2(-dz, dx))
    local wall = spawnObject({
        type = "Custom_Model",
        position = Vector((ax + bx) / 2, OVERLAY_HEIGHT + WALL_HEIGHT / 2, (az + bz) / 2),
        rotation = Vector(90, yaw, 0),
        -- The square is 2 x 2, so scale = half the size wanted.
        scale = Vector(length / 2, 1, WALL_HEIGHT / 2),
        sound = false,
        callback_function = function(o)
            o.setName(WALL_NAME)
            o.setLock(true)
            o.interactable = false
            o.setColorTint(Color(colour.r, colour.g, colour.b, WALL_ALPHA))
            disableWallCollider(o)
            Wait.condition(function() disableWallCollider(o) end,
                function() return o == nil or not o.loading_custom end)
        end,
    })
    wall.setCustomObject({
        mesh = DEPLOYMENT_PLANE_MESH,
        collider = NULL_COLLIDER,
        type = 0,
        material = 3,          -- cardboard: matte, no shine (same as auras)
        cast_shadows = false,
    })
    wall.setLock(true)
    table.insert(DeploymentWalls, wall)
end

function disableWallCollider(obj)
    if obj == nil then return end
    local collider = obj.getComponent('BoxCollider') or obj.getComponent('MeshCollider')
    if collider ~= nil then collider.set('enabled', false) end
end

-- For other objects (e.g. the Informants strategy): which deployment is showing and
-- how far it is turned, as whole numbers, without reading the overlay object.
--   mode:     0 hidden, 1 Corner, 2 Wedge, 3 Standard, 4 Flank
--   rotation: quarter turns, 0-3 (0, 90, 180, 270 degrees)
-- Returns a copy, so callers can't change Menu Manager's own state.
function GetDeployment()
    return { mode = UIState.deployment.mode, rotation = UIState.deployment.rotation }
end

------------- UI SETUP -----------------------
local GeneralMenuOptions = {
   -- Rebuild = { action = function() rebuildAssets() end, x=0, y=-1, image= "https://raw.githubusercontent.com/RobMayer/TTSLibrary/master/ui/reload.png" },
    ChangeDeployment = { action = function() ChangeModeDeployment() end, x=0, y =0, image= "https://steamusercontent-a.akamaihd.net/ugc/1755816788596196197/1D640D73C228B945161222D9AAA500E6F59A9F16/" },
    RotateDeployment = { action = function() RotateDeployment() end, x=1, y =0, image= "https://raw.githubusercontent.com/RobMayer/TTSLibrary/master/ui/reload.png" }
}

function CallMenuAction(player,name)
    GeneralMenuOptions[name].action();
end

-- Other pictures the Global screen UI uses, by the name its XML calls them.
-- They have to be listed here: setCustomAssets below replaces the whole list on load.
local EXTRA_UI_IMAGES = {
    -- Behind the Game Setup pop-up's controls (890 x 1600, same shape as the panel).
    -- On the Steam Cloud; the original is assets/Deployment/Titania Set up.jpg.
    GameSetupBackground = "https://steamusercontent-a.akamaihd.net/ugc/13389920125664544087/4B5CB0FF057EEA21353C75595A7801A11C87C3BF/",
}

function rebuildAssets()
    local assets = {};
    for optionName,details in pairs(GeneralMenuOptions) do
        assets[#assets+1]={name=optionName , url = details.image};
    end

    for name, url in pairs(EXTRA_UI_IMAGES) do
        assets[#assets+1] = {name = name, url = url};
    end

    UI.setCustomAssets(assets)
end
------------ Menu Layers ----------------
    function InitMenuLayers()
        MenuLayers = {
            --Base = BaseMenu(),
            Base = QUICKMoveMenu(),
            Move = MoveMenu(), 
            FreeMove = FreeMoveMenu(), 
            ConditionToggle = ConditionToggleMenu(),
            ConditionStack = ConditionStackMenu(),
            Token = TokenMenu(),
            ModelManipulation = ModelManipulationMenu(),
        }

        SetMenuLayer('Red','Base')
        SetMenuLayer('Blue','Base')
        SetMenuLayer('Black','Base')
    end

    function SetMenuLayer(color, LayerName)
        if UIState[color].menu_layer ~= LayerName then
            UIState[color].lockOpen = false;
            UIState[color].menu_layer = LayerName;
            for key,value in pairs(MenuLayers[LayerName]) do
                local buttonId = color .. [[_Option]] .. key;
                local descId = color .. [[_Option]] .. key .. [[_Desc]];
                UI.setAttribute(descId,'text',value.desc)
            end
        end
        --ChangeLayerFlash(color)
    end

    function BaseMenu()
        return {
            _Tittle = {desc='Model Menu'},
            _10 = MenuOption("ACTIVATED",    function(color) ModifyCondition(color,"Activated",0)  end),
            _1 = MenuOption("COND STACK",   function(color) SetMenuLayer(color, "ConditionStack") end),
            _2 = MenuOption("COND TOGGLE",  function(color) SetMenuLayer(color, "ConditionToggle") end),
            _3 = MenuOption("TOKEN",        function(color) SetMenuLayer(color, "Token") end),
            _4 = MenuOption("CONTROLED MOVE", function(color) StartControledMove(color) end),-- SetMenuLayer(color, "Move") end),
            _5 = MenuOption("HEALTH -",     function(color) ModifyHealth(color,-1) end),
            _6 = MenuOption("AURA -",       function(color) ModifyAura(color,-1) end),
            _7 = MenuOption("FREE MOVE",    function(color) StartFreeMove(color) end),
            _8 = MenuOption("HEALTH +",     function(color) ModifyHealth(color,1) end),
            _9 = MenuOption("AURA +",       function(color) ModifyAura(color,1) end),
        }
    end

    function MoveMenu()
        return {
            _Tittle = {desc='Controled Movement'},
            -- _1 = MenuOption("REMOVE WAYPOINT",  function(color) RemoveMoveStep(color) end),
            -- _2 = MenuOption("Push 1¨",          function(color) print("not implemented push1¨") end),
            -- _3 = MenuOption("Push 1/2¨",        function(color) print("not implemented push1/2¨") end),
            
            -- _4 = MenuOption("ADD WAYPOINT",     function(color) AddMoveStep(color) end),
            -- _5 = MenuOption("TOWARDS/AWAY",     function(color) print("Not implemented swap directions") end),
            -- _6 = MenuOption("DEC RANGE",        function(color)  ModifyMoveRange(color,-1) end),
            
            -- _7 = MenuOption("COMPLETE",         function(color) CompleteMove(color) end),
            -- _8 = MenuOption("SEVERE/NORMAL",    function(color) print("Not Implemented add servere cost") end),
            -- _9 = MenuOption("ADD RANGE",        function(color) ModifyMoveRange(color,1) end),
             
            _1 = MenuOption("REMOVE WAYPOINT",  function(color) AbortMove(color) end),
            _2 = MenuOption("Push 1¨",          function(color) AbortMove(color)  end),
            _3 = MenuOption("Push 1/2¨",        function(color) AbortMove(color)  end),
            
            _4 = MenuOption("ADD WAYPOINT",     function(color) AbortMove(color) end),
            _5 = MenuOption("TOWARDS/AWAY",     function(color) AbortMove(color)  end),
            _6 = MenuOption("DEC RANGE",        function(color) AbortMove(color) end),
            
            _7 = MenuOption("COMPLETE",         function(color) AbortMove(color) end),
            _8 = MenuOption("SEVERE/NORMAL",    function(color) AbortMove(color)  end),
            _9 = MenuOption("ADD RANGE",        function(color) AbortMove(color) end),
            
            _10 = MenuOption("CANCEL",  function(color) AbortMove(color) end),
        }
    end

    function QUICKMoveMenu()
        return {
            _Tittle = {desc='Controled Movement'},
            _1 = MenuOption("Move 1¨",  function(color) StartControledMove(color,1) end),
            _2 = MenuOption("Move 2¨",  function(color) StartControledMove(color,2) end),
            _3 = MenuOption("Move 3¨",  function(color) StartControledMove(color,3) end),
            
            _4 = MenuOption("Move 4¨",  function(color) StartControledMove(color,4) end),
            _5 = MenuOption("Move 5¨",  function(color) StartControledMove(color,5) end),
            _6 = MenuOption("Move 6¨",  function(color) StartControledMove(color,6) end),
            
            _7 = MenuOption("Move 7¨",  function(color) StartControledMove(color,7) end),
            _8 = MenuOption("Move 8¨",  function(color) StartControledMove(color,8) end),
            _9 = MenuOption("Move 9¨",  function(color) StartControledMove(color,9) end),
            
            _10 = MenuOption("Free Move",  function(color) StartFreeMove(color) end),
        }
    end

    function FreeMoveMenu()
        return {
            _Tittle = {desc='Free Movement'},
            _1 = MenuOption("COMPLETE", function(color) CompleteMove(color) end),
            _2 = MenuOption(" ",        function(color) print('not implemented') end ),
            _3 = MenuOption(" ",        function(color) print('not implemented') end ),
            
            _4 = MenuOption(" ",        function(color) print('not implemented') end ),
            _5 = MenuOption(" ",        function(color) print('not implemented') end ),
            _6 = MenuOption(" ",        function(color) print('not implemented') end ),
            
            _7 = MenuOption("COMPLETE", function(color) CompleteMove(color) end),
            _8 = MenuOption(" ",        function(color) print('not implemented') end ),
            _9 = MenuOption(" ",        function(color) print('not implemented') end ),
            _10 = MenuOption("CANCEL",  function(color) AbortMove(color) end),
        }
    end

    function ConditionToggleMenu()
        return {
            _Tittle = {desc='Toggleable Conditions'},
            _1 = MenuOption("BACK",function(color) SetMenuLayer(color, "Base") end),
            _2 = MenuOption("FAST/SLOW",function(color) ModifyCondition(color,"Fast",1) end),
            _3 = MenuOption("STUNNED",function(color) ModifyCondition(color,"Stunned",0) end),
            _4 = MenuOption("STAGGERED",function(color) ModifyCondition(color,"Staggered",0) end),
            _5 = MenuOption("ADVERSARY",function(color) ModifyCondition(color,"Adversary",0) end),
            _6 = MenuOption(" ",function(color) print("option6 ") end),
            _7 = MenuOption(" ",function(color) print("option7 ") end),
            _8 = MenuOption(" ",function(color) print("option8 ") end),
            _9 = MenuOption(" ",function(color) print("option9 ") end),
            _10 = MenuOption("CANCEL",function(color) print("option0 ") end),
        }
    end

    function ConditionStackMenu()
        return {
            _Tittle = {desc='Stackable Conditions'},
            _10 = MenuOption("CANCEL",function(color) SetMenuLayer(color, "Base") end),
            _1 = MenuOption("REMOVE",function(color) ModifySelectedCondition(color,-1) end),
            _2 = MenuOption("ADD",function(color) ModifySelectedCondition(color,1) end),
            _3 = MenuOption("CLEAN",function(color) ModifySelectedCondition(color,-100) end),
            _4 = MenuOption("FOCUS",function(color) SelectCondition(color,'Focus') end),
            _5 = MenuOption("SHIELD",function(color) SelectCondition(color,'Shielded') end),
            _6 = MenuOption("BURN",function(color) SelectCondition(color,'Burning') end),
            _7 = MenuOption("POISON",function(color) SelectCondition(color,'Poison') end),
            _8 = MenuOption("INJURED",function(color) SelectCondition(color,'Injured') end),
            _9 = MenuOption("DISTRACTED",function(color) SelectCondition(color,'Distracted') end),
        }
    end

    function TokenMenu()
        return {
            _Tittle = {desc='Tokens'},
            _10 = MenuOption("BACK",function(color) SetMenuLayer(color, "Base") end),
            _1 = MenuOption("POWER TOKEN",function(color) print("option0 ") end),
            _2 = MenuOption("ADD",function(color) print("option2 ") end),
            _3 = MenuOption("REMOVE",function(color) print("option3 ") end),
            _4 = MenuOption("BLOOD TOKEN",function(color) print("option4 ") end),
            _5 = MenuOption("DARK TOKEN",function(color) print("option5 ") end),
            _6 = MenuOption("BALANCE TOKEN",function(color) print("option6 ") end),
            _7 = MenuOption("GREEN TOKEN",function(color) print("option7 ") end),
            _8 = MenuOption("CORRUPTION TOKEN",function(color) print("option8 ") end),
            _9 = MenuOption("GOLD TOKEN",function(color) print("option9 ") end),
        }
    end

    function ModelManipulationMenu()
        return {
            _Tittle = {desc='Model Manipulation'},
            _1 = MenuOption("BACK",function(color) SetMenuLayer(color, "Base") end),
            _2 = MenuOption("ACCEPT",function(color) print("option2 ") end),
            _3 = MenuOption("UNDO",function(color) print("option3 ") end),
            _4 = MenuOption("MOUSE WAYPOINT",function(color) print("option4 ") end),
            _5 = MenuOption("TOWARDS 1¨",function(color) print("option5 ") end),
            _6 = MenuOption("TOWARDS 1/2¨",function(color) print("option6 ") end),
            _7 = MenuOption("AWAY 1¨",function(color) print("option7 ") end),
            _8 = MenuOption("AWAY 1/2¨",function(color) print("option8 ") end),
            _9 = MenuOption(" ",function(color) print("option9 ") end),
            _10 = MenuOption("CANCEL",function(color) print("option0 ") end),
        }
    end

    function MenuOption(desc,exe)
        return {
                onSelect = exe,
                desc = desc, 
        }
    end

---------- GENERAL MENU -------------
    
---------- Menu DOM ----------------

    function ui() 
        return [[
            <Panel id="MenuManager_Root" color="#FFFFFF00" height="100%" width="100%" rectAlignment="LowerRight" childForceExpandWidth="true" raycastTarget="false" >]]..
            GeneralMenu()..
            -- PlayerMenu('Blue')..
            -- PlayerMenu('Red')..
            -- PlayerMenu('Black')..
            [[</Panel>
        ]];
    end

    function GeneralMenu()
        local TextOptions = "";
        for optionName,details in pairs(GeneralMenuOptions) do
            TextOptions = TextOptions .. GeneralMenuOption(optionName,details.x,details.y,details.action);
        end
        return [[<Panel id='General_Menu'  height="40" width="0" rectAlignment="UpperRight"   childForceExpandWidth="false">]]..TextOptions..[[</Panel>]]
    end


    function GeneralMenuOption(name,x,y,fun)
        local id = "MenuOption_" .. name ;
        return [[<Button id="]] .. id ..[[" width="40" height="40" color="#aaaaaaff"  position=']] ..(x* (-45) -25).. [[ ]] .. (y*(-45)-90) .. [[ 0'  onClick="]].. self.getGUID()..[[/CallMenuAction(]] .. name .. [[)" >]] ..
        -- [[<Text  id="OptionText_]]..name ..[["  alignment='UpperRight' fontSize="15" color="#d9ddde" outline='#000000' >]].. name ..[[</Text>]]..
            [[<Image  id="OptionImage_]]..name ..[[" image="]] .. name .. [[" color="#ffffffff" rectAlignment='MiddleCenter' width='35' height='35'/>]]..
        [[</Button>]];
    end

    -- function HUDSingleConditionBody(color,name)
    --     local secondary = Conditions[name].secondary;
    --     local imageName = (secondary == nil and name or (state.conditions[name] > 1 and name or secondary));
    --     return [[
    --         <Image id="]]..color ..[[_ConditionImage_]]..name ..[[" image="]] .. imageName .. [[" color="]] .. Conditions[imageName].color .. (state.conditions[name] > 0  and 'ff' or '22') .. [[" rectAlignment='LowerLeft' width='30' height='30'/>
    --         <Text  id="]]..color ..[[_ConditionText_]]..name ..[[" active=']] .. (Conditions[name].stacks and state.conditions[name] > 0 and 'true' or 'false')  ..[['  fontSize='22' text=']] .. state.conditions[name] .. [[' color='#ffffff' fontStyle='Bold'  rectAlignment='LowerLeft' outline='#000000' outlineSize='1 1' />
    --     ]]
    -- end



    function PlayerMenu(color)
        return [[
            <VerticalLayout id=']]..color..[[_Menu' active='false' visibility=']]..color..[[' height="160" width="0" rectAlignment="LowerRight"  childForceExpandWidth="false">
                <Text id=']] .. color .. [[_Option_Tittle_Desc' alignment='UpperRight' fontSize="25" color="#d9ddde" outline='#000000'   >   Model Menu</Text>
            ]]..MenuButtons(color)..[[
        </VerticalLayout>
        ]]
    end

    function BaseButton(color,number,x,y,width)
        return  [[<Panel id=']] .. color .. [[_Option_]]..number..[[' height="80" width="]]..(80 * width)..[["  alignment='LowerLeft'  position=']] ..(x* 82 - 270 + (40 * width)).. [[ ]] .. (30 + y*(82)) .. [[ 0'  color="#373737" padding='4 4 4 4' >
                    <Text id=']] .. color .. [[_Option_]]..number..[[_Desc' alignment='UpperLeft' fontSize="11" color="#d9ddde"   >  ]].. MenuLayers.Base["_"..number].desc ..[[</Text>
                    <Text alignment='UpperRight' fontSize="14" color="#d9ddde" >]]..number..[[</Text>
                </Panel>]];
    end


    function MenuButtons(color)
        return [[
            <Panel id=']] .. color .. [[_Menu_Layer' active='true' height="80" width="0" position='0 0 0' rectAlignment="LowerRight"  childForceExpandWidth="true">]]..
                BaseButton(color,10,0,0,2) ..
                BaseButton(color,1,0,1,1) ..
                BaseButton(color,2,1,1,1) ..
                BaseButton(color,3,2,1,1) ..
                BaseButton(color,4,0,2,1) ..
                BaseButton(color,5,1,2,1) ..
                BaseButton(color,6,2,2,1) ..
                BaseButton(color,7,0,3,1) ..
                BaseButton(color,8,1,3,1) ..
                BaseButton(color,9,2,3,1) ..
            [[</Panel>
        ]]
    end
