extends SceneTree
## Walk the cistern chain using ordinary purchases, harvests and shrine marks.
const Ledger := preload("res://scripts/ledger.gd")
var path := "user://binding-%d.json" % Time.get_ticks_usec()
var failures := 0


func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1


func snapshot() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _initialize() -> void:
	var book := Ledger.new(path)
	check(book.save_game(), "Save a first morning")
	var legacy := snapshot()
	legacy.rites.erase("nile")
	check(book._restore(legacy) and not book.nile.cotton and not book.nile.released, "Migrate a pre-cistern v8 game")
	book.pyre.trees[1] = 3
	book.pyre.inherited[1] = true
	check(book.pick_lemon(0) and book.sell() == Ledger.LEMON_PRICE, "One renewable lemon funds all three purchases")
	check(book.pick_lemon(1) and book.sell() == Ledger.LEMON_PRICE and book.buy_lantern(), "A second lemon funds the lantern")
	check(not book.buy_cotton() and not book.fill_bowl(), "Both branches require their own page")
	check(not book.learn_prayer("oil_blessing") and not book.learn_prayer("water_blessing"), "A fresh book lacks both recipes")
	check(book.accept_covenant() and not book.buy_cotton(), "The pact leaves a page to pick up")
	check(book.archive.discover("nile_cotton") and not book.informed("buy") and not book.buy_cotton(),
			"An unread dossier leaves the cotton locked")
	book.read_page("nile_cotton")
	check(book.buy_cotton(), "Buy a pair of cotton balls")
	check(book.informed("drain") and book.informed("pour") and book.informed("haul"), "The dossier describes the cistern procedure")
	check(not book.informed("anoint") and not book.fill_bowl() and not book.informed("funeral"), "The recipes and Ruqyah are separate discoveries")
	check(not book.buy_cotton() and not book.toggle_ears(), "One pair only, plain cotton gives no protection")
	check(book.load_game() and book.rites.spent() == book.nile.COTTON_PRICE, "Reload the cotton receipt")
	book.pyre.trees[0] = 3
	book.pyre.inherited[0] = true
	for i in 6:
		check(book.pick_olive(i), "Gather olives for two flasks")
	check(book.press_oil() and book.press_oil(), "Press the two flasks")
	check(book.consecrate("supply:olive_oil:1", ["lord"]) and not book.anoint_cotton(), "Lamp oil alone cannot teach the recipe")
	check(book.archive.discover("nile_oil") and not book.learn_prayer("oil_blessing") and not book.anoint_cotton(),
			"An unread oil recipe leaves the flask untouched")
	book.read_page("nile_oil")
	check(book.rites.ward_flasks() == 1 and book.rites.known.has("oil_blessing") and book.anoint_cotton(),
			"Anoint with the marked flask")
	check(book.rites.count("olive_oil") == 1 and book.rites.ward_flasks() == 0 and not book.anoint_cotton(), "Spend oil once")
	check(book.toggle_ears() and book.load_game() and book.nile.ears, "Reload equipped ear protection")
	var preview := snapshot()
	preview.rites.known.erase("oil_blessing")
	preview.rites.nile.erase("recipes")
	preview.archive.collected.erase("nile_oil")
	preview.archive.read.erase("nile_oil")
	check(book._restore(preview) and book.nile.ears and book.informed("anoint"), "Migrate cotton anointed before the oil recipe existed")

	check(book.rites.known.has("oil_blessing") and not book.rites.known.has("water_blessing"), "Only the filed oil page grants a prayer")
	check(book.archive.discover("nile_water") and not book.learn_prayer("water_blessing") and not book.fill_bowl(),
			"An unread water recipe leaves the bowl empty")
	book.read_page("nile_water")
	check(book.rites.known.has("water_blessing") and book.fill_bowl() and not book.fill_bowl(), "Fill one bowl")
	check(book.buy_supply("sidr") and book.consecrate("water", ["lord"]), "Bless the font water")
	check(book.consecrate("supply:sidr:1", ["lord"]) and not book.mix_bowl(), "The bowl needs rock salt")
	check(book.buy_supply("rock_salt") and not book.mix_bowl(), "Plain rock salt cannot complete the recipe")
	check(book.rites.marks.has("water") and book.rites.marked("sidr") == 1 and book.rites.count("rock_salt") == 1, "Leave all ingredients intact")
	check(book.collect_supply("rock_salt", "salt-a") and book.collect_supply("sidr", "sidr-a"), "Keep one spare of each")
	check(book.consecrate("supply:rock_salt:1", ["lord"]) and book.mix_bowl() and not book.mix_bowl(), "Mix exactly once with blessed salt")
	check(book.load_game() and book.nile.mixed and not book.blessed("lord"), "All three marks leave with their ingredients")
	check(book.rites.known.has("water_blessing") and book.rites.known.count("oil_blessing") == 1, "Restore outstanding recipe prayers exactly once")
	check(book.rites.count("rock_salt") == 1 and book.rites.count("sidr") == 1, "Leave plain ingredients intact")
	check(not book.consecrate("water", ["lord"]) and not book.fill_bowl(), "One vessel changes identity")
	check(not book.pour_bowl() and book.load_game(), "The whole mixture needs a fresh mark")
	check(book.consecrate("bowl", ["lord"]) and not book.drain_cistern(), "The basin must first be purified")
	check(book.consecrate("supply:olive_oil:1", ["lord"]) and book.toggle_ward(),
			"The remaining flask lights the ward")
	check(book.rites.ward_fuel == 240.0 and book.rites.count("olive_oil") == 0 and book.nile.anointed,
			"One four-minute flask and a separate flask for the cotton")
	check(book.toggle_ears() and not book.pour_bowl(), "Cover both ears before pouring")
	check(book.toggle_ears() and book.pour_bowl() and not book.pour_bowl(), "Pour once")
	check(book.load_game() and book.nile.purified and not book.rites.marks.has("bowl"), "Basin and spent bowl persist")
	check(not book.haul_bag() and book.drain_cistern() and not book.drain_cistern(), "Drain once before hauling")
	check(book.haul_bag() and not book.haul_bag(), "Raise a single bag")
	book.tick_hours(32.0)
	check(book.load_game() and book.nile.hauling and not book.toggle_ears(), "Keep protection while hauling across saves")
	check(book.ward_lit and book.rites.ward_fuel == 208.0, "Save the remaining burn time with the body in hand")
	check(book.drop_bag() and not book.place_bag() and book.haul_bag(), "Return the bag to the accessible basin")
	check(book.place_bag() and book.nile.hauled and not book.drop_bag(), "Lay the bag on the bier")
	check(not book.learn_prayer("ruqyah") and not book.funeral_rites() and book.load_game() and book.nile.hauled, "The body waits until the Ruqyah prayers are found")
	check(book.archive.discover("nile_funeral") and not book.learn_prayer("ruqyah") and not book.funeral_rites(),
			"The unread Ruqyah cannot release El Naddaha")
	book.read_page("nile_funeral")
	check(book.rites.known.has("ruqyah") and book.funeral_rites(), "Ruqyah releases El Naddaha")
	check(book.load_game() and book.nile.released and not book.funeral_rites(), "Release persists and cannot repeat")
	check(not book.knots_untied() and book.work_done() == 0, "Cistern progress is independent of cleanup")
	check(book.total_earned() == 2 * Ledger.LEMON_PRICE and book.rites.spent() == 9 and book.rites.burned == 1,
			"Exact receipts after anointing and lighting one ward")

	var damaged := snapshot()
	damaged.rites.nile.stage = 1.5
	check(not book._restore(damaged) and book.nile.released, "Reject malformed progression atomically")
	for page: String in book.nile.PAGES.values():
		damaged = snapshot()
		damaged.archive.collected.erase(page)
		damaged.archive.read.erase(page)
		check(not book.nile.valid_history(damaged.archive), "Each of the four entries is needed for release · " + page)
		check(not book._restore(damaged) and book.nile.released, "Reject missing journal history atomically")
	damaged = snapshot()
	damaged.rites.nile.anointed = false
	check(not book._restore(damaged), "Reject an impossible ear slot")
	damaged = snapshot()
	damaged.rites.marks.bowl = ["lord"]
	check(not book._restore(damaged), "Reject a stale bowl blessing")
	damaged = snapshot()
	damaged.rites.pressed = 0
	check(not book._restore(damaged), "Require a flask receipt for anointing")
	book.reset()
	check(not book.nile.ears and not book.nile.released and not book.informed("cotton"), "Reset all binding progress")
	book.pyre.trees[1] = 3
	book.pyre.inherited[1] = true
	check(book.pick_lemon(0) and book.sell() == Ledger.LEMON_PRICE and book.buy_lantern() and book.gold == 0, "Exhaust gold")
	check(book.accept_covenant() and book.archive.discover("nile_cotton"), "Find the dossier on a fresh visit")
	book.read_page("nile_cotton")
	check(not book.buy_cotton(), "The Warden still requires payment")
	check(book.archive.discover("nile_funeral") and book.archive.discover("nile_oil") and book.save_game() and book.load_game(),
			"Find Ruqyah before the recipes")
	check(not book.informed("funeral") and not book.rites.known.has("ruqyah") and not book.rites.known.has("oil_blessing"),
			"Restart keeps filed, unread pages locked")
	book.read_page("nile_funeral")
	book.read_page("nile_oil")
	check(book.informed("funeral") and book.rites.known.has("ruqyah") and not book.funeral_rites() and not book.fill_bowl(), "A prayer alone cannot bypass the cistern")
	check(book.pick_lemon(1) and book.sell() == Ledger.LEMON_PRICE and book.buy_cotton(), "Recover from zero on orchard income")
	book.pyre.trees[0] = 3
	book.pyre.inherited[0] = true
	for i in 6:
		check(book.pick_olive(i), "Strip the tree")
	for i in 2:
		check(book.press_oil() and not book.anoint_cotton(), "Plain oil cannot anoint")
		check(book.consecrate("supply:olive_oil:1", ["lord"]) and book.toggle_ward(), "Burn the available oil")
		book.tick_hours(book.rites.WARD_TIME)
	check(book.load_game() and not book.anoint_cotton() and not book.pick_olive(0), "No free oil from a spent ward")
	book.tick_hours(book.hours.CYCLE - 2.0 * book.rites.WARD_TIME)
	for i in 3:
		check(book.pick_olive(i), "Regrow the lost flask")
	check(book.press_oil() and book.consecrate("supply:olive_oil:1", ["lord"]) and book.anoint_cotton(), "Resume after regrowth")
	check(book.load_game() and book.nile.anointed and book.rites.count("olive_oil") == 0, "Ward and cotton receipts coexist")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if failures == 0:
		print("PASS | Four journal entries, recipes, anointing, cistern, recovery, Ruqyah and v8 saves")
	quit(1 if failures else 0)
