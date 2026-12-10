-- Feature 1: Charlie waits for the player to stand up after a Touch Stone revive.
--
-- The stone pushes "usedtouchstone" on the player before the player enters the
-- "wakeup" state, whose onenter turns invincibility off and would start the
-- grue. A named grue immunity added here keeps the grue stopped through the
-- animation. Leaving "wakeup" for any reason releases it after `leeway`
-- seconds; the grue then rolls a fresh 5 to 10 s timer (Grue:Start).

local Hold = {}

Hold.SOURCE = "safertouchstones_wakeup"
Hold.CAP = 10 -- seconds; the hold never outlives this, whatever the stategraph does

local function Release(inst)
    local hold = inst._safertouchstones_hold
    if hold == nil then
        return
    end
    inst._safertouchstones_hold = nil
    if hold.cap_task ~= nil then
        hold.cap_task:Cancel()
    end
    if hold.leeway_task ~= nil then
        hold.leeway_task:Cancel()
    end
    inst:RemoveEventCallback("newstate", hold.onnewstate)
    inst:RemoveEventCallback("death", hold.ondeath)
    inst:RemoveEventCallback("onremove", hold.onremove)
    if inst.components.grue ~= nil then
        inst.components.grue:RemoveImmunity(Hold.SOURCE)
    end
end

function Hold.Start(inst, leeway)
    local grue = inst.components.grue
    if grue == nil then
        return
    end
    Release(inst) -- a second revive while held starts over

    local hold = {}
    inst._safertouchstones_hold = hold

    hold.onnewstate = function(inst, data)
        -- "newstate" also fires on entering "wakeup", after the hold starts.
        if data ~= nil and data.statename == "wakeup" then
            return
        end
        if hold.leeway_task ~= nil then
            return
        end
        if leeway > 0 then
            hold.leeway_task = inst:DoTaskInTime(leeway, Release)
        else
            Release(inst)
        end
    end
    hold.ondeath = function(inst) Release(inst) end
    hold.onremove = function(inst) Release(inst) end

    inst:ListenForEvent("newstate", hold.onnewstate)
    inst:ListenForEvent("death", hold.ondeath)
    inst:ListenForEvent("onremove", hold.onremove)
    hold.cap_task = inst:DoTaskInTime(Hold.CAP, Release)

    grue:AddImmunity(Hold.SOURCE)
end

Hold.Release = Release

return Hold
