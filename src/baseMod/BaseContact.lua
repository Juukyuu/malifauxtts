------------- BASE CONTACT --------------------
-- Works out where a dropped model or marker should go so that its base touches
-- its neighbours without overlapping any of them. It only does the maths and
-- returns an answer; DropLock.lua owns the toggle and moves the object.
--
-- Every base is treated as a circle seen from above. Our base (radius r) touches
-- a neighbour (radius R) when the two centres are exactly r + R apart. So for each
-- neighbour, draw a circle of radius r + R around it (its "reach"):
--   * our centre inside a reach  = the bases overlap
--   * our centre on the reach    = base to base
-- The spots to try are:
--   1. The nearest point on each reach: straight out along the line joining the
--      two centres.
--   2. The points where two reaches cross: touching both neighbours at once.
-- Of the spots that overlap nobody, the one closest to the drop wins.
--
-- The caller says which classes to snap to (the two screen toggles):
--   * A dropped MODEL tries models first, and may cover markers to reach one.
--     Failing that it tries markers, and never lands on a model doing so.
--   * A dropped MARKER goes to the closest base of the classes switched on, and
--     never lands on any model or marker.
-- In the code, TARGETS are bases to touch; BLOCKERS are bases only to be avoided.

local BaseContact = {}

local SNAP_RANGE      = 0.5    -- inches between base edges; a drop this close is pulled into contact
local MAX_PUSH        = 3      -- inches; never move a dropped object further than this
local LEVEL_TOLERANCE = 0.5    -- inches; neighbours standing higher or lower than this are ignored
local TOUCH_GAP       = 0.002  -- inches; tiny gap so physics doesn't push touching bases apart
local EPSILON         = 0.0001 -- allowance for rounding when testing for overlap

-- The model base mesh is 0.984 inches (25 mm) wide at scale 1.
local MODEL_RADIUS_AT_SCALE_1 = 0.492

-- RSS_Class values that take part.
local CLASSES = { Model = true, Marker = true }

-- Radius of an object's base in inches, or nil if it isn't a model or marker.
local function baseRadius(obj)
    local class = obj.getVar("RSS_Class")
    if class == nil or not CLASSES[class] then return nil end
    if class == "Model" then
        -- From the scale, not the bounds: bounds include the figure on top.
        return MODEL_RADIUS_AT_SCALE_1 * obj.getScale().x
    end
    -- Normalized = measured as if not rotated. The plain bounds box of a round
    -- token grows when the token is turned.
    local size = obj.getBoundsNormalized().size
    local radius = math.max(size.x, size.z) / 2
    if radius <= 0 then return nil end   -- not finished loading
    return radius
end

-- Neighbours of the given class near enough to matter, as { x, z, reach, top }.
-- class: "Model", "Marker", or nil for both.
local function findNeighbours(obj, x, z, radius, floorY, class)
    local list = {}
    for _, other in ipairs(getObjects()) do
        if other ~= obj and other.held_by_color == nil
            and (class == nil or other.getVar("RSS_Class") == class) then
            local otherRadius = baseRadius(other)
            if otherRadius ~= nil then
                local pos    = other.getPosition()
                local bounds = other.getBounds()
                local bottom = bounds.center.y - bounds.size.y / 2
                local reach  = radius + otherRadius + TOUCH_GAP
                local dx, dz = pos.x - x, pos.z - z
                if math.abs(bottom - floorY) <= LEVEL_TOLERANCE
                    and math.sqrt(dx * dx + dz * dz) <= reach + MAX_PUSH then
                    list[#list + 1] = {
                        x = pos.x, z = pos.z, reach = reach,
                        top = bounds.center.y + bounds.size.y / 2,
                    }
                end
            end
        end
    end
    return list
end

-- The point on n's reach nearest to (x, z).
local function nearestPointOnReach(n, x, z)
    local dx, dz = x - n.x, z - n.z
    local d = math.sqrt(dx * dx + dz * dz)
    if d < EPSILON then dx, dz, d = 1, 0, 1 end   -- dropped dead centre: no direction, so use +x
    return n.x + dx / d * n.reach, n.z + dz / d * n.reach
end

-- Would our base overlap any neighbour if its centre were at (x, z)?
local function overlapsAny(neighbours, x, z)
    for _, n in ipairs(neighbours) do
        local dx, dz = x - n.x, z - n.z
        if math.sqrt(dx * dx + dz * dz) < n.reach - EPSILON then return true end
    end
    return false
end

-- Gap from (x, z) to the closest neighbour (negative = overlapping), or nil if
-- there are no neighbours.
local function closestGap(neighbours, x, z)
    local closest = nil
    for _, n in ipairs(neighbours) do
        local dx, dz = x - n.x, z - n.z
        local gap = math.sqrt(dx * dx + dz * dz) - n.reach
        if closest == nil or gap < closest then closest = gap end
    end
    return closest
end

-- The closest spot to (x, z) that touches a target and overlaps no target or
-- blocker. Returns the same as BaseContact.findShift.
local function solve(targets, blockers, x, z)
    local closest = closestGap(targets, x, z)
    if closest == nil or closest > SNAP_RANGE then return "none" end

    -- Everyone in one list, targets first.
    local neighbours = {}
    for _, n in ipairs(targets)  do neighbours[#neighbours + 1] = n end
    for _, n in ipairs(blockers) do neighbours[#neighbours + 1] = n end

    -- Keep the closest spot that overlaps nobody.
    local bestX, bestZ, bestMove = nil, nil, MAX_PUSH
    local function try(cx, cz)
        local dx, dz = cx - x, cz - z
        local move = math.sqrt(dx * dx + dz * dz)
        if move <= bestMove and not overlapsAny(neighbours, cx, cz) then
            bestX, bestZ, bestMove = cx, cz, move
        end
    end

    for i, a in ipairs(targets) do      -- a is always a target, so every spot touches one
        try(nearestPointOnReach(a, x, z))
        for j = i + 1, #neighbours do
            -- Where do the reaches of a and b cross?
            local b = neighbours[j]
            local dx, dz = b.x - a.x, b.z - a.z
            local d = math.sqrt(dx * dx + dz * dz)
            if d > EPSILON and d <= a.reach + b.reach and d >= math.abs(a.reach - b.reach) then
                local along = (a.reach * a.reach - b.reach * b.reach + d * d) / (2 * d)
                local side  = math.sqrt(math.max(0, a.reach * a.reach - along * along))
                local mx, mz = a.x + dx / d * along, a.z + dz / d * along
                try(mx - dz / d * side, mz + dx / d * side)
                try(mx + dz / d * side, mz - dx / d * side)
            end
        end
    end

    if bestX == nil then return "blocked" end
    return "snap", bestX - x, bestZ - z
end

-- Where should `obj` go, given that it would stand at height floorY?
-- toModels, toMarkers: which classes it may snap to (true/false).
-- Returns status, dx, dz:
--   "none"            nothing close enough; leave it where it is
--   "snap", dx, dz    shift it sideways by this much
--   "blocked"         it overlaps something and there's no free spot in MAX_PUSH
function BaseContact.findShift(obj, floorY, toModels, toMarkers)
    local radius = baseRadius(obj)
    if radius == nil then return "none" end
    local pos = obj.getPosition()
    local x, z = pos.x, pos.z

    local models  = findNeighbours(obj, x, z, radius, floorY, "Model")
    local markers = findNeighbours(obj, x, z, radius, floorY, "Marker")

    if obj.getVar("RSS_Class") == "Marker" then
        if toModels and toMarkers then
            return solve(findNeighbours(obj, x, z, radius, floorY), {}, x, z)
        elseif toModels then
            return solve(models, markers, x, z)
        elseif toMarkers then
            return solve(markers, models, x, z)
        end
        return "none"
    end

    -- A model: other models come first, whatever markers are in the way.
    if toModels then
        local status, dx, dz = solve(models, {}, x, z)
        if status ~= "none" then return status, dx, dz end
    end
    if toMarkers then return solve(markers, models, x, z) end
    return "none"
end

-- Height of the highest marker that model `obj` would stand on if its centre
-- were moved by dx, dz, or nil if it wouldn't be over any marker.
function BaseContact.markerTopUnder(obj, floorY, dx, dz)
    local radius = baseRadius(obj)
    if radius == nil or obj.getVar("RSS_Class") ~= "Model" then return nil end
    local pos = obj.getPosition()
    local x, z = pos.x + dx, pos.z + dz
    local top = nil
    for _, m in ipairs(findNeighbours(obj, x, z, radius, floorY, "Marker")) do
        if overlapsAny({ m }, x, z) and (top == nil or m.top > top) then top = m.top end
    end
    return top
end

return BaseContact
