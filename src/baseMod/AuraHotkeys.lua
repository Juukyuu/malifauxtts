------------- AURA HOTKEY ----------------------
-- Hold the aura key, hover over a model (or marker) and type a number to set
-- its aura to that many inches.
--   type the same size again to turn it off; type 0 to clear it
--   a number WITHOUT the aura key still starts a move, as usual
--
-- Each player binds one key to "Aura (hold)" in Options > Game Keys.
--
-- It reuses the model's existing ModifyAura(+/- amount), so no model or
-- stat card script needs to change: first shrink the aura to 0 (ModifyAura
-- never goes below 0), then grow it by the size wanted.
--
-- Wiring (in Global.lua):
--   require("baseMod/AuraHotkeys")   at the top
--   AuraHotkeys_Init()               in onLoad
--   AuraHotkeys_OnNumber(color, object, number)  in onObjectNumberTyped

-- TTS may report a typed number slightly late, after the aura key was let go.
-- For this many seconds after release, a number still counts as an aura.
local RELEASE_GRACE = 0.3
local AURA_CLASSES = { Model = true, Marker = true } -- RSS_Class values that have an aura
local AURA_HINT_TINT = {1, 0.8, 0.3}   -- amber text for private messages

-- lastSet[guid] = the last size set by hotkey. Only used for objects that can't
-- report their own aura size (markers).
local lastSet = {}

-- Returns the object's current aura size in inches (0 = off).
local function getAura(obj)
    -- A model's onSave returns its state as JSON text. Calling it just reads
    -- the state; it doesn't save the game.
    if obj.getVar("RSS_Class") == "Model" then
        local ok, data = pcall(function() return JSON.decode(obj.call("onSave")) end)
        if ok and type(data) == "table" and data.state and data.state.extras then
            return data.state.extras.Aura or 0
        end
    end
    return lastSet[obj.getGUID()] or 0
end

-- Sets the hovered object's aura to `inches` (0 = off).
-- If the aura is already that size, turns it off instead.
local function setAura(playerColor, hoveredObject, inches)
    if hoveredObject == nil then
        broadcastToColor("Hover over a model to set its aura.", playerColor, AURA_HINT_TINT)
        return
    end
    local class = hoveredObject.getVar("RSS_Class")
    if class == nil or not AURA_CLASSES[class] then
        return -- not a model/marker: quietly ignore
    end

    if getAura(hoveredObject) == inches then
        inches = 0 -- same size again: turn it off
    end

    hoveredObject.call("ModifyAura", { amount = -1000 })  -- down to 0 (clamped)
    if inches > 0 then
        hoveredObject.call("ModifyAura", { amount = inches })
    end
    lastSet[hoveredObject.getGUID()] = inches
end

------------- AURA KEY -------------------------
local keyHeld = {}    -- keyHeld[color] = true while that player holds the aura key
local releasedAt = {} -- releasedAt[color] = when that player last let go of it

local function isAuraKeyActive(color)
    if keyHeld[color] then return true end
    local released = releasedAt[color]
    return released ~= nil and Time.time - released <= RELEASE_GRACE
end

-- Called by Global when a number is typed over a model or marker.
-- Returns true if it was used for an aura (so it must not start a move).
function AuraHotkeys_OnNumber(playerColor, object, number)
    if not isAuraKeyActive(playerColor) then return false end
    setAura(playerColor, object, number)
    return true
end

function AuraHotkeys_Init()
    -- The final `true` makes TTS also call this when the key is released.
    addHotkey("Aura (hold)", function(playerColor, hoveredObject, pointerPosition, isKeyUp)
        keyHeld[playerColor] = not isKeyUp
        if isKeyUp then releasedAt[playerColor] = Time.time end
    end, true)
end
