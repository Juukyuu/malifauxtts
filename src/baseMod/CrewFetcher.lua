referenceCardsContainerGUID = "d348bb"
upgradeContainerGUID = "f5da9d"
controllerGUID = "e894f6"
missingNoContainerGUID = "db7b30"

referenceCardsContainerObject = nil
upgradeContainerObject = nil
missingNoContainerObject = nil
playerColor = ''
local workInProgress = false;

basePositionBlue = {x= -22, y=1.5,z=14}
basePositionRed = {x= 22, y=1.5,z=-14}

-- Both "Paste Your Crew" notecards run this script; each one tracks its own crew.
local CREW_FETCHER_GUIDS = {"c8fe52", "9c53d9"}
local DELETE_BUTTON_INDEX = 1 -- buttons count from 0: Retrieve is 0, Delete is 1
local DELETE_CONFIRM_SECONDS = 5
local SOULSTONE_NAME = "SOULSTONE TOKEN" -- the supply bags are "SOULSTONE TOKENS", so they don't match
local BOARD_HALF_SIZE = 18 -- the board reaches this far from the centre in x and z

-- Where a crew's soulstones, tokens and markers are laid out: beside the board, in front of
-- the scoreboard. x is for Red, Blue gets the mirror image (-x). Each row runs outwards.
local TOKEN_BAG_GUID = "3ea749"
local MARKER_BAG_GUID = "7abb2f"
local TOKEN_ROW = {x = 5, z = 20.2, spacing = 1.75}  -- slot 0 is the soulstones
local MARKER_ROW = {x = 5, z = 22.8, spacing = 2.2}  -- markers are bigger

-- What this notecard fetched. Saved with the game, so Delete Crew still works after a load.
local crew = {
    spawned = {},    -- list of {guid = "...", hasModel = true/false}
    modelNames = {}, -- modelNames["Alp"] = true
    color = "",      -- whose side the crew was fetched to
}
local deleteArmed = false

local prototypes = {
    base = '3ce58e',
}
local Factions = {};
Factions["Guild"] = Color(191/255, 26/255, 33/255);
Factions["Arcanists"] = Color(0/255, 90/255, 154/255);
Factions["Arcanist"] = Color(0/255, 90/255, 154/255);
Factions["Resurrectionists"] = Color(37/255, 136/255, 69/255);
Factions["Resurrectionist"] = Color(37/255, 136/255, 69/255);
Factions["Neverborn"] = Color(95/255, 53/255, 129/255);
Factions["Ten Thunders"] = Color(208/255, 95/255, 36/255);
Factions["Outcasts"] = Color(181/255, 143/255, 18/255);
Factions["Explorer's Society"] = Color(0/255, 114/255, 111/255);
Factions["Explorers Society"] = Color(0/255, 114/255, 111/255);
Factions["Bayou"] = Color(145/255, 93/255, 35/255);

local BLANK_BOARD_STATE = 1
local FACTION_BOARD_OTHER_STATES = 8 -- blank + 8 factions, not counting the one showing
local factionsBoardState = {}
factionsBoardState["Guild"] = 2;
factionsBoardState["Arcanists"] = 3;
factionsBoardState["Arcanist"] = 3;
factionsBoardState["Resurrectionist"] = 4;
factionsBoardState["Resurrectionists"] = 4;
factionsBoardState["Neverborn"] = 5;
factionsBoardState["Ten Thunders"] = 6;
factionsBoardState["Outcasts"] = 7;
factionsBoardState["Explorer's Society"] = 8;
factionsBoardState["Explorers Society"] = 8;
factionsBoardState["Bayou"] = 9;

function onload(saved_data)
    if saved_data ~= nil and saved_data ~= "" then
        local data = JSON.decode(saved_data)
        if data ~= nil and data.crew ~= nil then
            crew = data.crew
        end
    end
    createAll()
end

function onSave()
    return JSON.encode({crew = crew})
end

function updateSave()
end

function createAll()
    s_color = {0.5, 0.5, 0.5, 95}
    f_color = Color.fromHex("#000000")
    self.createButton({
      label="Retrieve Crew",
      click_function="retrieve_crew_ui",
      tooltip=ttText,
      function_owner=self,
      position={-0.315,1,0.6}, -- right edge in line with the notecard
      height=100,
      width=300,
      
      scale={x=-0.6, y=1, z=-0.6},
      font_size=30,
      font_color=f_color,
      color= Color.fromHex("28BC2D")
      })
    self.createButton({
      label="Delete Crew",
      click_function="delete_crew_ui",
      tooltip="Removes the crew this card retrieved (click twice)",
      function_owner=self,
      position={0.315,1,0.6}, -- left edge in line with the notecard
      height=100,
      width=300,
      scale={x=-0.6, y=1, z=-0.6},
      font_size=30,
      font_color=f_color,
      color= Color.fromHex("D9534F")
      })
end

function removeAll()
    self.clearButtons()
end

function reloadAll()
    removeAll()
    createAll()
    updateSave()
end

function retrieve_crew_ui(_obj, _color, alt_click)
    if workInProgress == false then
        workInProgress = true;
        Wait.time( function() workInProgress =false;end,10);
        if _color ~= 'Red' and _color ~= 'Blue' then
            broadcastToAll("Please Select Color first, only Blue and Red are Valid");
        else
            playerColor = _color
            retrieve_crew()
        
        end
    else
        GetPlayerFromColor(playerColor).broadcast("Retrieving previous crew; wait 10 seconds",Color[_color])
    end
end

-- First click arms the button, a second click within a few seconds deletes.
function delete_crew_ui(_obj, _color, alt_click)
    if _color ~= 'Red' and _color ~= 'Blue' then
        broadcastToAll("Please Select Color first, only Blue and Red are Valid")
        return
    end
    if workInProgress then
        broadcastToColor("Still retrieving the crew; wait 10 seconds", _color, Color[_color])
        return
    end
    if not deleteArmed then
        setDeleteArmed(true)
        Wait.time(function() setDeleteArmed(false) end, DELETE_CONFIRM_SECONDS)
        return
    end
    setDeleteArmed(false)
    local crewColor = crew.color -- deleteCrew clears it
    local removed = deleteCrew()
    setBoardState(crewColor, BLANK_BOARD_STATE)
    broadcastToColor("Crew deleted (" .. removed .. " objects)", _color, Color[_color])
end

function setDeleteArmed(armed)
    deleteArmed = armed
    self.editButton({
        index = DELETE_BUTTON_INDEX,
        label = armed and "Click to confirm" or "Delete Crew",
    })
end

-- Remember a fetched object by GUID. Object references go stale after reload(), GUIDs don't.
function trackObject(object, hasModel)
    table.insert(crew.spawned, {guid = object.getGUID(), hasModel = hasModel})
end

-- Position of a slot in TOKEN_ROW or MARKER_ROW, on the side of whoever fetched the crew
function getRowPosition(row, slot)
    local side = crew.color == "Red" and 1 or -1
    return Vector(side * (row.x + slot * row.spacing), 1, row.z)
end

-- If this is a crew card, lay out the tokens and markers it lists.
-- (The cards have their own "fetched" function for this, but it uses the old positions
--  and is copied into every card in the upgrades bag.)
function spawnCrewCardTokens(card)
    local state = card.script_state
    if state == nil or state == "" then return end
    local config = JSON.decode(state)
    if config == nil or config["type"] ~= "crewCard" then return end
    if config.tokens ~= nil and config.tokens ~= "" then
        spawnRow(TOKEN_BAG_GUID, "Adaptable,Focused,Shielded," .. config.tokens, TOKEN_ROW, 1)
    end
    if config.markers ~= nil and config.markers ~= "" then
        spawnRow(MARKER_BAG_GUID, "Remains," .. config.markers, MARKER_ROW, 0)
    end
end

-- Takes each name in a comma separated list out of the bag and places them in a row
function spawnRow(bagGUID, nameList, row, firstSlot)
    local bag = getObjectFromGUID(bagGUID)
    local slot = firstSlot
    local done = {} -- some cards list Adaptable again
    for rawName in string.gmatch(nameList, "([^,]+)") do
        local name = normalizeName(rawName:match("^%s*(.-)%s*$"))
        if not done[name] then
            done[name] = true
            if takeFromBag(bag, name, getRowPosition(row, slot)) then
                slot = slot + 1
            end
        end
    end
end

-- Takes one object out by its normalized name and puts a copy back. False if it isn't there.
function takeFromBag(bag, name, position)
    for _, containedObject in ipairs(bag.getObjects()) do
        if normalizeName(containedObject.name) == name then
            bag.takeObject({
                index = containedObject.index,
                position = position,
                rotation = {x = 0, y = crew.color == "Red" and 180 or 0, z = 0},
                callback_function = function(spawnedObject)
                    trackObject(spawnedObject, false)
                    spawnedObject.reload()
                    local bagPosition = bag.getPosition()
                    spawnedObject.clone({position = {bagPosition.x, 5, bagPosition.z}, rotation = {x = 0, y = 180, z = 0}})
                end,
            })
            return true
        end
    end
    return false
end

-- Called by the other player's notecard, see deleteCrew
function getCrewModelNames()
    return crew.modelNames
end

-- Names of models the other notecard's crew also uses
function getOtherCrewModelNames()
    for _, guid in ipairs(CREW_FETCHER_GUIDS) do
        if guid ~= self.getGUID() then
            local other = getObjectFromGUID(guid)
            if other ~= nil then
                return other.call("getCrewModelNames") or {}
            end
        end
    end
    return {}
end

-- Off the board, on this player's half of the table (Red is positive x, Blue negative)
function isInPlayerArea(object, color)
    local position = object.getPosition()
    local offBoard = math.max(math.abs(position.x), math.abs(position.z)) > BOARD_HALF_SIZE
    if color == "Red" then return offBoard and position.x > 0 end
    if color == "Blue" then return offBoard and position.x < 0 end
    return false -- no crew fetched
end

-- Removes everything this notecard fetched. Returns how many objects were removed.
function deleteCrew()
    local removed = 0

    -- 1. Cards (with the model each one spawned), upgrades, tokens and MISSINGNOs
    for _, entry in ipairs(crew.spawned) do
        local object = getObjectFromGUID(entry.guid)
        if object ~= nil then
            if entry.hasModel then
                object.call("destruct", {})
            end
            object.destruct()
            removed = removed + 1
        end
    end

    -- 2. Models the cards have lost track of (a card only remembers its last model, so
    --    summoning twice leaves one behind), and soulstones.
    --    Names that the other player's crew also uses are left alone.
    local otherNames = getOtherCrewModelNames()
    for _, object in ipairs(getObjects()) do
        local name = object.getName()
        local isCrewModel = object.getDescription() == "RSS_Model"
            and crew.modelNames[name] and not otherNames[name]
        -- Dropped soulstones merge into a stack with a new GUID, so find them by name
        local isCrewSoulstone = name == SOULSTONE_NAME and isInPlayerArea(object, crew.color)
        if isCrewModel or isCrewSoulstone then
            object.destruct()
            removed = removed + 1
        end
    end

    crew = {spawned = {}, modelNames = {}, color = ""}
    return removed
end

function retrieve_crew()
    deleteCrew()
    crew.color = playerColor
    local placingReferences = false
   
    if referenceCardsContainerObject == nil then
        referenceCardsContainerObject = getObjectFromGUID(referenceCardsContainerGUID)
    end
    if upgradeContainerObject == nil then
        upgradeContainerObject = getObjectFromGUID(upgradeContainerGUID)
    end
    if missingNoContainerObject == nil then
        missingNoContainerObject = getObjectFromGUID(missingNoContainerGUID)
    end

   local modelPosition = 0
   local description = self.getData().Description
   local separatedCrew = mysplit(description)
   local cardNames = getBagCardNames() -- read once, before any card leaves the bag
   local usedNames = {}
   
   local faction = getFaction(separatedCrew[1])
   GetPlayerFromColor(playerColor).broadcast("Retrieving '"..separatedCrew[1].."' crew ",Color[playerColor])
   for key,value in pairs(separatedCrew) do
    local starterCharacter = string.sub(value, 1, 2)
    if starterCharacter == 'Si' and key >1 then
        local soulstones =string.sub(value,-2):gsub("%s+","")
        soulstones=tonumber(soulstones)
        
        if soulstones>6 then
            soulstones=6
        end
        getSoulstones(soulstones)
    end
    if starterCharacter == '  ' then
      local entity = string.sub(value, 3)
      local secondCharacter = string.sub(entity, 1, 2)
      if secondCharacter == '  ' then
        spawnUpgrade(string.sub(entity, 3),modelPosition)
        print('upgrade: ' .. string.sub(entity, 3))
      else
        local cardName = entity
        if placingReferences == false then
            cardName = nextVariantName(entity, cardNames, usedNames)
        end
        spawnModel(cardName,modelPosition,faction,placingReferences,cardNames)
        --if spawnStatCard(entity,modelPosition,faction,placingReferences) then
        --    spawnModel(entity,modelPosition,faction,placingReferences)
        --end
        --print('model: ' .. entity)
        
        if placingReferences == false then
            modelPosition = modelPosition +1
        end
        
      end
    else
        if value == 'References:' then
            placingReferences = true    
            modelPosition = modelPosition + 2
        end

    end
    
   end
end
-- Lowercase, without punctuation, so names compare the same way as in spawnModel
function normalizeName(name)
    local cleaned = name:gsub("[%c%p]", "")
    return string.lower(cleaned)
end

-- Set of every (normalized) card name in the ALL bag
function getBagCardNames()
    local names = {}
    for _, containedObject in pairs(referenceCardsContainerObject.getObjects()) do
        names[normalizeName(containedObject.name)] = true
    end
    return names
end

-- A crew list repeats the plain name for duplicates ("Changeling", "Changeling"),
-- but the cards are "Changeling", "Changeling 2", "Changeling 3".
-- Returns the first variant that this crew hasn't used yet.
function nextVariantName(modelName, cardNames, usedNames)
    if not usedNames[normalizeName(modelName)] then
        usedNames[normalizeName(modelName)] = true
        return modelName
    end
    -- 1 is tried last: a few models number their extra card " 1" (Walking Cannon 1)
    for _, number in ipairs({2, 3, 4, 5, 6, 7, 8, 9, 1}) do
        local variant = modelName .. " " .. number
        local key = normalizeName(variant)
        if cardNames[key] and not usedNames[key] then
            usedNames[key] = true
            return variant
        end
    end
    return modelName -- no variant left: behaves as before
end

function getSoulstones(soulstones)
    local position = getRowPosition(TOKEN_ROW, 0)
    local soulstoneBag=getObjectFromGUID("ea5878")
    local wait=5
    local y=1
    for i = soulstones, 1, -1 do
        Wait.frames(function()soulstoneBag.takeObject({position = {x = position.x, y = y, z = position.z}}) y=y+1 end,wait)
        wait=wait+5
    end
end
function getFaction(firstCrewLine)
    for faction,color in pairs(Factions) do
        if ends_with(firstCrewLine,"(".. faction ..")") then
            setPlayerBoard(faction)
            return faction;
        end
    end
end

function setPlayerBoard(faction)
    setBoardState(playerColor, factionsBoardState[faction])
end

-- Each state of a faction board has its own GUID, so the board can't be looked up by GUID
-- once it has changed. Find it by its number of states and its side of the table instead.
function findPlayerBoard(color)
    for _, object in ipairs(getObjects()) do
        if object.getStateId() ~= -1 and #object.getStates() == FACTION_BOARD_OTHER_STATES then
            local x = object.getPosition().x
            if (color == "Red" and x > 0) or (color == "Blue" and x < 0) then
                return object
            end
        end
    end
    return nil
end

function setBoardState(color, state)
    local board = findPlayerBoard(color)
    if board ~= nil and board.getStateId() ~= state then
        board.setState(state)
    end
end

function spawnStatCard (modelName,modelSlot,faction,isReference)
    ismodel = false;
    local found = 0;
    local color = Factions[faction];
    local refrence = getObjectFromGUID("c78aef")
    local str = string.gsub(modelName, "%s+", "")
    str = string.gsub(str, ",", "")
    str = string.gsub(str, "-", "")
    local info=refrence.call("retriveModel",str)
    if info=="na" then
        return true
    else
        info["playerColor"]=playerColor
        info[faction]=faction
        local statCardPrototype = getObjectFromGUID(prototypes.base)
        local pos=getSlotPosition(modelSlot):add(Vector(0,1,0))
        local rot=getSlotRotation()
        local statCard = statCardPrototype.clone({position=pos,rotation=rot})
        Wait.frames(function() statCard.call("createStatCard",info) end,10)
        if string.match(info["characteristics"], "Master") then
            local crewCardinfo=refrence.call("retriveCrewCard",info["crewCard"])
            if crewCardinfo=="na" then
                return true
            else
                pos=getSlotPosition(18):add(Vector(0,1,0))
                local crewCard = statCardPrototype.clone({position=pos,rotation=rot})
                Wait.frames(function() crewCard.call("createCrewCard",crewCardinfo) end,10)
            end

        end
        return false
    end
end
function spawnModel(modelName,modelSlot,faction,isReference,cardNames)
    ismodel = false;
    local found = 0;
    local color = Factions[faction];
    for key,containedObject in pairs(referenceCardsContainerObject.getObjects()) do
        local isEquivalentModel = string.lower(containedObject.name:gsub("[%c%p]", "")) == string.lower(modelName:gsub("[%c%p]", ""));
        if isReference and modelName~="" then
            -- "Alp" should match "Alp 2" but not "Alphonse": only a number may follow the name
            local cardName = normalizeName(containedObject.name)
            local wantedName = normalizeName(modelName)
            local leftover = cardName:sub(#wantedName + 1)
            isEquivalentModel = starts_with(cardName, wantedName) and leftover:match("^%s*%d*$") ~= nil
        end
        if isEquivalentModel then
            ismodel = true
            
            referenceCardsContainerObject.takeObject({
                index = containedObject.index - found,
                position = getSlotPosition(modelSlot):add(Vector(0,1,0)),
                rotation = getSlotRotation(),
                callback_function = function(spawnedObject)
                    trackObject(spawnedObject, true)
                    crew.modelNames[spawnedObject.getName()] = true
                    spawnedObject.setCustomObject({stackable = false})
                    spawnedObject.reload()
                    spawnedObject.clone({position=referenceCardsContainerObject.getPosition(),rotation={x=0,y=180,z=0}})
                    spawnedObject.call("rt_createModel", {faction=faction,r = color.r,g = color.g,b = color.b,isReference=isReference})
                end,
            })
            found = found +1;
            if isReference == false then
                break 
            else
            end
        else
            if isReference and found > 3 then
                break
            end
        end
    end

    if ismodel == false then
        -- The card exists but has left the bag: this crew already hired it, so it isn't missing
        if isReference and cardNames[normalizeName(modelName)] then
            return
        end
        spawnUpgrade (modelName,modelSlot)
    end
end

function spawnUpgrade (modelName,modelSlot)
    local found = false
    for key,containedObject in pairs(upgradeContainerObject.getObjects()) do
        if string.lower(containedObject.name:gsub("[%c%p]", "")) == string.lower(modelName:gsub("[%c%p]", "")) then
            found = true
            upgradeContainerObject.takeObject({
                index = containedObject.index,
                position = getSlotPosition(modelSlot-1.2),
                rotation = getSlotRotation(),
                callback_function = function(spawnedObject)
                    trackObject(spawnedObject, false)
                    spawnCrewCardTokens(spawnedObject)
                    spawnedObject.setCustomObject({stackable = false})
                    spawnedObject.reload()
                    spawnedObject.clone({position=upgradeContainerObject.getPosition(),rotation={x=0,y=180,z=0}})
                end,
            })
            break 
        end
    end
    if found == false then
        spawnMissingNo(modelName,modelSlot)
    end
end

function spawnMissingNo(modelName,modelSlot)
    missingNoContainerObject.takeObject({
        position = getSlotPosition(modelSlot):add(Vector(0,1,0)),
        rotation = getSlotRotation(),
        callback_function = function(spawnedObject)
            trackObject(spawnedObject, false)
            spawnedObject.setCustomObject({stackable = false})
            spawnedObject.reload()
            spawnedObject.setName("MISSING (" .. modelName .. ")")
        end
    })
end

function getSlotPosition(modelSlot)
    local row = 0
    local targetPos = modelSlot
    while targetPos >= 8.5 do
        row = row + 1
        targetPos = targetPos - 9
    end

    if playerColor == 'Red' then
        return Vector( basePositionRed.x+ row * 6,basePositionRed.y  ,basePositionRed.z + ((targetPos) * ( 3.5)))
    end
    if playerColor == 'Blue' then
        return Vector( basePositionBlue.x+ row * -6,basePositionBlue.y  ,basePositionBlue.z + ((targetPos) * ( -3.5)))
    end
end


function getSlotRotation(modelSlot)
    if playerColor == 'Red' then
        return {x=0,y=90,z=0}
    end
    if playerColor == 'Blue' then
        return {x=0,y=-90,z=0}
    end
end


function mysplit (inputstr, sep)
    if sep == nil then
            sep = "%c"
    end
    local t={}
    for str in string.gmatch(inputstr, "([^"..sep.."]+)") do
            table.insert(t, str)
    end
    return t
end

function updateVal()
    if tooltip_show then
        ttText = "     " .. val .. "\n" .. self.getName()
    else
        ttText = self.getName()
    end

    self.editButton({
        index = 0,
        label = tostring(val),
        tooltip = ttText
        })
end

function reset_val()
    val = 0
    updateVal()
    updateSave()
end

function starts_with(str, start)
    return str:sub(1, #start) == start
end

function ends_with(str, ending)
    return ending == "" or str:sub(-#ending) == ending
end

function GetPlayerFromColor(color)
    for _, player in pairs(Player.getPlayers()) do
        if player.color == color then
            return player;
        end
    end
end