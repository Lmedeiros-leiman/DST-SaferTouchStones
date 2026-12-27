-- Feature 3: nothing dangerous around a Caves Touch Stone.
--
-- Rooms scatter tentacles and nests on their own, and some land in or next to
-- the stone's scene. Each one inside the stone's circle is pushed straight out
-- to the ring just past it. If that spot is taken or not ground, the ring is
-- searched to both sides, then wider rings, so nothing is stacked on anything.
--
-- Tentacles are moved when a world loads (Clear.Run), so existing worlds
-- profit too; they never move, so a second run finds nothing. Nests are moved
-- once, at the end of world generation (Clear.Nests): in a world that is
-- already played a den may be a player's own, or their farm.

local Clear = {}

-- 3 tiles: the stone's own area is safe and the cave starts right after it. A
-- tentacle reaches 4 units (TUNING.TENTACLE_ATTACK_DIST), so 2 tiles are out
-- of its reach.
Clear.RADIUS = 12
Clear.MARGIN = 1 -- moved things stand this far outside the circle
Clear.STEPS = 24 -- ring positions tried, 15 degrees apart
Clear.RINGS = 6  -- rings tried, RING_STEP apart
Clear.RING_STEP = 4

-- The nests. A spider den's webbing, which wakes its spiders, grows to 9 units
-- (TUNING.SPIDERDEN_CREEP_RADIUS), so an old den can still web part of the scene.
Clear.NESTS = {
    spiderden = true, spiderden_2 = true, spiderden_3 = true,
    spiderhole = true, dropperweb = true, batcave = true, slurtlehole = true,
}
Clear.NEST_GAP = 6  -- between two nests; a hole's collision radius is 2
Clear.OTHER_GAP = 4.1 -- between a moved nest and anything else; the biggest obstacles' radius is 2 too

-- The spot for a thing at (x, z): on the ring around the stone nearest its own
-- bearing where is_free(x, z), else on the next ring out. nil if there is none.
function Clear.Spot(sx, sz, x, z, radius, is_free)
    local step = 2 * math.pi / Clear.STEPS
    local bearing = math.atan2(z - sz, x - sx)
    for ring = 0, Clear.RINGS - 1 do
        local r = radius + Clear.MARGIN + ring * Clear.RING_STEP
        -- 0, +1, -1, +2, -2 ... steps away from the thing's own bearing
        for i = 0, Clear.STEPS - 1 do
            local k = math.floor((i + 1) / 2) * (i % 2 == 1 and 1 or -1)
            local a = bearing + k * step
            local nx, nz = sx + r * math.cos(a), sz + r * math.sin(a)
            if is_free(nx, nz) then return nx, nz end
        end
    end
    return nil
end

-- sx, sz: the stone. tentacles: entities to check. is_free(x, z, ent): whether
-- that tentacle may stand there (ground, unoccupied by anything but itself,
-- outside other stones' circles). One with nowhere to go is removed. Returns how many were moved
-- and removed.
function Clear.Run(sx, sz, tentacles, is_free)
    local moved, removed = 0, 0
    for _, ent in ipairs(tentacles) do
        local x, _, z = ent.Transform:GetWorldPosition()
        local dx, dz = x - sx, z - sz
        if dx * dx + dz * dz < Clear.RADIUS * Clear.RADIUS then
            local nx, nz = Clear.Spot(sx, sz, x, z, Clear.RADIUS, function(fx, fz) return is_free(fx, fz, ent) end)
            if nx ~= nil then
                ent.Transform:SetPosition(nx, 0, nz)
                moved = moved + 1
            else
                ent:Remove()
                removed = removed + 1
            end
        end
    end
    return moved, removed
end

-- Runs fn(inst) once in a stone's life, when the world has loaded: the stone's
-- save remembers it. Tentacles that come later are a player's (the book On
-- Tentacles) and stay.
function Clear.Once(inst, fn)
    local OnSave, OnLoad = inst.OnSave, inst.OnLoad
    inst.OnSave = function(inst, data, ...)
        data.safertouchstones_cleared = inst._safertouchstones_cleared
        if OnSave ~= nil then return OnSave(inst, data, ...) end
    end
    inst.OnLoad = function(inst, data, ...)
        inst._safertouchstones_cleared = data ~= nil and data.safertouchstones_cleared or nil
        if OnLoad ~= nil then return OnLoad(inst, data, ...) end
    end
    inst:DoTaskInTime(0, function()
        if inst._safertouchstones_cleared then return end
        inst._safertouchstones_cleared = true
        fn(inst)
    end)
end

-- ents: a generated world's entities, { prefab = { {x, z, ...}, ... } }.
-- is_ground(x, z): whether that point is land. Moves the nests in place; one
-- with nowhere to go stays. Returns how many were moved and how many stayed.
function Clear.Nests(ents, is_ground)
    local stones = ents.resurrectionstone or {}
    local moved, kept = 0, 0
    if #stones == 0 then return moved, kept end

    local function near(x, z, ent, gap)
        local dx, dz = ent.x - x, ent.z - z
        return dx * dx + dz * dz < gap * gap
    end
    local prefabs = {}
    for prefab in pairs(Clear.NESTS) do prefabs[#prefabs + 1] = prefab end
    table.sort(prefabs)

    for _, prefab in ipairs(prefabs) do
        local radius = Clear.RADIUS
        for _, nest in ipairs(ents[prefab] or {}) do
            local stone
            for _, s in ipairs(stones) do
                if near(s.x, s.z, nest, radius) then stone = s break end
            end
            if stone ~= nil then
                local function is_free(x, z)
                    for _, s in ipairs(stones) do
                        if near(x, z, s, radius) then return false end
                    end
                    -- A nest's radius is up to 2. The corners of the 4-unit square
                    -- around it touch every 4-unit tile it stands on.
                    if not (is_ground(x + 2, z + 2) and is_ground(x + 2, z - 2)
                        and is_ground(x - 2, z + 2) and is_ground(x - 2, z - 2)) then
                        return false
                    end
                    for other, list in pairs(ents) do
                        local gap = Clear.NESTS[other] ~= nil and Clear.NEST_GAP or Clear.OTHER_GAP
                        for _, e in ipairs(list) do
                            if e ~= nest and e.x ~= nil and e.z ~= nil and near(x, z, e, gap) then return false end
                        end
                    end
                    return true
                end
                local x, z = Clear.Spot(stone.x, stone.z, nest.x, nest.z, radius, is_free)
                if x ~= nil then
                    nest.x, nest.z = x, z
                    moved = moved + 1
                else
                    kept = kept + 1
                end
            end
        end
    end
    return moved, kept
end

return Clear
