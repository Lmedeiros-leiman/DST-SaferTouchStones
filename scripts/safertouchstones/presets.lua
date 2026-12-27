-- Feature 2: the preset layouts around a Caves Touch Stone.
--
-- Pure geometry, no game calls: Build() returns every entity of one stone in
-- world units, the stone at (0, 0). Tests and the worldgen hook share it.
--
-- The scene is centred on the stone. A light shaft falls on the stone itself.
-- Mushroom trees can't stand on it: one stands by a corner of its wood floor,
-- with a Light Flower under it to mark the first torch. A shrine, in a
-- mushroom forest, has two more further out on the cave floor; everywhere
-- else that needs a light at night, the one small tree is all the fungus
-- there is. The torch plants are scattered in small groups around the stone,
-- one torch's worth of them where the light reaches. No ground is painted but
-- the stone's own wood floor: the biome's floor stays. The fumarole's oasis is the
-- exception: its living plants stand on turf.
--
-- The layout reserves a square, and the cave grows nothing of its own inside
-- it. The square is sized by what the scene needs (the stone, the light, the
-- torch plants); the dressing then goes inside it, corners included, and is
-- what the room around it grows: boulders in the rocky caves, stalagmites in
-- the bat caves, caps in a mushroom forest. Dressing never makes the square
-- bigger.
--
-- The first torch's worth (2 grass, 2 saplings) grows as one group in the
-- light, by one side of the wood floor or under one tree, so a revived player
-- makes a torch without crossing the platform. Dressing grows in clusters:
-- stands of reeds, groups of stalagmites, clumps of ferns.
--
-- Shapes are written in a frame turned 45 degrees from the layout's axes:
-- a along (1, 1)/sqrt(2), b along (-1, 1)/sqrt(2). The pig heads stand 4 units
-- out on the layout's axes, so the frame's axes point at the wood floor's
-- corners.

local Presets = {}

Presets.SPACING = 0.75     -- minimum distance between two torch plants
Presets.EDGE_BAND = 0.8    -- a plant this far past the light's edge is still a safe pick
Presets.WOOD = 4.6         -- plants and decor keep outside this half-square: the wood floor and pig heads
Presets.RING = 10.5        -- torch plants grow within this radius of the stone
Presets.COMPACT_RING = 6.5 -- the compact form's ring radius
Presets.LIT_SPREAD = 1.8   -- the lit group under a light shaft stands within this of its centre
Presets.GROUP_GAP = 3      -- minimum distance between the centres of two plant groups
Presets.GROUP_SPREAD = 1.3 -- a group's plants stand within this of its centre
Presets.LIT_TORCHES = 1    -- this many torches' worth of plants always grow in the light
Presets.NEAR_TREE = { 6.3, 6.8 } -- a shrine's one tree by the platform: just off a corner of the wood floor
Presets.FAR_TREE = { 6.8, 8 }    -- its other trees, out on the cave floor
Presets.COMPACT_TREE = { 6.3, 7.2 } -- the compact form's second tree, past the opposite corner
Presets.TREE_GAP = 2.5           -- minimum distance between two mushroom trees
-- A scene marked `airy` keeps its pieces further apart, in the full form.
Presets.AIRY = {
    tree = 5,    -- between two mushroom trees
    lit = 1.4,   -- between two of the lit plants
    trunk = 1.2, -- from a lit plant to its tree's trunk
    other = 2.6, -- from any other plant to a trunk
    decor = 1.6, -- from a tree or a rock to the rest of the dressing and the plants
}
Presets.PIGHEAD = 4
Presets.TORCHES = { { 3, 70 }, { 4, 30 } }
Presets.BARREN_TORCHES = 3 -- where no grass or sapling grows, every one of them is foreign
Presets.COMPACT_TORCHES = 2
Presets.TWIGGY_TREES = 2   -- at most this many twiggy trees in a scene
Presets.HUTCH = { 17, 17.5 } -- the village hutch's distance from the stone, past a bunnyman's 16-unit reach
Presets.LONE_TREE = "mushtree_small" -- the one tree of a scene outside the mushroom forests
Presets.MARGIN = 0.25      -- tiles kept between an item and the edge of the reserved square
Presets.TILE = 4

local SQ = math.sqrt(0.5)
local TRUNK = 0.6          -- plants keep this far from a mushroom tree's trunk

local LIGHT_RADIUS = {
    cavelight = 5,
    mushtree_tall = 1.5, mushtree_medium = 1.25, mushtree_small = 1,
    flower_cave = 3, flower_cave_withered = 2,
}
Presets.LIGHT_RADIUS = LIGHT_RADIUS

-- The default camera looks at the stone along the frame's b axis, from its
-- positive end (Worldgen.BuildLayout keeps the game from turning the layout).
-- Nothing tall stands in this wedge: it would cover the stone, or a player
-- waking up on it.
local FRONT_HALF, FRONT_REACH = math.tan(math.rad(30)), 11.5
local TALL_ONES = { evergreen = true, twiggytree = true, marsh_tree = true, rabbithouse = true }
function Presets.InFront(a, b)
    return b > 0 and math.abs(a) < b * FRONT_HALF and a * a + b * b < FRONT_REACH * FRONT_REACH
end
function Presets.IsTall(prefab)
    return TALL_ONES[prefab] or prefab:find("^mushtree") ~= nil
end

-- Entities with physics radius 1 (rocks, stalagmites) keep a 1 unit gap to plants.
Presets.BLOCKERS = {
    stalagmite = true, stalagmite_med = true, stalagmite_low = true,
    stalagmite_tall = true, stalagmite_tall_med = true, stalagmite_tall_low = true,
    rock_flintless = true, rock_flintless_med = true, rock_flintless_low = true,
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

-- A shift c in [lo, hi] with c - f a whole number, nearest the middle; nil if none.
local function shift(lo, hi, f)
    if lo > hi then return nil end
    local c = math.floor((lo + hi) / 2 - f + 0.5) + f
    if c < lo then c = c + 1 elseif c > hi then c = c - 1 end
    if c < lo - 1e-9 or c > hi + 1e-9 then return nil end
    return c
end

-- The smallest square of whole tiles that holds every item with MARGIN to
-- spare: N tiles a side, its centre (cx, cy) tiles from the stone. The stone
-- keeps a tile corner, as in vanilla: N/2 - cx is a whole number, so for odd N
-- the stone sits half a tile off the square's centre.
function Presets.Square(items)
    local minx, maxx, miny, maxy = math.huge, -math.huge, math.huge, -math.huge
    for _, it in ipairs(items) do
        local tx, ty = it.x / Presets.TILE, it.z / Presets.TILE
        minx, maxx = math.min(minx, tx), math.max(maxx, tx)
        miny, maxy = math.min(miny, ty), math.max(maxy, ty)
    end
    local N = 2
    while true do
        local half, f = N / 2 - Presets.MARGIN, (N / 2) % 1
        local cx, cy = shift(maxx - half, minx + half, f), shift(maxy - half, miny + half, f)
        if cx ~= nil and cy ~= nil then return { N = N, cx = cx, cy = cy } end
        N = N + 1
    end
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
                            local gap = job.lit and p.lit and job.gap or Presets.SPACING
                            if dist(a, b, p.a, p.b) < gap then free = false break end
                        end
                        if free then
                            placed[#placed + 1] = { prefab = job[1], a = a, b = b, plant = true, lit = job.lit, bed = job.bed, group = job.group }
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

-- Splits count into groups of lo to hi, leaving no group of 1 where a bigger
-- one can absorb it.
local function split_count(rng, count, lo, hi)
    local out = {}
    while count > 0 do
        local k = math.min(count, randint(rng, lo, hi))
        if count - k == 1 and lo > 1 then
            if k > lo then k = k - 1 elseif k < hi then k = k + 1 end
        end
        out[#out + 1] = k
        count = count - k
    end
    return out
end

-------------------------------------------------------------------------------
-- Template pieces
--
-- lights(rng, compact): { {prefab, a, b, anchor = bool} }. Anchor lights are
--   the ones that stay lit on their own (the shaft, mushroom trees).
-- plants(n, ctx): jobs for the lit plants, n grass and n saplings, all in one
--   group. The sapling job's prefab is "sapling"; Build swaps it in twiggy
--   worlds.
-- decor: { {prefab, count, at, light = bool, cluster = {lo, hi}, spread = r,
--   needed = bool} }. `rooms` holds other lists, by room name, for rooms that
--   grow much more or less than the scene's usual one. prefab is a name, a list to pick from, or function(ctx).
--   count is a number or {lo, hi}. at(rng, ctx) returns one candidate spot;
--   Build keeps it off the wood floor, off everything placed before it and
--   inside the reserved square (ctx.box). With `cluster`, the count is split
--   into clusters of lo to hi: at() places each cluster's first piece, the
--   rest stand within `spread` of it. Decor is dressing: a piece with no free
--   spot is left out. A `needed` piece is placed before the square is sized,
--   and the square grows to hold it.
-- airy: the pieces keep further apart (Presets.AIRY).
-- torches: a fixed number of torches' worth of plants, where it isn't rolled.

local function shaft() return { { "cavelight", 0, 0, anchor = true } } end

-- The wood floor's corners lie on the frame's axes. The fourth, (0, 1), is the
-- one in front of the default camera: no tree there.
local CORNERS = { { 1, 0 }, { -1, 0 }, { 0, -1 } }
local SIDES = { { 1, 0 }, { -1, 0 } }

-- A Light Flower turns on only while light reaches it, so it stands this far
-- from a mushroom tree's trunk: inside the smallest tree's light (radius 1).
local BULB_REACH = { 0.6, 0.95 }
local BULB_GAP = 0.55 -- between two of them

-- Three trees, none on the wood floor. The first stands by the platform, just
-- off one corner, with a Light Flower on its outer side: the first torch's
-- plants grow under it. The other two stand further out, one on each side of
-- it, at their own angles and distances, never as mirror images. The compact
-- form keeps one of them, past the opposite corner, so it uses the two side ones.
local function grove(prefab, airy)
    local gap = airy and Presets.AIRY.tree or Presets.TREE_GAP
    return function(rng, compact)
        local c = pick(rng, compact and SIDES or CORNERS)
        local r, slip = rand(rng, Presets.NEAR_TREE[1], Presets.NEAR_TREE[2]), rand(rng, -0.5, 0.5)
        local na, nb = c[1] * r - c[2] * slip, c[2] * r + c[1] * slip
        local out = { { prefab, na, nb, anchor = true, near = true } }
        local base = math.atan2(nb, na) -- the near tree's bearing from the stone
        local th, fr = base + rand(rng, -1, 1), rand(rng, BULB_REACH[1], BULB_REACH[2])
        out[#out + 1] = { "flower_cave", na + fr * math.cos(th), nb + fr * math.sin(th) }

        local function tree(angle, range)
            local d = rand(rng, range[1], range[2])
            out[#out + 1] = { prefab, d * math.cos(base + angle), d * math.sin(base + angle), anchor = true }
        end
        if compact then
            tree(math.pi + rand(rng, -0.15, 0.15), Presets.COMPACT_TREE)
        else
            local t1, t2
            local function in_front(angle)
                return Presets.InFront(math.cos(base + angle), math.sin(base + angle))
            end
            repeat
                t1, t2 = rand(rng, math.rad(75), math.rad(165)), rand(rng, math.rad(75), math.rad(165))
            until math.abs(t1 - t2) >= math.rad(15) and (not airy or t1 + t2 <= math.rad(315)) and not in_front(t1) and not in_front(-t2)
            tree(t1, Presets.FAR_TREE)
            repeat
                out[4] = nil
                tree(-t2, Presets.FAR_TREE)
            until dist(out[3][2], out[3][3], out[4][2], out[4][3]) >= gap
        end
        return out
    end
end

-- One tree and no other fungus, where the room grows none: it stands where a
-- shrine's near tree does, with nmin to nmax Light Flowers in its light, on
-- its outer side.
local function lone(nmin, nmax)
    return function(rng, compact)
        local c = pick(rng, CORNERS)
        local r, slip = rand(rng, Presets.NEAR_TREE[1], Presets.NEAR_TREE[2]), rand(rng, -0.5, 0.5)
        local na, nb = c[1] * r - c[2] * slip, c[2] * r + c[1] * slip
        local out = { { Presets.LONE_TREE, na, nb, anchor = true, near = true } }
        local base = math.atan2(nb, na)
        local n = compact and nmin or randint(rng, nmin, nmax)
        for i = 1, n do
            local fa, fb, free
            repeat
                local th = n == 1 and rand(rng, -1, 1) or -1.2 + (i - 1) * 2.4 / (n - 1) + rand(rng, -0.15, 0.15)
                local fr = rand(rng, BULB_REACH[1], BULB_REACH[2])
                fa, fb = na + fr * math.cos(base + th), nb + fr * math.sin(base + th)
                free = i == 1 or dist(fa, fb, out[#out][2], out[#out][3]) >= BULB_GAP
            until free
            out[#out + 1] = { "flower_cave", fa, fb }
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

-- Under the beam, by one side of the wood floor: a group within LIT_SPREAD of
-- a spot on that side, inside the beam's radius plus the edge band.
local SHAFT_REACH = LIGHT_RADIUS.cavelight + Presets.EDGE_BAND - 0.05
local function under_shaft(n, ctx)
    local side = randint(ctx.rng, 0, 3) * math.pi / 2
    local out, along = (Presets.WOOD + SHAFT_REACH) / 2, rand(ctx.rng, -1, 1)
    local x = out * math.cos(side) - along * math.sin(side)
    local z = out * math.sin(side) + along * math.cos(side)
    local reg = region((x + z) * SQ, (z - x) * SQ, Presets.LIT_SPREAD, function(a, b)
        return a * a + b * b <= SHAFT_REACH * SHAFT_REACH
    end)
    return { { "grass", n, reg }, { "sapling", n, reg } }
end

-- Under the tree by the platform (the first light), within its light plus the
-- edge band: lit by the tree alone, whatever its Light Flowers are doing.
local function under_tree(n, ctx)
    local t = ctx.lights[1]
    local reg = around({ { t[2], t[3] } }, LIGHT_RADIUS[t[1]] + Presets.EDGE_BAND)
    return { { "grass", n, reg }, { "sapling", n, reg } }
end

-- Decor spots: around the stone, any direction, r1 to r2 out.
local function ring_at(r1, r2)
    return function(rng)
        local th, r = rng() * 2 * math.pi, rand(rng, r1, r2)
        return r * math.cos(th), r * math.sin(th)
    end
end
-- Anywhere in the reserved square, corners included, at least rmin from the
-- stone.
local function out_at(rmin)
    return function(rng, ctx)
        local box = ctx.box
        for _ = 1, 40 do
            local x, z = rand(rng, box.x0, box.x1), rand(rng, box.z0, box.z1)
            if x * x + z * z >= rmin * rmin then return (x + z) * SQ, (z - x) * SQ end
        end
        return 0, 0 -- on the wood floor: no spot
    end
end
-- Within `span` of the frame's +a axis, r1 to r2 out.
local function at_arc(r1, r2, span)
    return function(rng)
        local th, r = rand(rng, -span, span), rand(rng, r1, r2)
        return r * math.cos(th), r * math.sin(th)
    end
end

-- Build turns a twiggy tree past Presets.TWIGGY_TREES into an evergreen.
local function big_tree(ctx) return ctx.opts.twiggytree_active and "twiggytree" or "evergreen" end
local function ferns(lo, hi)
    return { "cave_fern", { lo, hi }, out_at(5.5), cluster = { 2, 3 }, spread = 1.2 }
end
local FERNS, LUSH = ferns(2, 4), ferns(5, 8)
-- A mushroom forest's own caps, alone or in pairs.
local function caps(prefab, lo, hi)
    return { prefab, { lo or 2, hi or 4 }, out_at(6.5), cluster = { 1, 2 }, spread = 1.5 }
end
-- And its trees, on the cave floor past the grove.
local function outer(prefab, lo, hi)
    return { prefab, { lo, hi }, out_at(8.5), light = true }
end
-- One group of 2 or 3, or two pairs; a count of 1 stands alone.
local function rocks(lo, hi, ...)
    return { { ... }, { lo, hi }, out_at(7.5), cluster = { 2, 3 }, spread = 2.4 }
end
local SHORT = { "stalagmite", "stalagmite_med", "stalagmite_low" }
local TALL = { "stalagmite_tall", "stalagmite_tall_med", "stalagmite_tall_low" }
local BOULDERS = { "rock_flintless", "rock_flintless_med", "rock_flintless_low" }
local BONES = { "houndbone", { 1, 2 }, ring_at(5.5, 8), cluster = { 2, 2 }, spread = 0.9 }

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
    decor = { LUSH, { big_tree, 1, ring_at(7, 8.8) } },
})
-- The trees stand in copses, and the forest is thick: about 7 in this much
-- floor. The forest floor has no ferns.
P.meadow_forest = meadow({
    decor = { { big_tree, { 5, 7 }, out_at(7), cluster = { 2, 3 }, spread = 2.6 } },
})
-- The reeds grow in one stand, or two.
P.meadow_swamp = meadow({
    decor = {
        { "reeds", { 4, 6 }, out_at(6), cluster = { 3, 6 }, spread = 1.3 },
        { "marsh_tree", { 1, 2 }, out_at(8) },
    },
})
-- The spiders' marsh: thick reeds and a tree of the sinkhole beside it.
P.meadow_reeds = meadow({
    decor = {
        { "reeds", { 5, 8 }, out_at(6), cluster = { 3, 6 }, spread = 1.3 },
        { big_tree, 1, ring_at(7, 8.8) },
    },
})
-- The beam and the torch plants, nothing else: an open grassland, and the last
-- resort where nothing is known about the room.
P.clearing = meadow({})
-- The fumarole's one pocket of life: withered at the rim, alive under the beam.
P.fumarole_oasis = meadow({
    turf = "SINKHOLE", -- see Worldgen.PaintTurf
    decor = {
        { "cave_fern_withered", { 5, 8 }, out_at(6.5), cluster = { 2, 4 }, spread = 1.3 },
        -- At the beam's edge, so the beam lights them by day.
        { "flower_cave_withered", { 1, 2 }, ring_at(4.7, 5.4), light = true },
    },
})

-- Village: the meadow as a bunnyman's garden. Two beds on one side of the
-- stone, grass in one and saplings in the other, a path between them from the
-- stone to a hutch. Rabbit towns only, in a room with hutches of its own (see
-- biomes.lua): bunnymen attack monster characters and anyone carrying meat, so
-- a hutch goes only where hutches already are, and past a bunnyman's 16-unit
-- reach of the stone.
local BED_ROWS, BED_COLS, BED_JITTER = { 6.9, 8.0 }, { 0.9, 2.0 }, 0.12
Presets.PATH_HALF = 1.5 -- the path's half width; plants outside the beds and decor keep off it
P.meadow_village = meadow({
    beds = 2, -- torches' worth planted in the beds; the full form only
    path = Presets.HUTCH[1] - 0.5, -- the path runs from the stone this far; the hutch stands beyond
    decor = {
        { "rabbithouse", 1, at_arc(Presets.HUTCH[1], Presets.HUTCH[2], math.rad(3)), needed = true },
        LUSH,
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

-- Shrine: a small grove of mushroom trees around the stone, in a mushroom
-- forest of that colour. The dressing is that forest's own: no ferns in the
-- blue or the red, which grow none.
local function shrine(prefab, def)
    def.lights = grove(prefab, def.airy)
    def.plants = under_tree
    return def
end
-- The same forest is thick in one room and open in the next, so the counts
-- follow the room: what it grows (map/rooms/cave/*.lua) on the 20 tiles the
-- dressing has. Bones lie only in the spiders' and droppers' rooms.
local BLUE_THICK = { outer("mushtree_tall", 5, 8), caps("blue_mushroom", 1, 2) } -- grows 11
P.shrine_blue = shrine("mushtree_tall", {
    decor = { outer("mushtree_tall", 2, 3), caps("blue_mushroom") },
    rooms = {
        BGBlueMush = BLUE_THICK, BlueMushForest = BLUE_THICK,
        BlueMushMeadow = { outer("mushtree_tall", 1, 2), caps("blue_mushroom", 3, 5) },
        BlueSpiderForest = { outer("mushtree_tall", 2, 4), caps("blue_mushroom", 2, 4), BONES },
        DropperDesolation = { outer("mushtree_tall", 1, 1), caps("blue_mushroom", 1, 2), BONES },
    },
})
local RED_THICK = { outer("mushtree_medium", 2, 3), caps("red_mushroom", 1, 2) } -- grows 5, the grove included
P.shrine_red = shrine("mushtree_medium", {
    airy = true,
    decor = { rocks(2, 4, unpack(SHORT)), caps("red_mushroom") },
    rooms = {
        BGRedMush = RED_THICK, RedMushForest = RED_THICK,
        RedSpiderForest = { outer("mushtree_medium", 1, 2), rocks(1, 2, unpack(SHORT)), caps("red_mushroom", 1, 2) },
        StalagmiteForest = { rocks(3, 5, unpack(SHORT)), caps("red_mushroom", 1, 2) },
    },
})
P.shrine_green = shrine("mushtree_small", {
    decor = { ferns(6, 9), caps("green_mushroom") },
    rooms = {
        GreenMushForest = { outer("mushtree_small", 3, 5), ferns(2, 4), caps("green_mushroom", 1, 2) },
        GreenMushPonds = { outer("mushtree_small", 1, 3), ferns(2, 5), caps("green_mushroom", 1, 2) },
    },
})

-- Lone tree: where no mushroom tree grows and a shaft won't do (bats roost in
-- shafts, and a shaft is dark at night), one small tree is the scene's only
-- fungus, with a Light Flower or two in its light. Everything else is the
-- room's own.
local function lone_tree(flowers, def)
    def.lights = lone(flowers[1], flowers[2])
    def.plants = under_tree
    return def
end
local function barren(def)
    def.torches = Presets.BARREN_TORCHES
    return lone_tree({ 1, 2 }, def)
end
P.lone = barren({}) -- a room the mod doesn't know
P.lone_rocky = barren({ decor = { rocks(2, 4, unpack(BOULDERS)) } })
P.lone_bats = barren({ decor = { rocks(2, 4, unpack(TALL)) } })
P.lone_bats_ferny = barren({ decor = { rocks(1, 2, unpack(TALL)), FERNS } })
P.lone_spill = barren({
    decor = { rocks(2, 4, unpack(SHORT)) },
    rooms = { SpillagmiteForest = { rocks(4, 6, unpack(SHORT)) } },
})

-- Mud: the same one tree. Light Flowers are the mud's own growth, so there
-- are as many as the room grows; so are ferns and tall stalagmites.
P.bulb_bed = lone_tree({ 3, 4 }, { decor = { ferns(1, 3), rocks(1, 1, unpack(TALL)) } })
P.mud_ferns = lone_tree({ 1, 2 }, { decor = { LUSH, rocks(1, 2, unpack(TALL)) } })
P.mud_spires = lone_tree({ 1, 2 }, { decor = { rocks(2, 4, unpack(TALL)), FERNS } })

for id, def in pairs(P) do def.id = id end

-------------------------------------------------------------------------------
-- Build

local BIG_TREES = { evergreen = true, twiggytree = true, marsh_tree = true, rabbithouse = true }

-- What a player picks: the torch plants, Light Flowers, mushroom caps.
local function picked(p)
    return p.plant or p.prefab == "flower_cave" or p.prefab:find("_mushroom$") ~= nil
end

local function gap_between(p, q)
    local pb, qb = Presets.BLOCKERS[p.prefab], Presets.BLOCKERS[q.prefab]
    if pb and qb then return 2.05 end -- radius 1 each
    if (pb and picked(q)) or (qb and picked(p)) then return 1.05 end
    if BIG_TREES[p.prefab] and BIG_TREES[q.prefab] then return 1.6 end
    if is_tree(p.prefab) and is_tree(q.prefab) then return Presets.TREE_GAP end
    if p.trunk or q.trunk then return TRUNK end
    return 0.6
end

-- opts:
--   rng                 function returning [0, 1)
--   torches             3 or 4 (default: the preset's, else rolled)
--   compact             a smaller ring, 2 torches, no decor
--   room                the room it stands in, for its own dressing
--   twiggy              saplings are inactive in this world
--   sapling_mult        world sapling setting below default (twiggy worlds only)
--   twiggytree_active   twiggy trees exist in this world
-- Returns {
--   items = { {prefab, x, z, plant, lit, bed, group, light, anchor, near, decor} },
--   torches, square = Presets.Square of the needed items }
-- `group` numbers the scattered plant groups; lit and bed plants have none.
function Presets.Build(id, opts)
    local def = P[id]
    assert(def ~= nil, "unknown preset " .. tostring(id))
    local rng = opts.rng or math.random
    local torches = opts.torches
    if opts.compact then torches = Presets.COMPACT_TORCHES end
    torches = torches or def.torches or Presets.RollTorches(rng)
    local n = 2 * torches
    local lit = math.min(n, 2 * Presets.LIT_TORCHES)
    local reach = opts.compact and Presets.COMPACT_RING or Presets.RING
    local path = not opts.compact and def.path or nil
    local airy = not opts.compact and def.airy and Presets.AIRY or nil

    local lights = def.lights(rng, opts.compact)
    local ctx = { lights = lights, opts = opts, rng = rng }

    -- The village's path from the stone to the hutch, in the frame.
    local function on_path(a, b)
        return path ~= nil and a >= 0 and a < path and math.abs(b) < Presets.PATH_HALF
    end

    -- Off the wood floor, off the path, clear of the lights' trunks.
    local function clear(a, b, trunk)
        if not off_wood(a, b) or on_path(a, b) then return false end
        for _, l in ipairs(lights) do
            local gap = airy ~= nil and is_tree(l[1]) and trunk or TRUNK
            if not is_shaft(l[1]) and dist(a, b, l[2], l[3]) < gap then return false end
        end
        return true
    end
    -- Around the stone, every direction, inside the ring.
    local function in_ring(a, b)
        return a * a + b * b <= reach * reach and clear(a, b, airy and airy.other)
    end
    -- The lit group follows its light, which can stand past the ring on a
    -- diagonal: it keeps inside the square the ring fills, so the layout
    -- grows no bigger.
    local function in_square(a, b)
        return math.max(math.abs(a - b), math.abs(a + b)) * SQ <= reach and clear(a, b, airy and airy.trunk)
    end

    -- The lit plants: one group in the light.
    local jobs = def.plants(lit, ctx)
    for _, job in ipairs(jobs) do
        local reg = job[3]
        job[3] = region(reg.a0, reg.b0, reg.R, function(a, b) return reg.ok(a, b) and in_square(a, b) end)
        job.lit = true
        job.gap = airy and airy.lit
    end
    local left = n - lit
    if path ~= nil and def.beds ~= nil then
        for _, job in ipairs(beds()) do jobs[#jobs + 1] = job end
        left = left - 2 * def.beds
    end
    -- The rest grow as the cave grows them: grass in tufts of 2 or 3,
    -- saplings alone or in pairs (loose twigs in twos and threes), each group
    -- somewhere around the stone at its own distance. No even spacing, and a
    -- side or two can stay empty; the only rule is that the groups don't all
    -- fall in one quarter.
    local groups = {}
    for _, k in ipairs(split_count(rng, left, 2, 3)) do groups[#groups + 1] = { "grass", k } end
    -- Twiggy worlds: the world's sapling setting thins the loose twigs, so
    -- the groups are cut from what is left after the lit and bed twigs. A
    -- single twig left over lies in the first grass tuft.
    local sap_left, lone_twig = left, false
    if opts.twiggy then
        local beds_twigs = left < n - lit and (n - lit - left) or 0
        local twig_total = math.floor(n * (opts.sapling_mult or 1) + 0.5)
        sap_left = math.max(0, math.min(left, twig_total - lit - beds_twigs))
        if sap_left == 1 then sap_left, lone_twig = 0, true end
    end
    local lo, hi = 1, 2
    if opts.twiggy then lo, hi = 2, 3 end
    for _, k in ipairs(split_count(rng, sap_left, lo, hi)) do groups[#groups + 1] = { "sapling", k } end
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
        if #centres == #groups and n_sides >= math.min(2, #groups) then break end
        centres = nil
    end
    assert(centres ~= nil or #groups == 0, "no room for the plant groups of " .. id)
    for g, group in ipairs(groups) do
        jobs[#jobs + 1] = { group[1], group[2], region(centres[g][1], centres[g][2], Presets.GROUP_SPREAD, in_ring), group = g }
        if lone_twig and g == 1 then
            jobs[#jobs + 1] = { "sapling", 1, region(centres[g][1], centres[g][2], Presets.GROUP_SPREAD, in_ring), group = g }
        end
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

    for _, l in ipairs(lights) do add(l[1], l[2], l[3], { light = true, anchor = l.anchor or nil, near = l.near or nil }) end

    -- Twiggy worlds: loose twigs in the sapling spots, the lit ones first.
    local twigs_left
    local twig_spots = {} -- a twig group's centre, or a lit or bed twig
    if opts.twiggy then
        twigs_left = math.floor(n * (opts.sapling_mult or 1) + 0.5)
    end
    for _, p in ipairs(plants) do
        local flags = { plant = true, lit = p.lit or nil, bed = p.bed or nil, group = p.group }
        if p.prefab == "sapling" and opts.twiggy then
            if twigs_left > 0 then
                twigs_left = twigs_left - 1
                add("twigs", p.a, p.b, flags)
                local at = p.group ~= nil and centres[p.group] or { p.a, p.b }
                table.insert(twig_spots, { at[1], at[2], group = p.group })
            end
        else
            add(p.prefab, p.a, p.b, flags)
        end
    end

    local decor = {}
    if not opts.compact then
        if opts.twiggy and opts.twiggytree_active then
            -- The long-term twig source for whoever brings an axe, standing
            -- by a group of loose twigs as if it had dropped them.
            -- By a scattered group if there is one, else by the lit or bed
            -- twigs, and not in front of the stone if there is a choice;
            -- anywhere around the stone if there is no room by the twigs.
            local at = ring_at(7, 9)
            local c, best
            for _, s in ipairs(twig_spots) do
                local score = (Presets.InFront(s[1], s[2]) and 0 or 2) + (s.group ~= nil and 1 or 0)
                if best == nil or score > best then c, best = s, score end
            end
            if c ~= nil then
                local tries, wide = 0, at
                at = function()
                    tries = tries + 1
                    if tries > 150 then return wide(rng) end
                    local th, r = rng() * 2 * math.pi, rand(rng, 1.2, 2.2)
                    return c[1] + r * math.cos(th), c[2] + r * math.sin(th)
                end
            end
            decor[#decor + 1] = { "twiggytree", 1, at, needed = true }
        end
        for _, d in ipairs(def.rooms ~= nil and def.rooms[opts.room] or def.decor or {}) do decor[#decor + 1] = d end
    end

    -- The gap an airy scene adds between a new piece of dressing and q.
    local function air(p, q)
        if airy == nil then return 0 end
        if is_tree(p.prefab) and is_tree(q.prefab) then return airy.tree end
        if (is_tree(p.prefab) and q.plant) or (is_tree(q.prefab) and p.plant) then return airy.other end
        local pb, qb = Presets.BLOCKERS[p.prefab], Presets.BLOCKERS[q.prefab]
        if is_tree(p.prefab) or is_tree(q.prefab) or (pb ~= nil) ~= (qb ~= nil) then return airy.decor end
        return 0
    end

    local twiggy_trees = 0
    -- One decor piece of prefab at a spot from `at`; true when it found one.
    local function place_decor(d, prefab, at)
        if prefab == "twiggytree" then
            if twiggy_trees >= Presets.TWIGGY_TREES then prefab = "evergreen" end
        end
        local me = { prefab = prefab }
        local box = ctx.box
        for _ = 1, 200 do
            local a, b = at()
            local free = off_wood(a, b) and (prefab == "rabbithouse" or not on_path(a, b))
                and not (Presets.IsTall(prefab) and Presets.InFront(a, b))
            if free and box ~= nil then
                local x, z = (a - b) * SQ, (a + b) * SQ
                free = x >= box.x0 and x <= box.x1 and z >= box.z0 and z <= box.z1
            end
            if free then
                for _, q in ipairs(placed) do
                    if dist(a, b, q.a, q.b) < math.max(gap_between(me, q), air(me, q)) then free = false break end
                end
            end
            if free then
                me.a, me.b = a, b
                placed[#placed + 1] = me
                add(prefab, a, b, { decor = true, light = d.light or nil })
                if prefab == "twiggytree" then twiggy_trees = twiggy_trees + 1 end
                return me
            end
        end
        return nil
    end

    local function place_all(d)
        local count = type(d[2]) == "table" and randint(rng, d[2][1], d[2][2]) or d[2]
        local sizes = { count }
        if d.cluster ~= nil then sizes = split_count(rng, count, d.cluster[1], d.cluster[2]) end
        for _, size in ipairs(sizes) do
            local first
            for k = 1, size do
                local prefab = d[1]
                if type(prefab) == "function" then prefab = prefab(ctx) end
                if type(prefab) == "table" then prefab = pick(rng, prefab) end
                if d.cluster == nil or first == nil then
                    first = place_decor(d, prefab, function() return d[3](rng, ctx) end)
                    if d.cluster ~= nil and first == nil then break end -- no room for this cluster
                else
                    local c = first
                    place_decor(d, prefab, function()
                        local r, th = d.spread * math.sqrt(rng()), rng() * 2 * math.pi
                        return c.a + r * math.cos(th), c.b + r * math.sin(th)
                    end)
                end
            end
        end
    end

    -- What the scene needs sizes the square; the dressing then fits inside it.
    for _, d in ipairs(decor) do
        if d.needed then place_all(d) end
    end
    local square = Presets.Square(items)
    local half = (square.N / 2 - Presets.MARGIN) * Presets.TILE
    ctx.box = {
        x0 = square.cx * Presets.TILE - half, x1 = square.cx * Presets.TILE + half,
        z0 = square.cy * Presets.TILE - half, z1 = square.cy * Presets.TILE + half,
    }
    for _, d in ipairs(decor) do
        if not d.needed then place_all(d) end
    end

    return { items = items, torches = torches, square = square }
end

-- Swaps a scene's left and right as the default camera sees them.
function Presets.Mirror(built)
    for _, it in ipairs(built.items) do it.x, it.z = -it.z, -it.x end
    local sq = built.square
    sq.cx, sq.cy = -sq.cy, -sq.cx
end

return Presets
