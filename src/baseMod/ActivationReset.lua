------------- CLEAR ACTIVATIONS ---------------------
-- A 3D "Clear Activations" button on the black Go piece (BUTTON_GUID) placed
-- under the ROUND counter. Clicking it turns the Activated flag off on every
-- model on the table, so players don't have to un-flag each one by hand.
--
-- How the button works:
--   * The Go piece has NO script of its own. Buttons aren't saved with
--     objects, so every load Global adds the button to it again, with
--     function_owner = Global. Clicks then run ActivationReset_OnButton here,
--     in Global. Editing this file and doing Save & Play updates the button.
--   * On load the piece is locked (so it can't be knocked away) and named
--     "Clear Activations".
--
-- How clearing works:
--   It reuses the model's existing ModifyCondition, so no model or stat card
--   script needs to change (old models in bags keep working):
--   ModifyCondition({name="Activated", amount=-1}) lowers the flag by 1 and
--   never goes below 0, so it always ends at 0 ("not activated").
--   Only models that are actually activated are touched, so chat isn't flooded
--   with "Activated 0->0" lines. We find out by reading each model's saved
--   state (obj.script_state), which TTS fills by calling the model's onSave().
--
-- Wiring (in Global.lua):
--   require("baseMod/ActivationReset")   at the top
--   ActivationReset_Init()                in onLoad

local RESET_CLASSES  = { Model = true }                          -- RSS_Class values to clear (add Marker = true for markers)
local ALLOWED_COLORS = { Red = true, Blue = true, Black = true } -- who may press the button
local HINT_TINT      = {1, 0.8, 0.3}                             -- amber text for private messages

local BUTTON_GUID = "4fea81"   -- the black Go piece under ROUND
local ROUND_GUID  = "85c4c6"   -- the ROUND counter; the label is turned to read the same way as it

-- Button look. The button itself is see-through, so the Go piece is what you
-- see; only the label is drawn on top. The click area is sized from the piece.
local BUTTON_LABEL      = "CLEAR\nACTIVATED"
local BUTTON_FONT_SIZE  = 90
local CLICK_MARGIN      = 1.25                -- click area vs the piece's size (1.25 = 25% wider; raise if edge clicks miss)
local UNITS_PER_INCH    = 500                 -- button width/height units per inch (estimate)
local BUTTON_FONT_COLOR = {1, 1, 1}
local BUTTON_COLOR      = {0, 0, 0, 0}        -- fully transparent
local BUTTON_HOVER      = {1, 0.35, 0.12, 0.35} -- orange glow on hover
local BUTTON_PRESS      = {1, 0.35, 0.12, 0.7}

------------- CLEARING ---------------------

-- Returns true/false if we can read the model's Activated flag, or nil if we can't.
local function isActivated(obj)
    local ok, saved = pcall(function() return JSON.decode(obj.script_state) end)
    if not ok or type(saved) ~= "table" then return nil end
    local extras = saved.state and saved.state.extras
    if type(extras) ~= "table" or extras.Activated == nil then return nil end
    return extras.Activated > 0
end

-- Clears Activated on every matching object. Returns how many were cleared.
function ActivationReset_ClearAll()
    local cleared = 0
    for _, obj in ipairs(getObjects()) do
        local class = obj.getVar("RSS_Class")
        if class ~= nil and RESET_CLASSES[class] then
            -- nil = couldn't read the state: clear it anyway, to be safe.
            if isActivated(obj) ~= false then
                obj.call("ModifyCondition", { name = "Activated", amount = -1 })
                cleared = cleared + 1
            end
        end
    end
    return cleared
end

-- Click handler for the button. Object buttons pass (object, colour, alt_click).
function ActivationReset_OnButton(obj, playerColor, altClick)
    if not ALLOWED_COLORS[playerColor] then
        broadcastToColor("Only Red, Blue or Black can clear activations.", playerColor, HINT_TINT)
        return
    end
    local cleared = ActivationReset_ClearAll()
    local name = Player[playerColor].steam_name or playerColor
    printToAll(name .. " (" .. playerColor .. ") cleared activations on "
        .. cleared .. " model" .. (cleared == 1 and "" or "s") .. ".", stringColorToRGB(playerColor))
end

------------- THE BUTTON ---------------------

-- Puts the button on the piece. Safe to call more than once.
local function addButton(piece)
    piece.clearButtons()
    local s = piece.getScale()

    -- Button positions are in the piece's local (scaled) space. Measure the
    -- piece's real height and convert, so the label sits just above its top.
    local size = piece.getBoundsNormalized().size
    local localTop = (size.y / 2 + 0.02) / s.y

    -- Make the click area cover the whole piece, plus a margin, so clicks on
    -- its edge and sloping sides count too.
    local clickWidth  = math.ceil(size.x * UNITS_PER_INCH * CLICK_MARGIN)
    local clickHeight = math.ceil(size.z * UNITS_PER_INCH * CLICK_MARGIN)

    -- Turn the label to read the same way as ROUND's number. Button rotation
    -- is relative to the piece, so use the difference between the two.
    local round = getObjectFromGUID(ROUND_GUID)
    local roundY = round and round.getRotation().y or 180
    local labelY = roundY - piece.getRotation().y

    piece.createButton({
        label          = BUTTON_LABEL,
        tooltip        = "Clear Activations: turn off the Activated flag on every model",
        click_function = "ActivationReset_OnButton",
        function_owner = Global,
        position       = {0, localTop, 0},
        rotation       = {0, labelY, 0},
        -- A button is stretched along with its object. Divide by the piece's
        -- scale so the sizes above mean the same whatever the piece's scale is.
        scale          = {1 / s.x, 1 / s.y, 1 / s.z},
        width          = clickWidth,
        height         = clickHeight,
        font_size      = BUTTON_FONT_SIZE,
        font_color     = BUTTON_FONT_COLOR,
        color          = BUTTON_COLOR,
        hover_color    = BUTTON_HOVER,
        press_color    = BUTTON_PRESS,
    })
end

-- Called from Global's onLoad.
function ActivationReset_Init()
    local piece = getObjectFromGUID(BUTTON_GUID)
    if piece == nil then
        print("Clear Activations: button object " .. BUTTON_GUID .. " not found; no button added.")
        return
    end
    piece.setLock(true)
    piece.setName("Clear Activations")
    addButton(piece)
end
