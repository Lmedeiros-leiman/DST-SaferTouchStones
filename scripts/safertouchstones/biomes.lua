-- Which preset a Caves Touch Stone gets, from the task (biome) it landed in.

local Biomes = {}

-- kind: what light the preset relies on. Mushroom trees and bulbs (kept lit by
-- a mushroom tree) are lit at cave night and weigh 2; shafts weigh 1.
Biomes.KIND = {
    meadow = "shaft", meadow_forest = "shaft", meadow_swamp = "shaft", fumarole_oasis = "shaft",
    meadow_village = "shaft",
    shrine_blue = "trees", shrine_blue_glade = "trees",
    shrine_red = "trees", shrine_red_glade = "trees", shrine_red_rocky = "trees",
    shrine_green = "trees", shrine_green_glade = "trees",
    bulb_bed = "bulbs",
}

-- A shrine paints the fungus turf of its trees. In the forest that already has
-- that turf, the "glade" variant paints cave grass, so the patch still shows.
local MUD = { "bulb_bed", "shrine_green" }
local MIXED_FUNGUS = { "shrine_blue", "shrine_red", "shrine_green" }
local SINKHOLE = { "meadow", "meadow_forest" }
local SWAMP = { "meadow_swamp" }
-- The village has a rabbit hutch, so it goes only where hutches already are.
local RABBIT = { "meadow_village", "meadow" }
-- Rocky and bat-cave tasks: bats roost in light shafts, so no shaft here.
local BATS = { "shrine_red_rocky", "shrine_blue" }

Biomes.TASKS = {
    MudWorld = MUD, MudCave = MUD, MudLights = MUD, MudPit = MUD,
    RedForest = { "shrine_red_glade" },
    GreenForest = { "shrine_green_glade", "meadow" },
    BlueForest = { "shrine_blue_glade" },
    FungalNoiseForest = MIXED_FUNGUS, FungalNoiseMeadow = MIXED_FUNGUS,
    UndergroundForest = SINKHOLE, PleasantSinkhole = SINKHOLE,
    SpiderLand = { "shrine_blue", "meadow" },
    SwampySinkhole = SWAMP, CaveSwamp = SWAMP,
    RabbitTown = RABBIT, RabbitCity = RABBIT,
    RabbitSpiderWar = SINKHOLE, -- no extra fighter in a standing war
    SpillagmiteCaverns = { "shrine_red", "shrine_blue" },
    RockyLand = BATS, BigBatCave = BATS, BatCloister = BATS,
    CentipedeCaveTask = { "fumarole_oasis" },
}
Biomes.NO_SHAFT = {
    SpillagmiteCaverns = true, RockyLand = true, BigBatCave = true, BatCloister = true,
}
Biomes.FALLBACK = { "shrine_blue", "meadow" }

-- With biome matching off: every preset that isn't a biome variant.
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

-- The candidate list for a task, after world settings and fallbacks. Empty
-- means the vanilla stone.
function Biomes.Candidates(task_id, overrides, match_biome)
    local list
    if match_biome then
        list = filter(Biomes.TASKS[task_id] or Biomes.FALLBACK, overrides)
    else
        list = filter(Biomes.ANY, overrides)
    end
    if #list == 0 then
        list = filter(Biomes.FALLBACK, overrides, match_biome and Biomes.NO_SHAFT[task_id])
    end
    return list
end

-- A preset id, or nil for the vanilla stone.
function Biomes.Choose(task_id, overrides, rng, match_biome)
    local list = Biomes.Candidates(task_id, overrides, match_biome)
    if #list == 0 then
        return nil
    end
    local total = 0
    for _, id in ipairs(list) do total = total + Biomes.Weight(id) end
    local r = rng() * total
    for _, id in ipairs(list) do
        r = r - Biomes.Weight(id)
        if r < 0 then return id end
    end
    return list[#list]
end

return Biomes
