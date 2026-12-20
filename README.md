# Safer Touch Stones

A Don't Starve Together mod for the Caves: a player revived at a Touch Stone gets a fair start instead of dying to Charlie a few seconds later.

- **Charlie waits for you to stand up.** After a Caves Touch Stone revive, the darkness timer starts 0.2 s after the wake-up ends (any way it ends), not during it.
- **Lucky surroundings.** In new Caves worlds, every Touch Stone generates as a small scene themed after the biome it landed in: one light on it (a light shaft falling on the stone, a small grove of mushroom trees around it, or Light Flowers kept lit by a small mushroom tree), and 3 or 4 torches' worth of grass and saplings: the first torch's worth together in the light (in a grove, under the tree by the platform, marked by a Light Flower), the rest scattered around the stone in small irregular groups. Further out grows what the biome around it grows: more mushroom trees, mushroom caps, ferns, reeds, stalagmites. In the rabbit towns a stone may instead get a village scene: two small garden beds beside the stone and a path out to a rabbit hutch, beyond a bunnyman's reach of the stone. Nothing glows that wouldn't glow anyway.
- **No tentacles nearby.** Tentacles within 16 units of a Caves Touch Stone are moved just outside that circle when the world loads. Works on existing worlds.

Only vanilla prefabs. The surroundings come from world generation, so only worlds created with the mod have them; the Charlie fix works on any world. Every feature has its own server option. Design, numbers and the game-script facts behind them: [SPEC.md](SPEC.md).

| To | Run |
|---|---|
| Test | `lua5.1 tests/run.lua` |
| Build an upload | `tools/pack.sh`, upload `build/safer-touch-stones/`, then `tools/pack.sh --record test` (or `live`) |
| Check uploads against Steam | `tools/status.sh` |
| Rebuild the mod icon from the game's art | `tools/icon.py` (writes `modicon.tex`/`modicon.xml`; needs the game installed, Pillow and numpy) |

## Layout

| File | What |
|---|---|
| `modmain.lua` | Runtime wiring: `usedtouchstone` on Caves players, the tentacle sweep on Caves Touch Stones |
| `modworldgenmain.lua` | Feature 2 wiring, world generation only |
| `scripts/safertouchstones/hold.lua` | The Charlie hold |
| `scripts/safertouchstones/clear.lua` | Moving tentacles out of the stone's circle |
| `scripts/safertouchstones/presets.lua` | The 10 preset layouts (3 templates: meadow, shrine, bulb bed; with biome variants), as plain geometry |
| `scripts/safertouchstones/biomes.lua` | Which preset a stone gets, per biome and world settings |
| `scripts/safertouchstones/worldgen.lua` | The worldgen hooks: preset choice, fumarole node, placement and fallback |
