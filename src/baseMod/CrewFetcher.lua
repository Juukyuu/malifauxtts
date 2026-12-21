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

-- Soulstone cost and keywords of every model, made from The Library
local MODEL_COSTS = require("baseMod/ModelCosts")
local DEFAULT_CREW_SIZE = 50
local MAX_SOULSTONES = 6
local OUT_OF_KEYWORD_TAX = 1 -- extra cost of a hire that shares no keyword with the leader and isn't Versatile

-- Names that differ between the crew builders (BiggerHat, theoryfaux) and our cards:
-- name in a list -> name of our card. Differences of "The", punctuation, accents and
-- capitals, spaces and hyphens don't need an entry, normalizeName already ignores those.
local NAME_ALIASES = {
    ["Doppleganger"] = "Doppelganger",
    ["Nia, Fractured Future"] = "Nia, Fractured",
    ["Parker Barrows, Most Wanted"] = "Parker Barrowsn Most Wanted",
    ["Rami LaCroix"] = "Rami",
    ["Raphael LaCroix"] = "Raphael",
    ["Sonnia Criid, Unrelenting"] = "Sonnia Cridd, Unrelenting",
    ["Sunless Self"] = "Sunlesss Self",
}

-- Accented letters some crew builders use (Niño Ortega, Bête Noire): letter -> plain letter
local ACCENTS = {
    ["á"] = "a", ["à"] = "a", ["â"] = "a", ["ä"] = "a", ["ã"] = "a",
    ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e",
    ["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i",
    ["ó"] = "o", ["ò"] = "o", ["ô"] = "o", ["ö"] = "o", ["õ"] = "o", ["ō"] = "o",
    ["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["ū"] = "u",
    ["ñ"] = "n", ["ç"] = "c",
}
local IGNORED_WORDS = {the = true}

-- Tokens and markers already laid out for this crew, so two crew cards don't overlap
local tokenLayout = {}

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
        spawnRow(TOKEN_BAG_GUID, "Adaptable,Focused,Shielded," .. config.tokens, TOKEN_ROW, tokenLayout.tokens)
    end
    if config.markers ~= nil and config.markers ~= "" then
        spawnRow(MARKER_BAG_GUID, "Remains," .. config.markers, MARKER_ROW, tokenLayout.markers)
    end
end

-- Takes each name in a comma separated list out of the bag and places them in a row.
-- layout remembers the next free slot and the names already placed.
function spawnRow(bagGUID, nameList, row, layout)
    local bag = getObjectFromGUID(bagGUID)
    for rawName in string.gmatch(nameList, "([^,]+)") do
        local name = normalizeName(trim(rawName))
        if not layout.placed[name] then
            layout.placed[name] = true
            if takeFromBag(bag, name, getRowPosition(row, layout.slot)) then
                layout.slot = layout.slot + 1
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
    tokenLayout = {
        tokens = {slot = 1, placed = {}}, -- slot 0 is the soulstones
        markers = {slot = 0, placed = {}},
    }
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
   -- What's in the bags before any card leaves them
   local modelCards = referenceCardsContainerObject.getObjects()
   local upgradeCards = upgradeContainerObject.getObjects()
   local cardNames = getBagCardNames() -- read once, before any card leaves the bag
   local usedNames = {}
   local section = ""      -- the heading we are under, e.g. "Hires:"
   local leader = nil
   local hires = {}
   local listedNames = {}  -- every name in the list, to not fetch a listed crew card twice
   
   local faction = getFaction(separatedCrew)
   GetPlayerFromColor(playerColor).broadcast("Retrieving '"..separatedCrew[1].."' crew ",Color[playerColor])
   for key,value in pairs(separatedCrew) do
    local starterCharacter = string.sub(value, 1, 2)
    if starterCharacter == '  ' then
      local entity = string.sub(value, 3)
      local secondCharacter = string.sub(entity, 1, 2)
      if secondCharacter == '  ' then
        local upgradeName = resolveAlias(trim(entity))
        listedNames[normalizeName(upgradeName)] = true
        spawnUpgrade(upgradeName,modelPosition)
        print('upgrade: ' .. upgradeName)
      else
        entity = resolveAlias(trim(entity))
        listedNames[normalizeName(entity)] = true
        if section == 'Leader:' and leader == nil then
            leader = entity
        elseif section == 'Hires:' then
            table.insert(hires, entity)
        end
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
        section = trim(value)
        if section == 'References:' then
            placingReferences = true    
            modelPosition = modelPosition + 2
        end

    end
    
   end

   if placingReferences == false then
       modelPosition = modelPosition + 2
   end
   for _, crewCardName in ipairs(findCrewCards(modelCards, upgradeCards, leader)) do
       if not listedNames[normalizeName(crewCardName)] then
           spawnUpgrade(crewCardName, modelPosition)
       end
   end
   getSoulstones(countSoulstones(description, leader, hires))
end

-- Removes spaces from both ends. Done by hand because the usual pattern, "^%s*(.-)%s*$",
-- gives "pattern too complex" in TTS on lines of 65 characters or more (long crew names).
function trim(text)
    local first, last = 1, #text
    while first <= last and text:sub(first, first):find("%s") do
        first = first + 1
    end
    while last >= first and text:sub(last, last):find("%s") do
        last = last - 1
    end
    return text:sub(first, last)
end

-- The state a card saved, as a table. Works on cards that are still inside a bag.
function readCardState(containedObject)
    local state = containedObject.lua_script_state
    if state == nil or state == "" then return {} end
    return JSON.decode(state) or {}
end

-- Names of the leader's crew cards that are in the upgrades bag (usually one, Kastore has two).
-- modelCards and upgradeCards are the bags' contents from before anything was taken out.
function findCrewCards(modelCards, upgradeCards, leader)
    if leader == nil then return {} end
    local wanted = {}
    for _, card in ipairs(modelCards) do
        if normalizeName(card.name) == normalizeName(leader) then
            for name in string.gmatch(readCardState(card).crewCard or "", "([^|]+)") do
                wanted[normalizeName(trim(name))] = true
            end
            break
        end
    end

    local byName, byMaster = {}, {}
    for _, card in ipairs(upgradeCards) do
        local state = readCardState(card)
        if state.type == "crewCard" then
            if wanted[normalizeName(card.name)] then
                table.insert(byName, card.name)
            elseif costKey(state.master or "") == costKey(leader) then
                table.insert(byMaster, card.name)
            end
        end
    end
    -- The master's card can have an outdated or misspelled crew card name.
    -- Then use the crew cards that name this master instead.
    if #byName > 0 then return byName end
    if #byMaster == 0 then
        broadcastToColor("No crew card found for " .. leader, playerColor, Color.Orange)
    end
    return byMaster
end

-- Same as key() in UtilityScripts/genModelCosts.py
function costKey(name)
    return normalizeName(name)
end

-- {cost = 6, keywords = "woe"}, or nil for an unknown model. "Alp 2" uses Alp's entry.
function getModelCost(name)
    local withoutNumber = name:gsub("%s+%d+$", "")
    return MODEL_COSTS[costKey(name)] or MODEL_COSTS[costKey(withoutNumber)]
end

function isInKeyword(hireKeywords, leaderKeywords)
    for keyword in string.gmatch(hireKeywords, "([^,]+)") do
        if keyword == "versatile" then return true end
        for leaderKeyword in string.gmatch(leaderKeywords, "([^,]+)") do
            if keyword == leaderKeyword then return true end
        end
    end
    return false
end

-- How many soulstones the crew starts with: what's left of the crew size, from 0 to 6.
-- Uses the list's own "Pool:" if it has one, otherwise adds up the hires.
function countSoulstones(description, leader, hires)
    local pool = tonumber(description:match("Pool:%s*(%-?%d+)"))
    if pool == nil then
        local size = tonumber(description:match("Size:%s*(%d+)")) or DEFAULT_CREW_SIZE
        local leaderCost = leader ~= nil and getModelCost(leader) or nil
        local total = 0
        local unknown = {}
        for _, hire in ipairs(hires) do
            local model = getModelCost(hire)
            if model == nil then
                table.insert(unknown, hire)
            else
                total = total + model.cost
                if leaderCost ~= nil and not isInKeyword(model.keywords, leaderCost.keywords) then
                    total = total + OUT_OF_KEYWORD_TAX
                end
            end
        end
        pool = size - total
        broadcastToColor("Crew cost: " .. total .. " of " .. size, playerColor, Color[playerColor])
        if #unknown > 0 then
            broadcastToColor("Check your soulstones, cost unknown for: " .. table.concat(unknown, ", "), playerColor, Color.Orange)
        end
    end
    return math.max(0, math.min(MAX_SOULSTONES, pool))
end

-- The form names are compared in: lowercase, no accents, punctuation, spaces or the word
-- "the". "Hamelin, The Plaguebringer" -> "hamelinplaguebringer", "Tyrant-Torn" -> "tyranttorn".
-- Results are remembered, because the bag has 1,200 names to compare against.
local normalizedNames = {}
function normalizeName(name)
    if normalizedNames[name] ~= nil then
        return normalizedNames[name]
    end
    local text = name
    for accented, plain in pairs(ACCENTS) do -- before lowercasing, which can garble accented letters
        text = text:gsub(accented, plain)
    end
    text = string.lower(text):gsub("[%c%p]", "")
    local words = {}
    for word in text:gmatch("%S+") do
        if not IGNORED_WORDS[word] then
            table.insert(words, word)
        end
    end
    normalizedNames[name] = table.concat(words)
    return normalizedNames[name]
end

-- Our card's name for a name in a pasted list
local aliasesByKey = nil
function resolveAlias(name)
    if aliasesByKey == nil then
        aliasesByKey = {}
        for listName, cardName in pairs(NAME_ALIASES) do
            aliasesByKey[normalizeName(listName)] = cardName
        end
    end
    return aliasesByKey[normalizeName(name)] or name
end

function hasNumberedCard(modelName, cardNames)
    for number = 1, 9 do
        if cardNames[normalizeName(modelName .. " " .. number)] then
            return true
        end
    end
    return false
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
-- Some models have no plain card, only numbered ones (Amai 1, Amai 2): then start at those.
function nextVariantName(modelName, cardNames, usedNames)
    local plainKey = normalizeName(modelName)
    local hasPlainCard = cardNames[plainKey] or not hasNumberedCard(modelName, cardNames)
    if hasPlainCard and not usedNames[plainKey] then
        usedNames[normalizeName(modelName)] = true
        return modelName
    end
    -- 1 is tried last: a few models number their extra card " 1" (Walking Cannon 1).
    -- Without a plain card, 1 is the first copy (Amai 1).
    local numbers = {2, 3, 4, 5, 6, 7, 8, 9, 1}
    if not hasPlainCard then
        numbers = {1, 2, 3, 4, 5, 6, 7, 8, 9}
    end
    for _, number in ipairs(numbers) do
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
-- The faction is in brackets at the end of the crew's name, or on a line of its own after it
function getFaction(crewLines)
    for _, line in ipairs(crewLines) do
        line = trim(line)
        if line == 'Leader:' then
            break
        end
        for faction,color in pairs(Factions) do
            if ends_with(line,"(".. faction ..")") then
                setPlayerBoard(faction)
                return faction;
            end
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
        local isEquivalentModel = normalizeName(containedObject.name) == normalizeName(modelName)
        if isReference and modelName~="" then
            -- "Alp" should match "Alp 2" but not "Alphonse": only a number may follow the name
            local cardName = normalizeName(containedObject.name)
            local wantedName = normalizeName(modelName)
            local leftover = cardName:sub(#wantedName + 1)
            isEquivalentModel = starts_with(cardName, wantedName) and leftover:match("^%d*$") ~= nil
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
        if normalizeName(containedObject.name) == normalizeName(modelName) then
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