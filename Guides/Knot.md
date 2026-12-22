# The knot

**Design map · full spoilers** &nbsp; [Open the one-page map](Knot.svg) · [Key order](#the-eight-brass-keys) · [Sanshi](#the-three-sanshi-shrines) · [The bell](#appalachian-death-token) · [El Naddaha](#four-pages-for-el-naddaha) · [Verification](#keeping-the-knot-solvable)

Four threads meet at the ending. Restore the fabric of the temple, drive the Sanshi from three shrines, wash the eye from the great bell and break the binding that holds El Naddaha far from the Nile. The work can overlap. In the diagrams, arrows into a shared step mean **all** its requirements apply. An edge marked **or** offers a choice. Dotted paths are optional.

## Where the paths meet

```mermaid
flowchart TD
    office["Trailer office"] --> court["Fenced Courtyard"]
    court --> nave["South doors · Nave"]
    court --> key["Find XVIII · Grave Robber’s Key"]
    court --> supplies["Warden, trees and shrine"]
    nave --> key2["Keys 1 and 2"]
    key2 --> brass["Keys 3 through 8"]
    nave --> coyote["Sanctuary altar · Coyote’s bargain"]
    coyote --> altar["Pick up El Naddaha at the altar"]
    nave --> lift["Lift · upper floor and roof"]
    key --> vaults["Either mausoleum · three vaults"]
    brass --> access["All work sites accessible"]
    lift --> access
    vaults --> access
    access --> restored["Restore temple and settle cargo"]
    supplies --> restored
    nave --> lore["Read Daoist Sanshi"]
    key2 --> recipe["Archive · Fu recipe and paper"]
    lift --> script["Scriptorium · prayer and ink"]
    recipe --> charms["Seal three Fu Charms"]
    script --> charms
    charms --> offerings["Hide one charm in each fruit"]
    supplies --> offerings
    lore --> offerings
    offerings --> clear["Exorcise all three shrines"]
    brass --> crossing["Cross the Bell Chamber"]
    crossing --> wash["Wash the eye from the bell"]
    supplies --> wash
    crossing --> rite["Font and journal pages"]
    altar --> rite
    rite --> release["Release El Naddaha"]
    supplies --> release
    vaults --> release
    restored --> finish["Reconsecration"]
    release --> finish
    wash --> finish
    clear --> finish
    supplies -.-> candles["Replace old candles with white ones"]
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

Press **E** to search, take the key, then operate its door. The keyring works with a full hand. Closing a door leaves its key on the ring. The Bell keeper’s trunk (bin 25) lies beyond the final lock. The Ruqyah prayers lie on a separate page in that room.

### The courtyard firepit

This optional route leaves all eight brass locks, repairs and the three spirit encounters available. The stone ring and the little table beside it stand between the trailer steps and the west planter.

| Page | Location | Discovery |
| --- | --- | --- |
| `firepit` | Courtyard · table beside the stone ring | **A Fire for Cursed Things** opens the firepit and adds one unit of lumber to the Warden’s order allowance. |
| `michael` | Vestry · dresser top · key 3 | Read **Prayer to St. Michael the Archangel** to learn it at the trailer shrine. The fourth key remains accessible in the middle drawer. |

```mermaid
flowchart TD
    guide["Read the courtyard instructions"] --> lay["Lay one lumber"]
    stock["Reclaim or order lumber"] --> lay
    lay --> kindle["Light the wood"]
    oil["Consecrate one flask of olive oil"] --> kindle
    kindle --> rite["Recite St. Michael’s prayer"]
    key["Key 3 opens the Vestry"] --> page["Read the prayer"]
    page --> rite
    rite --> pyre["Consecrated fire"]
    pyre --> ash["Burn one cursed object"]
    tapers["Black candles or spent tapers"] --> ash
```

The wood and oil are spent once. The fire stays lit between visits. The ritual uses the flask directly, so the player can perform it before buying the lantern. A marked object keeps the prayer without gaining a separate power. Burned pieces keep their cleanup credit and yield no gold. An empty candle position still accepts a white replacement.

### Other ways through the building

| Route | Requirement | Reach |
| --- | --- | --- |
| South doors 8 | **E** from either side | Fenced Courtyard (11) to Nave (0), West Gallery (1), East Passage (6) and Sanctuary (15) |
| Freight lift | West passage near the south end of the Nave | Ground floor, second-floor landing and Nave Roof (18) |
| Gallery doors 9 | **E** from either side | Second-floor landing to Choir Gallery (16), then Scriptorium (17) |
| Graveyard | Walk south from the courtyard | Central Walk (12), West Graves (13) and East Graves (14) |
| Either mausoleum marked XVIII | Claim the Grave Robber’s Key, find XVIII (`key`, index 17) at courtyard pile 66 | Both stairs lead to the Burial Chapel (19), Ossuary to the west (20) and Cistern to the east (21) |

**The grave key can come first.** Clearing pile 66 reveals a marker. The discovery itself opens both gates, even after a sale for 75 gold. The chapel handwheel runs the gas lamps. The cistern has its own drain valve.

## The three Sanshi shrines

Before entering the Nave, pick an olive in the courtyard or a lemon inside the graveyard gate. **Carry at least one fruit near a hungry shrine.** The worms devour anyone who approaches empty-handed. A lit lantern ward also holds them back. Keep the last fruit until you can withdraw safely.

The three pages can be found in any order, independently of Coyote. Key 2 opens the earliest route to a finished charm. The lift and the gallery doors are available from the start.

| Page ID | Where to look | What it unlocks |
| --- | --- | --- |
| `sanshi` | Nave · near the south entrance | Read **Daoist Sanshi** to learn the spirits’ weakness and conceal a charm in an offering. |
| `fu_recipe` | Archive · floor · key 2 | **Daoist Fu Charm** opens the workbench recipe and the supplies of yellow paper and red cinnabar ink. |
| `fu_prayer` | Scriptorium · floor · second floor | Read **Consecration of a Fu Charm** to learn the prayer that seals the written charm. |

```mermaid
flowchart TD
    archive["Key 2 · Archive"] --> recipe["Find Daoist Fu Charm"]
    recipe --> paper["Take yellow paper in the Archive"]
    recipe --> ink["Take cinnabar ink in the Scriptorium"]
    lift["Lift and gallery doors"] --> ink
    lift --> prayer["Read the Scriptorium prayer"]
    paper --> bench["Write a charm at the workbench"]
    ink --> bench
    prayer --> bench
    bench --> seal["Seal it with the Fu prayer"]
    lore["Read Daoist Sanshi in the Nave"] --> offering["Hide a charm in fruit"]
    seal --> offering
    olive["Courtyard olive"] -->|or| fruit["Carry one fruit"]
    lemon["Graveyard lemon"] -->|or| fruit
    fruit --> offering
    fruit -.-> feed["Plain fruit buys time"]
    offering --> one["Clear one shrine permanently"]
    one -->|Shrines remain| bench
    one -->|All three clear| done["Sanshi exorcised"]
```

1. **Gather supplies.** Press **E** once per sheet of yellow paper in the Archive and once per portion of red cinnabar ink in the Scriptorium. Both supplies are free and renewable. Carry up to three of each. If you find the prayer first, return for ink after finding the recipe.
2. **Prepare three charms.** At the east courtyard workbench, open **Recipes**. Each charm takes one sheet, one portion of ink and the Fu prayer. Finish the consecration before starting another. If interrupted, resume the same draft. Opening it again preserves your remaining supplies.
3. **Offer in any order.** Press **E** at a shrine and choose to hide one consecrated charm in the fruit. Each offering consumes one fruit and one charm. Check **I → Offerings** for progress.

| Floor | Shrine | Approach |
| --- | --- | --- |
| First | Nave | East wall near the south doors |
| Second | Scriptorium | East wall beyond the Choir Gallery |
| Roof | Nave Roof | East rail, accessible from the top lift stop |

**Plain fruit** feeds the worms until you move more than four metres away. They hunger again on your return. The game spends an ordinary olive first, then a carried lemon, then a blessed olive. A lemon left on the ground offers no protection. Offered lemons earn no gold. If you run out, lemons return after two minutes of play and olives after a game day. Both trees are outside the temple.

## Appalachian Death Token

| Page ID | Where it becomes available | What it teaches |
| --- | --- | --- |
| `death_token` | Music Room · key 7 · on top of the sheet music files | **Appalachian Death Token.** Be still when the bell rings of its own accord. The warning is optional. The upper drawer holds key 8. |

The Bell Chamber stretches roughly 18 metres east to x = 36.9. Watch the blood on the great bell. **While the eye is open and the bell tolls of its own accord, keep your feet still.** Looking around is safe. Walking, running or jumping calls an apparition out of the bell arch. Fague dies and returns to the trailer with his belongings. The lantern ward holds the apparition outside the light. The omen still claims him. Ringing either bell by hand is safe.

```mermaid
flowchart TD
    music["Music Room"] -.-> warning["Read the Death Token"]
    music --> drawer["Upper drawer · key 8"]
    drawer --> room["Bell Chamber"]
    room --> toll{"Eye open and bell tolling?"}
    toll -->|Yes| wait["Stand still until the toll ends"]
    wait --> walk["Advance in the quiet"]
    toll -->|No| walk
    walk -->|More ground| toll
    walk --> far["Reach the far end"]
    altar["Read El Naddaha"] --> page["Take the Ruqyah prayers"]
    far --> page
    far --> wash["Wash the bloody eye in silence"]
    kit["Warden · wash kit · 60 gold"] --> wash
    wash --> clear["Curse lifted permanently"]
```

At the far end, two tasks can be done in either order.

- **Recover Ruqyah.** Taking the altar dossier reveals the prayer sheet. A careful crossing is enough to collect it. You can leave with the bell still cursed.
- **End the omen.** Equip the wash kit, dip the sponge with right-click, aim at the painted eye and hold left click during a quiet interval. A clean bell stays safe on later visits. This wash is required for reconsecration and carries its own completion flag.

## Four pages for El Naddaha

### The bargain at the altar

Follow the central aisle through the Nave to the Sanctuary (15). Approaching the glowing Coyote on the altar starts a one-time conversation. Elder Denis Fague accepts the land’s help in exchange for a promise to give the land to a worthy Althuaghi ruler. Coyote disappears. His place on the altar holds the first journal page, **El Naddaha**.

Take the altar page with **E** to reveal the two recipes and the Ruqyah prayers. Find these three in any order as their rooms open. The brass keys and the Grave Robber’s Key can be found before or after the bargain. **J** reopens the journal.

The [journal catalogue](../assets/nile.json) contains the author’s **El Naddaha** dossier and **Simple Traditional Islamic Ruqyah for the NCO Exorcist**. Once collected in the Bell Chamber, the manuscript appears in the journal (**J**) and prayer book (**P**). Each recipe sheet unlocks a workbench recipe and teaches its prayer in the same discovery.

| Page ID | Where it becomes available | What it unlocks |
| --- | --- | --- |
| `nile_cotton` | Sanctuary altar · after Coyote disappears | **El Naddaha.** Buy cotton from the Warden, pour the consecrated bowl, drain the cistern, haul out the body and lay it on the bier. Each step still requires the preceding preparation. |
| `nile_oil` | Nave · south doors | **Oil recipe and Consecration of Olive Oil.** Bless one flask at the workbench. Anoint the cotton, then equip it in both ears. |
| `nile_water` | Archive · key 2 | **Water recipe and Consecration of Water.** Draw water from the Baptistry font after key 6. Combine the three consecrated ingredients and consecrate the whole bowl. |
| `nile_funeral` | Far end of the Bell Chamber · key 8 | **Ruqyah prayers.** Perform Ruqyah over the body on the chapel bier to free El Naddaha. |

### Preparation

```mermaid
flowchart TD
    altar["Coyote’s bargain"] --> dossier["Read El Naddaha on the altar"]
    dossier --> shop["Buy cotton · 2 gold"]
    dossier --> nave["Nave · oil recipe"]
    dossier --> archive["Archive · water recipe"]
    press["Press three olives"] -->|or| flask["One flask of olive oil"]
    buy["Warden · 8 gold"] -->|or| flask
    flask --> oil["Workbench · consecrate the oil"]
    nave --> oil
    shop --> ears["Field kit · anoint and equip cotton"]
    oil --> ears
    key["Key 6 · Baptistry"] --> font["Draw font water"]
    archive --> font
    font --> shrine["Shrine · consecrate water"]
    shrine --> mix["Workbench · mix the bowl"]
    salt["Shrine · consecrate rock salt"] --> mix
    sidr["Shrine · consecrate sidr leaves"] --> mix
    mix --> bowl["Workbench · consecrate the whole bowl"]
    bowl --> ready["Ready for the cistern"]
    ears --> ready
    spare["Spare flask"] -.-> ward["Shrine · lantern ward"]
```

At the **east courtyard workbench**, the **Recipes** tab is always visible. Each recipe appears when you find its page. The workbench displays the full prayer and automatically includes it in the blessing. You can select additional prayers. Both recipes are free to use. The 120-gold workshop upgrade covers restoration work.

- **Oil.** Buy cotton through **Supplies** at the Warden. Buy a flask or press three olives in the trailer. At the workbench, choose the oil recipe and light the four points of the cross to consecrate the flask. Press **I** anywhere to anoint and equip the cotton in the field kit.
- **Water.** Draw a bowl from the Baptistry font. At the trailer shrine to Jesus Christ, consecrate the water, rock salt and sidr leaves separately. At the workbench, use the water recipe to mix one portion of each consecrated ingredient. Complete the cross again to bless the whole bowl.

Additional prayers appear in the journal and at the shrine when found. Look for Light in the Nave, Labor in the Choir Gallery and Peace on the Central Walk. The trailer shrine can also consecrate olive oil directly for the lantern.

Each of the olive tree’s six branches bears fruit again one game day after picking. Gather salt by the graveyard gate and sidr by the olive tree or in the graveyard. The Warden also sells salt for 3 gold and sidr for 4. A second salt deposit lies inside the Cistern. Every ingredient needed before the descent is available above ground.

### Descent and release

```mermaid
flowchart TD
    key["Find XVIII"] --> vault["Cistern"]
    prep["Ears equipped + consecrated bowl"] --> offer["Pour and purify"]
    vault --> offer
    dossier["Altar dossier"] --> offer
    offer --> drain["Open drain valve"]
    drain --> haul["Winch up the body bag"]
    haul --> place["Carry west and lay on chapel bier"]
    dossier --> page["Bell Chamber · Ruqyah prayers"]
    key8["Key 8"] --> cross["Cross the Bell Chamber"]
    cross --> page
    place --> service["Hold E to perform Ruqyah"]
    page --> service
    service --> release["Elder Fague releases El Naddaha"]
    release --> nile["El Naddaha returns to the Nile"]
```

Keep the cotton equipped through the pour, drain and haul. The voice can lure an unprotected player into the water. **G** burns a separate flask of consecrated olive oil at half brightness for four minutes. Spirits stay outside that light. The song still carries across it.

Pour at the north lip of the cistern and use the valve on that rim. Once the water falls, use the winch. Carry the bag west. **Q** returns the load to the winch for another attempt. Lay the bag on the bier. With the Bell Chamber prayers in the journal, hold **E** to perform Ruqyah. As the binding breaks, Elder Fague says, “I release you, El Naddaha. Return home to the Nile, and seek balance.”

## Restoration and supplies

The restoration meter measures 3,888 points. Clearing all three Sanshi shrines, washing the eye from the bell and freeing El Naddaha are separate requirements for the ending. Sell or reclaim remaining salvage, or burn cursed candles in the courtyard firepit. Fruit can stay in the bag.

| Required work | How to proceed | Points |
| --- | --- | ---: |
| 2,684 pieces | Search furniture as well as floors, including the upper rooms, roof and three vaults | 2,684 |
| 157 washes | Buy the 60-gold wash kit. Scrub 20 floor marks, 50 wall faces, 84 graves and 3 sinks | 628 |
| 36 repairs | Pay 120 gold at the east courtyard workbench. Craft and fit 22 windows, 8 tiles and 6 woodwork parts | 576 |

Reclaim matching cargo or order missing materials through the Warden at 45 gold per unit, up to 12 per trip. All repairs together take 12 lumber, 16 stone, 44 glass and 36 metal. The optional firepit takes one additional lumber. A full hold or a supply order sends the Warden away for one minute. When funds run low, the lemon tree inside the graveyard gate provides four renewable fruit worth 15 gold each.

| Optional branch | Access |
| --- | --- |
| Night travel | The lantern costs 15 gold with ten minutes of ordinary fuel. A refill costs 5. From 18:00 until 07:00, sleep in the trailer until dawn to advance fruit growth and the Warden’s trip. |
| Upgrades | Bag I then II unlocks Broom I. Broom I unlocks scrap sorting. Broom II unlocks Warden range. Range II allows dispatch to reachable ground-floor stations. A locked destination requires its key. |
| Robots | Reach 25% restoration once. The first costs 420 gold and the second costs 680. Carry a robot down a mausoleum stair to let it patrol the vaults. |
| Survey Bell | At 50% restoration the Warden offers it for 240 gold. The tower bells are separate instruments. |
| White candles | Buy white candles for 1 gold each under **Warden → Supplies**. Press **E** at an empty candle position. Each of the 41 intact candles leaves one position when removed. Spent tapers are excluded. Replacements persist and leave the restoration meter unchanged. |

## Keeping the knot solvable

For each new action, record its prerequisite page, its earliest reachable room, what it consumes and what becomes accessible next. Place the page on the accessible side of its own gate. Give each expendable requirement a renewable source or a way to retry. Test both orders wherever independent branches meet.

Run these from the imported project root. [The route check](../tests/knot.gd) compares the table with [the compartment plan](../scripts/storage_plan.gd), the furniture labels and the actual page positions. [The storage test](../tests/storage.gd) walks the paths to the drawers. [The binding test](../tests/binding.gd) checks the ritual actions. Update the table, diagrams and route check together when a lock or page moves.

```sh
godot --headless --script res://tests/knot.gd
godot --headless --script res://tests/death_token.gd
godot --headless --script res://tests/storage.gd
godot --headless --script res://tests/binding.gd
```
