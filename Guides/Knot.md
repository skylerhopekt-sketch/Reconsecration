# The knot

**Design map · full spoilers** &nbsp; [Open the one-page map](Knot.svg) · [Key order](#the-eight-brass-keys) · [Required pages](#seven-pages-for-el-naddaha) · [Verification](#keeping-the-knot-solvable)

Two threads meet at the ending. Restore the fabric of the temple and break the binding that holds El Naddaha far from the Nile. The work can overlap. In the diagrams, arrows into a shared step mean **all** its requirements apply. An edge marked **or** offers a choice. Dotted paths are optional.

## Where the paths meet

```mermaid
flowchart TD
    office["Trailer office"] --> court["Fenced Courtyard"]
    court --> nave["South doors · Nave"]
    court --> key["Find XVIII · Grave Robber’s Key"]
    court --> supplies["Warden, trees and shrine"]
    nave --> brass["Eight brass keys"]
    nave --> coyote["Sanctuary altar · Coyote’s bargain"]
    coyote --> altar["Pick up El Naddaha at the altar"]
    nave --> lift["Lift · upper floor and roof"]
    key --> vaults["Either mausoleum · three vaults"]
    brass --> access["All work sites accessible"]
    lift --> access
    vaults --> access
    access --> restored["Restore temple and settle cargo"]
    supplies --> restored
    brass --> rite["Font and journal pages"]
    altar --> rite
    rite --> release["Release El Naddaha"]
    supplies --> release
    vaults --> release
    restored --> finish["Reconsecration"]
    release --> finish
```

## The eight brass keys

Each row names **where to look** and **which door the key opens**. The game enforces this order. Room, compartment and door IDs start at zero. The first number in a room cell is its ledger index. The word in parentheses is its map ID.

| Step | Search here | Compartment | Bin | Door | Opens |
| ---: | --- | --- | ---: | ---: | --- |
| 1 | 0 The Nave (nave) | Nave dresser · middle drawer | 1 | 2 | 2 The Council Room (west) |
| 2 | 2 The Council Room (west) | Council files · lower drawer | 8 | 0 | 3 The Archive (archive) |
| 3 | 3 The Archive (archive) | Archive files · upper drawer | 9 | 1 | 4 The Vestry (vestry) |
| 4 | 4 The Vestry (vestry) | Vestry dresser · middle drawer | 13 | 3 | 5 The Laundry (laundry) |
| 5 | 5 The Laundry (laundry) | Laundry chest | 15 | 6 | 7 The Drawing Room (east) |
| 6 | 7 The Drawing Room (east) | Linen dresser · lower drawer | 21 | 4 | 10 The Baptistry (font) |
| 7 | 10 The Baptistry (font) | Baptistry dresser · middle drawer | 27 | 5 | 8 The Music Room (music) |
| 8 | 8 The Music Room (music) | Sheet music files · upper drawer | 22 | 7 | 9 The Bell Chamber (bell) |

Press **E** to search, take the key, then operate its door. The keyring works with a full hand. Closing a door leaves its key on the ring. The Bell keeper’s trunk (bin 25) lies beyond the final lock. The drain instructions are a separate page in that room.

### Other ways through the building

| Route | Requirement | Reach |
| --- | --- | --- |
| South doors 8 | **E** from either side | Fenced Courtyard (11) to Nave (0), West Gallery (1), East Passage (6) and Sanctuary (15) |
| Freight lift | West passage near the south end of the Nave | Ground floor, second-floor landing and Nave Roof (18) |
| Gallery doors 9 | **E** from either side | Second-floor landing to Choir Gallery (16), then Scriptorium (17) |
| Graveyard | Walk south from the courtyard | Central Walk (12), West Graves (13) and East Graves (14) |
| Either mausoleum marked XVIII | Claim the Grave Robber’s Key, find XVIII (`key`, index 17) at courtyard pile 66 | Both stairs lead to the Burial Chapel (19), Ossuary to the west (20) and Cistern to the east (21) |

**The grave key can come first.** Clearing pile 66 reveals a marker. The discovery itself opens both gates, even after a sale for 75 gold. The chapel handwheel runs the gas lamps. The cistern has its own drain valve.

## Seven pages for El Naddaha

### The bargain at the altar

Follow the central aisle through the Nave to the Sanctuary (15). Approaching the glowing Coyote on the altar starts a one-time conversation. Elder Denis Fague accepts the land’s help in exchange for a promise to give the land to a worthy Althuaghi ruler. Coyote disappears. His place on the altar holds the first journal page, **El Naddaha**.

The player must **find** each page before its action becomes available. Pick up the altar page, then look for the next four in any order as their rooms open. The last two appear as the work proceeds. The brass keys and the Grave Robber’s Key can be found before or after the bargain.

These seven briefs mark the passages still needed from the author in [the journal catalogue](../assets/nile.json). Each empty `body` field displays its temporary objective until the prose arrives.

| Page ID | Where it becomes available | What the entry must teach |
| --- | --- | --- |
| `nile_cotton` | Sanctuary altar · after Coyote disappears | **El Naddaha.** Her voice draws the listener into the water. Buy cotton balls for 2 gold, anoint them with consecrated olive oil and equip them in both ears. |
| `nile_water` | Nave · south doors | Draw water at the Baptistry font and consecrate it at the trailer shrine. The font becomes accessible after key 6. |
| `nile_bowl` | Archive · key 2 | Consecrate the rock salt, sidr leaves and water separately. Mix all three in the trailer, then consecrate the full bowl. |
| `nile_pour` | Baptistry · key 6 | With protected ears, pour the consecrated bowl into the cistern to purify it. |
| `nile_drain` | Bell Chamber · key 8 | After purification, use the drain valve at the cistern. Keep the cotton equipped. |
| `nile_haul` | Cistern ledge · after draining | With ears protected, haul the heavy body bag to the bier in the Burial Chapel and lay it down. |
| `nile_funeral` | Burial Chapel bier · after placement | Perform the funeral rites to undo the binding and let El Naddaha return to the Nile. |

### Preparation

```mermaid
flowchart TD
    altar["Coyote’s bargain"] --> cotton["Find El Naddaha on the altar"]
    cotton --> shop["Buy cotton · 2 gold"]
    press["Press three olives"] -->|or| oil["Consecrate olive oil"]
    flask["Buy flask · 8 gold"] -->|or| oil
    shop --> ears["Anoint cotton and equip ears"]
    oil --> ears
    oil -.-> ward["Lantern ward · separate flask"]
    nave["Nave page + key 6"] --> font["Draw and consecrate font water"]
    cotton --> nave
    salt["Consecrate rock salt"] --> mix["Mix the three ingredients"]
    sidr["Consecrate sidr leaves"] --> mix
    font --> mix
    archive["Archive page"] --> mix
    cotton --> archive
    mix --> bowl["Consecrate the full bowl"]
    bowl --> ready["Ready for the cistern"]
    ears --> ready
```

The trailer shrine to Jesus Christ accepts the Lord’s Prayer from the first morning. Additional prayers appear in the journal and at the shrine when found. Look for Light in the Nave, Labor in the Choir Gallery and Peace on the Central Walk.

Buy cotton through **Supplies** at the Warden. Open the field kit with **I** or through the **Tab** inventory’s pouch to anoint and equip the cotton. To mix the bowl, open the field kit from the shrine. Then return to the offerings to consecrate the mixture.

Each of the olive tree’s six branches bears fruit again one game day after picking. Gather salt by the graveyard gate and sidr by the olive tree or in the graveyard. The Warden also sells salt for 3 gold and sidr for 4. A second salt deposit lies inside the Cistern. Every ingredient needed before the descent is available above ground.

### Descent and release

```mermaid
flowchart TD
    key["Find XVIII"] --> vault["Cistern"]
    prep["Ears equipped + consecrated bowl"] --> offer["Pour and purify"]
    vault --> offer
    baptistry["Baptistry page"] --> offer
    offer --> drain["Open drain valve"]
    bell["Bell Chamber page"] --> drain
    drain --> ledge["Find ledge page"]
    ledge --> haul["Haul bag to chapel bier"]
    haul --> place["Lay bag on bier"]
    place --> page["Find funeral page"]
    page --> service["Perform funeral rites"]
    service --> nile["El Naddaha returns to the Nile"]
```

Keep the cotton equipped through the pour, drain and haul. The voice can lure an unprotected player into the water. **G** burns a separate flask of consecrated olive oil at half brightness for four minutes. Spirits stay outside that light. The song still carries across it.

Pour at the north lip of the cistern and use the valve on that rim. Once the water falls, collect the ledge page and use the winch. Carry the bag west. **Q** returns the load to the winch for another attempt. At the bier, lay the bag down, find the last page and hold **E** through the rites.

## Restoration and supplies

The restoration meter measures 3,888 points. The release is a separate condition for the ending. Sell or reclaim the last remaining salvage in hand, bag or sacks. Fruit can stay in the bag.

| Required work | How to proceed | Points |
| --- | --- | ---: |
| 2,684 pieces | Search furniture as well as floors, including the upper rooms, roof and three vaults | 2,684 |
| 157 washes | Buy the 60-gold wash kit. Scrub 20 floor marks, 50 wall faces, 84 graves and 3 sinks | 628 |
| 36 repairs | Pay 120 gold at the east courtyard workbench. Craft and fit 22 windows, 8 tiles and 6 woodwork parts | 576 |

Reclaim matching cargo or order missing materials through the Warden at 45 gold per unit, up to 12 per trip. All repairs together take 12 lumber, 16 stone, 44 glass and 36 metal. A full hold or a supply order sends the Warden away for one minute. When funds run low, the lemon tree inside the graveyard gate provides four renewable fruit worth 15 gold each.

| Optional branch | Access |
| --- | --- |
| Night travel | The lantern costs 15 gold with ten minutes of ordinary fuel. A refill costs 5. From 18:00 until 07:00, sleep in the trailer until dawn to advance fruit growth and the Warden’s trip. |
| Upgrades | Bag I then II unlocks Broom I. Broom I unlocks scrap sorting. Broom II unlocks Warden range. Range II allows dispatch to reachable ground-floor stations. A locked destination requires its key. |
| Robots | Reach 25% restoration once. The first costs 420 gold and the second costs 680. Carry a robot down a mausoleum stair to let it patrol the vaults. |
| Survey Bell | At 50% restoration the Warden offers it for 240 gold. The tower bells are separate instruments. |

## Keeping the knot solvable

For each new action, record its prerequisite page, its earliest reachable room, what it consumes and what becomes accessible next. Place the page on the accessible side of its own gate. Give each expendable requirement a renewable source or a way to retry. Test both orders wherever independent branches meet.

Run these from the imported project root. [The route check](../tests/knot.gd) compares the table with [the compartment plan](../scripts/storage_plan.gd), the furniture labels and the actual page positions. [The storage test](../tests/storage.gd) walks the paths to the drawers. [The binding test](../tests/binding.gd) checks the ritual actions. Update the table, diagrams and route check together when a lock or page moves.

```sh
godot --headless --script res://tests/knot.gd
godot --headless --script res://tests/storage.gd
godot --headless --script res://tests/binding.gd
```
