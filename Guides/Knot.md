# The knot

**Design map · full spoilers** &nbsp; [One-page map](Knot.svg) · [Key order](#the-eight-brass-keys) · [Firepit](#the-courtyard-firepit) · [Witchcraft Jars](#the-two-witchcraft-jars) · [Dimidium-Lazarus](#dimidium-lazarus) · [Sanshi](#the-three-sanshi-shrines) · [The bell](#appalachian-death-token) · [El Naddaha](#four-pages-for-el-naddaha) · [Verification](#keeping-the-knot-solvable)

Six threads meet at the ending. Restore the fabric of the temple, free both trees, drive the Sanshi from three shrines, wash the eye from the great bell and release both Dimidium-Lazarus and El Naddaha. The work can overlap. In the diagrams, arrows into a shared step mean **all** its requirements apply. An edge marked **or** offers a choice. Dotted paths are optional.

### What Fague can see

Place each prerequisite document where Fague can reach it with what he already knows. Reading its text unlocks the associated objects and actions. A filed page that Fague has yet to read stays locked for this purpose. Keep ordinary doors, shared tools and hazards independent of these discoveries. For example, the hatch works before the jars appear, and the Sanshi can attack before Fague learns their name.

Keep instructions in the documents. The reticle gives a short verb when an action is possible. **I** opens the supply pouch, where players can inspect and use what they carry. The pouch and map leave the route for the player to work out.

## Where the paths meet

```mermaid
flowchart TD
    office["Trailer office"] --> court["Fenced Courtyard"]
    court --> nave["South doors · Nave"]
    court --> key["Find XVIII · Grave Robber’s Key"]
    court --> supplies["Warden, workbench and shrine"]
    nave --> key1["Key 1 opens the Council Room"]
    key1 --> key2["Key 2 opens the Archive"]
    key2 --> key3["Key 3 opens the Vestry"]
    key3 --> brass["Keys 4 through 8"]
    key3 --> prayer["St. Michael on the dresser"]
    court --> guide["Read A Fire for Cursed Things"]
    guide --> fire["Consecrate the firepit"]
    prayer --> fire
    supplies --> fire
    nave --> roots["Hatch to basement and Root Cavern"]
    roots --> jars["Collect the two jars"]
    nave --> hatch["Read Witchcraft Jars"]
    hatch --> jars
    jars --> trees["Burn each jar and bless its tree"]
    fire --> trees
    trees --> finish["Reconsecration"]
    roots --> access["All work sites accessible"]
    nave --> coyote["Sanctuary altar · Coyote’s bargain"]
    coyote --> altar["Read El Naddaha at the altar"]
    nave --> lift["Lift · upper floor and roof"]
    key --> vaults["Either mausoleum · three vaults"]
    key1 --> page["Read Black Candles and White"]
    page --> vigil["Complete the Ossuary vigil"]
    vaults --> vigil
    fire --> vigil
    supplies --> vigil
    vigil --> lazarus["Wash the blood and release Dimidium-Lazarus"]
    lazarus --> finish
    brass --> access
    lift --> access
    vaults --> access
    access --> restored["Restore temple and settle cargo"]
    supplies --> restored
    nave --> lore["Read Daoist Sanshi"]
    key2 --> recipe["Read the Fu recipe in the Archive"]
    lift --> script["Reach the Scriptorium"]
    recipe --> paper["Take the yellow paper"]
    recipe --> ink["Take the cinnabar ink"]
    script --> ink
    script --> seal["Read the Fu prayer"]
    seal --> charms["Seal three Fu Charms"]
    paper --> charms
    ink --> charms
    charms --> offerings["Offer fruit at each shrine"]
    trees -->|"First tree freed"| offerings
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
    restored --> finish
    release --> finish
    wash --> finish
    clear --> finish
    supplies -.-> candles["Replace 41 ordinary candles"]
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

## The courtyard firepit

The little table stands between the trailer steps and the west planter. The stone ring and matches appear when Fague reads the sheet on the table. **Both fruit trees begin barren.** The Warden sells the oil needed for the first fire. Use salvage and finds to pay for supplies.

| Page | Location | Discovery |
| --- | --- | --- |
| `firepit` | Courtyard · little table west of the stone ring | Reading **A Fire for Cursed Things** reveals the ring and matches and adds one unit of lumber to the Warden’s order allowance. |
| `michael` | Vestry · dresser top · key 3 | Read **Prayer to St. Michael the Archangel** to learn it at the trailer shrine. The fourth key remains accessible in the middle drawer. |

```mermaid
flowchart TD
    guide["Read the courtyard instructions"] --> lay["Lay the lumber"]
    stock["Reclaim or order lumber"] -->|or| wood["One measure of wood"]
    reserve["Warden’s emergency supplies"] -->|or| wood
    wood --> lay
    lay --> kindle["Light the wood"]
    shop["Buy olive oil for 8 gold"] --> bless["Seal a flask at the shrine"]
    bless -->|or| oil["One flask of consecrated oil"]
    reserve -->|or| oil
    oil --> kindle
    kindle --> rite["Recite St. Michael’s prayer"]
    key["Key 3 opens the Vestry"] --> page["Read the prayer"]
    page --> rite
    rite --> pyre["Consecrated fire"]
    pyre --> jars["Burn each witchcraft jar separately"]
    pyre --> tapers["Burn the four inner Ossuary tapers"]
    pyre -.-> ash["Burn ordinary black candles or spent tapers"]
```

Use **E** once for each available step at the ring. **Lay lumber** spends one measure of wood. **Light fire** spends one flask of consecrated olive oil. **Pray** recites St. Michael’s prayer and turns the flame white. The hearth itself shows the changes. The Lord’s Prayer suffices to bless the oil at the trailer shrine. The fire stays consecrated between visits. Reserve a separate flask for the lantern.

**If money runs out**, read the firepit instructions and visit the Warden when he is at his post. If the missing materials cost more than you have, choose **Supplies → Request fire supplies**. The Warden sends the missing lumber or consecrated oil straight to the pit. This keeps the first fire within reach even after the last sale.

At the white flame, **E** opens a confirmation only when Fague carries something the fire accepts. Use **Previous** and **Next** to choose an object, then **Burn** to consume it or **Keep** to step away. The fire accepts each root jar individually, along with the four inner Ossuary tapers for [Dimidium-Lazarus](#dimidium-lazarus). Ordinary black candles and spent tapers can also go into the fire. Each burned piece of salvage keeps its cleanup credit and yields no gold. An empty candle position still accepts a white replacement.

## The two witchcraft jars

| Page | Location | Discovery |
| --- | --- | --- |
| `witch_jars` | Nave (0) · ladder hatch in the east aisle | Read **Witchcraft Jars** to reveal the two jars among the roots and make them collectible. |

Follow the central aisle north past the hungry shrine, then turn east. The hatch lies at world **x 6.65, z −9**. Press **E** at the hatch to enter the **Temple Basement (22)**. Walk through the south arch into the **Root Cavern (23)**. Each room holds six piles of ten pieces. The ladder works independently of the sheet, the brass locks and both mausoleums.

```mermaid
flowchart TD
    hatch["Nave hatch"] --> page["Read Witchcraft Jars"]
    hatch --> cellar["Descend the Nave ladder"]
    cellar --> cave["South arch into the Root Cavern"]
    cave --> east["Take the olive jar in the east"]
    cave --> south["Take the lemon jar in the south"]
    page --> east
    page --> south
    east --> oliveFire["Burn olive jar"]
    south --> lemonFire["Burn lemon jar"]
    fire["Consecrated courtyard fire"] --> oliveFire
    fire --> lemonFire
    oliveFire --> olive["Pray at the courtyard olive"]
    lemonFire --> lemon["Pray at the graveyard lemon"]
    olive -->|or| fruit["Fruit for the Sanshi"]
    lemon -->|or| fruit
    olive --> both["Both trees freed"]
    lemon --> both
```

Press **E** at each jar. Each has its own quest slot, so the two fit alongside a full bag. You can take them in either order, before or after lighting the fire. Return up the ladder. At the blessed firepit, press **E**, choose a jar and burn it. Repeat for the other jar.

| Jar | Roots in the cavern | Where to finish the rite | Reward |
| --- | --- | --- | --- |
| Olive | East, under the courtyard | Face the olive trunk east of the workbench and press **E** to pray to St. Michael | Six branches. Three olives press into one flask. |
| Lemon | South, near the cavern wall | Face the lemon trunk just inside the graveyard gate and press **E** to pray to St. Michael | Four branches. Each lemon sells for 15 gold. |

A jar’s destruction frees only its own tree for prayer. Leaves unfurl as the curse lifts. **Either tree can supply all three Sanshi offerings. Both trees must recover to finish reconsecration.** The prayer also appears at the trailer shrine, where its mark on an ordinary item grants no independent bonus.

## Other ways through the building

| Route | Requirement | Reach |
| --- | --- | --- |
| South doors 8 | **E** from either side | Fenced Courtyard (11) to Nave (0), West Gallery (1), East Passage (6) and Sanctuary (15) |
| Freight lift | West passage near the south end of the Nave | Ground floor, second-floor landing and Nave Roof (18) |
| Gallery doors 9 | **E** from either side | Second-floor landing to Choir Gallery (16), then Scriptorium (17) |
| Nave ladder | **E** at the east aisle hatch | Temple Basement (22), then south through the arch into the Root Cavern (23) |
| Graveyard | Walk south from the courtyard | Central Walk (12), West Graves (13) and East Graves (14) |
| Either mausoleum marked XVIII | Claim the Grave Robber’s Key, find XVIII (`key`, index 17) at courtyard pile 66 | Both stairs lead to the Burial Chapel (19), Ossuary to the west (20) and Cistern to the east (21) |

**The grave key can come first.** Clearing pile 66 reveals a marker. The discovery itself opens both gates, even after a sale for 75 gold. The chapel handwheel runs the gas lamps. The cistern has its own drain valve.

## Dimidium-Lazarus

| Page | Location | Discovery |
| --- | --- | --- |
| `lazarus` | Council Room · first desk on the right · key 1 | Read **Black Candles and White** to reveal Dimidium-Lazarus, the eight tapers and the blood on his tomb. The Warden can now sell four more white candles. |

Take either mausoleum stair and go west from the Burial Chapel. Eight tapers burn in the Ossuary. **He Who Did Not Return** stands beneath the brass ring at the crossing. The inner half of each eye is red. His tomb lies against the west wall. Keep the lantern ward lit against hunters on both trips.

```mermaid
flowchart TD
    key["Key 1 · Council Room"] --> page["Read Black Candles and White"]
    page --> vigil["Ossuary vigil"]
    find["Find XVIII · either mausoleum"] --> vigil
    vigil --> inner["Take four inner tapers"]
    fire["Bless the courtyard fire"] --> burn["Burn each taper"]
    inner --> burn
    burn --> light["Light each matching socket"]
    wax["Warden · four white candles"] --> light
    vigil --> prayer["Say the Lord’s Prayer at the west tomb"]
    light --> wash["Wash the blood"]
    prayer --> wash
    kit["Wash kit · 60 gold"] --> wash
    wash --> release["Release Dimidium-Lazarus"]
```

1. Press **E** at the inward-facing candle on each of the four banks of tombs. Leave the outer flames burning. Each inner taper has its own quest slot, so a full bag is fine.
2. Return to the [blessed fire](#the-courtyard-firepit). Press **E** and burn each taper. Each one frees its own socket for white wax.
3. Buy four white candles for **1 gold each** under **Warden → Supplies**. Back in the Ossuary, press **E** at each empty socket. Even if all 41 ordinary candles have been replaced, the Warden has enough wax for the vigil.
4. Press **E** at the tomb in the west wall to say the Lord’s Prayer. Fague knows it from the start. You can pray on either visit. The map marks the tomb after you read the report. The flames and the red in the spirit’s eyes show which banks have been restored.
5. **Wash last.** Count four white flames and make sure Fague has prayed. Equip the wash kit, dip the sponge with right click and hold left click on the blood. An early scrub kills Fague even inside the lantern ward. The prayer and each taper’s progress survive his death.

The two rites below ground are independent. You can release Dimidium-Lazarus while the cistern is still full, or finish El Naddaha’s rites first.

## The three Sanshi shrines

Until the first tree recovers, give each shrine a wide berth. **Carry at least one olive or lemon near a hungry shrine.** The worms devour anyone who approaches empty-handed. A lit lantern ward also holds them back. Keep the last fruit until you can withdraw safely.

The three pages can be found in any order, independently of Coyote. Key 2 opens the earliest route to a finished charm. The lift and the gallery doors are available from the start.

| Page ID | Where to look | What it unlocks |
| --- | --- | --- |
| `sanshi` | Nave · near the south entrance | Read **Daoist Sanshi** to identify the spirits. If Fague carries a sealed Fu Charm, the next fruit offering conceals it automatically. |
| `fu_recipe` | Archive · floor · key 2 | Reading **Daoist Fu Charm** opens the workbench recipe and reveals the yellow paper and cinnabar ink. |
| `fu_prayer` | Scriptorium · floor · second floor | Read **Consecration of a Fu Charm** to learn the prayer that seals the written charm. |

```mermaid
flowchart TD
    archive["Key 2 · Archive"] --> recipe["Read Daoist Fu Charm"]
    recipe --> paper["Take yellow paper in the Archive"]
    recipe --> ink["Take cinnabar ink in the Scriptorium"]
    lift["Lift and gallery doors"] --> ink
    lift --> prayer["Read the Scriptorium prayer"]
    paper --> bench["Write a charm at the workbench"]
    ink --> bench
    prayer --> bench
    bench --> seal["Seal it with the Fu prayer"]
    olive["Blessed courtyard olive"] -->|or| fruit["Carry one fruit"]
    lemon["Blessed graveyard lemon"] -->|or| fruit
    fruit --> offer["Press E at a hungry shrine"]
    offer --> ready{"Lore read and charm carried?"}
    lore["Read Daoist Sanshi in the Nave"] -.-> ready
    seal -.-> ready
    ready -->|No| feed["Plain fruit buys time"]
    ready -->|Yes| one["Consume fruit and charm to clear shrine"]
    one -->|Three clear| done["Sanshi exorcised"]
```

1. **Gather supplies.** Press **E** once per sheet of yellow paper in the Archive and once per portion of red cinnabar ink in the Scriptorium. The recipe reveals three portions of each. Each pickup removes a portion from view. Committing it to a draft leaves the corresponding place on the table empty. If you find the prayer first, return for ink after reading the recipe.
2. **Prepare three charms.** At the east courtyard workbench, open **Recipes**. Each charm takes one sheet, one portion of ink and the Fu prayer. Finish the consecration before starting another. If interrupted, resume the same draft. Opening it again preserves your remaining supplies.
3. **Offer in any order.** Press **E** once at a hungry shrine. If Fague has read **Daoist Sanshi** and carries a consecrated charm, he slips it into the fruit automatically. One fruit and one charm clear the shrine permanently. Otherwise the worm takes the fruit alone. The altar changes immediately, and the worm’s presence tells you whether it remains bound.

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
    altar["Read El Naddaha"] --> page["Read the Ruqyah prayers"]
    far --> page
    far --> wash["Wash the bloody eye in silence"]
    kit["Warden · wash kit · 60 gold"] --> wash
    wash --> clear["Curse lifted permanently"]
```

At the far end, two tasks can be done in either order.

- **Recover Ruqyah.** Reading the altar dossier reveals the prayer sheet. A careful crossing is enough to read it. You can leave with the bell still cursed.
- **End the omen.** Equip the wash kit, dip the sponge with right-click, aim at the painted eye and hold left click during a quiet interval. A clean bell stays safe on later visits. This wash is required for reconsecration and carries its own completion flag.

## Four pages for El Naddaha

### The bargain at the altar

Follow the central aisle through the Nave to the Sanctuary (15). Approaching the glowing Coyote on the altar starts a one-time conversation. Elder Denis Fague accepts the land’s help in exchange for a promise to give the land to a worthy Althuaghi ruler. Coyote disappears. His place on the altar holds the first journal page, **El Naddaha**.

Read the altar page with **E** to reveal the two recipes and the Ruqyah prayers. Read these three in any order as their rooms open. The brass keys and the Grave Robber’s Key can be found before or after the bargain. **J** reopens the journal.

The [journal catalogue](../assets/nile.json) contains the author’s **El Naddaha** dossier and **Simple Traditional Islamic Ruqyah for the NCO Exorcist**. Reading the Bell Chamber manuscript adds it to the journal (**J**) and prayer book (**P**). Reading each recipe sheet unlocks a workbench recipe and teaches its prayer.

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
    dossier --> nave["Read the oil recipe in the Nave"]
    dossier --> archive["Read the water recipe in the Archive"]
    press["Press six olives after the tree recovers"] -->|or| flask["Two flasks of olive oil"]
    buy["Warden · 8 gold per flask"] -->|or| flask
    flask --> oil["Workbench · bless one flask"]
    nave --> oil
shop --> ears["Pouch · anoint and equip cotton"]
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
    flask --> ward["Shrine · bless the other flask"]
    lamp["Lantern · 15 gold"] --> protect["G · light the ward"]
    ward --> protect
    protect --> ready
```

At the **east courtyard workbench**, the **Recipes** tab appears after the first recipe is read. Each additional recipe joins the list as Fague reads its page. The oil and water recipes include their respective prayers in the blessing. You can select additional prayers. Both recipes are free to use. The 120-gold workshop upgrade covers restoration work.

- **Oil.** Buy cotton through **Supplies** at the Warden. Set aside **two flasks** for the cistern. Buy them for 8 gold each or press three olives per flask from the freed tree. Use the oil recipe at the workbench for the first flask. Press **I** to anoint and equip the cotton. Bless the second flask at the trailer shrine or use the oil recipe again. Press **G** to light the lantern ward before entering the catacombs.
- **Water.** Draw a bowl from the Baptistry font. At the trailer shrine to Jesus Christ, consecrate the water, rock salt and sidr leaves separately. At the workbench, use the water recipe to mix one portion of each consecrated ingredient. The recipe selects the water prayer. Click **Consecrate** to bless the whole bowl.

Additional prayers appear in the journal and at the shrine when found. Look for Light in the Nave, Labor in the Choir Gallery and Peace on the Central Walk. The trailer shrine can also consecrate olive oil directly for the lantern.

Once blessed, the olive tree’s six branches bear fruit again one game day after picking. Gather salt by the graveyard gate and sidr by the olive tree or in the graveyard. The Warden also sells salt for 3 gold and sidr for 4. A second salt deposit lies inside the Cistern. Every ingredient needed before the descent is available above ground.

### Descent and release

A hunter can appear in the vaults at any hour. Carry a separate flask for the lantern. In the automated walk, one 240-second flask covers the descent, purification, haul, funeral rites and return to the east gate. Light keeps the hunters away. Only the anointed cotton stops the voice.

```mermaid
flowchart TD
    key["Find XVIII"] --> vault["Cistern"]
    ward["Lantern ward lit"] --> vault
    prep["Ears equipped + consecrated bowl"] --> offer["Pour and purify"]
    vault --> offer
    dossier["Altar dossier"] --> offer
    offer --> drain["Open drain valve"]
    drain --> haul["Winch up the body bag"]
    haul --> place["Carry west and lay on chapel bier"]
    dossier["Read the altar dossier"] --> page["Read Ruqyah in the Bell Chamber"]
    key8["Key 8"] --> cross["Cross the Bell Chamber"]
    cross --> page
    place --> service["Hold E to perform Ruqyah"]
    page --> service
    service --> release["Elder Fague releases El Naddaha"]
    release --> nile["El Naddaha returns to the Nile"]
```

Keep the cotton equipped through the pour, drain and haul. The voice can lure an unprotected player into the water. The ward keeps hunting apparitions away. El Naddaha’s song carries across the light. Each flask gives **240 seconds** of protection. Bring spare oil for a longer search.

Pour at the north lip of the cistern and use the valve on that rim. Once the water falls, use the winch. Carry the bag west. **Q** returns the load to the winch for another attempt. Lay the bag on the bier. After reading the Bell Chamber prayers, hold **E** to perform Ruqyah. As the binding breaks, Elder Fague says, “I release you, El Naddaha. Return home to the Nile, and seek balance.”

## Hunting apparitions

After dark, apparitions hunt in the open air, including the roof. In the catacombs they hunt day and night. At the start of the game a hunter can appear after four seconds of exposure. Each quarter of restoration adds five seconds to that grace period. Once the red-eyed spirit gives chase, contact kills Fague. Hold **Shift** to run for shelter in the trailer, temple interior, Temple Basement or Root Cavern.

Press **G** with a lantern and consecrated oil to raise the ward. Its beam and halo burn at half brightness. Ordinary lamp oil illuminates the ground but leaves Fague exposed. Press **G** again in shelter to conserve the remaining time. The bell still demands stillness, and the cistern still requires anointed cotton.

## Restoration and supplies

The restoration meter measures **4,008 points**. Freeing both trees, clearing the three Sanshi shrines, washing the eye from the bell and releasing Dimidium-Lazarus and El Naddaha are separate requirements for the ending. The blood on the west tomb counts toward the vigil alone. Sell or reclaim remaining salvage, or burn cursed candles in the courtyard firepit. Fruit can stay in the bag.

| Required work | How to proceed | Points |
| --- | --- | ---: |
| 2,804 pieces | Search furniture and floors across 24 rooms and 144 piles, including the Temple Basement, Root Cavern and three burial vaults | 2,804 |
| 157 washes | Buy the 60-gold wash kit. Scrub 20 floor marks, 50 wall faces, 84 graves and 3 sinks | 628 |
| 36 repairs | Pay 120 gold at the east courtyard workbench. Craft and fit 22 windows, 8 tiles and 6 woodwork parts | 576 |

Reclaim matching cargo or order missing materials through the Warden at 45 gold per unit, up to 12 per trip. All repairs together take 12 lumber, 16 stone, 44 glass and 36 metal. The firepit takes one additional lumber. A full hold or a supply order sends the Warden away for one minute. Once blessed, the lemon tree provides four renewable fruit worth 15 gold each.

| Optional branch | Access |
| --- | --- |
| Sleeping until dawn | From 18:00 until 07:00, sleep in the trailer to advance fruit growth and the Warden’s trip. A lantern costs 15 gold with ten minutes of ordinary fuel. A refill costs 5. |
| Upgrades | Bag I then II unlocks Broom I. Broom I unlocks scrap sorting. Broom II unlocks Warden range. Range II allows dispatch to reachable ground-floor stations. A locked destination requires its key. |
| Robots | Reach 25% restoration once. The first costs 420 gold and the second costs 680. Carry a robot down a mausoleum stair to let it patrol the vaults. |
| Survey Bell | At 50% restoration the Warden offers it for 240 gold. The tower bells are separate instruments. |
| Ordinary white candles | Buy white candles for 1 gold each under **Warden → Supplies**. Press **E** at an empty candle position. Spent tapers leave no socket. The 41 ordinary replacements are optional. The four required Ossuary sockets bring the total to **45**. |

## Keeping the knot solvable

For each new action, record its prerequisite page, its earliest reachable room, what it consumes and what becomes accessible next. Place the page on the accessible side of its own gate. Check visibility, target selection and saved state before reading, after reading and after use. Give each expendable requirement a renewable source, a way to retry or exactly enough protected stock for every use. Test both orders wherever independent branches meet.

Run these from the imported project root. [The route check](../tests/knot.gd) compares the table with [the compartment plan](../scripts/storage_plan.gd), the furniture labels and the actual page positions. [The storage test](../tests/storage.gd) walks the paths to the drawers. [The binding test](../tests/binding.gd) checks the ritual actions. Update the table, diagrams and route check together when a lock or page moves.

```sh
godot --headless --script res://tests/knot.gd
godot --headless --script res://tests/firepit.gd
godot --headless --script res://tests/lazarus.gd
godot --headless --script res://tests/sanshi.gd
godot --headless --script res://tests/voice.gd
godot --headless --script res://tests/cellar.gd
godot --headless --script res://tests/pursuit.gd
godot --headless --script res://tests/death_token.gd
godot --headless --script res://tests/storage.gd
godot --headless --script res://tests/binding.gd
```
