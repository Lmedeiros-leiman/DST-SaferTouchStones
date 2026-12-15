-- Feature 3: no tentacles around a Caves Touch Stone.
--
-- Swamp rooms scatter tentacles on their own, and some land in or next to the
-- stone's scene. Each one found within RADIUS of the stone is pushed straight
-- out to the ring just past it. If that point is not ground, the ring is
-- searched to both sides; a tentacle with nowhere to go is removed.
--
-- Tentacles never move, so running this on every load is harmless: after the
-- first run there is nothing left inside the circle.

local Clear = {}

-- The scene's plants and dressing reach at most 10.5 units from the stone and
-- a tentacle reaches 4 (TUNING.TENTACLE_ATTACK_DIST).
Clear.RADIUS = 16
Clear.MARGIN = 1 -- moved tentacles stand this far outside the circle
Clear.STEPS = 24 -- ring positions tried, 15 degrees apart

-- sx, sz: the stone. tentacles: entities to check. is_ground(x, z): whether a
-- tentacle may stand there (the caller also rules out other stones' circles). Returns how many were moved and removed.
function Clear.Run(sx, sz, tentacles, is_ground)
    local ring = Clear.RADIUS + Clear.MARGIN
    local step = 2 * math.pi / Clear.STEPS
    local moved, removed = 0, 0
    for _, ent in ipairs(tentacles) do
        local x, _, z = ent.Transform:GetWorldPosition()
        local dx, dz = x - sx, z - sz
        if dx * dx + dz * dz < Clear.RADIUS * Clear.RADIUS then
            local bearing = math.atan2(dz, dx)
            local placed = false
            -- 0, +1, -1, +2, -2 ... steps away from the tentacle's own bearing
            for i = 0, Clear.STEPS - 1 do
                local k = math.floor((i + 1) / 2) * (i % 2 == 1 and 1 or -1)
                local a = bearing + k * step
                local nx, nz = sx + ring * math.cos(a), sz + ring * math.sin(a)
                if is_ground(nx, nz) then
                    ent.Transform:SetPosition(nx, 0, nz)
                    placed = true
                    break
                end
            end
            if placed then
                moved = moved + 1
            else
                ent:Remove()
                removed = removed + 1
            end
        end
    end
    return moved, removed
end

return Clear
