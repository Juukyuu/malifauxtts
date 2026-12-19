

local mini = nil
local faction;
local baseScale;
local cardFrontImage;
local cardBackImage;
local health;
local imageScale;
local modelImage;
-- Optional 3D sculpt that replaces the flat figurine. nil = use modelImage as before.
-- { mesh="url", diffuse="url", scale=1, rotY=0, offsetY=0.16 }
local modelSculpt;
-- Every sculpt uses this collider. A collider link on the card is ignored.
local SCULPT_COLLIDER = "https://steamusercontent-a.akamaihd.net/ugc/922542758751649800/E140136A8F24712A0CE7E63CF05809EE5140A8B7/"
-- Behavior type given to spawned models (TTS custom model types: 0 = Generic, 1 = Figurine).
local MODEL_BEHAVIOR_FIGURINE = 1
local name;
local characteristics;
local crewCard;
local playerColor='green';
local factionColor= Color(.70,0.19,.17);
local cloneTo ={ 11.388285, 0.96, -12.243199 }

local prototypes = {
    base = '000000',
}
function destruct()
    if mini ~= nil then
mini.destruct()    
    end
end
function getCharacteristics()
    return characteristics
end
function getCrewCard()
    return crewCard
end
function rt_createModel(params)
    local faction = params.faction;
    local color = Color(params.r,params.g,params.b);
    local isReference = params.isReference;
    factionColor = color;
    if isReference ~= true then
        createModel(self.getPosition(),color);
    end
end

function ui_createModel()
    createModel(self.getPosition())
end

function hello_world()
    log("Hello World")
end
function createStatCard(params)
    health = params["health"]
    imageScale = params["imageScale"]
    modelImage = params["modelImage"]
    modelSculpt = params["modelSculpt"]
    name = params["name"]
    playerColor =params["playerColor"]
    faction = params["faction"]
    cardFrontImage = params["cardFrontImage"]
    cardBackImage = params["cardBackImage"]
    baseScale = params["baseScale"]
    characteristics=params["characteristics"]
    crewCard=params["crewCard"]
    factionColor=factionColorLookup(faction)
    --createModel(self.getPosition());
    rebuildUI()
    self.setName(name)
    self.script_state=onSave()
    self.reload()
end
function createCrewCard(params)
    name = params["name"]
    playerColor =params["playerColor"]
    faction = params["faction"]
    cardFrontImage = params["cardFrontImage"]
    cardBackImage = params["cardBackImage"]
    factionColor=factionColorLookup(faction)
    rebuildUI()
    self.setName(name)
    self.onSave()
    self.reload()
end
-- Same colours as the Factions table in baseMod/CrewFetcher.lua (keep them in sync).
local FACTION_COLORS = {
    ["Guild"]              = {191, 26, 33},
    ["Arcanist"]           = {0, 90, 154},
    ["Arcanists"]          = {0, 90, 154},
    ["Resurrectionist"]    = {37, 136, 69},
    ["Resurrectionists"]   = {37, 136, 69},
    ["Neverborn"]          = {95, 53, 129},
    ["Ten Thunders"]       = {208, 95, 36},
    ["Outcast"]            = {181, 143, 18},
    ["Outcasts"]           = {181, 143, 18},
    ["Explorer's Society"] = {0, 114, 111},
    ["Explorers Society"]  = {0, 114, 111},
    ["Bayou"]              = {145, 93, 35},
}

function factionColorLookup(faction)
    local rgb = FACTION_COLORS[faction]
    if rgb == nil then
        print("Statcard '" .. tostring(name) .. "': unknown faction '" .. tostring(faction) .. "', using default base colour")
        return Color(.70,0.19,.17)
    end
    return Color(rgb[1]/255, rgb[2]/255, rgb[3]/255)
end

function createModel(position)
    local pos = position:add(Vector(0,2,0))

    objectData =  self.getData()

    modelPrototype = getObjectFromGUID(prototypes.base)
    local rot = self.getRotation()
    -- Spawn a copy of the prototype with its Behavior set to Figurine.
    -- (clone() would copy the prototype's Generic type, and a type can't be
    -- changed on an object that already exists.)
    local data = modelPrototype.getData()
    data.GUID = nil  -- let TTS give the new model its own GUID
    if data.CustomMesh ~= nil then
        data.CustomMesh.TypeIndex = MODEL_BEHAVIOR_FIGURINE
    end
    model = spawnObjectData({data = data, position = pos, rotation = rot})

    model.setScale({x=baseScale, y=1, z=baseScale})
    attachments = model.getAttachments()
    if hasSculpt() then
        -- Throw away the prototype's flat figurine and attach the 3D sculpt instead.
        for key,value in pairs(attachments) do
            model.removeAttachment(0).destruct()
        end
        attachSculpt(model)
    else
        for key,value in pairs(attachments) do
            modelElement = model.removeAttachment(0)
            modelElement.setCustomObject({
                image = modelImage,
                image_secondary = modelImage,
                image_scalar = imageScale
            })
            modelElement.setScale(Vector(0.40 * baseScale, 0.40 * baseScale, 0.2 ));
            model.addAttachment(modelElement)
        end
    end
    model.setDescription(objectData.Description)
    model.setName(name)
    model.script_state = "{\"originalData\":{\"base\":{\"color\":{\"a\":1,\"b\":".. factionColor.b ..",\"g\":".. factionColor.g ..",\"r\":".. factionColor.r .."},\"size\":".. baseScale * 25 .."},\"health\":{\"current\":" ..health ..",\"max\":" ..health .."},\"imageScale\":" .. imageScale  .."}}";



    mini = model
    -- end
end

-- True when this card has a usable 3D sculpt (at least a mesh URL).
function hasSculpt()
    return type(modelSculpt) == "table"
        and type(modelSculpt.mesh) == "string"
        and modelSculpt.mesh ~= ""
end

-- Spawns the sculpt as a Custom_Model and attaches it to the model's base.
-- The mesh downloads asynchronously, so the attach happens in the spawn callback.
-- By then the base may have dropped onto the table, so the sculpt is re-placed
-- on the base's current position just before attaching.
function attachSculpt(model)
    local s = modelSculpt
    local scale   = tonumber(s.scale) or 1
    local rotY    = tonumber(s.rotY) or 0
    local offsetY = tonumber(s.offsetY) or 0.16

    local sculpt = spawnObject({
        type = "Custom_Model",
        position = model.getPosition(),
        rotation = model.getRotation(),
        scale = {scale, scale, scale},
        sound = false,
        callback_function = function(obj)
            -- The base may have been deleted while the mesh was downloading.
            -- (In TTS a destroyed object compares equal to nil.)
            if model == nil then
                obj.destruct()
                return
            end
            obj.setPosition(model.positionToWorld({0, offsetY, 0}))
            obj.setRotation(model.getRotation() + Vector(0, rotY, 0))
            obj.setLock(true)
            model.addAttachment(obj)
        end,
    })
    sculpt.setCustomObject({
        mesh     = s.mesh,
        diffuse  = s.diffuse or "",
        collider = SCULPT_COLLIDER,
        convex   = true,
        type     = 1,  -- 1 = Figurine (same as the hand-made sculpt e7ef07)
        material = 3,  -- 3 = Cardboard (same as e7ef07)
    })
end

function ui_pingmini(player)
    if (mini ~= nil) then
        if (player.pingTable ~= nil) then
            player.pingTable(mini.getPosition())
        end
    end
end

function rebuildAssets()
    local root = 'https://raw.githubusercontent.com/RobMayer/TTSLibrary/master/ui/';
    local assets = {
        {name='ui_power', url=root..'power.png'},
        {name='ui_gear', url=root..'gear.png'},
        {name='ui_close', url=root..'close.png'},
        {name='ui_plus', url=root..'plus.png'},
        {name='ui_minus', url=root..'minus.png'},
        {name='ui_reload', url=root..'reload.png'},
        {name='ui_location', url=root..'location.png'},
        {name='ui_bars_new', url=root..'bars_new.png'},
        {name='ui_arrow_u', url=root..'arrow_u.png'},
        {name='ui_arrow_d', url=root..'arrow_d.png'},
        {name='ui_arrow_l', url=root..'arrow_l.png'},
        {name='ui_arrow_r', url=root..'arrow_r.png'},
    }

    assetBuffer = {}
    local bufLen = 0
    for idx,guid in pairs(mapI2G) do
        local mini = getObjectFromGUID(guid)
        if (mini ~= nil) then
            for i,marker in pairs(mini.call('getMarkers', {})) do
                if (assetBuffer[marker.url] == nil) then
                    bufLen = bufLen + 1
                    assetBuffer[marker.url] = self.guid..'_mk_'..bufLen
                    table.insert(assets, {name=self.guid..'_mk_'..bufLen, url=marker.url})
                end
            end
        end
    end
    self.UI.setCustomAssets(assets)
end

function rebuildUI()
    self.setCustomObject({
        image = cardFrontImage,
        image_secondary = cardBackImage,
    });

    local ui = {
        {tag='Defaults', children={
            {tag='Text', attributes={color='#cccccc', fontSize='18', alignment='MiddleLeft'}},
            {tag='InputField', attributes={fontSize='24', preferredHeight='40'}},
            {tag='ToggleButton', attributes={fontSize='18', preferredHeight='40', colors='#ffcc33|#ffffff|#808080|#606060', selectedBackgroundColor='#dddddd', deselectedBackgroundColor='#999999'}},
            {tag='Button', attributes={fontSize='12',textColor='#111111', preferredHeight='40', colors='#dddddd|#ffffff|#808080|#f6f6f6'}},
            {tag='Toggle', attributes={textColor='#cccccc'}},
        }},
        
        {tag='button', attributes={onClick='ui_pingmini', image='ui_location',  colors='#ccccccff|#ffffffff|#404040ff|#808080ff', width='20', height='20', position='-40 -110 -5', rotation='0 0 180' }},
        {tag='button', attributes={onClick='ui_createModel',text='Spawn Model',  colors='#ccccccff|#ffffffff|#404040ff|#808080ff', width='120', height='20', position='0 110 -5', rotation='0 0 180' }} 
    }
    
    self.UI.setXmlTable(ui)
    
end

function onSave()
    miniguid = ''
    if mini ~= nil then
        miniguid = mini.getGUID()
    end
    local save = {
        mini = miniguid,
        baseScale = baseScale,
        health = health,
        imageScale = imageScale,
        modelImage = modelImage,
        modelSculpt = modelSculpt,
        name = name,
        playerColor = playerColor, 
        faction = faction,
        cardFrontImage = cardFrontImage,
        cardBackImage = cardBackImage,
        characteristics=characteristics,
        crewCard=crewCard,
    }
    return JSON.encode(save)
end


function onLoad(save)
    local data = JSON.decode(save)
    mini = getObjectFromGUID(data.mini)
    baseScale = data.baseScale;
    health = data.health;
    imageScale = data.imageScale;
    modelImage = data.modelImage;
    modelSculpt = data.modelSculpt;
    characteristics=data.characteristics;
    crewCard=data.crewCard;
    --cardFrontImage = data.cardFrontImage;
    --cardBackImage =data.cardBackImage;
    name = data.name;
    faction = data.faction or 'Arcanist';
    playerColor = data.playerColor or 'Blue';
    -- factionColor is not saved, so rebuild it from the faction after every load/reload.
    -- Without this, "Spawn Model" used the default red for every faction.
    factionColor = factionColorLookup(faction);

    rebuildUI()
end