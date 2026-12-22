extends "res://tests/catacombs.gd"
## Check the Warden, reticle, original decor transforms and the save ledger
## together. A dark taper remains salvage even after its socket is relit.

const Catalog := preload("res://scripts/salvage.gd")


func aim(feet: Vector3, point: Vector3) -> void:
	game.player.position = feet
	game.player.velocity = Vector3.ZERO
	await ticks(5)
	var d: Vector3 = point - game.eyes.global_position
	game.player.rotation.y = atan2(-d.x, -d.z)
	game.eyes.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await ticks(3)


func shop(book: Ledger) -> void:
	check(not book.buy_white_candle(), "A taper costs gold")
	check(book.claim_find(0) and book.sell_find(0) == 45, "Fund the visit")
	var legacy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(slot))
	legacy.erase("white_candles")
	legacy.erase("relit")
	var old := Ledger.new(slot)
	check(old._restore(legacy) and old.white_candles == 0 and old.relit.is_empty(), "Open a pre-candle save")
	game.hud._action("buy_white_candle")
	check(book.white_candles == 0 and book.gold == 45, "No remote purchases")
	await aim(game.warden.global_position + Vector3(-1.15, -1.4, .45), game.warden.global_position)
	await press(KEY_E)
	check(game.mode == "tools", "The Warden opens the shop")
	game.hud._action("pouch")
	await process_frame
	await process_frame
	check(game.mode == "pouch", "Reach the supply pouch")
	game.hud._action("buy_white_candle")
	game.hud._action("buy_white_candle")
	check(book.gold == 43 and book.white_candles == 2 and book.total_earned() == 45, "Two one-gold tapers")
	game.open("walk")
	await ticks(4)


func verify_save(id: Vector2i, occupied: Vector2i) -> void:
	var loaded := Ledger.new(slot)
	check(loaded.load_game() and loaded.relit == [id] and loaded.white_candles == 1, "Restock and relight persist")
	check(loaded.poses.has(id) and loaded.total_earned() == 45, "Keep the displaced original and both receipts")
	var good: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(slot))
	var bad := good.duplicate(true)
	bad.relit = [[id.x, id.y], [id.x, id.y]]
	bad.white_candles = 0
	check(not loaded._restore(bad), "Reject a repeated socket even with matching gold")
	bad = good.duplicate(true)
	bad.relit = [[occupied.x, occupied.y]]
	check(not loaded._restore(bad), "Reject restoration over an untouched taper")
	bad = good.duplicate(true)
	bad.white_candles = 2
	check(not loaded._restore(bad), "Reject a free candle")
	check(loaded.white_candles == 1 and loaded.relit == [id], "Rejected saves leave the ledger intact")
	var full := good.duplicate(true)
	full.white_candles = 40
	full.gold = 4
	check(loaded._restore(full) and not loaded.buy_white_candle(), "The cap counts both lit and unlit tapers")
	full.white_candles = 41
	full.gold = 3
	check(not loaded._restore(full), "Reject more purchases than sockets")


func run() -> void:
	slot = "user://white-candles-%d.json" % Time.get_ticks_usec()
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	game.book.sleep()
	game._sunlight()
	await ticks(6)
	var book: Ledger = game.book
	var lights = game.white_candles
	var ids: Array[Vector2i] = []
	var stubs := Vector2i(-1, -1)
	for id: Vector2i in Catalog.decor:
		if Catalog.kind(id) == "Stubs":
			stubs = id
		if Catalog.kind(id) == "Candle":
			ids.append(id)
			var original: MeshInstance3D = game.loose.piece(id.x, id.y)
			check(lights.spots.has(id) and lights.spots[id].is_equal_approx(original.global_transform),
				"Keep the authored position of %s" % id)
	check(ids.size() == 41 and lights.spots.size() == ids.size() and not lights.spots.has(stubs),
		"Only intact decor tapers get a socket")
	await shop(book)
	var first := ids[0]
	var at: Vector3 = lights.spots[first].origin
	var feet := at + Vector3(0, .03, 1.45)
	var target := at + Vector3.UP * .121
	await aim(feet, target)
	check(lights.focus().x < 0 and not lights.place(first), "Leave an intact taper alone")
	var floor_point: Vector2 = game.grid.get_point_position(game._nearest_cell(Vector2(2, 4)))
	check(book.clean(first.x, first.y) == 1 and book.throw_hand(first, Vector3(floor_point.x, floor_point.y, 0)),
		"Move the dark taper")
	game.loose.reset()
	await aim(at + Vector3(0, .03, 3.5), target)
	check(lights.focus().x < 0, "Require a nearby socket")
	await aim(feet, target)
	check(game.focus_kind == "taper" and game.candle_id == first, "Target the first empty socket")
	await press(KEY_E)
	check(book.relit == [first] and book.white_candles == 1, "E places one candle")
	check(lights.models[first].visible and lights.models[first].global_position.is_equal_approx(at),
		"Light the original socket, separate from the loose prop")
	check(lights.focus().x < 0 and not lights.place(first), "Prevent a second placement")
	verify_save(first, ids[1])
	check(book.clean(stubs.x, stubs.y) == 1 and not book.place_white_candle(stubs), "Spent stubs cannot be relit")
	check(not lights.place(Vector2i(-1, -1)) and book.white_candles == 1, "Invalid IDs cost nothing")
	check(book.sell() > 0 and book.buy_white_candle() and book.accept_covenant(),"Visit the higher candle stands")
	game.papers.refresh()
	for index in [25,33]:
		var raised := ids[index]
		var spot: Vector3 = lights.spots[raised].origin
		check(book.clean(raised.x,raised.y) == 1 and book.sell() > 0,"Remove taper %d" % index)
		game.loose.reset()
		await aim(Vector3(spot.x,.04,spot.z+1.84),spot+Vector3.UP*.121)
		check(game.focus_kind == "taper" and game.candle_id == raised,"Reach elevated wick %d at %s" % [index,spot])
		await press(KEY_E)
		check(book.relit.has(raised) and lights.models[raised].visible,"Relight elevated wick %d" % index)
	check(book.white_candles == 0 and book.relit.size() == 3 and book.load_game(),"Reload ritual circle, altar and font")
	game.restart()
	await ticks(5)
	check(book.white_candles == 0 and book.relit.is_empty() and not lights.models[first].visible,
		"Restart restores the old black tapers")
	check(book.clean(first.x, first.y) == 1 and not lights.place(first), "An empty pouch cannot light a socket")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | White candle shop, placement, decor, receipts, limits and restart")
	quit(1 if failures else 0)
