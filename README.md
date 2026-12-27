# Safer Touch Stones

A Don't Starve Together mod for the Caves: a player revived at a Touch Stone gets a fair start instead of dying to Charlie a few seconds later.

- **Charlie waits for you to stand up.** After a Caves Touch Stone revive, the darkness timer starts 0.2 s after the wake-up ends (any way it ends), not during it.
- **Lucky surroundings.** In new Caves worlds, every Touch Stone generates as a small scene that fits the room it landed in: one light on it (a light shaft falling on the stone; in a mushroom forest, a small grove of that forest's trees around it; in rocky, bat-cave, stalagmite and mud rooms, one small mushroom tree with a Light Flower or two), and 3 or 4 torches' worth of grass and saplings (2 where space is tight; where there is none at all, a plain stone): the first torch's worth together in the light (under the tree by the platform, marked by a Light Flower), the rest scattered around the stone in small irregular groups. Around them grows what that room grows and nothing else: boulders in the rocky caves, stalagmites in the bat caves, mushroom trees and caps in a mushroom forest, ferns, reeds. In the rabbit towns a stone may instead get a village scene: two small garden beds beside the stone and a path out to a rabbit hutch, beyond a bunnyman's reach of the stone. Nothing glows that wouldn't glow anyway.
- **No tentacles nearby.** Tentacles within 12 units (3 tiles) of a Caves Touch Stone are moved out of that circle, or removed if there is no free ground. It happens once per stone, the first time the world loads with the mod, so tentacles a player summons later stay. Works on existing worlds.
- **No nests nearby.** In new Caves worlds, spider dens, spider holes, dropper webs, bat caves and slurtle mounds within 12 units of a Touch Stone are moved away from it, never stacked on each other. One with no free ground to go to stays.

Only vanilla prefabs. The surroundings come from world generation, so only worlds created with the mod have them; the Charlie fix works on any world. Every feature has its own server option.

Light shafts are dark at cave night, as in vanilla, so a stone under one is best used by cave day.

**Dedicated servers:** enable the mod in the Caves shard's `modoverrides.lua` before the Caves are generated. When they are done, the server log has one summary line: `SaferTouchStones: 2 Touch Stones in the Caves: 2 full scenes, 0 compact, 0 plain; 0 moved to another room`.

Design, numbers and the game-script facts behind them: [SPEC.md](SPEC.md).

| To | Run |
|---|---|
| Test | `lua5.1 tests/run.lua` |
| Build an upload | `tools/pack.sh`, upload `build/safer-touch-stones/`, then `tools/pack.sh --record test` (or `live`) |
| Check uploads against Steam | `tools/status.sh` |
| Rebuild the mod icon from the game's art | `tools/icon.py` (writes `modicon.tex`/`modicon.xml`; needs the game installed, Pillow and numpy) |

## Layout

| File | What |
|---|---|
| `workshop/` | The Workshop page: `description.txt` (Steam formatting) and `preview.png`, an in-game shot with staged lighting. Not part of the upload folder |
| `modmain.lua` | Runtime wiring: `usedtouchstone` on Caves players, the tentacle sweep on Caves Touch Stones |
| `modworldgenmain.lua` | World generation wiring: the scenes and the nests |
| `scripts/safertouchstones/hold.lua` | The Charlie hold |
| `scripts/safertouchstones/clear.lua` | Moving tentacles and nests out of the stone's circle |
| `scripts/safertouchstones/presets.lua` | The 18 preset layouts (3 templates: meadow, shrine, lone tree; with room variants), as plain geometry |
| `scripts/safertouchstones/biomes.lua` | Which preset a stone gets, per room, biome and world settings |
| `scripts/safertouchstones/worldgen.lua` | The worldgen hooks: preset choice per biome, then per room at placement, fumarole node, fallback, summary line |
