-- Which preset a Caves Touch Stone gets, from the task (biome) it landed in.

local Biomes = {}

-- kind: what light the preset relies on. Mushroom trees and bulbs (kept lit by
-- a mushroom tree) are lit at cave night and weigh 2; shafts weigh 1.
Biomes.KIND = {
    sunbeam_patch = "shaft", sinkhole_meadow = "shaft", sinkhole_meadow_swamp = "shaft",
    warren_verge = "shaft", lit_path = "shaft", two_banks = "shaft", fairy_ring = "shaft",
    swamp_edge = "shaft", stone_clearing = "shaft", fumarole_oasis = "shaft",
    twin_lanterns = "trees", red_grotto = "trees", red_grotto_tall = "trees",
    bone_hollow = "trees", green_hollow = "trees",
    bulb_bed = "bulbs", mud_glowbed = "bulbs",
}

local MUD = { "mud_glowbed", "bulb_bed" }
local MIXED_FUNGUS = { "twin_lanterns", "red_grotto", "bone_hollow", "green_hollow" }
local SINKHOLE = { "sinkhole_meadow", "sunbeam_patch", "lit_path", "fairy_ring", "two_banks" }
local SWAMP = { "swamp_edge", "sinkhole_meadow_swamp" }
local RABBIT = { "warren_verge", "two_banks" }
-- Rocky and bat-cave tasks: bats roost in light shafts, so no shaft here.
local BATS = { "red_grotto_tall", "twin_lanterns" }

Biomes.TASKS = {
    MudWorld = MUD, MudCave = MUD, MudLights = MUD, MudPit = MUD,
    RedForest = { "red_grotto" },
    GreenForest = { "green_hollow", "bulb_bed", "sinkhole_meadow" },
    BlueForest = { "bone_hollow", "twin_lanterns" },
    FungalNoiseForest = MIXED_FUNGUS, FungalNoiseMeadow = MIXED_FUNGUS,
    UndergroundForest = SINKHOLE, PleasantSinkhole = SINKHOLE,
    SpiderLand = { "twin_lanterns", "two_banks" },
    SwampySinkhole = SWAMP, CaveSwamp = SWAMP,
    RabbitTown = RABBIT, RabbitCity = RABBIT, RabbitSpiderWar = RABBIT,
    SpillagmiteCaverns = { "red_grotto", "twin_lanterns" },
    RockyLand = BATS, BigBatCave = BATS, BatCloister = BATS,
    CentipedeCaveTask = { "fumarole_oasis" },
}
Biomes.NO_SHAFT = {
    SpillagmiteCaverns = true, RockyLand = true, BigBatCave = true, BatCloister = true,
}
Biomes.FALLBACK = { "twin_lanterns", "sunbeam_patch" }

-- With biome matching off: every preset that isn't a biome variant.
Biomes.ANY = {
    "sunbeam_patch", "twin_lanterns", "red_grotto", "bone_hollow", "green_hollow",
    "sinkhole_meadow", "warren_verge", "lit_path", "two_banks", "fairy_ring",
    "swamp_edge", "stone_clearing", "bulb_bed", "mud_glowbed",
}

local LOW = { never = true, rare = true, uncommon = true }

-- World settings win: a preset whose light the world turned down is out.
function Biomes.Allowed(id, overrides)
    overrides = overrides or {}
    local kind = Biomes.KIND[id]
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
