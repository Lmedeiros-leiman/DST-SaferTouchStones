name = "Safer Touch Stones"
description = [[In the Caves, a player revived at a Touch Stone gets a fair start.

- Charlie waits until you stand up: the darkness timer starts when the wake-up ends, not during it.
- Tentacles within 16 units of a Caves Touch Stone are moved out of that circle.
- New Caves worlds: every Touch Stone sits in a small scene themed after its biome, with a patch of turf, one light, and grass and saplings for a few torches scattered around it.

The surroundings come from world generation, so only worlds created with the mod have them. The Charlie fix works on any world.]]
author = "Frytura"
version = "0.1.0"

icon_atlas = "modicon.xml"
icon = "modicon.tex"

api_version = 10
dst_compatible = true
dont_starve_compatible = false
reign_of_giants_compatible = false

-- Server-side only: world generation and the grue run on the server.
all_clients_require_mod = false
client_only_mod = false

server_filter_tags = { "touch stone", "caves" }

local function toggle(name, label, hover)
    return {
        name = name,
        label = label,
        hover = hover,
        options = {
            { description = "On", data = true },
            { description = "Off", data = false },
        },
        default = true,
    }
end

configuration_options = {
    toggle("charlie_waits", "Charlie waits for wake-up", "After a Touch Stone revive in the Caves, Charlie's timer starts only once you can move."),
    {
        name = "wakeup_leeway",
        label = "Wake-up leeway",
        hover = "Extra time after the wake-up ends before Charlie's timer starts.",
        options = {
            { description = "0 s", data = 0 },
            { description = "0.2 s", data = 0.2 },
            { description = "0.5 s", data = 0.5 },
            { description = "1 s", data = 1 },
        },
        default = 0.2,
    },
    toggle("surroundings", "Lucky surroundings", "New Caves worlds: Touch Stones generate with one light and torch plants nearby."),
    toggle("clear_tentacles", "No tentacles nearby", "Caves: tentacles within 16 units of a Touch Stone are moved just outside that circle. Works on existing worlds."),
    toggle("match_biome", "Match biome", "Pick each stone's surroundings to fit its biome. Off: any preset."),
}
