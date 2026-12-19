------------- GAME SETUP POP-UP ---------------------
-- A screen pop-up copy of the Game Setup panel (object 239ba9). It opens every time
-- the mod loads. Players pick deployment, strategy and 3 schemes (or tick Random),
-- then press Start.
--
-- The pop-up only collects choices. The setup itself is still done by the Game Setup
-- object (src/baseMod/SchemeManager/GameSetup.lua), through two functions there:
--   setup_from_ui(choices)          copies the choices onto the panel and runs Start
--   toggle_deploy_from_ui(params)   the Hide/Reveal button
--   reset_game()                    the Reset button (after a confirm click)
--   show_deploy_from_ui(params)     deployment Prev/Next: show that deployment now
-- So the panel on the table and this pop-up always do exactly the same thing.
--
-- The XML lives in the Global UI (Global.-1.xml), element IDs:
--   gameSetupPopup                       the pop-up itself
--   gameSetupOpen                        small button that reopens it once closed
--   gs<Picker>Label                      text showing the current pick
--   gs<Picker>Prev / gs<Picker>Next      the Prev and Next buttons
--     where <Picker> is Deploy (the only Prev/Next picker left)
--   gsStrategy                           the strategy dropdown
--   gsScheme1 / gsScheme2 / gsScheme3    the scheme dropdowns
--                                        (options of these four filled in from the
--                                        season's lists, see RebuildDropdowns)
--   gsRandomMap / gsRandomDeploy / gsRandomStrategy / gsRandomSchemes   the Random toggles
--   gsSeason                             the Gaining Grounds season dropdown
--   gsMap                                the map dropdown (options filled in from
--                                        the Map Collection bag, c217f5, after load)
--   gsSetMap                             drops a copy of the chosen map on Map Manager
--   gsClearMap                           takes the map off the table (Map Manager's trash)
--
-- The strategy and scheme lists belong to the Game Setup object (SEASONS in
-- GameSetup.lua). This file asks for them (get_season_lists) instead of keeping
-- a second copy, and switches season there too (set_season_from_ui).
--
-- The starting text in the XML must match the starting picks below. Lua doesn't
-- write it on load, because Menu Manager rebuilds the Global UI at load.
--
-- IMPORTANT: no < > or & in the Global XML's text, not even written as &lt; &gt;.
-- Menu Manager rebuilds the UI with UI.setXml(UI.getXml() .. its own), and getXml
-- hands back &lt; as a plain "<", which then breaks the whole Global UI.
--
-- Global.lua must require this file, and its onLoad must call GameSetupUI_Init().

local GAME_SETUP_GUID   = "239ba9"
local MENU_MANAGER_GUID = "15fc7f"

-- Spectators sit as Grey in TTS. Everyone else can use the pop-up.
local SPECTATOR_COLOR = "Grey"

-- Deployments, in the SAME ORDER as defaultstate in GameSetup.lua.
-- The pop-up sends positions in its lists (1, 2, 3...), not names.
local DEPLOYMENTS = {"Corner","Wedge","Standard","Flank"}

-- The dropdown's options (their exact text in Global.-1.xml) and the season each means.
local SEASON_BY_OPTION = { ["Gaining Grounds 0"] = "GG0", ["Gaining Grounds 1"] = "GG1" }
local SEASON_OPTIONS   = { "Gaining Grounds 0", "Gaining Grounds 1" }   -- dropdown order

-- The season picked at load. Must match DEFAULT_SEASON in GameSetup.lua and the
-- dropdown's selected option in the XML.
local DEFAULT_SEASON = "GG1"
local season = DEFAULT_SEASON

-- Strategy and scheme lists per season, fetched from Game Setup the first time
-- they're needed: seasonLists["GG1"] = { strategies = {...}, schemes = {...} }.
local seasonLists = {}

-- What is picked right now (positions in the lists). Same defaults as the panel.
local picks = { Deploy = 1, Strategy = 1, Scheme1 = 1, Scheme2 = 2, Scheme3 = 3 }

-- Random toggles, keyed by the part of the toggle's id after "gsRandom".
-- (Map is used by Set Map, not Start: the map is set before Start, to preview it.)
local random = { Map = false, Deploy = false, Strategy = false, Schemes = false }

-- Returns true if this player may use the pop-up; tells them why not otherwise.
function GameSetupUI_CanUse(player)
    if player.color == SPECTATOR_COLOR then
        broadcastToColor("Spectators can't change the game setup.", player.color, Color.red)
        return false
    end
    return true
end

-- Finds the Game Setup object, or explains in chat why it can't.
function GameSetupUI_GetSetupObject()
    local obj = getObjectFromGUID(GAME_SETUP_GUID)
    if obj == nil then
        broadcastToAll("Game Setup object (" .. GAME_SETUP_GUID .. ") not found in this save.", Color.red)
    end
    return obj
end

-- The strategy and scheme lists of `gg`, asked from Game Setup once and kept.
-- nil if Game Setup can't be found (it says so in chat).
function GameSetupUI_GetSeasonLists(gg)
    if seasonLists[gg] == nil then
        local setupObj = GameSetupUI_GetSetupObject()
        if setupObj == nil then return nil end
        seasonLists[gg] = setupObj.call("get_season_lists", { gg = gg })
    end
    return seasonLists[gg]
end

-- The list a Prev/Next picker steps through. Only Deployment has Prev/Next now:
-- the strategy and schemes are dropdowns (see GameSetupUI_OnListPick).
function GameSetupUI_ListFor(name)
    if name == "Deploy" then return DEPLOYMENTS end
    return nil
end

-- Prev and Next buttons. The id says which picker and which way, e.g. "gsDeployNext".
function GameSetupUI_OnArrow(player, mouseButton, elementId)
    if not GameSetupUI_CanUse(player) then return end
    local name = string.sub(elementId, 3, -5)   -- "gsDeployNext" -> "Deploy"
    local way  = string.sub(elementId, -4)      -- "Next" or "Prev"
    local list = GameSetupUI_ListFor(name)
    if list == nil then return end

    local step = (way == "Next") and 1 or -1
    -- Step through the list and wrap around at either end (1..#list).
    picks[name] = ((picks[name] - 1 + step) % #list) + 1
    UI.setValue("gs" .. name .. "Label", list[picks[name]])

    -- The deployment picker also shows the new deployment on the table at once.
    if name == "Deploy" then
        local setupObj = GameSetupUI_GetSetupObject()
        if setupObj ~= nil then
            setupObj.call("show_deploy_from_ui", { deployment = picks.Deploy })
        end
    end
end

-- Random toggles. TTS passes the new state as the text "True" or "False".
function GameSetupUI_OnRandom(player, value, elementId)
    local name = string.sub(elementId, 9)       -- "gsRandomSchemes" -> "Schemes"
    if random[name] == nil then return end
    if GameSetupUI_CanUse(player) then
        random[name] = (value == "True")
    end
    -- Write the state back so every player's screen shows the same thing
    -- (and a spectator's click is undone).
    UI.setAttribute(elementId, "isOn", random[name] and "true" or "false")
end

-- Shows `gg` on everyone's dropdown. (A dropdown's own click only changes the
-- clicking player's screen.) The Dropdown's "value" is the 0-based option index.
function GameSetupUI_ShowSeason(gg)
    for i, option in ipairs(SEASON_OPTIONS) do
        if SEASON_BY_OPTION[option] == gg then
            UI.setAttribute("gsSeason", "value", i - 1)
        end
    end
end

-- The season dropdown. TTS passes the chosen option's text, e.g. "Gaining Grounds 1".
-- Switches the strategy and scheme pickers to that season's lists, back to the
-- first strategy and the first three schemes, on the pop-up and the panel alike.
function GameSetupUI_OnSeason(player, value, elementId)
    local gg = SEASON_BY_OPTION[value]
    if gg == nil or not GameSetupUI_CanUse(player) then
        GameSetupUI_ShowSeason(season)   -- undo a spectator's (or unknown) change
        return
    end
    if gg == season then return end

    local setupObj = GameSetupUI_GetSetupObject()
    if setupObj == nil then
        GameSetupUI_ShowSeason(season)
        return
    end
    local lists = setupObj.call("set_season_from_ui", { gg = gg })
    if lists == nil then
        GameSetupUI_ShowSeason(season)
        return
    end

    season = gg
    seasonLists[gg] = lists
    picks.Strategy, picks.Scheme1, picks.Scheme2, picks.Scheme3 = 1, 1, 2, 3
    GameSetupUI_ShowSeason(gg)
    -- The strategy and scheme dropdowns need the new season's lists as their options.
    GameSetupUI_RebuildDropdowns()
    broadcastToAll(player.steam_name .. " switched Game Setup to " .. value .. ".")
end

function GameSetupUI_OnStart(player)
    if not GameSetupUI_CanUse(player) then return end
    local setupObj = GameSetupUI_GetSetupObject()
    if setupObj == nil then return end

    local deployUsed = setupObj.call("setup_from_ui", {
        gg         = season,
        deployment = picks.Deploy,
        strategy   = picks.Strategy,
        schemes    = { picks.Scheme1, picks.Scheme2, picks.Scheme3 },
        random     = { deployment = random.Deploy, strategy = random.Strategy, schemes = random.Schemes },
    })

    -- With Random deployment ticked, Game Setup tells us which one it rolled,
    -- so the picker (and Hide/Reveal) match the table.
    if type(deployUsed) == "number" and DEPLOYMENTS[deployUsed] then
        picks.Deploy = deployUsed
        UI.setValue("gsDeployLabel", DEPLOYMENTS[deployUsed])
    end

    GameSetupUI_Show(false)
end

-- Reset needs two clicks by the same player within this many seconds,
-- so one stray click can't wipe a game in progress.
local RESET_CONFIRM_SECONDS = 3
local RESET_LABEL   = "Reset"
local CONFIRM_LABEL = "Confirm?"
-- The Text inside the Reset button. (UI.setValue on the Button itself
-- didn't change its words in game, so the words are a separate Text.)
local RESET_LABEL_ID = "gsResetLabel"
local resetArmedBy  = nil   -- colour that clicked Reset once and must confirm, else nil
local resetWaitId   = nil   -- handle of the timer that cancels the confirm

-- Reset: puts the strategy card back, removes scheme cards and strategy markers,
-- hides the deployment (done by Game Setup's reset_game). Keeps the current picks.
function GameSetupUI_OnReset(player)
    if not GameSetupUI_CanUse(player) then return end

    if resetArmedBy ~= player.color then
        -- Cancel anyone else's pending confirm. Only the timer is stopped here:
        -- the label is written once, below, not set to "Reset" and straight back.
        GameSetupUI_StopResetTimer()
        resetArmedBy = player.color
        UI.setValue(RESET_LABEL_ID, CONFIRM_LABEL)
        resetWaitId = Wait.time(function()
            resetWaitId = nil -- this timer has finished, so forget its handle
            GameSetupUI_DisarmReset()
        end, RESET_CONFIRM_SECONDS)
        return
    end

    -- Second click: really reset.
    GameSetupUI_DisarmReset()
    local setupObj = GameSetupUI_GetSetupObject()
    if setupObj == nil then return end
    setupObj.call("reset_game")
end

-- Stop the "cancel the confirm" timer, if one is running.
function GameSetupUI_StopResetTimer()
    if resetWaitId ~= nil then
        Wait.stop(resetWaitId)
        resetWaitId = nil
    end
end

-- Put the Reset button back to normal and cancel any pending confirm.
function GameSetupUI_DisarmReset()
    GameSetupUI_StopResetTimer()
    resetArmedBy = nil
    UI.setValue(RESET_LABEL_ID, RESET_LABEL)
end

function GameSetupUI_OnRotate(player)
    if not GameSetupUI_CanUse(player) then return end
    local menuManager = getObjectFromGUID(MENU_MANAGER_GUID)
    if menuManager == nil then
        broadcastToAll("Menu Manager (" .. MENU_MANAGER_GUID .. ") not found in this save.", Color.red)
        return
    end
    menuManager.call("RotateDeployment")
end

function GameSetupUI_OnHideReveal(player)
    if not GameSetupUI_CanUse(player) then return end
    local setupObj = GameSetupUI_GetSetupObject()
    if setupObj == nil then return end
    setupObj.call("toggle_deploy_from_ui", { deployment = picks.Deploy })
end

function GameSetupUI_OnClose(player)
    GameSetupUI_Show(false)
end

function GameSetupUI_OnOpen(player)
    GameSetupUI_Show(true)
end

-- Whether the pop-up is open, so it can be put back after the UI is rebuilt.
local popupOpen = true   -- the XML starts it open

-- Shows the pop-up (and hides the reopen button), or the other way round.
-- This changes the screen for every player.
function GameSetupUI_Show(open)
    popupOpen = open
    if open then
        UI.show("gameSetupPopup")
        UI.hide("gameSetupOpen")
    else
        UI.hide("gameSetupPopup")
        UI.show("gameSetupOpen")
    end
end

------------- MAP LIST ---------------------
-- The Map dropdown lists the map bags inside the Map Collection bag. Its options
-- can only be changed by rebuilding the whole screen UI (TTS has no way to change
-- one element's children), so that is done once, after Menu Manager's own
-- load-time rebuild, and then everything Lua had changed is drawn again.

local MAP_COLLECTION_GUID = "c217f5"
local MAP_DROPDOWN_ID     = "gsMap"
local MAP_PLACEHOLDER     = "Choose a map"   -- first option, meaning "none"
local UI_WAIT_SECONDS     = 10               -- give up waiting for the UI after this

-- The maps, in dropdown order (after the placeholder): { label, guid, name }.
local mapOptions = {}
-- Position in mapOptions of the chosen map, or nil for none.
local mapChoice  = nil

-- Called from Global's onLoad.
function GameSetupUI_Init()
    math.randomseed(os.time())   -- for the map's Randomize
    -- Wait for Menu Manager's rebuild first, or one rebuild would undo the other.
    -- If Menu Manager never shows up, fill the list in anyway after the timeout.
    Wait.condition(GameSetupUI_LoadMapList, GameSetupUI_MenuManagerMounted,
        UI_WAIT_SECONDS, GameSetupUI_LoadMapList)
end

-- True once Menu Manager has added its panel to the screen UI and it has loaded.
function GameSetupUI_MenuManagerMounted()
    if UI.loading then return false end
    return string.find(UI.getXml() or "", "MenuManager_Root", 1, true) ~= nil
end

-- Reads the Map Collection bag, then fills in all the dropdowns.
function GameSetupUI_LoadMapList()
    mapOptions = GameSetupUI_ReadMapCollection()
    mapChoice  = nil
    GameSetupUI_RebuildDropdowns()
end

-- The dropdowns that pick from a season list: their pick name (their ids are
-- "gs" .. name) and which list of get_season_lists they show.
local LIST_DROPDOWNS = {
    Strategy = "strategies",
    Scheme1  = "schemes",
    Scheme2  = "schemes",
    Scheme3  = "schemes",
}

-- Fills in the options of the map, season, strategy and three scheme dropdowns,
-- with each one's current choice selected, in ONE rebuild of the screen UI. Called
-- after load and when the season changes (the strategy and scheme lists depend on it).
function GameSetupUI_RebuildDropdowns()
    local dropdowns = {}

    local mapLabels = { MAP_PLACEHOLDER }
    for _, map in ipairs(mapOptions) do table.insert(mapLabels, map.label) end
    dropdowns[MAP_DROPDOWN_ID] = { labels = mapLabels, selected = (mapChoice or 0) + 1 }

    -- The season dropdown too, so a rebuild after a season change keeps showing it.
    for i, option in ipairs(SEASON_OPTIONS) do
        if SEASON_BY_OPTION[option] == season then
            dropdowns["gsSeason"] = { labels = SEASON_OPTIONS, selected = i }
        end
    end

    local lists = GameSetupUI_GetSeasonLists(season)
    if lists ~= nil then
        for name, listKey in pairs(LIST_DROPDOWNS) do
            local labels = {}
            for i, entry in ipairs(lists[listKey]) do labels[i] = GameSetupUI_XmlSafe(entry) end
            dropdowns["gs" .. name] = { labels = labels, selected = picks[name] }
        end
    end

    if not GameSetupUI_SetDropdownOptions(dropdowns) then return end
    -- The rebuild finishes loading on a later frame; redraw once it has.
    Wait.condition(GameSetupUI_AfterRebuild, function() return not UI.loading end, UI_WAIT_SECONDS)
end

-- `text` without the characters that must never be in the Global UI (see the top).
function GameSetupUI_XmlSafe(text)
    return (string.gsub(text or "", "[<>&]", ""))
end

-- The map bags in the Map Collection bag, sorted A-Z by label. {} if it's missing.
function GameSetupUI_ReadMapCollection()
    local collection = getObjectFromGUID(MAP_COLLECTION_GUID)
    if collection == nil then
        broadcastToAll("Game Setup: Map Collection bag (" .. MAP_COLLECTION_GUID .. ") not found.", Color.red)
        return {}
    end

    local maps, used = {}, {}
    for _, item in ipairs(collection.getObjects()) do
        local label = GameSetupUI_MapLabel(item.name, item.guid)
        if used[label] then label = label .. " " .. item.guid end   -- two bags, same name
        used[label] = true
        table.insert(maps, { label = label, guid = item.guid, name = item.name })
    end
    table.sort(maps, function(a, b) return a.label < b.label end)
    return maps
end

-- "SET_New_Phyrexia" -> "New Phyrexia".
function GameSetupUI_MapLabel(bagName, guid)
    local label = string.gsub(bagName or "", "^SET_", "")
    label = string.gsub(label, "_", " ")
    label = GameSetupUI_XmlSafe(label)
    if label == "" then label = "Unnamed map " .. guid end
    return label
end

-- Replaces the options of several dropdowns at once, by rebuilding the whole screen
-- UI. `dropdowns` = { [id] = { labels = {...}, selected = n } }: option n is the one
-- shown. Returns false if none of the dropdowns is there (nothing rebuilt).
function GameSetupUI_SetDropdownOptions(dropdowns)
    local xml = UI.getXmlTable()
    local changed = false
    for id, spec in pairs(dropdowns) do
        local dropdown = GameSetupUI_FindElement(xml, id)
        if dropdown == nil then
            log("Game Setup: dropdown " .. id .. " not found in the Global UI.")
        else
            local options = {}
            for i, label in ipairs(spec.labels) do
                local option = { tag = "Option", attributes = {}, value = label, children = {} }
                if i == spec.selected then option.attributes.selected = "true" end
                table.insert(options, option)
            end
            dropdown.children = options
            changed = true
        end
    end
    if changed then UI.setXmlTable(xml) end
    return changed
end

-- Searches a UI.getXmlTable() tree for the element with this id.
function GameSetupUI_FindElement(elements, id)
    for _, element in ipairs(elements or {}) do
        if element.attributes ~= nil and element.attributes.id == id then return element end
        local found = GameSetupUI_FindElement(element.children, id)
        if found ~= nil then return found end
    end
    return nil
end

-- The rebuild put every element back as the XML wrote it, so draw again
-- everything Lua had changed since loading.
function GameSetupUI_AfterRebuild()
    ChessClock_Refresh()
    DropLock_RefreshButtons()
    GameSetupUI_RefreshAll()
end

-- Draws the whole pop-up from this file's variables.
function GameSetupUI_RefreshAll()
    UI.setValue("gsDeployLabel", DEPLOYMENTS[picks.Deploy])
    for name, on in pairs(random) do
        UI.setAttribute("gsRandom" .. name, "isOn", on and "true" or "false")
    end
    GameSetupUI_ShowSeason(season)
    GameSetupUI_ShowMap()
    GameSetupUI_ShowListPicks()
    GameSetupUI_Show(popupOpen)
end

-- Shows the picked strategy and schemes on everyone's dropdowns. Their options are
-- the season's list, so entry i is option i - 1 (0-based, no placeholder).
function GameSetupUI_ShowListPicks()
    for name, _ in pairs(LIST_DROPDOWNS) do
        UI.setAttribute("gs" .. name, "value", picks[name] - 1)
    end
end

-- The strategy and scheme dropdowns. TTS passes the chosen option's text.
function GameSetupUI_OnListPick(player, value, elementId)
    local name = string.sub(elementId, 3)   -- "gsScheme2" -> "Scheme2", "gsStrategy" -> "Strategy"
    local listKey = LIST_DROPDOWNS[name]
    if listKey == nil then return end
    local lists = GameSetupUI_GetSeasonLists(season)
    if lists == nil or not GameSetupUI_CanUse(player) then
        GameSetupUI_ShowListPicks()   -- undo a spectator's change
        return
    end
    for i, entry in ipairs(lists[listKey]) do
        if GameSetupUI_XmlSafe(entry) == value then picks[name] = i end
    end
    GameSetupUI_ShowListPicks()
end

-- Shows the chosen map on everyone's dropdown. (A dropdown's own click only
-- changes the clicking player's screen.) "value" is the 0-based option index,
-- and option 0 is the placeholder, so map i is option i.
function GameSetupUI_ShowMap()
    UI.setAttribute(MAP_DROPDOWN_ID, "value", mapChoice or 0)
end

-- The Map dropdown. TTS passes the chosen option's text.
function GameSetupUI_OnMap(player, value, elementId)
    if not GameSetupUI_CanUse(player) then
        GameSetupUI_ShowMap()   -- undo a spectator's change
        return
    end
    mapChoice = nil
    for i, map in ipairs(mapOptions) do
        if map.label == value then mapChoice = i end
    end
    GameSetupUI_ShowMap()
    if mapChoice ~= nil then
        broadcastToAll(player.steam_name .. " chose the map " .. value .. ".")
    end
end

------------- SET MAP ----------------------
-- Set Map does what dropping a map bag on Map Manager's "Drop Bag Here" does, with
-- a COPY of the chosen bag. Map Manager uses up the bag it is given (it empties it
-- onto the table, renames it tras_h and later destroys it), so the original must
-- stay in the Map Collection bag.
--
-- The copy is made from the collection's saved data (getData), so the original never
-- leaves the bag. It keeps the GUIDs of the map pieces inside it, which Map Manager
-- needs: each piece's placement line in the bag's script is found by its GUID.
-- The copy appears just above Map Manager and falls onto it, so Map Manager's own
-- drop handling runs exactly as for a bag dropped by hand (including taking any
-- map already on the table off first).

local MAP_MANAGER_GUID = "2d647a"
local MAP_DROP_HEIGHT  = 3   -- how far above Map Manager the copy appears

function GameSetupUI_OnSetMap(player)
    if not GameSetupUI_CanUse(player) then return end

    -- Randomize ticked: pick a map at random and show it in the dropdown first.
    local isRandom = random.Map and #mapOptions > 0
    if isRandom then
        mapChoice = math.random(#mapOptions)
        GameSetupUI_ShowMap()
    end

    local map = mapOptions[mapChoice or 0]
    if map == nil then
        broadcastToColor("Choose a map from the Map list first.", player.color, Color.red)
        return
    end

    local collection = getObjectFromGUID(MAP_COLLECTION_GUID)
    if collection == nil then
        broadcastToAll("Game Setup: Map Collection bag (" .. MAP_COLLECTION_GUID .. ") not found.", Color.red)
        return
    end
    local mapManager = getObjectFromGUID(MAP_MANAGER_GUID)
    if mapManager == nil then
        broadcastToAll("Game Setup: Map Manager (" .. MAP_MANAGER_GUID .. ") not found.", Color.red)
        return
    end

    local bagData = GameSetupUI_FindMapBagData(collection, map)
    if bagData == nil then
        broadcastToAll("Game Setup: " .. map.label .. " is no longer in the Map Collection bag.", Color.red)
        return
    end

    bagData.Locked = false   -- it has to fall onto Map Manager
    spawnObjectData({
        data     = bagData,
        position = mapManager.getPosition() + Vector(0, MAP_DROP_HEIGHT, 0),
        rotation = Vector(0, 0, 0),
    })
    broadcastToAll(player.steam_name .. " set " .. (isRandom and "a random map: " or "the map ") .. map.label .. ".")
end

-- The saved data of `map`'s bag inside the collection (a fresh copy, safe to
-- change), found by GUID, or by name if the GUID has changed. nil if it's gone.
function GameSetupUI_FindMapBagData(collection, map)
    local contents = collection.getData().ContainedObjects or {}
    for _, data in ipairs(contents) do
        if data.GUID == map.guid then return data end
    end
    for _, data in ipairs(contents) do
        if data.Nickname == map.name then return data end
    end
    return nil
end

------------- CLEAR MAP --------------------
-- Takes the map off the table with Map Manager's own trash button (btnTrash): it
-- destroys the placed pieces and the used-up copy of the bag. The original bag
-- never left the Map Collection bag, so there is nothing to put back.

function GameSetupUI_OnClearMap(player)
    if not GameSetupUI_CanUse(player) then return end

    local mapManager = getObjectFromGUID(MAP_MANAGER_GUID)
    if mapManager == nil then
        broadcastToAll("Game Setup: Map Manager (" .. MAP_MANAGER_GUID .. ") not found.", Color.red)
        return
    end

    -- Map Manager keeps the used-up copy's GUID in its variable bb while a map is
    -- down. Without one, btnTrash would quietly do nothing, so say so instead.
    if mapManager.getVar("bb") == nil then
        broadcastToColor("There is no map on the table to clear.", player.color, Color.red)
        return
    end

    -- If Map Manager is still busy laying a map out, btnTrash says so in chat itself
    -- and keeps the map. It empties bb only when it really clears, so check again.
    mapManager.call("btnTrash")
    if mapManager.getVar("bb") == nil then
        broadcastToAll(player.steam_name .. " cleared the map.")
    end
end
