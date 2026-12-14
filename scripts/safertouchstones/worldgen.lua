-- Feature 2 hooks into world generation. Everything the game provides comes in
-- through `env`, so tests can drive the same code with stubs:
--   env.NODE_TYPE, env.LAYOUT_STATIC, env.IsImpassableTile(tile),
--   env.IsPrefabInactive(prefab), env.Tile(name), env.rng, env.print

local Presets = require("safertouchstones/presets")
local Biomes = require("safertouchstones/biomes")

local Worldgen = {}

Worldgen.PREFIX = "SaferTouchStones_"
Worldgen.FUMAROLE = "CentipedeCaveTask"
Worldgen.VANILLA = "ResurrectionStone"
-- Rooms whose own contents include rabbit hutches (map/rooms/cave/rabbits.lua).
-- The rabbit tasks also hold pit and background rooms that have none.
Worldgen.HUTCH_ROOMS = { RabbitArea = true, RabbitTown = true, RabbitCity = true, RabbitSinkhole = true }
Worldgen.FUMAROLE_ROOMS = { VentsRoom = true, RockTreeRoom = true, VentsRoom_exit = true }

-- World setting multipliers below default (forest_map.lua MULTIPLY).
local LOW_MULT = { never = 0, rare = 0.5, uncommon = 0.75 }

function Worldgen.PresetFromName(name)
    if type(name) ~= "string" or name:sub(1, #Worldgen.PREFIX) ~= Worldgen.PREFIX then
        return nil
    end
    local id = name:sub(#Worldgen.PREFIX + 1)
    return Presets.ALL[id] ~= nil and id or nil
end

-- Only the oasis gets the mod's node choice; any other stone in the fumarole
-- (biome matching off, or the oasis's light turned off) keeps vanilla's.
local function is_oasis(name)
    return Worldgen.PresetFromName(name) == "fumarole_oasis"
end

-------------------------------------------------------------------------------
-- Layout

Worldgen.MARGIN = 0.25 -- tiles kept between an item and the edge of the reserved square

-- A shift c in [lo, hi] with c - f a whole number, nearest the middle; nil if none.
local function shift(lo, hi, f)
    if lo > hi then return nil end
    local c = math.floor((lo + hi) / 2 - f + 0.5) + f
    if c < lo then c = c + 1 elseif c > hi then c = c - 1 end
    if c < lo - 1e-9 or c > hi + 1e-9 then return nil end
    return c
end

Worldgen.RIM = 2.5 -- world units of rim turf around the core turf

-- The index of a tile in the vanilla layout's ground_types, by tile name.
local function turf_index(vanilla, env, name)
    local tile = name ~= nil and env.Tile ~= nil and env.Tile(name) or nil
    if tile == nil then return nil end
    for i, t in ipairs(vanilla.ground_types) do
        if t == tile then return i end
    end
    return nil
end

-- One layout table for ReserveAndPlaceLayout. `vanilla` is the vanilla
-- ResurrectionStone layout: its 2x2 ground patch goes under the stone, and the
-- ground matrix covers the whole preset so the reservation does too. The
-- preset's turf is painted inside that same square: a blob from the stone to
-- the light with a ragged edge, and every tile a lit plant or a light stands on.
--
-- An item at layout x lands on ground column N/2 + 0.5 + x. The stone keeps a
-- tile corner (as in vanilla, N = 2) when N/2 + its x is a whole number, so for
-- odd N the stone sits on a half tile of the layout. The smallest N wins.
function Worldgen.BuildLayout(name, id, opts, vanilla, env)
    local built = Presets.Build(id, opts)

    local minx, maxx, miny, maxy = math.huge, -math.huge, math.huge, -math.huge
    for _, it in ipairs(built.items) do
        it.tx, it.ty = it.x / 4, it.z / 4 -- TILE_SCALE
        minx, maxx = math.min(minx, it.tx), math.max(maxx, it.tx)
        miny, maxy = math.min(miny, it.ty), math.max(maxy, it.ty)
    end

    local N, cx, cy = 2, nil, nil
    while true do
        local half, f = N / 2 - Worldgen.MARGIN, (N / 2) % 1
        cx = shift(maxx - half, minx + half, f)
        cy = shift(maxy - half, miny + half, f)
        if cx ~= nil and cy ~= nil then break end
        N = N + 1
    end

    local layout = {}
    for _, it in ipairs(built.items) do
        layout[it.prefab] = layout[it.prefab] or {}
        table.insert(layout[it.prefab], { x = it.tx - cx, y = it.ty - cy })
    end

    local ground = {}
    for r = 1, N do
        ground[r] = {}
        for c = 1, N do ground[r][c] = 0 end
    end

    local core = turf_index(vanilla, env, built.turf and built.turf[1])
    local rim = turf_index(vanilla, env, built.turf and built.turf[2])
    if core ~= nil then
        local rng = opts.rng or env.rng
        for r = 1, N do
            for c = 1, N do
                -- The tile's centre, in world units from the stone, with a
                -- little noise so the blob's edge isn't a ruled line.
                local x, z = (c - N / 2 - 0.5 + cx) * 4, (r - N / 2 - 0.5 + cy) * 4
                local d = built.Cover(x, z) + (rng() * 2 - 1)
                if d <= 0 then
                    ground[r][c] = core
                elseif rim ~= nil and d <= Worldgen.RIM then
                    ground[r][c] = rim
                end
            end
        end
        for _, it in ipairs(built.items) do
            if it.lit or it.anchor then
                ground[math.floor(N / 2 + 1 + it.ty - cy)][math.floor(N / 2 + 1 + it.tx - cx)] = core
            end
        end
    end

    -- The stone sits at -cx: its 2x2 patch spans columns N/2 - cx and N/2 + 1 - cx.
    local vg = vanilla.ground
    for r = 1, #vg do
        for c = 1, #vg[r] do
            ground[N / 2 - cy + r - 1][N / 2 - cx + c - 1] = vg[r][c]
        end
    end

    return {
        name = name,
        type = env.LAYOUT_STATIC,
        scale = 1,
        layout = layout,
        ground_types = vanilla.ground_types,
        ground = ground,
    }, built
end

-------------------------------------------------------------------------------
-- Level:ChooseSetPieces: each Caves stone becomes a preset for its task.

function Worldgen.Rename(level, cfg, env)
    if level.location ~= "cave" then
        return
    end
    cfg.overrides = level.overrides or {}
    for _, task in ipairs(level.chosen_tasks or {}) do
        for _, piece in ipairs(task.set_pieces or {}) do
            if piece.name == Worldgen.VANILLA then
                local id = Biomes.Choose(task.id, cfg.overrides, env.rng, cfg.match_biome)
                if id ~= nil then
                    piece.name = Worldgen.PREFIX .. id
                end
            end
        end
    end
end

function Worldgen.WrapLevel(Level, cfg, env)
    local ChooseSetPieces = Level.ChooseSetPieces
    Level.ChooseSetPieces = function(self, ...)
        ChooseSetPieces(self, ...)
        Worldgen.Rename(self, cfg, env)
    end
end

-------------------------------------------------------------------------------
-- Story:InsertAdditionalSetPieces: the fumarole stone's node.

local function candidates(task, env, tier)
    local out = {}
    for id, node in pairs(task.nodes or {}) do
        local data = node.data or {}
        if not data.entrance and not env.IsImpassableTile(data.value) and tier(data) then
            out[#out + 1] = id
        end
    end
    table.sort(out, function(a, b) return tostring(a) < tostring(b) end)
    return out
end

local TIERS = {
    function(data, env) return data.type == env.NODE_TYPE.Background and data.name == "background" end,
    function(data) return Worldgen.FUMAROLE_ROOMS[data.name] == true end,
    function() return true end,
}

function Worldgen.PickFumaroleNode(task, env)
    for _, tier in ipairs(TIERS) do
        local ids = candidates(task, env, function(data) return tier(data, env) end)
        if #ids > 0 then
            return task.nodes[ids[math.floor(env.rng() * #ids) + 1]]
        end
    end
    return nil
end

function Worldgen.WrapStory(Story, env)
    local Insert = Story.InsertAdditionalSetPieces
    Story.InsertAdditionalSetPieces = function(self, task_nodes)
        local tasks = task_nodes or self.rootNode:GetChildren()
        local held = {}
        for _, task in pairs(tasks) do
            if task.id == Worldgen.FUMAROLE and task.set_pieces ~= nil then
                local rest, ours = {}, {}
                for _, piece in ipairs(task.set_pieces) do
                    table.insert(is_oasis(piece.name) and ours or rest, piece)
                end
                if #ours > 0 then
                    -- Never edit the shared list: a failed generation retries from it.
                    held[#held + 1] = { task = task, original = task.set_pieces, ours = ours }
                    task.set_pieces = rest
                end
            end
        end

        local ok, err = pcall(Insert, self, task_nodes)
        for _, h in ipairs(held) do h.task.set_pieces = h.original end
        if not ok then error(err, 0) end

        for _, h in ipairs(held) do
            for _, piece in ipairs(h.ours) do
                local node = Worldgen.PickFumaroleNode(h.task, env)
                if node == nil then
                    env.print("Warning! Couldn't find a spot in " .. h.task.id .. " for " .. piece.name)
                else
                    local contents = node.data.terrain_contents
                    contents.countstaticlayouts = contents.countstaticlayouts or {}
                    contents.countstaticlayouts[piece.name] = 1
                end
            end
        end
    end
end

-------------------------------------------------------------------------------
-- obj_layout.Convert: build the preset, fall back so a stone is never lost.

function Worldgen.PlaceOpts(cfg, env, compact)
    local overrides = cfg.overrides or {}
    return {
        rng = env.rng,
        compact = compact,
        twiggy = env.IsPrefabInactive("sapling"),
        twiggytree_active = not env.IsPrefabInactive("twiggytree"),
        sapling_mult = LOW_MULT[overrides.sapling] or 1,
    }
end

-- env.VanillaLayout() returns the vanilla ResurrectionStone layout. It is asked
-- for only here, at placement time: map/layouts must not load before the
-- world's prefab swaps are chosen, or vanilla layouts would skip that filter.
function Worldgen.WrapConvert(obj_layout, cfg, env)
    local Convert = obj_layout.Convert
    obj_layout.Convert = function(node_id, item, addEntity)
        local id = Worldgen.PresetFromName(item)
        if id == nil then
            return Convert(node_id, item, addEntity)
        end
        -- Node ids end in the room's name ("RabbitTown:2:RabbitArea"). The
        -- village's hutch goes only into a room that has hutches of its own.
        if id == "meadow_village" and not Worldgen.HUTCH_ROOMS[tostring(node_id):match("([^:]*)$")] then
            id = "meadow"
            item = Worldgen.PREFIX .. id
        end
        local out = addEntity.args.entitiesOut
        local function stones() return out.resurrectionstone ~= nil and #out.resurrectionstone or 0 end
        local function try(layout)
            local before = stones()
            local prefabs = obj_layout.ConvertLayoutToEntitylist(layout)
            obj_layout.ReserveAndPlaceLayout(node_id, layout, prefabs, addEntity)
            return stones() > before
        end
        local function build(compact)
            local ok, layout = pcall(Worldgen.BuildLayout, item, id, Worldgen.PlaceOpts(cfg, env, compact), env.VanillaLayout(), env)
            if not ok then
                env.print("SaferTouchStones: " .. tostring(layout))
                return nil
            end
            return layout
        end

        local full = build(false)
        if full ~= nil and try(full) then
            return
        end
        -- The compact version is only worth a try where it needs a smaller
        -- square: take the smallest of a few rolls.
        local compact
        for _ = 1, 5 do
            local layout = build(true)
            if layout ~= nil and (compact == nil or #layout.ground < #compact.ground) then compact = layout end
        end
        if compact ~= nil and (full == nil or #compact.ground < #full.ground) and try(compact) then
            return
        end
        env.print("SaferTouchStones: " .. item .. " didn't fit in node " .. tostring(node_id) .. ", placing the vanilla stone")
        return Convert(node_id, Worldgen.VANILLA, addEntity)
    end
end

return Worldgen
