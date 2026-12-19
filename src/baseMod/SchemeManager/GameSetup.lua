--Color information for button text (r,g,b, values of 0-1)
buttonFontColor = {0,0,0}
--Color information for button background
buttonColor = {1,1,1}
--Change scale of button (Avoid changing if possible)
buttonScale = {0.1,0.1,0.1}

disableSave = true

-- Each Gaining Grounds season's strategies and schemes.
--   strategies    names of the cards in "<GG> Strategy Deck"
--   scheme_names  what the pickers show
--   schemes       names of the cards in "Red/Blue <GG> Scheme Deck" (same order as scheme_names)
-- The Global pop-up (GameSetupUI.lua) asks for these through get_season_lists(), so this
-- is the only copy. The next-scheme tables live in SchemeManager.lua (NEXT_SCHEMES).
local SEASONS = {
    GG0 = {
        strategies = {"Boundary Dispute","Informants","Plant Explosives","Recover Evidence"},
        scheme_names = {"Assassinate","Breakthrough","Scout the Rooftops","Ensnare","Detonate Charges",
        "Frame Job","Take the Highground","Search the Area","Light the Beacons","Harness the LeyLine",
        "Runic Binding","Make it Look Like An Accident","Public Demonstration","Leave Your Mark","Reshape the Land"},
        schemes = {"Assassinate","Breakthrough","ScouttheRooftops","Ensnare","DetonateCharges",
        "FrameJob","TaketheHighground","SearchtheArea","LighttheBeacons","HarnesstheLeyLine",
        "RunicBinding","MakeitLookLikeAnAccident","PublicDemonstration","LeaveYourMark","ReshapeTheLand"},
    },
    GG1 = {
        strategies = {"Aetheric Conduit","Greased Pigs","Head Hunter","Map The Area","Stuff The Ballots","Turf War"},
        -- GG1's card names are the titles themselves, so both lists are the same.
        scheme_names = {"Awaken Power","Breakthrough","Caught Red-Handed","Frame Job","Get The Drop On Em",
        "Lay The Bait","Leave Your Mark","Make It Look Like An Accident","Make Sure They're Not Found",
        "Organ Retrieval","Plant Evidence","Public Demonstration","Pure Spite","Reconnaissance",
        "Reshape The Land","Runic Binding","Stake A Claim","Supply Cache","Take The High Ground",
        "Undercover Agent","Watch Them Burn"},
    },
}
SEASONS.GG1.schemes = SEASONS.GG1.scheme_names

-- The season picked when the mod loads. Must match the dropdown's starting option
-- (gsSeason in Global.-1.xml) and DEFAULT_SEASON in GameSetupUI.lua.
local DEFAULT_SEASON = "GG1"

local defaultstate = {

    scheme_names = SEASONS[DEFAULT_SEASON].scheme_names,
    schemes      = SEASONS[DEFAULT_SEASON].schemes,
    strategies   = SEASONS[DEFAULT_SEASON].strategies,
    deployment = {"Corner","Wedge","Standard","Flank"},
    players = {"Blue","Red"},
    -- Which Gaining Grounds season Start sets up: its lists above, and its decks,
    -- which Start takes out of that season's bag. Changed by set_season_from_ui.
    gg = DEFAULT_SEASON,
    game_setup = true,
    deploy_state = false,
    strategy_selected = 1,
    schemes_selected = {1,2,3},
    deployment_selected = 1,
    start_button={
                pos = {0,0.1,-1.2},
                height = 1400,
                width = 1400*3,
                label = "Start"
            },
    deploy_button={
                pos = {0,0.1,1.45},
                height = 1400,
                width = 1400*5,
                label = "Rotate Deployment"
            },
    hide_deploy={
                pos = {1.25,0.1,1.45},
                height = 1400,
                width = 1400*3,
                label = "Hide/Reveal"
            },
    checkbox={
            {
                pos = {-0.10,0.1,-0.4},
                size = 600,
                state = false
            },
            {
                pos = {-0.10,0.1,-0.05},
                size = 600,
                state = false
            },
            {
                pos = {-0.10,0.1,0.85},
                size = 600,
                state = false
            }     
        },
    toggle_deploy={
            pos = {-1,0.1,1},
            size = 800
        },
    toggle_strat={
            pos = {-1,0.1,-0.25},
            size = 800
        },
    toggle_schemes={
            {
                pos = {-1,0.1,0.15},
                size = 800
            },
            {
                pos = {-1,0.1,0.40},
                size = 800
            },
            {
                pos = {-1,0.1,0.65},
                size = 800
            }
        }
}

-- Index of each picker/checkbox button (TTS numbers buttons 0,1,2... in the order
-- they're created), so refreshPanel() can relabel them.
local panelButtons = { checkbox = {}, scheme = {} }

--Save function
    function updateSave()
        saved_data = JSON.encode(state)
        if disableSave==true then saved_data="" end
        self.script_state = saved_data
    end
    
--Startup procedure
    function onload(saved_data)
        if disableSave==true then saved_data="" end
        if saved_data ~= "" then
            local loaded_data = JSON.decode(saved_data)
            state = loaded_data
        else
            state = defaultstate
        end


        spawnedButtonCount = 0
        bmanager = getObjectFromGUID("b1938a")
        rmanager = getObjectFromGUID("47995f")
        menumanager = getObjectFromGUID("15fc7f")
        boundaryDispute = getObjectFromGUID("f26c14")
        recoverEvidence = getObjectFromGUID("8e625b")
        createCheckbox()
        createDeployToggle()
        createStrategyToggle()
        createSchemeToggle()
        createStartButton()
        createDeployButton()
        createHideDeployButton()
    end

    function createStartButton()
        data = state.start_button
        --Sets up reference function
        local funcName = "setup"
        local func = function() setup_game() end
        self.setVar(funcName, func)
        
        --Creates button and counts it
        self.createButton({
            label=data.label, click_function=funcName, function_owner=self,
            position=data.pos, height=data.height, width=data.width,
            font_size=data.height, scale=buttonScale,
            color=buttonColor, font_color=buttonFontColor
        })
    end

    function createDeployButton()
        data = state.deploy_button
        --Sets up reference function
        local funcName = "rotate"
        local func = function() rotate_deploy() end
        self.setVar(funcName, func)
        
        --Creates button and counts it
        self.createButton({
            label=data.label, click_function=funcName, function_owner=self,
            position=data.pos, height=data.height, width=data.width,
            font_size=data.height, scale=buttonScale,
            color=buttonColor, font_color=buttonFontColor
        })
    end
    
    function createHideDeployButton()
        data = state.hide_deploy
        --Sets up reference function
        local funcName = "hide"
        local func = function() hide_deploy() end
        self.setVar(funcName, func)
        
        --Creates button and counts it
        self.createButton({
            label=data.label, click_function=funcName, function_owner=self,
            position=data.pos, height=data.height, width=data.width,
            font_size=data.height, scale=buttonScale,
            color=buttonColor, font_color=buttonFontColor
        })
    end

    function createCheckbox()
        for i, data in pairs(state.checkbox) do 
            --Sets up reference function
            local buttonNumber = spawnedButtonCount
            panelButtons.checkbox[i] = buttonNumber
            local funcName = "checkbox"..i
            local func = function() click_checkbox(i, buttonNumber) end
            self.setVar(funcName, func)
            --Sets up labels
            local label = ""
            if data.state==true then label=string.char(10008) end
            --Creates button and counts it
            self.createButton({
                label=label, click_function=funcName, function_owner=self,
                position=data.pos, height=data.size, width=data.size,
                font_size=data.size, scale=buttonScale,
                color=buttonColor, font_color=buttonFontColor
            })
            spawnedButtonCount = spawnedButtonCount + 1
        end
    end

    function click_checkbox(tableIndex, buttonIndex)
        if state.checkbox[tableIndex].state == true then
            state.checkbox[tableIndex].state = false
            self.editButton({index=buttonIndex, label=""})
        else
            state.checkbox[tableIndex].state = true
            self.editButton({index=buttonIndex, label=string.char(10008)})
        end
        updateSave()
    end

    function createStrategyToggle()
        data = state.toggle_strat
        --Sets up reference function
        local buttonNumber = spawnedButtonCount
        panelButtons.strategy = buttonNumber
        local funcName = "toggle_strat"
        local func = function() toggle_strategy(buttonNumber) end
        self.setVar(funcName, func)
        --Sets up label
        local label = state.strategies[state.strategy_selected]
        --Creates button and counts it
        self.createButton({
            label=label, click_function=funcName, function_owner=self,
            position=data.pos, height=data.size, width=data.size*7,
            font_size=data.size*0.6, scale=buttonScale,
            color=buttonColor, font_color=buttonFontColor
        })
        spawnedButtonCount = spawnedButtonCount + 1
    end

    function toggle_strategy(buttonIndex)
        local index = state.strategy_selected + 1
        if index > # (state.strategies) then state.strategy_selected = 1
        else state.strategy_selected = index end

        self.editButton({index=buttonIndex, label=state.strategies[state.strategy_selected]})
        updateSave()
    end

    function createSchemeToggle()
        for i, data in pairs(state.toggle_schemes) do
             --Sets up reference function
            local buttonNumber = spawnedButtonCount
            panelButtons.scheme[i] = buttonNumber
            local funcName = "toggle"..i
            local func = function() toggle_scheme(i, buttonNumber) end
            self.setVar(funcName, func)
            --Sets up label
            local label = state.scheme_names[state.schemes_selected[i]]
            --Creates button and counts it
            self.createButton({
                label=label, click_function=funcName, function_owner=self,
                position=data.pos, height=data.size, width=data.size*7,
                font_size=data.size*0.6, scale=buttonScale,
                color=buttonColor, font_color=buttonFontColor
            })
            spawnedButtonCount = spawnedButtonCount + 1
        end
    end

    function toggle_scheme(table_index, buttonIndex)
        local index = state.schemes_selected[table_index]  + 1
        if index > # (state.scheme_names) then state.schemes_selected[table_index]  = 1
        else state.schemes_selected[table_index]  = index end
        
        self.editButton({index=buttonIndex, label=state.scheme_names[state.schemes_selected[table_index]]})
        updateSave()
    end

    function createDeployToggle()
        data = state.toggle_deploy
        --Sets up reference function
        local buttonNumber = spawnedButtonCount
        panelButtons.deploy = buttonNumber
        local funcName = "toggle_de"
        local func = function() toggle_deploy(buttonNumber) end
        self.setVar(funcName, func)
        --Sets up label
        local label = state.deployment[state.deployment_selected]
        --Creates button and counts it
        self.createButton({
            label=label, click_function=funcName, function_owner=self,
            position=data.pos, height=data.size, width=data.size*7,
            font_size=data.size*0.6, scale=buttonScale,
            color=buttonColor, font_color=buttonFontColor
        })
        spawnedButtonCount = spawnedButtonCount + 1
    end

    function toggle_deploy(buttonIndex)
        local index = state.deployment_selected + 1
        if index > # (state.deployment) then state.deployment_selected = 1
        else state.deployment_selected = index end

        self.editButton({index=buttonIndex, label=state.deployment[state.deployment_selected]})
        updateSave()
    end

    function rotate_deploy()

        menumanager.call("RotateDeployment")
    
    end

    function hide_deploy()
        -- Ask Menu Manager whether a deployment is really showing. Our own flag starts
        -- "hidden" on every load, but the overlay is now shown by default (and Menu
        -- Manager's top-right button can change it too).
        local current = menumanager.call("GetDeployment")
        if current ~= nil then state.deploy_state = (current.mode ~= 0) end

        if state.deploy_state == true then
            menumanager.call("ChangeModeDeployment", 0)
            state.deploy_state = false
        else 
            menumanager.call("ChangeModeDeployment", state.deployment_selected)
            state.deploy_state = true
        end

    end

    function setup_game()

        math.randomseed(os.time())

        local selected = nil
        local deployment = nil
        local strategy = nil
        local attacker = state.players[math.random(2)]
        -- A real copy: shuffling state.schemes itself would scramble which card
        -- each scheme picker deals from then on.
        local copy = {}
        for i, name in ipairs(state.schemes) do copy[i] = name end

        --Parse form settings

        if state.checkbox[1].state == true then strategy = state.strategies[math.random(#state.strategies)]
        else strategy = state.strategies[state.strategy_selected]
        end

        if state.checkbox[2].state == true then 
            for i = #copy, 2, -1 do
                local j = math.random(i)
                copy[i], copy[j] = copy[j], copy[i]
            end
            selected = {copy[1], copy[2], copy[3]}
        else
            selected = {state.schemes[state.schemes_selected[1]], state.schemes[state.schemes_selected[2]], state.schemes[state.schemes_selected[3]]}
        end

        if state.checkbox[3].state == true then 
            local value = math.random(#state.deployment)
            deployment = state.deployment[value]
            state.deployment_selected = value
            refreshPanel()   -- show the rolled deployment on the picker
        else
            deployment = state.deployment[state.deployment_selected]
        end

        --Setup Deployment 

        local deployIdx = getIndexOfItem(state.deployment, deployment)
        menumanager.call("ChangeModeDeployment", deployIdx)
        state.deploy_state = true

        --Setup Strategy markers

        setupStrategy(strategy)

        --Put a copy of the strategy card by the ROUND counter. The strategy deck itself
        --stays in its season's bag, so players can look through the other strategies.

        local gg = state.gg
        spawnStrategyCopy(strategy, gg)

        --Put this season's two scheme decks out, then, once they have landed, tell each
        --Scheme Manager which deck to use and deal its options.

        placeSeasonDecks(gg, function(placed)
            if placed.Blue then
                bmanager.call("set_scheme_deck", {guid = placed.Blue, gg = gg})
                bmanager.call("set_startingschemes", {selected})
            end
            if placed.Red then
                rmanager.call("set_scheme_deck", {guid = placed.Red, gg = gg})
                rmanager.call("set_startingschemes", {selected})
            end
        end)

        --Broadcast Game Setup

        broadcastToAll("Deployment is: "..deployment) 
        broadcastToAll("Strategy is: "..strategy)
        broadcastToAll("Attacker is: "..attacker)

        -- The Global pop-up uses this to show the deployment that was used.
        return state.deployment_selected
    end

    -- Switches the strategy and scheme lists to season `gg` ("GG0", "GG1") and goes
    -- back to the first strategy and the first three schemes. Unknown seasons are ignored.
    local function applySeason(gg)
        local season = SEASONS[gg]
        if season == nil then return end
        state.gg               = gg
        state.strategies       = season.strategies
        state.scheme_names     = season.scheme_names
        state.schemes          = season.schemes
        state.strategy_selected = 1
        state.schemes_selected  = {1, 2, 3}
    end

    -- The lists the pop-up's pickers step through, for season params.gg (or the
    -- current season). Returns { gg = "GG1", strategies = {...}, schemes = {...} }.
    function get_season_lists(params)
        local gg = (params and params.gg) or state.gg
        local season = SEASONS[gg]
        if season == nil then return nil end
        return { gg = gg, strategies = season.strategies, schemes = season.scheme_names }
    end

    -- Called by the pop-up's season dropdown. params = { gg = "GG1" }.
    -- Switches the panel's lists too, and returns the same as get_season_lists.
    function set_season_from_ui(params)
        applySeason(params.gg)
        refreshPanel()
        return get_season_lists({ gg = state.gg })
    end

    -- Called by the Global Game Setup pop-up (src/baseMod/GameSetupUI.lua) when its
    -- Start is pressed. choices = { gg = "GG1", deployment = n, strategy = n, schemes = {n,n,n},
    -- random = { deployment = bool, strategy = bool, schemes = bool } }, where each n
    -- is a position in this script's lists. The choices go onto the panel, then the
    -- panel's own Start runs, so both always set up the game the same way.
    -- Returns the deployment position used.
    function setup_from_ui(choices)
        if choices.gg and choices.gg ~= state.gg then applySeason(choices.gg) end
        state.deployment_selected = choices.deployment
        state.strategy_selected   = choices.strategy
        state.schemes_selected    = { choices.schemes[1], choices.schemes[2], choices.schemes[3] }
        state.checkbox[1].state   = choices.random.strategy == true
        state.checkbox[2].state   = choices.random.schemes == true
        state.checkbox[3].state   = choices.random.deployment == true
        refreshPanel()
        return setup_game()
    end

    -- Called by the pop-up's Hide/Reveal. params = { deployment = n }.
    function toggle_deploy_from_ui(params)
        state.deployment_selected = params.deployment
        refreshPanel()
        hide_deploy()
    end

    -- Called by the pop-up when its deployment Prev/Next is clicked: show that
    -- deployment on the table straight away (keeping the current rotation).
    -- params = { deployment = n }.
    function show_deploy_from_ui(params)
        state.deployment_selected = params.deployment
        refreshPanel()
        menumanager.call("ChangeModeDeployment", state.deployment_selected)
        state.deploy_state = true
    end

    -- The two scheme decks the Scheme Managers copy cards from. Never deleted by reset.
    local SCHEME_DECK_GUIDS = { ["0e2d1d"] = true, ["45bdbf"] = true }

    -- Name every strategy marker has: they all come out of the
    -- "Strategy Marker" bag (b469ee), whose one token is named "Strategy".
    local STRATEGY_MARKER_NAME = "Strategy"

    -- True if `deck` holds only cards whose names are in `names`.
    local function deckOnlyHolds(deck, names)
        for _, card in ipairs(deck.getObjects()) do
            if not names[card.name] then return false end
        end
        return true
    end

    ---------------------------------------------------------------------------
    -- Decks per season (GG0, GG1, ...).
    -- Each season's bag holds three decks, found by name:
    --   "Red <GG> Scheme Deck", "Blue <GG> Scheme Deck" and "<GG> Strategy Deck".
    -- Start takes the chosen season's two scheme decks out onto the spots below;
    -- Reset (or a Start with another season) puts them back in their bag.
    -- The strategy deck stays in the bag: Start only copies a card from it.
    ---------------------------------------------------------------------------

    -- The bag each season's decks are kept in.
    local GG_BAGS = { GG0 = "15adf5", GG1 = "df65cf" }

    -- Where each scheme deck sits during a game, keyed by its "kind" (Red, Blue).
    --   Red/Blue: read on 2026-12-13 from the placeholder decks 45bdbf and d9bd7e,
    --     which rested at y 0.855. They drop from a little above (lift), so a thicker
    --     deck doesn't appear partly inside the table.
    local DECK_SPOTS = {
        Red      = { position = {  26.501,  0.855,   23.108 }, rotation = { 0,  90,   0 }, lift = 0.5 },
        Blue     = { position = { -26.935,  0.855,   23.403 }, rotation = { 0, 270,   0 }, lift = 0.5 },
    }

    local function deckDropPosition(kind)
        local spot = DECK_SPOTS[kind]
        local p = spot.position
        return { p[1], p[2] + spot.lift, p[3] }
    end

    -- The deck name for a kind and season: ("Red", "GG1") -> "Red GG1 Scheme Deck",
    -- ("Strategy", "GG1") -> "GG1 Strategy Deck".
    local function seasonDeckName(kind, gg)
        if kind == "Strategy" then return gg .. " Strategy Deck" end
        return kind .. " " .. gg .. " Scheme Deck"
    end

    -- The reverse: "Red GG1 Scheme Deck" -> "Red", "GG1"; "GG1 Strategy Deck" ->
    -- "Strategy", "GG1". Any other name -> nil (e.g. the bags' spare "GG1 Scheme Deck").
    local function parseSeasonDeckName(name)
        local color, gg = string.match(name or "", "^(%a+) (GG%d+) Scheme Deck$")
        if color and DECK_SPOTS[color] and GG_BAGS[gg] then return color, gg end
        gg = string.match(name or "", "^(GG%d+) Strategy Deck$")
        if gg and GG_BAGS[gg] then return "Strategy", gg end
        return nil
    end

    -- Puts a season's deck back into that season's bag. True if it worked.
    local function returnDeckToBag(deck, gg)
        local bag = getObjectFromGUID(GG_BAGS[gg])
        if bag == nil then
            broadcastToAll("Game Setup: can't find the " .. gg .. " bag (" .. GG_BAGS[gg]
                .. ") to put " .. deck.getName() .. " back.", {1, 0.4, 0.4})
            return false
        end
        bag.putObject(deck)
        return true
    end

    -- Moves a deck onto its spot.
    local function putOnSpot(deck, kind)
        local spot = DECK_SPOTS[kind]
        deck.setPosition(deckDropPosition(kind))
        deck.setRotation(spot.rotation)
    end

    -- Puts the Red and Blue scheme decks of season `gg` on their spots, then calls
    -- onPlaced({ Red = deckGUID, Blue = deckGUID }) once both are out.
    --   * A deck of this season already on the table is moved to its spot and reused
    --     (so pressing Start twice doesn't take a second copy).
    --   * A deck of another season on the table goes back into its own bag.
    --   * A strategy deck hidden under the table (Start used to put it there) goes back
    --     into its bag. One a player has out to read is left alone until Reset.
    --   * The rest are taken out of this season's bag. Taking an object out of a bag
    --     takes a frame or two, so onPlaced waits for every deck to arrive.
    -- A missing bag or deck is reported in chat; its entry is left out of `placed`.
    function placeSeasonDecks(gg, onPlaced)
        local placed  = {}   -- kind -> GUID of the deck now on its spot
        local waiting = 0    -- decks still coming out of the bag

        for _, obj in ipairs(getObjects()) do
            if obj.type == "Deck" then
                local kind, deckGG = parseSeasonDeckName(obj.getName())
                if kind == "Strategy" then
                    if obj.getPosition().y < 0 then
                        obj.setLock(false)
                        returnDeckToBag(obj, deckGG)
                    end
                elseif kind then
                    if deckGG == gg and placed[kind] == nil then
                        putOnSpot(obj, kind)
                        placed[kind] = obj.getGUID()
                    else
                        returnDeckToBag(obj, deckGG)
                    end
                end
            end
        end

        local bag = getObjectFromGUID(GG_BAGS[gg] or "")
        for kind, spot in pairs(DECK_SPOTS) do
            if placed[kind] == nil then
                local wanted = seasonDeckName(kind, gg)
                local entry = nil
                if bag ~= nil then
                    for _, item in ipairs(bag.getObjects()) do
                        if item.name == wanted then entry = item break end
                    end
                end

                if entry == nil then
                    broadcastToAll("Game Setup: \"" .. wanted .. "\" isn't in the " .. gg
                        .. " bag (" .. tostring(GG_BAGS[gg]) .. "), so it can't be dealt from.", {1, 0.4, 0.4})
                else
                    waiting = waiting + 1
                    local taken = bag.takeObject({
                        guid      = entry.guid,
                        position  = deckDropPosition(kind),
                        rotation  = spot.rotation,
                        smooth    = false,
                        callback_function = function(deck)
                            putOnSpot(deck, kind)
                            placed[kind] = deck.getGUID()
                            waiting = waiting - 1
                            if waiting == 0 then onPlaced(placed) end
                        end
                    })
                    if taken == nil then
                        waiting = waiting - 1
                    end
                end
            end
        end

        -- Nothing had to come out of the bag: carry on straight away.
        if waiting == 0 then onPlaced(placed) end
    end

    -- Frames Reset waits after putting strategy cards into their deck before it bags
    -- the decks, so each card is inside its deck before the deck goes away.
    local RESET_BAG_DELAY_FRAMES = 30

    -- Called by the pop-up's Reset. Undoes what Start (and play since) put out,
    -- for either season:
    --   * strategy card copy       -> deleted (the original never left its deck)
    --   * loose original strategy cards (older games dealt those) -> back into their season's deck
    --   * scheme cards             -> deleted (the Scheme Managers deal copies; the decks keep the originals)
    --   * strategy markers         -> deleted
    --   * the season decks         -> back into their season's bag (a moment later, see above)
    --   * deployment overlay       -> hidden
    --   * both Scheme Managers     -> forget their deck, options and chosen scheme
    -- The picks on the panel and pop-up are kept, so the same game can be set up again.
    function reset_game()
        -- Names from every season, so the other season's cards are cleaned up too.
        local strategyNames, schemeNames, strategySeason = {}, {}, {}
        for gg, season in pairs(SEASONS) do
            for _, n in ipairs(season.strategies) do
                strategyNames[n] = true
                strategySeason[n] = gg      -- card name -> its season
            end
            for _, n in ipairs(season.schemes) do schemeNames[n] = true end
        end

        local returned, copies, cards, markers, missing = 0, 0, 0, 0, 0
        local seasonDecks    = {}   -- { {deck = obj, gg = "GG1"}, ... } to bag at the end
        local strategyDecks  = {}   -- gg -> that season's strategy deck on the table
        local strategyCards  = {}   -- strategy cards to put back once the decks are known

        for _, obj in ipairs(getObjects()) do
            local name = obj.getName()
            local kind, deckGG = parseSeasonDeckName(name)
            if isStrategyCopy(obj) then
                destroyObject(obj)
                copies = copies + 1
            elseif obj.type == "Deck" and kind then
                table.insert(seasonDecks, { deck = obj, gg = deckGG })
                if kind == "Strategy" then strategyDecks[deckGG] = obj end
            elseif obj.type == "Card" and strategyNames[name] then
                table.insert(strategyCards, obj)
            elseif obj.type == "Card" and schemeNames[name] then
                destroyObject(obj)
                cards = cards + 1
            elseif obj.type == "Deck" and not SCHEME_DECK_GUIDS[obj.getGUID()]
                    and deckOnlyHolds(obj, schemeNames) then
                -- Scheme card copies a player stacked into a little deck of their own.
                destroyObject(obj)
                cards = cards + 1
            elseif name == STRATEGY_MARKER_NAME then
                destroyObject(obj)
                markers = markers + 1
            end
        end

        for _, card in ipairs(strategyCards) do
            local deck = strategyDecks[strategySeason[card.getName()]]
            if deck then
                deck.putObject(card)
                returned = returned + 1
            else
                missing = missing + 1   -- its deck isn't out; the card stays on the table
            end
        end

        menumanager.call("ChangeModeDeployment", 0)
        state.deploy_state = false

        bmanager.call("reset_schemes")
        rmanager.call("reset_schemes")

        Wait.frames(function()
            local decks = 0
            for _, entry in ipairs(seasonDecks) do
                entry.deck.setLock(false)   -- an older game's hidden strategy deck is locked
                if returnDeckToBag(entry.deck, entry.gg) then decks = decks + 1 end
            end
            local message = "Game setup reset: " .. (copies + returned) .. " strategy card(s), "
                .. cards .. " scheme card(s) and " .. markers .. " strategy marker(s) removed, "
                .. decks .. " deck(s) put back in their bag."
            if missing > 0 then
                message = message .. " " .. missing .. " strategy card(s) left on the table: their deck wasn't out."
            end
            broadcastToAll(message)
        end, RESET_BAG_DELAY_FRAMES)
    end

    -- Rewrites every picker and checkbox label from state.
    function refreshPanel()
        for i, box in ipairs(state.checkbox) do
            local label = ""
            if box.state == true then label = string.char(10008) end
            self.editButton({index=panelButtons.checkbox[i], label=label})
        end
        self.editButton({index=panelButtons.deploy,   label=state.deployment[state.deployment_selected]})
        self.editButton({index=panelButtons.strategy, label=state.strategies[state.strategy_selected]})
        for i, buttonIndex in ipairs(panelButtons.scheme) do
            self.editButton({index=buttonIndex, label=state.scheme_names[state.schemes_selected[i]]})
        end
    end

    ---------------------------------------------------------------------------
    -- GG1 strategy markers.
    -- The board is 36" x 36" centred on (0, 0): world units are inches, edges at ±18
    -- (the Corner deployment's zones sit exactly on the corners at ±18).
    -- Every marker comes out of the "Strategy Marker" infinite bag (b469ee), whose one
    -- token ("Strategy") has no states, so markers start neutral. Reset deletes them
    -- by that name.
    ---------------------------------------------------------------------------

    local STRATEGY_MARKER_BAG_GUID = "b469ee"
    local MARKER_Y    = 0.9114265    -- same height the GG0 strategies use
    -- Where an edge marker's centre goes, measured from the table centre along the
    -- x or z axis (whichever the centerline reaches the edge on). Taken from the two
    -- markers the user placed by hand for a Corner deployment on 2026-12-14:
    -- 02b457 at (17.35, 17.37) and 0cb937 at (-17.41, -17.39), average 17.38.
    -- That keeps the whole marker on the mat, about 0.62" from each edge.
    local EDGE_MARKER_CENTRE = 17.38
    -- Longest to wait for a placed marker to stop moving before locking it anyway.
    local LOCK_WAIT_SECONDS = 5

    -- "The center of each table quarter": the quarters are the four 18" x 18" squares
    -- either side of the lines through the centerpoint parallel to the table edges,
    -- so their centres don't depend on the deployment.
    local QUARTER_CENTRES = { {9, 9}, {-9, 9}, {9, -9}, {-9, -9} }

    -- Which way the centerline runs at rotation 0, per Menu Manager deployment number,
    -- as players see it (the deployment image and walls, MenuManager.lua ZONE_EDGES):
    --   1 Corner, 4 Flank: the diagonal z = -x;   2 Wedge, 3 Standard: along x (z = 0).
    -- The image is drawn mirrored left-to-right, so its diagonals are the opposite of
    -- the old block overlay's (z = x). That overlay is now hidden: don't measure it.
    local CENTRELINE_AT_ZERO = { [1] = {1, -1}, [2] = {1, 0}, [3] = {1, 0}, [4] = {1, -1} }

    -- Where Greased Pigs' markers are dealt to each player: beside the table on their
    -- own side, the same spots Boundary Dispute uses (strategies/BoundaryDispute.lua).
    local PLAYER_MARKER_SPOTS = {
        Blue = { rotation = {0, -90, 0}, positions = { {-38.10101, 9}, {-38.10101, 10.5}, {-38.10101, 12} } },
        Red  = { rotation = {0,  90, 0}, positions = { { 38.10101, 9}, { 38.10101, 10.5}, { 38.10101, 12} } },
    }

    -- Turns (x, z) by whole quarter turns about the vertical axis, the way TTS turns
    -- the deployment overlay (setRotation(0, turns * 90, 0)): one turn takes (0, 1)
    -- to (1, 0). The layouts here are symmetric, so the direction never matters.
    local function turnQuarterTurns(x, z, turns)
        for _ = 1, (turns or 0) % 4 do x, z = z, -x end
        return x, z
    end

    -- Runs then() once a marker has dropped onto the table and stopped moving (or
    -- after LOCK_WAIT_SECONDS, whichever comes first). Its size is only reliable by then.
    local function whenSettled(marker, thenDo)
        Wait.condition(
            function() if marker ~= nil then thenDo(marker) end end,
            function() return marker == nil or marker.resting end,
            LOCK_WAIT_SECONDS,
            function() if marker ~= nil then thenDo(marker) end end
        )
    end

    -- Where the surface-finding rays go down, relative to a marker's centre: the
    -- centre and four points near its rim (a marker is about 0.6" in radius), so a
    -- ledge or roof edge under part of the marker still counts.
    local SURFACE_PROBES = { {0, 0}, {0.5, 0}, {-0.5, 0}, {0, 0.5}, {0, -0.5} }
    local PROBE_START_Y  = 60     -- rays start this high above the table...
    local PROBE_LENGTH   = 100    -- ...and reach this far down (well past the table)
    -- How far above the highest surface a board marker is dropped from. Small, so it
    -- lands where it's put rather than bouncing or sliding off.
    local DROP_ABOVE_SURFACE = 0.3

    -- The height of the highest thing at (x, z) under a marker's footprint: the mat,
    -- or any terrain, scenery or other object standing there. nil if nothing is hit.
    -- Scripting zones are invisible, so they're ignored.
    local function highestSurfaceY(x, z)
        local top = nil
        for _, probe in ipairs(SURFACE_PROBES) do
            local hits = Physics.cast({
                origin       = {x + probe[1], PROBE_START_Y, z + probe[2]},
                direction    = {0, -1, 0},
                type         = 1,          -- a thin ray
                max_distance = PROBE_LENGTH,
            })
            for _, hit in ipairs(hits or {}) do
                local obj = hit.hit_object
                if obj ~= nil and obj.type ~= "Scripting" then
                    if top == nil or hit.point.y > top then top = hit.point.y end
                end
            end
        end
        return top
    end

    -- Takes one marker out of the bag at (x, z).
    --   onSettled(marker): runs once it has landed and stopped moving.
    --   onBoard = true: a marker placed on the board. It's dropped just above the
    --     highest thing at that spot (so it ends up on top of any terrain and stays
    --     visible), and locked once it has settled there.
    local function placeStrategyMarker(x, z, rotation, onSettled, onBoard)
        local bag = getObjectFromGUID(STRATEGY_MARKER_BAG_GUID)
        if bag == nil then
            broadcastToAll("Game Setup: strategy marker bag (" .. STRATEGY_MARKER_BAG_GUID .. ") not found.", {1, 0.4, 0.4})
            return
        end

        local y = MARKER_Y
        if onBoard then
            local surface = highestSurfaceY(x, z)
            if surface ~= nil then y = math.max(MARKER_Y, surface + DROP_ABOVE_SURFACE) end
        end

        bag.takeObject({
            position = {x, y, z},
            rotation = rotation or {0, 0, 0},
            smooth   = false,
            callback_function = function(marker)
                if onSettled == nil and not onBoard then return end
                whenSettled(marker, function(m)
                    if onSettled then onSettled(m) end
                    if onBoard then m.setLock(true) end
                end)
            end,
        })
    end

    -- One marker on the centerpoint and one in the centre of each table quarter
    -- (Turf War, Aetheric Conduit, and part of Stuff the Ballots). Locked once placed.
    local function placeCentreAndQuarterMarkers()
        placeStrategyMarker(0, 0, nil, nil, true)
        for _, c in ipairs(QUARTER_CENTRES) do placeStrategyMarker(c[1], c[2], nil, nil, true) end
    end

    -- The direction (dx, dz) the centerline runs for the deployment that is showing,
    -- turned with it. Each is -1, 0 or 1. nil (and a chat message) if none is showing.
    local function centrelineDirection()
        local deployment = menumanager.call("GetDeployment")
        local dir = deployment and CENTRELINE_AT_ZERO[deployment.mode]
        if dir == nil then
            broadcastToAll("Game Setup: no deployment is showing, so the centerline markers"
                .. " weren't placed. Pick a deployment and press Start again.", {1, 0.4, 0.4})
            return nil
        end
        return turnQuarterTurns(dir[1], dir[2], deployment.rotation)
    end

    -- A board marker that ends up at exactly (x, z). Its height comes from the highest
    -- surface there (onBoard), so it sits on top of any terrain. Landing can nudge it
    -- sideways, so once it has settled it's put back on its X and Z, then locked.
    local function placeExactMarker(x, z)
        placeStrategyMarker(x, z, nil, function(marker)
            marker.setPosition({x, marker.getPosition().y, z})
        end, true)
    end

    -- Two markers centred on the centerline, each touching a different table edge
    -- (Stuff the Ballots). The centerline depends on the deployment and its rotation,
    -- which Menu Manager reports. On a diagonal centerline the markers end up in the
    -- two corners it runs to, touching both edges there.
    -- Returns false (and says why) if no deployment is showing.
    local function placeCentrelineEdgeMarkers()
        local dx, dz = centrelineDirection()
        if dx == nil then return false end

        -- Go along the centerline (dx, dz) until the larger of |x|, |z| reaches
        -- EDGE_MARKER_CENTRE: on a diagonal that's (±17.38, ±17.38), on a straight
        -- centerline (±17.38, 0) or (0, ±17.38). Both ends, one marker each.
        local reach = EDGE_MARKER_CENTRE / math.max(math.abs(dx), math.abs(dz))
        placeExactMarker( dx * reach,  dz * reach)
        placeExactMarker(-dx * reach, -dz * reach)
        return true
    end

    -- Deals `count` markers to each player beside the table (Greased Pigs: starting
    -- with the attacker, players take turns placing three neutral markers each).
    local function dealMarkersToPlayers(count)
        for _, spot in pairs(PLAYER_MARKER_SPOTS) do
            for i = 1, math.min(count, #spot.positions) do
                local p = spot.positions[i]
                placeStrategyMarker(p[1], p[2], spot.rotation)
            end
        end
    end

    -- A strategy marker's radius in inches (it's about 1.2" across).
    local MARKER_RADIUS = 0.6

    -- Informants (GG0): "Two centered on the centerline, each 10" to the left and right
    -- of the centerpoint." The 10" runs from the centerpoint to the NEAR EDGE of each side
    -- marker, so a 10" aura on a side marker just reaches the centerpoint. The marker's
    -- own centre is one radius further out: 10 + 0.6 = 10.6".
    local INFORMANTS_DISTANCE = 10
    local INFORMANTS_CENTRE   = INFORMANTS_DISTANCE + MARKER_RADIUS

    -- Also called by the Informants tile's own button (strategies/Informants.lua).
    function place_informants_markers()
        local dx, dz = centrelineDirection()
        if dx == nil then return false end

        placeExactMarker(0, 0)
        local reach = INFORMANTS_CENTRE / math.sqrt(dx * dx + dz * dz)
        placeExactMarker( dx * reach,  dz * reach)
        placeExactMarker(-dx * reach, -dz * reach)

        -- "Each player makes one in the center of one table quarter completely on their
        -- side of the board."
        if dx ~= 0 and dz ~= 0 then
            -- Diagonal centerline (Corner, Flank): each side has exactly one such
            -- quarter, the ones on the other diagonal.
            placeExactMarker( dz * 9, -dx * 9)
            placeExactMarker(-dz * 9,  dx * 9)
        else
            -- Straight centerline (Wedge, Standard): each side has two, so it's the
            -- player's choice. Give each player a marker beside the table.
            dealMarkersToPlayers(1)
            broadcastToAll("Informants: each player has 1 Strategy marker beside the table."
                .. " Starting with the attacker, place it in the center of a table quarter on your side.")
        end
        return true
    end

    function setupStrategy(strat)

        if strat == "Boundary Dispute" then boundaryDispute.call("setUpStrat")
            elseif strat == "Informants" then place_informants_markers()
            elseif strat == "Plant Explosives" then
                -- No markers on the board for Plant Explosives (only the strategy card is dealt).
                -- (A Plant Explosives tile, c1d250, used to place 5 locked markers here; it was
                -- removed 2026-12-13. Its script is in src_backup_2026-12-13/strategies/.)
            elseif strat == "Recover Evidence" then recoverEvidence.call("setUpStrat")

            -- GG1 (positions from the strategy cards' SETUP sections)
            elseif strat == "Turf War" or strat == "Aetheric Conduit" then
                -- Five markers: one on the centerpoint, one in the centre of each table quarter.
                placeCentreAndQuarterMarkers()
            elseif strat == "Stuff The Ballots" then
                -- Seven markers: the five above, plus two on the centerline touching the table edges.
                placeCentreAndQuarterMarkers()
                placeCentrelineEdgeMarkers()
            elseif strat == "Greased Pigs" then
                -- Players place these themselves (within 4" of the centerline), so each gets three.
                dealMarkersToPlayers(3)
                broadcastToAll("Greased Pigs: each player has 3 Strategy markers beside the table."
                    .. " Starting with the attacker, take turns placing them within 4\" of the"
                    .. " centerline, not within 4\" of another Strategy marker.")
            elseif strat == "Head Hunter" or strat == "Map The Area" then
                -- No markers at setup: these start with tokens on the models.
                local token = (strat == "Head Hunter") and "a Trophy token" or "a friendly Flag token"
                broadcastToAll(strat .. ": no markers to place. After deployment, every non-peon model gains "
                    .. token .. ".")
            else
                broadcastToAll("No automatic marker setup for " .. strat .. " yet: set it up from the card.")
        end

    end


    function deleteSelf()
        Wait.frames(function() destroyObject(self) end, 1)
    end

    function getIndexOfItem(tbl, item)
        for idx, value in ipairs(tbl) do
            if value == item then
                return idx
            end
        end
        return nil  
    end

    ---------------------------------------------------------------------------
    -- The strategy card on show: a COPY of the chosen card, beside the ROUND counter.
    -- Start used to take the original out of its deck; pressing Start again without a
    -- Reset then stacked the originals into a pile that never went back.
    ---------------------------------------------------------------------------

    -- Left of the Clear Activations button, between the trackers and the board (whose
    -- edge is at z 18). Dropped from just above the table. Turned to read from the
    -- same side as the ROUND and VP counters.
    local STRATEGY_COPY_SPOT = { position = { -4.8, 1.2, 21.3 }, rotation = { 0, 180, 0 } }

    -- Written in the copy's GM Notes, which are saved with it, so Reset still knows it
    -- after a reload and never mistakes an original card for the copy.
    local STRATEGY_COPY_MARK = "GameSetup strategy copy"

    function isStrategyCopy(obj)
        return obj.getGMNotes() == STRATEGY_COPY_MARK
    end

    -- The saved data of the card called `cardName` in a deck's saved data, or nil.
    local function cardDataIn(deckData, cardName)
        for _, data in ipairs(deckData.ContainedObjects or {}) do
            if data.Nickname == cardName then return data end
        end
        return nil
    end

    -- Reads the season's strategy deck where it is, inside its bag (getData includes
    -- what's in it), so nothing has to come out. If it isn't there (e.g. a player has
    -- the deck out to read), looks in every deck on the table.
    local function findStrategyCardData(cardName, gg)
        local bag = getObjectFromGUID(GG_BAGS[gg] or "")
        local wanted = seasonDeckName("Strategy", gg)
        for _, item in ipairs(bag and bag.getData().ContainedObjects or {}) do
            if item.Nickname == wanted then
                local data = cardDataIn(item, cardName)
                if data then return data end
            end
        end
        for _, obj in ipairs(getObjects()) do
            if obj.type == "Deck" then
                local data = cardDataIn(obj.getData(), cardName)
                if data then return data end
            end
        end
        return nil
    end

    -- Puts a copy of the strategy card on its spot, replacing any earlier copy.
    function spawnStrategyCopy(cardName, gg)
        for _, obj in ipairs(getObjects()) do
            if isStrategyCopy(obj) then destroyObject(obj) end
        end

        local data = findStrategyCardData(cardName, gg)
        if data == nil then
            broadcastToAll("Game Setup: the " .. cardName .. " card isn't in any deck, so it can't be shown.", {1, 0.4, 0.4})
            return
        end
        data.GMNotes = STRATEGY_COPY_MARK
        data.Locked  = false   -- it drops onto the table first, then gets locked
        spawnObjectData({
            data     = data,
            position = STRATEGY_COPY_SPOT.position,
            rotation = STRATEGY_COPY_SPOT.rotation,
            callback_function = function(card)
                whenSettled(card, function(c) c.setLock(true) end)
            end
        })
    end
