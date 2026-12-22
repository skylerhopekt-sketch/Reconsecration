extends SceneTree
## Walk the guide from a fresh save. Only take a key or page in a room
## reached so far. The storage and interaction suites handle the physical E
## presses. This one checks dependencies across systems and the guide itself.

const Scene := preload("res://temple.tscn")
const Ledger := preload("res://scripts/ledger.gd")
const Levels := preload("res://scripts/levels.gd")
const Plan := preload("res://scripts/storage_plan.gd")
const Binding := preload("res://scripts/binding.gd")
const GUIDE := "res://Guides/Knot.md"
const GRAVE_PILE := 66
# The page left by Coyote opens the next three on the way through the brass locks.
const PAGES := {15: "nile_cotton", 0: "nile_oil", 3: "nile_water", 9: "nile_funeral"}
var slot := "user://knot-%d.json" % Time.get_ticks_usec()
var failures := 0
var game
var book: Ledger
var guide := ""
var reached: Array[int] = [11]


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, detail: String) -> bool:
	if not ok:
		push_error("Knot · " + detail)
		failures += 1
	return ok


func room_name(room: int) -> String:
	var entry: Dictionary = book.rooms[room]
	return "%d %s (%s)" % [room, entry.name, entry.id]


func page_visible(id: String) -> bool:
	return game.papers._pages.has(id) and game.papers._pages[id].visible


func discover(id: String, room: int) -> void:
	var page := book.archive.find(id)
	if not check(page.has("placement") and reached.has(room), "Missing or unreachable " + id):
		return
	var at: Array = page.placement.position
	var location: int = game.area_at(Levels.plan(Vector3(at[0], at[1], at[2])))
	if not check(location == room, "%s should be in %s" % [id, room_name(room)]):
		return
	check(guide.count("| `%s` |" % id) == 1, "Add one guide row for " + id)
	game.papers.refresh()
	check(page_visible(id), "Progress reveals " + id)
	check(book.archive.discover(id), "File " + id)
	game.read_document(id)
	game.papers.take(id)
	game.papers.refresh()
	check(not page_visible(id), "Taking the page removes " + id)


func altar_route() -> void:
	check(Binding.PAGES.size() == 4, "One dossier, two recipes and the Ruqyah prayers")
	check(reached.has(15) and not book.nile.covenant, "Meet Coyote before the first brass lock")
	for id: String in Binding.PAGES.values():
		check(not page_visible(id), "Coyote guards the start of the thread · " + id)
	check(book.accept_covenant() and book.load_game() and book.nile.covenant,
			"The bargain persists even before the altar page is taken")
	check(not book.accept_covenant(), "The bargain happens once")
	game.papers.refresh()
	for id: String in Binding.PAGES.values():
		check(page_visible(id) == (id == PAGES[15]), "Only Coyote’s page appears · " + id)
	check(not book.buy_cotton(), "The bargain alone leaves the cotton locked")
	check(book.archive.find(PAGES[15]).get("title", "") == "El Naddaha", "Coyote leaves El Naddaha")
	discover(PAGES[15], 15)
	for id: String in Binding.PAGES.values():
		check(page_visible(id) == (id in PAGES.values() and id != PAGES[15]),
				"Taking El Naddaha reveals both recipes and the Ruqyah page · " + id)


func grave_route() -> void:
	var key := book.find_at(GRAVE_PILE)
	if not check(key == 17 and book.finds[key].id == "key", "Find XVIII in courtyard pile 66"):
		return
	check(not game.catacombs.unlocked(), "Both mausoleums start locked")
	# This is also a source of gold for cotton, even with the starting hand.
	for piece in book.units(GRAVE_PILE):
		if not check(book.clean(GRAVE_PILE, piece) == 1 and book.sell() > 0, "Clear the grave key site"):
			return
	check(book.exposed(key) and book.claim_find(key), "Claim the exposed Grave Robber’s Key")
	check(game.catacombs.unlocked() and book.keys_held.count(true) == 0, "The grave key can come first")
	check(book.sell_find(key) == 75 and book.load_game() and game.catacombs.unlocked(),
			"Mausoleums stay open after sale and reload")
	reached.append_array([19, 20, 21])


func brass_route() -> void:
	check(not game.doors.locked(8) and not game.doors.locked(9), "Public south and gallery doors")
	check(Levels.STOPS.size() == 3, "Freight lift serves ground, gallery and roof")
	game.doors.open_entrances()
	reached.append_array([0, 1, 6, 15, 16, 17, 18])
	altar_route()
	check(book.buy_cotton(), "The dossier unlocks the Warden’s cotton")
	check(not book.fill_bowl(), "Water waits for the Archive recipe")
	discover(PAGES[0], 0)
	discover("sanshi",0)
	check(not book.take_jar(0), "Read the sealed page before disturbing either jar")
	discover("witch_jars",0)
	reached.append_array([22,23])
	for i in 2:
		check(book.take_jar(i) and not book.burn_jar(i), "Recover the jar before the fire is blessed")
	discover("fu_prayer",17)
	var previous := 0
	var offset := -1
	check(Plan.ORDER.size() == 8 and Plan.KEYS.size() == 8, "Eight brass locks")
	for step in Plan.ORDER.size():
		var bin: int = Plan.KEYS[step]
		var door: int = Plan.ORDER[step]
		var source := Plan.room(bin)
		var room := Plan.room_for_door(door)
		if not check(source == previous and reached.has(source) and not reached.has(room),
				"Key %d must be reachable before its destination" % (step + 1)):
			return
		var compartment: String = game.storage.label(bin).replace("  ·  ", " · ")
		var row := "| %d | %s | %s | %d | %d | %s |" % [
			step + 1, room_name(source), compartment, bin, door, room_name(room)]
		var line := guide.find(row)
		check(line > offset and guide.count(row) == 1, "Expected next row in guide " + row)
		offset = line
		check(Plan.key_in(bin) == door and Plan.door_for_room(room) == door, "Door map " + row)
		for later in range(step + 1, Plan.KEYS.size()):
			check(not book.claim_key(Plan.KEYS[later]), "Skip ahead from " + row)
		check(game.doors.locked(door) and not book.set_door(door, true), "Before " + row)
		if not check(book.claim_key(bin) and not book.claim_key(bin) and book.set_door(door, true),
				"Take exactly one key and open " + row):
			return
		check(book.set_door(door, false) and book.load_game() and not game.doors.locked(door)
				and book.set_door(door, true), "Key survives closing and reload " + row)
		reached.append(room)
		if room == 2:
			discover("lazarus",room)
		if room == 3:
			discover("fu_recipe",room)
		if room == 4:
			check(not book.rites.known.has("michael"),"Find the Vestry sheet before learning St. Michael")
			discover("michael",room)
			check(book.rites.known.has("michael") and book.consecrate("gloves",["michael"]),
					"St. Michael is available for consecration")
			check(book.load_game() and book.rites.marks.get("gloves",[]) == ["michael"],"Keep the prayer after reload")
		if room == 8:
			check(game.doors.locked(7),"The warning must precede the bell door")
			discover("death_token",room)
		if PAGES.has(room):
			discover(PAGES[room], room)
		previous = room
	check(book.load_game() and book.opened.count(true) == 8, "All brass locks open after reload")


func release_route() -> void:
	check(book.rites.known.has("lord") and book.rites.known.has("ruqyah"), "Learn Ruqyah in the Bell Chamber")
	check(not book.restore.unlocked, "The recipes precede the paid workshop upgrade")
	check(book.archive.has("death_token") and book.take_kit() and book.wash_bell(), "Clean the great bell with proceeds from the grave route")
	check(book.load_game() and book.restore.bell_clean, "The eye stays gone")
	check(not book.pick_olive(0), "The cursed trees cannot fund their own release")
	for i in 6:
		check(book.claim_find(i) and book.sell_find(i) > 0, "Fund the workshop without fruit")
	check(book.unlock_bench() and book.clean(132,4) == 1 and book.reclaim(0), "Reclaim basement lumber")
	check(book.buy_supply("olive_oil") and book.consecrate("supply:olive_oil:1", ["lord"]), "Buy the first flask")
	check(book.tend_pyre() and book.tend_pyre() and book.tend_pyre(), "Bless the fire")
	for i in 2:
		check(book.burn_jar(i) and book.bless_tree(i) and book.load_game() and book.tree_free(i), "Free both trees")
	for i in 3:
		check(book.pick_olive(i), "Harvest olive %d" % i)
	check(book.press_oil() and book.consecrate("supply:olive_oil:1", ["lord"]), "Prepare one flask")
	check(book.anoint_cotton() and book.toggle_ears(), "Protect ears before descent")
	check(book.collect_supply("rock_salt", "gate") and book.collect_supply("sidr", "tree"),
			"Obtain both ingredients above ground")
	check(reached.has(10) and book.fill_bowl(), "Reach the font and draw water")
	for item in ["supply:rock_salt:1", "supply:sidr:1", "water"]:
		check(book.consecrate(item, ["lord"]), "Consecrate " + item)
	check(book.mix_bowl() and book.consecrate("bowl", ["lord"]), "Consecrate the mixture")
	check(book.buy_lantern() and book.buy_supply("olive_oil") and book.consecrate("supply:olive_oil:1",["lord"])
			and book.toggle_ward(), "Keep a distinct flask burning through the vaults")
	check(reached.has(21) and book.pour_bowl() and book.drain_cistern(), "Purify and drain")
	check(book.haul_bag() and reached.has(19) and book.place_bag(), "Carry the bag to the bier")
	check(book.funeral_rites() and book.load_game() and book.nile.released, "Perform Ruqyah and return El Naddaha to the Nile")
	for id: String in Binding.PAGES.values():
		check(book.archive.has(id), "Route must visit " + id)
	check(not book.completed, "Temple restoration still required")


func run() -> void:
	guide = FileAccess.get_file_as_string(GUIDE)
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	book = game.book
	check(game.area_at(game.plan()) == 11 and book.station == 11, "Office and Warden in courtyard")
	check(book.sleep() > 0.0, "Start the route by daylight")
	reached.append_array([12, 13, 14])
	discover("firepit",11)
	check(book.pyre.informed and not book.rites.known.has("michael"),"The instructions point to a separate prayer")
	grave_route()
	brass_route()
	check(reached.size() == book.rooms.size(), "Guide covers every room")
	if failures == 0:
		release_route()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if failures == 0:
		print("PASS | Knot · eight keys, both vault gates, Coyote’s bargain and four pages through release")
	quit(1 if failures else 0)
