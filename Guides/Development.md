# Editing Reconsecration

The Godot project opens at the repository root. The project ZIP includes a self-contained Windows folder as well. The project ZIP places the standalone room-view game in Browser. Its saves and room-view mechanics are independent from Godot.

## Godot 4.8

Open project.godot and wait for import. The first pass generates local textures beside the three GLBs. Godot's import cache and those generated textures can be rebuilt from the committed assets. The .gdignore markers keep the large Blender files and earlier browser assets out of the import.

The following commands use a Godot 4.8 executable named godot. Run them in the directory containing project.godot. Install the matching official export templates to build the Windows executable. Create a build directory one level above the project first.

```sh
godot --headless --editor --import
godot --headless --script res://tests/controls.gd
godot --headless --script res://tests/warden_aim.gd
godot --headless --script res://tests/jump.gd
godot --headless --script res://tests/upper.gd
godot --headless --script res://tests/orchard.gd
godot --headless --script res://tests/restoration.gd
godot --headless --script res://tests/doors.gd
godot --headless --script res://tests/storage.gd
godot --headless --script res://tests/hauling.gd
godot --headless --script res://tests/robots.gd
godot --headless --script res://tests/documents.gd
godot --headless --script res://tests/field.gd
godot --headless --script res://tests/motion.gd
godot --headless --script res://tests/survey.gd
godot --headless --script res://tests/smoke.gd
godot --headless --script res://tests/explore.gd
godot --headless --script res://tests/economy.gd
godot --headless --script res://tests/finds.gd
godot --headless --script res://tests/finds_ui.gd
godot --headless --script res://tests/hud.gd
godot --headless --export-release "Windows Desktop" ../build/Reconsecration.exe
```

Controls drives the pause tabs and equipment cards through the viewport. Storage follows all eight key locations with the starting hand, moves items between rooms and verifies two reloads. Doors tests both faces of each of the eight paired doors, obstruction, player and debris collision and passage of the Warden. The field test begins in the cemetery and exercises controls, dispatch and all 16 fixed stations. Motion checks contact between boots and litter, momentum transfer, walls, passage through a doorway, persistence and collection. Survey checks the halfway threshold, purchase at the Warden, tracking a moving piece and expiry. Smoke plays through the areas in mixed order, aims at individual objects and checks transactions, saves, journal, free exploration at 100% and restart. Explore uses simulated movement keys and the real collision capsule to walk to all 114 clusters. The economy and finds tests cover current saves, prices and completion. The Windows executable embeds its game data. Include Licenses with redistributions.

## Debris and reconsecration

The floor simulation in scripts/motion.gd indexes pieces by their current positions in one-metre buckets. It advances awake objects at 120 Hz during normal play. The navigation grid reserves clearance along walls and furnishings. Contacts exchange momentum, then friction settles each prop. The save records the plan position and yaw of displaced pieces. Their original IDs link them to the same collection masks and rare finds.

Temple Reconsecration counts 2,288 collected pieces, 24 marks worth eight points each and 12 repairs worth sixteen each. At 2,672 points the meter reaches 100% and exploration continues. The Survey Bell tracks accessible salvage first, then grime and broken fixtures.

The restoration ledger records paid unlocks, reclaimed and purchased stock, pending shipments, parts, washes and repairs. A supply trip lasts 180 seconds. It preserves the Warden’s existing load, locks trading and credits bench stock on return. The graveyard tree has four separate 120-second growth timers. Harvested fruit has unique cargo IDs and a separate sale count. The orchard, restoration and economy tests cover picking, saving, timed deliveries, physical repairs and recovery from zero gold.

## Movable scenery and transport

The room and camp extraction passes split existing Blender mesh triangles into 116 separate pickups. Their ordering matches scripts/salvage.gd. There are 2,288 pickup IDs in all. New meshes use the original materials and UVs. The same ledger drives the inventory, storage and Warden quote.

A tied sack has one lead ID and up to five other IDs. They stay together until the player opens the sack or sells it. Each robot has its own six-piece bin. Only transferring those pieces into the player’s possession awards cleanup credit. Cargo space and remaining time on the Warden’s trip live in scripts/voyage.gd. The flight path follows the remaining time.

[Document authoring](Documents.md) covers the empty catalogue and reusable paper assets. The document test uses temporary records.

## Equipment and interactions

A fresh left click on the Warden queues a cargo sale. The next physics tick checks aim and range again. Held broom strokes stay separate from deposits. E opens his shop with the cargo intact. The controller routes other mouse actions through the selected item. The wheel and Equipment cards share one selection path. Menu entry and tool changes release pending clicks. The bag and belt lantern are independent of that selection. World actions use the E interaction path. A directly targeted drawer, chest, find or door has priority over the Warden’s trading range.

Doors occupy eight original gallery thresholds. They start closed and locked. The order and the hiding places are in scripts/storage_plan.gd. The navigation graph keeps routes through closed doors so the compass can lead the player up to the threshold. The leaves stop the player, sight lines and moving debris. An assigned Warden can pass a door on his route once the player has the key.

Each compartment holds up to eight pieces. scripts/storage.gd places the cabinets and chests before floor scattering. The ledger assigns 179 of the original 1,632 IDs to 32 compartments. A stored piece is excluded from the floor simulation. Tipping a compartment gives each piece a safe floor position and keeps its ID. The Survey Bell checks the current room and follows a stored piece to its handle.

A special find can be claimed on sight within reach. Its journal claim and subsequent sale use separate persistent IDs. Clearing the associated pile gives a journal hint if the player missed it. Moving items in and out of storage leaves those receipts intact. This build uses a separate version 6 save. The lantern, flame state, main item and Survey Bell are saved separately.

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

## Playtest builds

Pushing a new Distribution/version.txt on main runs the Windows export and both archive builds from that commit. The Linux runner checks the editor and export templates against Distribution/godot.sha512 and runs the twenty test suites before exporting. With a local Windows export ready, run `python3 Distribution/assemble.py ../build/Reconsecration.exe` in a clean checkout with Python 3.11 or newer. The Windows runner downloads the published game, checks the archive against the build checksum and starts the executable headlessly. The two ZIPs and their SHA-256 checksums go in release/. To capture the current menu screens on a graphical development machine, run `godot --resolution 1440x810 --script res://tests/controls.gd -- --screens release` with that directory present. Older screenshots under Guides document earlier builds.

## Blender 4.3

The three packed Blender projects are editable directly. The temple includes original still-life piles for renders. At runtime the controller hides them and places the individual objects from items.glb at 96 ground-level locations. Godot builds the lift, gallery, archive and roof, including 18 additional locations. The layout uses metres, with north at positive Y in Blender and negative Z in Godot. A logical pickup ID consists of a cluster index and a slot within that cluster. Reordering either changes save semantics.

To regenerate the architecture from the recovered and reconstructed generators, use a separate working copy. The commands overwrite Blender/Temple.blend. Run them in a POSIX shell with Python 3, NumPy, SciPy, Pillow and Blender on PATH.

```sh
mkdir -p Blender/game/assets
cp assets/temple.json assets/finds.json Blender/game/assets/
python3 Blender/source/surfaces.py
DRAFT=1 blender -b --factory-startup --python-exit-code 1 -P Blender/source/build.py
SAVE=1 blender -b Blender/Temple.blend --python-exit-code 1 -P Blender/source/collection.py
blender -b --factory-startup --python-exit-code 1 -P Blender/Warden/warden.py
blender -b --factory-startup --python-exit-code 1 -P Blender/Items/items.py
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
