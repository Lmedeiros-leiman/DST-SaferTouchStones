-- Feature 1: Charlie waits for the wake-up after a Caves Touch Stone revive.
if not GetModConfigData("charlie_waits") then
    return
end

local Hold = require("safertouchstones/hold")
local LEEWAY = GetModConfigData("wakeup_leeway") or 0.2

local function OnUsedTouchStone(inst)
    Hold.Start(inst, LEEWAY)
end

AddPlayerPostInit(function(inst)
    local world = GLOBAL.TheWorld
    if not world.ismastersim or not world:HasTag("cave") then
        return
    end
    inst:ListenForEvent("usedtouchstone", OnUsedTouchStone)
end)
