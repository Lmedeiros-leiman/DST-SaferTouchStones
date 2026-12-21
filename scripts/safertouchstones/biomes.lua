-- Which preset a Caves Touch Stone gets. The room it landed in decides: one
-- task (biome) mixes rooms that grow different things, and the scene should
-- hold what grows right outside it. The task is the fallback for a room the
-- mod doesn't know.

local Biomes = {}

-- kind: what light the preset relies on. Mushroom trees and bulbs (kept lit by
-- a mushroom tree) are lit at cave night and weigh 2; shafts weigh 1.
Biomes.KIND = {
    meadow = "shaft", meadow_forest = "shaft", meadow_swamp = "shaft", meadow_reeds = "shaft",
    meadow_village = "shaft", clearing = "shaft", fumarole_oasis = "shaft",
    shrine_blue = "trees", shrine_red = "trees", shrine_green = "trees",
    lone = "trees", lone_rocky = "trees", lone_bats = "trees", lone_bats_ferny = "trees", lone_spill = "trees",
    mud_ferns = "trees", mud_spires = "trees",
    bulb_bed = "bulbs",
}

local MIXED_FUNGUS = { "shrine_blue", "shrine_red", "shrine_green" }

-- Rooms (map/rooms/cave/*.lua), by what they grow.
Biomes.ROOMS = {}
-- Rocky, bat-cave and stalagmite rooms: bats roost in light shafts, so a
-- stone here never gets one.
Biomes.NO_SHAFT_ROOMS = {}
local function rooms(list, names, no_shaft)
    for _, name in ipairs(names) do
        Biomes.ROOMS[name] = list
        if no_shaft then Biomes.NO_SHAFT_ROOMS[name] = true end
    end
end
-- Boulders, no plants.
rooms({ "lone_rocky" }, { "BatsAndRocky", "BatsAndSlurtles", "RockyHatchingGrounds", "RockyPlains", "SlurtleCanyon", "BGRockyCaveRoom" }, true)
-- Tall stalagmites and guano; ferns in one room.
rooms({ "lone_bats" }, { "BatCave", "BattyCave", "BGBatCaveRoom" }, true)
rooms({ "lone_bats_ferny" }, { "FernyBatCave" }, true)
-- Short stalagmites. SpidersAndBats is also one of SpiderLand's rooms.
rooms({ "lone_spill" }, { "SpidersAndBats", "SpillagmiteForest", "DropperCanyon", "StalagmitesAndLights", "ThuleciteDebris", "BGSpillagmiteRoom" }, true)
-- Mud: Light Flower fields, fern gullies, stalagmite plains.
rooms({ "bulb_bed" }, { "LightPlantField", "WormPlantField" })
rooms({ "mud_ferns" }, { "FernGully", "MudWithRabbit" })
rooms({ "mud_spires" }, { "SlurtlePlains", "BGMud" })
-- Mushroom forests: the shrine of the room's own colour.
rooms({ "shrine_blue" }, { "BGBlueMush", "BlueMushForest", "BlueMushMeadow", "BlueSpiderForest", "DropperDesolation" })
rooms({ "shrine_red" }, { "BGRedMush", "RedMushForest", "RedMushPillars", "RedSpiderForest", "StalagmiteForest", "SpillagmiteMeadow" })
rooms({ "shrine_green" }, { "BGGreenMush", "GreenMushForest", "GreenMushMeadow", "GreenMushNoise", "GreenMushPonds" })
-- These two green rooms grow grass, saplings, evergreens and sinkhole lights too.
rooms({ "shrine_green", "meadow" }, { "GreenMushSinkhole", "GreenMushRabbits" })
rooms(MIXED_FUNGUS, { "FungusNoiseForest", "FungusNoiseMeadow" })
-- Sinkholes: grass, saplings, ferns, evergreens, light shafts.
rooms({ "meadow" }, { "BGSinkhole", "SparseSinkholes", "SinkholeCopses", "SinkholeOasis", "SpiderIncursion" })
rooms({ "meadow_forest" }, { "SinkholeForest" })
rooms({ "clearing" }, { "GrasslandSinkhole" })
-- Marsh.
rooms({ "meadow_swamp" }, { "SinkholeSwamp", "BGSinkholeSwamp", "BGSinkholeSwampRoom", "TentacleMud", "TentaclesAndTrees", "DarkSwamp" })
rooms({ "meadow_reeds" }, { "SpiderSinkholeMarsh" })
-- Rooms whose own contents include rabbit hutches (map/rooms/cave/rabbits.lua).
rooms({ "meadow_village", "meadow" }, { "RabbitArea", "RabbitTown", "RabbitCity", "RabbitSinkhole" })

-- The village adds a hutch, so on top of the room it needs a rabbit town:
-- RabbitSpiderWar has a hutch room too, and gets no extra fighter.
Biomes.VILLAGE_TASKS = { RabbitTown = true, RabbitCity = true }

-- Tasks: what a stone gets in a room that isn't listed above.
local MUD = { "mud_ferns", "mud_spires" }
local SINKHOLE = { "meadow" }
local SWAMP = { "meadow_swamp" }
Biomes.TASKS = {
    MudWorld = MUD, MudCave = MUD, MudLights = MUD, MudPit = MUD,
    RedForest = { "shrine_red" },
    GreenForest = { "shrine_green" },
    BlueForest = { "shrine_blue" },
    FungalNoiseForest = MIXED_FUNGUS, FungalNoiseMeadow = MIXED_FUNGUS,
    UndergroundForest = SINKHOLE, PleasantSinkhole = SINKHOLE,
    SpiderLand = { "lone" }, -- sinkhole, marsh and bat rooms: nothing to go by
    SwampySinkhole = SWAMP, CaveSwamp = SWAMP,
    RabbitTown = SINKHOLE, RabbitCity = SINKHOLE, RabbitSpiderWar = SINKHOLE,
    SpillagmiteCaverns = { "lone_spill" },
    RockyLand = { "lone_rocky" }, BigBatCave = { "lone_bats" }, BatCloister = { "lone_bats" },
    CentipedeCaveTask = { "fumarole_oasis" },
}
Biomes.NO_SHAFT = {
    SpillagmiteCaverns = true, RockyLand = true, BigBatCave = true, BatCloister = true,
}
-- Nothing known about the place: the smallest scene. The first one the world's
-- settings allow, in this order.
Biomes.FALLBACK = { "lone", "clearing" }

-- With biome matching off: one of each kind of scene, wherever the stone is.
Biomes.ANY = {
    "meadow", "meadow_forest", "meadow_swamp",
    "shrine_blue", "shrine_red", "shrine_green", "bulb_bed",
}

local LOW = { never = true, rare = true, uncommon = true }

-- World settings win: a preset whose light the world turned down is out.
function Biomes.Allowed(id, overrides)
    overrides = overrides or {}
    local kind = Biomes.KIND[id]
    if id == "meadow_village" and overrides.bunnymen == "never" then
        return false -- the world has no rabbit hutches
    end
    if kind == "shaft" then
        return overrides.cavelight ~= "never"
    end
    if LOW[overrides.mushtree] then
        return false
    end
    if kind == "bulbs" then
        return not LOW[overrides.flower_cave]
    end
    return true
end

function Biomes.Weight(id)
    return Biomes.KIND[id] == "shaft" and 1 or 2
end

local function filter(list, overrides, no_shaft)
    local out = {}
    for _, id in ipairs(list) do
        if Biomes.Allowed(id, overrides) and not (no_shaft and Biomes.KIND[id] == "shaft") then
            out[#out + 1] = id
        end
    end
    return out
end

local function weighted(list, rng)
    local total = 0
    for _, id in ipairs(list) do total = total + Biomes.Weight(id) end
    local r = rng() * total
    for _, id in ipairs(list) do
        r = r - Biomes.Weight(id)
        if r < 0 then return id end
    end
    return list[#list]
end

-- The candidate list for a task, after world settings and fallbacks. Empty
-- means the vanilla stone.
function Biomes.Candidates(task_id, overrides, match_biome)
    local list
    if match_biome then
        list = filter(Biomes.TASKS[task_id] or {}, overrides)
    else
        list = filter(Biomes.ANY, overrides)
    end
    if #list == 0 then
        list = { filter(Biomes.FALLBACK, overrides, match_biome and Biomes.NO_SHAFT[task_id])[1] }
    end
    return list
end

-- A preset id for a task, or nil for the vanilla stone.
function Biomes.Choose(task_id, overrides, rng, match_biome)
    local list = Biomes.Candidates(task_id, overrides, match_biome)
    if #list == 0 then
        return nil
    end
    return weighted(list, rng)
end

-- The scene for a stone placed in `room` of `task_id`. `chosen` is what Choose
-- gave the task, and stands for a room that isn't listed. nil means the
-- vanilla stone.
function Biomes.Scene(task_id, room, chosen, overrides, rng)
    local own = Biomes.ROOMS[room]
    if own == nil then
        return chosen
    end
    local list = {}
    for _, id in ipairs(filter(own, overrides)) do
        if id ~= "meadow_village" or Biomes.VILLAGE_TASKS[task_id] then list[#list + 1] = id end
    end
    if #list > 0 then
        return weighted(list, rng)
    end
    -- The world's settings turned the room's own scenes off. The task's
    -- choice stands, but never as a shaft among bats.
    if Biomes.NO_SHAFT_ROOMS[room] and Biomes.KIND[chosen] == "shaft" then
        return nil
    end
    return chosen
end

return Biomes
