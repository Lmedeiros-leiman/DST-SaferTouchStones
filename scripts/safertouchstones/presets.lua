-- Feature 2: the preset layouts around a Caves Touch Stone.
--
-- Pure geometry, no game calls: Build() returns every entity of one stone in
-- world units, the stone at (0, 0). Tests and the worldgen hook share it.
--
-- Frame: the light sits on the diagonal u = (1, 1)/sqrt(2) from the stone, so
-- the run to it never crosses a pig head (they sit 4 units out on each axis).
-- Preset shapes are written in a local frame around the light centre L:
-- a along u (positive = far side, away from the stone), b along
-- v = (-1, 1)/sqrt(2).

local Presets = {}

Presets.SPACING = 0.75     -- minimum distance between two torch plants
Presets.EDGE_BAND = 0.8    -- a plant this far past the light's edge is still a safe pick
Presets.FLOOR = 6          -- no light reaches closer than this to the stone
Presets.EDGE_MAX = 10      -- full presets roll their light edge in [FLOOR, EDGE_MAX]
Presets.PIGHEAD = 4
Presets.TORCHES = { { 3, 40 }, { 4, 40 }, { 5, 20 } }
Presets.COMPACT_TORCHES = 3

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
    local r = reg.R * math.sqrt(rng())
    local th = rng() * 2 * math.pi
    return reg.a0 + r * math.cos(th), reg.b0 + r * math.sin(th)
end

-- Places jobs = { {prefab, count, region}, ... } with Presets.SPACING between
-- all of them. Random dart throwing, never a lattice; restarts on a dead end.
-- A job with `points` instead of a region places those spots as given.
local function place_plants(rng, jobs)
    for _ = 1, 50 do
        local placed, ok = {}, true
        for _, job in ipairs(jobs) do
            if job.points ~= nil then
                for _, p in ipairs(job.points) do
                    placed[#placed + 1] = { prefab = job[1], a = p[1], b = p[2], plant = true }
                end
            end
            for _ = 1, job.points == nil and job[2] or 0 do
                local done = false
                for _ = 1, 400 do
                    local a, b = sample(rng, job[3])
                    if job[3].ok(a, b) then
                        local free = true
                        for _, p in ipairs(placed) do
                            if dist(a, b, p.a, p.b) < Presets.SPACING then free = false break end
                        end
                        if free then
                            placed[#placed + 1] = { prefab = job[1], a = a, b = b, plant = true }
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

-- Points on an arc of radius [r1, r2] around (0, 0), angles within +-span of
-- the far side, at least `gap` apart.
local function arc(rng, n, r1, r2, span, gap, avoid)
    local out = {}
    for _ = 1, n do
        for _ = 1, 200 do
            local th = rand(rng, -span, span)
            local r = rand(rng, r1, r2)
            local a, b = r * math.cos(th), r * math.sin(th)
            local free = true
            for _, p in ipairs(out) do
                if dist(a, b, p[1], p[2]) < gap then free = false break end
            end
            if free and avoid ~= nil and avoid(a, b) then free = false end
            if free then out[#out + 1] = { a, b } break end
        end
    end
    return out
end

local function in_lane(a, b) return a < 0 and math.abs(b) < 1.5 end
Presets.InLane = in_lane

-------------------------------------------------------------------------------
-- Preset definitions
--
-- lights(rng): { {prefab, a, b, anchor = bool} }. Anchor lights set the edge
--   distance (the night-proof light: mushroom trees, or the shaft).
-- plants(rng, n): jobs for n grass and n saplings (n = 2 * torches). The
--   sapling job's prefab is "sapling"; Build swaps it in twiggy worlds.
-- decor(rng, ctx): { {prefab, a, b} }.
-- ceiling: the anchor light's edge may be at most this far from the stone.

local function shaft(prefab) return function() return { { prefab, 0, 0, anchor = true } } end end
local function clump(a0, R) return function(_, n)
    local reg = region(a0, 0, R)
    return { { "grass", n, reg }, { "sapling", n, reg } }
end end

local function far_ferns(prefab, lo, hi, r1, r2, span)
    return function(rng)
        local out = {}
        for _, p in ipairs(arc(rng, randint(rng, lo, hi), r1, r2, span, 0.6)) do
            out[#out + 1] = { prefab, p[1], p[2] }
        end
        return out
    end
end

local function pair(prefab, gap)
    return function()
        return { { prefab, 0, gap / 2, anchor = true }, { prefab, 0, -gap / 2, anchor = true } }
    end
end

local function bulbs(choices, nmin, nmax)
    return function(rng)
        local out = { { "mushtree_small", 0, 0, anchor = true } }
        local n = randint(rng, nmin, nmax)
        local th0 = rng() * 2 * math.pi
        for i = 1, n do
            local th = th0 + (i - 1) * 2 * math.pi / n + rand(rng, -0.3, 0.3)
            local r = rand(rng, 0.6, 0.95)
            out[#out + 1] = { pick(rng, choices), r * math.cos(th), r * math.sin(th) }
        end
        return out
    end
end

local function bulb_plants(_, n)
    -- 2 torches' worth within reach of the tree's own light: lit even when every bulb is recharging.
    local core = math.min(n, 4)
    local inner = around({ { 0, 0 } }, 1.8)
    local outer = around({ { 0, 0 } }, 2.5)
    local jobs = { { "grass", core, inner }, { "sapling", core, inner } }
    if n > core then
        jobs[#jobs + 1] = { "grass", n - core, outer }
        jobs[#jobs + 1] = { "sapling", n - core, outer }
    end
    return jobs
end

local function stalagmites(tall)
    return function(rng)
        local full, med = "stalagmite", "stalagmite_med"
        if tall then full, med = "stalagmite_tall", "stalagmite_tall_med" end
        return {
            { full, rand(rng, 3.3, 3.6), 1.1 + rand(rng, -0.3, 0.3) },
            { med, rand(rng, 3.3, 3.6), -1.1 + rand(rng, -0.3, 0.3) },
        }
    end
end

local function sinkhole_decor(swamp)
    return function(rng, ctx)
        local tree = "evergreen"
        if not swamp and ctx.twiggytree_active then tree = "twiggytree" end
        local out = { { tree, rand(rng, 4.3, 4.7), rand(rng, -1, 1) } }
        if not swamp then
            for _, p in ipairs(arc(rng, randint(rng, 2, 4), 3.9, 4.5, math.rad(70), 0.6)) do
                out[#out + 1] = { "cave_fern", p[1], p[2] }
            end
        end
        return out
    end
end

local P = {}
Presets.ALL = P

P.sunbeam_patch = {
    lights = shaft("cavelight"), plants = clump(-1.5, 3),
    decor = far_ferns("cave_fern", 0, 2, 4.0, 4.5, math.rad(60)),
}
P.twin_lanterns = {
    lights = pair("mushtree_tall", 2.4),
    plants = function(_, n)
        local reg = around({ { 0, 1.2 }, { 0, -1.2 } }, 1.5 + Presets.EDGE_BAND)
        return { { "grass", n, reg }, { "sapling", n, reg } }
    end,
}
local function red_grotto(tall)
    return {
        lights = pair("mushtree_medium", 2.2),
        plants = function(_, n)
            local reg = around({ { 0, 1.1 }, { 0, -1.1 } }, 1.25 + Presets.EDGE_BAND)
            return { { "grass", n, reg }, { "sapling", n, reg } }
        end,
        decor = stalagmites(tall),
    }
end
P.red_grotto = red_grotto(false)
P.red_grotto_tall = red_grotto(true)
P.bone_hollow = {
    lights = pair("mushtree_tall", 2.6),
    plants = function(_, n)
        local R = 1.5 + Presets.EDGE_BAND
        local a = around({ { 0, 1.3 } }, R)
        local b = around({ { 0, -1.3 } }, R)
        return { { "grass", n, a }, { "sapling", n, b } }
    end,
    decor = function(rng)
        local out = {}
        for i = 1, randint(rng, 1, 2) do
            out[#out + 1] = { "houndbone", rand(rng, 2.6, 3.0), -1.3 + (i - 1.5) * 0.8 }
        end
        return out
    end,
}
local TRIANGLE = {}
for i = 0, 2 do
    local th = i * 2 * math.pi / 3
    TRIANGLE[#TRIANGLE + 1] = { 1.155 * math.cos(th), 1.155 * math.sin(th) }
end
P.green_hollow = {
    lights = function()
        local out = {}
        for _, t in ipairs(TRIANGLE) do out[#out + 1] = { "mushtree_small", t[1], t[2], anchor = true } end
        return out
    end,
    plants = function(_, n)
        local reg = around(TRIANGLE, 1 + Presets.EDGE_BAND)
        return { { "grass", n, reg }, { "sapling", n, reg } }
    end,
    decor = function(rng)
        local out = {}
        for i = 1, randint(rng, 3, 5) do
            out[#out + 1] = { "cave_fern", rand(rng, 3.2, 3.8), rand(rng, -1.6, 1.6) }
        end
        return out
    end,
}
P.sinkhole_meadow = { lights = shaft("cavelight_small"), plants = clump(0, 3.3), decor = sinkhole_decor(false) }
P.sinkhole_meadow_swamp = { lights = shaft("cavelight_small"), plants = clump(0, 3.3), decor = sinkhole_decor(true) }
P.warren_verge = {
    lights = shaft("cavelight_small"),
    plants = function(_, n)
        local reg = region(0, 0, 3.3, function(_, b) return math.abs(b) >= 0.75 end)
        return { { "grass", n, reg }, { "sapling", n, reg } }
    end,
    decor = far_ferns("cave_fern", 5, 8, 4.0, 4.6, math.rad(60)),
}
P.lit_path = {
    lights = shaft("cavelight"),
    plants = function(rng, n)
        -- Two loose lines along the bearing, from the beam's near edge inward:
        -- gaps of at least SPACING plus random slack, a little sideways jitter.
        local function line(b0)
            local slack = (9.4 - (n - 1) * 0.8) / (n - 1)
            local pts, a = {}, -4.7
            for i = 1, n do
                pts[i] = { a, b0 + rand(rng, -0.12, 0.12) }
                a = a + 0.8 + rand(rng, 0, slack)
            end
            return pts
        end
        return { { "grass", n, points = line(0.5) }, { "sapling", n, points = line(-0.5) } }
    end,
}
P.two_banks = {
    lights = shaft("cavelight_small"),
    plants = function(_, n)
        return {
            { "grass", n, region(0, 0, 3.3, function(_, b) return b >= 0.75 end) },
            { "sapling", n, region(0, 0, 3.3, function(_, b) return b <= -0.75 end) },
        }
    end,
}
P.fairy_ring = {
    lights = shaft("cavelight"),
    plants = function(_, n)
        local band = region(0, 0, 4, function(a, b)
            local d = dist(a, b, 0, 0)
            return d >= 3 and d <= 4
        end)
        return { { "ring", 2 * n, band } } -- split into grass and saplings by angle in Build
    end,
    decor = function() return { { "cave_fern", 0, 0 } } end,
}
P.swamp_edge = {
    lights = shaft("cavelight_small"), plants = clump(0, 3.3),
    decor = function(rng)
        local out = {}
        for _, p in ipairs(arc(rng, randint(rng, 2, 3), 4.3, 5.0, math.rad(70), 0.8)) do
            out[#out + 1] = { "reeds", p[1], p[2] }
        end
        local th = rand(rng, -math.rad(40), math.rad(40))
        out[#out + 1] = { "marsh_tree", 5.6 * math.cos(th), 5.6 * math.sin(th) }
        return out
    end,
}
P.stone_clearing = {
    lights = shaft("cavelight_small"), plants = clump(0, 3.3),
    decor = function(rng)
        local out = {}
        for _, p in ipairs(arc(rng, randint(rng, 3, 5), 4.3, 5.0, math.rad(75), 2.0)) do
            out[#out + 1] = { pick(rng, { "rock_flintless", "stalagmite_tall_low" }), p[1], p[2] }
        end
        return out
    end,
}
P.bulb_bed = {
    lights = bulbs({ "flower_cave", "flower_cave_double", "flower_cave_triple" }, 3, 4),
    plants = bulb_plants,
}
P.mud_glowbed = {
    lights = bulbs({ "flower_cave", "flower_cave_double" }, 4, 4),
    plants = bulb_plants,
    decor = function(rng)
        local out = {}
        for _, p in ipairs(arc(rng, 3, 2.9, 3.4, math.rad(150), 0.8, in_lane)) do
            out[#out + 1] = { "cave_fern", p[1], p[2] }
        end
        out[#out + 1] = { "stalagmite_tall_low", rand(rng, 3.7, 4.0), rand(rng, -0.8, 0.8) }
        return out
    end,
}
P.fumarole_oasis = {
    lights = shaft("cavelight"), plants = clump(-1.5, 3), ceiling = 12,
    decor = function(rng)
        local out = {}
        for _, p in ipairs(arc(rng, randint(rng, 4, 6), 4.3, 5.2, math.pi, 0.8, in_lane)) do
            out[#out + 1] = { "cave_fern_withered", p[1], p[2] }
        end
        -- Within 3 of the beam's centre, on its far half: lit by day, and
        -- their 2.66 peak radius stays clear of the floor.
        for _, p in ipairs(arc(rng, randint(rng, 1, 2), 0.5, 3, math.rad(80), 0.8)) do
            out[#out + 1] = { "flower_cave_withered", p[1], p[2], light = true }
        end
        return out
    end,
}

-- Compact versions must need less room than the full ones: the large shafts
-- keep their plants in a tight clump near the stone side, and the bulb beds
-- use single Light Flowers (radius 3), whose smaller flare lets the cluster
-- sit closer to the stone.
for _, id in ipairs({ "sunbeam_patch", "lit_path", "fairy_ring", "fumarole_oasis" }) do
    P[id].compact_plants = clump(-2, 2.5)
end
P.bulb_bed.compact_lights = bulbs({ "flower_cave" }, 3, 3)
P.mud_glowbed.compact_lights = bulbs({ "flower_cave" }, 3, 3)

for id, def in pairs(P) do
    def.id = id
    def.ceiling = def.ceiling or 18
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

local function peak_radius(prefab)
    local r = LIGHT_RADIUS[prefab] or 0
    if prefab:find("^flower_cave") then r = r * BULB_FLARE end
    return r
end
Presets.PeakRadius = peak_radius

-- Distance from the stone to the anchor light's nearest edge, and to every
-- light's nearest peak edge, for the light centre at D along the diagonal.
local function edges(lights, D)
    local anchor, any = math.huge, math.huge
    for _, l in ipairs(lights) do
        local d = dist(D + l[2], l[3], 0, 0)
        if l.anchor then anchor = math.min(anchor, d - LIGHT_RADIUS[l[1]]) end
        any = math.min(any, d - peak_radius(l[1]))
    end
    return anchor, any
end

-------------------------------------------------------------------------------
-- Build

-- opts:
--   rng                 function returning [0, 1)
--   torches             3 to 5 (default: rolled)
--   compact             light edge at the floor, 3 torches, no decor
--   twiggy              saplings are inactive in this world
--   sapling_mult        world sapling setting below default (twiggy worlds only)
--   twiggytree_active   twiggy trees exist in this world
-- Returns { items = { {prefab, x, z, plant = bool, light = bool} }, D = light distance }
function Presets.Build(id, opts)
    local def = P[id]
    assert(def ~= nil, "unknown preset " .. tostring(id))
    local rng = opts.rng or math.random
    local torches = opts.torches
    if opts.compact then torches = Presets.COMPACT_TORCHES end
    torches = torches or Presets.RollTorches(rng)
    local n = 2 * torches

    local lights = (opts.compact and def.compact_lights or def.lights)(rng)
    local edge = Presets.FLOOR
    if not opts.compact then edge = rand(rng, Presets.FLOOR, math.min(Presets.EDGE_MAX, def.ceiling)) end

    local plants = place_plants(rng, (opts.compact and def.compact_plants or def.plants)(rng, n))
    assert(plants ~= nil, "no room for the plants of " .. id)
    if plants[1] ~= nil and plants[1].prefab == "ring" then
        table.sort(plants, function(p, q) return math.atan2(p.b, p.a) < math.atan2(q.b, q.a) end)
        for i, p in ipairs(plants) do p.prefab = (i % 2 == 1) and "grass" or "sapling" end
    end

    local decor = {}
    if not opts.compact and def.decor ~= nil then decor = def.decor(rng, opts) end

    -- Lights for the floor: the preset's lights plus any glowing decor.
    local all_lights = {}
    for _, l in ipairs(lights) do all_lights[#all_lights + 1] = l end
    for _, d in ipairs(decor) do
        if d.light then all_lights[#all_lights + 1] = { d[1], d[2], d[3] } end
    end
    local D = math.max(
        solve(function(x) return (edges(lights, x)) end, edge),
        solve(function(x) local _, any = edges(all_lights, x) return any end, Presets.FLOOR))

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

    local twigs_left
    if opts.twiggy then
        twigs_left = math.floor(n * (opts.sapling_mult or 1) + 0.5)
    end
    local far = -math.huge
    for _, p in ipairs(plants) do
        far = math.max(far, p.a)
        if p.prefab == "sapling" and opts.twiggy then
            if twigs_left > 0 then
                twigs_left = twigs_left - 1
                add("twigs", p.a, p.b, { plant = true })
            end
        else
            add(p.prefab, p.a, p.b, { plant = true })
        end
    end

    for _, d in ipairs(decor) do add(d[1], d[2], d[3], { light = d.light or nil, decor = true }) end

    if opts.twiggy and opts.twiggytree_active and not opts.compact then
        -- The long-term twig source for whoever brings an axe.
        local count = randint(rng, 1, 2)
        local placed = 0
        for _ = 1, 400 do
            if placed >= count then break end
            local a, b = far + rand(rng, 0.8, 3.0), rand(rng, -3, 3)
            local free = true
            for _, it in ipairs(items) do
                local ia = (it.x + it.z) * SQ - D
                local ib = (it.z - it.x) * SQ
                local need = Presets.BLOCKERS[it.prefab] and 1.5 or (it.plant and Presets.SPACING or 0.5)
                if dist(a, b, ia, ib) < need then free = false break end
            end
            if free then
                add("twiggytree", a, b, { decor = true })
                placed = placed + 1
            end
        end
    end

    return { items = items, D = D, torches = torches, lights = lights }
end

return Presets
