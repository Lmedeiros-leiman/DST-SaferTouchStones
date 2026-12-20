# Safer Touch Stones: spec

**What:** in the Caves, a player who revives at a Touch Stone gets a fair start. Two features:

1. **Charlie waits for you to stand up.** Charlie's timer starts when the player regains control after the revive, plus 0.2 s, instead of during the wake-up animation.
2. **Lucky surroundings.** Every Touch Stone generates as one small scene: one light source on the stone, and enough grass tufts and saplings for a few torches, themed after the biome it landed in. Nothing glows that wouldn't glow anyway. It should read as a place that was always there, not as a mod.

**Status:** built. The first version ran in game on 2026-12-13 and its surroundings read as a stone with a separate clump of plants dropped next to it; feature 2's layouts were reworked the same day (see "What makes it one scene"). A layout review on 2026-12-14 found the first torch's plants spread across the wood floor, too many plants, plants on the village path, loose twigs strewn like dropped items and dressing scattered piece by piece; all five are fixed (see "What the review changed"). A playtest on 2026-12-20 showed a blue shrine as a wooden square on a cleared lot: trees stamped on the floor's corners, plants hard to find, and bare ground out to the cave's own growth; the trees moved off the floor, the first torch got a Light Flower and the outer band got the biome's own growth (see "What the playtest changed"). The scenes generate worlds without errors; that last change hasn't been looked at in game. Offline tests pass (`lua5.1 tests/run.lua`); the open questions at the end are the in-game and worldgen checks still to do.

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
| Light | One source per stone, on the stone: a light shaft that falls on the stone itself, or a small grove of mushroom trees around it (a tree can't stand on the stone, so one stands just off a corner of the wood floor and two further out), or 3 or 4 Light Flowers with one small mushroom tree that keeps them lit. The player wakes up in or next to the light. This reverses the first design, which kept the light 6 units or more away so the stone looked vanilla; in game that read as a stone with a patch dropped beside it. |
| Torch plants | Grass tufts and saplings only. The first torch's worth (2 of each) grows as one group in the light, so the player makes a torch without crossing the wood floor. The rest are scattered around the stone in small irregular groups, not planted in a patch or a ring: tufts and pairs at varied distances, on more than one side. Random amount per stone: 3 or 4 torches' worth, weighted 3 (70%), 4 (30%); that is 6 or 8 tufts and as many saplings. A torch burns 75 s in vanilla (`TORCH_FUEL = night_time * 1.25`), so 3 torches cover two players revived together with a spare. 5 was dropped: the review found the scenes over twice as dense as the game's own GrassySinkhole piece, and a dense scene reads as a farm. |
| Existing worlds | New worlds only. On an existing world the surroundings feature does nothing, and the mod's description says so. The Charlie fix works on any world. |
| Twigs in twiggy worlds | The loose twigs placed at generation are a one-time supply of t torches. They lie in groups of 2 or 3, one group beside a twiggy tree as if the tree had dropped them, never strewn one by one (that reads as a dead player's items). Afterwards an unchopped twiggy tree drops a twig without an axe when it cycles back to short (`prefabs/evergreens.lua:217-234`, at most 2 loose twigs within 8 units), so the stone keeps a slow axe-free trickle. At most 2 twiggy trees per scene. |
| Dark nights | Accepted. Light shafts give no light at cave night; a ghost can wait for cave day before reviving. |
| Weights | Presets lit at night (mushroom trees, bulbs) weigh 2, shaft presets weigh 1. |
| Biome | The preset matches the biome (task) the stone landed in. |
| Distance | None: the scene is centred on the stone. A shaft's centre is the stone. A shrine's nearest tree stands 6.3 to 6.8 units out, just off a corner of the wood floor, and its other two 6.8 to 8 units out; the bulb bed's tree stands 5.4 out. Until the 2026-12-20 playtest all three shrine trees stood on the floor's corners, 5.3 to 5.7 out. |
| Ground | No painted turf: the stone keeps its vanilla 2×2 wood floor and the biome's own floor stays everywhere else. The first reworks painted turf around the stone; with 4-unit tiles around a 2×2 wood floor it came out as a square border in a foreign colour (three playtest screenshots, 2026-12-13). |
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

**Tight spots get a compact version first.** Each preset also has a compact layout: 2 torches' worth of plants within 6.5 units and no decor. 3 torches' worth in that space packed 12 plants around the wood floor and read as a ring again. The shrines drop their third tree and keep two, the second past the opposite corner, with the Light Flower. A full layout reserves a 6×6 tile square (5×5 in about one meadow in eight, and in 1 to 3 shrines in 100); the village reserves 7×7 in about 7 builds in 10, for its hutch (see Village); every compact layout fits 4×4. The fallback order is full preset → compact preset, tried only when its square is smaller → vanilla stone. `ReserveSpace` reserves the whole square or nothing (`map/object_layout.lua:416`), but single entities that land on non-land tiles are still dropped (`map/graphnode.lua:238-244`, `map/forest_map.lua:891-901`), so a placed preset can lose a plant or two at a cliff edge.

**World settings win.** A preset leaves the biome lists before the pick if its light is set low: mushroom trees or light flowers at rare, uncommon or never, or sinkhole lights at never. A list left empty falls back to the "any other task" list, then to the vanilla stone; rocky and bat-cave tasks skip the shaft in that fallback and go straight to the vanilla stone. Grass and sapling settings below default trim plants as vanilla does, even under 3 torches.

**Twiggy worlds.** The `areas` function checks `PrefabSwaps.IsPrefabInactive("sapling")` and follows the world's roll instead of forcing saplings:

- Saplings active: 2t saplings, as in every preset.
- Twiggy world: 2t loose `twigs` in the sapling spots, the scattered ones in groups of 2 or 3. Entries from an `areas` function skip proxy resolution, so `ground_twigs` wouldn't become `twigs`, and a plain `twigs` entry escapes the sapling setting's cull. The mod applies the sapling setting's multiplier to the loose twigs itself. Plus 1 `twiggytree` 1.2 to 2.2 units from the centre of a twig group. The tree replaces no part of the guaranteed twig count. A preset's own big trees turn into twiggy trees too, up to 2 per scene; past that they stay `evergreen`.

Every preset has:

- one light source on the stone (see the Light decision),
- 1 torch's worth of grass tufts and saplings (2 of each) in one group in the light, so the player can pick them all while standing in it,
- the rest scattered around the stone (see below).

**Reaching the light.** In a shaft scene the player wakes up inside the beam (radius 5). The lit group stands by one side of the wood floor, 4.6 to 5.75 units from the stone, within 1.8 of a spot on that side. In a shrine the lit group stands under the tree by the platform, within its light plus 0.8, with one Light Flower in that light to mark the spot; the tree is 6.3 to 6.8 units away, a little over 1 s of running at `WILSON_RUN_SPEED = 6`; with feature 1 the player has at least 5.2 s. The flower glows about half the time (about 100 s on, 115 s recharging), so the group is placed by the tree's light alone and the flower is only a marker. In the bulb bed the group stands within 1.8 of the small tree. The 4 plants of the group are 3.4 units apart at most on average (the review measured over 9 units in 88 to 95% of the old layouts). A shaft is dark at cave night (see Dark nights).

### Feature 3: no tentacles nearby

Swamp rooms scatter tentacles on their own, and some land in or next to a stone's scene: the first test world had two, 12 and 14 units from a swamp stone. A tentacle is hidden until it strikes and reaches 4 units (`tuning.lua`, `TENTACLE_ATTACK_DIST`).

- When a Caves world loads, every `tentacle` within **16 units** of a Touch Stone is moved straight out, along its own bearing from the stone, to 17 units. 16 covers the scene (plants and dressing reach 10.5 units) plus the tentacle's 4-unit reach, with 1.5 to spare. The village's hutch, 17 units out, is outside the circle.
- If that point is not ground, or lies within 16 units of another Touch Stone, the 17-unit ring is searched in 15° steps to both sides, nearest first. A tentacle with no ground anywhere on the ring is removed.
- It is a runtime step, not world generation, so it also works on worlds made before the mod. Tentacles never move, so after the first load there is nothing left to do.
- Only the `tentacle` prefab. Big Tentacles (`tentacle_pillar`) stay where they are: they are visible, and they are one end of a tunnel.

### What makes it one scene

The first version put the light 6 to 10 units out, every plant in a tight disc inside it, and nothing else: in game that is a stone, bare cave floor, and a clump. Two reworks later the rules are these.

- **Everything is centred on the stone.** The light is on it and the plants and dressing ring it.
- **The biome's floor stays.** Only the stone's wood floor is painted. The plants, light and dressing carry the scene.
- **The plants grow as the cave grows them.** Torch plants stand within 10.5 units of the stone (6.5 in the compact form), off the wood floor and clear of the pig heads. The lit torch's worth is one group in the light (see Reaching the light). The rest: grass grows in tufts of 2 or 3 and saplings alone or in pairs (loose twigs in twos and threes); no tuft of 1 is left over where a bigger one can take it. Each group gets a random direction and distance (even over the area, centres at least 3 apart), and its plants stand within 1.3 of its centre. The only rule on direction is that the groups don't all fall on one side. An earlier version put one plant per slice of the circle in a band 4 units wide; in game that read as a planted ring (playtest, 2026-12-13). Most plants are unlit: after the first torch the player walks out to them.
- **Dressing grows in clusters.** Ferns in clumps of 2 or 3, reeds in one stand or two, withered ferns in clumps of 2 to 4, bones in pairs, stalagmites in one group of 2 or 3 or two pairs, mushroom caps alone or in pairs, the forest meadow's trees in one copse. A cluster's first piece stands 5.5 to 10.2 units from the stone in any direction, the rest within 0.9 to 2.6 of it (per preset). Every piece stays within 10.5 units of the stone; only the village's hutch stands further out.
- **The outer band grows what the biome grows.** The layout reserves its whole square, 20 to 28 units wide, and the cave puts nothing of its own inside (`ReserveSpace`). A scene of small plants in that square reads as a cleared lot, so each preset fills the band from about 7 units out with the big and common things of its own rooms (`map/rooms/cave/*.lua`): more blue mushroom trees and blue caps in the blue shrine, red caps and stalagmites in the red, green caps and thick ferns in the green, tall stalagmites in the mud, more ferns in the meadows, a second marsh tree in the swamp. The fumarole stays bare: its rooms are.

### What the review changed

A layout review on 2026-12-14 sampled 3,000 layouts per preset. Fixed since:

1. **The first torch was spread over the whole platform.** Its 4 plants went wherever the light met the ring, often on opposite sides of the wood floor. Now they are one group (see Reaching the light).
2. **Too many plants.** 3 to 5 torches became 3 or 4, and the compact form 3 → 2 (see Torch plants).
3. **Plants on the village path,** in about 5% of layouts: the path rule applied to decor only. Plants outside the beds now keep off it too. The hutch moved from 12 to 17 units (see Village).
4. **Loose twigs strewn one by one,** and up to 5 twiggy trees in the forest meadow. Now in groups, one by a twiggy tree, at most 2 trees (see Twigs in twiggy worlds).
5. **Dressing scattered piece by piece.** Now in clusters (above).

### What the playtest changed

A playtest on 2026-12-20 looked at a blue shrine built by the rules above. Three things changed.

1. **Trees stamped on the platform.** Three trees stood exactly on the corner tips of the wood floor: trunks growing out of floorboards, two of them stacking into one column from the default camera and covering the stone and a pig head. Now none stands on the floor. One stands just off a corner; the other two stand 6.8 to 8 units out, one on each side of it, 75 to 165 degrees round from it and at least 15 degrees from being mirror images.
2. **The first torch was hard to find.** Small dark plants, half behind the tree caps, around any one of three trees. Now they grow under the tree by the platform, and one `flower_cave` grows there too, 0.6 to 0.95 from the trunk, inside even the smallest tree's light so it turns on. The flower is a marker, not a light the layout relies on.
3. **A bald square.** The cave's own stalagmites started about 12 units out, with a dozen small plants in between. The outer band now holds the biome's growth (see "What makes it one scene"). This reverses one earlier rejection: mushroom caps were out as free food; they are back, in their own colour's shrine only, because the reserved square removes the caps that would have grown there.

### Shared layout rules

- **Axes.** The pig heads stand on the layout's axes, 4 units out; the wood floor's corners are on the diagonals. A shrine's tree by the platform stands off one corner.
- **Nothing on the wood floor.** Plants and decor keep outside a square 4.6 units from the stone each way, which holds the wood floor and the pig heads. Lights are the exception: the shaft is on the stone, a shrine's near tree and its Light Flower stand just off a corner (the flower outside the square), and the bulb bed's tree overlaps a corner.
- **Mushroom trees keep apart.** 2.5 units between any two, the outer band's included.
- **Picking at the edge is safe.** Entering light stops Charlie; leaving it starts a fresh 5 to 10 s timer. Grass and saplings take a 1 s long action to pick (`SGwilson.lua`, `dolongaction`). A plant up to about 0.8 units past the light's edge is still a safe pick.
- **Spacing.** Plants at least 0.75 apart, placed at random and retried until every plant fits. The village's garden beds are the one lattice.
- **Placed grass is safe.** Only transplanted grass can turn into grass gekkos (`prefabs/grass.lua:163-176`).
- **Blockers.** Rocks and stalagmites have a collision radius of 1, so they keep 1 unit clear of everything a player picks: the torch plants, Light Flowers and mushroom caps.
- **Big trees keep apart.** Evergreens, twiggy trees, the marsh tree and the hutch keep 1.6 units from each other.
- **Decor is optional.** Each decor piece looks for a free spot; if there is none it is left out, and a cluster whose first piece finds no spot is left out whole. Plants and lights are never left out.
- **Decor follows the world's swaps.** `twiggytree` is placed only if `PrefabSwaps.IsPrefabInactive("twiggytree")` is false; otherwise the preset uses `evergreen`. At most 2 twiggy trees per scene.

### Presets

Three templates, each with biome variants. t = torches rolled (3 or 4); every preset places 2t grass tufts and 2t saplings, 2 of each in one group in the light and the rest around the stone.

| Template | Preset | Light | Dressing and outer band, in clusters, up to 10.5 units from the stone | Lit at cave night | Weight |
|---|---|---|---|---|---|
| Meadow | `meadow` | `cavelight` (r 5) on the stone | 5 to 8 `cave_fern`, 1 `evergreen` or `twiggytree` | no (full moon yes) | 1 |
| | `meadow_forest` | `cavelight` on the stone | 5 to 8 `cave_fern`, a copse of 2 to 3 `evergreen` or `twiggytree` | no (full moon yes) | 1 |
| | `meadow_swamp` | `cavelight` on the stone | 4 to 6 `reeds` in one stand or two, 1 to 2 `marsh_tree` | no (full moon yes) | 1 |
| | `meadow_village` | `cavelight` on the stone | 5 to 8 `cave_fern`; two garden beds and 1 `rabbithouse` (see Village) | no (full moon yes) | 1 |
| | `fumarole_oasis` | `cavelight` on the stone | 5 to 8 `cave_fern_withered`; 1 to 2 `flower_cave_withered` at the beam's edge | no (full moon yes) | 1 |
| Shrine | `shrine_blue` | 3 `mushtree_tall` (r 1.5): one off a corner of the wood floor with 1 `flower_cave`, two further out | 2 to 3 more `mushtree_tall` 8.5 to 10.2 units out, 5 to 8 `cave_fern`, 2 to 4 `blue_mushroom`, 1 to 2 `houndbone` | yes | 2 |
| | `shrine_red`, `shrine_red_rocky` | 3 `mushtree_medium` (r 1.25), placed the same way, 1 `flower_cave` | 2 to 4 stalagmites (`stalagmite` / `_med`; rocky: `stalagmite_tall` / `_tall_med`), 3 to 6 `cave_fern`, 2 to 4 `red_mushroom` | yes | 2 |
| | `shrine_green` | 3 `mushtree_small` (r 1), placed the same way, 1 `flower_cave` | 6 to 9 `cave_fern`, 2 to 4 `green_mushroom` | yes | 2 |
| Bulb bed | `bulb_bed` | 1 `mushtree_small` at one corner with 3 to 4 `flower_cave` on its outer side | 2 to 3 tall stalagmites (`stalagmite_tall` / `_med` / `_low`), 3 to 6 `cave_fern` | the tree, yes | 2 |


A withered Light Flower, once lit, glows about 20 s (r 2, peak 2.66) and recharges about 200 s (`flower_cave.lua:471-486`, `TUNING.FLOWER_CAVE_WITHERED_*`); it sits at the beam's edge, about 5 units from the stone.

All prefabs exist in the game scripts and grow in some cave room (`map/rooms/cave/*.lua`). Two exceptions: `mushtree_small` doesn't grow in mud rooms, and the bulb bed needs it there to stay lit; and the Fumarole Oasis puts a light shaft, grass and saplings in the fumarole, where none grow. Loose twigs in twiggy worlds are the one ground item the mod places, because vanilla does the same in those worlds.

**Bulb bed.** Every bulb sits inside the tree's light radius (1), so each one turns on when placed and again after every recharge. Each bulb rolls its own on and recharge times (about 100 s on, about 115 s recharging, `flower_cave.lua:135-138,160-172`), so they start in step and drift apart. At worst every bulb is dark at once and only the tree's circle is lit. That is why 2 torches' worth of plants sit within 1.8 of the tree (radius 1 plus the 0.8 edge band). Whether a trunk-adjacent bulb really reads as "in light" needs an in-game check.

**What the rework dropped.** The first version had 15 presets; a world has 2 Caves stones by default, and all 15 shared one outline. Gone: the small-shaft presets as full layouts (a 2.5-unit beam can only hold a dense clump; it survives as the meadows' compact form), the drawn shapes (Lit Path, Two Banks, Fairy Ring), Stone Clearing, and double and triple Light Flowers (their 6-unit flare pushed the bulb bed 13 units out).

### Village

`meadow_village` is the meadow told as a bunnyman's garden, so that a planted patch has a reason to be there.

- **Beds.** 2 torches' worth stand in two beds 7 to 8 units from the stone, on one diagonal: 4 grass tufts on one side of the path, 4 saplings on the other, each bed 2 rows of 2, 1.1 apart with a little jitter. They are outside the beam. The lit group and any remaining plants grow as in every other scene; with 3 torches the beds and the lit group are all of them. The path runs between the beds from the stone to the hutch, 16.5 units long; plants outside the beds, dressing and twiggy trees keep 1.5 units off its centre line.
- **Hutch.** One `rabbithouse` at the end of the path, 17 to 17.5 units from the stone, outside the beam. A bunnyman targets a monster within 16 units (`PIG_TARGET_DIST`), so one standing at its door can't target a Webber at the stone; it was 12 units out until the review. The hutch is the one piece past 10.5 units, so the full village reserves a 6×6 or 7×7 tile square. It gives no light of its own (`prefabs/rabbithouse.lua`).
- **Where.** The RabbitTown and RabbitCity tasks only, and within them only a room whose own contents include hutches (RabbitArea, RabbitTown, RabbitCity, RabbitSinkhole; `map/rooms/cave/rabbits.lua`). In their pit and background rooms the stone gets the plain meadow. A bunnyman attacks anything with the `monster` tag (Webber) within 16 units and anyone carrying meat within 8 (`prefabs/bunnyman.lua`, `NormalRetargetFn`); a revived player has an empty inventory, a revived Webber does not get that pass. So the mod adds a hutch only where that risk already exists, and never in RabbitSpiderWar, with matching off, or as a fallback. Distance is no guarantee: a bunnyman wanders from its hutch.
- **World settings.** With the world's Rabbit Hutches setting (`bunnymen`) on None, the village is out and the stone gets a plain meadow.
- **Compact form.** The plain compact meadow: no hutch, no beds.
- **Twiggy worlds.** The sapling bed becomes a bed of loose twigs, as everywhere else. [Not seen in game; a lattice of loose twigs may read as dropped items, not a garden.]

This is the one exception to "nothing that spawns creatures". Bunnymen also drop carrots and meat when killed; that is accepted here because the towns are already full of them.

### Biome lists

The stone's task (`map/tasksets/caves.lua:91-93`) picks the list. Background tiles from `map/tasks/caves.lua`.

| Biome | Tasks | Presets |
|---|---|---|
| Mud | MudWorld, MudCave, MudLights, MudPit | `bulb_bed`, `shrine_green` |
| Red forest | RedForest | `shrine_red` |
| Green forest | GreenForest | `shrine_green`, `meadow` |
| Blue forest | BlueForest | `shrine_blue` |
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

With a shadow rift active, vent rocks seed miasma that spreads up to 12 units from a vent (`prefabs/cave_vents.lua:179-229`, `components/miasmamanager.lua:243-277`) and slows the player to 40%. The oasis's beam falls on the stone, so a revived player wakes up in the light with the first torch's plants beside the wood floor; miasma slows only the walk out to the rest. Vent mites can still spawn near players, as in vanilla. No bats live in vent rooms, but a bat within 40 units in a neighbouring task can still use the shaft.

**Rejected for this mod:** `fireflies`, `wormlight_plant` (a second light source that glows on its own); `lightflier_flower`, `cavelightmoon`, `mushtree_moon` (lunar only); `marsh_bush` (thorns hurt at 50 health); berry bushes, carrots, cave bananas, lichen (free food); mushroom caps outside their own colour's shrine (free food; they were out everywhere until the 2026-12-20 playtest, see "What the playtest changed"; a raw red cap costs 20 health, which a player revived at 50 should know, as anywhere in the red forest); anything that spawns creatures (spider holes and dens, slurtle holes, bat caves, tentacles, ponds); `fissure` (shadow creatures); `flint`, `rocks`, `goldnugget`, `boneshard` (ground items, flint is a tool shortcut). Light Flowers drop a `lightbulb` when picked; that's vanilla behaviour of the plant and stays. A rabbit house is allowed in one place only, the village preset (see Village).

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

1. Footprint. A full preset needs a 5×5 or 6×6 tile square (the village 6×6 or 7×7), a compact one 4×4, against the vanilla piece's 2×2. Generate test worlds and count how often each step of the fallback runs. Also check whether the reserved square looks bare, and whether `ReserveSpace` (engine code, not in the scripts) can reserve tiles that are cave wall or void; if it can, plants could land off the walkable ground. Two seeds to look for: one where the reservation succeeds but the stone lands off land (do leftover entities or reserved tiles crowd out the retry?), and one where the stone is added but a later terrain pass removes it (does the success check fire too early?).
2. In-game checks before release: wake-up animation length, the real lit radius of each light (the light threshold is .075 and falloff .3 to .6, so the lit circle is likely below nominal), and that a `mushtree_small` keeps its bulbs lit.
3. Fumarole Oasis looks. It is the one preset whose grass and saplings don't grow in its biome (vent rooms hold vent rocks, rock trees, withered ferns and withered Light Flowers, `map/rooms/cave/vents.lua`). The withered rim is there to make it read as a pocket that survived. Check in a test world whether it looks natural enough.
4. The scenes after the 2026-12-20 changes haven't been seen in game: whether the outer band hides the reserved square, whether the Light Flower by the near tree turns on and marks the first torch, and whether the trees still cover the stone from the default camera. Earlier points, still open: Check that each reads as one place. Without painted turf, check whether the plants read as a ring and whether the reserved square looks bare next to the cave around it. Under a shaft the lit group sits in a band 1.15 units deep along one side of the wood floor, so it can come out as a short row; check that it reads as a tuft. Check that a real revived player can make the first torch before Charlie's first hit. Earlier note, now moot: that the turf patch looks grown and not like a painted square (tiles are 4 units, so the blob is coarse), that fungus turf under a shrine suits rocky and mud caves, and that the trees at the wood floor's corner leave the stone itself dark.
5. Other creatures in the scene. Tentacles are handled (feature 3). Spider dens, Big Tentacles and anything else a room spawns next to the stone are not; whether room spawns can land inside the reserved square is the same unknown as in question 1.
