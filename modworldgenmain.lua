-- Feature 2: Caves Touch Stones generate with a light and torch plants.
-- This file also runs in the front end (server creation) and in the game;
-- the hooks belong to the world generation process only.
local G = GLOBAL
if G.rawget(G, "WorldSim") == nil or not GetModConfigData("surroundings") then
    return
end

local require = G.require
require("map/level")    -- defines the global Level
require("map/storygen") -- defines the global Story; it isn't loaded yet when mods load
local obj_layout = require("map/object_layout")
local PrefabSwaps = require("prefabswaps")
local Worldgen = require("safertouchstones/worldgen")

local env = {
    NODE_TYPE = G.NODE_TYPE,
    LAYOUT_STATIC = G.LAYOUT.STATIC,
    IsImpassableTile = function(tile) return G.TileGroupManager:IsImpassableTile(tile) end,
    IsPrefabInactive = PrefabSwaps.IsPrefabInactive,
    Tile = function(name) return G.WORLD_TILES[name] end,
    -- map/layouts loads lazily, after the world's prefab swaps are chosen.
    VanillaLayout = function() return require("map/layouts").Layouts[Worldgen.VANILLA] end,
    rng = math.random,
    print = print,
}
local cfg = { match_biome = GetModConfigData("match_biome") ~= false }

Worldgen.WrapLevel(G.Level, cfg, env)
Worldgen.WrapStory(G.Story, env)
Worldgen.WrapConvert(obj_layout, cfg, env)
