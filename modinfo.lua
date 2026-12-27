name = "Safer Touch Stones"
description = [[In the Caves, a player revived at a Touch Stone gets a fair start.

- Charlie waits until you stand up: the darkness timer starts when the wake-up ends, not during it.
- Tentacles near a Caves Touch Stone are moved away from it. In new Caves worlds so are spider dens, spider holes, dropper webs, bat caves and slurtle mounds.
- New Caves worlds: a Touch Stone sits in a small scene that fits the room it's in, with a light on or beside the platform and grass and saplings for a few torches scattered around it. Where there is no room for a scene, the stone stays as in the normal game.

The surroundings come from world generation, so only worlds created with the mod have them. The Charlie fix and the tentacle fix work on any world.

Stones under a light shaft are dark at cave night, as shafts always are: wait for cave day before you revive there.

Dedicated servers: enable the mod on the Caves shard, before the Caves are generated.]]
author = "Frytura"
version = "0.3.1"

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
    toggle("clear_tentacles", "No tentacles nearby", "Caves: tentacles within 3 tiles of a Touch Stone are moved out of that circle, once per stone; one with no free ground to go to is removed. Works on existing worlds."),
    toggle("clear_nests", "No nests nearby", "New Caves worlds: spider dens, spider holes, dropper webs, bat caves and slurtle mounds within 3 tiles of a Touch Stone are moved away. One with no free ground to go to stays."),
    toggle("match_biome", "Match the room", "Pick each stone's surroundings to fit the room it is in. Off: one of seven basic scenes, wherever the stone is."),
}
