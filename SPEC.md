# Safer Touch Stones: spec

**What:** in the Caves, a player who revives at a Touch Stone gets a fair start. Two features:

1. **Charlie waits for you to stand up.** Charlie's timer starts when the player regains control after the revive, plus 0.2 s, instead of during the wake-up animation.
2. **Lucky surroundings.** Every Touch Stone generates as one small scene: a patch of turf that holds the stone, one light source, and enough grass tufts and saplings for a few torches, themed after the biome it landed in. Nothing glows that wouldn't glow anyway. It should read as a place that was always there, not as a mod.

**Status:** built. The first version ran in game on 2026-12-13 and its surroundings read as a stone with a separate clump of plants dropped next to it; feature 2's layouts were reworked the same day (see "What the rework changed"). The rework generates worlds without errors but hasn't been looked at in game yet. Offline tests pass (`lua5.1 tests/run.lua`); the open questions at the end are the in-game and worldgen checks still to do.

**Working name.** "Safer Touch Stones" is the working title.

## The problem

A player revived at a Touch Stone comes back with 50 health (`TUNING.RESURRECT_HEALTH`) and an empty inventory, since everything they carried dropped where they died. In the Caves the stone usually sits in the dark:

1. The grue (Charlie) starts its timer the moment the revive turns the player's invincibility off. A ghost is invincible (`player_common_extensions.lua:654`); the `wakeup` state calls `SetInvincible(false)` (`SGwilson.lua:2691`), which fires `invincibletoggle` → `RemoveImmunity("invincible")` → `Start` (`components/grue.lua:17-22`). The first hit lands 5 to 10 seconds later (`nextHitTime = 5 + math.random() * 5`), 7.5 s on average.
2. A Touch Stone revive plays the `wakeup` animation (`stategraphs/SGwilson.lua`, state `wakeup`). Controls stay off while Charlie's timer already runs. The player lies down until frame 70 at least, about 2.3 s. The full animation length isn't in the scripts; 2.5 s is the working figure until measured in game.
3. One hit does `GRUEDAMAGE = wilson_health * .667`, 100 damage. At 50 health that kills.
4. A torch needs 2 twigs and 2 cut grass. A fresh revive has neither, and 2.5 to 7.5 seconds of control is not enough to find them in the dark.

Darkness is the target. Creatures near the stone can be waited out, and hunger is the player's job.

## Decisions

| Question | Decision |
|---|---|
| Approach | Two runtime fixes (Charlie's timer waits for the wake-up; tentacles are moved away from the stone) plus world generation. The stone itself looks and behaves as in vanilla: no glow, no loot change, no immunity once the player can move. |
| Threat | Darkness. No help against hunger or creatures, with one exception: tentacles, which can't be seen or walked away from in the dark, are moved out of the stone's circle. |
| Shards | Caves only. Surface stones stay vanilla. |
| Repo | Its own repo. |
| Light | One source per stone: one light shaft, three mushroom trees, or 3 or 4 Light Flowers with one small mushroom tree that keeps them lit. Next to the stone, never on top of it: the revive spot itself stays dark. The light is there so the player can reach the plants and work in it. |
| Torch plants | Grass tufts and saplings only. They are scattered in a ring all around the stone, not planted in a patch: 1 torch's worth on the light's side, where the light reaches, the rest one per slice of the circle so every side gets some. Random amount per stone: 3 to 5 torches' worth, weighted 3 (40%), 4 (40%), 5 (20%); that is 6 to 10 tufts and as many saplings. A torch burns 75 s in vanilla (`TORCH_FUEL = night_time * 1.25`), so 3 torches cover two players revived together with a spare, and the cap at 5 keeps the patch from reading as a farm. |
| Existing worlds | New worlds only. On an existing world the surroundings feature does nothing, and the mod's description says so. The Charlie fix works on any world. |
| Twigs in twiggy worlds | The loose twigs placed at generation are a one-time supply of t torches. Afterwards an unchopped twiggy tree drops a twig without an axe when it cycles back to short (`prefabs/evergreens.lua:217-234`, at most 2 loose twigs within 8 units), so the stone keeps a slow axe-free trickle. |
| Dark nights | Accepted. Light shafts give no light at cave night; a ghost can wait for cave day before reviving. |
| Weights | Presets lit at night (mushroom trees, bulbs) weigh 2, shaft presets weigh 1. |
| Biome | The preset matches the biome (task) the stone landed in. |
| Distance | The light's near edge is 4.5 to 6 units from the stone for mushroom trees, 6 to 7.5 for light shafts, about 9 for the bulb bed's tree; never more than 18 (see Design). |
| Ground | Each scene paints turf from the stone to the light, as vanilla's own sinkhole set pieces do. |
| Pig heads | Kept, as in vanilla. |

## Facts from the game scripts

### Touch Stones

- **Where stones come from.** The `ResurrectionStone` set piece (`map/static_layouts/resurrectionstone.lua`): the stone at the centre, 4 pig heads 64 layout pixels (4 units) out on each axis. 2 per shard by default (`map/tasksets/caves.lua:91`, `map/tasksets/forest.lua:51,113`). The `touchstone` world setting multiplies the count (`worldgen_main.lua:358`).
- **Surface and Caves share the layout name.** Both tasksets ask for `"ResurrectionStone"`, so editing that layout would change surface stones too.
- **Set pieces go to a task, not a room.** `Level:ChooseSetPieces` (`map/level.lua:187-215`) picks one task per stone from the taskset's list and appends `{name = "ResurrectionStone", restrict_to = ...}` to that task's `set_pieces`. Each task gets at most one stone: a chosen task leaves the candidate list (`:211-213`). This runs after the `touchstone` multiplier (`worldgen_main.lua:358-366`, `:404`).
- **Which node in the task.** `Story:InsertAdditionalSetPieces` (`map/storygen.lua:222-262`, global class `Story`) puts the piece in a random node of the task that isn't an entrance. Its `restrict_to = "background"` and blank-node checks compare the numeric `NODE_TYPE` to strings (`storygen.lua:234,237`; `constants.lua:1346-1356`), so `restrict_to` never matches and a restricted piece is always skipped. If no node passes, the piece is dropped with a warning before any layout code runs (`:249-252`).
- **Layout random functions get no location.** An `areas` function receives only the area's size and data (`map/object_layout.lua:193`), so biome matching has to happen when the set piece is assigned to a task. The function can return `{prefab, x, y}` entries with explicit layout coordinates (`object_layout.lua:203-214`); plain names scatter at random in the area (`:216-217`). Rings, lines and crescents need the coordinate form.
- **A layout that doesn't fit is dropped, stone included.** If `ReserveSpace` finds no room, `ReserveAndPlaceLayout` prints "Could not find a spot" and places nothing (`map/object_layout.lua:416,445-485`). Layouts are flipped and rotated at random (`:324-328`).
- **World settings trim set pieces too.** A setting of rare, uncommon or never removes a random share of every entity of that prefab, set pieces included (`map/forest_map.lua:904-918`), for mushroom trees, `flower_cave`, `grass` and `sapling`. The `cavelight` setting uses speed values (`map/customize.lua:392`); only `never` removes shafts, since `slow`/`veryslow` have no multiplier (`forest_map.lua:86-104`).
- **Light shafts are bat hideouts.** `cavelight` has the `batdestination` tag and a `hideout` component (`prefabs/cavelight.lua:212,239-242`). Bats within 40 units roost in it outside cave day (`brains/batbrain.lua:29-42`, `BAT_ESCAPE_RADIUS`) and it releases them at cave day (`cavelight.lua:128-135`).
- **The lit variant doesn't work in DST.** `ResurrectionStoneLit` adds a `maxwelllight_area`. No DST prefab has that name; it appears only in `map/forest_map.lua`'s prefab list and in Don't Starve-era layouts.
- **The revive gives no light.** The revived player's own light stays off (`player_common_extensions.lua`, `DoActualRez`). The revive pushes `ms_sendlightningstrike`, but only `components/weather.lua` listens for it, and the cave world doesn't have that component. In the Caves the strike does nothing.

### The revive sequence

In `DoActualRez` (`prefabs/player_common_extensions.lua`), in this order:

1. `source:PushEvent("activateresurrection", inst)` (`:366`). The stone's `OnActivateResurrection` drops its loot, starts its cooldown and pushes `usedtouchstone` on the player (`prefabs/resurrectionstone.lua:96-106`).
2. The player enters the `wakeup` state (`:371-374`), controls off. Its `onenter` turns invincibility off, and Charlie starts (see The problem, item 1).
3. `inst:PushEvent("ms_respawnedfromghost")` (`:430`). The grue's `OnRespawned` calls `Start` only if its immunity table is empty (`components/grue.lua:37-42`).
4. When the wake-up animation ends, `wakeup` → `idle`, and `onexit` turns controls back on.

So `usedtouchstone` is the last point before Charlie starts. `ms_respawnedfromghost` is too late.

`Grue:AddImmunity(source)` / `RemoveImmunity(source)` hold and release Charlie per named source. Releasing the last source calls `Start`, which rolls a fresh 5 to 10 s timer (`components/grue.lua:118-124,140-160`).

### Cave light sources

| Source | Prefab | Light | When |
|---|---|---|---|
| Mushroom trees | `mushtree_small` / `_medium` / `_tall` | radius 1 / 1.25 / 1.5 | Always on until chopped to a stump |
| Light Flower (lightbulb plant) | `flower_cave`, `_double`, `_triple` | radius 3 / 4.5 / 4.5 | Starts charged but off (`flower_cave.lua:316`). Turns on only when light reaches it (`LightWatcher`, threshold .075). Stays on 90 s or more (`FLOWER_CAVE_LIGHT_TIME`), then recharges 110 s or more (`FLOWER_CAVE_RECHARGE_TIME`); after recharging it turns on again only if it is in light (`Recharge`). Bulb regrows every 3 days, 20 picks. |
| Light shaft from the surface | `cavelight`, `_small`, `_tiny` | radius 5 / 2.5 / 1 (`common_fn` width scale 1 / .5 / .2) at cave day | Day, dusk and full moon only. Radius 0 at cave night. |

Cave ambient light is black (`components/ambientlighting.lua:30`). A bulb cluster with no other light is dark unless someone walked past with a light in the last ~100 s.

### Torch materials in the Caves

- Grass tufts (`grass`, 1 cut grass per pick, regrows) and saplings (`sapling`, 1 twig per pick, regrows) already grow naturally in the Caves, in the green mushroom, rabbit and sinkhole rooms (`map/rooms/cave/greenmush.lua`, `rabbits.lua`, `sinkhole.lua`).
- Twiggy trees (`twiggytree`) have no pick action; chopping gives 1 twig from a normal tree, 2 from a tall one (`prefabs/evergreens.lua:94-96`). Without an axe they still drop a twig now and then: when a tree cycles back to short it spawns a loose twig if fewer than 2 lie within 8 units (`:217-234`). That's too slow to count for a revive.
- **Twiggy worlds.** Each world rolls its twig source: saplings (weight 3) or twiggy trees plus loose twigs on the ground (`ground_twigs`, weight 1), Caves included (`prefabswaps.lua:49-62`). In a twiggy world saplings are inactive (`PrefabSwaps.IsPrefabInactive`, `:235`), and vanilla's no-axe twig source is the loose twigs (`ground_twigs` → `twigs`, `:99-100`). The sapling world setting culls `sapling`, `twiggytree` and `ground_twigs` by exact name (`map/forest_map.lua:182,904-918`), so a plain `twigs` entry would escape it.
- Grass tufts run out of picks after `TUNING.GRASS_CYCLES` and need fertilizer, as everywhere.

## Design

### Feature 1: Charlie waits for you to stand up

1. On `usedtouchstone`, the mod calls `grue:AddImmunity("safertouchstones_wakeup")` on the player. This fires before `wakeup`'s `onenter` turns invincibility off, so Charlie never starts during the animation.
2. When the player leaves the `wakeup` state for any reason, the mod waits 0.2 s and calls `RemoveImmunity`. Charlie starts with a normal 5 to 10 s roll. An early exit counts the same as the animation ending: if a hit, a freeze or any other state change cuts the wake-up short, the hold still ends 0.2 s after that exit. The mod listens for the state change itself (`newstate`), not for the animation, so nothing can leave the hold running after the player is up. `newstate` also fires on entering `wakeup` (`stategraph.lua:594`), after the hold starts; the listener ignores `statename == "wakeup"`.
3. Safety release: if the player hasn't left `wakeup` after 10 s, or dies, or leaves the shard, the immunity is removed anyway. No player keeps the hold past the revive.
4. Every other way to die in the dark stays vanilla. A player standing in light is already immune; the hold changes nothing for them.

Players can't see this happen. The timer only starts later.

### Feature 2: Lucky surroundings

The mod builds each preset's layout itself, inside its `obj_layout.Convert` hook, when the set piece is placed. The layout is the vanilla stone and 4 pig heads plus the preset's light, plants and decor, on a ground matrix sized for the whole layout (the reservation size comes from the ground matrix when there is one, `map/object_layout.lua:349-351`, so copying the vanilla 2×2 ground patch alone would reserve only 8×8 units). The vanilla 2×2 patch goes under the stone, and the matrix is centred on the preset rather than on the stone, so the reservation is as small as the preset allows. The layout is built at placement time because `map/layouts` must not load before the world's prefab swaps are chosen (`worldgen_main.lua:394`): vanilla layouts filter inactive prefabs when they load (`map/static_layout.lua:77`). Plant positions come from the mod's own sampler and go into the layout as explicit coordinates.

In a Caves level, the mod wraps `Level:ChooseSetPieces` (the global class `GLOBAL.Level`, loaded before mods at `worldgen_main.lua:137,147`). The wrap runs after the `touchstone` multiplier (`:358-366`, `:404`). After vanilla assigns each `ResurrectionStone` to a task, the mod renames that entry to a preset picked from the task's biome list (weights 2 for night-lit presets, 1 for shafts). Stone count, the `touchstone` setting and which tasks get stones stay vanilla. Surface levels are untouched.

**A preset never costs a stone.** If a preset layout fails to place, the mod places the vanilla `ResurrectionStone` layout in the same node instead. Set pieces reach placement through `obj_layout.Convert` (`map/graphnode.lua:268`), which calls the file-local `ReserveAndPlaceLayout`; neither reports failure except by a print (`map/object_layout.lua:484`). So the mod wraps `Convert` on the module table and checks the result, not the attempt: success means a `resurrectionstone` entity was added to the node's output. Counting calls isn't enough, because `Node:AddEntity` drops entities on non-land tiles after the call (`map/graphnode.lua:238-244`). On failure it calls `Convert` again with the next step of the fallback. Wrapping the exported `ReserveAndPlaceLayout` field would do nothing.

**Tight spots get a compact version first.** Each preset also has a compact layout: light edge at its floor, 3 torches' worth of plants in a smaller ring, and no decor. The meadows swap the big shaft for the small one (`cavelight_small`), and the blue and red shrines drop their third tree. A full meadow reserves a 7×7 tile square (6×6 in about one build in four), a full shrine or bulb bed 6×6 (5×5 in about one in four); compact layouts need 4×4 (the bulb bed 5×5). The fallback order is full preset → compact preset, tried only when its square is smaller → vanilla stone. `ReserveSpace` reserves the whole square or nothing (`map/object_layout.lua:416`), but single entities that land on non-land tiles are still dropped (`map/graphnode.lua:238-244`, `map/forest_map.lua:891-901`), so a placed preset can lose a plant or two at a cliff edge.

**World settings win.** A preset leaves the biome lists before the pick if its light is set low: mushroom trees or light flowers at rare, uncommon or never, or sinkhole lights at never. A list left empty falls back to the "any other task" list, then to the vanilla stone; rocky and bat-cave tasks skip the shaft in that fallback and go straight to the vanilla stone. Grass and sapling settings below default trim plants as vanilla does, even under 3 torches.

**Twiggy worlds.** The `areas` function checks `PrefabSwaps.IsPrefabInactive("sapling")` and follows the world's roll instead of forcing saplings:

- Saplings active: 2t saplings, as in every preset.
- Twiggy world: 2t loose `twigs` in the sapling spots. Entries from an `areas` function skip proxy resolution, so `ground_twigs` wouldn't become `twigs`, and a plain `twigs` entry escapes the sapling setting's cull. The mod applies the sapling setting's multiplier to the loose twigs itself. Plus 1 or 2 `twiggytree` at the edge of the light. The trees replace no part of the guaranteed twig count.

Every preset has:

- one light source, placed by the distance rule below,
- 1 torch's worth of grass tufts and saplings (2 of each) where the ring around the stone meets the light, so the player can pick them while standing in it,
- the rest scattered around the stone (see below), and
- a turf patch under the stone, the light and everything between.

**Distance rule.** Each light has a floor: at its largest radius it never reaches closer to the stone than that. The floor is 4.5 units for mushroom trees and 6 for light shafts and Light Flowers. A mushroom tree's light is small (radius 1 to 1.5), so at 4.5 the trees stand at the corner of the stone's wood floor (the corner is 5.7 units from the stone) and the stone is still dark. A shaft (radius 5) or a bulb can't come that close without lighting the pig heads. The flowers of the bulb bed are single Light Flowers on the tree's far side; a single flower flares to 1.33 × 3 = 4 units when it turns on (`flower_cave.lua:65-80`), which puts the tree about 10 units out. Ceiling: the edge of the preset's night-proof light (the nearest mushroom tree; the shaft for shaft presets) is at most 18 units from the stone. Full presets roll that edge between the floor and 6 units (shrines) or 7.5 units (meadows); compact ones put it at the floor.

**Why the ceiling is 18 units.** With feature 1, the player has 0.2 s plus the 5 to 10 s roll once they can move: 5.2 s at worst, 7.7 s on average. Take 2 s to see the light and react. The worst roll leaves 3.2 s of running, 19 units at `WILSON_RUN_SPEED = 6`, so 18 units reach the light on every roll. Every preset now sits well inside that: the furthest light edge is about 9 units out.

The worst-case guarantee assumes open ground. Spider web slows a player to 60% (`player_common_extensions.lua:22-29`). The layout's reserved square keeps room spawns out of the lane [INFERENCE, check in a test world], but a spider den placed nearby later can spread web into it.

### Feature 3: no tentacles nearby

Swamp rooms scatter tentacles on their own, and some land in or next to a stone's scene: the first test world had two, 12 and 14 units from a swamp stone. A tentacle is hidden until it strikes and reaches 4 units (`tuning.lua`, `TENTACLE_ATTACK_DIST`).

- When a Caves world loads, every `tentacle` within **16 units** of a Touch Stone is moved straight out, along its own bearing from the stone, to 17 units. 16 is the far edge of the widest lit area (12) plus the tentacle's reach.
- If that point is not ground, or lies within 16 units of another Touch Stone, the 17-unit ring is searched in 15° steps to both sides, nearest first. A tentacle with no ground anywhere on the ring is removed.
- It is a runtime step, not world generation, so it also works on worlds made before the mod. Tentacles never move, so after the first load there is nothing left to do.
- Only the `tentacle` prefab. Big Tentacles (`tentacle_pillar`) stay where they are: they are visible, and they are one end of a tunnel.

### What makes it one scene

The first version put the light 6 to 10 units out, every plant in a tight disc inside it, and nothing else: in game that is a stone, bare cave floor, and a clump. The rework follows these rules.

- **Turf ties it together.** The layout paints a blob of turf from the stone to the light, wider at the light, with a ragged edge (each 4-unit tile is in or out by its distance to the blob's edge, plus up to 1 unit of noise). Every tile under a lit plant or a light is painted. Meadows paint surface turf under the shaft with a rim of cave grass, the same tiles as vanilla's `GrassySinkhole` and `EvergreenSinkhole` set pieces (`map/static_layouts/grasssinkhole.lua`, `evergreensinkhole.lua`). Shrines paint the fungus turf of their trees. The stone's 2×2 wood floor stays on top. Painting costs no room: the reservation is the size of the ground matrix either way (`map/object_layout.lua:349-351`), and a 0 in the matrix leaves the tile alone (`:371,399-401`).
- **The light starts where the wood floor ends.** See the distance rule.
- **The lit plants are spread out.** A meadow spreads its 12 lit plants over the shaft's whole circle (radius 4.5, about 64 square units) instead of a 34-unit clump. Shrine plants grow around the trunks, inside each tree's light plus the edge band.
- **The plants ring the stone.** Torch plants grow within 8.5 units of the stone (6.5 in the compact form), off the wood floor and clear of the pig heads, in every direction. Apart from the lit torch's worth, the circle is cut into as many slices as there are plants left, turned at random, and each slice gets one plant, grass and saplings in turn, at least 2 units apart. Most are unlit: after the first torch the player walks the ring. The turf covers the whole ring. This replaced planting everything in the light, which read in game as a patch dropped beside the stone (two playtests, 2026-12-13); the cost is that only 1 torch's worth is guaranteed lit, not 3.
- **Dressing by the stone.** The preset's ferns or reeds grow in a band 6 to 8 units from the stone, within 60° of the bearing to the light, off the lane.
- **Decor frames the far side** and follows the biome (see the presets).

### Shared layout rules

- **Bearing.** The light's centre sits on a diagonal from the stone, so the run to it never crosses a pig head. A shrine's first two trees stand either side of the lane.
- **Picking at the edge is safe.** Entering light stops Charlie; leaving it starts a fresh 5 to 10 s timer. Grass and saplings take a 1 s long action to pick (`SGwilson.lua`, `dolongaction`). A plant up to about 0.8 units past the light's edge is still a safe pick.
- **Spacing.** Plants at least 0.75 apart, placed at random (Poisson-disc style, retrying until every plant fits), never on a lattice. The village's garden beds are the one exception. Bulbs are exempt from the plant spacing.
- **Placed grass is safe.** Only transplanted grass can turn into grass gekkos (`prefabs/grass.lua:163-176`).
- **The lane stays empty.** Nothing is placed in the 3-unit-wide lane between the stone and the light's centre. Rocks and stalagmites have a collision radius of 1, so they keep 1 unit clear of every plant.
- **Decor is optional.** Each decor piece looks for a free spot; if there is none it is left out. Plants and lights are never left out.
- **Decor follows the world's swaps.** `twiggytree` is placed only if `PrefabSwaps.IsPrefabInactive("twiggytree")` is false; otherwise the preset uses `evergreen`.

### Presets

Three templates, each with biome variants. t = torches rolled (3 to 5); every preset places 2t grass tufts and 2t saplings, 2 of each in the light and the rest around the stone.

| Template | Preset | Light | Turf (core, rim) | Dressing by the stone | Far-side decor | Lit at cave night | Weight |
|---|---|---|---|---|---|---|---|
| Meadow | `meadow` | `cavelight` (r 5) | Savanna, cave grass | 2 to 4 `cave_fern` | 1 `evergreen` or `twiggytree` at the beam's far rim, 2 to 4 `cave_fern` | no (full moon yes) | 1 |
| | `meadow_forest` | `cavelight` | Forest | 2 to 4 `cave_fern` | 2 to 3 `evergreen` or `twiggytree` around the beam's far half | no (full moon yes) | 1 |
| | `meadow_swamp` | `cavelight` | Savanna, cave grass | 2 to 3 `reeds` | 2 to 3 `reeds`, 1 `marsh_tree` just outside the light | no (full moon yes) | 1 |
| | `meadow_village` | `cavelight` | Savanna, cave grass | 2 to 4 `cave_fern` | 1 `rabbithouse` just past the beam on the far side, 2 to 3 `cave_fern`; the lit plants are two garden beds (see Village) | no (full moon yes) | 1 |
| | `fumarole_oasis` | `cavelight`; ceiling 12 (see Fumarole) | Cave grass | 2 to 4 `cave_fern_withered` | 3 to 5 `cave_fern_withered` around the rim; 1 to 2 `flower_cave_withered` in the beam's far half, within 3 of its centre | no (full moon yes) | 1 |
| Shrine | `shrine_blue`, `shrine_blue_glade` | 3 `mushtree_tall` (r 1.5): two 2.5 apart either side of the lane, one behind | Blue fungus; glade: cave grass | 2 to 4 `cave_fern` | 1 to 2 `houndbone` | yes | 2 |
| | `shrine_red`, `shrine_red_glade`, `shrine_red_rocky` | 3 `mushtree_medium` (r 1.25), 2.2 apart | Red fungus; glade: cave grass | 2 to 4 `cave_fern` | 2 stalagmites behind the trees (`stalagmite` / `_med`; rocky: `stalagmite_tall` / `_tall_med`) | yes | 2 |
| | `shrine_green`, `shrine_green_glade` | 3 `mushtree_small` (r 1) in a triangle | Green fungus; glade: cave grass | 2 to 4 `cave_fern` | 2 to 4 `cave_fern` | yes | 2 |
| Bulb bed | `bulb_bed` | 1 `mushtree_small` with 3 to 4 `flower_cave` on its far side | Green fungus | 2 to 4 `cave_fern` | 3 `cave_fern`, 1 `stalagmite_tall_low` | the tree, yes | 2 |

A "glade" shrine is for the forest that already has the trees' own turf: there the fungus turf wouldn't show, so the patch is cave grass.

A withered Light Flower, once lit, glows about 20 s (r 2, peak 2.66) and recharges about 200 s (`flower_cave.lua:471-486`, `TUNING.FLOWER_CAVE_WITHERED_*`); it sits past the beam's centre, at least 11 units from the stone.

All prefabs exist in the game scripts and grow in some cave room (`map/rooms/cave/*.lua`). Two exceptions: `mushtree_small` doesn't grow in mud rooms, and the bulb bed needs it there to stay lit; and the Fumarole Oasis puts a light shaft, grass and saplings in the fumarole, where none grow. Loose twigs in twiggy worlds are the one ground item the mod places, because vanilla does the same in those worlds.

**Bulb bed.** Every bulb sits inside the tree's light radius (1), so each one turns on when placed and again after every recharge. Each bulb rolls its own on and recharge times (about 100 s on, about 115 s recharging, `flower_cave.lua:135-138,160-172`), so they start in step and drift apart. At worst every bulb is dark at once and only the tree's circle is lit. That is why 2 torches' worth of plants sit within 1.8 of the tree (radius 1 plus the 0.8 edge band). Whether a trunk-adjacent bulb really reads as "in light" needs an in-game check.

**What the rework dropped.** The first version had 15 presets; a world has 2 Caves stones by default, and all 15 shared one outline. Gone: the small-shaft presets as full layouts (a 2.5-unit beam can only hold a dense clump; it survives as the meadows' compact form), the drawn shapes (Lit Path, Two Banks, Fairy Ring), Stone Clearing, and double and triple Light Flowers (their 6-unit flare pushed the bulb bed 13 units out).

### Village

`meadow_village` is the meadow told as a bunnyman's garden, so that a planted patch has a reason to be there.

- **Beds.** 2 torches' worth stand in two beds under the beam: 4 grass tufts on one side of the path, 4 saplings on the other, each bed 2 rows of 2, 1.1 to 1.2 apart with a little jitter. The remaining plants ring the stone as in every other scene. The path between the beds is the lane from the stone, 1.4 wide or more, and it leads on to the hutch. Dressing and twiggy trees keep off it.
- **Hutch.** One `rabbithouse`, 6.2 to 6.8 past the beam's centre on the far side, so outside the beam and 17 units or more from the stone. It gives no light of its own (`prefabs/rabbithouse.lua`).
- **Where.** The RabbitTown and RabbitCity tasks only, and within them only a room whose own contents include hutches (RabbitArea, RabbitTown, RabbitCity, RabbitSinkhole; `map/rooms/cave/rabbits.lua`). In their pit and background rooms the stone gets the plain meadow. A bunnyman attacks anything with the `monster` tag (Webber) within 16 units and anyone carrying meat within 8 (`prefabs/bunnyman.lua`, `NormalRetargetFn`); a revived player has an empty inventory, a revived Webber does not get that pass. So the mod adds a hutch only where that risk already exists, and never in RabbitSpiderWar, with matching off, or as a fallback. Distance is no guarantee: a bunnyman wanders from its hutch.
- **World settings.** With the world's Rabbit Hutches setting (`bunnymen`) on None, the village is out and the stone gets a plain meadow.
- **Compact form.** The plain compact meadow: no hutch, no beds.
- **Twiggy worlds.** The sapling bed becomes a bed of loose twigs, as everywhere else. [Not seen in game; it may read as dropped items, not a garden.]

This is the one exception to "nothing that spawns creatures". Bunnymen also drop carrots and meat when killed; that is accepted here because the towns are already full of them.

### Biome lists

The stone's task (`map/tasksets/caves.lua:91-93`) picks the list. Background tiles from `map/tasks/caves.lua`.

| Biome | Tasks | Presets |
|---|---|---|
| Mud | MudWorld, MudCave, MudLights, MudPit | `bulb_bed`, `shrine_green` |
| Red forest | RedForest | `shrine_red_glade` |
| Green forest | GreenForest | `shrine_green_glade`, `meadow` |
| Blue forest | BlueForest | `shrine_blue_glade` |
| Mixed fungus | FungalNoiseForest, FungalNoiseMeadow | `shrine_blue`, `shrine_red`, `shrine_green` |
| Sinkhole | UndergroundForest, PleasantSinkhole | `meadow`, `meadow_forest` |
| Spider sinkhole | SpiderLand | `shrine_blue`, `meadow` |
| Swamp | SwampySinkhole, CaveSwamp | `meadow_swamp` |
| Rabbit towns | RabbitTown, RabbitCity | `meadow_village`, `meadow` |
| Rabbit and spider war | RabbitSpiderWar | `meadow`, `meadow_forest` |
| Spillagmite | SpillagmiteCaverns | `shrine_red`, `shrine_blue` |
| Rocky and bat caves | RockyLand, BigBatCave, BatCloister | `shrine_red_rocky`, `shrine_blue` |
| Fumarole | CentipedeCaveTask | `fumarole_oasis`, in a node the mod picks (see Fumarole) |
| Any other task (mods, future updates) | | `shrine_blue`, `meadow` |

With biome matching off, a stone draws from `meadow`, `meadow_forest`, `meadow_swamp`, `shrine_blue`, `shrine_red`, `shrine_green` and `bulb_bed`.

Rocky and bat-cave tasks get no light shaft: bats from the nearby bat caves would roost in it and come out at cave day, the only time a shaft is lit (`map/rooms/cave/bats.lua`, `map/tasks/caves.lua`). SpiderLand has a bat room (SpidersAndBats), so it gets a night-lit preset too. Red and blue forest have no light shafts in vanilla, so each draws only its own shrine; the variety comes from the plant roll and placement. Sinkhole, swamp and rabbit stones have no night-lit preset; that follows the decision on dark nights. Any shaft can still draw bats from within 40 units, as in vanilla.

**Fumarole.** The fumarole is a single task, so it holds at most one stone, as in vanilla. Vanilla picks the stone's node at random and can put it in the CentipedeNest room, which holds the shadow centipede's spawner (`map/rooms/cave/vents.lua:103-108`). For the Fumarole Oasis the mod picks the node instead; any other stone that ends up in the fumarole (biome matching off, or the oasis's light turned off) keeps vanilla's choice. It wraps `Story:InsertAdditionalSetPieces`:

- **Install.** `map/storygen` loads after `modworldgenmain.lua` runs (`worldgen_main.lua:147`, `forest_map.lua:494`), so the mod calls `GLOBAL.require("map/storygen")` first (worldgen only), then wraps the global `Story` class.
- **Call shapes.** The method is called with and without `task_nodes` (`storygen.lua:93,810,838`); the wrap uses `task_nodes or self.rootNode:GetChildren()` and forwards `task_nodes` unchanged.
- **No mutation.** The task graph shares the level task's `set_pieces` table, and a failed generation retries with the same tasks without rerunning `ChooseSetPieces` (`storygen.lua:1285`, `network.lua:46`, `worldgen_main.lua:404-422`). So the wrap never edits that list: for the original call it swaps in a copy without the oasis entry and restores the original afterwards.
- **Node choice.** After the original runs, the wrap places the oasis itself (`countstaticlayouts`) in the first non-entrance node from this order: a background filler node (`data.type == NODE_TYPE.Background`, named `"background"`), then a node whose `data.name` is VentsRoom, RockTreeRoom or VentsRoom_exit, then any node vanilla would accept. The stone always lands somewhere, and in the nest only when nothing else exists. `restrict_to` isn't usable for this (see facts).

The oasis's ceiling is 12 units, not 18 (its light edge rolls 6 to 7.5 like every meadow). With a shadow rift active, vent rocks seed miasma that spreads up to 12 units from a vent (`prefabs/cave_vents.lua:179-229`, `components/miasmamanager.lua:243-277`) and slows the player to 40%, so each unit of miasma costs about 0.25 s more. 12 units would leave 1.2 s of margin on the worst roll, enough for about 4 units of miasma on the way; at 7.5 units the margin is about 2 s. Vent mites can still spawn near players, as in vanilla. No bats live in vent rooms, but a bat within 40 units in a neighbouring task can still use the shaft.

**Rejected for this mod:** `fireflies`, `wormlight_plant` (a second light source that glows on its own); `lightflier_flower`, `cavelightmoon`, `mushtree_moon` (lunar only); `marsh_bush` (thorns hurt at 50 health); berry bushes, carrots, cave bananas, lichen, mushroom caps (free food; a raw red cap also costs 20 health); anything that spawns creatures (spider holes and dens, slurtle holes, bat caves, tentacles, ponds); `fissure` (shadow creatures); `flint`, `rocks`, `goldnugget`, `boneshard` (ground items, flint is a tool shortcut). Light Flowers drop a `lightbulb` when picked; that's vanilla behaviour of the plant and stays. A rabbit house is allowed in one place only, the village preset (see Village).

## Options

One server option per feature:

- **Charlie waits for wake-up** (`charlie_waits`): on (default) / off.
- **Wake-up leeway** (`wakeup_leeway`): 0 / 0.2 (default) / 0.5 / 1 s.
- **Lucky surroundings** (`surroundings`): on (default) / off. Takes effect at world generation only.
- **No tentacles nearby** (`clear_tentacles`): on (default) / off.
- **Match biome** (`match_biome`): on (default) / off: any preset except the two biome variants and the Fumarole Oasis, same weights.

## Links

None.

## Open questions

1. Footprint. A full preset needs a 5×5 to 7×7 tile square, a compact one 4×4 or 5×5, against the vanilla piece's 2×2. Generate test worlds and count how often each step of the fallback runs. Also check whether the reserved square looks bare, and whether `ReserveSpace` (engine code, not in the scripts) can reserve tiles that are cave wall or void; if it can, plants could land off the walkable ground. Two seeds to look for: one where the reservation succeeds but the stone lands off land (do leftover entities or reserved tiles crowd out the retry?), and one where the stone is added but a later terrain pass removes it (does the success check fire too early?).
2. In-game checks before release: wake-up animation length, the real lit radius of each light (the light threshold is .075 and falloff .3 to .6, so the lit circle is likely below nominal), and that a `mushtree_small` keeps its bulbs lit.
3. Fumarole Oasis looks. It is the one preset whose grass and saplings don't grow in its biome (vent rooms hold vent rocks, rock trees, withered ferns and withered Light Flowers, `map/rooms/cave/vents.lua`). The withered rim is there to make it read as a pocket that survived. Check in a test world whether it looks natural enough.
4. The reworked scenes haven't been seen in game. Check that each reads as one place: that the turf patch looks grown and not like a painted square (tiles are 4 units, so the blob is coarse), that fungus turf under a shrine suits rocky and mud caves, and that the trees at the wood floor's corner leave the stone itself dark.
5. Other creatures in the scene. Tentacles are handled (feature 3). Spider dens, Big Tentacles and anything else a room spawns next to the stone are not; whether room spawns can land inside the reserved square is the same unknown as in question 1.
