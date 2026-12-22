extends SceneTree
## Exercise the playtest economy through the same ledger used in the scene.
const Scene := preload("res://temple.tscn")
const Ledger := preload("res://scripts/ledger.gd")
var path := "user://playtest-%d.json" % Time.get_ticks_usec()
var errors := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		push_error(label)


func _initialize() -> void:
	run.call_deferred()


func loose_id(book: Ledger, type: String, after := Vector2i(-1,-1)) -> Vector2i:
	for i in book.left.size():
		for s in book.units(i):
			var id := Vector2i(i,s)
			if id != after and book._loose(id) and book.kind(id) == type:
				return id
	return Vector2i(-1,-1)


func run() -> void:
	var game = Scene.instantiate()
	game.save_path = path
	root.add_child(game)
	await process_frame
	var book: Ledger = game.book
	var wax := 0
	for id in Ledger.Catalog.decor:
		if book.kind(id) not in ["Candle","Stubs"]:
			continue
		var mesh: ArrayMesh = game.loose.piece(id.x,id.y).mesh
		for s in mesh.get_surface_count():
			if mesh.surface_get_name(s) == ("ash" if book.kind(id) == "Stubs" else "wax"):
				wax += 1
				check(mesh.surface_get_material(s).albedo_color.v < .19, "Black wax")
	check(wax == 42,"All 41 tapers and the spent set use black wax")
	var trash := loose_id(book,"TrashBag")
	game.loose.highlight(trash.x,trash.y)
	check(game.loose.piece(trash.x,trash.y).material_overlay is ShaderMaterial,"Softer bag rim")
	game.loose.highlight(-1)
	check(game.loose.piece(trash.x,trash.y).material_overlay == null,"Clear highlight")
	for i in 7:
		check(book.claim_find(i) and book.sell_find(i) > 0, "Fund supplies")
	check(not book.buy_oil() and book.buy_lantern(), "Buy a filled lantern")
	var earned := book.total_earned()
	check(book.hours.oil == 600 and book.lantern_lit and book.toggle_lantern(), "First flask")
	var start := book.hours.time
	book.tick_hours(960.0)
	check(is_equal_approx(book.hours.time,start) and book.hours.oil == 600, "Unlit for a day")
	var dark: float = game.moon.light_energy
	book.tick_hours(300.0)
	game._sunlight()
	check(game.moon.light_energy > dark and book.hours.clock() == "12:00", "Bright noon")
	check(book.toggle_lantern() and book.tick_hours(600.0) and not book.lantern_lit, "Flame dies")
	check(not book.toggle_lantern() and book.buy_oil() and book.buy_oil() and not book.buy_oil(), "Two flask limit")
	check(book.total_earned() == earned and book.toggle_lantern(), "Oil receipts")
	book.tick_hours(19.25)
	check(book.load_game() and book.hours.oil == 1180.75 and book.lantern_lit, "Lit and fractional reserve persist")
	check(book.upgrade(1) and book.buy_roll() and book.unlock_bench(), "Unlock bags and bench")
	var bottle := loose_id(book, "Bottle")
	var gear := loose_id(book, "Gear")
	var paper := loose_id(book, "Newspaper")
	var other := loose_id(book, "Bottle", bottle)
	var ids: Array[Vector2i] = [bottle, gear, paper, other]
	var worth := book.value(paper)
	var gold := book.gold
	var work := book.work_done()
	check(book.wrap(ids, Vector3.ZERO) and book.clean(bottle.x,bottle.y)==1, "Mixed sack")
	check(book.salvage_label(bottle) == "2 Glass · 1 Metal", "Sack has a material label")
	check(book.reclaim(2) and book.load_game(), "Sort the head and a follower")
	check(book.restore.stock == [0,0,2,0] and book.cargo == [gear] and book.kind(gear) == "Sack", "New head")
	check(book.reclaim(3) and book.load_game() and book.cargo == [paper] and book.sack_heads.is_empty(), "Loose survivor")
	check(book.work_done() == work + 4 and book.gold == gold, "No duplicate points or sale")
	check(book.sell() == worth and book.load_game() and book.gold == gold + worth, "Exact sale after reclamation")
	check(book.craft(0) and book.repair(0) and book.load_game(), "Fit the recycled window")
	var bad: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	bad.restore.receipts["Bottle"] = 1
	bad.restore.receipts["Glass"] = 1
	check(not book._restore(bad), "Reject substituted receipts")
	check(book.restore.fixed[0] and book.gold == gold + worth, "Failed load leaves state intact")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not errors:
		print("PASS | Day and night, oil receipts, all black candles, bag rim, mixed sack, glass, gears, sale and reload")
	quit(1 if errors else 0)
