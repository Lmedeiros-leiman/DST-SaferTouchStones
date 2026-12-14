-- Feature 2: the preset layouts around a Caves Touch Stone.
--
-- Pure geometry, no game calls: Build() returns every entity of one stone in
-- world units, the stone at (0, 0). Tests and the worldgen hook share it.
--
-- Frame: the light sits on the diagonal u = (1, 1)/sqrt(2) from the stone, so
-- the run to it never crosses a pig head (they sit 4 units out on each axis).
-- Preset shapes are written in a local frame around the light centre L:
-- a along u (positive = far side, away from the stone), b along
-- v = (-1, 1)/sqrt(2). The stone sits at a = -D.
--
-- One scene, not a stone and a patch: the torch plants are scattered in a ring
-- all around the stone. One torch's worth of them grows on the light's side,
-- where the light reaches; Cover() describes a turf blob under all of it.

local Presets = {}

Presets.SPACING = 0.75     -- minimum distance between two torch plants
Presets.EDGE_BAND = 0.8    -- a plant this far past the light's edge is still a safe pick
Presets.FLOOR = 6          -- no shaft or bulb light reaches closer than this to the stone
Presets.TREE_FLOOR = 4.5   -- mushroom trees (radius 1 to 1.5) may stand at the wood patch's corner
Presets.VERGE = { 6, 8 }   -- extra plants and dressing grow this far from the stone
Presets.RING = { 4.6, 8.5 } -- torch plants grow around the stone: outside this half-square (the wood floor and pig heads), within this radius
Presets.RING_SPACING = 2   -- minimum distance between two scattered plants
Presets.LIT_TORCHES = 1    -- this many torches' worth of plants always grow in the light
Presets.PIGHEAD = 4
Presets.TORCHES = { { 3, 40 }, { 4, 40 }, { 5, 20 } }
Presets.COMPACT_TORCHES = 3
Presets.COMPACT_RING = 6.5 -- the compact form's ring radius

local SQ = math.sqrt(0.5)
local TRUNK = 0.6          -- plants keep this far from a mushroom tree's trunk
local BULB_FLARE = 1.33    -- a bulb's light briefly grows by this much when it turns on

local LIGHT_RADIUS = {
    cavelight = 5, cavelight_small = 2.5,
    mushtree_tall = 1.5, mushtree_medium = 1.25, mushtree_small = 1,
    flower_cave = 3, flower_cave_double = 4.5, flower_cave_triple = 4.5,
    flower_cave_withered = 2,
}
Presets.LIGHT_RADIUS = LIGHT_RADIUS

-- Entities with physics radius 1 (rocks, stalagmites) keep a 1 unit gap to plants.
Presets.BLOCKERS = {
    stalagmite = true, stalagmite_med = true,
    stalagmite_tall = true, stalagmite_tall_med = true, stalagmite_tall_low = true,
    rock_flintless = true,
}

-------------------------------------------------------------------------------
-- Helpers

local function rand(rng, lo, hi) return lo + (hi - lo) * rng() end
local function randint(rng, lo, hi) return lo + math.floor(rng() * (hi - lo + 1)) end
local function pick(rng, list) return list[randint(rng, 1, #list)] end

local function dist(a1, b1, a2, b2)
    local da, db = a1 - a2, b1 - b2
    return math.sqrt(da * da + db * db)
end

function Presets.RollTorches(rng)
    local total = 0
    for _, w in ipairs(Presets.TORCHES) do total = total + w[2] end
    local r = rng() * total
    for _, w in ipairs(Presets.TORCHES) do
        r = r - w[2]
        if r < 0 then return w[1] end
    end
    return Presets.TORCHES[#Presets.TORCHES][1]
end

-- A plant region: sampled uniformly from the disc (a0, b0, R), kept where ok(a, b).
local function region(a0, b0, R, ok)
    return { a0 = a0, b0 = b0, R = R, ok = ok or function() return true end }
end

-- Union of discs of radius R around `trunks`, minus each trunk's own circle.
local function around(trunks, R)
    local amin, amax, bmin, bmax = math.huge, -math.huge, math.huge, -math.huge
    for _, t in ipairs(trunks) do
        amin, amax = math.min(amin, t[1] - R), math.max(amax, t[1] + R)
        bmin, bmax = math.min(bmin, t[2] - R), math.max(bmax, t[2] + R)
    end
    local a0, b0 = (amin + amax) / 2, (bmin + bmax) / 2
    local cover = dist(amin, bmin, a0, b0)
    return region(a0, b0, cover, function(a, b)
        local inside = false
        for _, t in ipairs(trunks) do
            local d = dist(a, b, t[1], t[2])
            if d < TRUNK then return false end
            if d <= R then inside = true end
        end
        return inside
    end)
end

local function sample(rng, reg)
    if reg.draw ~= nil then return reg.draw(rng) end
    local r = reg.R * math.sqrt(rng())
    local th = rng() * 2 * math.pi
    return reg.a0 + r * math.cos(th), reg.b0 + r * math.sin(th)
end

-- Places jobs = { {prefab, count, region, lit = bool}, ... } with
-- Presets.SPACING between all of them. Random dart throwing, never a lattice;
-- restarts on a dead end.
local function place_plants(rng, jobs)
    for _ = 1, 50 do
        local placed, ok = {}, true
        for _, job in ipairs(jobs) do
            for _ = 1, job[2] do
                local done = false
                for _ = 1, 400 do
                    local a, b = sample(rng, job[3])
                    if job[3].ok(a, b) then
                        local free = true
                        local gap = job.spacing or Presets.SPACING
                        for _, p in ipairs(placed) do
                            if dist(a, b, p.a, p.b) < math.min(gap, p.spacing) then free = false break end
                        end
                        if free then
                            placed[#placed + 1] = { prefab = job[1], a = a, b = b, plant = true, lit = job.lit, spacing = gap }
                            done = true
                            break
                        end
                    end
                end
                if not done then ok = false break end
            end
            if not ok then break end
        end
        if ok then return placed end
    end
    return nil
end

local function in_lane(a, b) return a < 0 and math.abs(b) < 1.5 end
Presets.InLane = in_lane

local function is_tree(prefab) return prefab:find("^mushtree") ~= nil end
local function is_shaft(prefab) return prefab:find("^cavelight") ~= nil end

function Presets.Floor(prefab)
    return is_tree(prefab) and Presets.TREE_FLOOR or Presets.FLOOR
end

local function peak_radius(prefab)
    local r = LIGHT_RADIUS[prefab] or 0
    if prefab:find("^flower_cave") then r = r * BULB_FLARE end
    return r
end
Presets.PeakRadius = peak_radius

-------------------------------------------------------------------------------
-- Template pieces
--
-- lights(rng): { {prefab, a, b, anchor = bool} }. Anchor lights set the edge
--   distance (the night-proof light: mushroom trees, or the shaft).
-- plants(n, ctx): jobs for the lit plants, n grass and n saplings. The sapling
--   job's prefab is "sapling"; Build swaps it in twiggy worlds.
-- decor: { {prefab, count, at, light = bool} }. prefab is a name, a list to
--   pick from, or function(ctx). count is a number or {lo, hi}. at(rng, ctx)
--   returns one candidate spot; Build keeps it off the lane and off everything
--   placed before it. Decor is dressing: a piece with no free spot is left out.
-- edge: { lo, hi }, the roll for the anchor light's near edge.
-- ceiling: the anchor light's edge may be at most this far from the stone.
-- turf: { core, rim }, tile names; rim may be nil.
-- path: the lane continues this far past the light centre (village only).

local function shaft(prefab) return function() return { { prefab, 0, 0, anchor = true } } end end

-- Two trees flank the lane where it reaches the light; a third stands behind.
local function grove(prefab, gap)
    return function(rng)
        return {
            { prefab, 0, gap / 2, anchor = true },
            { prefab, 0, -gap / 2, anchor = true },
            { prefab, gap * 0.85 + rand(rng, 0, 0.3), rand(rng, -0.4, 0.4), anchor = true },
        }
    end
end
local function pair(prefab, gap)
    return function()
        return { { prefab, 0, gap / 2, anchor = true }, { prefab, 0, -gap / 2, anchor = true } }
    end
end

local TRIANGLE = {}
for i = 0, 2 do
    local th = i * 2 * math.pi / 3
    TRIANGLE[#TRIANGLE + 1] = { 1.155 * math.cos(th), 1.155 * math.sin(th) }
end
local function triangle(prefab)
    return function()
        local out = {}
        for _, t in ipairs(TRIANGLE) do out[#out + 1] = { prefab, t[1], t[2], anchor = true } end
        return out
    end
end

-- One small mushroom tree keeps a few Light Flowers lit. The bulbs stand on the
-- tree's far side, so their wider light stays as far from the stone as it can.
local function bulbs(nmin, nmax)
    return function(rng)
        local out = { { "mushtree_small", 0, 0, anchor = true } }
        local n = randint(rng, nmin, nmax)
        for i = 1, n do
            local th = -1.2 + (i - 1) * 2.4 / (n - 1) + rand(rng, -0.2, 0.2)
            local r = rand(rng, 0.6, 0.95)
            out[#out + 1] = { "flower_cave", r * math.cos(th), r * math.sin(th) }
        end
        return out
    end
end

local function disc(R) return function(n)
    local reg = region(0, 0, R)
    return { { "grass", n, reg }, { "sapling", n, reg } }
end end

-- Around every mushroom tree of the preset, within its light plus the edge band.
local function under_trees(n, ctx)
    local trunks, R = {}, 0
    for _, l in ipairs(ctx.lights) do
        if is_tree(l[1]) then
            trunks[#trunks + 1] = { l[2], l[3] }
            R = LIGHT_RADIUS[l[1]] + Presets.EDGE_BAND
        end
    end
    local reg = around(trunks, R)
    return { { "grass", n, reg }, { "sapling", n, reg } }
end

-- 2 torches' worth within reach of the tree's own light, lit even while every
-- bulb is recharging; the rest inside the bulbs' light.
local function bulb_plants(n)
    local core = math.min(n, 4)
    local inner, outer = around({ { 0, 0 } }, 1.8), around({ { 0, 0 } }, 2.5)
    local jobs = { { "grass", core, inner }, { "sapling", core, inner } }
    if n > core then
        jobs[#jobs + 1] = { "grass", n - core, outer }
        jobs[#jobs + 1] = { "sapling", n - core, outer }
    end
    return jobs
end

-- By the stone: a band on the light's side of it, off the lane.
local function verge_ok(ctx, a, b)
    local s = a + ctx.D
    local r = math.sqrt(s * s + b * b)
    return r >= Presets.VERGE[1] and r <= Presets.VERGE[2]
        and s >= r * 0.5        -- within 60 degrees of the bearing
        and math.abs(b) >= 1.5  -- the lane
end
local function verge(ctx)
    return region(-ctx.D, 0, Presets.VERGE[2], function(a, b)
        if not verge_ok(ctx, a, b) then return false end
        for _, l in ipairs(ctx.lights) do
            if not is_shaft(l[1]) and dist(a, b, l[2], l[3]) < TRUNK then return false end
        end
        return true
    end)
end

-- Around the stone, every direction: clear of the wood floor and pig heads
-- and of the lights' trunks. Grass and saplings don't block the way, so the
-- lane is not kept clear of them.
local function ring(ctx)
    local lo, hi = Presets.RING[1], ctx.opts.compact and Presets.COMPACT_RING or Presets.RING[2]
    return region(-ctx.D, 0, hi, function(a, b)
        local s = a + ctx.D
        if s * s + b * b > hi * hi then return false end
        -- Layout axes: x = (s - b) / sqrt 2, z = (s + b) / sqrt 2.
        if math.max(math.abs(s - b), math.abs(s + b)) * SQ < lo then return false end
        for _, l in ipairs(ctx.lights) do
            if not is_shaft(l[1]) and dist(a, b, l[2], l[3]) < TRUNK then return false end
        end
        return true
    end)
end

-- Decor spots.
local function at_verge(rng, ctx)
    local reg = verge(ctx)
    for _ = 1, 400 do
        local a, b = sample(rng, reg)
        if reg.ok(a, b) then return a, b end
    end
    return -ctx.D, 0 -- the stone itself: Build's lane check throws it out
end
local function at_arc(r1, r2, span) -- around the light centre, on its far side
    return function(rng)
        local th, r = rand(rng, -span, span), rand(rng, r1, r2)
        return r * math.cos(th), r * math.sin(th)
    end
end
local function behind(lo, hi, width) -- past the last lit plant
    return function(rng, ctx) return ctx.far + rand(rng, lo, hi), rand(rng, -width, width) end
end

local function big_tree(ctx) return ctx.opts.twiggytree_active and "twiggytree" or "evergreen" end
local FERNS = { "cave_fern", { 2, 4 }, at_verge }

local P = {}
Presets.ALL = P

-- Meadow: a sinkhole light with a pocket of the surface under it, as in the
-- game's own GrassySinkhole and EvergreenSinkhole set pieces.
local function meadow(def)
    def.lights = shaft("cavelight")
    def.plants = disc(5.6) -- the beam and its edge band; Build keeps the part inside the ring
    def.compact_lights = shaft("cavelight_small")
    def.compact_plants = disc(3.3)
    def.edge = { Presets.FLOOR, 7.5 }
    return def
end
P.meadow = meadow({
    turf = { "SAVANNA", "SINKHOLE" },
    decor = {
        FERNS,
        { big_tree, 1, at_arc(4.3, 4.9, math.rad(60)) },
        { "cave_fern", { 2, 4 }, at_arc(3.5, 5.2, math.rad(110)) },
    },
})
P.meadow_forest = meadow({
    turf = { "FOREST" },
    decor = {
        FERNS,
        { big_tree, { 2, 3 }, at_arc(3.6, 5.0, math.rad(100)) },
    },
})
P.meadow_swamp = meadow({
    turf = { "SAVANNA", "SINKHOLE" },
    decor = {
        { "reeds", { 2, 3 }, at_verge },
        { "reeds", { 2, 3 }, at_arc(4.6, 5.4, math.rad(90)) },
        { "marsh_tree", 1, at_arc(5.4, 5.8, math.rad(40)) },
    },
})
-- The fumarole's one pocket of life: withered at the rim, alive under the beam.
P.fumarole_oasis = meadow({
    turf = { "SINKHOLE" },
    ceiling = 12,
    decor = {
        { "cave_fern_withered", { 2, 4 }, at_verge },
        { "cave_fern_withered", { 3, 5 }, at_arc(4.6, 5.6, math.rad(150)) },
        -- Inside the beam's far half, so the beam lights them by day.
        { "flower_cave_withered", { 1, 2 }, at_arc(0.5, 3, math.rad(80)), light = true },
    },
})

-- Village: the meadow as a bunnyman's garden. Two beds under the beam, grass
-- on one side and saplings on the other, a path between them from the stone to
-- a hutch behind. Rabbit biomes only (see biomes.lua): bunnymen attack monster
-- characters and anyone carrying meat, so a hutch goes only where hutches
-- already are. The hutch stands just past the beam, 17 units or more from the
-- stone.
local BED_ROWS, BED_COLS, BED_JITTER = { 0.8, 2.0 }, { 0.9, 2.0 }, 0.12
local function garden(n)
    local jobs = {}
    for _, bed in ipairs({ { -1, "grass" }, { 1, "sapling" } }) do
        local side, prefab = bed[1], bed[2]
        local left = n
        for _, a in ipairs(BED_ROWS) do
            for _, b in ipairs(BED_COLS) do
                if left > 0 then
                    left = left - 1
                    jobs[#jobs + 1] = { prefab, 1, region(a, side * b, BED_JITTER) }
                end
            end
        end
    end
    return jobs
end
P.meadow_village = meadow({
    turf = { "SAVANNA", "SINKHOLE" },
    decor = {
        { "rabbithouse", 1, at_arc(6.2, 6.8, math.rad(8)) },
        FERNS,
        { "cave_fern", { 2, 3 }, at_arc(3.8, 5.0, math.rad(110)) },
    },
})
P.meadow_village.plants = garden
P.meadow_village.own_lit = true -- the beds stay whole under the beam,
P.meadow_village.lit_torches = 2 -- 2 torches' worth; the rest go around the stone
P.meadow_village.path = 5.5 -- decor keeps off the path this far past the beam's centre; the hutch stands beyond

-- Shrine: mushroom trees at the corner of the stone's wood floor, the stone
-- itself still in the dark.
local function shrine(prefab, gap, def)
    def.lights = prefab == "mushtree_small" and triangle(prefab) or grove(prefab, gap)
    def.compact_lights = prefab == "mushtree_small" and triangle(prefab) or pair(prefab, gap)
    def.plants = under_trees
    def.edge = { Presets.TREE_FLOOR, 6 }
    return def
end
local BONES = { "houndbone", { 1, 2 }, behind(0.3, 1.2, 2) }
local function stalagmites(full, med)
    return { { full, med }, 2, behind(1.2, 1.8, 2.2) }
end
local SHORT = stalagmites("stalagmite", "stalagmite_med")
local TALL = stalagmites("stalagmite_tall", "stalagmite_tall_med")
local FAR_FERNS = { "cave_fern", { 2, 4 }, behind(0.3, 1.5, 2.2) }

P.shrine_blue = shrine("mushtree_tall", 2.5, { turf = { "FUNGUS" }, decor = { FERNS, BONES } })
P.shrine_blue_glade = shrine("mushtree_tall", 2.5, { turf = { "SINKHOLE" }, decor = { FERNS, BONES } })
P.shrine_red = shrine("mushtree_medium", 2.2, { turf = { "FUNGUSRED" }, decor = { FERNS, SHORT } })
P.shrine_red_glade = shrine("mushtree_medium", 2.2, { turf = { "SINKHOLE" }, decor = { FERNS, SHORT } })
P.shrine_red_rocky = shrine("mushtree_medium", 2.2, { turf = { "FUNGUSRED" }, decor = { FERNS, TALL } })
P.shrine_green = shrine("mushtree_small", 0, { turf = { "FUNGUSGREEN" }, decor = { FERNS, FAR_FERNS } })
P.shrine_green_glade = shrine("mushtree_small", 0, { turf = { "SINKHOLE" }, decor = { FERNS, FAR_FERNS } })

P.bulb_bed = {
    lights = bulbs(3, 4), compact_lights = bulbs(3, 3),
    plants = bulb_plants,
    edge = { Presets.FLOOR, Presets.FLOOR }, -- the bulbs' floor sets the distance
    turf = { "FUNGUSGREEN" },
    own_lit = true, -- its lit plants stay within the small tree's own light, wherever the ring ends
    decor = {
        FERNS,
        { "cave_fern", 3, at_arc(2.9, 3.4, math.rad(150)) },
        { "stalagmite_tall_low", 1, at_arc(3.9, 4.3, math.rad(25)) },
    },
}

for id, def in pairs(P) do
    def.id = id
    def.ceiling = def.ceiling or 18
    def.compact_plants = def.compact_plants or def.plants
end

-------------------------------------------------------------------------------
-- Distance

-- Smallest D >= 0 with f(D) >= target, for f increasing in D.
local function solve(f, target)
    local lo, hi = 0, 80
    for _ = 1, 60 do
        local mid = (lo + hi) / 2
        if f(mid) >= target then hi = mid else lo = mid end
    end
    return hi
end

-- For the light centre at D along the diagonal: the distance from the stone to
-- the anchor light's nearest edge, and the smallest room any light leaves
-- above its floor (counting its peak radius).
local function edges(lights, D)
    local anchor, room = math.huge, math.huge
    for _, l in ipairs(lights) do
        local d = dist(D + l[2], l[3], 0, 0)
        if l.anchor then anchor = math.min(anchor, d - LIGHT_RADIUS[l[1]]) end
        room = math.min(room, d - peak_radius(l[1]) - Presets.Floor(l[1]))
    end
    return anchor, room
end

-------------------------------------------------------------------------------
-- Build

local function gap_between(p, q)
    local pb, qb = Presets.BLOCKERS[p.prefab], Presets.BLOCKERS[q.prefab]
    if pb and qb then return 1.5 end
    if (pb and q.plant) or (qb and p.plant) then return 1.05 end
    if p.trunk or q.trunk then return TRUNK end
    return 0.6
end

-- opts:
--   rng                 function returning [0, 1)
--   torches             3 to 5 (default: rolled)
--   compact             light edge at its floor, 3 torches, no decor
--   twiggy              saplings are inactive in this world
--   sapling_mult        world sapling setting below default (twiggy worlds only)
--   twiggytree_active   twiggy trees exist in this world
-- Returns {
--   items = { {prefab, x, z, plant, lit, light, anchor, decor} }, D = light distance,
--   torches, lights, turf = { core, rim }, Cover = function(x, z) }
function Presets.Build(id, opts)
    local def = P[id]
    assert(def ~= nil, "unknown preset " .. tostring(id))
    local rng = opts.rng or math.random
    local torches = opts.torches
    if opts.compact then torches = Presets.COMPACT_TORCHES end
    torches = torches or Presets.RollTorches(rng)
    local n = 2 * torches
    local own_lit = def.own_lit and not (def.lit_torches and opts.compact)
    local lit = math.min(n, 2 * (own_lit and def.lit_torches or Presets.LIT_TORCHES))

    local lights = (opts.compact and def.compact_lights or def.lights)(rng)
    local edge = def.edge[1]
    if not opts.compact then edge = rand(rng, def.edge[1], math.min(def.edge[2], def.ceiling)) end
    local D = math.max(
        solve(function(x) return (edges(lights, x)) end, edge),
        solve(function(x) local _, room = edges(lights, x) return room end, 0))

    local ctx = { D = D, lights = lights, opts = opts, far = -math.huge }

    local jobs = (opts.compact and def.compact_plants or def.plants)(lit, ctx)
    local lit_jobs = #jobs
    local around_stone = ring(ctx)
    if not own_lit then
        -- The lit plants belong to the ring too: where it meets the light.
        for _, job in ipairs(jobs) do
            local reg = job[3]
            job[3] = region(reg.a0, reg.b0, reg.R, function(a, b) return reg.ok(a, b) and around_stone.ok(a, b) end)
        end
    end
    -- The rest: one plant per slice of the circle, grass and saplings in
    -- turn, so every side of the stone gets some.
    local slices, turn = 2 * (n - lit), rng() * 2 * math.pi
    for i = 1, slices do
        local from, width = turn + (i - 1) * 2 * math.pi / slices, 2 * math.pi / slices
        local slice = region(around_stone.a0, around_stone.b0, around_stone.R, around_stone.ok)
        slice.draw = function(rng)
            local th, r = from + rng() * width, rand(rng, Presets.RING[1], around_stone.R)
            return r * math.cos(th) - D, r * math.sin(th)
        end
        jobs[#jobs + 1] = { i % 2 == 1 and "grass" or "sapling", 1, slice, spacing = Presets.RING_SPACING }
    end
    for i, job in ipairs(jobs) do job.lit = i <= lit_jobs end
    local plants = place_plants(rng, jobs)
    assert(plants ~= nil, "no room for the plants of " .. id)

    -- Everything placed so far, in the light's frame, for the decor to avoid.
    local placed = {}
    for _, l in ipairs(lights) do
        if not is_shaft(l[1]) then
            placed[#placed + 1] = { prefab = l[1], a = l[2], b = l[3], trunk = true }
            ctx.far = math.max(ctx.far, l[2])
        end
    end
    for _, p in ipairs(plants) do
        placed[#placed + 1] = p
        if p.lit then ctx.far = math.max(ctx.far, p.a) end
    end

    local items = {}
    local function add(prefab, a, b, flags)
        local x = (D + a) * SQ - b * SQ
        local z = (D + a) * SQ + b * SQ
        local it = { prefab = prefab, x = x, z = z }
        for k, v in pairs(flags or {}) do it[k] = v end
        items[#items + 1] = it
    end

    items[#items + 1] = { prefab = "resurrectionstone", x = 0, z = 0 }
    for _, p in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
        items[#items + 1] = { prefab = "pighead", x = p[1] * Presets.PIGHEAD, z = p[2] * Presets.PIGHEAD }
    end

    for _, l in ipairs(lights) do add(l[1], l[2], l[3], { light = true, anchor = l.anchor or nil }) end

    -- Twiggy worlds: loose twigs in the sapling spots, the lit ones first.
    local twigs_left
    if opts.twiggy then
        twigs_left = math.floor(n * (opts.sapling_mult or 1) + 0.5)
    end
    local reach = 0
    for _, p in ipairs(plants) do
        if p.lit then reach = math.max(reach, dist(p.a, p.b, 0, 0)) end
        if p.prefab == "sapling" and opts.twiggy then
            if twigs_left > 0 then
                twigs_left = twigs_left - 1
                add("twigs", p.a, p.b, { plant = true, lit = p.lit or nil })
            end
        else
            add(p.prefab, p.a, p.b, { plant = true, lit = p.lit or nil })
        end
    end

    local decor = {}
    if not opts.compact then
        for _, d in ipairs(def.decor or {}) do decor[#decor + 1] = d end
        if opts.twiggy and opts.twiggytree_active then
            -- The long-term twig source for whoever brings an axe.
            decor[#decor + 1] = { "twiggytree", { 1, 2 }, behind(0.6, 1.6, 3) }
        end
    end
    for _, d in ipairs(decor) do
        local count = type(d[2]) == "table" and randint(rng, d[2][1], d[2][2]) or d[2]
        for _ = 1, count do
            local prefab = d[1]
            if type(prefab) == "function" then prefab = prefab(ctx) end
            if type(prefab) == "table" then prefab = pick(rng, prefab) end
            local me = { prefab = prefab }
            for _ = 1, 200 do
                local a, b = d[3](rng, ctx)
                local free = not (a >= -D and in_lane(a, b))
                    and not (def.path and a >= 0 and a < def.path and math.abs(b) < 1.5)
                if free then
                    for _, q in ipairs(placed) do
                        if dist(a, b, q.a, q.b) < gap_between(me, q) then free = false break end
                    end
                end
                if free then
                    me.a, me.b = a, b
                    placed[#placed + 1] = me
                    add(prefab, a, b, { decor = true, light = d.light or nil })
                    break
                end
            end
        end
    end

    -- The turf blob: a disc under the ring of plants, joined to a tapered
    -- band from the stone to the light. Negative
    -- inside; the value is the distance to its edge, in world units.
    local R0, R1 = 5.5, math.max(reach, 2) + 2
    local L = D * SQ
    local Rs = (opts.compact and Presets.COMPACT_RING or Presets.RING[2]) + 0.5
    local function Cover(x, z)
        local t = math.max(0, math.min(1, (x * L + z * L) / (D * D)))
        return math.min(dist(x, z, t * L, t * L) - (R0 + (R1 - R0) * t), dist(x, z, 0, 0) - Rs)
    end

    return { items = items, D = D, torches = torches, lights = lights, turf = def.turf, Cover = Cover }
end

return Presets
