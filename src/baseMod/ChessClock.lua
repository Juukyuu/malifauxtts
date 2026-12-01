------------- CHESS CLOCK ---------------------
-- A two-player clock that counts UP. Red and Blue each have their own total.
-- Pressing the clock (clicking it, or the "Chess Clock: Press" hotkey)
--   * when stopped: starts the clock for the player who pressed
--   * when running: only the player whose time is running can press,
--                   which passes the clock to the other player
-- The Game Master (Black) can always pass the clock, whoever's time is running.
-- While stopped, Black starts it by clicking the box of the player who should go first.
-- Pause/Resume freezes the running player's time. Reset needs a second click to confirm.
--
-- The XML for the clock lives in the Global UI (Global.-1.xml), element IDs:
--   clockRedPanel / clockBluePanel   (the coloured boxes)
--   clockRedTime  / clockBlueTime    (the time text)
--   clockStatus                      (the hint line underneath)
--   clockPauseButton / clockResetButton
--
-- Saving: Global's onSave stores ChessClock_GetSaveData(), and Global's onLoad passes
-- it back to ChessClock_Init(savedData). A clock that was running when the game was
-- saved comes back PAUSED on that player's turn, so nobody loses time while loading.
--
-- Global.lua must call ChessClock_Init(savedData) from its onLoad.

-- Colours for each player's box: dim when waiting, bright when their time is running.
local CLOCK_COLORS = {
    Red  = { idle = "#8B1A1A", active = "#E03030" },
    Blue = { idle = "#1A3A8B", active = "#3070F0" },
}

-- All the clock's changing data in one table, so it's easy to see (and later save).
local clock = {
    banked    = { Red = 0, Blue = 0 }, -- seconds used in each player's FINISHED turns (with fractions)
    active    = nil,                   -- "Red", "Blue", or nil when stopped or paused
    paused    = nil,                   -- whose turn it is while paused ("Red"/"Blue"), else nil
    turnStart = nil,                   -- Time.time when the active player's current turn began
    shown     = { Red = "", Blue = "" }, -- text currently on screen, so we only update when it changes
    timerId   = nil,                   -- handle of the running Wait.time, so we can stop it
    resetArmedBy = nil,                -- colour that clicked Reset once and must confirm, else nil
    resetWaitId  = nil,                -- handle of the "cancel the confirm" timer
}

local RESET_CONFIRM_SECONDS = 3      -- how long "Sure?" waits for the second click
local PAUSED_BUTTON_COLOR   = "#B07A10" -- Pause button turns amber while paused
local NORMAL_BUTTON_COLOR   = "#444444"

-- How often to check the time. The display only changes when the whole-second
-- value changes, so checking 5x a second keeps it within 0.2s of exact.
local CHECK_INTERVAL = 0.2

-- The Game Master's seat colour. They can pass the clock for either player.
local GM_COLOR = "Black"

-- Which player each clickable box belongs to (XML id -> colour).
local BOX_OWNERS = {
    clockRedPanel  = "Red",
    clockBluePanel = "Blue",
}

local HINT_TINT = {1, 0.8, 0.3} -- amber text for private hint messages

------------- SETUP ---------------------------

-- savedData: the table from ChessClock_GetSaveData() in the last save, or nil.
function ChessClock_Init(savedData)
    -- Registers an action players can bind in Options > Game Keys.
    addHotkey("Chess Clock: Press", ChessClock_OnHotkey)
    ChessClock_Restore(savedData)
    ChessClock_Refresh()
end

------------- SAVE / LOAD ---------------------

-- Bump this if the saved shape ever changes, so old saves can be recognised.
local SAVE_VERSION = 1

-- What goes into the save file. Called by Global's onSave, which TTS runs on every
-- save, autosave and rewind snapshot, so this must NOT change the live clock.
function ChessClock_GetSaveData()
    return {
        version = SAVE_VERSION,
        banked  = {
            -- Elapsed() includes the turn in progress, without banking it.
            Red  = ChessClock_Elapsed("Red"),
            Blue = ChessClock_Elapsed("Blue"),
        },
        turn = clock.active or clock.paused, -- whose turn it was, or nil if not started
    }
end

-- Rebuild the clock from saved data. Anything missing or odd is ignored,
-- so a bad or old save can never stop the game from loading.
function ChessClock_Restore(data)
    if type(data) ~= "table" or data.version ~= SAVE_VERSION then return end

    if type(data.banked) == "table" then
        for color, _ in pairs(CLOCK_COLORS) do
            local seconds = data.banked[color]
            if type(seconds) == "number" and seconds >= 0 then
                clock.banked[color] = seconds
            end
        end
    end

    if CLOCK_COLORS[data.turn] ~= nil then
        clock.paused = data.turn -- come back paused, not running
        printToAll("Chess clock restored, paused on " .. data.turn ..
            "'s turn. Press Resume to carry on.", HINT_TINT)
    end
end

------------- INPUT ---------------------------

-- Called by TTS when a player presses the bound hotkey.
-- A hotkey isn't aimed at either box, so clickedBox is nil.
function ChessClock_OnHotkey(playerColor, hoveredObject, pointerPosition, isKeyUp)
    ChessClock_Press(playerColor, nil)
end

-- Called by the XML onClick="ChessClock_OnClick" on the clock boxes.
-- elementId tells us which box was clicked, e.g. "clockRedPanel".
function ChessClock_OnClick(player, mouseButton, elementId)
    ChessClock_Press(player.color, BOX_OWNERS[elementId])
end

-- The single place where "someone pressed the clock" is decided.
--   color:      the seat colour of whoever pressed
--   clickedBox: "Red"/"Blue" if they clicked a box, nil for the hotkey
function ChessClock_Press(color, clickedBox)
    if not ChessClock_CanControl(color) then return end

    if clock.paused ~= nil then
        broadcastToColor("The clock is paused. Press Resume to carry on.", color, HINT_TINT)
        return
    end

    if color == GM_COLOR then
        ChessClock_GMPress(color, clickedBox)
        return
    end

    if clock.active == nil then
        ChessClock_Run(color)                         -- first press: start the presser's time
    elseif clock.active == color then
        ChessClock_Run(ChessClock_Other(color))       -- your time is running: pass to opponent
    else
        broadcastToColor("It's " .. clock.active .. "'s time. " .. clock.active ..
            " (or the Game Master) presses the clock to pass it to you.", color, HINT_TINT)
    end
end

-- The Game Master's rules.
function ChessClock_GMPress(color, clickedBox)
    if clock.active ~= nil then
        ChessClock_Run(ChessClock_Other(clock.active)) -- running: pass to whoever is waiting
    elseif clickedBox ~= nil then
        ChessClock_Run(clickedBox)                     -- stopped: start the player whose box was clicked
    else
        broadcastToColor("Click the box of the player who should start.", color, HINT_TINT)
    end
end

-- Red, Blue and the Game Master may use the clock; anyone else gets told why not.
function ChessClock_CanControl(color)
    if color == GM_COLOR or CLOCK_COLORS[color] ~= nil then
        return true
    end
    broadcastToColor("Only Red, Blue or the Game Master can use the chess clock.", color, HINT_TINT)
    return false
end

------------- PAUSE / RESET -------------------

-- Called by the Pause/Resume button.
function ChessClock_OnPauseClick(player, mouseButton, elementId)
    if not ChessClock_CanControl(player.color) then return end

    if clock.active ~= nil then
        -- Running -> paused. Bank the time used so far, then stop counting.
        local who = clock.active
        ChessClock_BankActive(Time.time)
        clock.paused    = who
        clock.active    = nil
        clock.turnStart = nil
        printToAll("Chess clock paused by " .. player.color .. ".", HINT_TINT)
        ChessClock_Refresh()

    elseif clock.paused ~= nil then
        -- Paused -> running again for the same player.
        printToAll("Chess clock resumed by " .. player.color .. ".", HINT_TINT)
        ChessClock_Run(clock.paused) -- Run clears `paused`

    else
        broadcastToColor("The clock hasn't started yet.", player.color, HINT_TINT)
    end
end

-- Called by the Reset button. First click asks "Sure?", a second click by the
-- same person within RESET_CONFIRM_SECONDS actually resets.
function ChessClock_OnResetClick(player, mouseButton, elementId)
    local color = player.color
    if not ChessClock_CanControl(color) then return end

    if clock.resetArmedBy ~= color then
        ChessClock_DisarmReset() -- cancels anyone else's pending confirm
        clock.resetArmedBy = color
        UI.setValue("clockResetButton", "Sure?")
        clock.resetWaitId = Wait.time(function()
            clock.resetWaitId = nil -- this timer has finished, so forget its handle
            ChessClock_DisarmReset()
        end, RESET_CONFIRM_SECONDS)
        return
    end

    -- Second click: really reset.
    ChessClock_DisarmReset()
    clock.banked    = { Red = 0, Blue = 0 }
    clock.active    = nil
    clock.paused    = nil
    clock.turnStart = nil
    printToAll("Chess clock reset by " .. color .. ".", HINT_TINT)
    ChessClock_Refresh()
end

-- Put the Reset button back to normal and cancel any pending confirm.
function ChessClock_DisarmReset()
    if clock.resetWaitId ~= nil then
        Wait.stop(clock.resetWaitId)
        clock.resetWaitId = nil
    end
    clock.resetArmedBy = nil
    UI.setValue("clockResetButton", "Reset")
end

------------- TIMING --------------------------

-- Total seconds used by `color` so far, including the turn in progress.
-- Worked out from timestamps, so it stays exact no matter how often we check.
function ChessClock_Elapsed(color)
    local total = clock.banked[color]
    if clock.active == color then
        total = total + (Time.time - clock.turnStart)
    end
    return total
end

-- Add the running player's current turn to their bank (does nothing if nobody is running).
function ChessClock_BankActive(now)
    if clock.active ~= nil then
        clock.banked[clock.active] = clock.banked[clock.active] + (now - clock.turnStart)
    end
end

-- Make `color` the active player.
function ChessClock_Run(color)
    local now = Time.time

    -- Bank the time the previous player used before switching away from them.
    ChessClock_BankActive(now)

    clock.active    = color
    clock.paused    = nil
    clock.turnStart = now 

    -- Start the display updater once; it keeps running for the rest of the game.
    if clock.timerId == nil then
        clock.timerId = Wait.time(ChessClock_Tick, CHECK_INTERVAL, -1) -- repeat forever (-1)
    end

    ChessClock_Refresh()
end

-- Runs every CHECK_INTERVAL seconds while the clock is going.
function ChessClock_Tick()
    if clock.active == nil then return end
    ChessClock_ShowTime(clock.active)
end

-- Put `color`'s time on screen, but only if the text actually changed.
function ChessClock_ShowTime(color)
    local text = ChessClock_Format(ChessClock_Elapsed(color))
    if text ~= clock.shown[color] then
        UI.setValue("clock" .. color .. "Time", text)
        clock.shown[color] = text
    end
end

------------- DISPLAY -------------------------

-- Redraw everything from the `clock` table. Safe to call at any time.
function ChessClock_Refresh()
    for color, shades in pairs(CLOCK_COLORS) do
        clock.shown[color] = "" -- force a redraw
        ChessClock_ShowTime(color)

        local shade = (clock.active == color) and shades.active or shades.idle
        UI.setAttribute("clock" .. color .. "Panel", "color", shade)
    end

    if clock.active ~= nil then
        UI.setValue("clockStatus", clock.active .. "'s time is running")
    elseif clock.paused ~= nil then
        UI.setValue("clockStatus", "Paused - " .. clock.paused .. " to play")
    else
        UI.setValue("clockStatus", "Click a box or use hotkey to start")
    end

    local isPaused = (clock.paused ~= nil)
    UI.setValue("clockPauseButton", isPaused and "Resume" or "Pause")
    UI.setAttribute("clockPauseButton", "color", isPaused and PAUSED_BUTTON_COLOR or NORMAL_BUTTON_COLOR)
end

-- Always HH:MM:SS. 75 -> "00:01:15", 3725 -> "01:02:05". Fractions are dropped (75.9 -> "00:01:15").
function ChessClock_Format(totalSeconds)
    totalSeconds  = math.floor(totalSeconds)
    local hours   = math.floor(totalSeconds / 3600)
    local minutes = math.floor((totalSeconds % 3600) / 60)
    local seconds = totalSeconds % 60

    return string.format("%02d:%02d:%02d", hours, minutes, seconds)
end

------------- UTILS ---------------------------

function ChessClock_Other(color)
    if color == "Red" then return "Blue" end
    return "Red"
end
