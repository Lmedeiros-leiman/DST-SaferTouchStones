-- Tests for the mod, outside the game: lua5.1 tests/run.lua (from the mod root).
-- Stubs only the game pieces the mod touches.
package.path = "scripts/?.lua;" .. package.path

local failures, count = 0, 0
local function test(name, fn)
    count = count + 1
    local ok, err = pcall(fn)
    if not ok then
        failures = failures + 1
        print("FAIL " .. name .. ": " .. tostring(err))
    end
end
local function eq(actual, expected, what)
    if actual ~= expected then
        error((what or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end
local function ok(cond, what)
    if not cond then error(what or "assertion failed", 2) end
end

-- A seeded generator, so a failure names a reproducible seed.
local function lcg(seed)
    local s = seed % 2147483647
    if s <= 0 then s = s + 2147483646 end
    return function()
        s = (s * 16807) % 2147483647
        return (s - 1) / 2147483646
    end
end

local SQ = math.sqrt(0.5)
local function dist(p, q) return math.sqrt((p.x - q.x) ^ 2 + (p.z - q.z) ^ 2) end
local EPS = 1e-6

-------------------------------------------------------------------------------
-- Feature 3: no tentacles around the stone

local Clear = require("safertouchstones/clear")

local function tentacle(x, z)
    local t = { x = x, z = z }
    t.Transform = {
        GetWorldPosition = function() return t.x, 0, t.z end,
        SetPosition = function(_, nx, _, nz) t.x, t.z = nx, nz end,
    }
    t.Remove = function() t.removed = true end
    return t
end

test("clear: tentacles inside the circle go straight out to the ring; others stay", function()
    local stone = { x = 100, z = -40 }
    local near, edge, far = tentacle(103, -36), tentacle(100, -40), tentacle(100 + Clear.RADIUS, -40)
    local moved, removed = Clear.Run(stone.x, stone.z, { near, edge, far }, function() return true end)
    eq(moved, 2, "moved") eq(removed, 0, "removed")
    local ring = Clear.RADIUS + Clear.MARGIN
    ok(math.abs(dist(near, stone) - ring) < EPS, "near one not on the ring")
    ok(math.abs((near.x - 100) / ring - 0.6) < EPS and math.abs((near.z + 40) / ring - 0.8) < EPS, "bearing changed")
    ok(math.abs(dist(edge, stone) - ring) < EPS, "one on the stone not on the ring")
    eq(far.x, 100 + Clear.RADIUS, "one on the edge moved")
    -- a second run finds nothing to do
    moved, removed = Clear.Run(stone.x, stone.z, { near, edge, far }, function() return true end)
    eq(moved + removed, 0, "second run")
end)

test("clear: off-ground spots are skipped for the nearest ground on the ring; none means removal", function()
    local t = tentacle(5, 0)
    Clear.Run(0, 0, { t }, function(x, z) return x < 0 end) -- only the far half is ground
    ok(not t.removed and t.x < 0, "not moved onto ground")
    ok(math.abs(dist(t, { x = 0, z = 0 }) - (Clear.RADIUS + Clear.MARGIN)) < EPS, "not on the ring")
    local lost = tentacle(5, 0)
    local moved, removed = Clear.Run(0, 0, { lost }, function() return false end)
    eq(moved, 0, "moved") eq(removed, 1, "removed")
    ok(lost.removed, "kept with nowhere to go")
end)

test("clear: moved tentacles are never stacked; a full ring sends them to the next one", function()
    local all = {}
    for i = 1, 40 do all[i] = tentacle(5 + i * 0.01, 0) end
    local function is_free(x, z)
        for _, t in ipairs(all) do if dist(t, { x = x, z = z }) < 2 then return false end end
        return true
    end
    local moved, removed = Clear.Run(0, 0, all, is_free)
    eq(moved, 40, "moved") eq(removed, 0, "removed")
    for i = 1, 40 do
        ok(dist(all[i], { x = 0, z = 0 }) > Clear.RADIUS, "still inside")
        for j = 1, i - 1 do ok(dist(all[i], all[j]) >= 2 - EPS, "stacked") end
    end
end)

test("clear: nests leave every stone's circle, keep their gaps and stay on ground", function()
    local stones = { { x = 0, z = 0 }, { x = 30, z = 0 } }
    local ents = { resurrectionstone = stones, spiderden = {}, batcave = {}, rabbithouse = { { x = 17, z = 0 } },
        grass = { { x = 8, z = 0 } }, odd = { { id = 1 } } }
    for i = 1, 6 do
        ents.spiderden[i] = { x = 10 + i * 0.1, z = 1, data = i }
        ents.batcave[i] = { x = -8, z = i * 0.1 }
    end
    ents.spiderden[7] = { x = 0, z = 21 } -- just outside: stays
    local function is_ground(x, z) return z > -30 end
    local moved, kept = Clear.Nests(ents, is_ground)
    eq(moved, 12, "moved") eq(kept, 0, "kept")
    eq(ents.spiderden[7].z, 21, "a den outside the circle moved") eq(ents.spiderden[3].data, 3, "den data")
    eq(ents.grass[1].x, 8, "grass moved")
    local nests = {}
    for prefab in pairs(Clear.NESTS) do
        for _, n in ipairs(ents[prefab] or {}) do
            nests[#nests + 1] = n
            for _, s in ipairs(stones) do ok(dist(n, s) >= Clear.RADIUS, prefab .. " in a circle") end
            ok(is_ground(n.x + 2, n.z - 2), prefab .. " off ground")
            ok(dist(n, ents.rabbithouse[1]) >= Clear.OTHER_GAP, prefab .. " on the hutch")
        end
    end
    for i = 1, #nests do for j = 1, i - 1 do ok(dist(nests[i], nests[j]) >= Clear.NEST_GAP, "nests stacked") end end
    eq((Clear.Nests(ents, is_ground)), 0, "second run")
    -- Nowhere to go: it stays, and is not lost.
    local lone = { resurrectionstone = { { x = 0, z = 0 } }, batcave = { { x = 5, z = 0 } } }
    moved, kept = Clear.Nests(lone, function() return false end)
    eq(moved, 0, "moved off ground") eq(kept, 1, "kept") eq(lone.batcave[1].x, 5, "kept in place")
    eq((Clear.Nests({ batcave = { { x = 0, z = 0 } } }, is_ground)), 0, "no stones")
    -- Two obstacles of radius 2 never overlap.
    local pillar = { resurrectionstone = { { x = 0, z = 0 } }, spiderhole = { { x = 1, z = 0 } }, tentacle_pillar = { { x = 16.5, z = 0 } } }
    Clear.Nests(pillar, function() return true end)
    ok(dist(pillar.spiderhole[1], pillar.tentacle_pillar[1]) >= 4, "a hole on a pillar")
    -- A cliff corner on the diagonal is not ground either.
    local cliff = { resurrectionstone = { { x = 1, z = 1 } }, spiderhole = { { x = 2, z = 2 } } }
    Clear.Nests(cliff, function(x, z) return not (x >= 11 and z >= 11) end)
    local h = cliff.spiderhole[1]
    ok(dist(h, { x = math.max(11, h.x), z = math.max(11, h.z) }) >= 2, "a hole over a cliff corner")
end)

-------------------------------------------------------------------------------
-- Feature 1: Charlie waits for the wake-up

local Hold = require("safertouchstones/hold")

local function player()
    local now, tasks = 0, {}
    local inst = { listeners = {}, components = {} }
    function inst:ListenForEvent(ev, fn) self.listeners[ev] = self.listeners[ev] or {}; table.insert(self.listeners[ev], fn) end
    function inst:RemoveEventCallback(ev, fn)
        for i, f in ipairs(self.listeners[ev] or {}) do if f == fn then table.remove(self.listeners[ev], i) return end end
    end
    function inst:PushEvent(ev, data)
        local copy = {}
        for i, f in ipairs(self.listeners[ev] or {}) do copy[i] = f end
        for _, f in ipairs(copy) do f(self, data) end
    end
    function inst:DoTaskInTime(t, fn)
        local task = { at = now + t, fn = fn }
        function task:Cancel() self.cancelled = true end
        table.insert(tasks, task)
        return task
    end
    function inst.advance(dt)
        local target = now + dt
        while true do
            local next_task
            for _, t in ipairs(tasks) do
                if not t.cancelled and not t.done and t.at <= target and (next_task == nil or t.at < next_task.at) then next_task = t end
            end
            if next_task == nil then break end
            now = next_task.at
            next_task.done = true
            next_task.fn(inst)
        end
        now = target
    end
    -- The grue as in components/grue.lua: running only with no immunity.
    local grue = { immunity = {}, starts = 0 }
    function grue:AddImmunity(src) self.immunity[src] = true; self.running = false end
    function grue:RemoveImmunity(src)
        if self.immunity[src] then
            self.immunity[src] = nil
            if next(self.immunity) == nil then self.running = true; self.starts = self.starts + 1 end
        end
    end
    inst.components.grue = grue
    return inst
end

-- The vanilla revive: the stone pushes usedtouchstone, then the player enters
-- "wakeup", whose onenter turns invincibility off (grue "invincible" source).
local function revive(inst)
    inst.components.grue.immunity.invincible = true
    inst:PushEvent("usedtouchstone")
    inst.components.grue:RemoveImmunity("invincible")
    inst:PushEvent("newstate", { statename = "wakeup" }) -- pushed after onenter
end

test("hold: no Charlie during the wake-up, released 0.2 s after it ends", function()
    local p = player()
    Hold.Start(p, 0.2) -- what modmain does on usedtouchstone
    p.components.grue.immunity.invincible = true
    p:PushEvent("newstate", { statename = "wakeup" })
    p.components.grue:RemoveImmunity("invincible")
    ok(not p.components.grue.running, "grue started during the wake-up")
    p.advance(2.5)
    ok(not p.components.grue.running, "grue started before the wake-up ended")
    p:PushEvent("newstate", { statename = "idle" })
    p.advance(0.19)
    ok(not p.components.grue.running, "grue started inside the leeway")
    p.advance(0.02)
    ok(p.components.grue.running, "grue not started after the leeway")
    eq(p.components.grue.starts, 1, "grue starts")
end)

test("hold: an early exit from the wake-up (a hit) ends it after the leeway", function()
    local p = player()
    Hold.Start(p, 0.2)
    p:PushEvent("newstate", { statename = "wakeup" })
    p.advance(0.5)
    p:PushEvent("newstate", { statename = "hit" })
    p:PushEvent("newstate", { statename = "idle" }) -- later states don't extend it
    p.advance(0.21)
    ok(p.components.grue.running, "grue not started 0.2 s after the hit")
end)

test("hold: leeway 0 releases on the state change", function()
    local p = player()
    Hold.Start(p, 0)
    p:PushEvent("newstate", { statename = "wakeup" })
    p:PushEvent("newstate", { statename = "idle" })
    ok(p.components.grue.running, "grue not started")
end)

test("hold: never lasts past the cap", function()
    local p = player()
    Hold.Start(p, 0.2)
    p:PushEvent("newstate", { statename = "wakeup" })
    p.advance(Hold.CAP - 0.01)
    ok(not p.components.grue.running, "released before the cap")
    p.advance(0.02)
    ok(p.components.grue.running, "still held after the cap")
end)

test("hold: death and removal release it and drop the listeners", function()
    for _, ev in ipairs({ "death", "onremove" }) do
        local p = player()
        Hold.Start(p, 0.2)
        p:PushEvent(ev)
        ok(p.components.grue.immunity[Hold.SOURCE] == nil, ev .. " kept the immunity")
        eq(#(p.listeners.newstate or {}), 0, ev .. " left a newstate listener")
        p.advance(Hold.CAP + 1)
        eq(p.components.grue.starts, 1, ev .. " grue starts")
    end
end)

test("hold: a player standing in light stays immune after release", function()
    local p = player()
    p.components.grue.immunity.light = true
    Hold.Start(p, 0.2)
    p:PushEvent("newstate", { statename = "idle" })
    p.advance(1)
    ok(not p.components.grue.running, "light immunity was dropped")
end)

test("hold: revive helper order matches the game", function()
    local p = player()
    p:ListenForEvent("usedtouchstone", function(inst) Hold.Start(inst, 0.2) end)
    revive(p)
    ok(not p.components.grue.running, "grue started in the revive")
end)

-------------------------------------------------------------------------------
-- Feature 2: presets

local Presets = require("safertouchstones/presets")
local R = Presets.LIGHT_RADIUS

local function frame(it) -- the frame's (a, b)
    return (it.x + it.z) * SQ, (it.z - it.x) * SQ
end

-- Rooms that grow no grass or saplings get 3 torches' worth, never 4.
local BARREN = { lone = true, lone_rocky = true, lone_bats = true, lone_bats_ferny = true, lone_spill = true }
-- Light Flowers by the lone tree; 1 or 2 where not listed.
local FLOWERS = { bulb_bed = { 3, 4 } }

local function check_build(id, opts, label)
    local built = Presets.Build(id, opts)
    local items = built.items
    local by, lit_by = {}, {}
    local plants, lights, anchors, blockers, decor = {}, {}, {}, {}, {}
    for _, it in ipairs(items) do
        by[it.prefab] = (by[it.prefab] or 0) + 1
        if it.plant then plants[#plants + 1] = it end
        if it.lit then lit_by[it.prefab] = (lit_by[it.prefab] or 0) + 1 end
        if it.light then lights[#lights + 1] = it end
        if it.anchor then anchors[#anchors + 1] = it end
        if Presets.BLOCKERS[it.prefab] then blockers[#blockers + 1] = it end
        if it.decor then decor[#decor + 1] = it end
    end
    local t = built.torches
    local stone = { x = 0, z = 0 }
    local LIT = 2 -- one torch's worth in the light
    local ring_hi = opts.compact and Presets.COMPACT_RING or Presets.RING

    eq(by.resurrectionstone, 1, label .. " stones")
    eq(by.pighead, 4, label .. " pig heads")
    eq(by.grass, 2 * t, label .. " grass")
    eq(lit_by.grass, LIT, label .. " grass in the light")
    if opts.twiggy then
        local twigs = math.floor(2 * t * (opts.sapling_mult or 1) + 0.5)
        eq(by.sapling, nil, label .. " saplings in a twiggy world")
        eq(by.twigs or 0, twigs, label .. " loose twigs")
        eq(lit_by.twigs or 0, math.min(LIT, twigs), label .. " loose twigs in the light")
        if opts.twiggytree_active and not opts.compact then ok((by.twiggytree or 0) >= 1, label .. " no twiggy tree") end
        ok((by.twiggytree or 0) <= Presets.TWIGGY_TREES, label .. " " .. (by.twiggytree or 0) .. " twiggy trees")
    else
        eq(by.sapling, 2 * t, label .. " saplings")
        eq(lit_by.sapling, LIT, label .. " saplings in the light")
        eq(by.twigs, nil, label .. " loose twigs in a sapling world")
    end
    if opts.compact then
        eq(t, Presets.COMPACT_TORCHES, label .. " compact torches")
        eq(#decor, 0, label .. " compact has decor")
    else
        ok(t == 3 or t == 4, label .. " torches " .. t)
        if BARREN[id] and opts.torches == nil then eq(t, 3, label .. " torches in a barren room") end
    end

    -- Spacing between plants.
    for i = 1, #plants do
        for j = i + 1, #plants do
            ok(dist(plants[i], plants[j]) >= Presets.SPACING - EPS, label .. " plants too close")
        end
    end

    -- The light is on the stone: a shaft at its centre. A tree can't stand
    -- there: one stands by a corner of the wood floor with its Light Flowers
    -- in its light. A shrine has more trees further out; a lone-tree scene
    -- has that one tree and no other fungus.
    local shrine = id:find("^shrine") ~= nil
    local lone = not shrine and Presets.ALL[id].plants ~= Presets.ALL.meadow.plants
    ok(#anchors >= 1, label .. " has no light")
    local near
    for _, a in ipairs(anchors) do
        local d = dist(a, stone)
        if a.prefab == "cavelight" then
            ok(d < EPS, label .. " shaft " .. d .. " off the stone")
            ok(not lone and not shrine, label .. " has a shaft")
        else
            ok(math.max(math.abs(a.x), math.abs(a.z)) >= 4.4, label .. " tree on the wood floor")
            if a.near then
                ok(near == nil, label .. " has two trees by the platform")
                near = a
                ok(d >= 6.3 - EPS and d <= 6.85, label .. " near tree " .. d .. " from the stone")
                ok(math.min(math.abs(a.x), math.abs(a.z)) >= 4, label .. " near tree off the corner")
            else
                ok(d >= 6.3 - EPS and d <= 8 + EPS, label .. " far tree " .. d .. " from the stone")
            end
        end
    end
    if shrine or lone then
        ok(near ~= nil, label .. " has no tree by the platform")
        local flowers = { 1, 1 }
        if shrine then
            eq(#anchors, opts.compact and 2 or 3, label .. " trees")
        else
            eq(#anchors, 1, label .. " trees")
            eq(near.prefab, Presets.LONE_TREE, label .. " tree")
            flowers = FLOWERS[id] or { 1, 2 }
            if opts.compact then flowers = { flowers[1], flowers[1] } end
        end
        ok((by.flower_cave or 0) >= flowers[1] and (by.flower_cave or 0) <= flowers[2], label .. " has " .. tostring(by.flower_cave) .. " Light Flowers")
        for _, l in ipairs(lights) do
            if l.prefab == "flower_cave" then
                -- Inside the tree's light, or it never turns on.
                ok(dist(l, near) <= R[near.prefab] + EPS, label .. " Light Flower outside its tree's light")
                ok(math.max(math.abs(l.x), math.abs(l.z)) >= 4.4, label .. " Light Flower on the wood floor")
            end
        end
        -- The first torch grows under that tree, in its light alone: lit while
        -- every flower recharges.
        for _, p in ipairs(plants) do
            if p.lit then
                ok(dist(p, near) <= R[near.prefab] + Presets.EDGE_BAND + EPS, label .. " lit " .. p.prefab .. " away from the near tree")
            end
        end
    else
        eq(by.flower_cave, nil, label .. " Light Flowers under a shaft")
    end
    -- Mushroom trees keep apart, the dressing's too.
    local trees = {}
    for _, it in ipairs(items) do
        if it.prefab:find("^mushtree") then trees[#trees + 1] = it end
    end
    for i = 1, #trees do
        for j = i + 1, #trees do
            ok(dist(trees[i], trees[j]) >= Presets.TREE_GAP - EPS, label .. " trees " .. dist(trees[i], trees[j]) .. " apart")
        end
    end

    -- Every lit plant can be picked from inside a light; the others grow by
    -- the stone, off the lane.
    local reach = {}
    for _, l in ipairs(lights) do
        if not l.prefab:find("withered") then reach[#reach + 1] = l end
    end
    for _, p in ipairs(plants) do
        if p.lit then
            local covered = false
            for _, l in ipairs(reach) do
                if dist(p, l) <= R[l.prefab] + Presets.EDGE_BAND + EPS then covered = true break end
            end
            ok(covered, label .. " plant " .. p.prefab .. " out of reach")
            ok(math.max(math.abs(p.x), math.abs(p.z)) >= Presets.WOOD - EPS, label .. " lit plant on the wood floor")
        else
            -- Scattered around the stone: off the wood floor, inside the ring.
            local d = dist(p, stone)
            ok(d <= ring_hi + EPS, label .. " scattered plant " .. d .. " from the stone")
            ok(math.max(math.abs(p.x), math.abs(p.z)) >= Presets.WOOD - EPS, label .. " scattered plant on the wood floor")
        end
    end
    -- The lit torch's worth is one group: a revived player doesn't cross the
    -- wood floor to make the first torch.
    for i = 1, #plants do
        for j = i + 1, #plants do
            if plants[i].lit and plants[j].lit then
                local d = dist(plants[i], plants[j])
                ok(d <= 4.7, label .. " lit plants " .. d .. " apart")
            end
        end
    end

    -- The square is sized by what the scene needs; the dressing fits inside
    -- it and never makes it bigger.
    local sq = built.square
    local half = (sq.N / 2 - Presets.MARGIN) * Presets.TILE
    for _, it in ipairs(items) do
        ok(math.abs(it.x - sq.cx * Presets.TILE) <= half + EPS and math.abs(it.z - sq.cy * Presets.TILE) <= half + EPS,
            label .. " " .. it.prefab .. " outside the reserved square")
    end
    local needed = {}
    for _, it in ipairs(items) do
        if not it.decor or it.prefab == "rabbithouse" or it.prefab == "twiggytree" then needed[#needed + 1] = it end
    end
    ok(Presets.Square(needed).N >= sq.N, label .. " square grew for the dressing")

    -- Blockers keep 1 unit from everything a player picks: the torch plants,
    -- Light Flowers and mushroom caps, and don't grow into each other.
    for _, b in ipairs(blockers) do
        for _, p in ipairs(items) do
            if p.plant or p.prefab == "flower_cave" or p.prefab:find("_mushroom$") then
                ok(dist(b, p) >= 1 - EPS, label .. " " .. b.prefab .. " too close to a " .. p.prefab)
            end
        end
    end
    for i = 1, #blockers do
        for j = i + 1, #blockers do
            ok(dist(blockers[i], blockers[j]) >= 2.05 - EPS, label .. " rocks overlap")
        end
    end
    local flowers = {}
    for _, it in ipairs(items) do if it.prefab == "flower_cave" then flowers[#flowers + 1] = it end end
    for i = 1, #flowers do
        for j = i + 1, #flowers do
            ok(dist(flowers[i], flowers[j]) >= 0.55 - EPS, label .. " Light Flowers overlap")
        end
    end
    -- Nothing tall between the default camera and the stone.
    for _, it in ipairs(items) do
        ok(not (Presets.IsTall(it.prefab) and Presets.InFront(frame(it))), label .. " " .. it.prefab .. " in front of the stone")
    end
    return built
end

local IDS = {}
for id in pairs(Presets.ALL) do IDS[#IDS + 1] = id end
table.sort(IDS)

test("presets: every preset holds its rules over many seeds", function()
    for _, id in ipairs(IDS) do
        for seed = 1, 150 do
            local base = { rng = lcg(seed * 7919 + #id) }
            check_build(id, base, id .. "#" .. seed)
            check_build(id, { rng = lcg(seed * 31 + 5), torches = 4 }, id .. " t4 #" .. seed)
            check_build(id, { rng = lcg(seed * 17 + 3), compact = true }, id .. " compact #" .. seed)
            check_build(id, { rng = lcg(seed * 13 + 1), twiggy = true, twiggytree_active = true }, id .. " twiggy #" .. seed)
            check_build(id, { rng = lcg(seed * 11 + 2), twiggy = true, twiggytree_active = true, sapling_mult = 0.5 }, id .. " twiggy rare #" .. seed)
        end
    end
end)

test("presets: torch roll is 3/4 at 70/30, never 5", function()
    local rng, n = lcg(42), 20000
    local c = { [3] = 0, [4] = 0 }
    for _ = 1, n do local t = Presets.RollTorches(rng); c[t] = (c[t] or 0) + 1 end
    eq(c[5], nil, "rolled 5")
    ok(math.abs(c[3] / n - 0.7) < 0.02 and math.abs(c[4] / n - 0.3) < 0.02, string.format("roll %d/%d", c[3], c[4]))
end)

local function count_of(id, opts, prefab)
    local n = 0
    for _, it in ipairs(Presets.Build(id, opts).items) do if it.prefab == prefab then n = n + 1 end end
    return n
end

test("presets: the meadow's tree follows the world's twiggy tree swap; the swamp has no ferns", function()
    for seed = 1, 50 do
        eq(count_of("meadow", { rng = lcg(seed) }, "twiggytree"), 0, "twiggy tree in a sapling world")
        eq(count_of("meadow", { rng = lcg(seed), twiggy = true, twiggytree_active = true }, "evergreen"), 0, "evergreen in a twiggy world")
        eq(count_of("meadow_swamp", { rng = lcg(seed) }, "cave_fern"), 0, "fern in the swamp")
    end
    ok(count_of("meadow", { rng = lcg(1) }, "evergreen") == 1, "the meadow's evergreen")
end)

test("presets: a barren room's scene is one small tree and the room's own rock", function()
    local ROCK = {
        lone = "^$", lone_rocky = "^rock_flintless", lone_bats = "^stalagmite_tall",
        lone_bats_ferny = "^stalagmite_tall", lone_spill = "^stalagmite",
    }
    for id, rock in pairs(ROCK) do
        local rocks = 0
        for seed = 1, 200 do
            local trees = 0
            for _, it in ipairs(Presets.Build(id, { rng = lcg(seed * 37 + 11) }).items) do
                if it.prefab:find("^mushtree") then
                    trees = trees + 1
                    eq(it.prefab, "mushtree_small", id .. " tree")
                end
                ok(not it.prefab:find("_mushroom$"), id .. " has a mushroom cap")
                if it.decor then
                    if it.prefab == "cave_fern" then
                        eq(id, "lone_bats_ferny", "ferns in " .. id)
                    else
                        ok(it.prefab:find(rock), id .. " has a " .. it.prefab)
                        ok(id ~= "lone_spill" or not it.prefab:find("tall"), id .. " has a " .. it.prefab)
                        rocks = rocks + 1
                    end
                end
            end
            eq(trees, 1, id .. " mushroom trees, seed " .. seed)
        end
        ok(id == "lone" or rocks >= 200, id .. " has " .. rocks .. " rocks in 200 builds")
    end
end)

test("presets: the dressing is what the room grows", function()
    local CAPS = { shrine_blue = "blue_mushroom", shrine_red = "red_mushroom", shrine_green = "green_mushroom" }
    local function band(id, prefab_match, seed)
        local list = {}
        for _, it in ipairs(Presets.Build(id, { rng = lcg(seed * 41 + 7) }).items) do
            if it.decor and it.prefab:find(prefab_match) then list[#list + 1] = it end
        end
        return list
    end
    for _, id in ipairs(IDS) do
        for seed = 1, 200 do
            local caps = band(id, "_mushroom$", seed)
            if CAPS[id] == nil then
                eq(#caps, 0, id .. " mushroom caps")
            else
                ok(#caps >= 2 and #caps <= 4, id .. " has " .. #caps .. " caps, seed " .. seed)
                for _, c in ipairs(caps) do
                    eq(c.prefab, CAPS[id], id .. " cap")
                    ok(dist(c, { x = 0, z = 0 }) >= 6.5 - 1.5 - EPS, id .. " cap by the platform")
                end
            end
            -- Only the blue shrine gets more trees, and only away from the platform.
            local more = band(id, "^mushtree", seed)
            if id == "shrine_blue" then
                ok(#more >= 1 and #more <= 3, id .. " has " .. #more .. " outer trees, seed " .. seed)
                for _, t in ipairs(more) do
                    eq(t.prefab, "mushtree_tall", id .. " outer tree")
                    ok(dist(t, { x = 0, z = 0 }) >= 8.5 - EPS, id .. " outer tree by the platform")
                end
            else
                eq(#more, 0, id .. " outer trees")
            end
        end
    end
    -- Ferns: thick in the green forest, none in the blue or the red, which grow none.
    local function mean(id, prefab_match)
        local n = 0
        for seed = 1, 200 do n = n + #band(id, prefab_match, seed) end
        return n / 200
    end
    ok(mean("shrine_green", "^cave_fern$") >= 5, "green ferns")
    eq(mean("shrine_blue", "^cave_fern$"), 0, "blue ferns")
    eq(mean("shrine_red", "^cave_fern$"), 0, "red ferns")
    eq(mean("meadow_forest", "^cave_fern$"), 0, "forest ferns")
    ok(mean("mud_ferns", "^cave_fern$") > mean("mud_spires", "^cave_fern$"), "mud ferns")
    ok(mean("mud_spires", "^stalagmite_tall") >= 2, "mud stalagmites")
    ok(mean("shrine_red", "^stalagmite") >= 2, "red stalagmites")
end)

test("presets: a shrine's trees are no mirror image, and compact keeps the opposite corner", function()
    for _, id in ipairs({ "shrine_blue", "shrine_red", "shrine_green" }) do
        for seed = 1, 300 do
            local function trees(opts)
                local near, far = nil, {}
                for _, it in ipairs(Presets.Build(id, opts).items) do
                    if it.near then near = it elseif it.anchor then far[#far + 1] = it end
                end
                return near, far
            end
            local function angle(near, t) -- from the near tree's bearing, 0 to 180 degrees
                local d = math.abs(math.atan2(t.z, t.x) - math.atan2(near.z, near.x))
                if d > math.pi then d = 2 * math.pi - d end
                return math.deg(d)
            end
            local near, far = trees({ rng = lcg(seed * 19 + 4) })
            local a1, a2 = angle(near, far[1]), angle(near, far[2])
            ok(math.abs(a1 - a2) >= 10, id .. " far trees mirror each other, seed " .. seed)
            ok(math.min(a1, a2) >= 65, id .. " far tree crowds the near one, seed " .. seed)
            near, far = trees({ rng = lcg(seed * 19 + 4), compact = true })
            ok(angle(near, far[1]) >= 160, id .. " compact tree not opposite, seed " .. seed)
        end
    end
end)

test("presets: the scene is one place: dressing inside the reserved square, corners included, nothing on the wood floor", function()
    local BARE = { lone = true, clearing = true } -- no dressing at all
    for _, id in ipairs(IDS) do
        local corner = 0
        for seed = 1, 300 do
            local built = Presets.Build(id, { rng = lcg(seed * 3 + 1), twiggy = seed % 2 == 0, twiggytree_active = seed % 2 == 0 })
            local dressing = 0
            for _, it in ipairs(built.items) do
                if it.decor then
                    dressing = dressing + 1
                    ok(math.max(math.abs(it.x), math.abs(it.z)) >= Presets.WOOD - EPS, id .. " " .. it.prefab .. " on the wood floor, seed " .. seed)
                    -- Past the torch plants' ring: only a corner of the square is out there.
                    if dist(it, { x = 0, z = 0 }) > Presets.RING + 1 and it.prefab ~= "rabbithouse" then corner = corner + 1 end
                end
            end
            if BARE[id] then
                eq(dressing, seed % 2 == 0 and 1 or 0, id .. " dressing, seed " .. seed) -- the twiggy tree only
            else
                ok(dressing >= 2, id .. " has " .. dressing .. " pieces of dressing, seed " .. seed)
            end
        end
        ok(BARE[id] or id == "meadow_forest" or corner > 0, id .. " never uses a corner of its square")
    end
end)

test("presets: the torch plants never all fall in one quarter, and a side can stay empty", function()
    for _, id in ipairs(IDS) do
        local open, total = 0, 300
        for seed = 1, total do
            local built = Presets.Build(id, { rng = lcg(seed * 5 + 2) })
            local quad = {}
            for _, it in ipairs(built.items) do
                if it.plant then quad[(it.x >= 0 and 1 or 0) + (it.z >= 0 and 2 or 0)] = true end
            end
            local n = 0
            for _ in pairs(quad) do n = n + 1 end
            -- The village's beds hold 2 of its torches, so a roll of 3 leaves only the lit plants.
            if id ~= "meadow_village" then ok(n >= 2, id .. " plants in " .. n .. " quarter only, seed " .. seed) end
            if n <= 3 then open = open + 1 end
        end
        -- No rule spreads them over every quarter: that drew a ring.
        ok(open >= total * 0.1, id .. " left a quarter empty in only " .. open .. " builds")
    end
end)

test("presets: the village is two beds beside the stone, a path between them and one hutch beyond", function()
    for seed = 1, 500 do
        local built = Presets.Build("meadow_village", { rng = lcg(seed), twiggy = seed % 2 == 0, twiggytree_active = seed % 2 == 0 })
        local hutches, bed = 0, {}
        for _, it in ipairs(built.items) do
            local a, b = frame(it)
            if it.prefab == "rabbithouse" then
                hutches = hutches + 1
                ok(a >= Presets.HUTCH[1] - 0.5 and math.abs(b) < 1.5, "hutch off the end of the path")
                ok(dist(it, { x = 0, z = 0 }) > 16, "hutch within a bunnyman's reach of the stone")
            elseif it.bed then
                bed[it.prefab] = (bed[it.prefab] or 0) + 1
                ok(math.abs(b) >= 0.7 and a > 6.5 and a < 8.5, "bed plant out of place, seed " .. seed)
                ok((b < 0) == (it.prefab == "grass"), it.prefab .. " in the wrong bed")
            elseif it.decor or it.plant then
                ok(not (a >= 0 and a < Presets.HUTCH[1] - 0.5 and math.abs(b) < Presets.PATH_HALF), it.prefab .. " on the path to the hutch, seed " .. seed)
            end
        end
        eq(hutches, 1, "hutches, seed " .. seed)
        eq(bed.grass, 4, "grass in the bed")
        eq(bed.sapling or bed.twigs, 4, "saplings or twigs in the bed")
        local compact = Presets.Build("meadow_village", { rng = lcg(seed), compact = true })
        for _, it in ipairs(compact.items) do
            ok(it.prefab ~= "rabbithouse" and not it.bed, "the compact form has a " .. (it.bed and "bed" or "hutch"))
        end
    end
    for _, id in ipairs(IDS) do
        if id ~= "meadow_village" then eq(count_of(id, { rng = lcg(5) }, "rabbithouse"), 0, id .. " has a hutch") end
    end
end)

test("presets: loose twigs lie in groups, one of them beside a twiggy tree", function()
    for _, id in ipairs(IDS) do
        for seed = 1, 200 do
            local built = Presets.Build(id, { rng = lcg(seed * 19 + 4), twiggy = true, twiggytree_active = true })
            local twigs, trees, by_group = {}, {}, {}
            for _, it in ipairs(built.items) do
                if it.prefab == "twigs" and it.group then
                    twigs[#twigs + 1] = it
                    by_group[it.group] = (by_group[it.group] or 0) + 1
                end
                if it.prefab == "twiggytree" then trees[#trees + 1] = it end
            end
            for g, k in pairs(by_group) do ok(k >= 2, id .. " twig group " .. g .. " of " .. k .. ", seed " .. seed) end
            -- Thinned by the world's sapling setting, still no twig alone.
            for _, mult in ipairs({ 0.5, 0.75 }) do
                local thin = Presets.Build(id, { rng = lcg(seed * 7 + 1), twiggy = true, twiggytree_active = true, sapling_mult = mult })
                local g2 = {}
                for _, it in ipairs(thin.items) do
                    if it.prefab == "twigs" and it.group then g2[it.group] = (g2[it.group] or 0) + 1 end
                end
                for g, k in pairs(g2) do
                    local grass = 0
                    for _, it in ipairs(thin.items) do if it.prefab == "grass" and it.group == g then grass = grass + 1 end end
                    ok(k >= 2 or grass >= 1, id .. " lone twig at " .. mult .. ", seed " .. seed)
                end
            end
            -- Every twig counts here, lit and bed ones too: the tree stands by some of them.
            twigs = {}
            for _, it in ipairs(built.items) do if it.prefab == "twigs" then twigs[#twigs + 1] = it end end
            if #twigs > 0 then
                local near = false
                for _, t in ipairs(trees) do
                    for _, w in ipairs(twigs) do near = near or dist(t, w) <= 2.2 + Presets.GROUP_SPREAD + EPS end
                end
                ok(near, id .. " no twiggy tree by the twigs, seed " .. seed)
            end
        end
    end
end)

test("presets: dressing grows in clusters", function()
    local function pairs_within(id, prefab_match, d_max, need)
        local alone, total = 0, 0
        for seed = 1, 300 do
            local built = Presets.Build(id, { rng = lcg(seed * 23 + 9) })
            local list = {}
            for _, it in ipairs(built.items) do
                if it.decor and it.prefab:find(prefab_match) then list[#list + 1] = it end
            end
            if #list >= 2 then
                for i, p in ipairs(list) do
                    local near = false
                    for j, q in ipairs(list) do near = near or (i ~= j and dist(p, q) <= d_max + EPS) end
                    total = total + 1
                    if not near then alone = alone + 1 end
                end
            end
        end
        ok(alone <= total * (1 - need), id .. " " .. prefab_match .. ": " .. alone .. " of " .. total .. " stand alone")
    end
    pairs_within("meadow_swamp", "^reeds$", 2.6, 0.95)
    -- One stand of reeds, or two.
    for seed = 1, 300 do
        local reeds = {}
        for _, it in ipairs(Presets.Build("meadow_swamp", { rng = lcg(seed * 29 + 3) }).items) do
            if it.prefab == "reeds" then reeds[#reeds + 1] = { it = it } end
        end
        local function root(r) while r.up do r = r.up end return r end
        for i = 1, #reeds do
            for j = i + 1, #reeds do
                if dist(reeds[i].it, reeds[j].it) <= 2.6 + EPS and root(reeds[i]) ~= root(reeds[j]) then root(reeds[j]).up = root(reeds[i]) end
            end
        end
        local stands = {}
        for _, r in ipairs(reeds) do stands[root(r)] = true end
        local k = 0
        for _ in pairs(stands) do k = k + 1 end
        ok(k <= 2, k .. " stands of reeds, seed " .. seed)
    end
    pairs_within("shrine_red", "^stalagmite", 2.4, 0.95)
    pairs_within("lone_rocky", "^rock_flintless", 2.4, 0.95)
    pairs_within("fumarole_oasis", "^cave_fern_withered$", 2.6, 0.95)
    pairs_within("meadow_forest", "^evergreen$", 5.2, 0.9)
    pairs_within("shrine_green", "^cave_fern$", 2.4, 0.9)
end)

test("presets: oasis withered flowers sit at the beam's edge, off the wood floor", function()
    for seed = 1, 2000 do
        local built = Presets.Build("fumarole_oasis", { rng = lcg(seed) })
        for _, it in ipairs(built.items) do
            if it.prefab == "flower_cave_withered" then
                local d = dist(it, { x = 0, z = 0 })
                ok(d <= 5.4 + EPS and math.max(math.abs(it.x), math.abs(it.z)) >= Presets.WOOD - EPS, "withered flower " .. d .. " out, seed " .. seed)
            end
        end
    end
end)

-------------------------------------------------------------------------------
-- Feature 2: biome choice

local Biomes = require("safertouchstones/biomes")
local VANILLA_TASKS = {
    "MudWorld", "MudCave", "MudLights", "MudPit", "BigBatCave", "RockyLand", "RedForest", "GreenForest",
    "BlueForest", "SpillagmiteCaverns", "SwampySinkhole", "CaveSwamp", "UndergroundForest", "PleasantSinkhole",
    "FungalNoiseForest", "FungalNoiseMeadow", "BatCloister", "RabbitTown", "RabbitCity", "SpiderLand",
    "RabbitSpiderWar", "CentipedeCaveTask",
}

-- Every room a vanilla stone task can use (map/tasks/caves.lua), pits left out.
local VANILLA_ROOMS = {
    "BGBatCaveRoom", "BGBlueMush", "BGGreenMush", "BGMud", "BGRedMush", "BGRockyCaveRoom", "BGSinkhole",
    "BGSinkholeSwamp", "BGSinkholeSwampRoom", "BGSpillagmiteRoom", "BatCave", "BatsAndRocky", "BatsAndSlurtles",
    "BattyCave", "BlueMushForest", "BlueMushMeadow", "BlueSpiderForest", "DarkSwamp", "DropperCanyon",
    "DropperDesolation", "FernGully", "FernyBatCave", "FungusNoiseForest", "FungusNoiseMeadow", "GrasslandSinkhole",
    "GreenMushForest", "GreenMushMeadow", "GreenMushNoise", "GreenMushPonds", "GreenMushRabbits", "GreenMushSinkhole",
    "LightPlantField", "MudWithRabbit", "RabbitArea", "RabbitCity", "RabbitSinkhole", "RabbitTown", "RedMushForest",
    "RedMushPillars", "RedSpiderForest", "RockyHatchingGrounds", "RockyPlains", "SinkholeCopses", "SinkholeForest",
    "SinkholeOasis", "SinkholeSwamp", "SlurtleCanyon", "SlurtlePlains", "SparseSinkholes", "SpiderIncursion",
    "SpiderSinkholeMarsh", "SpidersAndBats", "SpillagmiteForest", "SpillagmiteMeadow", "StalagmiteForest",
    "StalagmitesAndLights", "TentacleMud", "TentaclesAndTrees", "ThuleciteDebris", "WormPlantField",
}
-- The rooms that grow mushroom trees.
local FUNGUS_ROOMS = {
    BGBlueMush = true, BlueMushForest = true, BlueMushMeadow = true, BlueSpiderForest = true, DropperDesolation = true,
    BGRedMush = true, RedMushForest = true, RedMushPillars = true, RedSpiderForest = true, StalagmiteForest = true,
    SpillagmiteMeadow = true, BGGreenMush = true, GreenMushForest = true, GreenMushMeadow = true, GreenMushNoise = true,
    GreenMushPonds = true, GreenMushRabbits = true, GreenMushSinkhole = true, FungusNoiseForest = true,
    FungusNoiseMeadow = true,
}
local SETTINGS = { {}, { mushtree = "never" }, { mushtree = "rare", flower_cave = "never" }, { cavelight = "never" }, { flower_cave = "rare" } }

test("biomes: every vanilla task and room has its own list, and every listed preset exists", function()
    for _, task in ipairs(VANILLA_TASKS) do
        ok(Biomes.TASKS[task] ~= nil, task .. " has no list")
        for _, id in ipairs(Biomes.TASKS[task]) do ok(Presets.ALL[id] ~= nil, id .. " isn't a preset") end
    end
    for _, room in ipairs(VANILLA_ROOMS) do ok(Biomes.ROOMS[room] ~= nil, room .. " has no list") end
    for room, list in pairs(Biomes.ROOMS) do
        ok(#list > 0, room .. " has an empty list")
        for _, id in ipairs(list) do ok(Presets.ALL[id] ~= nil, id .. " isn't a preset") end
    end
    for _, id in ipairs(Biomes.ANY) do ok(Presets.ALL[id] ~= nil, id .. " isn't a preset") end
    for _, id in ipairs(Biomes.FALLBACK) do ok(Presets.ALL[id] ~= nil, id .. " isn't a preset") end
    for id in pairs(Presets.ALL) do ok(Biomes.KIND[id] ~= nil, id .. " has no kind") end
end)

test("biomes: the room decides the scene, the task only where the room is unknown", function()
    local function scene(task, room, chosen) return Biomes.Scene(task, room, chosen, {}, lcg(7)) end
    eq(scene("RockyLand", "RockyPlains", "lone"), "lone_rocky", "rocky room")
    eq(scene("BigBatCave", "FernyBatCave", "lone_bats"), "lone_bats_ferny", "ferny bat cave")
    eq(scene("MudCave", "BGBatCaveRoom", "mud_ferns"), "lone_bats", "the mud cave's bat background")
    -- One task, three rooms, three scenes.
    eq(scene("SpiderLand", "SpidersAndBats", "lone"), "lone_spill", "spider land's bat room")
    eq(scene("SpiderLand", "SpiderIncursion", "lone"), "meadow", "spider land's sinkhole")
    eq(scene("SpiderLand", "SpiderSinkholeMarsh", "lone"), "meadow_reeds", "spider land's marsh")
    -- A blue room in the mixed forest gets the blue shrine, whatever the task drew.
    eq(scene("FungalNoiseForest", "BlueMushForest", "shrine_red"), "shrine_blue", "blue room")
    eq(scene("MudLights", "LightPlantField", "mud_spires"), "bulb_bed", "light flower field")
    eq(scene("PleasantSinkhole", "GrasslandSinkhole", "meadow"), "clearing", "grassland")
    eq(scene("RockyLand", "SomeModRoom", "lone_rocky"), "lone_rocky", "unknown room")
    eq(scene("CentipedeCaveTask", "VentsRoom", "fumarole_oasis"), "fumarole_oasis", "fumarole")
end)

test("biomes: mushroom shrines and caps go to mushroom rooms only; tasks without mushroom trees get one small tree at most", function()
    local function fungal(id) return id:find("^shrine") ~= nil end
    for room, list in pairs(Biomes.ROOMS) do
        for _, id in ipairs(list) do
            ok(not fungal(id) or FUNGUS_ROOMS[room], room .. " lists " .. id)
        end
    end
    local FUNGUS_TASKS = { RedForest = true, GreenForest = true, BlueForest = true, FungalNoiseForest = true, FungalNoiseMeadow = true }
    for _, task in ipairs(VANILLA_TASKS) do
        for _, id in ipairs(Biomes.TASKS[task]) do ok(not fungal(id) or FUNGUS_TASKS[task], task .. " lists " .. id) end
    end
    for _, id in ipairs(Biomes.FALLBACK) do ok(not fungal(id), "fallback " .. id) end
    -- Whatever the settings and whatever the task drew, no shrine outside a mushroom room.
    for _, room in ipairs(VANILLA_ROOMS) do
        if not FUNGUS_ROOMS[room] then
            for _, o in ipairs(SETTINGS) do
                for _, task in ipairs(VANILLA_TASKS) do
                    local chosen = Biomes.Choose(task, o, lcg(3), true)
                    if chosen ~= nil and not FUNGUS_TASKS[task] then
                        local id = Biomes.Scene(task, room, chosen, o, lcg(5))
                        ok(id == nil or not fungal(id), room .. " in " .. task .. " got " .. tostring(id))
                    end
                end
            end
        end
    end
end)

test("biomes: the village needs a hutch room in a rabbit town, and a world with hutches", function()
    for _, task in ipairs(VANILLA_TASKS) do
        for _, id in ipairs(Biomes.TASKS[task]) do ok(id ~= "meadow_village", task .. " lists the village") end
    end
    for _, id in ipairs(Biomes.ANY) do ok(id ~= "meadow_village", "village with matching off") end
    for _, id in ipairs(Biomes.FALLBACK) do ok(id ~= "meadow_village", "village as a fallback") end
    local function villages(task, room, overrides)
        local n = 0
        for seed = 1, 200 do
            if Biomes.Scene(task, room, "meadow", overrides or {}, lcg(seed * 7919 + 13)) == "meadow_village" then n = n + 1 end -- a small seed's first draw is near 0
        end
        return n
    end
    for _, room in ipairs({ "RabbitArea", "RabbitTown", "RabbitCity", "RabbitSinkhole" }) do
        local n = villages("RabbitTown", room)
        ok(n > 50 and n < 150, room .. " village in " .. n .. " of 200")
        eq(villages("RabbitSpiderWar", room), 0, room .. " in the war")
        eq(villages("RabbitCity", room, { bunnymen = "never" }), 0, room .. " in a world without hutches")
    end
    for _, room in ipairs(VANILLA_ROOMS) do
        if room:find("^Rabbit") == nil then eq(villages("RabbitTown", room), 0, room) end
    end
    eq(villages("RabbitTown", "PitRoom"), 0, "pit room")
end)

test("biomes: rocky, bat-cave and stalagmite stones never get a shaft", function()
    for task in pairs(Biomes.NO_SHAFT) do
        for _, o in ipairs(SETTINGS) do
            for _, id in ipairs(Biomes.Candidates(task, o, true)) do
                ok(Biomes.KIND[id] ~= "shaft", task .. " got " .. id)
            end
        end
    end
    eq(#Biomes.Candidates("RockyLand", { mushtree = "never" }, true), 0, "rocky with no mushroom trees falls to vanilla")
    -- By room too: a bat room in a task that may draw a shaft (SpiderLand's).
    for room in pairs(Biomes.NO_SHAFT_ROOMS) do
        for _, o in ipairs(SETTINGS) do
            for id in pairs(Presets.ALL) do
                local got = Biomes.Scene("SpiderLand", room, id, o, lcg(2))
                ok(got == nil or Biomes.KIND[got] ~= "shaft", room .. " got " .. tostring(got))
            end
        end
    end
    eq(Biomes.Scene("SpiderLand", "SpidersAndBats", "clearing", { mushtree = "never" }, lcg(1)), nil, "bat room with no mushroom trees: vanilla")
end)

test("biomes: world settings take lights out", function()
    for _, task in ipairs(VANILLA_TASKS) do
        for _, id in ipairs(Biomes.Candidates(task, { cavelight = "never" }, true)) do
            ok(Biomes.KIND[id] ~= "shaft", task .. " shaft with sinkhole lights off")
        end
        for _, id in ipairs(Biomes.Candidates(task, { flower_cave = "rare" }, true)) do
            ok(Biomes.KIND[id] ~= "bulbs", task .. " bulbs with light flowers rare")
        end
    end
    for _, room in ipairs(VANILLA_ROOMS) do
        for _, o in ipairs(SETTINGS) do
            local chosen = Biomes.Choose("MudWorld", o, lcg(4), true)
            local id = chosen ~= nil and Biomes.Scene("MudWorld", room, chosen, o, lcg(4)) or nil
            ok(id == nil or Biomes.Allowed(id, o), room .. " got " .. tostring(id))
        end
    end
    -- The Light Flower field keeps its tree when Light Flowers are turned down.
    eq(Biomes.Scene("MudLights", "LightPlantField", "mud_ferns", { flower_cave = "never" }, lcg(1)), "mud_ferns", "flower field")
    eq(table.concat(Biomes.Candidates("MudWorld", { flower_cave = "never" }, true), ","), "mud_ferns,mud_spires", "mud keeps its tree")
    eq(table.concat(Biomes.Candidates("MudWorld", { mushtree = "never" }, true), ","), "clearing", "mud falls back")
    eq(Biomes.Choose("MudWorld", { mushtree = "never", cavelight = "never" }, lcg(1), true), nil, "nothing left: vanilla")
    ok(Biomes.Allowed("meadow", { cavelight = "slow" }), "slow sinkhole lights don't remove shafts")
end)

test("biomes: weights 2 for night-lit presets, 1 for shafts", function()
    local rng, n = lcg(9), 30000
    local c = {}
    for _ = 1, n do
        local id = Biomes.Scene("GreenForest", "GreenMushSinkhole", "shrine_green", {}, rng)
        c[id] = (c[id] or 0) + 1
    end
    ok(math.abs(c.shrine_green / n - 2 / 3) < 0.02, "green shrine " .. c.shrine_green)
    ok(math.abs(c.meadow / n - 1 / 3) < 0.02, "meadow " .. c.meadow)
end)

test("biomes: an unknown task gets the smallest scene; matching off uses every base preset", function()
    eq(table.concat(Biomes.Candidates("SomeModTask", {}, true), ","), "lone", "fallback")
    eq(table.concat(Biomes.Candidates("SomeModTask", { mushtree = "rare" }, true), ","), "clearing", "fallback without mushroom trees")
    eq(#Biomes.Candidates("SomeModTask", { mushtree = "rare", cavelight = "never" }, true), 0, "nothing left")
    eq(#Biomes.Candidates("CentipedeCaveTask", {}, false), #Biomes.ANY, "matching off")
end)

-------------------------------------------------------------------------------
-- Feature 2: worldgen hooks

local Worldgen = require("safertouchstones/worldgen")
local NODE_TYPE = { Default = 0, Blank = 1, Background = 2, Room = 5, BackgroundRoom = 6 }
local IMPASSABLE = 1
local GROUND_TYPES = {}
for i = 1, 36 do GROUND_TYPES[i] = "tile" .. i end
GROUND_TYPES[5], GROUND_TYPES[7], GROUND_TYPES[9] = "SAVANNA", "FOREST", "WOODFLOOR"
GROUND_TYPES[13], GROUND_TYPES[14], GROUND_TYPES[35], GROUND_TYPES[36] = "FUNGUS", "SINKHOLE", "FUNGUSRED", "FUNGUSGREEN"
local function wenv(seed)
    return {
        NODE_TYPE = NODE_TYPE, LAYOUT_STATIC = 0, TILES = { SINKHOLE = "SINKHOLE" },
        IsImpassableTile = function(tile) return tile == IMPASSABLE end,
        IsPrefabInactive = function() return false end,
        VanillaLayout = function() return { ground = { { 9, 9 }, { 9, 9 } }, ground_types = GROUND_TYPES } end,
        rng = lcg(seed or 1), print = function() end,
    }
end

test("worldgen: Caves stones become presets for their task; forest stones stay vanilla", function()
    local Level = {}
    function Level:ChooseSetPieces()
        self.chosen_tasks = {
            { id = "MudWorld", set_pieces = { { name = "ResurrectionStone" }, { name = "Other" } } },
            { id = "CentipedeCaveTask", set_pieces = { { name = "ResurrectionStone" } } },
        }
    end
    local cfg = { match_biome = true }
    Worldgen.WrapLevel(Level, cfg, wenv())
    local cave = setmetatable({ location = "cave", overrides = { sapling = "rare" } }, { __index = Level })
    cave:ChooseSetPieces()
    local mud = Worldgen.PresetFromName(cave.chosen_tasks[1].set_pieces[1].name)
    ok(mud == "mud_ferns" or mud == "mud_spires", "mud got " .. tostring(cave.chosen_tasks[1].set_pieces[1].name))
    eq(cave.chosen_tasks[1].set_pieces[2].name, "Other", "other set piece")
    eq(cave.chosen_tasks[2].set_pieces[1].name, "SaferTouchStones_fumarole_oasis", "fumarole")
    eq(cfg.overrides.sapling, "rare", "overrides kept for placement")
    local forest = setmetatable({ location = "forest" }, { __index = Level })
    forest:ChooseSetPieces()
    eq(forest.chosen_tasks[1].set_pieces[1].name, "ResurrectionStone", "forest stone")
end)

local function fumarole_task(nodes)
    local original = { { name = "SaferTouchStones_fumarole_oasis" }, { name = "SomeOtherPiece" }, { name = "ResurrectionStone" } }
    return { id = "CentipedeCaveTask", set_pieces = original, nodes = nodes }, original
end
local function node(name, type, extra)
    local n = { data = { name = name, type = type, value = 2, terrain_contents = {} } }
    for k, v in pairs(extra or {}) do n.data[k] = v end
    return n
end

test("worldgen: the oasis goes to a background vent node, never mutating the shared list", function()
    local nest = node("CentipedeNest", NODE_TYPE.Room)
    local bg = node("background", NODE_TYPE.Background)
    local bgroom = node("background", NODE_TYPE.BackgroundRoom)
    local task, original = fumarole_task({ nest = nest, bg = bg, bgroom = bgroom })
    local Story, seen = {}, nil
    function Story:InsertAdditionalSetPieces(task_nodes)
        local tasks = task_nodes or self.rootNode:GetChildren()
        for _, t in pairs(tasks) do
            seen = {}
            for _, p in ipairs(t.set_pieces) do seen[#seen + 1] = p.name end
        end
    end
    local cfg = {}
    Worldgen.WrapStory(Story, cfg, wenv())
    local story = setmetatable({ rootNode = { GetChildren = function() return { task } end } }, { __index = Story })
    story:InsertAdditionalSetPieces()
    eq(table.concat(seen, ","), "SomeOtherPiece,ResurrectionStone", "vanilla saw the oasis, or missed a vanilla stone")
    ok(task.set_pieces == original and #original == 3, "set_pieces list changed")
    eq(bg.data.terrain_contents.countstaticlayouts["SaferTouchStones_fumarole_oasis"], 1, "oasis node")
    ok(nest.data.terrain_contents.countstaticlayouts == nil, "oasis in the nest")
    -- Called again on retry with the same list: still finds the oasis.
    bg.data.terrain_contents = {}
    story:InsertAdditionalSetPieces({ task })
    eq(bg.data.terrain_contents.countstaticlayouts["SaferTouchStones_fumarole_oasis"], 1, "oasis on retry")
    ok(cfg.nodes.CentipedeCaveTask == task.nodes, "nodes not kept for placement")
end)

test("worldgen: fumarole node order: vent rooms next, the nest only when nothing else fits", function()
    local env = wenv()
    local nest = node("CentipedeNest", NODE_TYPE.Room)
    local vents = node("VentsRoom", NODE_TYPE.Default)
    local entrance = node("VentsRoom", NODE_TYPE.Default, { entrance = true })
    local wall = node("background", NODE_TYPE.Background, { value = IMPASSABLE })
    eq(Worldgen.PickFumaroleNode({ nodes = { nest = nest, vents = vents, wall = wall } }, env), vents, "vent room")
    eq(Worldgen.PickFumaroleNode({ nodes = { nest = nest, entrance = entrance, wall = wall } }, env), nest, "only the nest")
    eq(Worldgen.PickFumaroleNode({ nodes = { entrance = entrance, wall = wall } }, env), nil, "nothing")
end)

-- obj_layout stand-in: a layout fits when its ground matrix is at most `limit` tiles wide.
local function fake_layouts(limit)
    local calls = {}
    local obj = {}
    function obj.Convert(node_id, item, addEntity)
        calls[#calls + 1] = "vanilla:" .. item
        local out = addEntity.args.entitiesOut
        out.resurrectionstone = out.resurrectionstone or {}
        table.insert(out.resurrectionstone, {})
    end
    function obj.ConvertLayoutToEntitylist(layout)
        local list = {}
        for prefab, ps in pairs(layout.layout) do
            for _, p in ipairs(ps) do list[#list + 1] = { prefab = prefab, x = p.x, y = p.y } end
        end
        return list
    end
    function obj.ReserveAndPlaceLayout(node_id, layout, prefabs, addEntity)
        calls[#calls + 1] = #layout.ground
        if #layout.ground <= limit then
            for _, p in ipairs(prefabs) do
                local out = addEntity.args.entitiesOut
                out[p.prefab] = out[p.prefab] or {}
                table.insert(out[p.prefab], p)
            end
        end
    end
    return obj, calls
end
local function add_fn() return { args = { entitiesOut = {} } } end

test("worldgen: Convert falls back full -> smaller compact -> vanilla, and leaves other layouts alone", function()
    local cfg = { overrides = {} }
    for _, id in ipairs(IDS) do
        for _, twiggy in ipairs({ false, true }) do
            local env = wenv(#id * 7 + (twiggy and 1 or 0))
            env.IsPrefabInactive = function(prefab) return twiggy and prefab == "sapling" end
            -- Everything fits: the full preset, one reservation.
            local obj, calls = fake_layouts(99)
            Worldgen.WrapConvert(obj, cfg, env)
            local add = add_fn()
            obj.Convert(1, "SaferTouchStones_" .. id, add)
            eq(#calls, 1, id .. " full fit calls")
            eq(#add.args.entitiesOut.resurrectionstone, 1, id .. " stones")
            -- Room for 4 tiles only: the compact preset, still with its light and plants.
            obj, calls = fake_layouts(4)
            Worldgen.WrapConvert(obj, cfg, env)
            add = add_fn()
            obj.Convert(1, "SaferTouchStones_" .. id, add)
            eq(#add.args.entitiesOut.resurrectionstone, 1, id .. " compact stones")
            ok(add.args.entitiesOut.grass ~= nil, id .. " compact fell to vanilla (calls " .. table.concat(calls, ",") .. ")")
            if calls[1] > 4 then eq(calls[2], 4, id .. " compact square") end
            for i = 2, #calls do ok(type(calls[i]) ~= "number" or calls[i] < calls[1], id .. " retry not smaller") end
            -- No room: the vanilla stone.
            obj, calls = fake_layouts(2)
            Worldgen.WrapConvert(obj, cfg, env)
            add = add_fn()
            obj.Convert(1, "SaferTouchStones_" .. id, add)
            eq(calls[#calls], "vanilla:ResurrectionStone", id .. " vanilla fallback")
            eq(#add.args.entitiesOut.resurrectionstone, 1, id .. " fallback stone")
        end
    end

    local obj, calls = fake_layouts(99)
    Worldgen.WrapConvert(obj, cfg, wenv())
    obj.Convert(1, "Maxwell1", add_fn())
    eq(calls[1], "vanilla:Maxwell1", "other layout")
end)

test("worldgen: the room decides the scene at placement", function()
    local function place(node_id, item, cfg, seed)
        local obj, calls = fake_layouts(99)
        Worldgen.WrapConvert(obj, cfg or { overrides = {}, match_biome = true }, wenv((seed or 3) * 7919 + 13))
        local add = add_fn()
        obj.Convert(node_id, item, add)
        eq(#add.args.entitiesOut.resurrectionstone, 1, node_id .. " stones")
        local out = {}
        for prefab, list in pairs(add.args.entitiesOut) do out[prefab] = #list end
        return out, calls
    end
    -- A rocky room, though the task drew something else: one small tree, no other fungus.
    for seed = 1, 30 do
        local out = place("RockyLand:3:RockyPlains", "SaferTouchStones_shrine_blue", nil, seed)
        eq(out.mushtree_small, 1, "rocky trees") eq(out.mushtree_tall, nil, "blue trees in the rocky room")
        eq(out.blue_mushroom, nil, "caps in the rocky room") eq(out.cave_fern, nil, "ferns in the rocky room")
        eq(out.grass, 6, "rocky grass") eq(out.sapling, 6, "rocky saplings")
    end
    -- SpiderLand: the sinkhole room gets the shaft, the bat room the tree.
    eq(place("SpiderLand:0:SpiderIncursion", "SaferTouchStones_lone").cavelight, 1, "sinkhole room shaft")
    local bats = place("SpiderLand:BG_4:SpidersAndBats", "SaferTouchStones_lone")
    eq(bats.cavelight, nil, "bat room shaft") eq(bats.mushtree_small, 1, "bat room tree")
    -- The village: a hutch room in a rabbit town, about half the time.
    local n = 0
    for seed = 1, 40 do
        n = n + (place("RabbitTown:2:RabbitArea", "SaferTouchStones_meadow", nil, seed).rabbithouse or 0)
        eq(place("RabbitTown:BG_3:BGSinkhole", "SaferTouchStones_meadow", nil, seed).rabbithouse, nil, "background room hutch")
        eq(place("RabbitTown:1:PitRoom", "SaferTouchStones_meadow", nil, seed).rabbithouse, nil, "pit room hutch")
        eq(place("RabbitSpiderWar:1:RabbitArea", "SaferTouchStones_meadow", nil, seed).rabbithouse, nil, "war hutch")
    end
    ok(n > 8 and n < 32, "hutches in " .. n .. " of 40 rabbit rooms")
    -- World settings: a bat room whose tree is off gets the vanilla stone, not the task's shaft.
    local out, calls = place("SpiderLand:1:SpidersAndBats", "SaferTouchStones_clearing", { overrides = { mushtree = "never" }, match_biome = true })
    eq(calls[#calls], "vanilla:ResurrectionStone", "bat room fallback") eq(out.cavelight, nil, "bat room shaft")
    -- Matching off: the scene drawn for the stone stays, whatever the room.
    out = place("RockyLand:3:RockyPlains", "SaferTouchStones_shrine_blue", { overrides = {}, match_biome = false })
    ok((out.mushtree_tall or 0) >= 3, "matching off")
end)

test("worldgen: compact layouts fit 4 tiles, full ones 7", function()
    local env = wenv()
    for seed = 1, 60 do
        for _, id in ipairs(IDS) do
            for _, twiggy in ipairs({ false, true }) do
                local opts = { rng = lcg(seed * 5 + 1), twiggy = twiggy, twiggytree_active = twiggy }
                local full = Worldgen.BuildLayout("x", id, opts, env.VanillaLayout(), env)
                ok(#full.ground <= 7, id .. " full needs " .. #full.ground)
                opts.compact = true
                local compact = Worldgen.BuildLayout("x", id, opts, env.VanillaLayout(), env)
                ok(#compact.ground <= 4, id .. " compact needs " .. #compact.ground)
            end
        end
    end
end)

test("worldgen: the ground covers every item and paints only the wood under the stone, and the oasis's turf", function()
    local env = wenv()
    for seed = 1, 40 do
        for _, id in ipairs(IDS) do
            for _, compact in ipairs({ false, true }) do
                local layout, built = Worldgen.BuildLayout("x", id, { rng = lcg(seed), compact = compact }, env.VanillaLayout(), env)
                local N = #layout.ground
                local sx, sy
                for prefab, ps in pairs(layout.layout) do
                    for _, p in ipairs(ps) do
                        ok(math.abs(p.x) <= N / 2 - Presets.MARGIN + EPS and math.abs(p.y) <= N / 2 - Presets.MARGIN + EPS, id .. " " .. prefab .. " outside the ground")
                        if prefab == "resurrectionstone" then sx, sy = p.x, p.y end
                    end
                end
                -- The stone keeps a tile corner: N/2 + its x is a whole number.
                eq(N / 2 + sx, math.floor(N / 2 + sx), id .. " stone off a tile corner")
                eq(N / 2 + sy, math.floor(N / 2 + sy), id .. " stone off a tile corner")
                local wood = 0
                for r = 1, N do
                    eq(#layout.ground[r], N, id .. " ground row")
                    for c = 1, N do
                        local v = layout.ground[r][c]
                        if v == 9 then wood = wood + 1 end
                        ok(v == 0 or v == 9 or (id == "fumarole_oasis" and layout.ground_types[v] == "SINKHOLE"), id .. " painted tile " .. tostring(v))
                    end
                end
                eq(wood, 4, id .. " wood tiles")
                -- Columns N/2 + x and N/2 + 1 + x hold the patch.
                eq(layout.ground[N / 2 + sy][N / 2 + sx], 9, id .. " patch under the stone")
                eq(layout.ground[N / 2 + 1 + sy][N / 2 + 1 + sx], 9, id .. " patch under the stone")
            end
        end
    end
end)

test("worldgen: the oasis's turf is one patch under everything alive, and no square", function()
    local env = wenv()
    local turf_tiles, runs = 0, 0
    for seed = 1, 300 do
        for _, compact in ipairs({ false, true }) do
            local twiggy = seed % 2 == 0
            local layout, built = Worldgen.BuildLayout("x", "fumarole_oasis", { rng = lcg(seed * 7919 + 13), compact = compact, twiggy = twiggy, twiggytree_active = twiggy }, env.VanillaLayout(), env)
            local g, N = layout.ground, #layout.ground
            for _, it in ipairs(built.items) do
                if it.plant then
                    local r = math.floor(N / 2 + it.z / 4 - built.square.cy) + 1
                    local c = math.floor(N / 2 + it.x / 4 - built.square.cx) + 1
                    ok(g[r][c] ~= 0, "a living plant on bare vent floor")
                end
            end
            -- One patch, joined by the wood floor: everything painted is reached from the first tile.
            local total, first = 0, nil
            for r = 1, N do for c = 1, N do if g[r][c] ~= 0 then total = total + 1 first = first or { r, c } end end end
            local seen, queue, reached = {}, { first }, 0
            while #queue > 0 do
                local t = table.remove(queue)
                local key = t[1] * 100 + t[2]
                if not seen[key] and g[t[1]] ~= nil and (g[t[1]][t[2]] or 0) ~= 0 then
                    seen[key] = true reached = reached + 1
                    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do queue[#queue + 1] = { t[1] + d[1], t[2] + d[2] } end
                end
            end
            eq(reached, total, "turf in pieces")
            if not compact then
                ok(total < N * N, "the whole square painted")
                runs = runs + 1 turf_tiles = turf_tiles + total / (N * N)
            end
        end
    end
    ok(turf_tiles / runs < 0.75, "turf covers " .. turf_tiles / runs .. " of the square")
end)

test("worldgen: a stone with no room moves to another room of its task, never one with set pieces of its own", function()
    local function room(extra) local n = node("x", NODE_TYPE.Default) for k, v in pairs(extra or {}) do n.data[k] = v end return n end
    local nodes = {
        ["RockyLand:0:RockyPlains"] = room(),
        ["RockyLand:1:SlurtleCanyon"] = room(),
        ["RockyLand:2:RockyPlains"] = room({ entrance = true }),
        ["RockyLand:3:RockyPlains"] = room({ value = IMPASSABLE }),
        ["RockyLand:4:RockyPlains"] = room({ type = NODE_TYPE.Blank }),
        ["RockyLand:5:RockyPlains"] = room({ terrain_contents = { countstaticlayouts = { TentaclePillar = 1 } } }),
        ["RockyLand:6:RockyPlains"] = room({ terrain_contents_extra = { static_layouts = { "Exit" } } }),
        ["RockyLand:7:RockyPlains"] = room({ required_prefabs = { "thing" } }),
        ["RockyLand:BG_8:BGBatCaveRoom"] = room(),
    }
    local cfg = { overrides = {}, match_biome = true, nodes = { RockyLand = nodes } }
    local ids = Worldgen.OtherRooms("RockyLand:0:RockyPlains", cfg, wenv())
    table.sort(ids)
    eq(table.concat(ids, " "), "RockyLand:1:SlurtleCanyon RockyLand:BG_8:BGBatCaveRoom", "rooms")
    -- Only the bat room has space: the stone goes there, with that room's scene.
    local obj = fake_layouts(99)
    local Reserve = obj.ReserveAndPlaceLayout
    obj.ReserveAndPlaceLayout = function(node_id, ...) if node_id == "RockyLand:BG_8:BGBatCaveRoom" then Reserve(node_id, ...) end end
    Worldgen.WrapConvert(obj, cfg, wenv())
    local add = add_fn()
    obj.Convert("RockyLand:0:RockyPlains", "SaferTouchStones_lone_rocky", add)
    local out = add.args.entitiesOut
    eq(#out.resurrectionstone, 1, "stones") eq(#out.mushtree_small, 1, "tree")
    eq(out.rock_flintless or out.rock_flintless_med or out.rock_flintless_low, nil, "boulders in the bat room")
    -- No room anywhere: one vanilla stone, in the stone's own room.
    local calls
    obj, calls = fake_layouts(2)
    Worldgen.WrapConvert(obj, cfg, wenv())
    add = add_fn()
    obj.Convert("RockyLand:0:RockyPlains", "SaferTouchStones_lone_rocky", add)
    eq(calls[#calls], "vanilla:ResurrectionStone", "vanilla fallback") eq(#add.args.entitiesOut.resurrectionstone, 1, "fallback stones")
    -- Not even the vanilla stone fits in its own room: it goes to another one,
    -- with a scene and without one.
    for _, overrides in ipairs({ {}, { mushtree = "never" } }) do
        obj = fake_layouts(2)
        local Vanilla, at = obj.Convert, nil
        obj.Convert = function(node_id, ...)
            if node_id ~= "RockyLand:0:RockyPlains" then at = node_id Vanilla(node_id, ...) end
        end
        Worldgen.WrapConvert(obj, { overrides = overrides, match_biome = true, nodes = cfg.nodes }, wenv())
        add = add_fn()
        obj.Convert("RockyLand:0:RockyPlains", "SaferTouchStones_lone_rocky", add)
        eq(#(add.args.entitiesOut.resurrectionstone or {}), 1, "vanilla stone lost") ok(at ~= nil, "not moved")
    end
end)

test("worldgen: a room keeps its space for its own set pieces", function()
    local function room(extra) local n = node("x", NODE_TYPE.Default) for k, v in pairs(extra or {}) do n.data[k] = v end return n end
    local ITEM = "SaferTouchStones_lone_bats"
    local own = { [ITEM] = 1 }
    local BUSY = {
        { terrain_contents = { countstaticlayouts = { [ITEM] = 1, TentaclePillar = 1 } } },
        { terrain_contents = { countstaticlayouts = own }, terrain_contents_extra = { static_layouts = { "bat_boss_cave1" } } },
        { terrain_contents = { countstaticlayouts = own }, required_prefabs = { "thing" } },
    }
    local HOME, OTHER = "BigBatCave:8:BatCave", "BigBatCave:BG_2:BGBatCaveRoom"
    local function run(nodes)
        local obj, sizes = fake_layouts(99), {}
        local Reserve = obj.ReserveAndPlaceLayout
        obj.ReserveAndPlaceLayout = function(id, layout, ...) sizes[#sizes + 1] = id .. "/" .. #layout.ground Reserve(id, layout, ...) end
        local cfg = { overrides = {}, match_biome = true, nodes = { BigBatCave = nodes }, tally = {} }
        Worldgen.WrapConvert(obj, cfg, wenv())
        local add = add_fn()
        obj.Convert(HOME, ITEM, add)
        eq(#add.args.entitiesOut.resurrectionstone, 1, "stones") eq(#sizes, 1, "tries")
        return sizes[1], cfg.tally
    end
    for i, busy in ipairs(BUSY) do
        local at, tally = run({ [HOME] = room(busy), [OTHER] = room() })
        ok(at:find(OTHER, 1, true) == 1, "case " .. i .. " stayed: " .. at)
        eq(tally.moved, 1, "moved") eq(tally.full, 1, "full")
        -- Nowhere else to go: the compact scene, the smallest square.
        at, tally = run({ [HOME] = room(busy) })
        eq(at, HOME .. "/4", "case " .. i) eq(tally.compact, 1, "compact")
    end
    -- Its own entry doesn't count.
    local at = run({ [HOME] = room({ terrain_contents = { countstaticlayouts = own } }), [OTHER] = room() })
    ok(at:find(HOME, 1, true) == 1, "moved out of a free room")
end)

test("worldgen: the summary counts what was placed, and says when stones went missing", function()
    local line = Worldgen.Summary({ full = 2, compact = 1, moved = 1 }, { {}, {}, {}, {} })
    ok(line:find("4 Touch Stones in the Caves: 2 full scenes, 1 compact, 1 plain; 1 moved", 1, true), line)
    ok(not line:find("were placed"), line)
    ok(Worldgen.Summary({ full = 2 }, { {} }):find("2 were placed", 1, true), "missing stone")
    ok(Worldgen.Summary({}, nil):find("0 Touch Stones", 1, true), "no stones")
end)

test("worldgen: the layout keeps its orientation; the village's path takes either side", function()
    local env, left, right = wenv(), 0, 0
    for seed = 1, 60 do
        local layout, built = Worldgen.BuildLayout("x", "meadow_village", { rng = lcg(seed * 7919) }, env.VanillaLayout(), env)
        eq(layout.disable_transform, true, "transform")
        for _, it in ipairs(built.items) do
            local a, b = frame(it)
            if it.prefab == "rabbithouse" then if a > 0 then right = right + 1 else left = left + 1 end end
            ok(not (Presets.IsTall(it.prefab) and Presets.InFront(a, b)), "mirrored " .. it.prefab .. " in front")
        end
    end
    ok(left > 15 and right > 15, left .. " left, " .. right .. " right")
end)

test("presets: the red shrine has air: plants off the trunks, trees and rocks apart", function()
    local A = Presets.AIRY
    local function tree(p) return p:find("^mushtree") ~= nil end
    for _, room in ipairs({ "BGRedMush", "RedSpiderForest", "StalagmiteForest", "FungusNoiseMeadow" }) do
        local trees = 0
        for seed = 1, 300 do
            local items = Presets.Build("shrine_red", { rng = lcg(seed * 23 + 7), room = room }).items
            for i, p in ipairs(items) do
                if tree(p.prefab) then trees = trees + 1 end
                for j = i + 1, #items do
                    local q = items[j]
                    local d, want = dist(p, q), 0
                    if tree(p.prefab) and tree(q.prefab) then want = A.tree
                    elseif p.lit and q.lit then want = A.lit
                    elseif (tree(p.prefab) and q.lit) or (tree(q.prefab) and p.lit) then want = A.trunk
                    elseif (tree(p.prefab) and q.plant) or (tree(q.prefab) and p.plant) then want = A.other end
                    ok(d >= want - EPS, room .. " " .. p.prefab .. " and " .. q.prefab .. " " .. d .. " apart, seed " .. seed)
                end
            end
        end
        if room == "BGRedMush" then ok(trees / 300 >= 5, "thick red room only has " .. trees / 300 .. " trees") end
    end
end)

test("presets: a thick room's scene is thicker", function()
    local function mean(id, room, match)
        local n = 0
        for seed = 1, 100 do
            for _, it in ipairs(check_build(id, { rng = lcg(seed * 7919 + 5), room = room }, id .. " in " .. room .. " #" .. seed).items) do
                if it.decor and it.prefab:find(match) then n = n + 1 end
            end
        end
        return n / 100
    end
    ok(mean("shrine_blue", "BlueMushForest", "^mushtree_tall") >= 4, "blue forest trees")
    ok(mean("shrine_blue", "BlueMushMeadow", "^mushtree_tall") <= 2, "blue meadow trees")
    eq(mean("shrine_blue", "BlueMushForest", "^houndbone"), 0, "bones in the blue forest")
    ok(mean("shrine_blue", "DropperDesolation", "^houndbone") >= 1, "bones among the droppers")
    ok(mean("shrine_red", "RedMushForest", "^mushtree_medium") >= 2, "red forest trees")
    ok(mean("shrine_green", "GreenMushForest", "^mushtree_small") >= 2.5, "green forest trees")
    ok(mean("lone_spill", "SpillagmiteForest", "^stalagmite") >= 3.5, "stalagmite forest")
    ok(mean("meadow_forest", "SinkholeForest", "^evergreen") >= 4, "sinkhole forest")
    for _, def in pairs(Presets.ALL) do
        for room in pairs(def.rooms or {}) do
            local listed = false
            for _, id in ipairs(require("safertouchstones/biomes").ROOMS[room] or {}) do listed = listed or id == def.id end
            ok(listed, def.id .. " has a list for " .. room .. ", which never gets it")
        end
    end
end)

test("clear: a stone is swept once in its life", function()
    local function stone(saved)
        local task
        local inst = {
            OnSave = function(_, data) data.touchstoneid = 7 end,
            OnLoad = function(self, data) self.id = data.touchstoneid end,
            DoTaskInTime = function(_, _, fn) task = fn end,
        }
        local runs = 0
        Clear.Once(inst, function() runs = runs + 1 end)
        if saved then inst:OnLoad(saved) end
        task()
        local data = {}
        inst:OnSave(data)
        return runs, data, inst
    end
    local runs, data = stone()
    eq(runs, 1, "first load") eq(data.touchstoneid, 7, "the stone's own save")
    local again, data2, inst = stone(data)
    eq(again, 0, "second load") eq(inst.id, 7, "the stone's own load")
    eq((stone(data2)), 0, "third load")
    eq((stone({ touchstoneid = 7 })), 1, "a world from before the mod")
end)

test("clear: a tentacle doesn't stand in its own way", function()
    local pos = { 11.5, 0 }
    local ent = { Transform = { GetWorldPosition = function() return pos[1], 0, pos[2] end, SetPosition = function(_, x, _, z) pos = { x, z } end } }
    Clear.Run(0, 0, { ent }, function(x, z, who)
        return who == ent or (x - 11.5) ^ 2 + z ^ 2 >= 2.5 ^ 2
    end)
    ok(math.abs(pos[1] - 13) < EPS and math.abs(pos[2]) < EPS, "moved to " .. pos[1] .. ", " .. pos[2])
end)

test("worldgen: twiggy worlds get loose twigs scaled by the sapling setting", function()
    local env = wenv()
    env.IsPrefabInactive = function(prefab) return prefab == "sapling" end
    local opts = Worldgen.PlaceOpts({ overrides = { sapling = "uncommon" } }, env, true)
    ok(opts.twiggy and opts.twiggytree_active, "twiggy flags")
    eq(opts.sapling_mult, 0.75, "uncommon")
    local by = {}
    for _, it in ipairs(Presets.Build("shrine_blue", opts).items) do by[it.prefab] = (by[it.prefab] or 0) + 1 end
    eq(by.twigs, 3, "4 twigs (compact) at 0.75")
    eq(by.sapling, nil, "saplings")
end)

print(string.format("%d tests, %d failed", count, failures))
os.exit(failures == 0 and 0 or 1)
