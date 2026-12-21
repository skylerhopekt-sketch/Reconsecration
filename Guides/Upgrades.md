# The Warden’s ledger

The Warden is the hovering salvage drone in the nave. The amber visor marks the place to turn in your first load. Start by the left pews for ordinary refuse, or pick up scrap on the right. Two pieces of scrap, delivered separately, pay for a bag with a gold piece to spare.

## First purchases

| Purchase | Price | Change in play |
| --- | ---: | --- |
| Hand | Free | One object per press. Walk it back and collect gold in person. |
| Bag I | 5 gold | Take five pieces on a single trip. |
| Bag II | 14 gold | Carry ten. The broom becomes available. |
| Straw broom | 20 gold | Hold left click. A 3.2 m stroke takes one object at a time. Sorting opens. |
| Birch broom | 40 gold | Each stroke can take two pieces. Warden upgrades open. |

## Where to spend the next coin

All four paths can be completed on one save. Numbers show each paid rank from left to right.

| Track | Ranks | Benefit by rank |
| --- | ---: | --- |
| Broom | 9 | 1, 2, 3, 4, 5, 7, 10, 13, 16 pieces per stroke |
| Bag | 9 | 5, 10, 16, 24, 36, 50, 72, 100, 140 slots |
| Scrap sorting | 7 | +1 to +7 gold for each ordinary piece delivered |
| Warden range | 6 | 3, 3.5, 4.2, 5, 5.8, 6.5 m |

**For a faster sweep**, put gold into the broom. Ranks increase reach, tempo and the width of the stroke. At IV the brass-bound broom catches metal along the sides of its arc. The final broom reaches 6.5 m. The stonework still stops a stroke. Press E to select a single object within 2.5 m.

**For a shorter walk**, buy Warden II and press X where you want to work. The drone follows a route through the doors. At IV it comes when the bag fills. At VI it pays you automatically within range and line of sight. A larger bag gives you more time between visits.

**For a stronger return**, take sorting after the straw broom. The first rank doubles the value of common trash. A 10-slot bag of bottles pays 20 gold, enough to put you halfway to the birch broom. At full sorting, ten tins bring 100 gold.

**For a complete collection**, keep all 25 finds in the journal. Selling them brings an extra 2,500 gold. The journal keeps a record of each sale. Either route can afford every upgrade. The scripted economy test tries a purchase on each delivery, prioritizing sorting, bag, broom and then Warden. It reaches full ranks in area 15 while keeping the collection, or area 14 when selling finds. Actual play varies with route and purchases.

## Design references

| Reference | Mechanic studied | Decision for Reconsecration |
| --- | --- | --- |
| [Playrooms](https://playroomswiki.wiki/guides/skills-and-upgrades/) | A ranked magnet gathers neighboring balls in a single pickup. | The broom acts on separate objects and the magnetic edge favors scrap. |
| [50 Trillion Grains of Sand](https://store.steampowered.com/app/5589520/50_Trillion_Grains_Of_Sand/) | Different progression paths and automated deliveries shorten hauling time. | The player can invest in collecting faster, carrying farther, earning more per piece or bringing the buyer to the work. |
| [Voices of the Void](https://voicesofthevoid.wiki.gg/wiki/Guides/Main_Computer) | Equipment can be delivered to the base and installed by hand. | The player sees the bag fill, swings the broom and meets a physical machine to get paid. |

Game balance lives in [vigil.json](../assets/vigil.json). The [ledger](../scripts/ledger.gd) controls purchase gates, masks, receipts and migration.
