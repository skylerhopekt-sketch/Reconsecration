extends SceneTree
## godot --headless --path game --script res://tests/finds.gd
## Exercise the same ledger used by the journal with disposable, isolated saves.

const Ledger := preload("res://scripts/ledger.gd")
var failures: int = 0


func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("Finds check failed — " + label)


func _initialize() -> void:
	var path: String = "user://finds-test-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var game: Ledger = Ledger.new(path)
	check(game.finds.size() == 25 and game.sold.size() == 25, "catalogue size")
	if failures == 0:
		check_route(game, path)
		check_find_purchases(game, path)
		check_older_saves(path + ".v3", path + ".v2", path + ".v1")
	for suffix in ["", ".tmp", ".v3", ".v3.tmp", ".v2", ".v2.tmp", ".v1"]:
		var target: String = path + str(suffix)
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(target))
	if failures == 0:
		print("All 25 manual claims, sale receipts, ordinary sales and save migrations passed.")
	quit(0 if failures == 0 else 1)


func check_route(game: Ledger, path: String) -> void:
	var expected: int = 0
	var mapped: int = 0
	for i in range(game.finds.size()):
		var item: Dictionary = game.finds[i]
		check(game.find_at(int(item["pile"])) == i, "unique pile for " + str(item["id"]))
		check(not game.exposed(i) and not game.discovered(i) and not game.sold[i], "starts hidden")
		check(not game.claim_find(i), "cannot claim before exposure")
		check(game.sell_find(i) == 0, "cannot sell before discovery")
		expected += int(item["gold"])
	for pile in range(game.left.size()):
		if game.find_at(pile) != -1:
			mapped += 1
	check(mapped == 25, "exactly one pile per item")
	check(expected == 2500, "catalogue price total")
	check(game.find_at(-1) == -1 and game.find_at(game.left.size()) == -1, "pile bounds")
	check(not game.claim_find(-1) and not game.claim_find(25), "claim bounds")
	check(game.sell_find(-1) == 0 and game.sell_find(25) == 0, "sale bounds")
	check(game.sell_finds() == 0 and game.found_count() == 0, "empty journal")

	# Start in the Sanctuary, clearing each pile by hand and ending in the nave.
	var found: int = 0
	var first_sale: int = 0
	for pile in range(game.left.size() - 1, -1, -1):
		var index: int = game.find_at(pile)
		while game.left[pile] > 0:
			if game.trash + game.scrap == game.capacity():
				var receipts: int = game.sale_total()
				var pending: int = game.finds_value()
				var amount: int = game.price()
				check(game.sell() == amount, "ordinary price")
				check(game.sale_total() == receipts and game.finds_value() == pending, "ordinary sale leaves finds intact")
			if index >= 0:
				check(not game.exposed(index) and not game.claim_find(index), "partial pile remains hidden")
			var before: int = game.trash + game.scrap
			if game.clean(pile) != 1:
				check(false, "cleanup route stalled")
				return
			check(game.trash + game.scrap == before + 1, "only ordinary items consume carrying space")
		if index < 0:
			continue
		check(game.exposed(index) and not game.discovered(index), "empty pile exposes an unclaimed find")
		check(game.sell_find(index) == 0 and game.found_count() == found, "exposure alone gives no credit")
		if pile == 0:
			continue # Leave the painting in the nave until after the final handover.
		var cargo := game.price()
		var coins := game.gold
		check(game.claim_find(index) and not game.claim_find(index), "claim exactly once")
		check(game.price() == cargo and game.gold == coins, "claim preserves cargo and gold")
		found += 1
		check(game.found_count() == found and game.discovered(index), "claim adds journal entry")
		check(game.clean(pile) == 0 and game.found_count() == found, "cleared pile cannot reward twice")
		if found == 1:
			check(game.finds[index]["id"] == "idol" and game.remaining(0) == 36, "Sanctuary discovery on the first visit")
			var held: int = game.price()
			var before_gold: int = game.gold
			first_sale = int(game.finds[index]["gold"])
			check(game.sell_find(index) == first_sale and game.gold == before_gold + first_sale, "single sale")
			check(game.price() == held and game.sold[index] and game.discovered(index), "journal sale preserves inventory and history")
			check(game.sell_find(index) == 0 and game.sell_finds() == 0, "sale is final")
			var resumed: Ledger = Ledger.new(path)
			check(resumed.load_game() and resumed.sold[index], "single receipt restored")
			check(resumed.hand == game.hand and resumed.hand.x == pile and resumed.price() == held, "first find retains carried object")
			check(resumed.found_count() == 1 and resumed.remaining(0) == 36, "late find reloads before first-room cleanup")
			check(resumed.sell_find(index) == 0 and resumed.gold == game.gold, "single receipt cannot pay twice")

	check(game.found_count() == 24 and game.finds_value() == expected - first_sale - 45, "one unclaimed painting")
	check(not game.completed and game.price() > 0, "ordinary last sale still required")
	game.sell()
	check(game.completed and game.gold == 2720 + first_sale, "unsold finds permit completion")
	var painting := game.find_at(0)
	check(game.load_game() and game.completed and game.exposed(painting), "unclaimed painting persists after ending")
	check(not game.discovered(painting) and game.claim_find(painting), "claim after final sale")
	check(game.load_game() and game.completed and game.found_count() == 25, "completed journal persists")
	check(not game.claim_find(painting) and game.finds_value() == expected - first_sale, "complete journal")
	check(game.sale_total() == first_sale, "ordinary sale leaves remaining discoveries available")
	check(game.sell_finds() == expected - first_sale, "bulk sale after completion")
	check(game.sell_finds() == 0 and game.finds_value() == 0, "bulk sale is final")
	check(game.sale_total() == expected and game.gold == 2720 + expected, "full proceeds")
	var saved: Ledger = Ledger.new(path)
	check(saved.load_game() and saved.completed, "completed game reloads")
	check(saved.sold == game.sold and saved.sale_total() == expected, "all receipts restored")
	check(saved.found_count() == 25 and saved.sell_finds() == 0, "journal history survives sale")
	check(saved.upgrade(1) and saved.upgrade(1) and saved.upgrade(0) and saved.upgrade(2) and saved.load_game() and saved.sale_total() == expected, "upgrade preserves fixed proceeds")
	saved.reset()
	check(game.load_game() and game.gold == 0 and game.found_count() == 0, "reset clears discoveries")
	check(game.sale_total() == 0 and not game.sold.has(true), "reset clears receipts")


func check_find_purchases(game: Ledger, path: String) -> void:
	# Five single deliveries fund the bag. The painting then funds both
	# the ten-slot bag and the first broom while one piece remains carried.
	for _unit in range(5):
		check(game.clean(0) == 1 and game.sell() == 1, "single handover")
	check(game.upgrade(1) and game.clean(0) == 1 and game.trash == 1, "uncover painting")
	check(game.sell_finds() == 0 and game.claim_find(game.find_at(0)), "bulk sale excludes unclaimed painting")
	check(game.sell_finds() == 45 and game.upgrade(1) and game.upgrade(0), "spend proceeds on equipment")
	check(game.gold == 11 and game.trash == 1 and game.sale_total() == 45, "spending keeps sale history")
	var resumed: Ledger = Ledger.new(path)
	check(resumed.load_game() and resumed.gold == 11 and resumed.capacity() == 10, "purchase reloads")
	check(resumed.sell() == 1, "ordinary receipt unaffected")
	for slot in [4, 0, 3, 2, 5, 1]:
		check(resumed.clean(4, int(slot)) == 1, "uncover dice in arbitrary order")
	check(resumed.claim_find(resumed.find_at(4)), "claim dice")
	check(resumed.finds_value() == 15 and resumed.sell_finds() == 15, "fixed price for dice")
	check(resumed.upgrade(2) and resumed.price() == 24, "sorting applies to carried scrap")
	check(resumed.sale_total() == 60 and resumed.gold == 2, "separate earnings after upgrade")
	check(resumed.load_game() and resumed.sell_finds() == 0, "later discoveries paid once")
	check(resumed.sell() == 24 and resumed.gold == 26, "separate scrap handover")


func fixture(path: String, state: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		check(false, "test file writable")
		return
	file.store_string(JSON.stringify(state))
	file.close()


func check_older_saves(path: String, previous_path: String, old_path: String) -> void:
	var game: Ledger = Ledger.new(path, old_path, previous_path)
	var old_left: Array[int] = []
	old_left.resize(30)
	old_left.fill(0)
	var old: Dictionary = {
		"version": 1, "left": old_left, "levels": [0, 0, 0],
		"gold": 640, "trash": 0, "scrap": 0
	}
	fixture(old_path, old)
	check(game.load_game() and game.gold == 640 and game.sale_total() == 0, "original five-room save")
	var available: int = 0
	var available_gold: int = 0
	var hidden: int = -1
	for i in range(game.finds.size()):
		var area: int = floori(float(game.finds[i]["pile"]) / 6.0)
		if area in [0, 1, 2, 7, 15]:
			available += 1
			available_gold += int(game.finds[i]["gold"])
			check(game.discovered(i), "previously cleared legacy pile reveals its find")
		else:
			hidden = i
			check(not game.discovered(i), "finds in untouched piles stay hidden")
	check(game.found_count() == available and game.finds_value() == available_gold, "legacy appraisal")
	check(game.sell_finds() == available_gold and game.load_game(), "legacy item sales persist")
	check(game.sell_finds() == 0 and game.gold == 640 + available_gold, "legacy sales cannot recur")
	check(FileAccess.get_file_as_string(old_path) == JSON.stringify(old), "original save intact")

	# A prior v2 save has no receipt field. A found item may remain unsold forever.
	var piles: Array[int] = []
	piles.resize(game.left.size())
	piles.fill(0)
	var expanded: Dictionary = {
		"version": 2, "left": piles, "levels": [0, 0, 0], "legacy": false,
		"gold": 2720, "trash": 0, "scrap": 0
	}
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	fixture(previous_path, expanded)
	check(game.load_game() and game.completed and game.found_count() == 25, "pre-journal expanded save")
	check(game.gold == 2720 and game.sale_total() == 0, "no automatic payment")
	var value: int = int(game.finds[0]["gold"])
	var key: String = str(game.finds[0]["id"])
	check(game.sell_find(0) == value and game.load_game(), "new receipts in earlier v2 save")
	check(FileAccess.get_file_as_string(previous_path) == JSON.stringify(expanded), "v2 save intact")
	expanded["version"] = 3
	expanded["levels"] = [0, 0, 0, 0]
	expanded["sold_find_ids"] = [key]
	expanded["gold"] = 2720 + value
	fixture(path, expanded)
	check(game.load_game() and game.completed and game.found_count() == 25, "v3 automatic discoveries retained")
	check(game.sold[0] and game.finds_value() == 2500 - value and not game.claim_find(0), "v3 sales retained")
	check(game.save_game() and game.load_game() and game.found_count() == 25, "migrated claims persist")
	for issue in range(11):
		var bad: Dictionary = expanded.duplicate(true)
		match issue:
			0: bad["sold_find_ids"] = [key, key]
			1: bad["sold_find_ids"] = ["unknown-item"]
			2: bad["sold_find_ids"] = true
			3: bad["gold"] = 2720 + value + 1
			4: bad["gold"] = 2720
			5: bad["sold_find_ids"] = [1]
			6: bad["claimed_find_ids"] = [key, key]
			7: bad["claimed_find_ids"] = ["unknown-item"]
			8: bad["claimed_find_ids"] = null
			9: bad["claimed_find_ids"] = []
			10: bad["claimed_find_ids"] = [1]
		fixture(path, bad)
		check(not game.load_game(), "invalid receipt or amount %d" % issue)
		check(game.sold[0] and game.gold == 2720 + value, "invalid restore leaves prior state intact")
	if hidden >= 0:
		var untouched: Ledger = Ledger.new(path)
		expanded["left"] = untouched.left
		expanded["sold_find_ids"] = [game.finds[hidden]["id"]]
		expanded["gold"] = int(game.finds[hidden]["gold"])
		fixture(path, expanded)
		check(not game.load_game(), "cannot claim a receipt for an uncleared pile")
		expanded["claimed_find_ids"] = expanded["sold_find_ids"]
		expanded["sold_find_ids"] = []
		expanded["gold"] = 0
		fixture(path, expanded)
		check(not game.load_game() and game.found_count() == 25, "reject hidden claim atomically")
