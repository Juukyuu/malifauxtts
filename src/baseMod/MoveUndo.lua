------------- MOVE UNDO -----------------------
-- Every model remembers where it stood before its last 10 moves.
-- A player hovers over a model and presses the "Undo Model Move" hotkey
-- (bound in Options > Game Keys) to send it back one step.
--
-- How moves are noticed: a few times a second, every model is checked.
-- When a model has SETTLED (it didn't move since the last check), is UPRIGHT,
-- and is somewhere new, the place it rested before goes into its history.
-- This doesn't care HOW the model moved (picked up by hand, Move Manager, or
-- anything else), so no other script needs to report moves.
--   * While a model is held, or still falling/bouncing, nothing is recorded.
--   * A knocked-over model is ignored until it's stood up again.
--   * Undoing a move does not itself count as a move.
--
-- Wiring (all in Global.lua):
--   require("baseMod/MoveUndo")                at the top
--   MoveUndo_Init(saved.moveUndo)              in onLoad
--   moveUndo = MoveUndo_GetSaveData()          in onSave's table
--   onObjectDestroy passes its object to MoveUndo_OnDestroy.

local MAX_HISTORY        = 10    -- positions remembered per model
local UPRIGHT_TOLERANCE  = 10    -- degrees of tilt (x or z) still counted as upright
local MIN_MOVE_DISTANCE  = 0.05  -- inches; smaller shifts are not counted as a move
local SETTLE_DISTANCE    = 0.01  -- inches; moved less than this between checks = settled
local CHECK_INTERVAL     = 0.25  -- seconds between checks
local RESCAN_EVERY       = 8     -- look for new models every 8 checks (2 seconds)
local HINT_TINT          = {1, 0.8, 0.3} -- amber text for private messages
local SAVE_VERSION       = 1     -- bump if the saved shape ever changes

-- Which objects are tracked, by their RSS_Class variable.
-- Add Marker = true here to make markers undoable too.
local TRACKED_CLASSES = { Model = true }

-- history[guid]  = list of { p = {x,y,z}, r = {x,y,z} }, oldest first, newest last. Saved.
local history = {}
-- lastRest[guid] = where the model last stood still and upright (same shape). Not saved.
local lastRest = {}
-- lastSeen[guid] = where it was at the previous check, to tell if it has settled. Not saved.
local lastSeen = {}
-- tracked[guid]  = the model object, for every model on the table.
local tracked = {}
local checksUntilRescan = 0

------------- HELPERS -------------------------
-- These are `local` so they can't clash with functions of the same name
-- in Global.lua or other modules (they all share one script).

local function isTracked(obj)
    if obj == nil then return false end
    local class = obj.getVar("RSS_Class")
    return class ~= nil and TRACKED_CLASSES[class] == true
end

-- Accepts a Vector, {x=,y=,z=} or {1,2,3} and returns a Vector.
local function toVector(t)
    return Vector(t.x or t[1], t.y or t[2], t.z or t[3])
end

local function round3(n)
    return math.floor(n * 1000 + 0.5) / 1000
end

-- The object's position and rotation as plain tables (safe to JSON-save).
-- Rounded to 3 decimals to keep the save small.
local function snapshot(obj)
    local p, r = obj.getPosition(), obj.getRotation()
    return {
        p = { round3(p.x), round3(p.y), round3(p.z) },
        r = { round3(r.x), round3(r.y), round3(r.z) },
    }
end

local function distance(a, b)
    return toVector(a.p):distance(toVector(b.p))
end

-- How far an angle is from flat. TTS angles run 0..360, so 359 is really 1 degree.
local function tilt(angle)
    angle = angle % 360
    return math.min(angle, 360 - angle)
end

-- Upright = not tilted more than UPRIGHT_TOLERANCE on x or z.
local function isUpright(snap)
    local r = toVector(snap.r)
    return tilt(r.x) <= UPRIGHT_TOLERANCE and tilt(r.z) <= UPRIGHT_TOLERANCE
end

local function pushHistory(guid, entry)
    local list = history[guid]
    if list == nil then
        list = {}
        history[guid] = list
    end
    table.insert(list, entry)
    while #list > MAX_HISTORY do
        table.remove(list, 1) -- drop the oldest
    end
end

local function modelName(obj)
    local name = obj.getName()
    if name == nil or name == "" then return "model" end
    return name
end

-- Find every model on the table (new ones appear when spawned from cards).
local function rescan()
    tracked = {}
    for _, obj in ipairs(getObjects()) do
        if isTracked(obj) then
            tracked[obj.getGUID()] = obj
        end
    end
end

-- Look at one model and record a move if it has just settled somewhere new.
local function checkModel(guid, obj)
    if obj.held_by_color ~= nil then
        lastSeen[guid] = nil -- in someone's hand: wait until it's put down
        return
    end

    local now  = snapshot(obj)
    local prev = lastSeen[guid]
    lastSeen[guid] = now

    -- Still moving (falling, bouncing) or first time we've seen it: check again next time.
    if prev == nil or distance(prev, now) > SETTLE_DISTANCE then return end
    -- Knocked over: ignore until it's stood up again.
    if not isUpright(now) then return end

    local rest = lastRest[guid]
    if rest == nil then
        lastRest[guid] = now -- first resting spot we know about (e.g. just spawned)
    elseif distance(rest, now) >= MIN_MOVE_DISTANCE then
        pushHistory(guid, rest) -- it moved: remember where it was
        lastRest[guid] = now
    end
end

local function checkAll()
    if checksUntilRescan <= 0 then
        rescan()
        checksUntilRescan = RESCAN_EVERY
    end
    checksUntilRescan = checksUntilRescan - 1

    for guid, obj in pairs(tracked) do
        if obj == nil then -- TTS makes a deleted object's reference equal nil
            tracked[guid] = nil
        else
            checkModel(guid, obj)
        end
    end
end

------------- SETUP ---------------------------

-- savedData: the table from MoveUndo_GetSaveData() in the last save, or nil.
function MoveUndo_Init(savedData)
    addHotkey("Undo Model Move", MoveUndo_OnHotkey)
    MoveUndo_Restore(savedData)
    Wait.time(checkAll, CHECK_INTERVAL, -1) -- -1 = repeat forever
end

------------- SAVE / LOAD ---------------------

-- Called by Global's onSave. Only models that still exist are saved,
-- so deleted models don't pile up in the save file.
function MoveUndo_GetSaveData()
    local models = {}
    for guid, list in pairs(history) do
        if #list > 0 and getObjectFromGUID(guid) ~= nil then
            models[guid] = list
        end
    end
    return { version = SAVE_VERSION, models = models }
end

-- Bad, missing or old-version data is ignored, so loading can never fail because of it.
function MoveUndo_Restore(savedData)
    history = {}
    if type(savedData) ~= "table" or savedData.version ~= SAVE_VERSION then return end
    if type(savedData.models) ~= "table" then return end
    for guid, list in pairs(savedData.models) do
        if type(list) == "table" then
            history[guid] = list
        end
    end
end

------------- EVENTS (called from Global) -----

-- An object was deleted (or put in a bag): forget it.
function MoveUndo_OnDestroy(obj)
    local guid = obj.getGUID()
    history[guid]  = nil
    lastRest[guid] = nil
    lastSeen[guid] = nil
    tracked[guid]  = nil
end

------------- UNDO ----------------------------

-- Hotkey callback. TTS passes the colour of the player who pressed it and the
-- object under their pointer (nil if none).
function MoveUndo_OnHotkey(playerColor, hoveredObject)
    if not isTracked(hoveredObject) then
        broadcastToColor("Hover over a model to undo its last move.", playerColor, HINT_TINT)
        return
    end
    if hoveredObject.held_by_color ~= nil then
        broadcastToColor("Put the model down before undoing its move.", playerColor, HINT_TINT)
        return
    end

    local guid = hoveredObject.getGUID()
    local list = history[guid]
    if list == nil or #list == 0 then
        broadcastToColor(modelName(hoveredObject) .. " has no moves to undo.", playerColor, HINT_TINT)
        return
    end

    local entry = table.remove(list) -- take the newest one off the end
    hoveredObject.setPosition(toVector(entry.p))
    hoveredObject.setRotation(toVector(entry.r))

    -- Tell the checker this is where the model now rests, so jumping back
    -- isn't recorded as a new move.
    lastRest[guid] = entry
    lastSeen[guid] = entry

    -- Tell everyone, so the opponent can see what happened.
    printToAll(playerColor .. " undid a move of " .. modelName(hoveredObject)
        .. " (" .. #list .. " left)", Color.fromString(playerColor))
end
