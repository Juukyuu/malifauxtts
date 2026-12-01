------------- AURA HOTKEYS ---------------------
-- Hover over a model (or marker) and press a hotkey to set its aura to an
-- exact size in inches, instead of clicking +/- one inch at a time.
--
-- Hotkeys registered (bind them in Options > Game Keys, e.g. to Ctrl+1..Ctrl+9):
--   "Aura 1" .. "Aura 9"   set the aura to that many inches
--   "Aura 0 (clear)"       remove the aura
-- Scripts can't choose the key themselves; each player binds them once.
--
-- It reuses the model's existing ModifyAura(+/- amount), so no model or
-- stat card script needs to change: first shrink the aura to 0 (ModifyAura
-- never goes below 0), then grow it by the size wanted.
--
-- Wiring (in Global.lua):
--   require("baseMod/AuraHotkeys")   at the top
--   AuraHotkeys_Init()               in onLoad

local AURA_MAX_KEY = 9                 -- registers Aura 1 .. Aura 9
local AURA_CLASSES = { Model = true, Marker = true } -- RSS_Class values that have an aura
local AURA_HINT_TINT = {1, 0.8, 0.3}   -- amber text for private messages

-- Sets the hovered object's aura to `inches` (0 = off).
local function setAura(playerColor, hoveredObject, inches)
    if hoveredObject == nil then
        broadcastToColor("Hover over a model to set its aura.", playerColor, AURA_HINT_TINT)
        return
    end
    local class = hoveredObject.getVar("RSS_Class")
    if class == nil or not AURA_CLASSES[class] then
        return -- not a model/marker: quietly ignore
    end

    hoveredObject.call("ModifyAura", { amount = -1000 })  -- down to 0 (clamped)
    if inches > 0 then
        hoveredObject.call("ModifyAura", { amount = inches })
    end
end

function AuraHotkeys_Init()
    for n = 1, AURA_MAX_KEY do
        -- `n` is a fresh variable each loop, so each hotkey remembers its own size.
        addHotkey("Aura " .. n, function(playerColor, hoveredObject, pointerPosition, isKeyUp)
            setAura(playerColor, hoveredObject, n)
        end)
    end
    addHotkey("Aura 0 (clear)", function(playerColor, hoveredObject, pointerPosition, isKeyUp)
        setAura(playerColor, hoveredObject, 0)
    end)
end
