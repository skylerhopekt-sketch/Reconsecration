extends SceneTree
## Exercise the full rite through the live ledger, including a pre-shrine save.
const Ledger := preload("res://scripts/ledger.gd")
const Rites := preload("res://scripts/consecration.gd")
var path := "user://rites-%d.json" % Time.get_ticks_usec()
var failures := 0


func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1


func snapshot() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _initialize() -> void:
	var book := Ledger.new(path)
	check(book.station == 11 and book.rites.known == ["lord"], "First day and first prayer")
	check(book.save_game(), "Create fixture")
	var old := snapshot()
	old.erase("rites")
	old.station = 0
	check(book._restore(old) and book.station == 11 and book.rites.known == ["lord"], "Migrate an original v8 save")
	check(not book.toggle_ward() and not book.press_oil(), "No lantern and no olives")
	check(not book.pick_olive(0), "A cursed tree bears no olives")
	book.pyre.trees[0] = 3
	book.pyre.inherited[0] = true
	check(not book.pick_olive(-1) and not book.pick_olive(6), "Bounds on the tree")
	check(book.pick_olive(0) and not book.pick_olive(0), "Pick a single fruit")
	check(book.sleep() == 100.0 and book.hours.clock() == "07:00" and book.sleep() == 0.0, "Sleep until dawn")
	check(book.load_game() and book.rites.olive_time[0] == 860.0, "Sleep advances the olive by the time slept")
	for i in range(1, 6):
		check(book.pick_olive(i), "Pick the other olives")
	check(book.consecrate("supply:olive:6", ["lord"]) and book.reach() == 3.0, "Mark an individual olive")
	check(book.press_oil() and book.rites.count("olive") == 3 and book.blessed("lord"), "Press plain fruit first")
	check(book.press_oil() and not book.press_oil() and not book.blessed("lord"), "Consumed fruit loses its effect")
	check(book.rites.count("olive_oil") == 2 and book.rites.ward_flasks() == 0, "Fresh oil awaits consecration")
	book.tick_hours(859.0)
	check(book.load_game() and not book.pick_olive(0), "A picked olive takes a full day to return")
	book.tick_hours(1.0)
	check(book.pick_olive(0) and not book.pick_olive(1), "Individual 24-hour timers")
	check(book.work_done() == 0 and book.cargo.is_empty(), "Provisions leave salvage and progress intact")

	check(book.collect_supply("rock_salt", "salt-a") and not book.collect_supply("rock_salt", "salt-a"), "Collect a deposit once")
	check(book.collect_supply("sidr", "lote-a") and not book.collect_supply("sidr", "salt-a"), "Independent supply sites")
	check(not book.buy_supply("olive_oil") and not book.buy_supply("olive"), "Purchases require gold and a shop listing")
	check(book.claim_find(0) and book.sell_find(0) > 0, "Fund purchases")
	var earned := book.total_earned()
	check(book.buy_supply("olive_oil") and book.buy_supply("rock_salt") and book.buy_supply("sidr"), "Purchase ritual supplies")
	check(book.buy_lantern() and not book.toggle_ward() and book.lantern_lit, "Plain oil cannot ward a flame")
	check(book.load_game() and book.total_earned() == earned and book.rites.spent() == 15, "Supplies have exact purchase receipts")
	check(book.rites.count("rock_salt") == 2 and book.rites.count("sidr") == 2 and book.rites.count("olive_oil") == 3, "Combined stocks survive reload")
	check(not book.consecrate("lantern", []) and not book.consecrate("broom", ["lord"]), "Require prayers and an owned item")
	check(not book.consecrate("lantern", ["light"]) and not book.learn_prayer("unknown"), "Only catalogued, learned prayers")
	for id in ["light", "peace", "labor"]:
		check(book.learn_prayer(id) and not book.learn_prayer(id), "Discover %s once" % id)
	check(book.consecrate("lantern", ["light", "lord"]) and not book.consecrate("lantern", ["lord", "light"]), "Prayers form a set")
	check(not book.consecrate("lantern", ["lord", "lord"]) and book.blessed("light"), "Failed rite preserves the prior mark")
	check(book.consecrate("supply:rock_salt:2", ["peace", "labor"]) and book.power() == 2 and book.warden_radius() == 3.25, "Material effects")
	check(book.consecrate("supply:olive_oil:1", ["lord"]) and book.reach() == 3.0, "Repeated blessings do not multiply")
	book.tick_hours(20.0)
	check(book.hours.oil == 585.0 and book.rites.ward_flasks() == 1, "Prayer for Light saves ordinary oil")
	check(book.toggle_ward() and book.ward_lit and not book.lantern_lit, "Only one flame can burn")
	check(book.rites.count("olive_oil") == 2 and book.rites.ward_flasks() == 0, "Use only the consecrated flask")
	book.tick_hours(32.0)
	check(book.load_game() and book.ward_lit and book.rites.ward_fuel == Rites.WARD_TIME - 32.0, "Lit ward reloads")
	check(book.toggle_lantern() and not book.ward_lit, "Douse the ward")
	book.tick_hours(20.0)
	check(book.toggle_ward() and book.rites.ward_fuel == Rites.WARD_TIME - 32.0, "Reuse a partial flask")
	check(book.tick_hours(Rites.WARD_TIME - 32.0) and not book.ward_lit and not book.toggle_ward(), "Ward expires")
	check(book.hours.oil == 585.0 and book.load_game(), "Ward burns independently of the ordinary flame")
	check(book.consecrate("supply:olive_oil:2", ["peace"]) and book.toggle_ward(), "Light a second ward")
	book.hours.time = 22.0
	check(book.sleep() == 360.0 and book.load_game() and not book.ward_lit and book.rites.ward_fuel == Rites.WARD_TIME, "Bedtime preserves fuel")
	var tampered := snapshot()
	tampered.rites.bought.olive_oil += 1
	check(not book._restore(tampered) and book.total_earned() == earned, "Reject missing purchase receipts atomically")
	tampered = snapshot()
	tampered.rites.marks.lantern = ["unknown"]
	check(not book._restore(tampered) and book.blessed("light"), "Reject unknown prayers atomically")
	tampered = snapshot()
	tampered.rites.ward_lit = true
	tampered.lantern_lit = true
	check(not book._restore(tampered), "Reject simultaneous flames")

	book.reset()
	check(book.rites.known == ["lord"] and book.rites.marks.is_empty() and book.rites.count("olive") == 0, "Reset the journal and pouch")
	check(book.clean(0, 0) == 1 and book.consecrate("cargo:0:0", ["lord"]), "Consecrate a piece of salvage")
	check(book.throw_hand(Vector2i.ZERO, Vector3.ZERO) and not book.blessed("lord"), "Set the marked object down")
	check(book.load_game() and book.clean(0, 0) == 1 and book.blessed("lord"), "Recover the same blessing after reload")
	check(book.sell() > 0 and book.rites.marks.is_empty(), "Retire a sold object's mark")
	check(book.claim_find(0) and book.consecrate("find:portrait", ["lord"]) and book.blessed("lord"), "Consecrate a special find")
	check(book.sell_find(0) > 0 and not book.blessed("lord") and book.load_game(), "Its journal receipt stays after sale")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if failures == 0:
		print("PASS | Prayer discovery, rites, harvest, sleep, supplies, protected flame and v8 saves")
	quit(1 if failures else 0)
