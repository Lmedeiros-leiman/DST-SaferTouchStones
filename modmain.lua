local function in_caves()
    local world = GLOBAL.TheWorld
    return world.ismastersim and world:HasTag("cave")
end

-- Feature 1: Charlie waits for the wake-up after a Caves Touch Stone revive.
if GetModConfigData("charlie_waits") then
    local Hold = require("safertouchstones/hold")
    local LEEWAY = GetModConfigData("wakeup_leeway") or 0.2

    local function OnUsedTouchStone(inst)
        Hold.Start(inst, LEEWAY)
    end

    AddPlayerPostInit(function(inst)
        if in_caves() then
            inst:ListenForEvent("usedtouchstone", OnUsedTouchStone)
        end
    end)
end

-- Feature 3: tentacles are pushed out of a circle around each Caves Touch Stone.
-- Nests are moved at world generation (modworldgenmain.lua).
if GetModConfigData("clear_tentacles") then
    local Clear = require("safertouchstones/clear")

    local function is_tentacle(ent)
        return ent.prefab == "tentacle"
    end

    -- Ground, outside every Touch Stone's circle, not just this one's, and
    -- nothing standing there: a moved tentacle is never stacked on anything.
    local GAP = 2.5 -- the biggest obstacles' radius is 2, a tentacle's 0.25
    local MARKERS = { "INLIMBO", "NOBLOCK", "FX", "NOCLICK", "CLASSIFIED" } -- nothing a player sees
    local function is_free(x, z, tentacle)
        if not GLOBAL.TheWorld.Map:IsAboveGroundAtPoint(x, 0, z) then return false end
        -- Meat Effigies and the like are resurrectors too, without a circle.
        for _, ent in ipairs(GLOBAL.TheSim:FindEntities(x, 0, z, Clear.RADIUS, { "resurrector" })) do
            if ent.prefab == "resurrectionstone" then return false end
        end
        for _, ent in ipairs(GLOBAL.TheSim:FindEntities(x, 0, z, GAP, nil, MARKERS)) do
            if ent ~= tentacle then return false end
        end
        return true
    end

    local function ClearAround(inst)
        local x, _, z = inst.Transform:GetWorldPosition()
        local found = GLOBAL.TheSim:FindEntities(x, 0, z, Clear.RADIUS, { "tentacle" })
        local tentacles = {}
        for _, ent in ipairs(found) do
            if is_tentacle(ent) then
                table.insert(tentacles, ent)
            end
        end
        local moved, removed = Clear.Run(x, z, tentacles, is_free)
        if moved + removed > 0 then
            print(string.format("[SaferTouchStones] Touch Stone at %d, %d: %d tentacles moved out, %d removed", x, z, moved, removed))
        end
    end

    AddPrefabPostInit("resurrectionstone", function(inst)
        if in_caves() then
            Clear.Once(inst, ClearAround)
        end
    end)
end
