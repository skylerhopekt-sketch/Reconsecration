# Reconsecration · The First Vigil

A first-person incremental horror game. Rain has found the cracks in the sanctuary roof. A length of copper wire lies on the marble. At the end of the aisle, a machine in a crusader’s helm waits to buy it.

**[Download the Windows game](https://github.com/skylerhopekt-sketch/Reconsecration/releases/download/v0.4.0/Reconsecration-Windows.zip)** · **[Complete project with Godot, Blender and Windows build](https://github.com/skylerhopekt-sketch/Reconsecration/releases/download/v0.4.0/Reconsecration-Project.zip)**

Extract the Windows ZIP and open **Reconsecration.exe**. Press **Enter**. This unsigned x86-64 prototype runs offline. It uses Godot’s Forward+ renderer. The first vigil is quiet. There are no spirits in this build.

![The nave and the armored Warden in Godot](Guides/The-Nave.jpg)

## Reading the symbols

The six bars under the room name track the six cleanup sites. A blue-green bar means the site is clear. At the lower left, the hand or bag shows available space. The tied sack counts trash, the metal nut counts scrap, and the coin shows the value of the load.

**[Illustrated controls](Guides/Controls.png)** · **[Upgrade tree](Guides/Upgrade-Tree.png)** · **[Floor plan](Guides/Open-Grounds.png)**

## Your first delivery

Start wherever you like. Look down at a single loose object and press **E**. Follow the gold arrow back to the Warden, the armored salvage drone. Press **Q** within 2.5 metres and a clear line of sight to sell. Trash brings 1 gold and scrap brings 3. The 25 unusual finds have their own journal and prices. You choose which to keep.

Press **U** and spend 5 gold on a bag. Its second rank costs 14 gold, doubles capacity to ten and unlocks the first broom for 20 gold. Hold the left mouse button to sweep. Each stroke takes individual objects. Every piece has its own saved position in the cleanup record.

![A brass-bound broom and salvage meters beside the abandoned pews](Guides/Broom.jpg)

## Controls

| Input | Action |
| --- | --- |
| Mouse, WASD, Shift | Look around, walk and run |
| E | Take one piece or hand over a load by the drone |
| Q | Hand over all carried trash and scrap at the drone |
| Left click, right click | Take a piece or sweep with a broom, equip or stow the broom |
| U or Tab, then 1–4 | Open upgrades, buy a rank |
| X | Switch the compass between nearby salvage and the Warden |
| R | With Warden II, assign the Warden to the post in your current area |
| F, M, H | Toggle flashlight, sound and HUD |
| P, J, N | Plan, finds journal and field notes |
| Esc | Pause or return |

## The open grounds

Start in the graveyard, take a single bottle from the Sanctuary, or spend the entire night in the galleries. Every one of the 16 areas is open from the first pickup. Leave a room halfway through and the remaining objects stay in place. Press **P** and select an area to zoom in. The shield marks the Warden’s post. Selecting an area shows its six cleanup sites. Hover over each mark to see how many pieces remain. In the finds journal, select a room symbol and choose [**Show on plan**](Guides/Find-on-Plan.png) to locate a hidden find.

![Floor plan showing all sixteen areas and the Warden’s post](Guides/Open-Grounds.png)

The Warden buys salvage for the faction that sent him. He waits in the nave. At **Warden II** you acquire a station permit. Stand in a different area and press **R** to order him to its fixed post. Once he arrives, he waits for the next order. A full bag points your compass back to him. Approach and press **Q** to trade, at every rank. Read his orders in **N**.

Finish in any area by clearing all 1,632 pieces and selling the last load. The journal remains available at the end. Saves made before station permits were introduced keep their equipment and start with the Warden in the nave.

[Upgrade tree and playstyles](Guides/Upgrades.md) · [Temple plan](Guides/Temple-Plan.png) · [Finds catalogue](Guides/The-25-Finds.png) · [Find locations with spoilers](Guides/Find-Locations-Spoilers.png)

Windows saves live in `%APPDATA%\Godot\app_userdata\Reconsecration\reconsecration-v3.json`. The game imports earlier Godot v1 and v2 campaigns. The separate browser edition keeps its own local progress.

## Editing

Open **project.godot** with Godot 4.8 and allow the first import to finish, then press F5. Open **Blender/Temple.blend**, **Blender/Warden/Warden.blend** or **Blender/Items/Items.blend** in Blender 4.3 for the models. The GLBs in **assets** are ready for the engine. [Build and test notes](Guides/Development.md) cover the original generators, Windows export and the game checks.

The [earlier browser game](https://github.com/skylerhopekt-sketch/Reconsecration/releases/download/v0.1.0-web/Reconsecration.html) remains available as a separate room-view edition. The first-person controls, Warden and new upgrade tree belong to the Godot game.
