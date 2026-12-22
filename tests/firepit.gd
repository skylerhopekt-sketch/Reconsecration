extends "res://tests/naddaha.gd"
## Open the firepit through its letter and the Vestry prayer. Keep the
## receipts for wood, oil, lantern fuel, destroyed salvage and new wax apart.
const Catalog := preload("res://scripts/salvage.gd")


func at_fire(available := true) -> void:
	var p: Vector3 = game.firepit.CENTER
	var open_menu: bool = available and game.book.pyre.active
	await aim(p + Vector3(0, .03, 1.65), p + Vector3.UP * .4, "firepit" if available else "")
	await press(KEY_E)
	await settle()
	check(game.mode == ("firepit" if open_menu else "walk"), "Only burning an item opens a confirmation")


func supplies(book: Ledger) -> void:
	for i in 6:
		check(book.claim_find(i) and book.sell_find(i) > 0, "Fund the supply run")
	await aim(game.workbench.approach(), game.workbench.point(), "bench")
	await press(KEY_E)
	await settle()
	await action("unlock_bench")
	check(book.restore.unlocked, "Open the workbench for lumber orders")
	game.open("walk")
	await aim(game.warden.global_position + Vector3(-1.15, -1.4, .45), game.warden.global_position, "warden")
	await press(KEY_E)
	await settle()
	await action("pouch")
	await action("buy_supply", 1)
	await action("buy_white_candle")
	check(book.rites.count("olive_oil") == 1 and book.white_candles == 1, "Buy one flask and a white taper")
	game.open("walk")
	await settle()
	await press(KEY_E)
	await settle()
	await action("orders")
	await action("order_more", 0)
	await action("place_order")
	check(book.voyage.ordering and book.restore.stock[0] == 0, "Wait for the lumber delivery")
	game.tick_voyage(60.0)
	await settle()
	check(book.restore.stock[0] == 1 and not book.lantern, "One measure of lumber and no lantern")


func saved_stage(stage: int) -> void:
	var copy := Ledger.new(slot)
	check(copy.load_game() and copy.pyre.stage == stage, "Resume the fire at stage %d" % stage)
	check(copy.restore.stock[0] == 0 and copy.rites.count("olive_oil") == int(stage == 1),
		"Exactly one measure of wood and one flask for the whole rite")


func kindle(book: Ledger) -> void:
	check(not game.firepit.model.visible and not game.firepit._matches.visible, "Only the desk and letter precede the fire")
	await at_fire(false)
	check(not book.tend_pyre() and book.restore.stock[0] == 1, "Read the instructions before laying lumber")
	await page("firepit", Vector3(0, -.805, 1.25))
	check(game.firepit.model.visible and game.firepit._matches.visible, "The page reveals the hearth")
	await at_fire()
	check(book.pyre.stage == 1 and book.restore.stock[0] == 0, "Lay the lumber")
	check(not book.tend_pyre() and book.rites.count("olive_oil") == 1, "Plain oil cannot light the fire")
	saved_stage(1)
	await at_fire(false)
	await aim(Vector3(-21.3, .87, 9), game.courtyard.SHRINE, "shrine")
	await press(KEY_E)
	await settle()
	await seal("supply:olive_oil:1")
	await press(KEY_ESCAPE)
	await settle()
	await at_fire()
	check(book.pyre.stage == 2, "Light the wood with the Lord's Prayer on the oil")
	check(not book.tend_pyre() and not book.rites.known.has("michael"), "The prayer is unknown")
	check(book.rites.ward_flasks() == 0 and book.rites.ward_fuel == 0.0 and not book.blessed("lord"),
		"The flask leaves the pouch without refuelling a lantern or keeping its blessing")
	saved_stage(2)
	await at_fire(false)


func attributes(book: Ledger) -> Array:
	return [book.reach(), book.power(), book.warden_radius(), book.capacity(), book.bonus()]


func intercession(book: Ledger) -> void:
	for i in 3:
		check(book.claim_key(Plan.KEYS[i]) and book.set_door(Plan.ORDER[i], true), "Reach the Vestry")
	game.doors.reset()
	await page("michael", Vector3(0, -1.09, 1.18))
	check(book.rites.known == ["lord", "michael"], "The Vestry sheet teaches St. Michael's prayer")
	await aim(Vector3(-21.3, .87, 9), game.courtyard.SHRINE, "shrine")
	await press(KEY_E)
	await settle()
	var before := attributes(book)
	var menu = game.hud.shrine_menu
	for i in menu.items.size():
		if menu.items[i].id == "gloves":
			await action("rite_item", i)
			break
	await action("rite_prayer", book.rites.known.find("michael"))
	await action("rite_confirm")
	check(book.rites.marks.get("gloves", []) == ["michael"] and attributes(book) == before,
		"Intercession alone on gloves grants no gathering or trading bonus")
	check(book.pyre.stage == 2, "Consecrate the fire separately")
	await press(KEY_ESCAPE)
	await settle()
	await at_fire()
	check(game.mode == "walk" and book.pyre.active and game.firepit._recitation > 0.,
		"Fague recites the prayer at the hearth")
	check(not book.tend_pyre() and book.pyre.stage == 3, "The consecrated fire is permanent")
	saved_stage(3)


func dispose(book: Ledger, candle: Vector2i, stubs: Vector2i, regular: Vector2i) -> void:
	var cash := book.gold
	var work := book.work_done()
	check(not book.burn_curse(regular) and not book.burn_curse(Vector2i(-1, -1)), "Reject ordinary or missing cargo")
	await at_fire()
	await action("pyre_next")
	await action("pyre_prev")
	await action("pyre_burn")
	check(game.mode == "walk" and book.pyre.burned == [candle] and book.hand.x < 0 and not is_instance_valid(game.carried),
		"Prefer the held candle over a pair of spent tapers in the bag")
	check(book.candle_vacant(candle) and game.white_candles.place(candle), "The vacated socket accepts fresh wax")
	check(not book.burn_curse(candle) and not book.cursed(candle), "Retire the destroyed ID once")
	await at_fire()
	await action("pyre_burn")
	check(game.mode == "walk" and book.pyre.burned == [candle, stubs] and book.cargo == [regular],
		"Burn the spent tapers from the bag and keep ordinary salvage")
	check(book.gold == cash and book.work_done() == work, "Burning pays nothing and grants no extra cleanup points")
	var copy := Ledger.new(slot)
	check(copy.load_game() and copy.pyre.active and copy.pyre.burned == book.pyre.burned and copy.relit == [candle],
		"Restore the permanent fire, destroyed IDs and refilled socket")
	check(copy.gold == cash and copy.cargo == [regular] and copy.rites.marks.get("gloves", []) == ["michael"],
		"Reload preserves earnings, surviving cargo and the separate glove prayer")
	var good: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(slot))
	var bad := good.duplicate(true)
	bad.pyre.stage = 2
	check(not copy._restore(bad), "A plain fire cannot have consumed cursed items")
	bad = good.duplicate(true)
	bad.pyre.burned = [[candle.x, candle.y], [candle.x, candle.y]]
	check(not copy._restore(bad), "Reject duplicate ashes")
	bad = good.duplicate(true)
	bad.pyre.burned = [[candle.x, candle.y], [regular.x, regular.y]]
	check(not copy._restore(bad), "Reject cargo simultaneously recorded as ash")
	bad = good.duplicate(true)
	bad.gold += 1
	check(not copy._restore(bad) and copy.pyre.burned == book.pyre.burned, "Reject a sale receipt for the fire")


func run() -> void:
	slot = "user://firepit-%d.json" % Time.get_ticks_usec()
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	game.book.sleep()
	game._sunlight()
	await settle()
	var book: Ledger = game.book
	await supplies(book)
	await kindle(book)
	var candle := Vector2i(-1, -1)
	var stubs := Vector2i(-1, -1)
	for id: Vector2i in Catalog.decor:
		if Catalog.kind(id) == "Candle" and candle.x < 0:
			candle = id
		elif Catalog.kind(id) == "Stubs":
			stubs = id
	var regular := Vector2i(0, 4)
	check(book.upgrade(1) and book.clean(regular.x, regular.y) == 1, "Place ordinary salvage in the bag")
	check(book.clean(stubs.x, stubs.y) == 1 and book.clean(candle.x, candle.y, true) == 1,
		"Stow the spent tapers and hold one intact candle")
	game.loose.reset()
	game._lift(candle.x, candle.y, false, true)
	check(book.cursed(candle) and book.cursed(stubs) and not book.cursed(regular), "Identify only cursed tapers")
	check(not book.burn_curse(candle) and book.hand == candle, "Keep the candle until the fire is consecrated")
	await intercession(book)
	await dispose(book, candle, stubs, regular)
	game.restart()
	await settle()
	check(book.pyre.stage == 0 and book.pyre.burned.is_empty() and book.relit.is_empty(),
		"Restart leaves an empty ring and restores the tapers")
	check(not game.firepit.model.visible and not game.firepit._matches.visible, "A restart hides the hearth")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | Firepit letter, lumber, oil, Michael, hand and bag, ashes, receipts and restart")
	quit(1 if failures else 0)
