# Documents in the temple

Use [Document-Template.txt](Document-Template.txt) for each draft. Only a title and the text are essential. Choose a flyer, document, letter or report. Leave the byline and date blank for an unsigned or undated piece. Keep any placement requests in the notes below the text.

The two reusable designs are [the flyer](../assets/folio_flyer.svg) and [the document sheet](../assets/folio_document.svg). Letters and reports share the document sheet. The reader lays out the text separately, so you can revise a page without redrawing it.

## Reading

Aim at a paper and press **E**. The sheet opens over the dimmed room. Select earlier titles on the left and turn long pages with the arrow keys or wheel. Press **Esc** to resume. Return through **J** or **Esc → Finds → Documents**. Select a title to read it again. The journal remembers which pages you have opened. Paperwork stays with the player, leaves the carry slots free and has no cash value. The temple meter counts only cleanup.

### Discovery before visibility

Put the clue in the document itself. Keep the page reachable before any object, ability or action that depends on it. Use `book.archive.has_read(id)` to check whether Fague has read it. A filed, unopened sheet grants nothing. In normal play, picking up a document opens it immediately.

For a hidden object, check its mesh, collision, reticle, interaction, map marker and entry in the shop or workbench. Reveal each at the appropriate moment. When the player uses up a supply, remove both its model and its action. Keep shared scenery and independent hazards in place. The supply pouch (**I**) shows the ritual items Fague carries alongside his ordinary supplies. Keep solutions and locations out of prompts, status messages and death text.

## Letter from President Dane

**Letter from President Dane** (`dane_letter`) hangs just to the right of the trailer door, inside the office. Fague can read it from his starting position. President Dane assigns him to reconsecrate the temple in Kennesaw, Georgia. Reading the letter is optional.

## Black Candles and White

**Black Candles and White** (`lazarus`) lies on the first desk on the right in the Council Room. Reading it reveals the spirit, tapers and blood in the western Ossuary. The Warden can sell four additional white candles. The four inner tapers follow the same custody rules as the root jars. Each has its own socket, and each must pass through the blessed courtyard fire. The outer tapers keep their vigil.

The opening draws on [Kingsbury and Chesnut’s account of votive colors in Santa Muerte devotion](https://pmc.ncbi.nlm.nih.gov/articles/PMC7485595/). Some devotees petition with black wax for protection or vengeance, and with white for cleansing and peace. Dimidium-Lazarus, the arrangement of the tapers and the rite at the tomb belong to the fiction of *Reconsecration*.

## The courtyard firepit

**A Fire for Cursed Things** (`firepit`) lies on the courtyard table near the west planter. Reading it reveals the stone ring and matches and adds one measure of lumber to the order allowance. Players short of gold can choose **Supplies → Request fire supplies** at the Warden. Use **E** for each available step at the ring. Lay one measure of lumber, light it with a flask of consecrated olive oil and recite the prayer found in the Vestry. Once the flame turns white, **E** opens the selection for a carried object. **Burn** confirms its destruction. **Keep** cancels.

## Prayer to St. Michael the Archangel

The sheet marked `michael` rests on the Vestry dresser above the fourth key. Key 3 opens the room. Reading the page adds the complete prayer to the journal and the list at the trailer shrine. An ordinary item can bear this prayer alone or alongside others. The mark grants no additional bonus. Reciting it at the lit firepit consecrates the fire. Reciting it at a tree after burning its jar restores that tree.

## Witchcraft Jars

| ID | Title | Placement and purpose |
| --- | --- | --- |
| `witch_jars` | Witchcraft Jars | A sealed sheet on the ladder hatch in the Nave’s east aisle, room 0. Reading it reveals the two buried jars. The ladder works independently. |

The sheet rests at world coordinates `[6.27, 0.064, -9.04]`, just west of the hatch center. Keep its seal visible from the aisle. A player must be able to read it and reach the ladder before the trees bear fruit. Keep the approach clear of the hungry shrine.

The ladder leads to the Temple Basement (22). The south arch opens into the Root Cavern (23). Each jar occupies a separate quest slot. The [route map](Knot.md#the-two-witchcraft-jars) follows each jar from its roots to the courtyard fire, then back to the matching tree for the final prayer. A single copy of St. Michael’s prayer serves the fire and both trees.

## Three documents for the Sanshi

These pages in [documents.json](../assets/documents.json) teach the [Sanshi rite](Knot.md#the-three-sanshi-shrines). Keep the prayer and the recipe on separate sheets. Players may reach the Scriptorium first by lift.

| ID | Title | Placement and purpose |
| --- | --- | --- |
| `sanshi` | Daoist Sanshi | Near the south entrance to the Nave. Reading the lore enables the concealed offering. |
| `fu_recipe` | Daoist Fu Charm | On the Archive floor beyond the second brass lock. Reading it opens the workbench recipe and reveals both material supplies. |
| `fu_prayer` | Consecration of a Fu Charm | On the Scriptorium floor beyond the Choir Gallery. Reading it adds the prayer to **P** and enables consecration. |

Keep each sheet within reach before the shrine on its floor has been cleared. The worms can attack from the start. Once either tree recovers, the player can carry an olive or lemon for safe passage. Three sheets of yellow paper and three portions of red cinnabar ink are available. Each draft spends one of each. One learned prayer serves all three charms.

Press **E** to offer fruit directly. Fague hides one sealed charm in the offering automatically if he carries one and has read **Daoist Sanshi**. Otherwise the spirit accepts plain fruit and remains bound. The shrine’s appearance conveys the result.

## Appalachian Death Token

The Music Room warning lives in [documents.json](../assets/documents.json) under `death_token`. Keep the page on top of the sheet music files, where players can read it before opening the last door. The eighth key lies in the upper drawer. The warning can be found independently of Coyote’s bargain. Reading it is optional.

## El Naddaha · the four journal entries

The [puzzle map](Knot.md#four-pages-for-el-naddaha) gives the location and purpose of each entry in [nile.json](../assets/nile.json). The sanctuary dossier and **Simple Traditional Islamic Ruqyah for the NCO Exorcist** are complete. The Bell Chamber manuscript uses the stable ID `nile_funeral`. After reading it once, players can return to it through the journal (**J**) or the prayer book (**P**).

The oil sheet (`nile_oil`) teaches **Consecration of Olive Oil**. The water sheet (`nile_water`) teaches **Consecration of Water**. Each sheet pairs its workbench instructions with the corresponding prayer. Reading the first recipe reveals the workbench’s **Recipes** tab. Each entry includes the prayer on its page. Keep the ID, placement and prayer with each sheet when editing the recipe text.

Plan for **two consecrated flasks** on the cistern route. One anoints the cotton against El Naddaha’s voice. The other powers the lantern ward against hunting apparitions for 240 seconds. The Warden sells oil before the trees recover, and the trailer shrine can bless it with the Lord’s Prayer from the start.

Coyote’s [dialogue](../assets/coyote.json) is separate. The accepted bargain reveals the first sheet. Reading that dossier makes cotton available at the Warden and reveals the recipes in the Nave and the Archive, plus the prayers near the far end of the Bell Chamber. A player who heeds the warning can read the prayers before washing the bell.

## Adding finished copy

The game reads [assets/documents.json](../assets/documents.json). Keep a single JSON array in the desired reading order. Give every piece a unique permanent ID. Use UTF-8, preserve paragraph breaks with `\n\n`, and escape any double quotes within text. Each entry has these fields.

| Field | Value |
| --- | --- |
| id | A stable string such as `folio-001`. Keep it across edits. |
| kind | `flyer`, `document`, `letter` or `report` |
| title | The heading as it should appear in the list |
| byline | A signature or office name, or an empty string |
| date | The date as printed, or an empty string |
| body | Plain text with paragraph breaks |
| placement | Optional world transform. Omit this until a location is chosen. |

A flat sheet faces up, with its top edge toward negative Z. The center sits a few millimetres above the surface. Use the Godot coordinate system in metres and rotation in degrees. For a wall facing positive Z, rotate the sheet 90 degrees about X. The following example shows the structure only. Replace the bracketed fields and select the final position before putting the record in the catalogue.

```json
[
  {
    "id": "folio-001",
    "kind": "flyer",
    "title": "[Title]",
    "byline": "",
    "date": "",
    "body": "[First paragraph]\n\n[Second paragraph]",
    "placement": {
      "position": [0.0, 0.025, -3.0],
      "rotation": [0, 0, 0]
    }
  }
]
```

The Godot editor reads catalogue changes on the next launch. Re-export the Windows game to include them in that build. Test placement from a reachable spot, within 2.5 metres and with a clear view. Check the page after saving and returning. A recovered page should appear in the journal only once. The reusable world mesh lives in [papers.gd](../scripts/papers.gd).
