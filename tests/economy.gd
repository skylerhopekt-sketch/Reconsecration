extends SceneTree
## Run from game/ with godot --headless --script res://tests/economy.gd
## This test uses an isolated save and never touches the player's progress.

const Ledger := preload("res://scripts/ledger.gd")
const Restoration := preload("res://tests/finish_restoration.gd")
enum LanternPlan { SKIP, EARLY, AFTER_SORTING }
var failures: int = 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("Economy check failed — %s" % label)


func _initialize() -> void:
	var path: String = "user://ledger-test-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	run_checks(path)
	check_open_map(path)
	check_floor_poses(path)
	check_equipment(path)
	check_restoration(path)
	check_fruit(path)
	check_bell(path)
	check_station(path)
	for buy_bell in [false, true]:
		check_upgrades(path, false, buy_bell)
		check_upgrades(path, true, buy_bell)
	check_upgrades(path, true, true, LanternPlan.EARLY)
	check_upgrades(path, false, true, LanternPlan.AFTER_SORTING)
	check_upgrades(path, false, true, LanternPlan.EARLY)
	check_upgrades(path, false, true, LanternPlan.EARLY, true)
	check_upgrades(path, true, true, LanternPlan.EARLY, true)
	check_storage(path)
	check_sacks(path)
	check_robots(path)
	check_voyage(path)
	check_keys(path)
	for suffix in ["", ".tmp"]:
		var target: String = path + str(suffix)
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(target))
	if failures == 0:
		print("Economy checks passed, including pricing, fruit harvests, restoration, keys, storage, robots, Warden trips and saves.")
	quit(0 if failures == 0 else 1)


func base_price(pieces: Array) -> int:
	var amount := 0
	for id: Vector2i in pieces:
		amount += Ledger.Catalog.value(id)
	return amount


func check_catalog(game: Ledger) -> int:
	var stock := 0
	var extras := 0
	var amount := 0
	var by_kind := {}
	for area in range(game.rooms.size()):
		var base := int(game.rooms[area]["units"])
		var room_count := 0
		for pile in range(area * Ledger.PILES, (area + 1) * Ledger.PILES):
			var count := Ledger.Catalog.units(pile, base)
			check(count == game.units(pile) and count >= base, "preserve original slots")
			check(game.left[pile] == count and count < 53, "complete stock fits JSON integer mask")
			if pile % Ledger.PILES in [1, 4] and pile != 1:
				check(count == base, "scrap pile size")
			extras += count - base
			room_count += count
			for slot in range(count):
				var id := Vector2i(pile, slot)
				var kind := game.kind(id)
				var amount_here := Ledger.Catalog.value(id)
				check(not kind.is_empty() and not game.title(id).is_empty(), "named item and type")
				check(game.value(id) == amount_here and amount_here > 0, "positive base price")
				check(by_kind.get(kind, amount_here) == amount_here, "consistent price per type")
				by_kind[kind] = amount_here
				amount += amount_here
		stock += room_count
		check(game.remaining(area) == room_count, "per-room stock")
	check(extras > 0 and stock == game.total_pieces() and stock == game.total_left(), "expanded stock")
	check(by_kind.size() == 39 and by_kind.has_all(["Lumber", "Stone", "Glass", "Metal"]), "39 salvage types include four materials")
	check(by_kind.Lumber == 40 and Ledger.LEMON_PRICE == 15, "lumber and lemons have distinct prices")
	var prices := {}
	for price in by_kind.values():
		prices[price] = true
	check(prices.size() == by_kind.size() and not prices.has(Ledger.LEMON_PRICE), "each sellable type has a unique price")
	check(game.units(-1) == 0 and game.units(game.left.size()) == 0 and game.value(Vector2i(-1, 0)) == 0, "catalog bounds")
	print("Catalog | %d pieces | %d new | %d types | %dg before sorting" % [stock, extras, by_kind.size(), amount])
	return amount


func run_checks(path: String) -> void:
	var game: Ledger = Ledger.new(path)
	check(not game.load_game(), "fresh save")
	check(game.rooms.size() == 24 and game.tools.size() == 4 and game.left.size() == 144, "configuration")
	check(game.total_pieces() == 2804, "all three floors and the catacombs count toward reconsecration")
	check(game.total_work() == 4008 and game.work_done() == 0 and not game.finished_work(), "combined restoration meter")
	check(game.remaining(16) == 192 and game.remaining(17) == 192 and game.remaining(18) == 156,
			"second floor and roof add 540 pieces")
	for room in range(19,22):
		check(game.remaining(room) == 132, "Six deposits in each catacomb wing")
	check(game.remaining(22) + game.remaining(23) == 120, "The two new rooms add 120 pieces")
	var total_base := check_catalog(game)
	var gallery_stock := game.remaining(1)
	check(game.rooms[6]["id"] == "passage", "East Passage")
	for area in range(11, 15):
		var expected_id: String = str(["court", "graves", "westgraves", "eastgraves"][area - 11])
		check(game.rooms[area]["id"] == expected_id, "outdoor area order")
	check(game.capacity() == 1 and game.power() == 1 and game.bonus() == 0, "starting equipment")
	check(game.reach() == 2.5 and game.warden_radius() == 2.5, "starting range")
	check(game.masks.size() == game.left.size() and game.masks.count(0) == game.left.size(), "all pieces present")
	check(game.clean(-1) == 0 and game.clean(game.left.size()) == 0, "access bounds")
	check(game.clean(0, -2) == 0 and game.clean(0, game.units(0)) == 0, "slot bounds")
	check(game.sell() == 0 and not game.upgrade(0) and not game.upgrade(-1), "empty wallet")
	check(game.locked(0) and game.locked(2) and game.locked(3), "initial prerequisites")
	check(not game.locked(1) and game.cost(1) == 5 and game.cost(0) == 20, "early prices")
	var first := game.value(Vector2i(1, 5))
	var second := game.value(Vector2i(1, 1))
	check(game.clean(1, 5) == 1 and game.masks[1] == 32, "select the exact scrap piece")
	check(game.gold == 0 and game.price() == first and game.scrap == 1, "pickup holds one unpaid piece")
	check(game.clean(0) == 0 and game.clean(1) == 0, "one combined hand slot")
	check(game.sell() == first and game.clean(1, 5) == 0, "sold piece never respawns")
	check(game.clean(1, 1) == 1 and game.masks[1] == 34 and game.sell() == second, "second handover")
	check(game.load_game() and game.masks[1] == 34 and game.left[1] == game.units(1) - 2, "arbitrary selection restored")
	check(game.upgrade(1) and game.capacity() == 5 and game.gold == first + second - 5, "first bag")
	check(game.cost(1) == 14 and game.locked(0), "second bag unlocks broom")
	check(game.clean(1) == 1 and game.masks[1] == 35, "implicit pickup uses lowest untouched slot")
	for _unit in range(3):
		check(game.clean(1) == 1, "scrap pickup")
	check(game.masks[1] == 63 and game.clean(1, 5) == 0, "original scrap slots exhausted")
	check(game.clean(0, 5) == 1 and game.clean(0, 2) == 0, "five mixed items fill the bag")
	var mixed := base_price(game.cargo)
	check(game.price() == mixed and game.sell() == mixed, "mixed appraisal")
	check(game.upgrade(1) and game.capacity() == 10 and not game.locked(0), "broom prerequisite")
	for _unit in range(6):
		check(game.clean(4) == 1, "one scrap per hand action")
	for _unit in range(4):
		check(game.clean(0) == 1, "one trash per hand action")
	check(game.clean(0) == 0 and game.left[0] == game.units(0) - 5, "ten-slot limit")
	mixed = base_price(game.cargo)
	check(game.sell() == mixed and game.upgrade(0), "buy first broom")
	check(game.reach() == 3.2 and game.power() == 1, "first broom extends reach")
	check(not game.locked(2) and game.locked(3), "unlock sorting before Warden")
	for pile in [0, 1, 2, 3, 5]:
		while game.left[pile] > 0:
			if game.scrap + game.trash == game.capacity():
				game.sell()
			if game.clean(int(pile)) != 1:
				check(false, "first broom route stalled")
				return
	game.sell()
	check(game.remaining(0) == 0, "Nave cleared")
	check(game.clean(7) == 1 and game.clean(7) == 1 and game.sell() > 0, "second area")
	var spent := 5 + 14 + 20 + game.cost(2)
	check(game.upgrade(2) and game.bonus() == 1, "sorting purchase")
	var sorted_count := game.total_left()
	check(game.clean(7, 8) == 1 and game.clean(6, 5) == 1, "mixed cargo after sorting")
	var appraisal := base_price(game.cargo) + 2
	check(game.price() == appraisal and game.value(Vector2i(7, 8)) == Ledger.Catalog.value(Vector2i(7, 8)) + 1,
			"bonus on both items")
	check(game.save_ok, "autosave")
	var resumed: Ledger = Ledger.new(path)
	check(resumed.load_game(), "resume")
	check(resumed.levels == game.levels and resumed.left == game.left, "stock and upgrades persist")
	check(resumed.gold == game.gold and resumed.price() == appraisal and resumed.remaining(1) == gallery_stock - 4,
			"inventory persists")
	check(resumed.masks == game.masks and resumed.clean(7, 8) == 0, "duplicate slot refused on reload")

	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(raw) != TYPE_DICTIONARY:
		check(false, "valid save file")
		return
	var state: Dictionary = raw
	for problem in range(16):
		var bad: Dictionary = state.duplicate(true)
		match problem:
			0: bad["left"][12] = 0
			1: bad["gold"] = -1
			2: bad["levels"][0] = 0.5
			3: bad["left"] = []
			4: bad["trash"] = 9999
			5: bad["gold"] = 9999
			6: bad["masks"][7] = 0
			7: bad["masks"][7] = 515
			8: bad["masks"][7] = 2.5
			9: bad["masks"] = []
			10: bad["masks"] = false
			11: bad["levels"] = [0, 2, 1, 0]
			12: bad["gold"] += 1
			13: bad["sorting_gold"] = 1
			14: bad["sorting_gold"] = -1
			15: bad["sorting_gold"] = 0.5
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			check(false, "test save is writable")
			return
		file.store_string(JSON.stringify(bad))
		file.close()
		check(not resumed.load_game(), "reject invalid snapshot %d" % problem)
		check(resumed.left == game.left and resumed.gold == game.gold, "failed load is atomic")
	check(resumed.save_game(), "replace bad snapshot")
	state["version"] = Ledger.VERSION - 1
	check(write_fixture(path, state) and not resumed.load_game(), "ignore previous save format")
	check(resumed.save_game(), "save current format again")

	# Work back through the catacombs, roof and Sanctuary to the West Gallery.
	for pile in range(resumed.left.size() - 1, 5, -1):
		if pile == 89:
			check(resumed.remaining(15) == 0 and resumed.remaining(1) == gallery_stock - 4, "Sanctuary before galleries")
			check(resumed.load_game() and not resumed.completed, "intermediate room completion persists")
		while resumed.left[pile] > 0:
			if resumed.trash + resumed.scrap == resumed.capacity():
				resumed.sell()
			if resumed.clean(pile) <= 0:
				check(false, "all piles accessible in reverse order")
				return
	check(resumed.total_left() == 0 and resumed.remaining(1) == 0, "full route")
	check(resumed.work_done() == resumed.total_pieces() and resumed.progress() < 1.0
			and not resumed.finished_work() and resumed.price() > 0, "washing and repairs remain after pickup")
	resumed.sell()
	check(not resumed.completed, "selling all debris leaves restoration unfinished")
	check_fruit_income(path)
	check(Restoration.finish(resumed), "buy materials and restore after selling every piece")
	check(resumed.finished_work() and resumed.completed and resumed.progress_text() == "100.00%", "last repair completes restoration")
	var final_gold := total_base + sorted_count - spent - Restoration.COST
	check(resumed.gold == final_gold, "all base values plus bonuses, less purchases and supplies")
	check(game.load_game() and game.completed and game.gold == final_gold, "completion persists")
	for _i in range(6):
		check(game.upgrade(2), "sorting tier")
	check(game.cost(2) == -1 and not game.upgrade(2) and game.bonus() == 7, "max tier")
	game.reset()
	check(resumed.load_game() and resumed.total_left() == game.total_pieces(), "reset saved")
	check(resumed.gold == 0 and not resumed.completed, "reset progress")
	check(resumed.work_done() == 0 and not resumed.restore.kit and not resumed.restore.unlocked
			and resumed.restore.bought == [0,0,0,0], "reset kit, workbench, repairs and supplies")
	check(resumed.masks.count(0) == game.left.size() and resumed.capacity() == 1, "reset hand and cleared slots")


func check_open_map(path: String) -> void:
	var game: Ledger = Ledger.new(path)
	var nave := game.remaining(0)
	var first := game.value(Vector2i(85, 23))
	var second := game.value(Vector2i(67, 0))
	check(game.clean(85, 23) == 1 and game.price() == first, "start in the East Graves with one free hand")
	check(game.clean(0) == 0 and game.load_game(), "hand capacity applies across rooms")
	check(game.hand == Vector2i(85, 23) and game.masks[85] == 1 << 23, "exact held scrap restored")
	check(game.sell() == first and game.clean(67, 0) == 1 and game.sell() == second, "courtyard second")
	check(game.upgrade(1), "first bag from two outdoor sales")
	for pile in [95, 7, 96, 113, 88]:
		check(game.clean(pile, 2) == 1, "mixed-area load at %d" % pile)
	check(game.remaining(0) == nave and game.total_left() == game.total_pieces() - 7, "Nave remains untouched")
	var mixed := base_price(game.cargo)
	var balance := game.gold + mixed
	check(game.price() == mixed and game.clean(14) == 0, "mixed-area value and bag capacity")
	var resumed: Ledger = Ledger.new(path)
	check(resumed.load_game() and resumed.masks == game.masks and resumed.left == game.left, "mixed-area restore")
	check(resumed.sell() == mixed and resumed.gold == balance, "exact mixed-area sale")
	check(resumed.clean(88, 2) == 0 and resumed.clean(88, 1) == 1, "revisit partially cleared graves")
	var bad: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	bad["masks"][85] = 1 << 24
	check(write_fixture(path, bad) and not resumed.load_game(), "reject an out-of-range graveyard slot")
	check(resumed.masks[85] == 1 << 23 and resumed.gold == balance, "failed free-order load is atomic")
	resumed.reset()


func check_floor_poses(path: String) -> void:
	var game: Ledger = Ledger.new(path)
	var resumed: Ledger = Ledger.new(path)
	var scrap := Vector2i(85, 23)
	var trash := Vector2i(0, 5)
	game.poses[scrap] = Vector3(-3.25, 10.5, 1.125)
	game.poses[trash] = Vector3(4.75, -22.5, -2.375)
	game.poses[Vector2i(96, 31)] = Vector3(70, 6.5, -1.25)
	game.poses[Vector2i(113, 25)] = Vector3(150, 6.5, 1.25)
	check(game.save_game() and resumed.load_game() and resumed.poses == game.poses, "floor poses round trip")
	check(resumed.gold == 0 and resumed.price() == 0 and resumed.progress() == 0.0, "pushing earns no credit")
	check(resumed.masks.count(0) == game.left.size() and resumed.found_count() == 0, "pushing leaves piles uncleared")
	check(resumed.clean(scrap.x, scrap.y) == 1 and not resumed.poses.has(scrap), "pickup removes its pose")
	check(resumed.clean(trash.x, trash.y) == 0 and resumed.poses.has(trash), "full hand preserves floor pose")
	check(game.load_game() and game.poses == resumed.poses and game.hand == scrap, "pickup autosaves floor and hand")

	var state: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	state["poses"].append_array([
		null, {}, [0], [85, 23, 1, 2, 3], [-1, 0, 1, 2, 3], [game.left.size(), 0, 1, 2, 3],
		[0, game.units(0), 1, 2, 3], [0, 2.5, 1, 2, 3], [0, 0, true, 2, 3], [0, 1, 1, null, 3],
		[0, 2, 1, 2, "3"], [0, 3, -35, 2, 3], [0, 4, 1, -48, 3], [2, 1, 1, 35, 3],
		[3, 2, 1, 2, 1e50], [96, 30, 80, 2, 0], [113, 24, 160, 34, 0]
	])
	check(write_fixture(path, state) and game.load_game(), "ignore malformed and collected positions")
	check(game.poses == resumed.poses and game.price() == game.value(scrap) and game.hand == scrap, "keep valid poses and cargo")
	state["poses"] = "damaged"
	check(write_fixture(path, state) and game.load_game() and game.poses.is_empty(), "ignore malformed pose list")
	state.erase("poses")
	check(write_fixture(path, state) and game.load_game() and game.sell() == game.value(scrap), "movement metadata is optional")

	game.reset()
	for bin in range(Ledger.Plan.BINS):
		for id: Vector2i in game.bins[bin].duplicate():
			check(game.spill(bin, id, Vector3.ZERO), "spill stored stock before moving every piece")
	for pile in range(game.left.size()):
		for slot in range(game.left[pile]):
			var at := Vector3(pile * .25,slot * -.75,.9375)
			if pile >= Ledger.Levels.CELLAR_ROOM * Ledger.PILES:
				# The last rows reach beyond the east perimeter on the old test strip.
				var lot := pile - Ledger.Levels.CELLAR_ROOM * Ledger.PILES
				at = Vector3(8. + lot%6, -75. - slot*.5 - 16.*floori(lot/6.),.9375)
			game.poses[Vector2i(pile,slot)] = at
	check(game.save_game() and resumed.load_game() and resumed.poses.size() == game.total_pieces(), "all pieces can move")
	resumed.reset()
	check(resumed.poses.is_empty() and game.load_game() and game.poses.is_empty(), "reset restores original spawns")


func check_storage(path: String) -> void:
	var game := Ledger.new(path)
	var initial := game.bins.duplicate(true)
	var seen := {}
	for bin in range(Ledger.Plan.BINS):
		check(game.bins[bin].size() <= Ledger.Plan.CAPACITY, "compartment respects capacity")
		for id: Vector2i in game.bins[bin]:
			check(game.stored(id) == bin and not seen.has(id), "unique compartment per stored piece")
			seen[id] = true
	check(seen.size() > 0 and game.total_left() == game.total_pieces(), "stored stock stays within temple total")
	var item: Vector2i = game.bins[0][0]
	check(game.clean(item.x, item.y) == 1 and game.stored(item) == -1, "take from bin")
	check(game.hand == item and game.cargo == [item] and game.total_left() == game.total_pieces() - 1, "cargo and held item agree")
	check(not game.deposit(-1, item) and not game.deposit(36, item), "invalid deposit preserves inventory")
	check(game.deposit(5, item) and not game.deposit(5, item) and game.stored(item) == 5, "transfer to empty bin")
	check(game.cargo.is_empty() and game.price() == 0 and game.hand.x == -1, "deposit cancels pickup")
	check(game.load_game() and game.bins[5] == [item] and game.progress() == 0.0, "moved inventory persists")
	var pose := Vector3(-8.25, 7.5, 0.75)
	check(not game.spill(0, item, pose) and not game.spill(5, item, Vector3.INF), "reject invalid spill")
	check(game.spill(5, item, pose) and not game.spill(5, item, pose), "spill once")
	check(game.load_game() and game.poses.get(item) == pose and game.stored(item) == -1, "spilled item on floor")
	check(game.price() == 0 and game.total_left() == game.total_pieces(), "spilling earns no progress")
	check(game.clean(item.x, item.y) == 1 and not game.poses.has(item), "pick up spilled piece")
	check(game.sell() > 0 and game.cargo.is_empty() and not game.deposit(5, item), "sold piece cannot return")

	for i in range(7):
		check(game.clean(7, i) == 1 and game.sell() == game.value(Vector2i(7, i)), "earn two bag tiers")
	check(game.upgrade(1) and game.upgrade(1), "ten-slot bag for storage")
	for i in range(9):
		check(game.clean(9, i) == 1, "load bag in slot order")
	check(game.deposit(5, Vector2i(9, 3)) and game.load_game(), "deposit middle item")
	check(game.cargo.size() == 8 and game.cargo[3] == Vector2i(9, 4), "remaining bag order persists")
	for i in range(7):
		check(game.deposit(5, game.cargo[0]), "fill compartment")
	check(not game.deposit(5, game.cargo[0]) and game.price() == game.value(game.cargo[0]), "full bin keeps last item in bag")
	check(game.load_game() and game.bins[5].size() == Ledger.Plan.CAPACITY, "full compartment persists")
	var snapshot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for fault in range(12):
		var bad := snapshot.duplicate(true)
		match fault:
			0: bad["bins"][17].append(bad["bins"][5][0])
			1: bad["bins"][17].append(bad["cargo"][0])
			2: bad["bins"][5].append([2, 0])
			3: bad["bins"].pop_back()
			4: bad["cargo"].append(bad["cargo"][0])
			5: bad["cargo"] = [[0, 0]]
			6: bad["cargo"] = [[9, 99]]
			7: bad["cargo"] = []
			8: bad["bins"][17].append([1, -1])
			9: bad["bins"][17].append([1.5, 0])
			10: bad["bins"][17].append(null)
			11: bad["bins"][17].append([game.left.size(), 0])
		check(write_fixture(path, bad) and not game.load_game(), "reject inventory fault %d" % fault)
		check(game.cargo == [Vector2i(9, 8)] and game.stored(Vector2i(9, 3)) == 5, "inventory restore is atomic")
	game.reset()
	check(game.load_game() and game.bins == initial and game.cargo.is_empty(), "reset restores original inventory")


func check_sacks(path: String) -> void:
	var game := Ledger.new(path)
	var first := Vector2i(0, 0)
	var pose := Vector3(0.5, -3, 0.25)
	var ids: Array[Vector2i] = [first, Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(4, 0), Vector2i(95, 0)]
	check(not game.use_bag() and not game.wrap(ids, pose), "empty roll")
	for slot in range(game.units(7)):
		check(game.clean(7, slot) == 1 and game.sell() > 0, "fund supplies")
	check(not game.buy_roll() and game.upgrade(1), "roll requires first bag")
	var before := game.gold
	check(game.buy_roll() and game.gold == before - 12 and game.bags_left == 12, "twelve bags per roll")
	check(game.equip(Ledger.ROLL) and game.load_game() and game.equipped == Ledger.ROLL, "select and save roll")
	var duplicate: Array[Vector2i] = [first, first]
	var stored_item: Array[Vector2i] = [first, game.bins[0][0]]
	var sold_item: Array[Vector2i] = [first, Vector2i(7, 0)]
	check(not game.wrap(duplicate, pose) and not game.wrap(stored_item, pose), "wrap distinct floor pieces only")
	check(not game.wrap(sold_item, pose) and not game.wrap(ids, Vector3.INF) and game.bags_left == 12, "failed wrap spends nothing")
	var baseline := game.total_left()
	var expected := base_price(ids)
	var nave := game.remaining(0)
	var sanctuary := game.remaining(15)
	game.poses[ids[1]] = pose
	check(game.wrap(ids, pose) and game.load_game(), "tie and reload")
	check(game.poses[first] == pose and not game.poses.has(ids[1]) and game.bags_left == 11, "only leader on floor")
	check(game.kind(first) == "Sack" and game.title(first) == "Tied sack ×6" and game.value(first) == expected, "sack label and price")
	check(game.total_left() == baseline and game.price() == 0, "tying preserves progress")
	var bin: int = game.sack_heads[first]
	check(bin == 38 and game.bins[bin].size() == 5 and game.stored(ids[1]) == bin, "followers stored in order")
	check(not game.wrap(ids, pose) and not game.spill(bin, ids[1], pose) and game.clean(1, 0) == 0, "no partial or recursive sack")
	var release: Array[Vector3] = [Vector3.ZERO, pose, pose, pose, pose]
	check(game.clean(0, 0) == 1 and game.load_game() and game.cargo == [first], "one carried slot survives reload")
	check(game.total_left() == baseline - 6 and game.price() == expected, "carried sack credits every piece")
	check(game.remaining(0) == nave - 5 and game.remaining(15) == sanctuary - 1, "sack tracks each original area")
	check(not game.unwrap(first, release) and game.deposit(5, first) and game.load_game(), "put tied sack into furniture")
	check(game.total_left() == baseline and game.price() == 0 and game.stored(first) == 5, "deposit reverses all progress")
	check(not game.unwrap(first, release) and game.spill(5, first, pose), "return tied sack to floor")
	check(not game.unwrap(first, [pose]) and game.unwrap(first, release) and game.load_game(), "release all at once")
	check(game.sack_heads.is_empty() and game.poses[first] == pose and game.bags_left == 11, "unwrap retains leader pose and spends no bag")
	for i in range(1, ids.size()):
		check(game.stored(ids[i]) == -1 and game.poses[ids[i]] == release[i - 1], "restore matching follower poses")
	check(game.wrap(ids, Vector3.ZERO) and game.poses[first] == pose, "retie in place")
	check(game.clean(0, 0) == 1 and game.upgrade(1) and game.upgrade(0) and game.upgrade(2), "sort carried sack")
	expected += ids.size()
	check(game.price() == expected and game.load_game() and game.price() == expected, "per-piece sorting applies to sack")
	var snapshot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for fault in range(9):
		var bad := snapshot.duplicate(true)
		match fault:
			0: bad["sack_heads"] = []
			1: bad["sack_heads"].append(bad["sack_heads"][0])
			2: bad["sack_heads"][0][2] = 37
			3: bad["sack_heads"][0] = [1, 0, 38]
			4: bad["bins"][38] = []
			5: bad["bags_left"] = 13
			6: bad["bags_left"] = 12
			7: bad["most_picked"] -= 1
			8: bad["rolls_bought"] = 0
		check(write_fixture(path, bad) and not game.load_game() and game.price() == expected, "reject malformed sack or roll")
	before = game.gold
	var extra := Vector2i(1, 1)
	check(game.clean(extra.x, extra.y) == 1 and game.price(1) == expected, "quote one tied sack")
	check(game.sell(1) == expected and game.load_game() and game.gold == before + expected, "sell sack in one slot")
	check(game.cargo == [extra] and game.scrap == 1 and game.price() == game.value(extra), "leave remaining item unpaid")
	check(game.sack_heads.is_empty() and game.bins[bin].is_empty() and game.total_left() == baseline - 7, "finalize all pieces")
	for id in ids:
		check(game.stored(id) == -1 and game.clean(id.x, id.y) == 0, "sold contents cannot respawn")
	for i in range(10):
		check(game.use_bag(), "consume one empty bag")
	check(game.load_game() and game.bags_left == 0 and game.equipped == Ledger.HAND and not game.can_equip(3), "empty roll returns to hand")
	game.reset()
	check(game.rolls_bought == 0 and game.bags_left == 0 and game.sack_heads.is_empty(), "sack reset")


func check_robots(path: String) -> void:
	var game := Ledger.new(path)
	var threshold := ceili(game.total_work() / 4.0)
	var pile := 0
	var first := Vector2i(95, 0)
	check(not game.vacuum(0, first) and game.robot_cost() == 420 and not game.buy_robot(), "robots start locked")
	for _i in range(threshold - 1):
		if game.left[pile] == 0:
			pile += 1
		if game.clean(pile) != 1 or game.sell() <= 0:
			check(false, "robot route stalled")
			return
	check(game.gold >= 1100 and not game.robot_unlocked() and not game.buy_robot(), "one pickup below quarter")
	var earned := game.gold
	check(game.clean(95, 12) == 1 and game.robot_unlocked() and game.buy_robot(), "first robot at a quarter")
	check(game.deposit(5, Vector2i(95, 12)) and game.load_game() and game.robot_unlocked(), "robot milestone survives deposit")
	check(game.robot_cost() == 680 and game.buy_robot() and game.robots == 2 and not game.buy_robot(), "two robot limit")
	check(game.gold == earned - 1100 and game.total_earned() == earned and game.robot_cost() == -1, "robot receipts")
	var remaining := game.total_left()
	for i in range(6):
		check(game.vacuum(0, Vector2i(95, i)), "fill robot")
	check(not game.vacuum(1, first) and not game.vacuum(0, Vector2i(95, 6)), "robot capacity and unique cargo")
	check(game.vacuum(1, Vector2i(95, 6)) and game.load_game(), "both robots persist")
	check(game.stored(first) == 36 and game.bins[37].size() == 1 and game.total_left() == remaining, "robot storage earns no progress")
	check(game.clean(first.x, first.y) == 1 and game.bins[36].size() == 5, "take from robot")
	check(game.sell() == game.value(first) and game.load_game() and game.total_left() == remaining - 1, "sell robot piece once")
	var snapshot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for invalid in [-1, 1, 3, 1.5, true]:
		snapshot["robots"] = invalid
		check(write_fixture(path, snapshot) and not game.load_game() and game.robots == 2, "invalid robot record")
	game.reset()
	check(game.robots == 0 and game.bins[36].is_empty() and game.bins[37].is_empty(), "robots reset")


func check_voyage(path: String) -> void:
	var game := Ledger.new(path)
	for pile in range(3):
		while game.left[pile] > 0:
			if game.clean(pile) != 1 or game.sell() <= 0:
				check(false, "voyage funding stalled")
				return
	var find := game.find_at(0)
	check(game.claim_find(find) and game.upgrade(1) and game.upgrade(1) and game.upgrade(0), "prepare cargo and find")
	var earned := game.total_earned()
	game.gold -= game.voyage.cost()
	game.voyage.rank += 1
	check(game.total_earned() == earned and game.voyage.capacity() == 100, "Warden capacity receipt")
	var items: Array[Vector2i] = [Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0)]
	for id in items:
		check(game.clean(id.x, id.y) == 1, "load mixed consignment")
	game.voyage.accept(game.voyage.space() - 2)
	check(game.save_game() and game.load_game() and game.voyage.space() == 2, "partial load persists")
	var quoted := game.value(items[0]) + game.value(items[1])
	check(game.sell(0) == 0 and game.price(2) == quoted and game.sell(2) == quoted, "price and sell first two slots")
	check(game.cargo == [items[2]] and game.trash == 1 and game.scrap == 0, "mixed partial handover")
	game.voyage.accept(2)
	check(game.voyage.away() and not game.voyage.tick(17.5) and game.save_game(), "full Warden departs")
	var resumed := Ledger.new(path)
	check(resumed.load_game() and resumed.voyage.away() and resumed.voyage.seconds == 42.5, "remaining trip time persists")
	check(resumed.total_earned() == earned + quoted and resumed.cargo == [items[2]], "earnings and cargo persist")
	var before := resumed.gold
	check(resumed.sell() == 0 and resumed.sell_find(find) == 0 and resumed.sell_finds() == 0, "sales wait for return")
	check(not resumed.buy_lantern() and not resumed.buy_roll() and not resumed.upgrade(2), "shop waits for return")
	check(resumed.gold == before and resumed.equip(1) and resumed.clean(3, 1) == 1, "cleanup continues while away")
	var state: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for field in ["rank", "load", "seconds"]:
		var bad := state.duplicate(true)
		bad["voyage"][field] = 0
		check(write_fixture(path, bad) and not resumed.load_game() and resumed.voyage.away(), "reject invalid trip")
	check(resumed.voyage.tick(42.5) and resumed.voyage.space() == 100, "return after one minutes")
	check(resumed.sell(100) > 0 and resumed.sell_find(find) > 0 and resumed.buy_roll(), "trade resumes on return")
	resumed.reset()
	check(game.load_game() and game.voyage.rank == 0 and game.voyage.space() == 60, "reset trip and capacity")


func check_keys(path: String) -> void:
	var game := Ledger.new(path)
	check(game.keys_held.count(false) == 8 and game.opened.count(false) == 8, "eight closed locks")
	check(not game.claim_key(-1) and not game.claim_key(36) and not game.claim_key(0), "invalid or empty key slot")
	check(not game.set_door(-1, true) and not game.set_door(8, true), "door bounds")
	check(not game.claim_key(Ledger.Plan.KEYS[1]), "key sequence cannot skip a room")
	for i in range(Ledger.Plan.ORDER.size()):
		var door: int = Ledger.Plan.ORDER[i]
		var bin: int = Ledger.Plan.KEYS[i]
		check(not game.set_door(door, true), "key required")
		check(game.claim_key(bin) and not game.claim_key(bin), "single key pickup")
		check(game.load_game() and game.keys_held[door] and not game.opened[door], "key persists before opening")
		check(game.door_name(door) == game.rooms[Ledger.Plan.room_for_door(door)]["name"], "key label")
		check(game.set_door(door, true) and not game.set_door(door, true), "open once")
		check(game.load_game() and game.opened[door] and game.set_door(door, false), "open state persists")
	check(game.cargo.is_empty() and game.progress() == 0.0, "keys use no cargo space or cleanup credit")
	var state: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for fault in range(5):
		var bad := state.duplicate(true)
		match fault:
			0: bad["keys_held"][2] = false
			1: bad["keys_held"][7] = false
			2: bad["keys_held"][0] = 1
			3: bad["opened"][2] = null
			4: bad["opened"].pop_back()
		if fault == 1:
			bad["opened"][7] = true
		check(write_fixture(path, bad) and not game.load_game(), "reject impossible keys or doors")
		check(game.keys_held.count(true) == 8 and game.opened.count(false) == 8, "door restore is atomic")
	game.reset()
	check(game.load_game() and game.keys_held.count(false) == 8 and game.opened.count(false) == 8, "locks reset")


func check_equipment(path: String) -> void:
	var game := Ledger.new(path)
	check(game.equipped == Ledger.HAND and game.can_equip(0), "start with hand")
	for slot in [-1, 1, 2, 3, 4, 5]:
		check(not game.can_equip(slot) and not game.equip(slot) and game.equipped == 0, "unavailable equipment")
	check(not game.lantern and not game.lantern_lit and not game.toggle_lantern(), "starts without light")
	for i in range(game.units(1)):
		if game.gold >= Ledger.LANTERN_PRICE:
			break
		check(not game.buy_lantern(), "insufficient lantern funds")
		check(game.clean(1, i) == 1 and game.sell() == game.value(Vector2i(1, i)), "earn lantern cost")
	var balance := game.gold
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(game.buy_lantern() and game.lantern_lit and game.gold == balance - 15, "lantern lights on purchase")
	check(game.total_earned() == balance and game.equipped == 0, "lantern is independent of selected item")
	var resumed := Ledger.new(path)
	check(resumed.load_game() and resumed.lantern and resumed.lantern_lit, "purchase and light persist")
	check(resumed.toggle_lantern() and resumed.load_game() and not resumed.lantern_lit, "extinguish and reload")
	for slot in range(game.units(4)):
		check(resumed.clean(4, slot) == 1 and resumed.sell() == game.value(Vector2i(4, slot)), "earn enough for duplicate")
	var current := resumed.gold
	check(current >= 15 and not resumed.buy_lantern() and resumed.gold == current and not resumed.lantern_lit, "single purchase")
	check(resumed.toggle_lantern() and resumed.lantern_lit, "relight")
	check(resumed.tool_order == Ledger.DEFAULT_TOOL_ORDER, "Default scroll order")
	check(resumed.tool_order.all(resumed.tool_in_wheel), "New wheels include every tool")
	for invalid in [-1,5,64]:
		check(not resumed.toggle_wheel_tool(invalid) and not resumed.tool_in_wheel(invalid),
				"Only main-hand tools can join the wheel")
	check(resumed.toggle_wheel_tool(Ledger.HAND) and resumed.toggle_wheel_tool(Ledger.WASH)
			and resumed.can_equip(Ledger.HAND) and not resumed.can_equip(Ledger.WASH),
			"Skipping tools leaves their availability alone")
	check(not resumed.move_tool(0,-1) and not resumed.move_tool(4,1) and not resumed.move_tool(5,1)
			and not resumed.move_tool(0,2), "Bounded single-step changes")
	check(resumed.move_tool(4,-1) and resumed.move_tool(0,1), "Reorder owned and future tools")
	var changed := Ledger.new(path)
	check(changed.load_game() and changed.tool_order == [1,0,2,4,3] and changed.lantern_lit
			and changed.equipped == Ledger.HAND and changed.gold == current, "Saved wheel order preserves the lantern, hand and gold")
	check(not changed.tool_in_wheel(Ledger.HAND) and not changed.tool_in_wheel(Ledger.WASH)
			and changed.tool_in_wheel(Ledger.BROOM), "Wheel preferences survive reorder and reload")
	var custom: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for invalid in [null,-1,32,0.5,true,"3",[]]:
		var fixture := custom.duplicate()
		fixture.wheel_skipped = invalid
		check(write_fixture(path,fixture) and changed.load_game() and changed.tool_order == resumed.tool_order
				and changed.tool_order.all(changed.tool_in_wheel), "Malformed wheel filter keeps the saved order")
	for invalid in [null, "hand", [0,1], [1,1,2,3,4], [0,1,2,3,5], [0,1.5,2,3,4]]:
		custom.tool_order = invalid
		check(write_fixture(path,custom) and changed.load_game() and changed.tool_order == Ledger.DEFAULT_TOOL_ORDER
				and changed.lantern_lit, "Malformed preferences reset independently")
	resumed.reset_tool_order()
	check(changed.load_game() and changed.tool_order == Ledger.DEFAULT_TOOL_ORDER, "Reset tool order persists")
	check(not changed.tool_in_wheel(Ledger.HAND) and not changed.tool_in_wheel(Ledger.WASH),
			"Resetting the order leaves the filters intact")
	var previous := custom.duplicate()
	previous.erase("wheel_skipped")
	check(write_fixture(path,previous) and changed.load_game() and changed.tool_order == resumed.tool_order
			and changed.tool_order.all(changed.tool_in_wheel), "Existing order defaults to all tools enabled")
	for field in ["lantern", "lantern_lit", "equipped"]:
		var invalid_values: Array = [1, "true", null] if field != "equipped" else [-1, 1, 2, 3, 4, 5, 1.5, true, "0", null]
		for invalid in invalid_values:
			var bad := old.duplicate()
			bad[field] = invalid
			check(write_fixture(path, bad) and not resumed.load_game() and resumed.lantern_lit, "reject invalid equipment")
	var unpaid := old.duplicate()
	unpaid["lantern"] = true
	check(write_fixture(path, unpaid) and not resumed.load_game(), "reject unpaid lantern")
	var impossible := old.duplicate()
	impossible["lantern_lit"] = true
	check(write_fixture(path, impossible) and not resumed.load_game(), "reject unowned light")
	check(write_fixture(path, old) and resumed.load_game() and resumed.equipped == 0, "restore original equipment")
	check(not resumed.lantern and not resumed.lantern_lit and resumed.gold == balance, "restore original balance")
	resumed.reset()


func check_restoration(path: String) -> void:
	var game := Ledger.new(path)
	check(Ledger.KIT_PRICE == 60 and Ledger.BENCH_PRICE == 120 and not game.take_kit() and not game.unlock_bench(),
			"kit and bench require separate purchases")
	check(not game.wash(0) and not game.repair(0) and not game.craft(0) and not game.order_materials([1,0,0,0]),
			"washing, repairs, crafting and purchases have prerequisites")
	check(game.clean(1, 0) == 1 and game.sell() > 0 and game.upgrade(1), "fund first bag")
	game.voyage.accept(1)
	for site in range(84, 87):
		while game.left[site] > 0 and not game.voyage.away():
			if game.clean(site) != 1 or game.sell() <= 0:
				check(false, "fund restoration purchases")
				return
			game.voyage.accept(1)
	var balance := game.gold
	check(game.voyage.away() and not game.take_kit() and game.gold == balance, "kit unavailable during a dump trip")
	for site in [0, 2, 3, 9, 1]:
		check(game.clean(site, 4) == 1, "load material from site %d" % site)
	check(not game.reclaim(2) and not game.order_materials([1,0,0,0]) and game.cargo.size() == 5, "locked bench preserves materials")
	check(game.unlock_bench() and not game.unlock_bench() and game.restore.unlocked and not game.restore.kit
			and game.gold == balance - 120, "bench unlocks independently during the trip and charges once")
	check(not game.order_materials([1,0,0,0]), "Warden on a dump trip cannot take supply orders")
	game.voyage.tick(60)
	balance -= 180
	check(game.take_kit() and not game.take_kit() and game.equipped == Ledger.WASH and game.gold == balance,
			"returned Warden sells and equips the kit once")
	var before := game.work_done()
	check(game.wash(0) and not game.wash(0) and game.work_done() == before + 4, "wash once for four points")
	check(game.equip(Ledger.HAND) and not game.wash(1), "washing requires equipped kit")
	var points := game.work_done()
	check(game.reclaim(2) and not game.reclaim(2) and game.restore.stock == [0, 0, 2, 0],
			"sort both glass pieces exactly once")
	check(game.cargo == [Vector2i(0,4), Vector2i(2,4), Vector2i(1,4)] and game.gold == balance,
			"reclamation preserves unrelated cargo and gold")
	check(game.reclaim(0) and game.reclaim(1) and game.reclaim(3) and game.trash + game.scrap == 0,
			"all materials leave the bag")
	check(game.craft(0) and game.restore.stock == [1, 1, 0, 0] and game.restore.parts == [1, 0, 0],
			"window consumes two glass and one metal")
	check(not game.repair(4) and game.work_done() == points, "crafting earns no repair credit")
	check(game.repair(0) and not game.repair(0) and game.work_done() == points + 16,
			"install one window for sixteen points")
	var saved := Ledger.new(path)
	check(saved.load_game() and saved.restore.snapshot() == game.restore.snapshot()
			and saved.work_done() == game.work_done() and saved.gold == balance, "restoration and receipts reload")
	var state: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for issue in 10:
		var bad := state.duplicate(true)
		match issue:
			0: bad.restore.kit = false
			1: bad.restore.washed[0] = 1
			2: bad.restore.fixed = []
			3: bad.restore.stock[0] += 1
			4: bad.restore.parts[1] = 1
			5: bad.restore.reclaimed[2] = -1
			6: bad.restore.bought[1] = 1.5
			7: bad.restore.stock = []
			8: bad.restore.unlocked = false
			9: bad.gold += Ledger.KIT_PRICE
		check(write_fixture(path, bad) and not saved.load_game() and saved.restore.snapshot() == game.restore.snapshot(),
				"reject invalid restoration state atomically %d" % issue)
	check_order(game, path)
	game.reset()


func check_order(book: Ledger, path: String) -> void:
	# Keep a partially filled hold while the Warden collects a mixed order.
	for piece in 3:
		check(book.clean(87, piece) == 1, "load one delivery")
	check(book.sell() > 0, "sell three pieces")
	book.voyage.accept(3)
	var gold := book.gold
	var stock := book.restore.stock.duplicate()
	for invalid in [[], [0,0,0,0], [0,0,0,1,0], [-1,2,0,0], [1.5,0,0,0], [1,"1",0,0], [12,0,0,0], [5,5,0,3]]:
		check(not book.order_materials(invalid) and not book.voyage.away() and book.gold == gold, "invalid order %s" % [invalid])
	var batch := [2,0,1,0]
	check(book.order_materials(batch) and book.voyage.ordering and book.voyage.seconds == 60
			and book.gold == gold - 135 and book.restore.pending == batch and book.restore.stock == stock,
			"pay once for mixed order without receiving inventory early")
	check(not book.order_materials(batch) and not book.receive_order() and not book.buy_roll(),
			"orders and purchases wait for the Warden to return")
	check(not book.voyage.tick(59.0) and book.save_game(), "save with one second left")
	var saved := Ledger.new(path)
	check(saved.load_game() and saved.voyage.ordering and saved.voyage.load_count == 3 and saved.voyage.seconds == 1
			and saved.restore.pending == batch and saved.restore.stock == stock and saved.gold == gold - 135,
			"reload keeps the order separate from the original three pieces")
	var state: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for field in ["pending", "ordering"]:
		var bad := state.duplicate(true)
		if field == "pending":
			bad.restore.pending[0] += 1
		else:
			bad.voyage.ordering = false
		check(write_fixture(path, bad) and not saved.load_game() and saved.restore.pending == batch,
				"reject inconsistent order record %s" % field)
	check(saved.voyage.tick(1) and saved.receive_order() and not saved.receive_order() and saved.save_game(),
			"deliver the whole order exactly once")
	check(saved.load_game() and not saved.voyage.away() and saved.voyage.load_count == 3 and saved.gold == gold - 135
			and saved.restore.pending == [0,0,0,0] and saved.restore.stock == [3,1,1,0] and saved.restore.bought == batch,
			"paid stock available on return, with original hold and balance intact")
	check(Restoration.delivery(saved, [0,0,0,1]), "minimum single-unit restock")


func check_fruit(path: String) -> void:
	var book := Ledger.new(path)
	var first := Vector2i(Ledger.FRUIT, 0)
	var second := Vector2i(Ledger.FRUIT, 1)
	check(book.harvested == 0 and book.fruit_time == [0.0, 0.0, 0.0, 0.0] and not book.pick_lemon(0),
			"Four dormant branches on the cursed tree")
	book.pyre.trees[1] = 3
	book.pyre.inherited[1] = true
	check(not book.pick_lemon(-1) and not book.pick_lemon(4), "fruit index bounds")
	check(book.pick_lemon(2) and book.hand == first and book.kind(first) == "Lemon" and book.price() == 15,
			"first fruit uses the free hand")
	check(not book.pick_lemon(1) and book.fruit_time[1] == 0 and not book.deposit(5, first),
			"full hand leaves the next lemon on the tree")
	check(book.sell() == 15 and book.upgrade(1), "first lemon can pay for Bag I")
	book.tick_fruit(30)
	check(not book.pick_lemon(2) and book.pick_lemon(0) and book.clean(1, 0) == 1 and book.pick_lemon(3),
			"mix fruit and scrap with separate regrowth timers")
	check(book.load_game() and book.fruit_time == [120.0, 0.0, 90.0, 120.0] and book.harvested == 3
			and book.cargo == [second, Vector2i(1,0), Vector2i(Ledger.FRUIT,2)], "fruit IDs, timer and bag order reload")
	var scrap := book.value(Vector2i(1,0))
	check(book.price() == 30 + scrap and book.work_done() == 1, "only the scrap adds cleanup credit")
	check(book.sell(1) == 15 and book.load_game() and book.sell() == scrap + 15 and book.work_done() == 1,
			"partial fruit sale and remaining mixed load")
	book.tick_fruit(89)
	check(not book.pick_lemon(2), "fruit still growing after 119 seconds")
	book.tick_fruit(1)
	check(book.pick_lemon(2) and not book.pick_lemon(0) and book.fruit_time[0] == 30,
			"only the harvested branch ripens after 120 seconds")
	var state: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for issue in 6:
		var bad := state.duplicate(true)
		match issue:
			0: bad.harvested = -1
			1: bad.fruit_time = []
			2: bad.fruit_time[0] = 121
			3: bad.fruit_time[1] = -1
			4: bad.cargo[0][1] = bad.harvested
			5: bad.gold += 15
		check(write_fixture(path, bad) and not book.load_game() and book.harvested == 4,
				"reject invalid fruit receipt atomically %d" % issue)
	book.reset()
	check(book.harvested == 0 and book.fruit_time.count(0.0) == 4 and book.cargo.is_empty(), "reset harvest")


func check_fruit_income(path: String) -> void:
	# Branch from the all-sold route, spending the proceeds down to zero.
	var book := Ledger.new(path)
	check(book.load_game() and book.total_left() == 0 and book.cargo.is_empty(), "every piece sold")
	check(book.upgrade(1) and book.upgrade(2) and book.upgrade(0) and book.buy_lantern(),
			"Buy ranks and a lantern before clearing the wallet")
	for roll in floori(book.gold / float(Ledger.ROLL_PRICE)):
		if not book.buy_roll():
			check(false, "spend the final gold on bag rolls")
			return
	# The extra piles can leave a remainder smaller than the price of a roll.
	for candle in book.gold:
		check(book.buy_white_candle(), "Spend the remaining coins on white candles")
	check(book.load_game() and book.gold == 0 and not book.take_kit() and not book.unlock_bench(),
			"all proceeds spent before paying for restoration")
	var earned := book.total_earned()
	book.pyre.trees[1] = 3
	book.pyre.inherited[1] = true
	for harvest in 84:
		if harvest > 0:
			book.tick_fruit(120.0)
		for branch in 4:
			if not book.pick_lemon(branch):
				check(false, "harvest %d, branch %d" % [harvest, branch])
				return
		check(book.price() == 60 and book.sell() == 60 and book.work_done() == book.total_pieces(),
				"fruit earns a flat price without sorting bonus or cleanup credit")
		if harvest == 0:
			check(not book.order_materials([1,0,0,0]) and book.gold == 60,
					"locked workbench blocks an affordable order")
			check(book.take_kit() and book.gold == 0, "first harvest pays for cleaning equipment")
		if harvest == 2:
			check(book.unlock_bench() and book.gold == 0, "next two harvests pay for the bench")
			check(not book.order_materials([1,0,0,0]) and book.restore.stock.max() == 0 and not book.voyage.away(),
					"empty wallet buys no materials")
	check(book.load_game() and book.harvested == 336 and book.gold == Restoration.MATERIAL_COST
			and book.total_earned() == earned + Restoration.COST, "Eighty-four harvests cover the complete restoration budget")
	check(Restoration.apply_work(book) and book.gold == 0 and book.restore.bought == Restoration.SUPPLIES
			and book.completed and book.progress_text() == "100.00%", "all repairs paid for by lemon sales alone")
	book.tick_fruit(120.0)
	check(book.pick_lemon(0) and book.load_game() and book.completed and book.sell() == 15 and book.completed,
			"fruit in hand and later sales keep the restored temple at 100%")


func check_pre_cellar(path: String, original: Ledger, halfway: bool) -> void:
	# Reuse the hand route at the old 25% and 50% marks. Before the jars,
	# a harvest receipt was the only evidence that a tree had borne fruit.
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	old.left.resize(132)
	old.masks.resize(132)
	old.erase("legacy_unlocks")
	old.pyre.erase("trees")
	old.rites.harvested = 1
	old.rites.olive_time[0] = 600.0
	if halfway:
		old.harvested = 1
		old.fruit_time[1] = 90.0
		old.gold += Ledger.LEMON_PRICE
	var migrated := Ledger.new(path)
	check(write_fixture(path, old) and migrated.load_game(), "load a 132-pile campaign")
	check(migrated.left.size() == 144 and migrated.left == original.left and migrated.masks == original.masks
			and migrated.remaining(22) + migrated.remaining(23) == 120, "append twelve untouched piles and preserve old IDs")
	check(migrated.work_done() == original.work_done() and migrated.progress() < (0.5 if halfway else 0.25)
			and migrated.robot_unlocked() and migrated.bell_unlocked() == halfway, "keep earned unlocks at the original thresholds")
	check(migrated.tree_free(0) and migrated.tree_free(1) == halfway and migrated.gold == old.gold,
			"inherit only previously harvested trees and keep the lemon sale")
	check(migrated.clean(132, 0) == 1 and migrated.save_game(), "save a pickup from the new basement")
	var resumed := Ledger.new(path)
	check(resumed.load_game() and resumed.left.size() == 144 and resumed.masks == migrated.masks
			and resumed.hand == Vector2i(132, 0) and resumed.robot_unlocked() and resumed.bell_unlocked() == halfway,
			"normal reload preserves the new pickup and both milestone decisions")
	check(resumed.tree_free(0) and resumed.tree_free(1) == halfway and resumed.rites.count("olive") == 1
			and resumed.rites.olive_time[0] == 600.0 and resumed.harvested == int(halfway)
			and resumed.fruit_time[1] == old.fruit_time[1] and resumed.gold == old.gold, "reload harvest timers and receipts")
	check(original.save_game(), "resume the current campaign at the same handover")


func check_bell(path: String) -> void:
	var game: Ledger = Ledger.new(path)
	check(game.total_left() == game.total_pieces() and game.progress_text() == "0.00%", "global cleanup starts empty")
	check(not game.bell and not game.bell_unlocked() and not game.buy_bell(), "bell starts locked")
	# Keep the base hand and sorting rate so the gold on the receipt is exact.
	var pile := 0
	var halfway := ceili(game.total_work() * 0.5)
	for sold in range(1, halfway):
		if game.left[pile] == 0:
			pile += 1
		if game.clean(pile) != 1 or game.sell() <= 0:
			check(false, "hand route to halfway stalled")
			return
		if sold in [972, 1944]:
			check_pre_cellar(path, game, sold == 1944)
	var balance := game.gold
	check(game.progress() < 0.5 and not game.bell_unlocked(), "one piece short of halfway")
	check(balance > Ledger.BELL_PRICE and not game.buy_bell() and game.gold == balance, "early purchase refused")
	var early: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	early["bell"] = true
	early["gold"] = balance - Ledger.BELL_PRICE
	check(write_fixture(path, early) and not game.load_game() and not game.bell, "reject premature bell receipt")
	while game.left[pile] == 0:
		pile += 1
	check(game.clean(pile) == 1 and game.progress() >= 0.5, "held item counts")
	if game.total_work() % 2 == 0:
		check(game.progress_text() == "50.00%", "halfway percentage")
	check(game.bell_unlocked() and game.price() > 0, "bell unlocks before handover")
	game.gold = Ledger.BELL_PRICE - 1
	check(not game.buy_bell() and not game.bell and game.gold == 239, "insufficient bell funds")
	game.gold = balance
	check(game.buy_bell() and game.bell and game.gold == balance - 240, "buy Survey Bell")
	check(not game.buy_bell() and game.gold == balance - 240 and game.total_earned() == balance, "single receipt")
	var resumed: Ledger = Ledger.new(path)
	check(resumed.load_game() and resumed.bell and resumed.hand == game.hand, "bell and held item persist")
	var state: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	state["gold"] = balance
	check(write_fixture(path, state) and not resumed.load_game(), "reject unpaid bell")
	for invalid in ["true", 1, null]:
		state["bell"] = invalid
		check(write_fixture(path, state) and not resumed.load_game() and resumed.bell, "reject malformed bell atomically")
	state["bell"] = false
	check(write_fixture(path, state) and resumed.load_game() and not resumed.bell, "valid snapshot before bell purchase")
	check(resumed.bell_unlocked() and resumed.buy_bell(), "existing campaign can purchase bell")
	check(resumed.buy_lantern() and resumed.can_equip(2) and resumed.equip(2), "select Bell with lantern lit")
	check(game.load_game() and game.equipped == 2 and game.lantern_lit and game.hand == resumed.hand, "slot persists with cargo")
	check(game.upgrade(1) and game.upgrade(1) and game.upgrade(0), "buy broom while Bell selected")
	check(game.can_equip(1) and game.equip(1) and game.lantern_lit and game.equipped == 1, "switch to broom")
	check(game.toggle_lantern() and game.equipped == 1 and not game.lantern_lit, "light preserves slot")
	check(game.equip(0) and not game.equip(0) and game.load_game() and game.equipped == 0, "keep hand with broom owned")
	var held := game.cargo[0]
	check(game.deposit(5, held) and game.progress() < 0.5, "deposits lower live progress")
	check(game.load_game() and game.bell and game.bell_unlocked(), "earned Bell survives progress drop")
	resumed.reset()
	check(game.load_game() and not game.bell and not game.bell_unlocked(), "reset clears bell")
	check(game.equipped == 0 and not game.lantern and not game.lantern_lit, "reset clears equipment")


func check_station(path: String) -> void:
	var game: Ledger = Ledger.new(path)
	check(game.station == 11 and not game.assign_station(15), "station starts in the courtyard")
	# An early Sanctuary find funds the bag, broom and dispatch unlock.
	check(game.claim_find(game.find_at(95)) and not game.exposed(game.find_at(95)), "claim Sanctuary idol before cleanup")
	check(game.sell_find(game.find_at(95)) == int(game.finds[game.find_at(95)]["gold"]), "station equipment funds")
	for tool in [1, 1, 0, 0, 3]:
		check(game.upgrade(tool), "dispatch prerequisite")
	check(game.work_done() == 0 and game.load_game() and game.sold[game.find_at(95)],
			"early find funds purchases without clearing debris")
	check(not game.assign_station(0) and game.station == 11, "Warden I stays in the courtyard")
	var early: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	early["station"] = 0
	check(write_fixture(path, early) and not game.load_game(), "reject early station in save")
	check(game.upgrade(3) and game.clean(85, 23) == 1, "Warden II and unpaid scrap")
	check(not game.assign_station(2), "dispatch to a locked post requires its key")
	var balance: int = game.gold
	check(game.assign_station(15) and game.station == 15, "dispatch to Sanctuary at Warden II")
	check(not game.assign_station(15) and not game.assign_station(-1) and not game.assign_station(16), "invalid or repeated dispatch")
	var resumed: Ledger = Ledger.new(path)
	check(resumed.load_game() and resumed.station == 15, "dispatch persists immediately")
	check(resumed.gold == balance and resumed.price() == game.value(Vector2i(85, 23)), "dispatch preserves gold and cargo")
	var state: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for invalid in [-1, 16, 2, 2.5, "2", true, null]:
		state["station"] = invalid
		check(write_fixture(path, state) and not resumed.load_game() and resumed.station == 15, "reject invalid station atomically")
	state["station"] = 0
	check(write_fixture(path, state) and resumed.load_game() and resumed.station == 0, "restore nave station")
	check(resumed.assign_station(11) and resumed.sell() == game.value(Vector2i(85, 23)) and resumed.station == 11, "manual sale preserves dispatch")
	check(resumed.assign_station(0) and resumed.assign_station(14), "return to nave and reassign")
	check(resumed.claim_key(1) and resumed.assign_station(2) and resumed.load_game(), "dispatch to unlocked Council Room")
	resumed.reset()
	check(game.load_game() and game.station == 11, "reset restores courtyard station")


func check_upgrades(path: String, with_finds: bool, buy_bell: bool, light := LanternPlan.SKIP, automation := false) -> void:
	# Sell at capacity and every area boundary. Prioritize sorting and allow a
	# mid-Sanctuary handover when funding the Bell from ordinary salvage.
	var game: Ledger = Ledger.new(path)
	var purchases: int = 0
	var trips: int = 0
	var first_max: int = -1
	var pieces: int = 0
	for pile in range(game.left.size()):
		while game.left[pile] > 0:
			var slot: int = game.left[pile] - 1
			if game.clean(pile, slot) != 1:
				check(false, "upgrade route stalled")
				return
			pieces += 1
			if with_finds and game.left[pile] == 0 and game.find_at(pile) >= 0:
				check(game.claim_find(game.find_at(pile)), "claim before appraisal")
			if pieces == game.total_pieces() - 1:
				check(Restoration.finish(game), "fund all repairs before final pickup")
				check(game.progress_text().begins_with("99."), "last floor piece keeps percentage below 100")
			check(game.clean(pile, slot) == 0, "duplicate at every equipment rank")
			if slot == game.units(pile) - 1 and slot >= 23:
				check(game.masks[pile] == (1 << slot) and game.load_game(), "highest slot preserved")
			var full: bool = game.trash + game.scrap == game.capacity()
			var extra_trip := buy_bell and not with_finds and pile == 92 and game.left[pile] == 0
			if full or extra_trip or (pile % 6 == 5 and game.left[pile] == 0):
				trips += 1
				game.sell()
				if with_finds:
					game.sell_finds()
				if game.total_left() == 0:
					continue
				var want_light := light == LanternPlan.EARLY or (light == LanternPlan.AFTER_SORTING and game.bonus() >= 4)
				if want_light and not game.lantern and game.gold >= Ledger.LANTERN_PRICE:
					check(game.buy_lantern(), "buy lantern")
				if buy_bell and not game.bell and game.bell_unlocked() and game.gold >= Ledger.BELL_PRICE:
					check(game.buy_bell(), "buy bell on first affordable handover")
				if automation and game.robot_unlocked() and game.robots < 2 and game.gold >= game.robot_cost():
					check(game.buy_robot(), "buy robot when affordable")
				if automation and game.robots:
					for refit in 3:
						if game.can_spend(game.robot_upgrade_cost(refit)):
							check(game.upgrade_robot(refit), "buy fleet refit")
				if automation and game.levels[1] > 0 and game.rolls_bought == 0 and game.gold >= 12:
					check(game.buy_roll(), "buy one roll")
				for tool in [2, 1, 0, 3]:
					var i: int = int(tool)
					if game.locked(i):
						check(not game.upgrade(i) and not game.requirement(i).is_empty(), "enforce prerequisite")
					elif game.upgrade(i):
						purchases += 1
				if purchases == 31 and first_max < 0:
					first_max = floori(pile / 6.0)
	check(pieces == game.total_pieces() and game.completed, "single piece per target at every rank")
	var find_income := 2500 if with_finds else 0
	var latest_area := 15 if buy_bell and not with_finds else 14
	check(first_max >= 0 and first_max <= latest_area, "all upgrades affordable before final handover")
	check(game.power() == 16 and game.capacity() == 140 and game.bonus() == 7, "maximum tiers")
	check(game.reach() == 6.5 and game.warden_radius() == 6.5, "maximum ranges")
	check(game.load_game() and game.levels == [9, 9, 7, 6], "all upgrades restored")
	var spent := Restoration.COST + (Ledger.BELL_PRICE if buy_bell else 0)
	for tool: Dictionary in game.tools:
		for cost in tool["cost"]:
			spent += int(cost)
	spent += Ledger.LANTERN_PRICE if light != LanternPlan.SKIP else 0
	if automation:
		spent += 1112
		for row: Array in Ledger.ROBOT_UPGRADE_COSTS:
			spent += row[0] + row[1]
		check(game.robot_levels == [2,2,2], "both robots are fully upgraded")
		check(game.robots == 2 and game.rolls_bought == 1, "both robots and a roll")
	check(game.lantern == (light != LanternPlan.SKIP) and game.bell == buy_bell, "accessories restored")
	check(game.total_earned() == game.gold + spent, "full upgrade and accessory receipts")
	check(game.sale_total() == find_income, "optional finds")
	for i in range(4):
		check(game.cost(i) == -1 and not game.upgrade(i), "maximum tier")
	print("Route | finds %dg | bell %s | light %s | robots %d | %d handovers | all ranks in area %d | %d gold left" % [
		find_income, buy_bell, LanternPlan.keys()[light], game.robots, trips, first_max + 1, game.gold])


func write_fixture(path: String, state: Dictionary) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		check(false, "save fixture is writable")
		return false
	file.store_string(JSON.stringify(state))
	file.close()
	return true
