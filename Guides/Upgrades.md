# The Warden’s ledger

The Warden is the faction’s buyer. His first post is in the nave. The amber visor marks the place to turn in your first load. Start by the left pews for ordinary refuse, or pick up scrap on the right. Two pieces of scrap, delivered separately, pay for a bag with a gold piece to spare.

The connecting lines show which ranks open the next branch. A lock marks a prerequisite. The diamonds record purchased ranks. A plus beside the price means you have enough gold. Click the upgrade or press its number to buy.

## First purchases

| Purchase | Price | Change in play |
| --- | ---: | --- |
| Hand | Free | One object per press. Walk it back and collect gold in person. |
| Bag I | 5 gold | Take five pieces on a single trip. |
| Bag II | 14 gold | Carry ten. The broom becomes available. |
| Straw broom | 20 gold | A 3.2 m stroke pushes one object. B switches to Gather. Sorting opens. |
| Birch broom | 40 gold | Each stroke can push or gather two pieces. Warden upgrades open. |

## The Survey Bell

Temple Reconsecration rises with each piece taken into your hand or bag. At 816 of 1,632 pieces the meter reads **50.00%**. Approach the stationary Warden, open **U** and press **5** to buy his **Survey Bell** for 240 gold. The purchase is permanent for that vigil.

Press **G** to mark the nearest loose item. The ring, plan and compass track the same piece for 12 seconds or until pickup. You can ring again after six seconds. The compass follows a route through open doorways. The mark moves with the item, even if your broom sends it into a different room. Each piece counts once toward 100%. Selling rare finds is optional.

## Where to spend the next coin

All four paths can be completed on one save. Numbers show each paid rank from left to right.

| Track | Ranks | Benefit by rank |
| --- | ---: | --- |
| Broom | 9 | 1, 2, 3, 4, 5, 7, 10, 13, 16 pieces per stroke |
| Bag | 9 | 5, 10, 16, 24, 36, 50, 72, 100, 140 slots |
| Scrap sorting | 7 | +1 to +7 gold for each ordinary piece delivered |
| Warden range | 6 | 3, 3.5, 4.2, 5, 5.8, 6.5 m |

**For a faster sweep**, put gold into the broom. Ranks increase reach, tempo, pushing force and the width of the stroke. At IV the brass-bound broom catches metal along the sides of its arc. The final broom reaches 6.5 m. The stonework still stops a stroke. Press E to select a single object within 2.5 m.

**For a shorter walk**, buy Warden I for 54 gold, then Warden II for 110. The second rank includes a station permit. Stand in any other area and press **R**. The Warden travels to a fixed post in that area and stays until you issue another order. The assignment persists across saves. Wait for him to arrive, then press **Q** within range and line of sight to trade. All six ranks extend his trading range.

**For directions**, open the plan with **P**. Press **X** to cancel a mark and locate the Warden. After a bell mark expires, a full bag automatically points back to him.

**For a stronger return**, take sorting after the straw broom. The first rank doubles the value of common trash. A 10-slot bag of bottles pays 20 gold, enough to put you halfway to the birch broom. At full sorting, ten tins bring 100 gold.

**For a complete collection**, keep all 25 finds in the journal. Selling them brings an extra 2,500 gold. The journal keeps a record of each sale. Either route can afford every upgrade. The scripted economy test follows the area numbers and tries a purchase on each delivery, prioritizing sorting, bag, broom and then Warden. With the bell, it reaches full ranks in area 16 while keeping the collection and making one extra delivery, or area 14 when selling finds. Actual play varies with route and purchases.

## Design references

| Reference | Mechanic studied | Decision for Reconsecration |
| --- | --- | --- |
| [Playrooms](https://playroomswiki.wiki/guides/skills-and-upgrades/) | A ranked magnet gathers neighboring balls in a single pickup. | The broom acts on separate objects and the magnetic edge favors scrap. |
| [50 Trillion Grains of Sand](https://store.steampowered.com/app/5589520/50_Trillion_Grains_Of_Sand/) | Different progression paths and automated deliveries shorten hauling time. | The player can invest in collecting faster, carrying farther, earning more per piece or choosing the buyer’s post. |
| [Voices of the Void](https://voicesofthevoid.wiki.gg/wiki/Guides/Main_Computer) | Equipment can be delivered to the base and installed by hand. | The player sees the bag fill, swings the broom and meets a physical machine to get paid. |

Game balance lives in [vigil.json](../assets/vigil.json). The [ledger](../scripts/ledger.gd) controls purchase gates, masks, receipts and migration.
