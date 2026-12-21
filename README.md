# Reconsecration · The First Vigil

A first-person incremental horror game. Rain has found the cracks in the sanctuary roof. A length of copper wire lies on the marble. At the end of the aisle, a machine in a crusader’s helm waits to buy it.

**[Download the Windows playtest](https://github.com/skylerhopekt-sketch/Reconsecration/releases/download/v0.7.0-playtest.1/Reconsecration-Windows.zip)** · **[Complete project with Godot, Blender and Windows build](https://github.com/skylerhopekt-sketch/Reconsecration/releases/download/v0.7.0-playtest.1/Reconsecration-Project.zip)**

Extract the Windows ZIP and open **Reconsecration.exe**. Press **Enter**. This unsigned x86-64 prototype runs offline. It uses Godot’s Forward+ renderer. The first vigil is quiet. There are no spirits in this build.

![The nave and the armored Warden in Godot](Guides/The-Nave.jpg)

## One vigil across the grounds

**Temple Reconsecration** measures every pickup across the temple, its hallways, the fenced courtyard and the graveyard. Every piece carries equal weight. The last of the 1,632 brings the meter to 100%. Bring your final load to the Warden to finish the vigil.

## Controls

**Esc** pauses the vigil and displays the controls. The tabs across the pause menu also work as shortcuts during play. **X** tracks the Warden, **N** opens field notes, and **M** opens the map. Press the same key again to return from the notes or map.

Move with **WASD**, hold **Shift** to run and use the mouse to look around. Scroll the **wheel** to cycle through owned items, or open **Tab → Equipment** and select a card. The two icons at the bottom right show what you carry in your hand and on your belt. The bag works automatically.

| In hand | Left click | Right click |
| --- | --- | --- |
| Hand | Take one loose object | Nudge one object forward |
| Broom | Push debris along the floor | Sweep debris into your bag |
| Survey Bell | Mark the nearest accessible piece | Silence the bell and dismiss its mark |

Hold either broom button for repeated strokes. A tin skitters over marble. A waterlogged book stops short. The broom can push a pile through a doorway even with a full bag.

**E** interacts with the Warden, doors, searchable furniture and special finds. Once the surrounding debris is gone, aim at a special find and press **E** to recover it. Open **Esc → Finds** to inspect, keep or sell it. A gold pin marks a find awaiting recovery.

## Your first delivery

With your hand selected, look down and left-click one piece. Follow the gold arrow to the armored drone. Press **E** within trading range to sell. Trash brings 1 gold and scrap brings 3. With empty cargo, press **E** at the Warden to browse his stock.

Spend 5 gold on a bag. Its second rank costs 14 gold, doubles capacity to ten and unlocks the first broom for 20 gold. You can also reach the upgrade tree through **Esc → Upgrades**.

The Warden sells a **lantern** for **15 gold**. It lights when bought. Middle-click or select the belt slot in Equipment to switch it on or off. Switching tools leaves its light alone.

At **50%** the Warden offers a **Survey Bell** for **240 gold**. Ring it to trace the nearest accessible piece for 12 seconds. If a drawer holds the piece, the mark leads to its handle. The gold ring follows the object, even if your broom sends it down a hallway. Ring again after six seconds.

## The eight keys

The nave, galleries, Sanctuary, fenced courtyard and graveyard are open from the start. Eight pairs of doors guard the side rooms. Search the nave for the first key. Each room you unlock holds the key to the next door. Aim at a door and press **E** to use its key. Clear the threshold before closing it. The key stays on your ring.

Aim at a drawer handle or chest and press **E**. Click a piece to take it, or select a carried piece to put it away. **Tip onto floor** empties loose contents within reach of your broom. A key stays in the drawer until you select **Take key**, even with a full hand. Press **E** or **Esc** to close the drawer.

Across the 16 areas, 32 of the 36 compartments begin with debris. Returning a piece to storage puts it back on the cleanup tally. Tipping a drawer leaves the tally unchanged.

**M** shows the keyring, lock states and a clue for the next key. Select an area on the plan to zoom in. The shield marks the Warden’s post. An active bell mark tracks the nearest piece found by your last toll. In the journal, select a room symbol and choose **Show on plan** to see the original site of a rare find.

The Warden buys salvage for the faction that sent him. He waits in the nave. At **Warden II** you acquire a station permit. Stand in a different area and select **Tab → Assign Warden here** to order him to its fixed post. Once he arrives, he waits for the next order. A full bag points your compass back to him between bell marks. Approach and press **E** to trade, at every rank. Read his orders in **N**.

The journal remains available at the end. Revisit the grounds for any unclaimed finds. Autosave remembers your discoveries, keyring, doors, contents of each compartment, equipment and displaced debris.

[Upgrade tree and playstyles](Guides/Upgrades.md) · [Temple plan](Guides/Temple-Plan.png) · [Finds catalogue](Guides/The-25-Finds.png) · [Find locations with spoilers](Guides/Find-Locations-Spoilers.png)

Windows saves live in `%APPDATA%\Godot\app_userdata\Reconsecration\reconsecration-v4.json`. This playtest starts a fresh save and leaves older files untouched. The separate browser edition keeps its own local progress.

## Editing

Open **project.godot** with Godot 4.8 and allow the first import to finish, then press F5. Open **Blender/Temple.blend**, **Blender/Warden/Warden.blend** or **Blender/Items/Items.blend** in Blender 4.3 for the models. The GLBs in **assets** are ready for the engine. [Build and test notes](Guides/Development.md) cover the original generators, Windows export and the game checks.

The [earlier browser game](https://github.com/skylerhopekt-sketch/Reconsecration/releases/download/v0.1.0-web/Reconsecration.html) remains available as a separate room-view edition. The first-person controls, Warden and new upgrade tree belong to the Godot game.
