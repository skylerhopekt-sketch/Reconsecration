extends SceneTree
## Run from game/ with godot --headless --script res://tests/economy.gd
## This test uses an isolated save and never touches the player's progress.

const Ledger := preload("res://scripts/ledger.gd")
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
	check_bell(path)
	check_station(path)
	for buy_bell in [false, true]:
		check_upgrades(path, false, buy_bell)
		check_upgrades(path, true, buy_bell)
	check_upgrades(path, true, true, LanternPlan.EARLY)
	check_upgrades(path, false, true, LanternPlan.AFTER_SORTING)
	check_upgrades(path, false, true, LanternPlan.EARLY)
	check_storage(path)
	check_keys(path)
	for suffix in ["", ".tmp"]:
		var target: String = path + str(suffix)
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(target))
	if failures == 0:
		print("Economy checks passed, including ordered keys, inventory transfers, equipment, cleanup progress and v4 saves.")
	quit(0 if failures == 0 else 1)


func run_checks(path: String) -> void:
	var game: Ledger = Ledger.new(path)
	check(not game.load_game(), "fresh save")
	check(game.rooms.size() == 16 and game.tools.size() == 4, "configuration")
	check(game.left.size() == 96 and game.total_left() == 1632, "initial stock")
	check(game.remaining(0) == 36 and game.remaining(15) == 126, "per-room stock")
	check(game.rooms[6]["id"] == "passage" and game.remaining(6) == 96, "East Passage stock")
	for area in range(11, 15):
		var expected_id: String = str(["court", "graves", "westgraves", "eastgraves"][area - 11])
		check(game.rooms[area]["id"] == expected_id, "outdoor area order")
		check(game.remaining(area) == (area + 10) * 6, "outdoor cleanup stock")
	check(game.capacity() == 1 and game.power() == 1 and game.bonus() == 0, "starting equipment")
	check(game.reach() == 2.5 and game.warden_radius() == 2.5, "starting range")
	check(game.masks.size() == 96 and game.masks.count(0) == 96, "all pieces present")
	check(game.clean(-1) == 0 and game.clean(96) == 0, "access bounds")
	check(game.clean(0, -2) == 0 and game.clean(0, 6) == 0, "slot bounds")
	check(game.sell() == 0 and not game.upgrade(0) and not game.upgrade(-1), "empty wallet")
	check(game.locked(0) and game.locked(2) and game.locked(3), "initial prerequisites")
	check(not game.locked(1) and game.cost(1) == 5 and game.cost(0) == 20, "early prices")
	check(game.clean(1, 5) == 1 and game.masks[1] == 32, "select the exact scrap piece")
	check(game.gold == 0 and game.price() == 3 and game.scrap == 1, "pickup holds one unpaid piece")
	check(game.clean(0) == 0 and game.clean(1) == 0, "one combined hand slot")
	check(game.sell() == 3 and game.clean(1, 5) == 0, "sold piece never respawns")
	check(game.clean(1, 1) == 1 and game.masks[1] == 34 and game.sell() == 3, "second handover")
	check(game.load_game() and game.masks[1] == 34 and game.left[1] == 4, "arbitrary selection restored")
	check(game.upgrade(1) and game.capacity() == 5 and game.gold == 1, "first bag")
	check(game.cost(1) == 14 and game.locked(0), "second bag unlocks broom")
	check(game.clean(1) == 1 and game.masks[1] == 35, "implicit pickup uses lowest untouched slot")
	for _unit in range(3):
		check(game.clean(1) == 1, "scrap pickup")
	check(game.masks[1] == 63 and game.clean(1) == 0, "empty pile")
	check(game.clean(0, 5) == 1 and game.clean(0, 2) == 0, "five mixed items fill the bag")
	check(game.price() == 13 and game.sell() == 13, "mixed appraisal")
	check(game.upgrade(1) and game.capacity() == 10 and not game.locked(0), "broom prerequisite")
	for _unit in range(6):
		check(game.clean(4) == 1, "one scrap per hand action")
	for _unit in range(4):
		check(game.clean(0) == 1, "one trash per hand action")
	check(game.clean(0) == 0 and game.left[0] == 1, "ten-slot limit")
	check(game.sell() == 22 and game.upgrade(0) and game.gold == 2, "buy first broom")
	check(game.reach() == 3.2 and game.power() == 1, "first broom extends reach")
	check(not game.locked(2) and game.locked(3), "unlock sorting before Warden")
	for pile in [0, 2, 3, 5]:
		while game.left[pile] > 0:
			if game.scrap + game.trash == game.capacity():
				game.sell()
			if game.clean(int(pile)) != 1:
				check(false, "first broom route stalled")
				return
	check(game.remaining(0) == 0 and game.sell() == 9 and game.gold == 21, "Nave cleared")
	check(game.clean(7) == 1 and game.clean(7) == 1 and game.sell() == 6, "second area")
	check(game.upgrade(2) and game.gold == 2, "sorting purchase")
	check(game.clean(7, 8) == 1 and game.clean(6, 5) == 1 and game.price() == 6, "bonus on both items")
	check(game.save_ok, "autosave")
	var resumed: Ledger = Ledger.new(path)
	check(resumed.load_game(), "resume")
	check(resumed.levels == game.levels and resumed.left == game.left, "stock and upgrades persist")
	check(resumed.gold == 2 and resumed.price() == 6 and resumed.remaining(1) == 50, "inventory persists")
	check(resumed.masks == game.masks and resumed.clean(7, 8) == 0, "duplicate slot refused on reload")

	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(raw) != TYPE_DICTIONARY:
		check(false, "valid save file")
		return
	var state: Dictionary = raw
	for problem in range(12):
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
		var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			check(false, "test save is writable")
			return
		file.store_string(JSON.stringify(bad))
		file.close()
		check(not resumed.load_game(), "reject invalid snapshot %d" % problem)
		check(resumed.left == game.left and resumed.gold == game.gold, "failed load is atomic")
	check(resumed.save_game(), "replace bad snapshot")
	state["version"] = 3
	check(write_fixture(path, state) and not resumed.load_game(), "ignore previous save format")
	check(resumed.save_game(), "save v4 again")

	# Clear the Sanctuary first. Finish the vigil in the West Gallery.
	for pile in range(95, 5, -1):
		if pile == 89:
			check(resumed.remaining(15) == 0 and resumed.remaining(1) == 50, "Sanctuary before galleries")
			check(resumed.load_game() and not resumed.completed, "intermediate room completion persists")
		while resumed.left[pile] > 0:
			if resumed.trash + resumed.scrap == resumed.capacity():
				resumed.sell()
			if resumed.clean(pile) <= 0:
				check(false, "all piles accessible in reverse order")
				return
	check(resumed.total_left() == 0 and resumed.remaining(1) == 0, "full route")
	check(resumed.progress() == 1.0 and resumed.progress_text() == "100.00%", "last pickup completes cleanup")
	check(not resumed.completed and resumed.price() > 0, "last sale still required")
	resumed.sell()
	# 1088 trash, 544 scrap, 1594 sorted units, 64 gold spent.
	check(resumed.gold == 4250 and resumed.completed, "final accounting")
	check(game.load_game() and game.completed and game.gold == 4250, "completion persists")
	for _i in range(6):
		check(game.upgrade(2), "sorting tier")
	check(game.cost(2) == -1 and not game.upgrade(2) and game.bonus() == 7, "max tier")
	game.reset()
	check(resumed.load_game() and resumed.total_left() == 1632, "reset saved")
	check(resumed.gold == 0 and not resumed.completed, "reset progress")
	check(resumed.masks.count(0) == 96 and resumed.capacity() == 1, "reset hand and cleared slots")


func check_open_map(path: String) -> void:
	var game: Ledger = Ledger.new(path)
	check(game.clean(85, 23) == 1 and game.price() == 3, "start in the East Graves with one free hand")
	check(game.clean(0) == 0 and game.load_game(), "hand capacity applies across rooms")
	check(game.hand == Vector2i(85, 23) and game.masks[85] == 1 << 23, "exact held scrap restored")
	check(game.sell() == 3 and game.clean(67, 0) == 1 and game.sell() == 3, "courtyard second")
	check(game.upgrade(1), "first bag from two outdoor sales")
	for pile in [95, 7, 42, 80, 88]:
		check(game.clean(pile, 2) == 1, "mixed-area load at %d" % pile)
	check(game.remaining(0) == 36 and game.total_left() == 1625, "Nave remains untouched")
	check(game.price() == 9 and game.clean(14) == 0, "mixed-area value and bag capacity")
	var resumed: Ledger = Ledger.new(path)
	check(resumed.load_game() and resumed.masks == game.masks and resumed.left == game.left, "mixed-area restore")
	check(resumed.sell() == 9 and resumed.gold == 10, "exact mixed-area sale")
	check(resumed.clean(88, 2) == 0 and resumed.clean(88, 1) == 1, "revisit partially cleared graves")
	var bad: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	bad["masks"][85] = 1 << 24
	check(write_fixture(path, bad) and not resumed.load_game(), "reject an out-of-range graveyard slot")
	check(resumed.masks[85] == 1 << 23 and resumed.gold == 10, "failed free-order load is atomic")
	resumed.reset()


func check_floor_poses(path: String) -> void:
	var game: Ledger = Ledger.new(path)
	var resumed: Ledger = Ledger.new(path)
	var scrap := Vector2i(85, 23)
	var trash := Vector2i(0, 5)
	game.poses[scrap] = Vector3(-3.25, 10.5, 1.125)
	game.poses[trash] = Vector3(4.75, -22.5, -2.375)
	check(game.save_game() and resumed.load_game() and resumed.poses == game.poses, "floor poses round trip")
	check(resumed.gold == 0 and resumed.price() == 0 and resumed.progress() == 0.0, "pushing earns no credit")
	check(resumed.masks.count(0) == 96 and resumed.found_count() == 0, "pushing leaves piles uncleared")
	check(resumed.clean(scrap.x, scrap.y) == 1 and not resumed.poses.has(scrap), "pickup removes its pose")
	check(resumed.clean(trash.x, trash.y) == 0 and resumed.poses.has(trash), "full hand preserves floor pose")
	check(game.load_game() and game.poses == resumed.poses and game.hand == scrap, "pickup autosaves floor and hand")

	var state: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	state["poses"].append_array([
		null, {}, [0], [85, 23, 1, 2, 3], [-1, 0, 1, 2, 3], [96, 0, 1, 2, 3],
		[0, 6, 1, 2, 3], [0, 2.5, 1, 2, 3], [0, 0, true, 2, 3], [0, 1, 1, null, 3],
		[0, 2, 1, 2, "3"], [0, 3, -35, 2, 3], [0, 4, 1, -48, 3], [2, 1, 1, 35, 3],
		[3, 2, 1, 2, 1e50]
	])
	check(write_fixture(path, state) and game.load_game(), "ignore malformed and collected positions")
	check(game.poses == resumed.poses and game.price() == 3 and game.hand == scrap, "keep valid poses and cargo")
	state["poses"] = "damaged"
	check(write_fixture(path, state) and game.load_game() and game.poses.is_empty(), "ignore malformed pose list")
	state.erase("poses")
	check(write_fixture(path, state) and game.load_game() and game.sell() == 3, "movement metadata is optional")

	game.reset()
	for bin in range(game.bins.size()):
		for id: Vector2i in game.bins[bin].duplicate():
			check(game.spill(bin, id, Vector3.ZERO), "spill stored stock before moving every piece")
	for pile in range(game.left.size()):
		for slot in range(game.left[pile]):
			game.poses[Vector2i(pile, slot)] = Vector3(pile * 0.314, slot * -1.875, 0.9375)
	check(game.save_game() and resumed.load_game() and resumed.poses.size() == 1632, "all pieces can move")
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
	check(seen.size() > 0 and game.total_left() == 1632, "stored stock stays within temple total")
	var item: Vector2i = game.bins[0][0]
	check(game.clean(item.x, item.y) == 1 and game.stored(item) == -1, "take from bin")
	check(game.hand == item and game.cargo == [item] and game.total_left() == 1631, "cargo and held item agree")
	check(not game.deposit(-1, item) and not game.deposit(36, item), "invalid deposit preserves inventory")
	check(game.deposit(5, item) and not game.deposit(5, item) and game.stored(item) == 5, "transfer to empty bin")
	check(game.cargo.is_empty() and game.price() == 0 and game.hand.x == -1, "deposit cancels pickup")
	check(game.load_game() and game.bins[5] == [item] and game.progress() == 0.0, "moved inventory persists")
	var pose := Vector3(-8.25, 7.5, 0.75)
	check(not game.spill(0, item, pose) and not game.spill(5, item, Vector3.INF), "reject invalid spill")
	check(game.spill(5, item, pose) and not game.spill(5, item, pose), "spill once")
	check(game.load_game() and game.poses.get(item) == pose and game.stored(item) == -1, "spilled item on floor")
	check(game.price() == 0 and game.total_left() == 1632, "spilling earns no progress")
	check(game.clean(item.x, item.y) == 1 and not game.poses.has(item), "pick up spilled piece")
	check(game.sell() > 0 and game.cargo.is_empty() and not game.deposit(5, item), "sold piece cannot return")

	for i in range(7):
		check(game.clean(7, i) == 1 and game.sell() == 3, "earn two bag tiers")
	check(game.upgrade(1) and game.upgrade(1), "ten-slot bag for storage")
	for i in range(9):
		check(game.clean(9, i) == 1, "load bag in slot order")
	check(game.deposit(5, Vector2i(9, 3)) and game.load_game(), "deposit middle item")
	check(game.cargo.size() == 8 and game.cargo[3] == Vector2i(9, 4), "remaining bag order persists")
	for i in range(7):
		check(game.deposit(5, game.cargo[0]), "fill compartment")
	check(not game.deposit(5, game.cargo[0]) and game.price() == 1, "full bin keeps last item in bag")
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
			11: bad["bins"][17].append([96, 0])
		check(write_fixture(path, bad) and not game.load_game(), "reject inventory fault %d" % fault)
		check(game.cargo == [Vector2i(9, 8)] and game.stored(Vector2i(9, 3)) == 5, "inventory restore is atomic")
	game.reset()
	check(game.load_game() and game.bins == initial and game.cargo.is_empty(), "reset restores original inventory")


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
	for slot in [-1, 1, 2, 3]:
		check(not game.can_equip(slot) and not game.equip(slot) and game.equipped == 0, "unavailable equipment")
	check(not game.lantern and not game.lantern_lit and not game.toggle_lantern(), "starts without light")
	for i in range(5):
		check(not game.buy_lantern(), "insufficient lantern funds")
		check(game.clean(1, i) == 1 and game.sell() == 3, "earn lantern cost")
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(game.gold == 15 and game.buy_lantern() and game.lantern_lit and game.gold == 0, "lantern lights on purchase")
	check(game.total_earned() == 15 and game.equipped == 0, "lantern is independent of selected item")
	var resumed := Ledger.new(path)
	check(resumed.load_game() and resumed.lantern and resumed.lantern_lit, "purchase and light persist")
	check(resumed.toggle_lantern() and resumed.load_game() and not resumed.lantern_lit, "extinguish and reload")
	for slot in range(5):
		check(resumed.clean(4, slot) == 1 and resumed.sell() == 3, "earn enough for duplicate")
	check(not resumed.buy_lantern() and resumed.gold == 15 and not resumed.lantern_lit, "single purchase")
	check(resumed.toggle_lantern() and resumed.lantern_lit, "relight")
	for field in ["lantern", "lantern_lit", "equipped"]:
		var invalid_values: Array = [1, "true", null] if field != "equipped" else [-1, 1, 2, 3, 1.5, true, "0", null]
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
	check(not resumed.lantern and not resumed.lantern_lit and resumed.gold == 15, "restore original balance")
	resumed.reset()


func check_bell(path: String) -> void:
	var game: Ledger = Ledger.new(path)
	check(game.total_pieces() == 1632 and game.progress_text() == "0.00%", "global cleanup starts empty")
	check(not game.bell and not game.bell_unlocked() and not game.buy_bell(), "bell starts locked")
	# Keep the base hand and sorting rate so the gold on the receipt is exact.
	var pile := 0
	for _i in range(815):
		if game.left[pile] == 0:
			pile += 1
		if game.clean(pile) != 1 or game.sell() <= 0:
			check(false, "hand route to halfway stalled")
			return
	var balance := game.gold
	check(game.progress_text() == "49.93%" and not game.bell_unlocked(), "one piece short of halfway")
	check(balance > Ledger.BELL_PRICE and not game.buy_bell() and game.gold == balance, "early purchase refused")
	var early: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	early["bell"] = true
	early["gold"] = balance - Ledger.BELL_PRICE
	check(write_fixture(path, early) and not game.load_game() and not game.bell, "reject premature bell receipt")
	check(game.clean(pile) == 1 and game.progress() == 0.5 and game.progress_text() == "50.00%", "held item counts")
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
	check(game.station == 0 and not game.assign_station(15), "station starts in the nave")
	# A Sanctuary find funds the bag, broom and dispatch unlock.
	for slot in range(game.left[95]):
		check(game.clean(95, slot) == 1 and game.sell() == 1, "hand delivery before dispatch")
	check(game.claim_find(game.find_at(95)), "claim Sanctuary idol")
	check(game.sell_find(game.find_at(95)) == 300, "station equipment funds")
	for tool in [1, 1, 0, 0, 3]:
		check(game.upgrade(tool), "dispatch prerequisite")
	check(not game.assign_station(11) and game.station == 0, "Warden I stays at the nave")
	var early: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	early["station"] = 11
	check(write_fixture(path, early) and not game.load_game(), "reject early station in save")
	check(game.upgrade(3) and game.clean(85, 23) == 1, "Warden II and unpaid scrap")
	check(not game.assign_station(2), "dispatch to a locked post requires its key")
	var balance: int = game.gold
	check(game.assign_station(15) and game.station == 15, "dispatch to Sanctuary at Warden II")
	check(not game.assign_station(15) and not game.assign_station(-1) and not game.assign_station(16), "invalid or repeated dispatch")
	var resumed: Ledger = Ledger.new(path)
	check(resumed.load_game() and resumed.station == 15, "dispatch persists immediately")
	check(resumed.gold == balance and resumed.price() == 3, "dispatch preserves gold and cargo")
	var state: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for invalid in [-1, 16, 2, 2.5, "2", true, null]:
		state["station"] = invalid
		check(write_fixture(path, state) and not resumed.load_game() and resumed.station == 15, "reject invalid station atomically")
	state["station"] = 0
	check(write_fixture(path, state) and resumed.load_game() and resumed.station == 0, "restore nave station")
	check(resumed.assign_station(11) and resumed.sell() == 3 and resumed.station == 11, "manual sale preserves dispatch")
	check(resumed.assign_station(0) and resumed.assign_station(14), "return to nave and reassign")
	check(resumed.claim_key(1) and resumed.assign_station(2) and resumed.load_game(), "dispatch to unlocked Council Room")
	resumed.reset()
	check(game.load_game() and game.station == 0, "reset restores nave station")


func check_upgrades(path: String, with_finds: bool, buy_bell: bool, light := LanternPlan.SKIP) -> void:
	# Sell at capacity and every area boundary. Buy one available rank per line,
	# prioritizing sorting. Buying the bell without selling finds requires one
	# extra handover in the Sanctuary to afford the last rank before the ending.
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
			if pieces == 1631:
				check(game.progress_text() == "99.93%", "last floor piece keeps percentage below 100")
			check(game.clean(pile, slot) == 0, "duplicate at every equipment rank")
			if slot == 23:
				check(game.masks[pile] == 8388608 and game.load_game(), "highest slot preserved")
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
				for tool in [2, 1, 0, 3]:
					var i: int = int(tool)
					if game.locked(i):
						check(not game.upgrade(i) and not game.requirement(i).is_empty(), "enforce prerequisite")
					elif game.upgrade(i):
						purchases += 1
				if purchases == 31 and first_max < 0:
					first_max = floori(pile / 6.0)
	check(pieces == 1632 and game.completed, "single piece per target at every rank")
	var find_income := 2500 if with_finds else 0
	if light == LanternPlan.EARLY and not with_finds:
		# Delaying sorting costs more than the lantern itself. Recover the last
		# broom rank with one optional find, even after the final handover.
		var idol := game.find_at(95)
		check(game.claim_find(idol) and game.sell_find(idol) == 300, "late claim funds final rank")
		check(game.upgrade(0), "finish early-lantern route after cleanup")
		find_income = 300
		first_max = 15
	else:
		var latest_area := 15 if buy_bell and not with_finds else 14
		check(first_max >= 0 and first_max <= latest_area, "all upgrades affordable before final handover")
	check(game.power() == 16 and game.capacity() == 140 and game.bonus() == 7, "maximum tiers")
	check(game.reach() == 6.5 and game.warden_radius() == 6.5, "maximum ranges")
	check(game.load_game() and game.levels == [9, 9, 7, 6], "all upgrades restored")
	var spent := 9254 + (Ledger.BELL_PRICE if buy_bell else 0)
	spent += Ledger.LANTERN_PRICE if light != LanternPlan.SKIP else 0
	check(game.lantern == (light != LanternPlan.SKIP) and game.bell == buy_bell, "accessories restored")
	check(game.total_earned() == game.gold + spent, "full upgrade and accessory receipts")
	check(game.sale_total() == find_income, "optional finds")
	for i in range(4):
		check(game.cost(i) == -1 and not game.upgrade(i), "maximum tier")
	print("Route | finds %dg | bell %s | light %s | %d handovers | all ranks in area %d | %d gold left" % [
		find_income, buy_bell, LanternPlan.keys()[light], trips, first_max + 1, game.gold])


func write_fixture(path: String, state: Dictionary) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		check(false, "save fixture is writable")
		return false
	file.store_string(JSON.stringify(state))
	file.close()
	return true
