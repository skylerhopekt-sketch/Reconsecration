# Reconsecration · The First Vigil

A first-person incremental horror game. Rain has found the cracks in the sanctuary roof. A length of copper wire lies on the marble. At the end of the aisle, a machine in a crusader’s helm waits to buy it.

**[Download the Windows game](https://github.com/skylerhopekt-sketch/Reconsecration/releases/download/v0.5.0/Reconsecration-Windows.zip)** · **[Complete project with Godot, Blender and Windows build](https://github.com/skylerhopekt-sketch/Reconsecration/releases/download/v0.5.0/Reconsecration-Project.zip)**

Extract the Windows ZIP and open **Reconsecration.exe**. Press **Enter**. This unsigned x86-64 prototype runs offline. It uses Godot’s Forward+ renderer. The first vigil is quiet. There are no spirits in this build.

![The nave and the armored Warden in Godot](Guides/The-Nave.jpg)

## One vigil across the grounds

**Temple Reconsecration** measures every pickup across the temple, its hallways, the fenced courtyard and the graveyard. Every piece carries equal weight. The last of the 1,632 brings the meter to 100%. Bring your final load to the Warden to finish the vigil.

At the lower left, the hand or bag shows available space. The tied sack counts trash, the metal nut counts scrap, and the coin shows the value of the load.

## Your first delivery

Start wherever you like. Look down at a single loose object and press **E**. Follow the gold arrow back to the Warden, the armored salvage drone. Press **Q** within 2.5 metres and a clear line of sight to sell. Trash brings 1 gold and scrap brings 3. The 25 unusual finds have their own journal and prices. You choose which to keep.

Press **U** and spend 5 gold on a bag. Its second rank costs 14 gold, doubles capacity to ten and unlocks the first broom for 20 gold. Your boots already move loose objects. A tin skitters over marble. A waterlogged book stops short.

**Hold left click** with the broom to push a pile down a hall, even with a full bag. Turn to steer your next stroke. Press **B** to switch to Gather, then hold left click to sweep the pieces into your bag. Press **B** again to push. Displaced objects keep their positions when you save. Cleanup credit comes with pickup.

![A brass-bound broom and salvage meters beside the abandoned pews](Guides/Broom.jpg)

## The Survey Bell

At **50%** the Warden offers a brass handbell for **240 gold**. Approach him, open **U** and press **5** or select the bell. Press **G** to sound it. The compass traces a path to the nearest loose piece. A gold ring follows it for 12 seconds, even as it moves. The mark fades when you take the piece. Ring again after six seconds. Press **X** to turn back toward the Warden.

## Controls

| Input | Action |
| --- | --- |
| Mouse, WASD, Shift | Look around, walk and run |
| E | Take one piece or hand over a load by the drone |
| Q | Hand over all carried trash and scrap at the drone |
| Left click | Take one by hand or hold for repeated broom strokes |
| B, right click | Switch Push and Gather, equip or stow the broom |
| 5, G | Buy the Survey Bell at the Warden, ring the bell |
| U or Tab, then 1–4 | Open upgrades, buy a rank |
| X | Toggle guidance to the Warden and cancel an active bell mark |
| R | With Warden II, assign the Warden to the post in your current area |
| F, M, H | Toggle flashlight, sound and HUD |
| P, J, N | Plan, finds journal and field notes |
| Esc | Pause or return |

## The open grounds

Start in the graveyard, take a single bottle from the Sanctuary, or spend the entire night in the galleries. Every one of the 16 areas is open from the first pickup. Press **P** to see the plan and select an area to zoom in. The shield marks the Warden’s post. An active bell mark tracks the nearest piece found by your last toll. In the journal, select a room symbol and choose **Show on plan** to see the original site of a rare find.

The Warden buys salvage for the faction that sent him. He waits in the nave. At **Warden II** you acquire a station permit. Stand in a different area and press **R** to order him to its fixed post. Once he arrives, he waits for the next order. A full bag points your compass back to him between bell marks. Approach and press **Q** to trade, at every rank. Read his orders in **N**.

The journal remains available at the end. Saves made before station permits were introduced keep their equipment and start with the Warden in the nave.

[Upgrade tree and playstyles](Guides/Upgrades.md) · [Temple plan](Guides/Temple-Plan.png) · [Finds catalogue](Guides/The-25-Finds.png) · [Find locations with spoilers](Guides/Find-Locations-Spoilers.png)

Windows saves live in `%APPDATA%\Godot\app_userdata\Reconsecration\reconsecration-v3.json`. The game imports earlier Godot v1 and v2 campaigns. The separate browser edition keeps its own local progress.

## Editing

Open **project.godot** with Godot 4.8 and allow the first import to finish, then press F5. Open **Blender/Temple.blend**, **Blender/Warden/Warden.blend** or **Blender/Items/Items.blend** in Blender 4.3 for the models. The GLBs in **assets** are ready for the engine. [Build and test notes](Guides/Development.md) cover the original generators, Windows export and the game checks.

The [earlier browser game](https://github.com/skylerhopekt-sketch/Reconsecration/releases/download/v0.1.0-web/Reconsecration.html) remains available as a separate room-view edition. The first-person controls, Warden and new upgrade tree belong to the Godot game.
