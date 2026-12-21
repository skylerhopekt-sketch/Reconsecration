# Editing The First Vigil

The Godot project opens at the repository root. The project ZIP includes a self-contained Windows folder as well. The earlier standalone HTML game is preserved in Browser. Its saves and room-view mechanics are independent from Godot.

## Godot 4.8

Open project.godot and wait for import. The first pass generates local textures beside the three GLBs. Godot's import cache and those generated textures can be rebuilt from the committed assets. The .gdignore markers keep the large Blender files and earlier browser assets out of the import.

The following commands use a Godot 4.8 executable named godot. Run them in the directory containing project.godot. Install the matching official export templates to build the Windows executable. Create a build directory one level above the project first.

```sh
godot --headless --editor --import
godot --headless --script res://tests/field.gd
godot --headless --script res://tests/smoke.gd
godot --headless --script res://tests/explore.gd
godot --headless --script res://tests/economy.gd
godot --headless --script res://tests/finds.gd
godot --headless --script res://tests/finds_ui.gd
godot --headless --script res://tests/hud.gd
godot --headless --export-release "Windows Desktop" ../build/Reconsecration.exe
```

The field test begins in the cemetery and exercises controls, dispatch and all 16 fixed stations. Smoke plays through the areas in mixed order, aims at individual objects and checks transactions, saves, journal, ending and restart. Explore uses simulated movement keys and the real collision capsule to walk to all 96 clusters. The economy and finds tests cover save migrations, prices and completion. The Windows executable embeds its game data. Include Licenses with redistributions.

## Interface symbols

The 56 vector marks in [marks.svg](../assets/marks.svg) use an eight-column grid. Each symbol occupies a 32-unit square and imports at 128 pixels. Keep the group IDs in the same order as the MARKS list in [hud.gd](../scripts/hud.gd). Area symbols appear in the HUD, journal and plan. The help diagram and the upgrade branches use the same marks as the interactive controls.

## Release builds

Pushing a new Distribution/version.txt on main runs the Windows export and both archive builds from that commit. The Linux runner checks the editor and export templates against Distribution/godot.sha512 and runs the seven test suites before exporting. With a local Windows export ready, run `python3 Distribution/assemble.py ../build/Reconsecration.exe` in a clean checkout with Python 3.11 or newer. The two ZIPs and their SHA-256 checksums go in release/.

## Blender 4.3

The three packed Blender projects are editable directly. The temple includes original still-life piles for renders. At runtime the controller hides them and places the individual objects from items.glb using the same 96 locations. The layout uses metres, with north at positive Y in Blender and negative Z in Godot. A logical pickup ID consists of a cluster index and a slot within that cluster. Reordering either changes save semantics.

To regenerate the architecture from the recovered and reconstructed generators, use a separate working copy. The commands overwrite Blender/Temple.blend. Run them in a POSIX shell with Python 3, NumPy, SciPy, Pillow and Blender on PATH.

```sh
mkdir -p Blender/game/assets
cp assets/vigil.json assets/finds.json Blender/game/assets/
python3 Blender/source/surfaces.py
DRAFT=1 blender -b --factory-startup --python-exit-code 1 -P Blender/source/build.py
SAVE=1 blender -b Blender/Temple.blend --python-exit-code 1 -P Blender/source/collection.py
blender -b --factory-startup --python-exit-code 1 -P Blender/Warden/warden.py
blender -b --factory-startup --python-exit-code 1 -P Blender/Items/items.py
```

Review Blender/game/assets/temple.glb and layout.json together before copying them to assets. Warden and Items write beside their scripts. Copy the revised warden.glb, items.glb and items.json to assets as appropriate. Reimport in Godot and run the checks again. Source/Audio/sound.py regenerates the sounds under Source/game/audio with NumPy and SciPy.

## Standalone archive

The HTML file carries the earlier edition's embedded images, audio and game data. Run the extractor in a working copy before editing its browser sources, since it also restores the scripts and templates.

```sh
python3 Source/Web/extract.py Browser/Reconsecration.html
python3 Source/Web/browser/build.py
node Source/Web/browser/checks.cjs
```

The rebuilt standalone file is Source/Web/browser/Reconsecration.html.
