-- Feature 2: Caves Touch Stones generate with a light and torch plants.
-- Feature 3, the nests: moved away from the stones when the Caves are done.
-- This file also runs in the front end (server creation) and in the game;
-- the hooks belong to the world generation process only.
local G = GLOBAL
if G.rawget(G, "WorldSim") == nil then
    return
end

local require = G.require

if GetModConfigData("clear_nests") ~= false then
    local Clear = require("safertouchstones/clear")
    local forest_map = require("map/forest_map")
    local Generate = forest_map.Generate
    forest_map.Generate = function(prefab, width, height, tasks, level, ...)
        local save = Generate(prefab, width, height, tasks, level, ...)
        if save ~= nil and level.location == "cave" then
            local w, h = save.map.width, save.map.height
            local function is_ground(x, z)
                return G.TileGroupManager:IsLandTile(G.WorldSim:GetTile(
                    math.floor(x / G.TILE_SCALE + w / 2 + 0.5), math.floor(z / G.TILE_SCALE + h / 2 + 0.5)))
            end
            local moved, kept = Clear.Nests(save.ents, is_ground)
            print("SaferTouchStones: " .. moved .. " nests moved away from Touch Stones, " .. kept .. " had nowhere to go")
        end
        return save
    end
end

if not GetModConfigData("surroundings") then
    return
end

require("map/level")    -- defines the global Level
require("map/storygen") -- defines the global Story; it isn't loaded yet when mods load
local obj_layout = require("map/object_layout")
local PrefabSwaps = require("prefabswaps")
local Worldgen = require("safertouchstones/worldgen")

local env = {
    NODE_TYPE = G.NODE_TYPE,
    LAYOUT_STATIC = G.LAYOUT.STATIC,
    TILES = G.WORLD_TILES,
    IsImpassableTile = function(tile) return G.TileGroupManager:IsImpassableTile(tile) end,
    IsPrefabInactive = PrefabSwaps.IsPrefabInactive,
    -- map/layouts loads lazily, after the world's prefab swaps are chosen.
    VanillaLayout = function() return require("map/layouts").Layouts[Worldgen.VANILLA] end,
    rng = math.random,
    print = print,
}
local cfg = { match_biome = GetModConfigData("match_biome") ~= false }

Worldgen.WrapLevel(G.Level, cfg, env)
Worldgen.WrapStory(G.Story, cfg, env)
Worldgen.WrapConvert(obj_layout, cfg, env)
