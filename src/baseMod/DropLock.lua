------------- DROP LOCK -----------------------
-- Applies to models and markers (see DROP_LOCK_CLASSES); "model" below means either.
--
-- When a player lets go of a model, it is SNAPPED straight down onto whatever
-- supports it and locked at once (when snap is ON):
--   * Rays go straight down from under the base: one from the centre and
--     SNAP_RING_RAYS around the edge. The highest surface any of them hits is
--     what the base rests on (so a base half over a terrain edge sits on it).
--   * The model only moves up/down by the gap; its facing and angle are kept
--     exactly as it was held (it is NOT stood upright).
--   * Other models and held objects don't count as support. Markers do, for
--     models: a model over a marker stands on top of it.
--   * Dropped onto a bag or deck: left to TTS so it goes in.
--   * No support found (e.g. off the table): falls back to LOCK WHEN SETTLED.
--
-- LOCK WHEN SETTLED (the fallback, and the whole drop when snap is OFF):
-- physics is left to set it down on whatever it lands on (table, mat or terrain, at whatever angle
-- that surface gives it). Once it has stopped moving, it is locked, so it
-- can't be knocked or slide away afterwards.
--   * "Stopped" = barely moved and not spinning for SETTLE_CHECKS checks in
--     a row. If it never settles, it is locked after SETTLE_TIMEOUT anyway.
--   * Picked up again, put in a bag, or locked by something else before it
--     settles: nothing happens.
--   * DROP FLAT (switched off 2026-12-14, didn't feel good tactically): the
--     drop used to stand the model upright and snap it onto the surface under
--     it at once. The code is kept, commented out, in findGroundHit and the
--     lines marked "DROP FLAT" below.
--
-- HOVER UNLOCK is switched OFF (HOVER_UNLOCK_ENABLED = false, 2026-12-16).
-- Locked models are unlocked with L or the model's own lock button instead.
-- What it did when on:
-- Locked objects can't be picked up, so HOVER UNLOCK does that part:
-- when a player's cursor rests on a locked model for HOVER_UNLOCK_DELAY
-- seconds, the model unlocks and an ordinary click-drag picks it up. If the
-- cursor leaves without picking it up, the model locks again.
-- (TTS scripts can't see mouse buttons, and can't make a player pick
-- something up, so "click and hold" isn't possible; resting the cursor is.)
--   * Only models this script unlocked get relocked. A model unlocked with
--     its own lock button stays unlocked until it's next dropped.
--   * A model is never relocked while someone holds it; the drop locks it.
--   * HOLD FLAT (switched off 2026-12-14, didn't feel good in play): while it
--     waited unlocked, its gravity was off and it was pinned flat in its spot
--     every frame. The code is kept, commented out, in hasMoved/holdSteady and
--     the lines marked "HOLD FLAT" below. To bring it back, remove the comment
--     markers from those.
--
-- Dropping a model into a bag still works (left to TTS; or it's gone before it settles).
--
-- Wiring (in Global.lua):
--   require("baseMod/DropLock")                    at the top
--   onObjectDrop passes its arguments to DropLock_OnDrop.
--   onObjectHover passes its arguments to DropLock_OnHover.
--   DropLock_Init(saved.dropLock)              in onLoad
--   dropLock = DropLock_GetSaveData()          in onSave's table
--
-- TOGGLES: four buttons on the screen, under Game Setup, each for everyone:
--   Snap      (Global XML id dropLockSnapToggle,     label dropLockSnapLabel)
--   Auto Lock (Global XML id dropLockAutoLockToggle, label dropLockAutoLockLabel)
--   Base to Model  (Global XML id dropLockModelSnapToggle,  label dropLockModelSnapLabel)
--   Base to Marker (Global XML id dropLockMarkerSnapToggle, label dropLockMarkerSnapLabel)
-- In a new game Snap starts ON and the others OFF; the choices are saved with the game.
-- Spectators (Grey) can't change them. What a drop does:
--   Snap ON,  Auto Lock ON:  snapped onto its support and locked
--   Snap ON,  Auto Lock OFF: snapped onto its support, left unlocked
--   Snap OFF, Auto Lock ON:  falls naturally, locked once it settles
--   Snap OFF, Auto Lock OFF: nothing extra (plain TTS)
-- Base to Model / Base to Marker ON adds a step before those (BASE SNAP): a model
-- or marker dropped on or close to a model / a marker is shifted sideways until
-- the bases just touch (the maths is in BaseContact.lua). Both ON: a dropped model
-- goes to models first, and may cover markers to reach one. A shifted model is always set down on its support, even with
-- Snap OFF, so it can't bump its neighbour while falling.

local BaseContact = require("baseMod/BaseContact")

local AUTO_LOCK_ON_DROP    = false            -- starting value for a new game; the on-screen Auto Lock button changes it
local HOVER_UNLOCK_ENABLED = false            -- OFF since 2026-12-16 (user asked to remove auto unlock); set true to bring it back
local HOVER_UNLOCK_DELAY   = 1                -- seconds the cursor must rest on a model before it unlocks
-- HOLD FLAT (off): settings for holdSteady.
-- local STEADY_TILT          = 0.5              -- degrees of tilt allowed before a hover-unlocked model is set flat again
-- local STEADY_DRIFT         = 0.005            -- inches of drift allowed before it's put back in place
local DROP_LOCK_CLASSES = { Model = true, Marker = true } -- RSS_Class values to lock on drop and unlock on hover
local SETTLE_INTERVAL   = 0.1                 -- seconds between "has it stopped?" checks after a drop
local SETTLE_CHECKS     = 3                   -- still checks in a row needed before locking (3 x 0.1 s)
local SETTLE_DISTANCE   = 0.01                -- inches; moving less than this between checks counts as still
local SETTLE_SPIN       = 0.05                -- spin speed below this counts as still
local SETTLE_TIMEOUT    = 5                   -- seconds; lock anyway if it still hasn't settled
local SNAP_ON_DROP      = true                -- starting value for a new game; the on-screen Snap button changes it
local MODEL_SNAP_ON_DROP  = false             -- starting value for a new game; the on-screen Base to Model button changes it
local MARKER_SNAP_ON_DROP = false             -- starting value for a new game; the on-screen Base to Marker button changes it
local SNAP_RING_RAYS    = 8                   -- rays around the base edge (plus one in the centre)
local SNAP_EDGE         = 0.9                 -- how far out the edge rays are, as a share of the base radius
local SNAP_START_ABOVE  = 0.05                -- inches above the base bottom that the rays start from
local SNAP_RAY_LENGTH   = 50                  -- inches to look down
local SNAP_CONTAINER_TAGS = { Bag = true, Infinite = true, Deck = true } -- dropping onto these is left to TTS
-- DROP FLAT (off): settings for findGroundHit and the bag check.
-- local RAY_START_ABOVE   = 2                   -- inches above the dropped model to start looking down from
-- local RAY_LENGTH        = 50                  -- inches to look down
-- local CONTAINER_TAGS    = { Bag = true, Infinite = true, Deck = true } -- dropping onto these is left to TTS

------------- HELPERS -------------------------
-- `local` so they can't clash with other modules in the shared Global script.

local function isDropLockClass(obj)
    if obj == nil then return false end
    local class = obj.getVar("RSS_Class")
    return class ~= nil and DROP_LOCK_CLASSES[class] == true
end

-- DROP FLAT (off): findGroundHit is commented out. To bring it back, delete
-- the --[[ line above it and the --]] line below it.
--[[
-- The first thing under `obj` that it could stand on, or nil.
-- Skips the object itself, other models/markers (anything with an RSS_Class,
-- as the Move Manager does) and objects that someone is still holding.
local function findGroundHit(obj)
    local pos = obj.getPosition()
    local hits = Physics.cast({
        origin       = Vector(pos.x, pos.y + RAY_START_ABOVE, pos.z),
        direction    = {0, -1, 0},
        type         = 1,            -- a thin ray straight down
        max_distance = RAY_LENGTH,
    })
    for _, hit in ipairs(hits) do
        local other = hit.hit_object
        if other ~= nil and other ~= obj
            and other.getVar("RSS_Class") == nil
            and other.held_by_color == nil then
            return hit
        end
    end
    return nil
end
--]]

-- Can this hit hold the model up? Not itself, not another model/marker
-- (anything with an RSS_Class, as the Move Manager does), not a held object.
local function isSupport(obj, other)
    return other ~= nil and other ~= obj
        and other.getVar("RSS_Class") == nil
        and other.held_by_color == nil
end

-- Find what the base would rest on if lowered straight down.
-- Returns the support's height, the object hit and the height of the base's
-- underside; the first two are nil if nothing is below.
-- dx, dz (optional): look from this far to the side of where the model is now.
local function findSupport(obj, dx, dz)
    local bounds = obj.getBounds()                         -- world box around the model
    local bottom = bounds.center.y - bounds.size.y / 2     -- underside of the base
    -- Base radius. Bounds include the figure on top, which can stick out past
    -- the base, so for models the base's own scale is used if it's smaller
    -- (a model base mesh is 1 inch wide at scale 1).
    local width = math.min(bounds.size.x, bounds.size.z)
    if obj.getVar("RSS_Class") == "Model" then
        width = math.min(width, obj.getScale().x)
    end
    local radius = width / 2 * SNAP_EDGE

    local c = { x = bounds.center.x + (dx or 0), z = bounds.center.z + (dz or 0) }
    local startY = bottom + SNAP_START_ABOVE
    local points = { Vector(c.x, startY, c.z) }
    for i = 1, SNAP_RING_RAYS do
        local a = (i / SNAP_RING_RAYS) * 2 * math.pi
        points[#points + 1] = Vector(c.x + radius * math.cos(a), startY, c.z + radius * math.sin(a))
    end

    local bestY, bestObj = nil, nil
    for _, origin in ipairs(points) do
        local hits = Physics.cast({
            origin       = origin,
            direction    = {0, -1, 0},
            type         = 1,            -- a thin ray straight down
            max_distance = SNAP_RAY_LENGTH,
        })
        for _, hit in ipairs(hits) do
            if isSupport(obj, hit.hit_object) and (bestY == nil or hit.point.y > bestY) then
                bestY, bestObj = hit.point.y, hit.hit_object
            end
        end
    end
    return bestY, bestObj, bottom
end

-- Snap the model onto its support, and lock it if `lock` is true. Returns
-- false if there was nothing to snap onto (the caller decides what's next).
-- dx, dz (optional): also shift it sideways by this much, in the same move.
local function snapDown(obj, lock, dx, dz)
    dx, dz = dx or 0, dz or 0
    local supportY, supportObj, bottom = findSupport(obj, dx, dz)
    if supportY == nil then return false end
    if SNAP_CONTAINER_TAGS[supportObj.tag] then return true end  -- over a bag: let TTS put it in

    -- A model over a marker stands on top of it instead of sinking into it.
    local markerTop = BaseContact.markerTopUnder(obj, supportY, dx, dz)
    if markerTop ~= nil and markerTop > supportY then supportY = markerTop end

    if lock then
        obj.setLock(true)                               -- lock first so physics can't move it
    else
        obj.setVelocity(Vector(0, 0, 0))                -- unlocked: start it at rest on the surface
        obj.setAngularVelocity(Vector(0, 0, 0))
    end
    local pos = obj.getPosition()
    obj.setPosition(Vector(pos.x + dx, pos.y + (supportY - bottom), pos.z + dz))  -- down by the gap
    return true
end

------------- SNAP / AUTO LOCK TOGGLES --------
-- snapOnDrop = whether drops snap down right now (starts as SNAP_ON_DROP).
-- autoLock   = whether drops lock right now (starts as AUTO_LOCK_ON_DROP).
-- modelSnap  = whether drops snap base to base with models right now (starts as MODEL_SNAP_ON_DROP).
-- markerSnap = whether drops snap base to base with markers right now (starts as MARKER_SNAP_ON_DROP).
-- The screen buttons flip them and Global's onSave keeps them.
local snapOnDrop = SNAP_ON_DROP
local autoLock   = AUTO_LOCK_ON_DROP
local modelSnap  = MODEL_SNAP_ON_DROP
local markerSnap = MARKER_SNAP_ON_DROP

-- Bump when the defaults change, so settings saved under the old defaults are
-- ignored once (v1: Snap ON; v2: all OFF; v3: Snap ON, the rest OFF).
local TOGGLE_SAVE_VERSION = 3

local TOGGLE_COLOR_ON  = "#00FF11"   -- green, like the Game Setup button
local TOGGLE_COLOR_OFF = "#888888"   -- grey
local TOGGLE_MSG_TINT  = {1, 0.8, 0.3}

-- One entry per screen button: ids in Global XML, label text, and how to
-- read/write its setting.
local TOGGLES = {
    snap = {
        button = "dropLockSnapToggle", label = "dropLockSnapLabel", name = "Snap",
        get = function() return snapOnDrop end,
        set = function(v) snapOnDrop = v end,
    },
    autoLock = {
        button = "dropLockAutoLockToggle", label = "dropLockAutoLockLabel", name = "Auto Lock",
        get = function() return autoLock end,
        set = function(v) autoLock = v end,
    },
    modelSnap = {
        button = "dropLockModelSnapToggle", label = "dropLockModelSnapLabel", name = "Base to Model",
        get = function() return modelSnap end,
        set = function(v) modelSnap = v end,
    },
    markerSnap = {
        button = "dropLockMarkerSnapToggle", label = "dropLockMarkerSnapLabel", name = "Base to Marker",
        get = function() return markerSnap end,
        set = function(v) markerSnap = v end,
    },
}

-- Make every toggle button show its current setting.
local function showToggleButtons()
    for _, tg in pairs(TOGGLES) do
        local on = tg.get()
        UI.setAttribute(tg.button, "color", on and TOGGLE_COLOR_ON or TOGGLE_COLOR_OFF)
        UI.setValue(tg.label, tg.name .. (on and ": ON" or ": OFF"))
    end
end

-- Flip one toggle for everyone (spectators can't).
local function flipToggle(key, player)
    local tg = TOGGLES[key]
    if player.color == "Grey" then
        broadcastToColor("Spectators can't change " .. tg.name .. ".", player.color, TOGGLE_MSG_TINT)
        return
    end
    tg.set(not tg.get())
    showToggleButtons()
    broadcastToAll(tg.name .. " is now " .. (tg.get() and "ON" or "OFF")
        .. " (changed by " .. player.color .. ")", TOGGLE_MSG_TINT)
end

-- settleToken[guid] = bumped on every drop of that model, so an older
--                     "wait until it settles" check knows to stop.
local settleToken = {}

-- After a drop, check every SETTLE_INTERVAL seconds whether the model has
-- stopped moving, and lock it once it has.
local function lockWhenSettled(obj)
    local guid = obj.getGUID()
    settleToken[guid] = (settleToken[guid] or 0) + 1
    local myToken = settleToken[guid]
    local lastPos = obj.getPosition()
    local stillCount = 0
    local checksLeft = math.ceil(SETTLE_TIMEOUT / SETTLE_INTERVAL)

    local function check()
        if settleToken[guid] ~= myToken then return end   -- dropped again; the newer check takes over
        if obj.isDestroyed()                              -- put in a bag
            or obj.held_by_color ~= nil                   -- picked up again
            or obj.getLock() then                         -- locked by something else (e.g. Move Manager)
            settleToken[guid] = nil
            return
        end

        local pos = obj.getPosition()
        local still = pos:distance(lastPos) < SETTLE_DISTANCE
                  and obj.getAngularVelocity():magnitude() < SETTLE_SPIN
        lastPos = pos
        stillCount = still and stillCount + 1 or 0
        checksLeft = checksLeft - 1

        if stillCount >= SETTLE_CHECKS or checksLeft <= 0 then
            settleToken[guid] = nil
            obj.setLock(true)                             -- locks exactly as it landed
        else
            Wait.time(check, SETTLE_INTERVAL)
        end
    end

    Wait.time(check, SETTLE_INTERVAL)
end

------------- HOVER UNLOCK STATE --------------
-- hovered[color]   = the object that player's cursor is on now (or nil).
-- hoverToken[color] = bumped on every hover change, so an old 1-second timer
--                     can tell it's out of date and do nothing.
-- unlockedByHover[guid] = models this script unlocked and should relock:
--     { gravity = its use_gravity before unlocking,
--       pos = where it stood, rotY = the way it faced }
local hovered = {}
local hoverToken = {}
local unlockedByHover = {}

-- Is any player's cursor on this object right now?
local function anyoneHovering(obj)
    for _, other in pairs(hovered) do
        if other == obj then return true end
    end
    return false
end

-- Stop all movement and put the model back where it stood, flat.
local function settle(obj, record)
    obj.setVelocity(Vector(0, 0, 0))
    obj.setAngularVelocity(Vector(0, 0, 0))
    obj.setPosition(record.pos)
    obj.setRotation(Vector(0, record.rotY, 0))
end

-- HOLD FLAT (off): hasMoved and holdSteady are commented out. To bring them
-- back, delete the --[[ line above hasMoved and the --]] line below holdSteady.
--[[
-- Has the model drifted or tipped since it was unlocked?
local function hasMoved(obj, record)
    local rot = obj.getRotation()
    local tipped = math.min(rot.x % 360, 360 - rot.x % 360) > STEADY_TILT
                or math.min(rot.z % 360, 360 - rot.z % 360) > STEADY_TILT
    return tipped or obj.getPosition():distance(record.pos) > STEADY_DRIFT
end

-- Every frame while the model sits unlocked (not held), pin it in place.
-- Stops on its own once the model is relocked, picked up or deleted.
local function holdSteady(obj, guid)
    local record = unlockedByHover[guid]
    if record == nil or obj.isDestroyed() then return end
    if obj.held_by_color ~= nil then return end   -- picked up: let the player move it
    if hasMoved(obj, record) then settle(obj, record) end
    Wait.frames(function() holdSteady(obj, guid) end, 1)
end
--]]

-- Unlock a model (and remember where it stood).
local function hoverUnlock(obj)
    local rot = obj.getRotation()
    local record = { gravity = obj.use_gravity, pos = obj.getPosition(), rotY = rot.y }
    unlockedByHover[obj.getGUID()] = record
    -- obj.use_gravity = false     -- HOLD FLAT (off): nothing pulls it down while it waits
    obj.setLock(false)
    -- settle(obj, record)          -- HOLD FLAT (off)
    -- holdSteady(obj, obj.getGUID())  -- HOLD FLAT (off)
end

-- Forget a hover-unlocked model and give it its gravity back.
local function endHoverUnlock(obj)
    local guid = obj.getGUID()
    local record = unlockedByHover[guid]
    if record == nil then return end
    unlockedByHover[guid] = nil
    obj.use_gravity = record.gravity
end

-- Lock a model this script unlocked again, unless it's still in use.
local function relockIfUnused(obj)
    if obj == nil or obj.isDestroyed() then return end
    if not unlockedByHover[obj.getGUID()] then return end  -- not ours to relock
    if anyoneHovering(obj) then return end                 -- another player is on it
    if obj.held_by_color ~= nil then return end            -- being carried; the drop will lock it
    local record = unlockedByHover[obj.getGUID()]
    endHoverUnlock(obj)
    obj.setLock(true)
    -- settle(obj, record)                                 -- HOLD FLAT (off): make sure it locks flat, in place
end

------------- BASE SNAP -----------------------

-- If the dropped model is on or close to a base it may snap to, put it base to base.
-- Returns true if it was placed (nothing more to do for this drop).
local function snapToBase(player_color, obj)
    local floorY, floorObj = findSupport(obj)
    if floorY == nil or SNAP_CONTAINER_TAGS[floorObj.tag] then return false end  -- off the table, or going into a bag

    local status, dx, dz = BaseContact.findShift(obj, floorY, modelSnap, markerSnap)
    if status == "blocked" then
        broadcastToColor("Base to base: no free spot close enough, so it was left where you dropped it.",
            player_color, TOGGLE_MSG_TINT)
    end
    if status ~= "snap" then return false end
    return snapDown(obj, autoLock, dx, dz)
end

------------- PUBLIC --------------------------

-- Called from Global's onObjectHover. TTS calls it whenever the object under a
-- player's cursor changes; `obj` is nil when the cursor leaves all objects.
function DropLock_OnHover(player_color, obj)
    if not HOVER_UNLOCK_ENABLED then return end

    local previous = hovered[player_color]
    hovered[player_color] = obj
    hoverToken[player_color] = (hoverToken[player_color] or 0) + 1
    local myToken = hoverToken[player_color]

    -- The cursor left the previous model: lock it again if we unlocked it.
    if previous ~= nil and previous ~= obj then relockIfUnused(previous) end

    if not isDropLockClass(obj) or not obj.getLock() then return end

    -- Start the timer. If the cursor moves before it ends, the token changes
    -- and this does nothing.
    Wait.time(function()
        if hoverToken[player_color] ~= myToken then return end
        if obj.isDestroyed() or not obj.getLock() then return end
        hoverUnlock(obj)
    end, HOVER_UNLOCK_DELAY)
end

-- Called from Global's onObjectDrop.
function DropLock_OnDrop(player_color, obj)
    if obj ~= nil then endHoverUnlock(obj) end  -- it's been moved: gravity back, the drop decides its lock now
    if not isDropLockClass(obj) then return end

    -- Base to Model / Marker ON: next to such a base, so place it touching that one.
    if (modelSnap or markerSnap) and snapToBase(player_color, obj) then return end

    -- Snap ON: move it straight down onto its support (and lock it if Auto
    -- Lock is ON). If there's nothing under it, fall through to the settle lock.
    if snapOnDrop and snapDown(obj, autoLock) then return end
    -- Auto Lock ON (Snap OFF, or nothing to snap onto): lock once it settles.
    if autoLock then lockWhenSettled(obj) end

    -- DROP FLAT (off): the old drop, which stood the model up and snapped it
    -- onto the surface below straight away. To bring it back, replace the
    -- snap/lock lines above with the code between the --[[ and --]] lines below.
    --[[
    local ground = findGroundHit(obj)

    -- Dropped onto a bag or deck: let TTS put it in.
    if ground ~= nil and CONTAINER_TAGS[ground.hit_object.tag] then return end

    -- Lock first so physics can't move it while it's being placed.
    obj.setLock(true)

    local rot = obj.getRotation()
    obj.setRotation(Vector(0, rot.y, 0))   -- keep the facing, remove any tilt

    if ground ~= nil then
        local pos = obj.getPosition()
        obj.setPosition(Vector(pos.x, ground.point.y, pos.z))
    end
    -- No surface found (e.g. dropped off the table): it stays locked where it was let go.
    --]]
end

------------- TOGGLES: PUBLIC -----------------

-- Called from Global's onLoad with what onSave stored (nil in a new game).
-- Settings saved under an older TOGGLE_SAVE_VERSION are ignored (defaults used).
function DropLock_Init(saved)
    if type(saved) == "table" and saved.version == TOGGLE_SAVE_VERSION then
        if type(saved.snapOnDrop) == "boolean" then snapOnDrop = saved.snapOnDrop end
        if type(saved.autoLock)   == "boolean" then autoLock   = saved.autoLock   end
        if type(saved.modelSnap)  == "boolean" then modelSnap  = saved.modelSnap  end
        if type(saved.markerSnap) == "boolean" then markerSnap = saved.markerSnap end
    end
    -- Menu Manager rebuilds the screen UI shortly after loading, so show the
    -- settings once now and again once that has happened.
    showToggleButtons()
    Wait.time(showToggleButtons, 3)
end

-- Shows the toggle buttons again. For code that rebuilds the whole screen UI
-- (e.g. the Game Setup pop-up filling in its map list), which resets them.
function DropLock_RefreshButtons()
    showToggleButtons()
end

-- Called from Global's onSave.
function DropLock_GetSaveData()
    return {
        version = TOGGLE_SAVE_VERSION, snapOnDrop = snapOnDrop, autoLock = autoLock,
        modelSnap = modelSnap, markerSnap = markerSnap,
    }
end

-- The on-screen buttons (onClick in Global XML).
function DropLock_OnSnapToggle(player)     flipToggle("snap", player)     end
function DropLock_OnAutoLockToggle(player) flipToggle("autoLock", player) end
function DropLock_OnModelSnapToggle(player)  flipToggle("modelSnap", player)  end
function DropLock_OnMarkerSnapToggle(player) flipToggle("markerSnap", player) end
