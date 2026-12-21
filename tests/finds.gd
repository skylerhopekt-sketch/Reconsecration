extends SceneTree
## godot --headless --path game --script res://tests/finds.gd
## Exercise the same ledger used by the journal with disposable, isolated saves.

const Ledger := preload("res://scripts/ledger.gd")
const Restoration := preload("res://tests/finish_restoration.gd")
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
		check_early_finds(game, path)
		check_route(game, path)
		check_find_purchases(game, path)
		check_receipts(path)
	for suffix in ["", ".tmp"]:
		var target: String = path + str(suffix)
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(target))
	if failures == 0:
		print("All 25 early and late claims, sale receipts, storage transfers and save checks passed.")
	quit(0 if failures == 0 else 1)


func check_early_finds(game: Ledger, path: String) -> void:
	var stock := game.left.duplicate()
	var stored := game.bins.duplicate(true)
	for i in game.finds.size():
		check(not game.exposed(i) and not game.discovered(i), "fresh site has no hint or journal entry")
		check(game.claim_find(i) and not game.claim_find(i), "claim find %d once before clearing debris" % i)
		check(game.discovered(i) and not game.exposed(i) and game.found_count() == i + 1,
				"early discovery is independent of its map hint")
	check(game.gold == 0 and game.finds_value() == 2500 and game.cargo.is_empty() and game.work_done() == 0,
			"all early discoveries leave cargo, coins and restoration untouched")
	var resumed := Ledger.new(path)
	check(resumed.load_game() and resumed.found_count() == 25 and resumed.finds_value() == 2500, "reload all early claims")
	check(resumed.sell_find(0) == 45 and resumed.sell_finds() == 2455, "early individual and bulk sale")
	check(game.load_game() and game.gold == 2500 and game.sale_total() == 2500 and game.finds_value() == 0,
			"all early receipts survive reload")
	check(game.left == stock and game.bins == stored and game.masks.count(0) == game.masks.size()
			and game.work_done() == 0 and game.total_left() == game.total_pieces(), "ordinary debris stays intact")
	for i in game.finds.size():
		check(game.sold[i] and not game.claim_find(i) and game.sell_find(i) == 0, "no duplicate early sale %d" % i)
	game.reset()


func check_route(game: Ledger, path: String) -> void:
	var expected: int = 0
	var mapped: int = 0
	var ordinary := 0
	var nave := game.remaining(0)
	var prices := {}
	for i in range(game.finds.size()):
		var item: Dictionary = game.finds[i]
		check(game.find_at(int(item["pile"])) == i, "unique pile for " + str(item["id"]))
		check(not game.exposed(i) and not game.discovered(i) and not game.sold[i], "starts unclaimed")
		check(game.sell_find(i) == 0, "cannot sell before discovery")
		expected += int(item["gold"])
		prices[item["gold"]] = true
	for pile in range(game.left.size()):
		for slot in range(game.units(pile)):
			ordinary += Ledger.Catalog.value(Vector2i(pile, slot))
		if game.find_at(pile) != -1:
			mapped += 1
	check(mapped == 25, "exactly one pile per item")
	check(expected == 2500 and prices.size() == 25, "distinct catalogue prices and total")
	check(game.find_at(-1) == -1 and game.find_at(game.left.size()) == -1, "pile bounds")
	check(not game.exposed(-1) and not game.exposed(25) and not game.discovered(-1) and not game.discovered(25),
			"hint and discovery bounds")
	check(not game.claim_find(-1) and not game.claim_find(25), "claim bounds")
	check(game.sell_find(-1) == 0 and game.sell_find(25) == 0, "sale bounds")
	check(game.sell_finds() == 0 and game.found_count() == 0, "empty journal")

	# Start on the roof, clearing each pile by hand and ending in the nave.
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
				check(not game.exposed(index) and not game.discovered(index), "partial clearing gives no map hint or automatic claim")
			var before: int = game.trash + game.scrap
			if game.clean(pile) != 1:
				check(false, "cleanup route stalled")
				return
			check(game.trash + game.scrap == before + 1, "only ordinary items consume carrying space")
		if index < 0:
			continue
		check(game.exposed(index) and not game.discovered(index), "empty pile gives a hint for an unclaimed find")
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
			check(game.finds[index]["id"] == "idol" and game.remaining(0) == nave, "Sanctuary discovery on the first visit")
			var held: int = game.price()
			var before_gold: int = game.gold
			first_sale = int(game.finds[index]["gold"])
			check(game.sell_find(index) == first_sale and game.gold == before_gold + first_sale, "single sale")
			check(game.price() == held and game.sold[index] and game.discovered(index), "journal sale preserves inventory and history")
			check(game.sell_find(index) == 0 and game.sell_finds() == 0, "sale is final")
			var resumed: Ledger = Ledger.new(path)
			check(resumed.load_game() and resumed.sold[index], "single receipt restored")
			check(resumed.hand == game.hand and resumed.hand.x == pile and resumed.price() == held, "first find retains carried object")
			check(resumed.found_count() == 1 and resumed.remaining(0) == nave, "late find reloads before first-room cleanup")
			check(resumed.sell_find(index) == 0 and resumed.gold == game.gold, "single receipt cannot pay twice")

	check(game.found_count() == 24 and game.finds_value() == expected - first_sale - 45, "one unclaimed painting")
	check(Restoration.finish(game), "fund repairs from ordinary sales")
	check(game.finished_work() and not game.completed and game.price() > 0, "ordinary last sale still required")
	game.sell()
	check(game.completed and game.gold == ordinary + first_sale - Restoration.COST, "unsold finds permit completion")
	var painting := game.find_at(0)
	check(game.load_game() and game.completed and game.exposed(painting), "unclaimed painting persists after completion")
	check(not game.discovered(painting) and game.claim_find(painting), "claim after final sale")
	check(game.load_game() and game.completed and game.found_count() == 25, "completed journal persists")
	check(not game.claim_find(painting) and game.finds_value() == expected - first_sale, "complete journal")
	check(game.sale_total() == first_sale, "ordinary sale leaves remaining discoveries available")
	check(game.sell_finds() == expected - first_sale, "bulk sale after completion")
	check(game.sell_finds() == 0 and game.finds_value() == 0, "bulk sale is final")
	check(game.sale_total() == expected and game.gold == ordinary + expected - Restoration.COST, "full proceeds")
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
	var balance := 0
	for slot in range(5):
		var amount := game.value(Vector2i(0, slot))
		balance += amount
		check(game.clean(0) == 1 and game.sell() == amount, "single handover")
	var painting := game.find_at(0)
	var last_piece := Vector2i(0, 5)
	check(game.upgrade(1) and game.clean(0) == 1 and game.exposed(painting), "clearing the last item enables the hint")
	check(game.deposit(5, last_piece) and not game.exposed(painting) and game.stored(last_piece) == 5,
			"last pickup can go back into storage before claiming the painting")
	check(game.sell_finds() == 0 and game.claim_find(painting) and game.load_game() and game.discovered(painting),
			"claim painting while debris remains in a drawer")
	check(game.clean(0,5) == 1 and game.exposed(painting) and not game.claim_find(painting), "clearing again cannot duplicate the find")
	check(game.sell_finds() == 45 and game.upgrade(1) and game.upgrade(0), "spend proceeds on equipment")
	check(game.deposit(5,last_piece) and not game.exposed(painting) and game.sold[painting], "deposit preserves the sale")
	balance += 45 - 5 - 14 - 20
	check(game.gold == balance and game.trash == 0 and game.sale_total() == 45, "spending keeps sale history")
	var resumed: Ledger = Ledger.new(path)
	check(resumed.load_game() and resumed.gold == balance and resumed.capacity() == 10
			and resumed.stored(last_piece) == 5 and resumed.sold[painting] and resumed.sell_find(painting) == 0,
			"purchase and stored debris reload independently")
	check(resumed.clean(0,5) == 1 and resumed.exposed(painting) and not resumed.claim_find(painting), "retrieve after sale")
	var last := game.value(Vector2i(0, 5))
	check(resumed.sell() == last, "ordinary receipt unaffected")
	balance += last
	for slot in [4, 0, 3, 2, 5, 1]:
		check(resumed.clean(4, int(slot)) == 1, "uncover dice in arbitrary order")
	check(resumed.claim_find(resumed.find_at(4)), "claim dice")
	check(resumed.finds_value() == 15 and resumed.sell_finds() == 15, "fixed price for dice")
	balance += 15 - resumed.cost(2)
	var sale := resumed.price() + resumed.cargo.size()
	check(resumed.upgrade(2) and resumed.price() == sale, "sorting applies to carried scrap")
	check(resumed.sale_total() == 60 and resumed.gold == balance, "separate earnings after upgrade")
	check(resumed.load_game() and resumed.sell_finds() == 0, "later discoveries paid once")
	check(resumed.sell() == sale and resumed.gold == balance + sale, "separate scrap handover")


func fixture(path: String, state: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		check(false, "test file writable")
		return
	file.store_string(JSON.stringify(state))
	file.close()


func check_receipts(path: String) -> void:
	var game := Ledger.new(path)
	for slot in range(game.units(0)):
		check(game.clean(0) == 1 and game.sell() == game.value(Vector2i(0, slot)), "clear portrait site")
	var ordinary := game.gold
	var index := game.find_at(0)
	var key: String = game.finds[index]["id"]
	var value := int(game.finds[index]["gold"])
	check(game.claim_find(index) and game.sell_find(index) == value, "valid portrait receipt")
	var state: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for issue in range(12):
		var bad: Dictionary = state.duplicate(true)
		match issue:
			0: bad["sold_find_ids"] = [key, key]
			1: bad["sold_find_ids"] = ["unknown-item"]
			2: bad["sold_find_ids"] = true
			3: bad["gold"] = game.gold + 1
			4: bad["gold"] = ordinary
			5: bad["sold_find_ids"] = [1]
			6: bad["claimed_find_ids"] = [key, key]
			7: bad["claimed_find_ids"] = ["unknown-item"]
			8: bad["claimed_find_ids"] = null
			9: bad["claimed_find_ids"] = []
			10: bad["claimed_find_ids"] = [1]
			11: bad["claimed_find_ids"] = [game.finds[game.find_at(4)]["id"]]
		fixture(path, bad)
		check(not game.load_game(), "invalid receipt, claim or amount %d" % issue)
		check(game.sold[index] and game.gold == ordinary + value and game.found_count() == 1, "invalid restore is atomic")
