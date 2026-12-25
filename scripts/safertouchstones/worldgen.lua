-- Feature 2 hooks into world generation. Everything the game provides comes in
-- through `env`, so tests can drive the same code with stubs:
--   env.NODE_TYPE, env.LAYOUT_STATIC, env.TILES, env.IsImpassableTile(tile),
--   env.IsPrefabInactive(prefab), env.rng, env.print

local Presets = require("safertouchstones/presets")
local Biomes = require("safertouchstones/biomes")

local Worldgen = {}

Worldgen.PREFIX = "SaferTouchStones_"
Worldgen.FUMAROLE = "CentipedeCaveTask"
Worldgen.VANILLA = "ResurrectionStone"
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

-- Turf where something lives: the tiles along the sides of the wood floor,
-- every tile a living plant stands on, and the tiles between those and the
-- stone, so it is one patch around the wood floor. Its outline follows the plants, never a square.
-- `v` is the turf's index in the ground types; (row, col) is the wood floor's
-- first tile.
function Worldgen.PaintTurf(ground, items, square, row, col, v)
    local N = #ground
    local function paint(r, c)
        if r >= 1 and r <= N and c >= 1 and c <= N and ground[r][c] == 0 then ground[r][c] = v end
    end
    for i = 0, 1 do
        paint(row - 1, col + i) paint(row + 2, col + i)
        paint(row + i, col - 1) paint(row + i, col + 2)
    end
    -- Tiles from the wood floor along one axis; 0 on it.
    local function away(i, first) return i < first and i - first or math.max(0, i - first - 1) end
    for _, it in ipairs(items) do
        if it.plant or it.prefab == "twiggytree" then
            local r = math.floor(N / 2 + it.z / Presets.TILE - square.cy) + 1
            local c = math.floor(N / 2 + it.x / Presets.TILE - square.cx) + 1
            while true do
                paint(r, c)
                local dr, dc = away(r, row), away(c, col)
                if math.abs(dr) + math.abs(dc) <= 1 then break end
                if math.abs(dr) >= math.abs(dc) then r = r - (dr > 0 and 1 or -1) else c = c - (dc > 0 and 1 or -1) end
            end
        end
    end
end

-- One layout table for ReserveAndPlaceLayout. `vanilla` is the vanilla
-- ResurrectionStone layout: its 2x2 ground patch goes under the stone, and the
-- ground matrix covers the whole preset so the reservation does too. Nothing
-- else is painted, the oasis's turf aside: the rest of the square keeps the
-- biome's own floor.
--
-- An item at layout x lands on ground column N/2 + 0.5 + x. The square is the
-- one the scene's needed items fix (Presets.Square): the dressing was placed
-- inside it, so it is also the smallest that holds everything.
function Worldgen.BuildLayout(name, id, opts, vanilla, env)
    local built = Presets.Build(id, opts)
    -- The game would turn and flip the layout at random; the presets do their
    -- own rolls and keep tall trees out of the default camera's view of the
    -- stone. Only the village's path has a fixed side: half of them swap it.
    if Presets.ALL[id].path ~= nil and opts.rng() < 0.5 then Presets.Mirror(built) end
    local N, cx, cy = built.square.N, built.square.cx, built.square.cy

    local layout = {}
    for _, it in ipairs(built.items) do
        layout[it.prefab] = layout[it.prefab] or {}
        table.insert(layout[it.prefab], { x = it.x / Presets.TILE - cx, y = it.z / Presets.TILE - cy })
    end

    local ground = {}
    for r = 1, N do
        ground[r] = {}
        for c = 1, N do ground[r][c] = 0 end
    end

    -- The stone sits at -cx: its 2x2 patch spans columns N/2 - cx and N/2 + 1 - cx.
    local vg = vanilla.ground
    for r = 1, #vg do
        for c = 1, #vg[r] do
            ground[N / 2 - cy + r - 1][N / 2 - cx + c - 1] = vg[r][c]
        end
    end

    local ground_types = vanilla.ground_types
    local turf = Presets.ALL[id].turf
    if turf ~= nil then
        ground_types = {}
        for i, tile in ipairs(vanilla.ground_types) do ground_types[i] = tile end
        ground_types[#ground_types + 1] = env.TILES[turf]
        Worldgen.PaintTurf(ground, built.items, built.square, N / 2 - cy, N / 2 - cx, #ground_types)
    end

    return {
        name = name,
        type = env.LAYOUT_STATIC,
        scale = 1,
        disable_transform = true,
        layout = layout,
        ground_types = ground_types,
        ground = ground,
    }, built
end

-------------------------------------------------------------------------------
-- Level:ChooseSetPieces: each Caves stone becomes a preset for its task. The
-- task is all that is known here; the room refines it at placement.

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

-- Also keeps each task's nodes for WrapConvert's search for another room.
function Worldgen.WrapStory(Story, cfg, env)
    local Insert = Story.InsertAdditionalSetPieces
    Story.InsertAdditionalSetPieces = function(self, task_nodes)
        local tasks = task_nodes or self.rootNode:GetChildren()
        local held = {}
        cfg.nodes = cfg.nodes or {}
        for _, task in pairs(tasks) do
            cfg.nodes[task.id] = task.nodes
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

function Worldgen.PlaceOpts(cfg, env, compact, room)
    local overrides = cfg.overrides or {}
    return {
        rng = env.rng,
        compact = compact,
        room = room,
        twiggy = env.IsPrefabInactive("sapling"),
        twiggytree_active = not env.IsPrefabInactive("twiggytree"),
        sapling_mult = LOW_MULT[overrides.sapling] or 1,
    }
end

-- Whether a room has set pieces or required things of its own, which the
-- stone's square could crowd out. `own` is the stone's own entry.
function Worldgen.Occupied(node, own)
    local data = node ~= nil and node.data or {}
    local contents, extra = data.terrain_contents or {}, data.terrain_contents_extra or {}
    for name in pairs(contents.countstaticlayouts or {}) do
        if name ~= own then return true end
    end
    return next(extra.static_layouts or {}) ~= nil or next(data.required_prefabs or {}) ~= nil
end

local function task_nodes(node_id, cfg)
    return (cfg.nodes or {})[tostring(node_id):match("^([^:]*)")] or {}
end

-- The other rooms of a node's task a stone may move to, in random order: no
-- entrance, no wall, and no occupied room.
function Worldgen.OtherRooms(node_id, cfg, env)
    local ids = {}
    for id, node in pairs(task_nodes(node_id, cfg)) do
        local data = node.data or {}
        if id ~= node_id and not data.entrance and data.type ~= env.NODE_TYPE.Blank
            and not env.IsImpassableTile(data.value) and data.terrain_contents ~= nil
            and not Worldgen.Occupied(node) then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids)
    for i = #ids, 2, -1 do
        local j = math.floor(env.rng() * i) + 1
        ids[i], ids[j] = ids[j], ids[i]
    end
    return ids
end

-- One line for the server log when the Caves are done. `stones` are the
-- generated world's.
function Worldgen.Summary(tally, stones)
    local n = stones ~= nil and #stones or 0
    local full, compact = tally.full or 0, tally.compact or 0
    local placed = full + compact + (tally.vanilla or 0)
    local line = string.format("SaferTouchStones: %d Touch Stones in the Caves: %d full scenes, %d compact, %d plain; %d moved to another room",
        n, full, compact, math.max(0, n - full - compact), tally.moved or 0)
    if n < placed then
        line = line .. string.format(". %d were placed: another mod or the terrain removed some", placed)
    end
    return line
end

-- env.VanillaLayout() returns the vanilla ResurrectionStone layout. It is asked
-- for only here, at placement time: map/layouts must not load before the
-- world's prefab swaps are chosen, or vanilla layouts would skip that filter.
function Worldgen.WrapConvert(obj_layout, cfg, env)
    local Convert = obj_layout.Convert
    obj_layout.Convert = function(node_id, item, addEntity)
        local chosen = Worldgen.PresetFromName(item)
        if chosen == nil then
            return Convert(node_id, item, addEntity)
        end
        local out = addEntity.args.entitiesOut
        local tally = cfg.tally or {}
        local function count(what) tally[what] = (tally[what] or 0) + 1 end
        local function stones() return out.resurrectionstone ~= nil and #out.resurrectionstone or 0 end

        -- Node ids are "task:number:room" ("RabbitTown:2:RabbitArea"). The room
        -- is known only now, and it decides the scene: a task mixes rooms that
        -- grow different things.
        local function scene(node)
            if not cfg.match_biome then return chosen end
            node = tostring(node)
            return Biomes.Scene(node:match("^([^:]*)"), node:match("([^:]*)$"), chosen, cfg.overrides, env.rng)
        end
        -- The scene `id` in one room, full or else compact; true if it fit.
        local function place(node, id, compact_only)
            local room = cfg.match_biome and tostring(node):match("([^:]*)$") or nil
            local name = Worldgen.PREFIX .. id
            local function try(layout)
                local before = stones()
                local prefabs = obj_layout.ConvertLayoutToEntitylist(layout)
                obj_layout.ReserveAndPlaceLayout(node, layout, prefabs, addEntity)
                return stones() > before
            end
            local function build(compact)
                local ok, layout = pcall(Worldgen.BuildLayout, name, id, Worldgen.PlaceOpts(cfg, env, compact, room), env.VanillaLayout(), env)
                if not ok then
                    env.print("SaferTouchStones: " .. tostring(layout))
                    return nil
                end
                return layout
            end

            local full = not compact_only and build(false) or nil
            if full ~= nil and try(full) then
                count("full")
                env.print("SaferTouchStones: " .. id .. " for node " .. tostring(node))
                return true
            end
            -- The compact version is only worth a try where it needs a smaller
            -- square.
            local compact = build(true)
            if compact ~= nil and (full == nil or #compact.ground < #full.ground) and try(compact) then
                count("compact")
                env.print("SaferTouchStones: " .. id .. " (compact) for node " .. tostring(node))
                return true
            end
            return false
        end

        -- The vanilla stone, here or in the first other room that has space for
        -- its 2x2 tiles: vanilla drops a set piece that doesn't fit.
        local function vanilla()
            local before = stones()
            Convert(node_id, Worldgen.VANILLA, addEntity)
            if stones() > before then return count("vanilla") end
            for _, other in ipairs(Worldgen.OtherRooms(node_id, cfg, env)) do
                Convert(other, Worldgen.VANILLA, addEntity)
                if stones() > before then count("vanilla") return count("moved") end
            end
            env.print("SaferTouchStones: no room for a Touch Stone anywhere around node " .. tostring(node_id))
        end

        local id = scene(node_id)
        if id == nil then
            env.print("SaferTouchStones: no scene for node " .. tostring(node_id) .. " with this world's settings, placing the vanilla stone")
            return vanilla()
        end
        -- A room with set pieces of its own keeps its space for them: vanilla
        -- drops a piece that doesn't fit, and starts the world over when the
        -- piece was a required one (the bat boss's cave).
        local occupied = Worldgen.Occupied(task_nodes(node_id, cfg)[node_id], item)
        if not occupied and place(node_id, id) then return end
        -- Another room of the same task, with that room's scene.
        for _, other in ipairs(Worldgen.OtherRooms(node_id, cfg, env)) do
            local other_id = scene(other)
            if other_id ~= nil and place(other, other_id) then
                env.print("SaferTouchStones: moved there, " .. (occupied and "a set piece needs the space" or "no room") .. " in " .. tostring(node_id))
                return count("moved")
            end
        end
        if occupied and place(node_id, id, true) then return end
        env.print("SaferTouchStones: " .. id .. " didn't fit in node " .. tostring(node_id) .. " or another room, placing the vanilla stone")
        return vanilla()
    end
end

return Worldgen
