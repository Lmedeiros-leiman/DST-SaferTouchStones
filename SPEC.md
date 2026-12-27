# Safer Touch Stones: spec

**What:** in the Caves, a player who revives at a Touch Stone gets a fair start. Two features:

1. **Charlie waits for you to stand up.** Charlie's timer starts when the player regains control after the revive, plus 0.2 s, instead of during the wake-up animation.
2. **Lucky surroundings.** Every Touch Stone generates as one small scene: one light source on the stone, and enough grass tufts and saplings for a few torches, dressed with what the room it landed in grows. Nothing glows that wouldn't glow anyway. It should read as a place that was always there, not as a mod.

**Status:** built. The first version ran in game on 2026-12-13 and its surroundings read as a stone with a separate clump of plants dropped next to it; feature 2's layouts were reworked the same day (see "What makes it one scene"). A layout review on 2026-12-14 found the first torch's plants spread across the wood floor, too many plants, plants on the village path, loose twigs strewn like dropped items and dressing scattered piece by piece; all five are fixed (see "What the review changed"). A playtest on 2026-12-20 showed a blue shrine as a wooden square on a cleared lot: trees stamped on the floor's corners, plants hard to find, and bare ground out to the cave's own growth; the trees moved off the floor, the first torch got a Light Flower and the outer band got the biome's own growth (see "What the playtest changed"). A biome check the same day found mushroom shrines, caps and ferns in bat, spider and rocky rooms: the task (biome) picked the scene, and one task mixes rooms that grow different things. The room now picks it, a room that grows no mushroom trees gets one small tree and its own rock, and the dressing fits inside the reserved square (see "What the biome check changed"). A test world generated without errors with each stone's scene picked by its room; neither of the last two changes has been looked at in game. Offline tests pass (`lua5.1 tests/run.lua`); the open questions at the end are the in-game and worldgen checks still to do.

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
| Approach | Two runtime fixes (Charlie's timer waits for the wake-up; tentacles are moved away from the stone) plus world generation (the scenes; nests are moved away from the stone). The stone itself looks and behaves as in vanilla: no glow, no loot change, no immunity once the player can move. |
| Threat | Darkness. No help against hunger or creatures, with one exception: tentacles and nests (spider dens and holes, dropper webs, bat caves, slurtle mounds) are moved out of the stone's circle. |
| Shards | Caves only. Surface stones stay vanilla. |
| Repo | Its own repo. |
| Light | One source per stone, on the stone: a light shaft that falls on the stone itself, or, in a mushroom forest, a small grove of that forest's trees around it (a tree can't stand on the stone, so one stands just off a corner of the wood floor and two further out), or, where a light is needed at night and no mushroom tree grows (rocky, bat-cave and stalagmite rooms, and the mud), one small mushroom tree just off a corner with Light Flowers in its light: 1 or 2 of them, 3 or 4 in the mud's Light Flower fields. The player wakes up in or next to the light. This reverses the first design, which kept the light 6 units or more away so the stone looked vanilla; in game that read as a stone with a patch dropped beside it. |
| Torch plants | Grass tufts and saplings only. The first torch's worth (2 of each) grows as one group in the light, so the player makes a torch without crossing the wood floor. The rest are scattered around the stone in small irregular groups, not planted in a patch or a ring: tufts and pairs at varied distances, in at least two quarters around it. Random amount per stone: 3 or 4 torches' worth, weighted 3 (70%), 4 (30%); that is 6 or 8 tufts and as many saplings. In rocky, bat-cave and stalagmite rooms it is always 3: no grass or sapling grows there, so every one is foreign. A torch burns 75 s in vanilla (`TORCH_FUEL = night_time * 1.25`), so 3 torches cover two players revived together with a spare. 5 was dropped: the review found the scenes over twice as dense as the game's own GrassySinkhole piece, and a dense scene reads as a farm. |
| Existing worlds | New worlds only. On an existing world the surroundings feature does nothing, and the mod's description says so. The Charlie fix works on any world. |
| Twigs in twiggy worlds | The loose twigs placed at generation are a one-time supply of t torches. They lie in groups of 2 or 3, one group beside a twiggy tree as if the tree had dropped them, never strewn one by one (that reads as a dead player's items). Afterwards an unchopped twiggy tree drops a twig without an axe when it cycles back to short (`prefabs/evergreens.lua:217-234`, at most 2 loose twigs within 8 units), so the stone keeps a slow axe-free trickle. At most 2 twiggy trees per scene. |
| Dark nights | Accepted, and confirmed on 2026-12-22. Light shafts give no light at cave night, and the game lets nobody target a plant at zero light (`simutil.lua`, `CanEntitySeePoint`), so the plants there can't be picked until cave day; a ghost can wait before reviving. A night light in the shaft scenes was offered and turned down. |
| Weights | Presets lit at night (mushroom trees) weigh 2, shaft presets weigh 1. |
| Biome | The preset matches the room the stone landed in. Its task (biome) decides only for a room the mod doesn't list. Until 2026-12-20 the task alone decided, and a task mixes rooms (see "What the biome check changed"). |
| Distance | None: the scene is centred on the stone. A shaft's centre is the stone. A shrine's nearest tree stands 6.3 to 6.8 units out, just off a corner of the wood floor, and its other two 6.8 to 8 units out; a lone tree stands where a shrine's near tree does (the bulb bed's stood 5.4 out, on the floor's corner, until 2026-12-20). Until the 2026-12-20 playtest all three shrine trees stood on the floor's corners, 5.3 to 5.7 out. |
| Ground | No painted turf, except the Fumarole Oasis (user request, 2026-12-22; see Fumarole). Everywhere else: the stone keeps its vanilla 2×2 wood floor and the biome's own floor stays everywhere else. The first reworks painted turf around the stone; with 4-unit tiles around a 2×2 wood floor it came out as a square border in a foreign colour (three playtest screenshots, 2026-12-13). |
| Pig heads | Kept, as in vanilla. |

## Facts from the game scripts

### Touch Stones

- **Where stones come from.** The `ResurrectionStone` set piece (`map/static_layouts/resurrectionstone.lua`): the stone at the centre, 4 pig heads 64 layout pixels (4 units) out on each axis. 2 per shard by default (`map/tasksets/caves.lua:91`, `map/tasksets/forest.lua:51,113`). The `touchstone` world setting multiplies the count (`worldgen_main.lua:358`).
- **Surface and Caves share the layout name.** Both tasksets ask for `"ResurrectionStone"`, so editing that layout would change surface stones too.
- **Set pieces go to a task, not a room.** `Level:ChooseSetPieces` (`map/level.lua:187-215`) picks one task per stone from the taskset's list and appends `{name = "ResurrectionStone", restrict_to = ...}` to that task's `set_pieces`. Each task gets at most one stone: a chosen task leaves the candidate list (`:211-213`). This runs after the `touchstone` multiplier (`worldgen_main.lua:358-366`, `:404`).
- **Which node in the task.** `Story:InsertAdditionalSetPieces` (`map/storygen.lua:222-262`, global class `Story`) puts the piece in a random node of the task that isn't an entrance. Its `restrict_to = "background"` and blank-node checks compare the numeric `NODE_TYPE` to strings (`storygen.lua:234,237`; `constants.lua:1346-1356`), so `restrict_to` never matches and a restricted piece is always skipped. If no node passes, the piece is dropped with a warning before any layout code runs (`:249-252`).
- **Layout random functions get no location.** An `areas` function receives only the area's size and data (`map/object_layout.lua:193`), so it can't match the biome. The function can return `{prefab, x, y}` entries with explicit layout coordinates (`object_layout.lua:203-214`); plain names scatter at random in the area (`:216-217`). Rings, lines and crescents need the coordinate form.
- **A layout that doesn't fit is dropped, stone included.** If `ReserveSpace` finds no room, `ReserveAndPlaceLayout` prints "Could not find a spot" and places nothing (`map/object_layout.lua:416,445-485`). Layouts are flipped and rotated at random (`:324-328`) unless they set `disable_transform`; then only x is mirrored (`flip_x = -1`).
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
- Generated grass tufts never run out of picks: only transplanted ones count cycles (`components/pickable.lua:537-539`).

## Design

### Feature 1: Charlie waits for you to stand up

1. On `usedtouchstone`, the mod calls `grue:AddImmunity("safertouchstones_wakeup")` on the player. This fires before `wakeup`'s `onenter` turns invincibility off, so Charlie never starts during the animation.
2. When the player leaves the `wakeup` state for any reason, the mod waits 0.2 s and calls `RemoveImmunity`. Charlie starts with a normal 5 to 10 s roll. An early exit counts the same as the animation ending: if a hit, a freeze or any other state change cuts the wake-up short, the hold still ends 0.2 s after that exit. The mod listens for the state change itself (`newstate`), not for the animation, so nothing can leave the hold running after the player is up. `newstate` also fires on entering `wakeup` (`stategraph.lua:594`), after the hold starts; the listener ignores `statename == "wakeup"`.
3. Safety release: if the player hasn't left `wakeup` after 10 s, or dies, or leaves the shard, the immunity is removed anyway. No player keeps the hold past the revive.
4. Every other way to die in the dark stays vanilla. A player standing in light is already immune; the hold changes nothing for them.

Players can't see this happen. The timer only starts later.

### Feature 2: Lucky surroundings

The mod builds each preset's layout itself, inside its `obj_layout.Convert` hook, when the set piece is placed. The layout is the vanilla stone and 4 pig heads plus the preset's light, plants and decor, on a ground matrix sized for the whole layout (the reservation size comes from the ground matrix when there is one, `map/object_layout.lua:349-351`, so copying the vanilla 2×2 ground patch alone would reserve only 8×8 units). The vanilla 2×2 patch goes under the stone, and the matrix is centred on the preset rather than on the stone, so the reservation is as small as the preset allows. The layout is built at placement time because `map/layouts` must not load before the world's prefab swaps are chosen (`worldgen_main.lua:394`): vanilla layouts filter inactive prefabs when they load (`map/static_layout.lua:77`). Plant positions come from the mod's own sampler and go into the layout as explicit coordinates.

In a Caves level, the mod wraps `Level:ChooseSetPieces` (the global class `GLOBAL.Level`, loaded before mods at `worldgen_main.lua:137,147`). The wrap runs after the `touchstone` multiplier (`:358-366`, `:404`). After vanilla assigns each `ResurrectionStone` to a task, the mod renames that entry to a preset picked from the task's list (weights 2 for night-lit presets, 1 for shafts). The room isn't known yet (see facts: set pieces go to a task). It is at placement: the node's id ends in the room's name (`RabbitTown:2:RabbitArea`, `MudCave:BG_9:BGBatCaveRoom`), and a listed room's own list then replaces the task's pick (see Room lists). Stone count, the `touchstone` setting and which tasks get stones stay vanilla. Surface levels are untouched.

**A preset never costs a stone.** If a preset layout fails to place, the mod tries the other rooms of the same task (see "Another room next"), then places the vanilla `ResurrectionStone` layout in the stone's own node. Set pieces reach placement through `obj_layout.Convert` (`map/graphnode.lua:268`), which calls the file-local `ReserveAndPlaceLayout`; neither reports failure except by a print (`map/object_layout.lua:484`). So the mod wraps `Convert` on the module table and checks the result, not the attempt: success means a `resurrectionstone` entity was added to the node's output. Counting calls isn't enough, because `Node:AddEntity` drops entities on non-land tiles after the call (`map/graphnode.lua:238-244`). On failure it calls `Convert` again with the next step of the fallback. Wrapping the exported `ReserveAndPlaceLayout` field would do nothing.

**Tight spots get a compact version first.** Each preset also has a compact layout: 2 torches' worth of plants within 6.5 units and no decor. 3 torches' worth in that space packed 12 plants around the wood floor and read as a ring again. The shrines drop their third tree and keep two, the second past the opposite corner, with the Light Flower. The square is sized by what the scene needs: the stone, the light and the torch plants (and the village's hutch). Dressing goes inside it afterwards and never makes it bigger. A full layout reserves a 5×5 or 6×6 tile square (6×6 in 56 to 62 builds in 100, about 76 for a shrine; 2,000 builds per preset); the village reserves 6×6 in 8 builds in 10 and 7×7 in the rest, for its hutch (see Village); every compact layout fits 4×4. The fallback order is full preset → compact preset, tried only when its square is smaller → the same two in another room → vanilla stone. `ReserveSpace` reserves the whole square or nothing (`map/object_layout.lua:416`), but single entities that land on non-land tiles are still dropped (`map/graphnode.lua:238-244`, `map/forest_map.lua:891-901`), so a placed preset can lose a plant or two at a cliff edge.

**Another room next.** When neither form fits, or the stone's own room is occupied, the stone moves to another room of its task, tried in random order, with that room's own scene. Skipped: entrances, walls, blank nodes, and occupied rooms: those with set pieces or required prefabs of their own, which the stone's square could crowd out (the centipede's nest is one). Vanilla reserves 4 tiles for a stone, a scene 16 to 49, and vanilla drops a set piece that finds no space; if it was a required one (the bat boss's cave, the pillar to the atrium) the whole Caves generation starts over, 5 times at most (`worldgen_main.lua:416-431`). Until 2026-12-25 the stone's own room wasn't checked: in 6 generations of a playtest world with 12 stones each, 5 set pieces were dropped in rooms with a stone, the bat boss's cave among them. An occupied room now gets a scene only when no other room takes the stone, and only the compact one. In 12 generated worlds each (12 stones a world), set pieces dropped in rooms with a stone went from 24 to 0. Worlds that needed another generation attempt: 5 of 18 without the mod, 4 of 12 with it, too close to tell apart. The stone stays in the biome vanilla chose for it. In three test worlds with many stones (2026-12-22) one stone of 35 moved this way and none ended as a plain vanilla stone (which also tries the other rooms if its own has no space; vanilla would drop it); in three earlier worlds, before this step, three did.

**World settings win.** A preset leaves the lists before the pick if its light is set low: mushroom trees at rare, uncommon or never (the shrines and every lone-tree scene), light flowers at the same (the bulb bed), or sinkhole lights at never. When a room's own list is left empty, the task's pick stands. When the task's list is empty too, the stone gets the smallest scene the settings still allow: the lone tree, else the bare shaft (`clearing`), else the vanilla stone. Rocky, bat-cave and stalagmite rooms and tasks never take a shaft, so there it is the lone tree or the vanilla stone. Grass and sapling settings below default trim plants as vanilla does, even under 3 torches.

**Twiggy worlds.** `Worldgen.PlaceOpts` checks `PrefabSwaps.IsPrefabInactive("sapling")` and the preset follows the world's roll instead of forcing saplings:

- Saplings active: 2t saplings, as in every preset.
- Twiggy world: 2t loose `twigs` in the sapling spots, the scattered ones in groups of 2 or 3. Placed layout entries skip proxy resolution, so `ground_twigs` wouldn't become `twigs`, and a plain `twigs` entry escapes the sapling setting's cull. The mod applies the sapling setting's multiplier to the loose twigs itself. Plus 1 `twiggytree` 1.2 to 2.2 units from the centre of a twig group. The tree replaces no part of the guaranteed twig count. A preset's own big trees turn into twiggy trees too, up to 2 per scene; past that they stay `evergreen`.

Every preset has:

- one light source on the stone (see the Light decision),
- 1 torch's worth of grass tufts and saplings (2 of each) in one group in the light, so the player can pick them all while standing in it,
- the rest scattered around the stone (see below).

**Reaching the light.** In a shaft scene the player wakes up inside the beam (radius 5). The lit group stands by one side of the wood floor, 4.6 to 5.75 units from the stone, within 1.8 of a spot on that side. In a shrine the lit group stands under the tree by the platform, within its light plus 0.8, with one Light Flower in that light to mark the spot; the tree is 6.3 to 6.8 units away, a little over 1 s of running at `WILSON_RUN_SPEED = 6`; with feature 1 the player has at least 5.2 s. The flower glows about half the time (about 100 s on, 115 s recharging), so the group is placed by the tree's light alone and the flower is only a marker. A lone-tree scene works the same way, under its one small tree: the group stands within 1.8 of the trunk. Measured at cave night on a dedicated server (2026-12-21), a small mushroom tree alone keeps a player in light out to about 2.9 units from the trunk (light .28 at 2 units, .14 at 2.5, .058 at 3; a player is in light from .075), a medium one to about 3.3 and a tall one to about 3.9, so the group is well inside it. The 4 plants of the group are 3.4 units apart at most on average (the review measured over 9 units in 88 to 95% of the old layouts). A shaft is dark at cave night (see Dark nights).

### Feature 3: nothing dangerous nearby

Rooms scatter tentacles and nests on their own, and some land in or next to a stone's scene: the first test world had two tentacles, 12 and 14 units from a swamp stone. A tentacle is hidden until it strikes and reaches 4 units (`tuning.lua`, `TENTACLE_ATTACK_DIST`).

**The circle** is **12 units, 3 tiles**, for tentacles and nests alike (user decision, 2026-12-22): the stone's own area is safe, the cave starts right after it. It was 16 for tentacles and nests and 20 for spider dens.

**Where things go.** Straight out, along their own bearing from the stone, to 1 unit past the circle. If that spot is taken, not ground, or inside another Touch Stone's circle (a Meat Effigy or another resurrector has none), the ring is searched in 15° steps to both sides, nearest first, then up to five more rings, 4 units apart. Nothing is stacked: a spot must be free.

**Tentacles** (`clear_tentacles`), the first time a Caves world loads with the mod:

- Every `tentacle` in the circle. It reaches 4 units, so nothing hits a player within 8 units (2 tiles) of the stone; the farthest torch plants (10.5 units) can be in reach of one.
- A free spot has nothing within 2.5 units (the biggest obstacles' radius is 2, a tentacle's 0.25). A tentacle with no free spot on any ring is removed.
- It is a runtime step, so it also works on worlds made before the mod. Each stone is swept once and its save remembers it: a tentacle that comes later was summoned by a player (On Tentacles, `prefabs/books.lua:249`) and stays.
- Big Tentacles (`tentacle_pillar`) stay where they are: they are visible, and they are one end of a tunnel.

**Nests** (`clear_nests`), at the end of world generation only:

- Spider dens, spider holes, dropper webs, bat caves and slurtle mounds. A den's webbing wakes its spiders and grows to 9 units (`SPIDERDEN_CREEP_RADIUS`), so a grown den just outside the circle can web part of the scene, up to 3 to 4 units from the stone. Accepted.
- A free spot has land under the whole nest, 6 units to any other nest and 4.1 to anything else (both can have radius 2). A nest with no free spot stays where it is.
- New worlds only: in a world already played, a den can be the player's own, or their farm. The step wraps `forest_map.Generate` and edits the finished entity list.
- Not covered: the creatures themselves wander, and bats fly far. The fumarole's vent mites appear 10 to 16 units from a player wherever their spawner stands (`cave_vent_mite_spawner.lua`), so moving it would change nothing. Ruins nests don't matter; no stone generates there.

### What makes it one scene

The first version put the light 6 to 10 units out, every plant in a tight disc inside it, and nothing else: in game that is a stone, bare cave floor, and a clump. Two reworks later the rules are these.

- **Everything is centred on the stone.** The light is on it and the plants and dressing ring it.
- **The biome's floor stays.** Only the stone's wood floor is painted, and the Fumarole Oasis's turf. The plants, light and dressing carry the scene.
- **The plants grow as the cave grows them.** Torch plants stand within 10.5 units of the stone (6.5 in the compact form), off the wood floor and clear of the pig heads. The lit torch's worth is one group in the light (see Reaching the light). The rest: grass grows in tufts of 2 or 3 and saplings alone or in pairs (loose twigs in twos and threes); no tuft of 1 is left over where a bigger one can take it. Each group gets a random direction and distance (even over the area, centres at least 3 apart), and its plants stand within 1.3 of its centre. The only rule on direction is that the groups don't all fall in one quarter: two quarters are enough, and a side or two can stay empty. Three quarters were required until 2026-12-20, which put plants all the way round the stone. An earlier version put one plant per slice of the circle in a band 4 units wide; in game that read as a planted ring (playtest, 2026-12-13). Most plants are unlit: after the first torch the player walks out to them.
- **Dressing grows in clusters.** Ferns in clumps of 2 or 3, reeds in one stand or two, withered ferns in clumps of 2 to 4, bones in pairs, boulders and stalagmites in groups of 2 or 3, mushroom caps alone or in pairs, the forest meadow's trees in copses of 2 or 3. A cluster's first piece stands anywhere in the reserved square, corners included, at least 5.5 to 8.5 units from the stone (per piece: ferns 5.5, reeds 6, caps 6.5, rock 7.5, marsh trees 8, the blue shrine's extra trees 8.5); the rest stand within 0.9 to 2.6 of it. Three things keep a band of their own: the plain meadows' one big tree (7 to 8.8 units out; the forest meadow's copses only start at 7), bones (5.5 to 8) and the fumarole's withered Light Flowers (at the beam's edge).
- **The square holds what the room grows.** The layout reserves its whole square, 20 or 24 units wide (28 for some villages), and the cave puts nothing of its own inside (`ReserveSpace`). A scene of small plants in that square reads as a cleared lot, so each preset dresses it with the big and common things of its own room (`map/rooms/cave/*.lua`) and nothing from another: boulders in the rocky rooms, tall stalagmites in the bat caves, short ones in the stalagmite rooms, more blue trees, blue caps and bones in the blue forest, stalagmites and red caps in the red, ferns and green caps in the green, ferns and tall stalagmites in the mud, reeds and marsh trees in the swamp. The dressing goes in after the square is sized, anywhere inside it: the corners, about 15 units from the stone, are where the cave's own growth would otherwise stop short. The fumarole keeps to withered ferns: its rooms are bare.

### What the review changed

A layout review on 2026-12-14 sampled 3,000 layouts per preset. Fixed since:

1. **The first torch was spread over the whole platform.** Its 4 plants went wherever the light met the ring, often on opposite sides of the wood floor. Now they are one group (see Reaching the light).
2. **Too many plants.** 3 to 5 torches became 3 or 4, and the compact form 3 → 2 (see Torch plants).
3. **Plants on the village path,** in about 5% of layouts: the path rule applied to decor only. Plants outside the beds now keep off it too. The hutch moved from 12 to 17 units (see Village).
4. **Loose twigs strewn one by one,** and up to 5 twiggy trees in the forest meadow. Now in groups, one by a twiggy tree, at most 2 trees (see Twigs in twiggy worlds).
5. **Dressing scattered piece by piece.** Now in clusters (above).

### What the default camera sees

Added 2026-12-25. The game turns and flips every layout at random. The presets roll their own corners, sides and angles, so the layouts opt out (`disable_transform`) and the scene knows where the default camera stands: on the frame's positive b axis. No mushroom tree, evergreen, twiggy tree, marsh tree or hutch stands within 30 degrees of that line up to 11.5 units from the stone, so none covers the stone or the player waking up on it. The village's path has a fixed side, so half the villages are mirrored. A player who turns the camera sees the scene from another side, as anywhere.

### What the playtest changed

A playtest on 2026-12-20 looked at a blue shrine built by the rules above. Three things changed.

1. **Trees stamped on the platform.** Three trees stood exactly on the corner tips of the wood floor: trunks growing out of floorboards, two of them stacking into one column from the default camera and covering the stone and a pig head. Now none stands on the floor. One stands just off a corner; the other two stand 6.8 to 8 units out, one on each side of it, 75 to 165 degrees round from it and at least 15 degrees from being mirror images.
2. **The first torch was hard to find.** Small dark plants, half behind the tree caps, around any one of three trees. Now they grow under the tree by the platform, and one `flower_cave` grows there too, 0.6 to 0.95 from the trunk, inside even the smallest tree's light so it turns on. The flower is a marker, not a light the layout relies on.
3. **A bald square.** The cave's own stalagmites started about 12 units out, with a dozen small plants in between. The outer band now holds the biome's growth (see "What makes it one scene"). This reverses one earlier rejection: mushroom caps were out as free food; they are back, in their own colour's shrine only, because the reserved square removes the caps that would have grown there.

### What the biome check changed

A check on 2026-12-20 set what each cave room grows (`map/rooms/cave/*.lua`) against what the scenes placed there. Four things changed.

1. **The task picked the scene, and a task mixes rooms.** MudCave has bat-cave background rooms, SpiderLand a bat room and a marsh, the rabbit and spider war a hutch room. A stone in a bat room of a mud task got a bulb bed or a green shrine; one in SpiderLand's bat room could get a light shaft. Now the room picks (see Room lists), at placement, when the node's id gives the room. The task's pick stands only for a room that isn't listed.
2. **Mushroom shrines where no mushroom grows.** Rocky, bat-cave and stalagmite rooms need a light at night and can't take a shaft (bats roost in it), so they got a three-tree shrine with caps and ferns, in rooms that grow rock and nothing else. Now they get the least fungus that still gives light: one `mushtree_small` just off a corner of the wood floor, 1 or 2 Light Flowers in its light, 3 torches' worth of plants, and the room's own boulders or stalagmites. `shrine_red_rocky` is gone. The mud scenes use the same single tree, which also moved off the wood floor's corner.
3. **Dressing followed the preset, not the room.** Every shrine and meadow had ferns; the blue and red forests and the forest sinkhole grow none. Each preset now holds only what its room grows, and the rooms that differ got their own preset (`meadow_reeds`, `clearing`, `mud_ferns`, `mud_spires`, the lone-tree scenes).
4. **A round band in a square lot.** Dressing stopped 10.5 units from the stone while the square's corners reach 15, and a far piece of dressing could enlarge the square. Now the scene's needed items size the square and the dressing fills it, corners included. A full scene is 5×5 in about 4 builds in 10 (it was about one meadow in eight), and the village is 7×7 in 2 builds in 10 (it was 7).

### Shared layout rules

- **Axes.** The pig heads stand on the layout's axes, 4 units out; the wood floor's corners are on the diagonals. A shrine's tree by the platform, or a lone tree, stands off one corner.
- **Nothing on the wood floor.** Plants and decor keep outside a square 4.6 units from the stone each way, which holds the wood floor and the pig heads. Lights are the exception: the shaft is on the stone, and a shrine's near tree or a lone tree stands just off a corner with its Light Flowers beside it, off the floorboards.
- **Mushroom trees keep apart.** 2.5 units between any two, the blue shrine's extra ones included.
- **The red shrine has more air** (`airy`, `Presets.AIRY`; since 2026-12-27, after its plants, trees and rocks looked clumped together in game). In its full form trees stand 5 units apart, the lit plants 1.4 apart and 1.2 from their tree's trunk (still inside its light plus 0.8), other plants 2.6 from any trunk, and trees and rocks 1.6 from the rest of the dressing. A thick red room gets 5 or 6 trees in all, about what it grows, instead of 7. The compact form is unchanged.
- **Picking at the edge is safe.** Entering light stops Charlie; leaving it starts a fresh 5 to 10 s timer. Grass and saplings take a 1 s long action to pick (`SGwilson.lua`, `dolongaction`). A plant up to about 0.8 units past the light's edge is still a safe pick.
- **Spacing.** Plants at least 0.75 apart, placed at random and retried until every plant fits. The village's garden beds are the one lattice.
- **Placed grass is safe.** Only transplanted grass can turn into grass gekkos (`prefabs/grass.lua:163-176`).
- **Blockers.** Boulders (`rock_flintless` and its smaller forms) and stalagmites have a collision radius of 1, so they keep 2.05 units from each other and 1 unit clear of everything a player picks: the torch plants, Light Flowers and mushroom caps.
- **Big trees keep apart.** Evergreens, twiggy trees, the marsh tree and the hutch keep 1.6 units from each other.
- **Decor is optional.** Each decor piece looks for a free spot inside the reserved square; if there is none it is left out, and a cluster whose first piece finds no spot is left out whole. Plants and lights are never left out.
- **Decor follows the world's swaps.** `twiggytree` is placed only if `PrefabSwaps.IsPrefabInactive("twiggytree")` is false; otherwise the preset uses `evergreen`. At most 2 twiggy trees per scene.

### Density by room

Added 2026-12-25. One scene serves rooms that grow very different amounts: on the 20 tiles the dressing has, BlueMushForest grows about 11 trees and BlueMushMeadow under 2. The dressing's counts follow the room where it differs much from the preset's usual list (`rooms` in `presets.lua`); trees stop short of the room's own number because they keep 2.5 units apart and out of the camera's view. Bones lie only in the two blue rooms that grow them. With biome matching off, every scene uses its usual list.

| Preset | Room | Dressing there |
|---|---|---|
| `shrine_blue` | BGBlueMush, BlueMushForest | 5 to 8 trees, 1 to 2 caps |
| | BlueMushMeadow | 1 to 2 trees, 3 to 5 caps |
| | BlueSpiderForest | 2 to 4 trees, 2 to 4 caps, bones |
| | DropperDesolation | 1 tree, 1 to 2 caps, bones |
| `shrine_red` | BGRedMush, RedMushForest | 2 to 3 trees, 1 to 2 caps |
| | RedSpiderForest | 1 to 2 trees, 1 to 2 stalagmites, 1 to 2 caps |
| | StalagmiteForest | 3 to 5 stalagmites, 1 to 2 caps |
| `shrine_green` | GreenMushForest | 3 to 5 trees, 2 to 4 ferns, 1 to 2 caps |
| | GreenMushPonds | 1 to 3 trees, 2 to 5 ferns, 1 to 2 caps |
| `lone_spill` | SpillagmiteForest | 4 to 6 stalagmites |

### Presets

Three templates, each with room variants. t = torches rolled (3 or 4; always 3 in the five barren lone-tree scenes); every preset places 2t grass tufts and 2t saplings, 2 of each in one group in the light and the rest around the stone.

| Template | Preset | Light | Dressing, in clusters, inside the reserved square | Lit at cave night | Weight |
|---|---|---|---|---|---|
| Meadow | `meadow` | `cavelight` (r 5) on the stone | 5 to 8 `cave_fern`, 1 `evergreen` or `twiggytree` | no (full moon yes) | 1 |
| | `meadow_forest` | `cavelight` on the stone | 5 to 7 `evergreen` or `twiggytree` in copses of 2 or 3 | no (full moon yes) | 1 |
| | `meadow_swamp` | `cavelight` on the stone | 4 to 6 `reeds` in one stand or two, 1 to 2 `marsh_tree` | no (full moon yes) | 1 |
| | `meadow_reeds` | `cavelight` on the stone | 5 to 8 `reeds`, 1 `evergreen` or `twiggytree` | no (full moon yes) | 1 |
| | `clearing` | `cavelight` on the stone | none | no (full moon yes) | 1 |
| | `meadow_village` | `cavelight` on the stone | 5 to 8 `cave_fern`; two garden beds and 1 `rabbithouse` (see Village) | no (full moon yes) | 1 |
| | `fumarole_oasis` | `cavelight` on the stone | 5 to 8 `cave_fern_withered`; 1 to 2 `flower_cave_withered` at the beam's edge | no (full moon yes) | 1 |
| Shrine | `shrine_blue` | 3 `mushtree_tall` (r 1.5): one off a corner of the wood floor with 1 `flower_cave`, two further out | 2 to 3 more `mushtree_tall`, 2 to 4 `blue_mushroom` (see Density by room) | yes | 2 |
| | `shrine_red` | 3 `mushtree_medium` (r 1.25), placed the same way, 1 `flower_cave` | 2 to 4 stalagmites (`stalagmite` / `_med` / `_low`), 2 to 4 `red_mushroom` | yes | 2 |
| | `shrine_green` | 3 `mushtree_small` (r 1), placed the same way, 1 `flower_cave` | 6 to 9 `cave_fern`, 2 to 4 `green_mushroom` | yes | 2 |
| Lone tree, barren rooms (3 torches) | `lone` | 1 `mushtree_small` off a corner of the wood floor, 1 to 2 `flower_cave` in its light | none | yes | 2 |
| | `lone_rocky` | the same | 2 to 4 boulders (`rock_flintless` / `_med` / `_low`) | yes | 2 |
| | `lone_bats` | the same | 2 to 4 tall stalagmites (`stalagmite_tall` / `_med` / `_low`) | yes | 2 |
| | `lone_bats_ferny` | the same | 1 to 2 tall stalagmites, 2 to 4 `cave_fern` | yes | 2 |
| | `lone_spill` | the same | 2 to 4 stalagmites (`stalagmite` / `_med` / `_low`) | yes | 2 |
| Lone tree, mud | `bulb_bed` | 1 `mushtree_small` off a corner, 3 to 4 `flower_cave` in its light | 1 to 3 `cave_fern`, 1 tall stalagmite | yes | 2 |
| | `mud_ferns` | 1 `mushtree_small` off a corner, 1 to 2 `flower_cave` | 5 to 8 `cave_fern`, 1 to 2 tall stalagmites | yes | 2 |
| | `mud_spires` | the same | 2 to 4 tall stalagmites, 2 to 4 `cave_fern` | yes | 2 |

A withered Light Flower, once lit, glows about 20 s (r 2, peak 2.66) and recharges about 200 s (`flower_cave.lua:471-486`, `TUNING.FLOWER_CAVE_WITHERED_*`); it sits at the beam's edge, about 5 units from the stone.

All prefabs exist in the game scripts and grow in some cave room (`map/rooms/cave/*.lua`). What a scene holds that its room doesn't grow is the least that gives a torch and a light: grass and saplings where none grow (every room outside the sinkholes, the rabbit towns and the green forest), the one `mushtree_small` outside the mushroom forests, its Light Flowers outside the mud, and the Fumarole Oasis's light shaft. Loose twigs in twiggy worlds are the one ground item the mod places, because vanilla does the same in those worlds.

**The lone tree and its flowers.** Every Light Flower stands 0.6 to 0.95 from the trunk, inside the tree's light, so each one turns on when placed and again after every recharge. Each flower rolls its own on and recharge times (about 100 s on, about 115 s recharging, `flower_cave.lua:135-138,160-172`), so several start in step and drift apart. At worst every flower is dark at once and only the tree's circle is lit. That is why the first torch's plants are placed by the tree's light alone, within 1.8 of the trunk (see Reaching the light for the measured light). The light measured 0.5 to 1 unit from a small tree is .76 to .64, far above the flower's .075; a flower turning on there hasn't been watched in game.

**What the rework dropped.** The first version had 15 presets; a world has 2 Caves stones by default, and all 15 shared one outline. Gone: the small-shaft presets as full layouts (a 2.5-unit beam can only hold a dense clump), the drawn shapes (Lit Path, Two Banks, Fairy Ring), Stone Clearing, and double and triple Light Flowers (their 6-unit flare pushed the bulb bed 13 units out).

### Village

`meadow_village` is the meadow told as a bunnyman's garden, so that a planted patch has a reason to be there.

- **Beds.** 2 torches' worth stand in two beds 7 to 8 units from the stone, on one diagonal: 4 grass tufts on one side of the path, 4 saplings on the other, each bed 2 rows of 2, 1.1 apart with a little jitter. They are outside the beam. The lit group and any remaining plants grow as in every other scene; with 3 torches the beds and the lit group are all of them. The path runs between the beds from the stone to the hutch, 16.5 units long; plants outside the beds, dressing and twiggy trees keep 1.5 units off its centre line.
- **Hutch.** One `rabbithouse` at the end of the path, 17 to 17.5 units from the stone, outside the beam. A bunnyman targets a monster within 16 units (`PIG_TARGET_DIST`), so one standing at its door can't target a Webber at the stone; it was 12 units out until the review. The hutch is the one needed piece past 10.5 units, so the full village reserves a 6×6 or 7×7 tile square. It gives no light of its own (`prefabs/rabbithouse.lua`).
- **Where.** The RabbitTown and RabbitCity tasks only, and within them only a room whose own contents include hutches (RabbitArea, RabbitTown, RabbitCity, RabbitSinkhole; `map/rooms/cave/rabbits.lua`), where it is one of two scenes with the plain meadow. In their other rooms the stone gets that room's scene. A bunnyman attacks anything with the `monster` tag (Webber) within 16 units and anyone carrying meat within 8 (`prefabs/bunnyman.lua`, `NormalRetargetFn`); a revived player has an empty inventory, a revived Webber does not get that pass. So the mod adds a hutch only where that risk already exists, and never in RabbitSpiderWar (its hutch room gets the plain meadow), with matching off, or as a fallback. Distance is no guarantee: a bunnyman wanders from its hutch.
- **World settings.** With the world's Rabbit Hutches setting (`bunnymen`) on None, the village is out and the stone gets a plain meadow.
- **Compact form.** The plain compact meadow: no hutch, no beds.
- **Twiggy worlds.** The sapling bed becomes a bed of loose twigs, as everywhere else. [Not seen in game; a lattice of loose twigs may read as dropped items, not a garden.]

This is the one exception to "nothing that spawns creatures". Bunnymen also drop carrots and meat when killed; that is accepted here because the towns are already full of them.

### Room lists

The room the stone landed in picks the list (`map/rooms/cave/*.lua`); a list of several is a weighted draw.

| Rooms | What they grow | Presets |
|---|---|---|
| BatsAndRocky, BatsAndSlurtles, RockyHatchingGrounds, RockyPlains, SlurtleCanyon, BGRockyCaveRoom | boulders, no plants | `lone_rocky` |
| BatCave, BattyCave, BGBatCaveRoom | tall stalagmites, guano | `lone_bats` |
| FernyBatCave | the same, and ferns | `lone_bats_ferny` |
| SpidersAndBats, SpillagmiteForest, DropperCanyon, StalagmitesAndLights, ThuleciteDebris, BGSpillagmiteRoom | short stalagmites | `lone_spill` |
| LightPlantField, WormPlantField | Light Flowers | `bulb_bed` |
| FernGully, MudWithRabbit | ferns | `mud_ferns` |
| SlurtlePlains, BGMud | tall stalagmites | `mud_spires` |
| BGBlueMush, BlueMushForest, BlueMushMeadow, BlueSpiderForest, DropperDesolation | blue mushroom trees and caps, no ferns | `shrine_blue` |
| BGRedMush, RedMushForest, RedMushPillars, RedSpiderForest, StalagmiteForest, SpillagmiteMeadow | red mushroom trees and caps, stalagmites, no ferns | `shrine_red` |
| BGGreenMush, GreenMushForest, GreenMushMeadow, GreenMushNoise, GreenMushPonds | green mushroom trees and caps, ferns | `shrine_green` |
| GreenMushSinkhole, GreenMushRabbits | the same, and grass, saplings, evergreens, sinkhole lights | `shrine_green`, `meadow` |
| FungusNoiseForest, FungusNoiseMeadow | all three colours | `shrine_blue`, `shrine_red`, `shrine_green` |
| BGSinkhole, SparseSinkholes, SinkholeCopses, SinkholeOasis, SpiderIncursion | grass, saplings, ferns, evergreens, sinkhole lights | `meadow` |
| SinkholeForest | evergreens, no ferns | `meadow_forest` |
| GrasslandSinkhole | grass only | `clearing` |
| SinkholeSwamp, BGSinkholeSwamp, BGSinkholeSwampRoom, TentacleMud, TentaclesAndTrees, DarkSwamp | reeds, marsh trees | `meadow_swamp` |
| SpiderSinkholeMarsh | reeds, evergreens | `meadow_reeds` |
| RabbitArea, RabbitTown, RabbitCity, RabbitSinkhole | hutches | `meadow_village` (RabbitTown and RabbitCity tasks only), `meadow` |

A room that isn't listed (a mod's, a future update's, the fumarole's) keeps the pick made for its task (`map/tasksets/caves.lua:91-93`):

| Biome | Tasks | Presets |
|---|---|---|
| Mud | MudWorld, MudCave, MudLights, MudPit | `mud_ferns`, `mud_spires` |
| Red forest | RedForest | `shrine_red` |
| Green forest | GreenForest | `shrine_green` |
| Blue forest | BlueForest | `shrine_blue` |
| Mixed fungus | FungalNoiseForest, FungalNoiseMeadow | `shrine_blue`, `shrine_red`, `shrine_green` |
| Sinkhole | UndergroundForest, PleasantSinkhole | `meadow` |
| Spider sinkhole | SpiderLand | `lone` |
| Swamp | SwampySinkhole, CaveSwamp | `meadow_swamp` |
| Rabbit towns and the war | RabbitTown, RabbitCity, RabbitSpiderWar | `meadow` |
| Spillagmite | SpillagmiteCaverns | `lone_spill` |
| Rocky | RockyLand | `lone_rocky` |
| Bat caves | BigBatCave, BatCloister | `lone_bats` |
| Fumarole | CentipedeCaveTask | `fumarole_oasis`, in a node the mod picks (see Fumarole) |
| Any other task (mods, future updates) | | `lone`; `clearing` if the world's mushroom trees are set low |

With biome matching off, the room isn't looked at: a stone draws from `meadow`, `meadow_forest`, `meadow_swamp`, `shrine_blue`, `shrine_red`, `shrine_green` and `bulb_bed`.

Rocky, bat-cave and stalagmite rooms get no light shaft: bats from the bat caves would roost in it and come out at cave day, the only time a shaft is lit (`map/rooms/cave/bats.lua`, `map/tasks/caves.lua`). They get the lone tree, which is also lit at night. SpiderLand's rooms differ too much for one task scene (a sinkhole, a marsh, a bat room), so each is listed by room and the task falls back to the plain lone tree. A mushroom forest draws only its own colour's shrine; the variety comes from the plant roll and placement. Sinkhole, swamp and rabbit stones have no night-lit preset; that follows the decision on dark nights. Any shaft can still draw bats from within 40 units, as in vanilla.

**Fumarole.** The fumarole is a single task, so it holds at most one stone, as in vanilla. Vanilla picks the stone's node at random and can put it in the CentipedeNest room, which holds the shadow centipede's spawner (`map/rooms/cave/vents.lua:103-108`). For the Fumarole Oasis the mod picks the node instead; any other stone that ends up in the fumarole (biome matching off, or the oasis's light turned off) keeps vanilla's choice. It wraps `Story:InsertAdditionalSetPieces`:

- **Install.** `map/storygen` loads after `modworldgenmain.lua` runs (`worldgen_main.lua:147`, `forest_map.lua:494`), so the mod calls `GLOBAL.require("map/storygen")` first (worldgen only), then wraps the global `Story` class.
- **Call shapes.** The method is called with and without `task_nodes` (`storygen.lua:93,810,838`); the wrap uses `task_nodes or self.rootNode:GetChildren()` and forwards `task_nodes` unchanged.
- **No mutation.** The task graph shares the level task's `set_pieces` table, and a failed generation retries with the same tasks without rerunning `ChooseSetPieces` (`storygen.lua:1285`, `network.lua:46`, `worldgen_main.lua:404-422`). So the wrap never edits that list: for the original call it swaps in a copy without the oasis entry and restores the original afterwards.
- **Node choice.** After the original runs, the wrap places the oasis itself (`countstaticlayouts`) in the first non-entrance node from this order: a background filler node (`data.type == NODE_TYPE.Background`, named `"background"`), then a node whose `data.name` is VentsRoom, RockTreeRoom or VentsRoom_exit, then any node vanilla would accept. The stone always lands somewhere, and in the nest only when nothing else exists. `restrict_to` isn't usable for this (see facts).

- **Turf.** The oasis stands on sinkhole turf (`SINKHOLE`), the floor vanilla's own grassy light-shaft rooms have, so it reads as a pocket of the surface in the vents. Painted: the eight tiles along the sides of the wood floor, every tile a living plant stands on, and the tiles joining those to the stone. The patch surrounds the wood floor and is joined by it: a corner nothing grows on stays bare. The outline follows the plants, so it differs per stone and is never the full square; the withered rim keeps mostly to bare vent floor.

With a shadow rift active, vent rocks seed miasma that spreads up to 12 units from a vent (`prefabs/cave_vents.lua:179-229`, `components/miasmamanager.lua:243-277`) and slows the player to 40%. The oasis's beam falls on the stone, so a revived player wakes up in the light with the first torch's plants beside the wood floor; miasma slows only the walk out to the rest. Vent mites can still spawn near players, as in vanilla. No bats live in vent rooms, but a bat within 40 units in a neighbouring task can still use the shaft.

**Rejected for this mod:** `fireflies`, `wormlight_plant` (a second light source that glows on its own); `lightflier_flower`, `cavelightmoon`, `mushtree_moon` (lunar only); `marsh_bush` (thorns hurt at 50 health); berry bushes, carrots, cave bananas, lichen (free food); mushroom caps outside their own colour's shrine (free food; they were out everywhere until the 2026-12-20 playtest, see "What the playtest changed"; a raw red cap costs 20 health, which a player revived at 50 should know, as anywhere in the red forest); anything that spawns creatures (spider holes and dens, slurtle holes, bat caves, tentacles, ponds); `fissure` (shadow creatures); `flint`, `rocks`, `goldnugget`, `boneshard` (ground items, flint is a tool shortcut). Light Flowers drop a `lightbulb` when picked; that's vanilla behaviour of the plant and stays. A rabbit house is allowed in one place only, the village preset (see Village).

## Options

One server option per feature:

- **Charlie waits for wake-up** (`charlie_waits`): on (default) / off.
- **Wake-up leeway** (`wakeup_leeway`): 0 / 0.2 (default) / 0.5 / 1 s.
- **Lucky surroundings** (`surroundings`): on (default) / off. Takes effect at world generation only.
- **No tentacles nearby** (`clear_tentacles`): on (default) / off.
- **No nests nearby** (`clear_nests`): on (default) / off. Takes effect at world generation only.
- **Match the room** (`match_biome`): on (default) / off: `meadow`, `meadow_forest`, `meadow_swamp`, one of the three shrines or `bulb_bed`, wherever the stone is, same weights.

## Links

None.

## Open questions

1. Footprint. A full preset needs a 5×5 or 6×6 tile square (the village 6×6 or 7×7), a compact one 4×4, against the vanilla piece's 2×2. Generate test worlds and count how often each step of the fallback runs. Also check whether the reserved square looks bare, and whether `ReserveSpace` (engine code, not in the scripts) can reserve tiles that are cave wall or void; if it can, plants could land off the walkable ground. Two seeds to look for: one where the reservation succeeds but the stone lands off land (do leftover entities or reserved tiles crowd out the retry?), and one where the stone is added but a later terrain pass removes it (does the success check fire too early?).
2. In-game checks before release: wake-up animation length, the light shaft's real lit radius, and that a `mushtree_small` keeps its Light Flowers lit. The mushroom trees' lit radius is measured (2026-12-21, dedicated server at cave night, one tree alone in the dark): a player is in light out to about 2.9 units from a small tree, 3.3 from a medium one and 3.9 from a tall one, well past the nominal 1, 1.25 and 1.5. The same server couldn't show a flower turning on: with no player near, entities sleep and give no light.
3. Fumarole Oasis looks. It is the one preset whose grass and saplings don't grow in its biome (vent rooms hold vent rocks, rock trees, withered ferns and withered Light Flowers, `map/rooms/cave/vents.lua`). The withered rim is there to make it read as a pocket that survived. Since 2026-12-22 it also stands on its own turf. Check in a test world whether it looks natural enough.
4. The scenes after the 2026-12-20 changes haven't been seen in game: whether one small tree with boulders or stalagmites reads as part of a rocky or bat room, whether the blue shrine is too thin next to a blue forest room (the room grows about 19 trees in a square this size, the shrine 5 or 6), whether the dressing hides the reserved square, whether the Light Flower by the near tree turns on and marks the first torch, and whether the trees still cover the stone from the default camera. Earlier points, still open: Check that each reads as one place. Without painted turf, check whether the plants read as a ring and whether the reserved square looks bare next to the cave around it. Under a shaft the lit group sits in a band 1.15 units deep along one side of the wood floor, so it can come out as a short row; check that it reads as a tuft. Check that a real revived player can make the first torch before Charlie's first hit. Earlier note, now moot: that the turf patch looks grown and not like a painted square (tiles are 4 units, so the blob is coarse), that fungus turf under a shrine suits rocky and mud caves, and that the trees at the wood floor's corner leave the stone itself dark.
5. Other creatures in the scene. Tentacles and nests are handled (feature 3). Big Tentacles are not. Whether a nest just past the circle still bothers a revived player needs a playtest.
