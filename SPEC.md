# Safer Touch Stones: spec

**What:** in the Caves, a player who revives at a Touch Stone gets a fair start. Two features:

1. **Charlie waits for you to stand up.** Charlie's timer starts when the player regains control after the revive, plus 0.2 s, instead of during the wake-up animation.
2. **Lucky surroundings.** Every Touch Stone generates with a little nature around it: one light source and enough grass tufts and saplings for a few torches, themed after the biome it landed in. Nothing glows that wouldn't glow anyway. It should read as luck, not as a mod.

**Status:** built, not yet run in game (2026-12-10). Design settled in five rounds of questions and reviewed. Offline tests pass (`lua5.1 tests/run.lua`); the open questions at the end are the in-game and worldgen checks still to do.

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
| Approach | One runtime fix (Charlie's timer waits for the wake-up) plus world generation. The stone itself looks and behaves as in vanilla: no glow, no loot change, no immunity once the player can move. |
| Threat | Darkness. No help against creatures or hunger. |
| Shards | Caves only. Surface stones stay vanilla. |
| Repo | Its own repo. |
| Light | One source per stone: one light shaft, two mushroom trees, or a cluster of 3 or 4 lightbulb plants with one small mushroom tree that keeps them lit. Near the stone, never on top of it. The light is there so the player can reach the plants and work in it, not to cover the revive spot. |
| Torch plants | Grass tufts and saplings only, inside or at the edge of the light. Random amount per stone: 3 to 5 torches' worth, weighted 3 (40%), 4 (40%), 5 (20%); that is 6 to 10 tufts and as many saplings. A torch burns 75 s in vanilla (`TORCH_FUEL = night_time * 1.25`), so 3 torches cover two players revived together with a spare, and the cap at 5 keeps the patch from reading as a farm. |
| Existing worlds | New worlds only. On an existing world the surroundings feature does nothing, and the mod's description says so. The Charlie fix works on any world. |
| Twigs in twiggy worlds | The loose twigs placed at generation are a one-time supply of t torches. Afterwards an unchopped twiggy tree drops a twig without an axe when it cycles back to short (`prefabs/evergreens.lua:217-234`, at most 2 loose twigs within 8 units), so the stone keeps a slow axe-free trickle. |
| Dark nights | Accepted. Light shafts give no light at cave night; a ghost can wait for cave day before reviving. |
| Weights | Presets lit at night (mushroom trees, bulbs) weigh 2, shaft presets weigh 1. |
| Biome | The preset matches the biome (task) the stone landed in. |
| Distance | The lit area's edge is 6 to 18 units from the stone (see Design). |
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

**Tight spots get a compact version first.** Each preset also has a compact layout: light edge at 6 units (the floor), plants at the minimum of 3 torches, no decor. Presets with the big shaft keep the compact plants in one clump (radius 2.5) on the stone side of the beam, and the bulb presets use 3 single Light Flowers, whose smaller flare lets the cluster sit closer to the stone. A full preset reserves a 5×5 or 6×6 tile square (rarely 7×7), a compact one 5×5. The fallback order is full preset → compact preset, tried only when its square is smaller → vanilla stone. A stone in a narrow passage or near the map's edge keeps its light and plants when the compact square fits. `ReserveSpace` reserves the whole square or nothing (`map/object_layout.lua:416`), but single entities that land on non-land tiles are still dropped (`map/graphnode.lua:238-244`, `map/forest_map.lua:891-901`), so a placed preset can lose a plant or two at a cliff edge.

**World settings win.** A preset leaves the biome lists before the pick if its light is set low: mushroom trees or light flowers at rare, uncommon or never, or sinkhole lights at never. A list left empty falls back to the "any other task" list, then to the vanilla stone; rocky and bat-cave tasks skip the shaft in that fallback and go straight to the vanilla stone. Grass and sapling settings below default trim plants as vanilla does, even under 3 torches.

**Twiggy worlds.** The `areas` function checks `PrefabSwaps.IsPrefabInactive("sapling")` and follows the world's roll instead of forcing saplings:

- Saplings active: 2t saplings, as in every preset.
- Twiggy world: 2t loose `twigs` in the sapling spots. Entries from an `areas` function skip proxy resolution, so `ground_twigs` wouldn't become `twigs`, and a plain `twigs` entry escapes the sapling setting's cull. The mod applies the sapling setting's multiplier to the loose twigs itself. Plus 1 or 2 `twiggytree` at the edge of the light. The trees replace no part of the guaranteed twig count.

Every preset has:

- one light source, placed by the distance rule below, and
- enough grass tufts and saplings for t torches (t = 3 to 5), placed so the player can pick them while standing in the light.

**Distance rule.** Floor: no light in the preset reaches within 6 units of the stone, counting every light at its largest radius. A double or triple bulb flares to 1.33 × 4.5 = 6 units for a moment when it turns on (`flower_cave.lua:65-80`), so bulb presets keep their tree's centre at least 13 units out. Ceiling: the edge of the preset's night-proof light (the nearer mushroom tree; the shaft for shaft presets) is at most 18 units from the stone. Full presets roll that edge between 6 and 10 units, compact ones put it at 6: closer is safer and keeps the reserved square small.

**Why 6 to 18 units.** With feature 1, the player has 0.2 s plus the 5 to 10 s roll once they can move: 5.2 s at worst, 7.7 s on average. Take 2 s to see the light and react. The worst roll leaves 3.2 s of running, 19 units at `WILSON_RUN_SPEED = 6`, so 18 units reach the light on every roll, with 0.2 s to spare if the lit edge matches the nominal radius. An average roll leaves 2.7 s to spare. 6 units is the floor so the light never sits on top of the stone, just outside the pig heads.

The worst-case guarantee assumes open ground. Spider web slows a player to 60% (`player_common_extensions.lua:22-29`); 5 units of web on the way costs about 1.3 s and breaks the worst roll. The layout's reserved square keeps room spawns out of the lane [INFERENCE, check in a test world], but a spider den placed nearby later can spread web into it. The average roll still makes it.

Without feature 1 (server option off), the same layouts still work for most rolls: 18 units needs 3 s of running plus 2 s to react, 5 s of control, which an average roll gives (7.5 s minus 2.5 s of wake-up).

### Shared layout rules

- **Bearing.** The light's centre sits on a diagonal from the stone, so the run to it never crosses a pig head. Paired trees stand side by side, perpendicular to the lane.
- **Picking at the edge is safe.** Entering light stops Charlie; leaving it starts a fresh 5 to 10 s timer. Grass and saplings take a 1 s long action to pick (`SGwilson.lua`, `dolongaction`). A plant up to about 0.8 units past the light's edge is still a safe pick. Plants further out are invisible in the dark and don't count.
- **Spacing.** Plants at least 0.75 apart, placed at random (Poisson-disc style, retrying until every plant fits), never on a lattice, so no shape looks drawn. 5 torches' worth (20 plants) needs about 11.25 square units; every plant area below has about 20 or more (checked by random placement with 24 plants, so there is margin). Bulbs are exempt from the plant spacing.
- **Placed grass is safe.** Only transplanted grass can turn into grass gekkos (`prefabs/grass.lua:163-176`).
- **Decor never sits in the lane** between the stone and the light, or inside a plant area. Rocks and stalagmites have a collision radius of 1, so they keep 1 unit clear of every plant area.
- **Decor follows the world's swaps.** `twiggytree` is placed only if `PrefabSwaps.IsPrefabInactive("twiggytree")` is false; otherwise the preset uses `evergreen`.

### Presets

t = torches rolled (3 to 5); every preset places 2t grass tufts and 2t saplings.

| # | Name | Light | Plants | Decor | Lit at cave night | Weight |
|---|---|---|---|---|---|---|
| 1 | Sunbeam Patch | `cavelight` (r 5) | One mixed clump, radius 3, on the stone side of the beam | 0 to 2 `cave_fern` at the far rim | no (full moon yes) | 1 |
| 2 | Twin Lanterns | 2 `mushtree_tall` (r 1.5), 2.4 apart | Ring around each trunk, overflow in an arc on the far side | none | yes | 2 |
| 3 | Red Grotto | 2 `mushtree_medium` (r 1.25), 2.2 apart | Anywhere in the pair's lit area plus its 0.8 band (about 21 square units) | 2 stalagmites behind the trees, 1 unit clear of the plants: `stalagmite` / `_med` in red forest, mixed fungus and SpillagmiteCaverns, `stalagmite_tall` / `_med` in RockyLand, BigBatCave and BatCloister | yes | 2 |
| 4 | Bone Hollow | 2 `mushtree_tall`, 2.6 apart | Grass around one tree, saplings around the other | 1 to 2 `houndbone` by the far tree | yes | 2 |
| 5 | Green Hollow | 3 `mushtree_small` (r 1) in a loose triangle, about 2.0 apart | Around the three trees | 3 to 5 `cave_fern` on the far side | yes | 2 |
| 6 | Sinkhole Meadow | `cavelight_small` (r 2.5) | Scattered within 3.3 of the beam's centre | 1 `twiggytree` or `evergreen` on the far side; 2 to 4 `cave_fern` (no ferns in swamp) | no (full moon yes) | 1 |
| 7 | Warren Verge | `cavelight_small` | Two mixed clumps either side of the lane, within 3.3 of the beam's centre | An arc of `cave_fern` on the far side, outside the plant area | no (full moon yes) | 1 |
| 8 | Lit Path | `cavelight` | Two loose lines about 1 unit apart along the stone bearing, grass in one, saplings in the other, starting at the beam's near edge and spread with jitter over up to about 10 units of the beam's chord | none | no (full moon yes) | 1 |
| 9 | Two Banks | `cavelight_small` | Grass on one side of the beam, saplings on the other, clear lane between, within 3.3 of the centre | none | no (full moon yes) | 1 |
| 10 | Fairy Ring | `cavelight` | A ring band 3.0 to 4.0 from the beam's centre, alternating, with radial and angular jitter | 1 `cave_fern` in the middle | no (full moon yes) | 1 |
| 11 | Swamp Edge | `cavelight_small` | Clump within 3.3 of the beam's centre | 2 to 3 `reeds` and 1 `marsh_tree` outside the light | no (full moon yes) | 1 |
| 12 | Stone Clearing | `cavelight_small` | Clump within 3.3 of the beam's centre | A horseshoe of 3 to 5 rocks 4.3 to 5 from the beam's centre on the far side, open toward the stone: `rock_flintless` and `stalagmite_tall_low` | no (full moon yes) | 1 |
| 13 | Bulb Bed | 3 to 4 `flower_cave` / `_double` / `_triple` around 1 `mushtree_small` | 2 torches' worth within 1.8 of the tree, the rest within the bulbs' light (2.5 of the cluster) | none | the tree, yes | 2 |
| 14 | Mud Glowbed | 4 `flower_cave` / `_double` around 1 `mushtree_small` | 2 torches' worth within 1.8 of the tree, the rest within 2.5 of the cluster | 3 `cave_fern`; 1 `stalagmite_tall_low` on the far side, at least 3.5 from the tree | the tree, yes | 2 |
| 15 | Fumarole Oasis | `cavelight` (r 5); light edge 6 to 12 units from the stone (tighter ceiling, see Fumarole) | One mixed clump, radius 3, on the stone side of the beam | 4 to 6 `cave_fern_withered`; 1 to 2 `flower_cave_withered` inside the beam within 3 of its centre, so the beam lights them by day. Once lit a withered flower glows about 20 s (r 2, peak 2.66) and recharges about 200 s (`flower_cave.lua:471-486`, `TUNING.FLOWER_CAVE_WITHERED_*`); the floor counts its peak radius | no (full moon yes) | 1 |

All prefabs exist in the game scripts and grow in some cave room (`map/rooms/cave/*.lua`). Two exceptions: `mushtree_small` doesn't grow in mud rooms, and the bulb presets need it there to stay lit; and Fumarole Oasis puts a light shaft, grass and saplings in the fumarole, where none grow. Loose twigs in twiggy worlds are the one ground item the mod places, because vanilla does the same in those worlds.

Stone Clearing (12) is in no biome list: rocky tasks have bat caves, and the bat rule keeps shafts out of them. It rolls only with biome matching off.

**Bulb presets.** Every bulb sits inside the tree's light radius (1), so each one turns on when placed and again after every recharge. Each bulb rolls its own on and recharge times (about 100 s on, about 115 s recharging, `flower_cave.lua:135-138,160-172`), so they start in step and drift apart. At worst the whole cluster is dark at once and only the tree's circle is lit. That is why 2 torches' worth of plants sit within 1.8 of the tree (radius 1 plus the 0.8 edge band; about 10 square units, room for 8 plants). Whether a trunk-adjacent bulb really reads as "in light" needs an in-game check.

### Biome lists

The stone's task (`map/tasksets/caves.lua:91-93`) picks the list. Background tiles from `map/tasks/caves.lua`.

| Biome | Tasks | Presets |
|---|---|---|
| Mud | MudWorld, MudCave, MudLights, MudPit | 14 Mud Glowbed, 13 Bulb Bed |
| Red forest | RedForest | 3 Red Grotto |
| Green forest | GreenForest | 5 Green Hollow, 13 Bulb Bed, 6 Sinkhole Meadow |
| Blue forest | BlueForest | 4 Bone Hollow, 2 Twin Lanterns |
| Mixed fungus | FungalNoiseForest, FungalNoiseMeadow | 2 Twin Lanterns, 3 Red Grotto, 4 Bone Hollow, 5 Green Hollow |
| Sinkhole | UndergroundForest, PleasantSinkhole | 6 Sinkhole Meadow, 1 Sunbeam Patch, 8 Lit Path, 10 Fairy Ring, 9 Two Banks |
| Spider sinkhole | SpiderLand | 2 Twin Lanterns, 9 Two Banks |
| Swamp | SwampySinkhole, CaveSwamp | 11 Swamp Edge, 6 Sinkhole Meadow |
| Rabbit | RabbitTown, RabbitCity, RabbitSpiderWar | 7 Warren Verge, 9 Two Banks |
| Rocky and bat caves | RockyLand, SpillagmiteCaverns, BigBatCave, BatCloister | 3 Red Grotto, 2 Twin Lanterns |
| Fumarole | CentipedeCaveTask | 15 Fumarole Oasis, in a node the mod picks (see Fumarole) |
| Any other task (mods, future updates) | | 2 Twin Lanterns, 1 Sunbeam Patch |

Rocky and bat-cave tasks get no light shaft: bats from the nearby bat caves would roost in it and come out at cave day, the only time a shaft is lit (`map/rooms/cave/bats.lua`, `map/tasks/caves.lua`). SpiderLand has a bat room (SpidersAndBats), so it gets a night-lit preset too. Red forest has no light shafts in vanilla, so it draws only Red Grotto; its variety comes from the plant roll and placement. Sinkhole, swamp and rabbit stones have no night-lit preset; that follows the decision on dark nights. Any shaft can still draw bats from within 40 units, as in vanilla.

**Fumarole.** The fumarole is a single task, so it holds at most one stone, as in vanilla. Vanilla picks the stone's node at random and can put it in the CentipedeNest room, which holds the shadow centipede's spawner (`map/rooms/cave/vents.lua:103-108`). For the Fumarole Oasis the mod picks the node instead; any other stone that ends up in the fumarole (biome matching off, or the oasis's light turned off) keeps vanilla's choice. It wraps `Story:InsertAdditionalSetPieces`:

- **Install.** `map/storygen` loads after `modworldgenmain.lua` runs (`worldgen_main.lua:147`, `forest_map.lua:494`), so the mod calls `GLOBAL.require("map/storygen")` first (worldgen only), then wraps the global `Story` class.
- **Call shapes.** The method is called with and without `task_nodes` (`storygen.lua:93,810,838`); the wrap uses `task_nodes or self.rootNode:GetChildren()` and forwards `task_nodes` unchanged.
- **No mutation.** The task graph shares the level task's `set_pieces` table, and a failed generation retries with the same tasks without rerunning `ChooseSetPieces` (`storygen.lua:1285`, `network.lua:46`, `worldgen_main.lua:404-422`). So the wrap never edits that list: for the original call it swaps in a copy without the oasis entry and restores the original afterwards.
- **Node choice.** After the original runs, the wrap places the oasis itself (`countstaticlayouts`) in the first non-entrance node from this order: a background filler node (`data.type == NODE_TYPE.Background`, named `"background"`), then a node whose `data.name` is VentsRoom, RockTreeRoom or VentsRoom_exit, then any node vanilla would accept. The stone always lands somewhere, and in the nest only when nothing else exists. `restrict_to` isn't usable for this (see facts).

The oasis's light edge is 6 to 12 units from the stone, not 18. With a shadow rift active, vent rocks seed miasma that spreads up to 12 units from a vent (`prefabs/cave_vents.lua:179-229`, `components/miasmamanager.lua:243-277`) and slows the player to 40%, so each unit of miasma costs about 0.25 s more. 12 units leaves 1.2 s of margin on the worst roll, enough for about 4 units of miasma on the way. Vent mites can still spawn near players, as in vanilla. No bats live in vent rooms, but a bat within 40 units in a neighbouring task can still use the shaft.

**Rejected for this mod:** `fireflies`, `wormlight_plant` (a second light source that glows on its own); `lightflier_flower`, `cavelightmoon`, `mushtree_moon` (lunar only); `marsh_bush` (thorns hurt at 50 health); berry bushes, carrots, cave bananas, lichen, mushroom caps (free food; a raw red cap also costs 20 health); anything that spawns creatures (rabbit houses, spider holes and dens, slurtle holes, bat caves, tentacles, ponds); `fissure` (shadow creatures); `flint`, `rocks`, `goldnugget`, `boneshard` (ground items, flint is a tool shortcut). Light Flowers drop a `lightbulb` when picked; that's vanilla behaviour of the plant and stays.

## Options

One server option per feature:

- **Charlie waits for wake-up** (`charlie_waits`): on (default) / off.
- **Wake-up leeway** (`wakeup_leeway`): 0 / 0.2 (default) / 0.5 / 1 s.
- **Lucky surroundings** (`surroundings`): on (default) / off. Takes effect at world generation only.
- **Match biome** (`match_biome`): on (default) / off: any preset except the two biome variants and the Fumarole Oasis, same weights.

## Links

None.

## Open questions

1. Footprint. A full preset needs a 5×5 to 7×7 tile square, a compact one 5×5, against the vanilla piece's 2×2. Generate test worlds and count how often each step of the fallback runs. Also check whether the reserved square looks bare, and whether `ReserveSpace` (engine code, not in the scripts) can reserve tiles that are cave wall or void; if it can, plants could land off the walkable ground. Two seeds to look for: one where the reservation succeeds but the stone lands off land (do leftover entities or reserved tiles crowd out the retry?), and one where the stone is added but a later terrain pass removes it (does the success check fire too early?).
2. In-game checks before release: wake-up animation length, the real lit radius of each light (the light threshold is .075 and falloff .3 to .6, so the lit circle is likely below nominal), and that a `mushtree_small` keeps its bulbs lit.
3. Fumarole Oasis looks. It is the one preset whose grass and saplings don't grow in its biome (vent rooms hold vent rocks, rock trees, withered ferns and withered Light Flowers, `map/rooms/cave/vents.lua`). The withered rim is there to make it read as a pocket that survived. Check in a test world whether it looks natural enough.
