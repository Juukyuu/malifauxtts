schemes = {"Assassinate","Breakthrough","ScouttheRooftops","Ensnare","DetonateCharges",
"FrameJob","TaketheHighground","SearchtheArea","LighttheBeacons","HarnesstheLeyLine",
"RunicBinding","MakeitLookLikeAnAccident","PublicDemonstration","LeaveYourMark","ReshapeTheLand"}

--Color information for button text (r,g,b, values of 0-1)
buttonFontColor = {0,0,0}
--Color information for button background
buttonColor = {1,1,1}
--Change scale of button (Avoid changing if possible)
buttonScale = {0.1,0.1,0.1}

disableSave = false
local objLib={
    blueSchemeDeck="0e2d1d",
    blueSchemeManager="b1938a",
    blueSchemePanel="420546",
    blueSchemeReveal="61fe0d",
    blueSchemeTracker="a1873a",
    blueOptionsTag="b_option",
    blueRevealTag="b_reveal",
    redSchemeDeck="45bdbf",
    redSchemeManager="47995f",
    redSchemePanel="725c42",
    redSchemeReveal="e2578a",
    redSchemeTracker="a687eb",
    redOptionsTag="r_option",
    redRevealTag="r_reveal",
}
-- Which schemes each scheme leads to, per Gaining Grounds season. Keys and values
-- are the card names in that season's "Red/Blue <GG> Scheme Deck".
-- Kept out of `state` on purpose: state is saved with the object and would hide
-- any later change made here. (Saves from before 2026-12-14 still carry an old
-- state.schemes table; it's simply no longer read.)
-- GG1 was generated from the GG1 card PDFs and checked against the decks' card names.
local NEXT_SCHEMES = {
    GG0 = {
        Assassinate={"ScouttheRooftops","DetonateCharges","RunicBinding"},
        Breakthrough={"Assassinate","PublicDemonstration","FrameJob"},
        ScouttheRooftops={"DetonateCharges","LighttheBeacons","LeaveYourMark"},
        Ensnare={"ReshapeTheLand","SearchtheArea","FrameJob"},
        DetonateCharges={"LighttheBeacons","RunicBinding","TaketheHighground"},
        FrameJob={"PublicDemonstration","HarnesstheLeyLine","ScouttheRooftops"},
        TaketheHighground={"MakeitLookLikeAnAccident","Ensnare","SearchtheArea"},
        SearchtheArea={"Breakthrough","FrameJob","HarnesstheLeyLine"},
        LighttheBeacons={"RunicBinding","LeaveYourMark","MakeitLookLikeAnAccident"},
        HarnesstheLeyLine={"Assassinate","ScouttheRooftops","LighttheBeacons"},
        RunicBinding={"LeaveYourMark","TaketheHighground","Ensnare"},
        MakeitLookLikeAnAccident={"Ensnare","ReshapeTheLand","Breakthrough"},
        PublicDemonstration={"HarnesstheLeyLine","Assassinate","DetonateCharges"},
        LeaveYourMark={"TaketheHighground","MakeitLookLikeAnAccident","ReshapeTheLand"},
        ReshapeTheLand={"SearchtheArea","Breakthrough","PublicDemonstration"},
    },
    GG1 = {
        ["Awaken Power"] = {"Undercover Agent", "Runic Binding", "Plant Evidence"},
        ["Breakthrough"] = {"Get The Drop On Em", "Make It Look Like An Accident", "Organ Retrieval", "Frame Job"},
        ["Caught Red-Handed"] = {"Breakthrough", "Get The Drop On Em", "Take The High Ground"},
        ["Frame Job"] = {"Reconnaissance", "Make Sure They're Not Found", "Supply Cache", "Watch Them Burn"},
        ["Get The Drop On Em"] = {"Make It Look Like An Accident", "Public Demonstration", "Awaken Power", "Watch Them Burn"},
        ["Lay The Bait"] = {"Leave Your Mark", "Watch Them Burn", "Pure Spite"},
        ["Leave Your Mark"] = {"Watch Them Burn", "Pure Spite", "Frame Job"},
        ["Make It Look Like An Accident"] = {"Public Demonstration", "Frame Job", "Lay The Bait"},
        ["Make Sure They're Not Found"] = {"Reshape The Land", "Take The High Ground", "Undercover Agent"},
        ["Organ Retrieval"] = {"Awaken Power", "Undercover Agent", "Pure Spite"},
        ["Plant Evidence"] = {"Caught Red-Handed", "Breakthrough", "Reshape The Land"},
        ["Public Demonstration"] = {"Frame Job", "Reconnaissance", "Runic Binding"},
        ["Pure Spite"] = {"Plant Evidence", "Caught Red-Handed", "Make Sure They're Not Found", "Public Demonstration"},
        ["Reconnaissance"] = {"Make Sure They're Not Found", "Reshape The Land", "Stake A Claim"},
        ["Reshape The Land"] = {"Take The High Ground", "Organ Retrieval", "Leave Your Mark"},
        ["Runic Binding"] = {"Supply Cache", "Stake A Claim", "Breakthrough"},
        ["Stake A Claim"] = {"Lay The Bait", "Leave Your Mark", "Make It Look Like An Accident"},
        ["Supply Cache"] = {"Stake A Claim", "Lay The Bait", "Get The Drop On Em"},
        ["Take The High Ground"] = {"Organ Retrieval", "Awaken Power", "Public Demonstration"},
        ["Undercover Agent"] = {"Runic Binding", "Supply Cache", "Caught Red-Handed"},
        ["Watch Them Burn"] = {"Pure Spite", "Plant Evidence", "Reconnaissance"},
    },
}

-- How many option spots each side's scheme panel has (snap tags <colour>_option1..N).
-- A GG1 scheme can lead to 4. A panel set to 4 must be wide enough for 4 cards:
-- both panels got the 4-option texture on 2026-12-14 (Blue 420546 at scale x 4.399,
-- Red 725c42 at 4.731). The spots are measured from the panel's real width at load.
local OPTION_SLOTS_BY_COLOR = { blue = 4, red = 4 }

-- Where the spots go on a 4-option panel, in pixels across its 4-option texture
-- (1600 px wide, uploaded 2026-12-14). Measured from the texture:
--   CURRENT box inside:          x 46-342   -> current at its centre, 194
--   NEXT AVAILABLE box inside:   x 402-1536 -> the 4 options evenly across it
--                                             (283.5 px apart, centres below)
-- The "Option 1-4" labels sit at 517, 826, 1134, 1408; they are uneven (Option 3
-- to 4 is only 274 px), so the cards are spread evenly instead, which gives every
-- pair of cards the same, largest possible gap.
-- At load these become panel-local positions using the panel's measured width
-- (panelLocalX), so they stay right however the panel is scaled.
local FOUR_OPTION_TEXTURE = {
    width   = 1600,
    current = 194,
    options = { 543.75, 827.25, 1110.75, 1394.25 },
}

-- Bump this when FOUR_OPTION_TEXTURE changes: a panel laid out with an older
-- version gets its spots moved again (once), then hand edits are kept.
local PANEL_LAYOUT_VERSION = 2
-- The manager's option buttons when there are 4. The 3 saved ones sit at z -0.9,
-- -0.4, 0.1 (size 1500); these are the same shape at 80% (size and gaps), so 4 fit
-- between the top border and the Hidden Information box (z ~0.34) of scheme-manager.jpg.
local FOUR_OPTION_BUTTONS = {
    { label = "Option 1", pos = {-1, 0.1, -1.05}, size = 1200 },
    { label = "Option 2", pos = {-1, 0.1, -0.65}, size = 1200 },
    { label = "Option 3", pos = {-1, 0.1, -0.25}, size = 1200 },
    { label = "Option 4", pos = {-1, 0.1,  0.15}, size = 1200 },
}

-- A card counts as lying on a spot if its centre is within this distance (world
-- units, across the table). The spots are about 3.4 apart.
local SPOT_RADIUS = 1.2

local defaultstate = {
    -- The season of the deck Game Setup handed us (set_scheme_deck); picks NEXT_SCHEMES.
    gg = "GG0",
    currentscheme= "",
    currentoptions= {},
    startingschemes= {},
    buttons={
            {
                pos = {-1,0.1,-0.9},
                size = 1500,
                label = "Option 1"
            },
            {
                pos = {-1,0.1,-0.4},
                size = 1500,
                label = "Option 2"
            },
            {
                pos = {-1,0.1,0.1},
                size = 1500,
                label = "Option 3"
            }
        },
    checkbox={
            {
                pos = {1.5,0.1,-0.85},
                size = 1000,
                state = false
            },
            {
                pos = {1.5,0.1,-0.3},
                size = 1000,
                state = false
            }
        },
    textbox={
            pos       = {0,0.1,0.75},
            width     = 1100,
            height    = 200,
            font_size = 120,
            alignment = 3,
            label     = "Hidden Information",
            value     = "",
            color     = {1,1,1,0},
            font_color = {0,0,0,255}
        },
    reveal={
            pos = {1,0.1,0.1},
            size = 1500,
            label = "Reveal"
        }
    
}

local myDeck
local tracker
local tablet
local reveal
local optionTag
local revealTag
local thisColor
--Save function
function updateSave()
    saved_data = JSON.encode(state)
    if disableSave==true then saved_data="" end
    self.script_state = saved_data
end

--Startup procedure
function onload(saved_data)
    local selfName=self.getName()
    if disableSave==true then saved_data="" end
    if saved_data ~= "" then
        local loaded_data = JSON.decode(saved_data)
        state = loaded_data
    else
        state = defaultstate
    end

    spawnedButtonCount = 0
    if string.find(selfName, "Red") then
        myDeck = getObjectFromGUID(objLib.redSchemeDeck)
        tracker = getObjectFromGUID(objLib.redSchemeTracker)
        tablet = getObjectFromGUID(objLib.redSchemePanel)
        reveal = getObjectFromGUID(objLib.redSchemeReveal)
        optionTag=objLib.redOptionsTag
        revealTag=objLib.redRevealTag
        thisColor="red"
    elseif string.find(selfName, "Blue") then
        myDeck = getObjectFromGUID(objLib.blueSchemeDeck)
        tracker = getObjectFromGUID(objLib.blueSchemeTracker)
        tablet = getObjectFromGUID(objLib.blueSchemePanel)
        reveal = getObjectFromGUID(objLib.blueSchemeReveal)
        optionTag=objLib.blueOptionsTag
        revealTag=objLib.blueRevealTag
        thisColor="blue"
    end
    -- The deck Game Setup's Start handed us last (it comes out of a season bag, so
    -- its GUID isn't fixed). Survives a reload mid-game; falls back to objLib's deck.
    if state.deckGUID then
        local deck = getObjectFromGUID(state.deckGUID)
        if deck then myDeck = deck end
    end
    ensureFourOptionSpots()
    createButtons()
    createCheckbox()
    createTextbox()
    createReveal()
end

-- How many option spots this side's panel has (OPTION_SLOTS_BY_COLOR).
function optionSlotCount()
    return OPTION_SLOTS_BY_COLOR[thisColor] or 3
end

-- The panel's width in its own local units (its long side, before scaling).
-- getBoundsNormalized() measures the object as if it weren't rotated, in world
-- units, so dividing by the scale gives local units.
function panelLocalWidth()
    return tablet.getBoundsNormalized().size.x / tablet.getScale().x
end

-- Texture pixel (across the 1600 px image) -> panel local x. The image's left edge
-- is local +width/2 and its right edge -width/2 (the panel faces the player).
function panelLocalX(pixel)
    local width = panelLocalWidth()
    return width / 2 - pixel * width / FOUR_OPTION_TEXTURE.width
end

-- On a 4-option panel, put "current" and the 4 option spots where
-- FOUR_OPTION_TEXTURE says (adding <colour>_option4 if missing). Done once per
-- PANEL_LAYOUT_VERSION, remembered in state.panelLayoutVersion, so spots moved
-- by hand in TTS afterwards are kept until the layout version is bumped.
function ensureFourOptionSpots()
    if optionSlotCount() < 4 or tablet == nil then return end
    if state.panelLayoutVersion == PANEL_LAYOUT_VERSION then return end

    local snaps = tablet.getSnapPoints()
    local optionZ = nil      -- how far across the panel the option row sits
    local hasFourth = false
    for _, snap in ipairs(snaps) do
        for _, tag in ipairs(snap.tags or {}) do
            if tag == optionTag .. "4" then hasFourth = true end
            if tag == optionTag .. "1" then optionZ = snap.position.z end
        end
    end
    if not hasFourth then
        table.insert(snaps, {
            position      = Vector(0, 0.1, optionZ or 0.083),
            rotation      = Vector(0, 0, 0),
            rotation_snap = false,
            tags          = { optionTag .. "4" },
        })
    end

    for _, snap in ipairs(snaps) do
        local p = snap.position
        for _, tag in ipairs(snap.tags or {}) do
            if tag == "current_" .. thisColor then
                snap.position = Vector(panelLocalX(FOUR_OPTION_TEXTURE.current), p.y, p.z)
            end
            for i = 1, 4 do
                if tag == optionTag .. i then
                    snap.position = Vector(panelLocalX(FOUR_OPTION_TEXTURE.options[i]), p.y, p.z)
                end
            end
        end
    end
    tablet.setSnapPoints(snaps)
    state.panelLayoutVersion = PANEL_LAYOUT_VERSION
    updateSave()
end


-- The option buttons: 4 smaller ones on a 4-option panel, else the 3 saved in state.
function createButtons()
    local buttons = state.buttons
    if optionSlotCount() >= 4 then buttons = FOUR_OPTION_BUTTONS end
    for i, data in ipairs(buttons) do
        --Sets up reference function
        local buttonNumber = spawnedButtonCount
        local funcName = "scheme"..i
        local func = function() click_scheme(i) end
        self.setVar(funcName, func)
        
        --Creates button and counts it
        self.createButton({
            label=data.label, click_function=funcName, function_owner=self,
            position=data.pos, height=data.size, width=data.size*3,
            font_size=data.size, scale=buttonScale,
            color=buttonColor, font_color=buttonFontColor
        })
        spawnedButtonCount = spawnedButtonCount + 1
    end
end

function createCheckbox()
    for i, data in ipairs(state.checkbox) do
        --Sets up reference function
        local buttonNumber = spawnedButtonCount
        local funcName = "checkbox"..i
        local func = function() click_checkbox(i, buttonNumber) end
        self.setVar(funcName, func)
        --Sets up label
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

function createTextbox()
    data = state.textbox
    --Sets up reference function
    local funcName = "textbox"..1
    local func = function(_,_,val,sel) click_textbox(val,sel) end
    self.setVar(funcName, func)

    self.createInput({
        input_function = funcName,
        function_owner = self,
        alignment      = data.alignment,
        label          = data.label,
        position       = data.pos,
        width          = data.width,
        height         = data.height,
        font_size      = data.font_size,
        font_color     = data.font_color,
        color          = data.color,  
        value          = data.value,
    })
end

function createReveal()
    local data = state.reveal
    --Sets up reference function
    local funcName = "reveal"..1
    local func = function() click_reveal() end
    self.setVar(funcName, func)
    
    --Creates button and counts it
    self.createButton({
        label=data.label, click_function=funcName, function_owner=self,
        position=data.pos, height=data.size, width=data.size*3,
        font_size=data.size, scale=buttonScale,
        color=buttonColor, font_color=buttonFontColor
    })
end

function click_reveal()
    local score = 0

    if state.checkbox[1].state == true then score = score+1 end
    if state.checkbox[2].state == true then score = score+1 end

    cloneCardFromDeck(state.currentscheme, revealTag)

    if(state.textbox.value != "") then 
        broadcastToAll("Hidden Info: "..state.textbox.value, {31,136,255,255})
    end

    updateScore(score)
    updateSave()
end

function click_textbox(value, selected)
    if selected == false then
        state.textbox.value = value
        updateSave()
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

function set_startingschemes(schemes)
    state.currentoptions = schemes[1]
    clearOptionSpots(1)   -- empty every option spot first (e.g. Start pressed again)
    for i, scheme in ipairs(state.currentoptions) do
        cloneCardFromDeck(scheme, optionTag..i)
    end
end

-- Deletes the old option cards lying on option spots `from` .. last spot, before
-- new options are dealt (or to empty spots this pick doesn't use, e.g. a 4th
-- option from the previous pick when this pick only has 3).
-- Matches a single scheme card, or a little pile of them that TTS merged into a
-- deck when several landed on the same spot. Nothing else is touched.
function clearOptionSpots(from)
    if tablet == nil then return end
    local spots = {}
    for i = from, optionSlotCount() do
        local snap = findSnapPointByTag(tablet.getSnapPoints(), optionTag .. i)
        if snap then table.insert(spots, tablet.positionToWorld(snap.position)) end
    end
    if #spots == 0 then return end

    for _, obj in ipairs(getObjects()) do
        if isLooseSchemeCards(obj) then
            local p = obj.getPosition()
            for _, spot in ipairs(spots) do
                local dx, dz = p.x - spot.x, p.z - spot.z
                if dx * dx + dz * dz <= SPOT_RADIUS * SPOT_RADIUS then
                    destroyObject(obj)
                    break
                end
            end
        end
    end
end

-- True for a scheme card, or a deck made only of scheme cards, that isn't one of
-- the season scheme decks the managers deal from.
function isLooseSchemeCards(obj)
    if obj == myDeck then return false end
    if obj.type == "Deck" then
        if string.find(obj.getName(), "Scheme Deck") then return false end
        local contents = obj.getObjects()
        if #contents == 0 then return false end
        for _, card in ipairs(contents) do
            if not isSchemeCardName(card.name) then return false end
        end
        return true
    end
    -- Any other single object named after a scheme card. (Not only type "Card":
    -- a single custom card may report a different type.)
    return obj.type ~= "Bag" and obj.type ~= "Infinite" and isSchemeCardName(obj.getName())
end

-- True if `name` is a scheme card of any season (a key of NEXT_SCHEMES).
function isSchemeCardName(name)
    for _, nextBySeason in pairs(NEXT_SCHEMES) do
        if nextBySeason[name] then return true end
    end
    return false
end

-- Called by Game Setup's reset_game(): forget the scheme options and the chosen
-- scheme, so Option 1-3 and Reveal do nothing until the next Start.
-- (The scheme card copies themselves are deleted by Game Setup.)
function reset_schemes()
    state.currentoptions = {}
    state.currentscheme  = ""
    -- Reset puts the scheme deck back in its bag; the next Start hands us one again.
    state.deckGUID = nil
    myDeck = nil
    updateSave()
end

-- Called by Game Setup's Start once this player's scheme deck is on its spot.
-- params = { guid = "abc123", gg = "GG1" }. Every card this manager deals comes
-- from that deck, and the next schemes come from NEXT_SCHEMES[gg].
function set_scheme_deck(params)
    local deck = getObjectFromGUID(params.guid)
    if deck == nil then
        broadcastToAll(self.getName() .. ": can't find scheme deck " .. tostring(params.guid), {1, 0.4, 0.4})
        return
    end
    myDeck = deck
    state.deckGUID = params.guid
    if params.gg and NEXT_SCHEMES[params.gg] then state.gg = params.gg end
    updateSave()
end

function click_scheme(buttonIndex)
    local new_scheme = (state.currentoptions or {})[buttonIndex]
    if new_scheme == nil then return end   -- no options dealt yet (before Start, after Reset)

    local nextSchemes = (NEXT_SCHEMES[state.gg or "GG0"] or {})[new_scheme]
    if nextSchemes == nil then
        broadcastToAll(self.getName() .. ": no next schemes known for " .. new_scheme
            .. " in " .. tostring(state.gg) .. ".", {1, 0.4, 0.4})
        return
    end

    cloneCardFromDeck(new_scheme, "current_"..thisColor)

    -- Take the previous options off every option spot, so nothing is left over
    -- (such as a 4th option when this pick only has 3). The picked card itself
    -- goes too: a fresh copy of it was just dealt to the "current" spot.
    clearOptionSpots(1)

    -- Only as many options as the panel has spots. On a 3-spot panel, say which
    -- option wasn't dealt, so the player can still take it by hand.
    state.currentoptions = {}
    for i, scheme in ipairs(nextSchemes) do
        if i <= optionSlotCount() then
            state.currentoptions[i] = scheme
            cloneCardFromDeck(scheme, optionTag..i)
        else
            broadcastToAll(new_scheme .. " also leads to " .. scheme
                .. " (no 4th option spot on this panel yet).", thisColor == "red" and {0.9, 0.3, 0.3} or {0.3, 0.5, 1})
        end
    end

    state.currentscheme = new_scheme

    updateSave()
end


function updateScore(value)

    for i=1,value,1 do tracker.call("add_subtract", {obj, thisColor, false}) end

end

function cloneCardFromDeck(cardName, tag)

    if myDeck == nil then
        broadcastToAll(self.getName() .. ": no scheme deck yet. Press Start in Game Setup first.", {1, 0.4, 0.4})
        return
    end
    local target = tablet
    if tag == revealTag then target = reveal end

    local current_snap = findSnapPointByTag(target.getSnapPoints(), tag)
    if current_snap == nil then
        print(self.getName() .. ": no snap point tagged " .. tostring(tag) .. " on its panel.")
        return
    end

    -- Make the copy straight from the card's saved data inside the deck, rather than
    -- taking the card out, clone()-ing it and putting it back. Cloning a single
    -- custom card ("Custom Card", as every GG1 card is) made TTS flash its Custom
    -- Card import window; spawning from data doesn't, and the deck is never touched.
    for _, cardData in ipairs(myDeck.getData().ContainedObjects or {}) do
        if cardData.Nickname == cardName then
            -- Give the copy the deck's size. Cards inside a deck keep the size they
            -- had when added, which can differ from the deck's (13 GG1 cards are
            -- stored at 2.1, the decks are 1.85), and spawning from data uses it.
            -- (Taking a card out of a deck resizes it to the deck, so this never
            -- showed before.)
            local deckScale = myDeck.getScale()
            cardData.Transform = cardData.Transform or {}
            cardData.Transform.scaleX = deckScale.x
            cardData.Transform.scaleY = deckScale.y
            cardData.Transform.scaleZ = deckScale.z
            spawnObjectData({
                data     = cardData,
                -- Same as before: dropped from 2 above the spot, turned like the deck.
                position = getWorldPositionFromSnap(target, current_snap.position) + Vector(0, 2, 0),
                rotation = myDeck.getRotation(),
            })
            return
        end
    end
    print("Card "..cardName.." not found in deck!")
end

function findSnapPointByTag(snapPoints, tag)
    for _, snap in ipairs(snapPoints) do
        if snap.tags then
            for _, snapTag in ipairs(snap.tags) do
                if snapTag == tag then
                    return snap
                end
            end
        end
    end
    return nil
end

function getWorldPositionFromSnap(snapObject, snapPoint)
    local worldPos = snapObject.positionToWorld(snapPoint)
    return worldPos
end