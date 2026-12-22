# Editing Reconsecration

**v1.0.1** opens at the repository root. The complete project ZIP includes a Windows build and the earlier room-view game in Browser. Each edition stores its own progress. The Godot build reads and writes version 8 saves at `user://reconsecration-v8.json` and leaves previous versions untouched.

## Godot 4.8

Open project.godot and wait for import. The first pass generates local textures beside the five GLBs. Godot's import cache and those generated textures can be rebuilt from the committed assets. The .gdignore markers keep the large Blender files and earlier browser assets out of the import.

The following commands use a Godot 4.8 executable named godot. Run them in the directory containing project.godot. Install the matching official export templates to build the Windows executable. Create a build directory one level above the project first.

```sh
godot --headless --editor --import
godot --headless --script res://tests/controls.gd
godot --headless --script res://tests/field_arms.gd
godot --headless --script res://tests/broom_pose.gd
godot --headless --script res://tests/hand_pickup.gd
godot --headless --fixed-fps 30 --script res://tests/hand_reel.gd
godot --headless --script res://tests/playtest.gd
godot --headless --script res://tests/courtyard.gd
godot --headless --script res://tests/consecration.gd
godot --headless --script res://tests/shrine_menu.gd
godot --headless --script res://tests/knot.gd
godot --headless --script res://tests/coyote.gd
godot --headless --script res://tests/binding.gd
godot --headless --script res://tests/voice.gd
godot --headless --script res://tests/naddaha.gd
godot --headless --script res://tests/death_token.gd
godot --headless --script res://tests/catacombs.gd
godot --headless --script res://tests/crypt_wings.gd
godot --headless --script res://tests/crypt_robots.gd
godot --headless --script res://tests/nests.gd
godot --headless --script res://tests/wall_faces.gd
godot --headless --script res://tests/extra_wash.gd
godot --headless --script res://tests/new_repairs.gd
godot --headless --fixed-fps 120 --script res://tests/wall_stability.gd
godot --headless --script res://tests/warden_aim.gd
godot --headless --script res://tests/jump.gd
godot --headless --script res://tests/upper.gd
godot --headless --script res://tests/orchard.gd
godot --headless --script res://tests/restoration.gd
godot --headless --script res://tests/doors.gd
godot --headless --script res://tests/exterior_doors.gd
godot --headless --script res://tests/storage.gd
godot --headless --script res://tests/hauling.gd
godot --headless --script res://tests/robots.gd
godot --headless --script res://tests/robot_upgrades.gd
godot --headless --script res://tests/documents.gd
godot --headless --script res://tests/field.gd
godot --headless --script res://tests/motion.gd
godot --headless --script res://tests/throw.gd
godot --headless --script res://tests/survey.gd
godot --headless --script res://tests/smoke.gd
godot --headless --script res://tests/explore.gd
godot --headless --script res://tests/economy.gd
godot --headless --script res://tests/finds.gd
godot --headless --script res://tests/finds_ui.gd
godot --headless --script res://tests/hud.gd
godot --headless --export-release "Windows Desktop" ../build/Reconsecration.exe
```

The wall stability test checks 120 Hz movement against 60 Hz physics and samples all 50 wall faces before and after washing. For the rendered comparison, run `godot --resolution 640x360 --fixed-fps 60 --script res://tests/wall_stability.gd -- --pixels` with a Forward+ display. The test compares consecutive frames on two walls with temporal sampling enabled and disabled. The game uses FXAA and keeps its projection stationary.

The playtest check covers the day cycle, oil purchases and consumption, sack sorting and receipts, black wax and the bag highlight. The wall face check aims at all 50 survey points, checks that washing one face leaves the opposite side dirty and walks through the western choir arch. It checks the generated shelf boards before MultiMesh batching. For a visual check, stand at the end of a case in the Scriptorium and inspect the uprights while moving sideways.

The storage and door tests exercise all eight side-room locks. The exterior door test approaches each entrance from both sides and checks clearance for people, machines and debris. The exploration test uses movement keys and the real collision capsule to visit 114 clusters above ground. The catacomb tests cover the Grave Robber’s Key, two stairways and the three wings containing the remaining 18 clusters. The Windows executable embeds its game data. Include Licenses with redistributions.

## Debris and reconsecration

The floor simulation in scripts/motion.gd indexes pieces by their current positions in one-metre buckets. It advances awake objects at 120 Hz during normal play. The navigation grid reserves clearance along walls and furnishings. Contacts exchange momentum, then friction settles each prop. The save records the plan position and yaw of displaced pieces. Their original IDs link them to the same collection masks and rare finds. `throw_arc.gd` traces the airborne path of the piece in hand and returns it to the floor simulation on landing.

The single reconsecration meter counts 2,684 salvage IDs, 157 washes worth four points each and 36 repairs worth sixteen each. Completion is **3,888 points**. The Survey Bell checks accessible salvage, then grime and broken fixtures.

| Wash targets | IDs | Implementation |
| --- | --- | --- |
| 20 floor stains and 50 wall faces | 0–69 | `washing.gd` maps each survey point and approach. `wall_plan.gd` maps rooms and surface normals to individual faces. |
| 84 graves | 70–153 | `extra_wash.gd` matches the grave hulls in layout order. |
| 3 laundry sinks | 154–156 | The basins follow the grave IDs in south-to-north order. |

The original 34 wash IDs stay in place. The new wall faces occupy 34–69. On the ground floor, `ground_walls.gd` groups imported triangles by face, including the rear plaster of each passage. Check the depth bands against Blender after editing the shell or loose plaster. Upstairs, `upper.gd` splits the two faces of shared partitions into separate finish batches. `wall_finishes.gd` generates washed color and relief.

Keep `repair_plan.gd` in the same order as the sites in `repairs.gd`. The 22 glazing jobs include broken mirrors, transoms and boarded windows. Eight masonry jobs include four cemetery walks. Six woodwork jobs include the oak and walnut floors. `repair_meshes.gd` extracts affected faces from imported geometry. Keep that preparation ahead of the wall classification pass.

The restoration ledger records paid unlocks, reclaimed types, stock, pending shipments, parts, washes and repairs. A full set requires 12 lumber, 16 stone, 44 glass and 36 metal. The Warden takes 60 seconds for either a supply order or a dump trip. A supply order preserves cargo and credits stock upon return. Both trips suspend trading. The graveyard tree has four separate 120-second growth timers. Harvested fruit has unique cargo IDs and a separate sale count.

## Movable scenery and transport

The room and camp extraction passes split existing Blender mesh triangles into 116 separate pickups. Their ordering matches scripts/salvage.gd. There are 2,684 pickup IDs in all. New meshes use the original materials and UVs. The same ledger drives the inventory, storage and Warden quote.

A tied sack has one lead ID and up to five other IDs. The reticle and inventory use the same material counts. `salvage.gd` maps eligible types to lumber, stone, glass and metal. A bench reclaim removes matching pieces from every carried slot, promotes a surviving ID when needed and converts a lone survivor to loose cargo. The ledger validates reclaimed types against the original prices.

The three robot upgrade tracks live in `ledger.gd`. Each of the two paid ranks affects all owned units. A stock robot carries six pieces, collects at eight-second intervals and moves at 0.75 m/s. At full rank those values are ten, 4.5 seconds and 1.25 m/s. Each plans around locked rooms and the other unit. A robot starts working underground only after manual placement. Its work post persists across saves. A second navigation grid follows `crypt_plan.gd` through the three wings and both stairs. The robot crosses the sealed gate at the top, visits the Warden and returns by the same stair. Picking up a robot suspends its job and preserves its bin. Placement checks the first surface under the reticle against the current deck, distance, barriers and the other machine. Full bins and partial loads with no reachable work trigger a delivery, using the shared lift when needed. The Warden accepts only what fits. A partial delivery leaves the remainder aboard the robot. An emptied unit returns to the work site. Cleanup credit applies when the player unloads a bin or the Warden buys its contents. `voyage.gd` stores remaining trip time and cargo space.

The pew nest uses a seat-height hull with separate arms and back, so the reticle can reach it. The camp extraction keeps the supported twig and shell groups. Candles and spent tapers use black wax. `loose.gd` applies the softer amber edge shader to tied sacks and rubbish sacks.

[Document authoring](Documents.md) covers the catalogue and discovery screen. The [progression map](Knot.md) tracks locks, page locations and the rules for each puzzle. Keep the diagrams and the route test in sync when adding a spirit.

The last key sits below the Music Room warning (`death_token`). At load, `bell_extension.gd` extends the casting hall east by nine metres. Keep the collision bounds, map, saved item limits, wall wash and Ruqyah page aligned with the second bay. The original shell anchors the animated blood in `bell_eye.gd`. The curse uses the great bell’s clapper and pauses with the game. The apparition and timing live in `bell_apparition.gd` and `death_token.gd`. Walking and jumping count during the watch. Turning the camera is safe.

A completed wash saves `restore.bell_clean`. Missing flags on older saves default to a cursed bell. The eye is independent of the 3,888 restoration points. Full reconsecration requires clearing it, releasing El Naddaha and finishing the original restoration and deliveries.

The one-time conversation lives in `assets/coyote.json`. Its last line triggers a separate save before the altar sheet appears. The four `nile_*` IDs in `assets/nile.json` gate actions through `ledger.informed`. The altar dossier and Bell Chamber manuscript contain the author’s text. Finding `nile_funeral` teaches `ruqyah` and unlocks the rite at the bier.

The two consecration prayers are New Christian Order adaptations for the game. The water rite is fictional. Collecting `nile_oil` or `nile_water` adds the corresponding prayer to the prayer book and shrine. Older saves recover these prayers from the IDs of previously collected sheets. Keep the author’s recipe prose separate from the prayers.

The east workbench always shows the **Recipes** tab. List only discovered recipes, each with its full prayer. The blessing automatically includes the recipe prayer and any additional prayers the player selects. The water recipe takes one portion each of consecrated rock salt, consecrated sidr leaves and consecrated water. The whole bowl then needs its own blessing. Closing the offering list leaves the mixed bowl in the pouch for later.

The v8 `rites.nile` section stores the deal, cotton, ear slot and cistern stage. The archive stores discovered IDs. On the first load of an older courtyard build the game keeps a `.pre-cistern` copy. If interrupted while hauling, the load returns to the winch when the player returns to the trailer.

## Equipment and interactions

A fresh left click on the Warden queues a cargo sale. The next physics tick checks aim and range again. Held broom strokes stay separate from deposits. E opens his shop with the cargo intact. The controller routes other mouse actions through the selected item. The wheel and inventory cards use the same saved list of five tool IDs. The saved wheel filter uses one bit per tool ID. Scrolling skips unavailable and excluded entries, while direct selection still checks ownership. Menu entry and tool changes release pending clicks. The backpack and left-hand lantern are independent of that selection. `field_arms.gd` poses the gloves and sleeves relative to the equipped models. The shared glove uses two blend shapes. Grasp wraps a shaft at an angle, and Cup opposes the thumb to the four fingertips around a lemon. The first-person reach in `hand_pickup.gd` projects the selected item onto the player's line of sight and attaches the visible model at contact. Inventory changes still occur on input. Use `godot --fixed-fps 30 --resolution 960x540 --script res://tests/hand_reel.gd -- --frames frames` with a display to capture both actions. World actions use the E interaction path. A directly targeted drawer, chest, find or door has priority over the Warden’s trading range.

Eight interior pairs start closed and locked. The order and the hiding places are in scripts/storage_plan.gd. The navigation graph keeps routes through closed doors so the compass can lead the player up to the threshold. The leaves stop the player, sight lines and moving debris. An assigned Warden can pass a door on his route once the player has the key.

The two exterior pairs have separate flags in `ledger.entrances`. Their oak panels, ironwork and brass pulls come from `portal_wood.gd`. The Warden and sweepers can request passage. When the threshold clears, the doors return to the player’s saved setting. The west service tower encloses the lift and its connection to the nave. `levels.gd` defines the common shaft and east-facing landings. Check `service_tower.gd`, `upper.gd` and `roof.gd` together when changing the deck heights.

Each compartment holds up to eight pieces. scripts/storage.gd places the cabinets and chests before floor scattering. The ledger assigns 179 of the original 1,632 IDs to 32 compartments. A stored piece is excluded from the floor simulation. Tipping a compartment gives each piece a safe floor position and keeps its ID. The Survey Bell checks the current room and follows a stored piece to its handle.

A special find can be claimed on sight within reach. Its journal claim and subsequent sale use separate persistent IDs. Clearing the associated pile gives a journal hint if the player missed it. Moving items in and out of storage leaves those receipts intact. The Grave Robber’s Key uses the journal discovery flag for both mausoleums. Its sale leaves the flag set. `catacombs.gd` controls the thresholds and local map. `catacomb_hall.gd` builds the underground stairs, chapel, ossuary and cistern on first entry. `crypt_plan.gd` defines the walls, obstacles and six debris sites in each wing. `levels.gd` separates the underground plan from the surface grid.

The Warden starts at station 11 in the center of the courtyard, halfway between the temple doors and the graveyard gate. He turns his armor and targeting meshes together while remaining at his assigned post. When a v8 save first loads, the original nave post moves to the courtyard. Other assigned posts persist. The game keeps the original file as `reconsecration-v8.json.pre-courtyard` for players returning to the previous executable. `bells.gd` animates the original iron clappers and synthesizes two separate tolls.

## Office, provisions and prayers

`courtyard.gd` supplies the spawn, office floor heights and courtyard post. `hours.gd` starts at 04:30 and advances a full day in 960 seconds of walking or lift travel. From 18:00 until 07:00, `ledger.sleep()` douses both flames, advances both trees to 07:00 and returns the elapsed seconds for the Warden’s trip. Menu time advances the trip while the day and oil pause.

`consecration.gd` keeps the prayer catalogue, marked objects and supply receipts under the optional v8 `rites` key. Stable prayer IDs belong in the catalogue and the corresponding field placement. Only the Lord’s Prayer starts in the journal. Each marked object carries a set of learned prayers. Each effect applies once while its object is in the player’s possession. A dropped or stored piece retains its mark until sale or reclamation. When quantities change, use `consume` to preserve marked units when possible.

The six olives grow independently for one full day after picking. Three make a flask of olive oil. Bought, gathered, pressed and burned units have separate receipts. The Warden sells olive oil for 8 gold, rock salt for 3 and sidr leaves for 4. Each pouch stock holds 256 units. Add new material IDs to `SUPPLIES` and assign permanent site IDs to one-time field pickups.

The ordinary lantern starts with 600 seconds of lamp oil. A 5-gold refill adds another 600 seconds up to a reserve of 1,200. The Prayer for Light reduces ordinary consumption by 25%. A consecrated flask of olive oil fuels a separate, half-bright flame for 240 seconds. Lighting it consumes the marked flask only when its reservoir is empty. The two flames are mutually exclusive and preserve their remaining fuel when extinguished.

The rendered light test `godot --resolution 640x360 --fixed-fps 60 --script res://tests/courtyard_views.gd` samples the same patch of paving four times. Both lights on the ward run at half energy. The test compares their on-screen order after tone mapping. Spirits test the lantern’s full cone and rear glow every physics tick.

## Shop visibility

The HUD builds the visible upgrade branches and equipment list from the ledger on each redraw. Prerequisites control which cards, connectors and tooltips appear. Affordability controls purchase buttons. The workbench unlock adds the order button. The HUD test checks exact item lists, purchase targets, progress thresholds and reset.

## Item portraits

The menus draw from 72 renders of the game models in assets/portraits.webp. The matching rectangles are in assets/portraits.json. From the imported project root, export the models to a temporary directory, render the sheet and reimport it.

```sh
mkdir -p "$PWD/../portraits"
godot --headless --script res://Blender/export_portraits.gd -- "$PWD/../portraits"
blender -b --factory-startup --python-exit-code 1 -P Blender/render_portraits.py -- "$PWD/../portraits"
godot --headless --editor --import
```

## Interface symbols

The vector marks in [marks.svg](../assets/marks.svg) use an eight-column grid. Each symbol occupies a 32-unit square and imports at 128 pixels. Keep the group IDs in the same order as the MARKS list in [hud.gd](../scripts/hud.gd). Area symbols appear in the HUD, journal and plan. The help diagram and the upgrade branches use the same marks as the interactive controls.

## Release builds

Pushing a new Distribution/version.txt on main runs the Windows export and both archive builds from that commit. The Linux runner checks the editor and export templates against Distribution/godot.sha512 and runs the configured test suites before exporting. With a local Windows export ready, run `python3 Distribution/assemble.py ../build/Reconsecration.exe` in a clean checkout with Python 3.11 or newer. The Windows runner downloads the published game, checks the archive against the build checksum and starts the executable headlessly. The two ZIPs and their SHA-256 checksums go in release/. To capture the current menu screens on a graphical development machine, run `godot --resolution 1440x810 --script res://tests/controls.gd -- --screens release` with that directory present. Older screenshots under Guides document earlier builds.

## Blender 4.3

Open `Blender/Temple.blend`, `Blender/Warden/Warden.blend` or `Blender/Items/Items.blend` to edit the three packed Blender projects. Open `Blender/Priest/priest.blend` to pose the 16-bone exorcist rig or `Blender/Priest/gargoyle.blend` to edit the stone guardian. The in-game viewer uses the static model in its rest pose. Both models have a separate source generator, `Blender/Priest/sculpt.py`. It writes `assets/priest.glb` and `assets/gargoyle.glb` directly. `scripts/effigies.gd` places six stone figures and renders the exorcist in the **Tab → Character** viewer.

The temple includes original still-life piles for renders. At runtime the controller hides them and places the individual objects from items.glb at 96 ground-level locations. Godot builds the west service tower, Choir Gallery, Scriptorium and roof with 18 additional locations. Another 18 lie beneath the graveyard. The layout uses metres, with north at positive Y in Blender and negative Z in Godot. A logical pickup ID consists of a cluster index and a slot within that cluster. Reordering either changes save semantics.

To regenerate the architecture from the recovered and reconstructed generators, use a separate working copy. The commands overwrite Blender/Temple.blend. Run them in a POSIX shell with Python 3, NumPy, SciPy, Pillow and Blender on PATH.

```sh
mkdir -p Blender/game/assets
cp assets/temple.json assets/finds.json Blender/game/assets/
python3 Blender/source/surfaces.py
DRAFT=1 blender -b --factory-startup --python-exit-code 1 -P Blender/source/build.py
SAVE=1 blender -b Blender/Temple.blend --python-exit-code 1 -P Blender/source/collection.py
blender -b --factory-startup --python-exit-code 1 -P Blender/Warden/warden.py
blender -b --factory-startup --python-exit-code 1 -P Blender/Items/items.py
blender -b --factory-startup --python-exit-code 1 -P Blender/Priest/sculpt.py
```

Review Blender/game/assets/temple.glb and layout.json together before copying them to assets. Warden and Items write beside their scripts. Copy the revised warden.glb, items.glb and items.json to assets as appropriate. Reimport in Godot and run the checks again. Source/Audio/sound.py regenerates the sounds under Source/game/audio with NumPy and SciPy. Run `python3 Source/Audio/motion.py` for the six contact, broom and bell cues in audio/.

## Standalone archive

In a Git checkout, [build the standalone file](../Browser/README.md) first. The HTML file carries the earlier edition's embedded images, audio and game data. Run the extractor in a working copy before editing its browser sources, since it also restores the scripts and templates.

```sh
python3 Source/Web/extract.py Browser/Reconsecration.html
python3 Source/Web/browser/build.py
node Source/Web/browser/checks.cjs
```

The rebuilt standalone file is Source/Web/browser/Reconsecration.html.
