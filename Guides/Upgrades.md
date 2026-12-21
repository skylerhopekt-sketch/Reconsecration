# The Warden’s ledger

The Warden is the faction’s buyer. His first post is in the nave. The amber visor marks the place to turn in your first load. Start by the left pews for ordinary refuse, or pick up scrap on the right. Two pieces of scrap, delivered separately, pay for a bag with a gold piece to spare.

The connecting lines show which ranks open the next branch. A lock marks a prerequisite. The diamonds record purchased ranks. A plus beside the price means you have enough gold. Open **Esc → Upgrades** and click a seal to buy a rank. The Warden offers the lantern and Survey Bell in person.

## First purchases

| Purchase | Price | Change in play |
| --- | ---: | --- |
| Hand | Free | Left-click to take one piece. Right-click to nudge it. |
| Bag I | 5 gold | Take five pieces on a single trip. |
| Bag II | 14 gold | Carry ten. The broom becomes available. |
| Straw broom | 20 gold | Left-click to push one object within 3.2 m. Right-click to gather. Sorting opens. |
| Birch broom | 40 gold | Each stroke can push or gather two pieces. Warden upgrades open. |

## Light and sound

A **15-gold lantern** clips to the belt and frees your main hand for the broom or Survey Bell. Middle-click to toggle the flame, or select the belt slot in **Tab → Equipment**. Turn the mouse wheel to cycle through the items you own. The bag holds your load through every switch.

Temple Reconsecration rises with each piece taken into your hand or bag. At 816 of 1,632 pieces the meter reads **50.00%**. Approach the stationary Warden and press **E** to sell any load. Press **E** with empty cargo to browse his stock and buy the **Survey Bell** for 240 gold. The purchase is permanent for that vigil.

Equip the bell and left-click to mark the nearest accessible item on the floor or in storage. Right-click to silence it. The ring, plan and compass track the same piece for 12 seconds or until pickup. You can ring again after six seconds. If a piece is inside furniture, follow the compass to the marked handle. The bell skips rooms whose keys you still need. The mark moves with the item, even if your broom sends it into a different room. Each piece counts once toward 100%. Selling rare finds is optional.

## Where to spend the next coin

All four paths can be completed on one save. Numbers show each paid rank from left to right.

| Track | Ranks | Benefit by rank |
| --- | ---: | --- |
| Broom | 9 | 1, 2, 3, 4, 5, 7, 10, 13, 16 pieces per stroke |
| Bag | 9 | 5, 10, 16, 24, 36, 50, 72, 100, 140 slots |
| Scrap sorting | 7 | +1 to +7 gold for each ordinary piece delivered |
| Warden range | 6 | 3, 3.5, 4.2, 5, 5.8, 6.5 m |

**For a faster sweep**, put gold into the broom. Ranks increase reach, tempo, pushing force and the width of the stroke. At IV the brass-bound broom catches metal along the sides of its arc. The final broom reaches 6.5 m. The stonework still stops a stroke. Switch to your hand to take a single object within 2.5 m.

**For a shorter walk**, buy Warden I for 54 gold, then Warden II for 110. The second rank includes a station permit. Stand in another accessible area and choose **Tab → Assign Warden here**. The Warden travels to a fixed post in that area and stays until you issue another order. The assignment persists across saves. Wait for him to arrive, then press **E** within range and line of sight to trade. All six ranks extend his trading range.

**For directions**, open the plan with **M**. Press **X** to cancel a mark and locate the Warden. After a bell mark expires, a full bag automatically points back to him.

**For a stronger return**, take sorting after the straw broom. The first rank doubles the value of common trash. A 10-slot bag of bottles pays 20 gold, enough to put you halfway to the birch broom. At full sorting, ten tins bring 100 gold.

**For a complete collection**, clear the debris surrounding each rare find and press **E** to recover it. Open **Esc → Finds** to see each entry. Selling all 25 brings an extra 2,500 gold. The journal keeps a record of each sale. If you plan to keep them all, prioritizing sorting before the lantern increases early income. The economy test affords all 31 ranks and both purchases with every find kept by waiting until Sorting IV to buy the lantern. The upgrade tree remains available after the final delivery.

## Design references

| Reference | Mechanic studied | Decision for Reconsecration |
| --- | --- | --- |
| [Playrooms](https://playroomswiki.wiki/guides/skills-and-upgrades/) | A ranked magnet gathers neighboring balls in a single pickup. | The broom acts on separate objects and the magnetic edge favors scrap. |
| [50 Trillion Grains of Sand](https://store.steampowered.com/app/5589520/50_Trillion_Grains_Of_Sand/) | Different progression paths and automated deliveries shorten hauling time. | The player can invest in collecting faster, carrying farther, earning more per piece or choosing the buyer’s post. |
| [Voices of the Void](https://voicesofthevoid.wiki.gg/wiki/Guides/Main_Computer) | Equipment can be delivered to the base and installed by hand. | The player sees the bag fill, swings the broom and meets a physical machine to get paid. |

Game balance lives in [vigil.json](../assets/vigil.json). The [ledger](../scripts/ledger.gd) controls purchase gates, masks, receipts and migration.
