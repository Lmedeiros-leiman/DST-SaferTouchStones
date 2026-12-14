-- Feature 2: the preset layouts around a Caves Touch Stone.
--
-- Pure geometry, no game calls: Build() returns every entity of one stone in
-- world units, the stone at (0, 0). Tests and the worldgen hook share it.
--
-- The scene is centred on the stone. The light is on it: a light shaft falls
-- on the stone itself; mushroom trees, which can't stand on it, stand at the
-- corners of its wood floor. The torch plants are scattered in small groups
-- all around, one torch's worth of them where the light reaches. No ground is
-- painted but the stone's own wood floor: the biome's floor stays.
--
-- Shapes are written in a frame turned 45 degrees from the layout's axes:
-- a along (1, 1)/sqrt(2), b along (-1, 1)/sqrt(2). The pig heads stand 4 units
-- out on the layout's axes, so the frame's axes point at the wood floor's
-- corners.

local Presets = {}

Presets.SPACING = 0.75     -- minimum distance between two torch plants
Presets.EDGE_BAND = 0.8    -- a plant this far past the light's edge is still a safe pick
Presets.WOOD = 4.6         -- plants and decor keep outside this half-square: the wood floor and pig heads
Presets.RING = 10.5         -- torch plants grow within this radius of the stone
Presets.COMPACT_RING = 6.5 -- the compact form's ring radius
Presets.GROUP_GAP = 3      -- minimum distance between the centres of two plant groups
Presets.GROUP_SPREAD = 1.3 -- a group's plants stand within this of its centre
Presets.LIT_TORCHES = 1    -- this many torches' worth of plants always grow in the light
Presets.CORNER = { 5.3, 5.7 } -- mushroom trees stand this far from the stone, at the wood floor's corners
Presets.PIGHEAD = 4
Presets.TORCHES = { { 3, 40 }, { 4, 40 }, { 5, 20 } }
Presets.COMPACT_TORCHES = 3

local SQ = math.sqrt(0.5)
local TRUNK = 0.6          -- plants keep this far from a mushroom tree's trunk

local LIGHT_RADIUS = {
    cavelight = 5,
    mushtree_tall = 1.5, mushtree_medium = 1.25, mushtree_small = 1,
    flower_cave = 3, flower_cave_withered = 2,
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

-- Off the wood floor and clear of the pig heads. Layout axes:
-- x = (a - b) / sqrt 2, z = (a + b) / sqrt 2.
local function off_wood(a, b)
    return math.max(math.abs(a - b), math.abs(a + b)) * SQ >= Presets.WOOD
end

-- A plant region: sampled uniformly from the disc (a0, b0, R), kept where ok(a, b).
local function region(a0, b0, R, ok)
    return { a0 = a0, b0 = b0, R = R, ok = ok or function() return true end }
end

local function sample(rng, reg)
    local r = reg.R * math.sqrt(rng())
    local th = rng() * 2 * math.pi
    return reg.a0 + r * math.cos(th), reg.b0 + r * math.sin(th)
end

-- Places jobs = { {prefab, count, region, lit = bool}, ... }.
-- Random dart throwing; restarts on a dead end.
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
                        for _, p in ipairs(placed) do
                            if dist(a, b, p.a, p.b) < Presets.SPACING then free = false break end
                        end
                        if free then
                            placed[#placed + 1] = { prefab = job[1], a = a, b = b, plant = true, lit = job.lit, bed = job.bed }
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

local function is_tree(prefab) return prefab:find("^mushtree") ~= nil end
local function is_shaft(prefab) return prefab:find("^cavelight") ~= nil end

-------------------------------------------------------------------------------
-- Template pieces
--
-- lights(rng, compact): { {prefab, a, b, anchor = bool} }. Anchor lights are
--   the ones that stay lit on their own (the shaft, mushroom trees).
-- plants(n, ctx): jobs for the lit plants, n grass and n saplings. The sapling
--   job's prefab is "sapling"; Build swaps it in twiggy worlds.
-- decor: { {prefab, count, at, light = bool} }. prefab is a name, a list to
--   pick from, or function(ctx). count is a number or {lo, hi}. at(rng, ctx)
--   returns one candidate spot; Build keeps it off the wood floor and off
--   everything placed before it. Decor is dressing: a piece with no free spot
--   is left out.

local function shaft() return { { "cavelight", 0, 0, anchor = true } } end

-- The wood floor's four corners lie on the frame's axes.
local CORNERS = { { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } }

-- Three trees at three of the corners; the compact form keeps two, opposite.
local function corners(prefab)
    return function(rng, compact)
        local skip = randint(rng, 1, 4)
        local out = {}
        for i, c in ipairs(CORNERS) do
            local keep = i ~= skip
            if compact then keep = i % 2 == skip % 2 end
            if keep then
                local r, slip = rand(rng, Presets.CORNER[1], Presets.CORNER[2]), rand(rng, -0.3, 0.3)
                out[#out + 1] = { prefab, c[1] * r - c[2] * slip, c[2] * r + c[1] * slip, anchor = true }
            end
        end
        return out
    end
end

-- One small mushroom tree at a corner keeps a few Light Flowers lit. The bulbs
-- stand on the tree's outer side.
local BULB_TREE = 5.4
local function bulbs(nmin, nmax)
    return function(rng, compact)
        local out = { { "mushtree_small", BULB_TREE, 0, anchor = true } }
        local n = compact and nmin or randint(rng, nmin, nmax)
        for i = 1, n do
            local th = -1.2 + (i - 1) * 2.4 / (n - 1) + rand(rng, -0.2, 0.2)
            local r = rand(rng, 0.6, 0.95)
            out[#out + 1] = { "flower_cave", BULB_TREE + r * math.cos(th), r * math.sin(th) }
        end
        return out
    end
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

-- Under the beam: within its radius plus the edge band.
local function under_shaft(n)
    local reg = region(0, 0, LIGHT_RADIUS.cavelight + 0.6)
    return { { "grass", n, reg }, { "sapling", n, reg } }
end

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

-- Within reach of the small tree's own light, lit even while every bulb is
-- recharging.
local function bulb_plants(n)
    local reg = around({ { BULB_TREE, 0 } }, 1.8)
    return { { "grass", n, reg }, { "sapling", n, reg } }
end

-- Decor spots: around the stone, any direction, r1 to r2 out.
local function ring_at(r1, r2)
    return function(rng)
        local th, r = rng() * 2 * math.pi, rand(rng, r1, r2)
        return r * math.cos(th), r * math.sin(th)
    end
end
-- Within `span` of the frame's +a axis, r1 to r2 out.
local function at_arc(r1, r2, span)
    return function(rng)
        local th, r = rand(rng, -span, span), rand(rng, r1, r2)
        return r * math.cos(th), r * math.sin(th)
    end
end

local function big_tree(ctx) return ctx.opts.twiggytree_active and "twiggytree" or "evergreen" end
local FERNS = { "cave_fern", { 3, 6 }, ring_at(5, 10.5) }

local P = {}
Presets.ALL = P

-- Meadow: a sinkhole light falls on the stone, with a pocket of the surface
-- under it, as in the game's own GrassySinkhole and EvergreenSinkhole set pieces.
local function meadow(def)
    def.lights = shaft
    def.plants = under_shaft
    return def
end
P.meadow = meadow({
    decor = { FERNS, { big_tree, 1, ring_at(7, 8.8) } },
})
P.meadow_forest = meadow({
    decor = { FERNS, { big_tree, { 2, 3 }, ring_at(6.5, 8.8) } },
})
P.meadow_swamp = meadow({
    decor = {
        { "reeds", { 4, 6 }, ring_at(5, 9) },
        { "marsh_tree", 1, ring_at(8, 9) },
    },
})
-- The fumarole's one pocket of life: withered at the rim, alive under the beam.
P.fumarole_oasis = meadow({
    decor = {
        { "cave_fern_withered", { 5, 8 }, ring_at(6.5, 9.3) },
        -- At the beam's edge, so the beam lights them by day.
        { "flower_cave_withered", { 1, 2 }, ring_at(4.7, 5.4), light = true },
    },
})

-- Village: the meadow as a bunnyman's garden. Two beds on one side of the
-- stone, grass in one and saplings in the other, a path between them from the
-- stone to a hutch. Rabbit biomes only (see biomes.lua and worldgen.lua):
-- bunnymen attack monster characters and anyone carrying meat, so a hutch goes
-- only where hutches already are.
local BED_ROWS, BED_COLS, BED_JITTER = { 6.9, 8.0 }, { 0.9, 2.0 }, 0.12
P.meadow_village = meadow({
    beds = 2, -- torches' worth planted in the beds; the full form only
    path = 11, -- decor keeps off the path from the stone this far; the hutch stands beyond
    decor = {
        { "rabbithouse", 1, at_arc(11.5, 12, math.rad(5)) },
        FERNS,
    },
})
local function beds()
    local jobs = {}
    for _, bed in ipairs({ { -1, "grass" }, { 1, "sapling" } }) do
        for _, a in ipairs(BED_ROWS) do
            for _, b in ipairs(BED_COLS) do
                jobs[#jobs + 1] = { bed[2], 1, region(a, bed[1] * b, BED_JITTER), bed = true }
            end
        end
    end
    return jobs
end

-- Shrine: mushroom trees at the corners of the stone's wood floor.
local function shrine(prefab, def)
    def.lights = corners(prefab)
    def.plants = under_trees
    return def
end
local BONES = { "houndbone", { 1, 2 }, ring_at(5, 8) }
local function stalagmites(full, med)
    return { { full, med }, 2, ring_at(7.5, 9) }
end
local SHORT = stalagmites("stalagmite", "stalagmite_med")
local TALL = stalagmites("stalagmite_tall", "stalagmite_tall_med")

P.shrine_blue = shrine("mushtree_tall", { decor = { FERNS, BONES } })
P.shrine_red = shrine("mushtree_medium", { decor = { FERNS, SHORT } })
P.shrine_red_rocky = shrine("mushtree_medium", { decor = { FERNS, TALL } })
P.shrine_green = shrine("mushtree_small", { decor = { FERNS } })

P.bulb_bed = {
    lights = bulbs(3, 4),
    plants = bulb_plants,
    decor = {
        FERNS,
        { "stalagmite_tall_low", 1, ring_at(7.5, 9) },
    },
}

for id, def in pairs(P) do def.id = id end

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
--   compact             a smaller ring, 3 torches, no decor
--   twiggy              saplings are inactive in this world
--   sapling_mult        world sapling setting below default (twiggy worlds only)
--   twiggytree_active   twiggy trees exist in this world
-- Returns {
--   items = { {prefab, x, z, plant, lit, bed, light, anchor, decor} },
--   torches, lights }
function Presets.Build(id, opts)
    local def = P[id]
    assert(def ~= nil, "unknown preset " .. tostring(id))
    local rng = opts.rng or math.random
    local torches = opts.torches
    if opts.compact then torches = Presets.COMPACT_TORCHES end
    torches = torches or Presets.RollTorches(rng)
    local n = 2 * torches
    local lit = math.min(n, 2 * Presets.LIT_TORCHES)
    local reach = opts.compact and Presets.COMPACT_RING or Presets.RING

    local lights = def.lights(rng, opts.compact)
    local ctx = { lights = lights, opts = opts }

    -- Around the stone, every direction: off the wood floor, inside the ring,
    -- clear of the lights' trunks.
    local function in_ring(a, b)
        if a * a + b * b > reach * reach or not off_wood(a, b) then return false end
        for _, l in ipairs(lights) do
            if not is_shaft(l[1]) and dist(a, b, l[2], l[3]) < TRUNK then return false end
        end
        return true
    end

    -- The lit plants: where the ring meets the light.
    local jobs = def.plants(lit, ctx)
    for _, job in ipairs(jobs) do
        local reg = job[3]
        job[3] = region(reg.a0, reg.b0, reg.R, function(a, b) return reg.ok(a, b) and in_ring(a, b) end)
        job.lit = true
    end
    local left = n - lit
    if def.beds ~= nil and not opts.compact then
        for _, job in ipairs(beds()) do jobs[#jobs + 1] = job end
        left = left - 2 * def.beds
    end
    -- The rest grow as the cave grows them: grass in tufts of 2 or 3,
    -- saplings alone or in pairs, each group somewhere around the stone at
    -- its own distance. No even spacing; the only rule is that the groups
    -- don't all fall on one side.
    local groups = {}
    local function split(prefab, count, lo, hi)
        while count > 0 do
            local k = math.min(count, randint(rng, lo, hi))
            groups[#groups + 1] = { prefab, k }
            count = count - k
        end
    end
    split("grass", left, 2, 3)
    split("sapling", left, 1, 2)
    local centres
    for _ = 1, 200 do
        centres = {}
        local sides = {}
        for g = 1, #groups do
            for _ = 1, 60 do
                local th = rng() * 2 * math.pi
                local r = math.sqrt(rand(rng, (Presets.WOOD + 0.8) ^ 2, (reach - 1) ^ 2)) -- even over the area
                local a, b = r * math.cos(th), r * math.sin(th)
                local free = in_ring(a, b)
                for _, c in ipairs(centres) do
                    if dist(a, b, c[1], c[2]) < Presets.GROUP_GAP then free = false break end
                end
                if free then
                    centres[g] = { a, b }
                    sides[(a - b >= 0 and 1 or 0) + (a + b >= 0 and 2 or 0)] = true -- quarters of the layout's own axes
                    break
                end
            end
            if centres[g] == nil then break end
        end
        local n_sides = 0
        for _ in pairs(sides) do n_sides = n_sides + 1 end
        if #centres == #groups and n_sides >= math.min(3, #groups) then break end
        centres = nil
    end
    assert(centres ~= nil or #groups == 0, "no room for the plant groups of " .. id)
    for g, group in ipairs(groups) do
        jobs[#jobs + 1] = { group[1], group[2], region(centres[g][1], centres[g][2], Presets.GROUP_SPREAD, in_ring) }
    end
    local plants = place_plants(rng, jobs)
    assert(plants ~= nil, "no room for the plants of " .. id)

    -- Everything placed so far, for the decor to avoid.
    local placed = {}
    for _, l in ipairs(lights) do
        if not is_shaft(l[1]) then
            placed[#placed + 1] = { prefab = l[1], a = l[2], b = l[3], trunk = true }
        end
    end
    for _, p in ipairs(plants) do placed[#placed + 1] = p end

    local items = {}
    local function add(prefab, a, b, flags)
        local it = { prefab = prefab, x = (a - b) * SQ, z = (a + b) * SQ }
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
    for _, p in ipairs(plants) do
        if p.prefab == "sapling" and opts.twiggy then
            if twigs_left > 0 then
                twigs_left = twigs_left - 1
                add("twigs", p.a, p.b, { plant = true, lit = p.lit or nil, bed = p.bed or nil })
            end
        else
            add(p.prefab, p.a, p.b, { plant = true, lit = p.lit or nil, bed = p.bed or nil })
        end
    end

    local decor = {}
    if not opts.compact then
        for _, d in ipairs(def.decor or {}) do decor[#decor + 1] = d end
        if opts.twiggy and opts.twiggytree_active then
            -- The long-term twig source for whoever brings an axe.
            decor[#decor + 1] = { "twiggytree", { 1, 2 }, ring_at(7, 9) }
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
                local free = off_wood(a, b)
                    and not (def.path and prefab ~= "rabbithouse" and a >= 0 and a < def.path and math.abs(b) < 1.5)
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

    return { items = items, D = 0, torches = torches, lights = lights }
end

return Presets
