extends SceneTree
## Verify the first find, hand-carry limit, shop and distinct receipts. Use
## the actual scene and a unique save slot so the normal campaign stays intact.

const Temple = preload("res://scripts/temple.gd")
const Scene = preload("res://temple.tscn")
var game: Temple
var errors := 0


func _initialize() -> void:
	run.call_deferred()


func check(value: bool, message: String) -> void:
	if not value:
		push_error(message)
		errors += 1


func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = key
	game._input(event)
	await physics_frame
	await physics_frame
	await process_frame


func look(point: Vector3) -> void:
	var vec := point - game.eyes.global_position
	game.player.rotation.y = atan2(-vec.x,-vec.z)
	game.eyes.rotation.x = atan2(vec.y,Vector2(vec.x,vec.z).length())


func meet_warden() -> bool:
	var w := game.warden_plan()
	for i in range(12):
		var cell := game._nearest_cell(w + Vector2.UP.rotated(TAU*i/12)*1.25)
		var p := Vector2(cell) * game.STEP
		game.player.position = Vector3(p.x, .01, -p.y)
		look(game.warden.global_position)
		if game._in_range():
			return true
	return false


func stay_out_of_range() -> void:
	var w := game.warden_plan()
	game.player.position = Vector3(0, .01, 31 if w.y > -10 else -8)
	check(not game._in_range(), "Expected a distant Warden")


func mouse(button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	game._input(event)


func left_click() -> void:
	# Let the new aim register before the button goes down.
	await physics_frame
	await physics_frame
	mouse(MOUSE_BUTTON_LEFT, true)
	mouse(MOUSE_BUTTON_LEFT, false)
	await physics_frame
	await physics_frame


func test_broom() -> void:
	var point: Vector3 = game.loose.spot(1, 0)
	game.player.position = Vector3(point.x, .01, point.z + 2.85)
	look(point)
	check(game.broom_equipped and game._pick() == 1 and game.target_slot == 0, "Extended broom reach")
	mouse(MOUSE_BUTTON_RIGHT, true)
	mouse(MOUSE_BUTTON_WHEEL_UP, true)
	check(not game.broom_equipped and game.sweep() == 0, "Stowed broom swept an item")
	check(game._pick() != 1 or game.target_slot != 0, "Hand reached beyond 2.5 m")
	mouse(MOUSE_BUTTON_WHEEL_DOWN, true)
	await physics_frame
	check(game.broom_equipped and game.book.scrap == 0, "Equipping leaked a held action")
	mouse(MOUSE_BUTTON_RIGHT, true)
	await press(KEY_ESCAPE)
	mouse(MOUSE_BUTTON_RIGHT, false)
	await press(KEY_ESCAPE)
	check(game.book.scrap == 0 and game.mode == "walk", "Pause leaked a click")
	mouse(MOUSE_BUTTON_RIGHT, true)
	mouse(MOUSE_BUTTON_RIGHT, false)
	await physics_frame
	await physics_frame
	check(game.book.masks[1] == 1 and game.book.scrap == 1
			and not game.loose.piece(1,0).visible, "Right-click gather")


func face_find() -> void:
	var p := game.find_points[0]
	game.player.position = Vector3(p.x, .02, p.z + 1.15)
	look(p)
	await physics_frame
	await physics_frame
	check(game.focus_kind == "find" and game.focus_index == 0, "Focus the painting")


func face_piece(id: Vector2i) -> bool:
	var point := game.loose.spot(id.x, id.y)
	for i in range(16):
		var pos := Vector2(point.x, -point.z) + Vector2.UP.rotated(TAU * i / 16) * 1.1
		var cell := Vector2(game._nearest_cell(pos)) * game.STEP
		game.player.position = Vector3(cell.x, .01, -cell.y)
		look(point)
		var hits := game._candidates(false, false)
		if not hits.is_empty() and hits[0] == id:
			return true
	return false


func load_scene(slot: String) -> void:
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
	game = Scene.instantiate() as Temple
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	for frame in range(12):
		await physics_frame


func recover_painting(id: Vector2i) -> void:
	var book := game.book
	var held := book.price()
	var left := book.total_left()
	var earned := book.gold
	var value := int(book.finds[0]["gold"])
	var loaded := book.voyage.load_count
	await face_find()
	check(not book.exposed(0) and book.left[0] > 0 and not book.discovered(0),
			"The painting is targetable while debris remains")
	await press(KEY_E)
	check(game.pickup == 0 and book.found_count() == 1 and not game.find_models[0].visible,
			"E recovers the painting with a full hand")
	check(book.hand == id and book.price() == held and book.total_left() == left and book.work_done() == 1,
			"Taking the painting preserves the held piece, its value and all remaining debris")
	await press(KEY_E)
	check(book.found_count() == 1 and not book.claim_find(0), "The painting can only be claimed once")
	stay_out_of_range()
	game.hud._action("finds")
	check(game.selected == 0 and game.pickup == -1, "Show latest discovery")
	game.trade(false)
	game.trade(false)
	game.trade(true)
	check(book.gold == earned + value and book.sold[0] and book.sale_total() == value, "Journal receipt or duplicate sale")
	check(book.voyage.load_count == loaded + 1, "One journal sale occupies exactly one hold slot")
	check(book.hand == id and book.price() == held, "Journal preserves the carried item")
	game.hud._action("finds")
	check(game.mode == "walk", "Closing the journal returns to play")
	await load_scene(game.save_path)
	book = game.book
	check(book.discovered(0) and book.sold[0] and not book.exposed(0) and not game.find_models[0].visible
			and book.voyage.load_count == loaded + 1 and book.gold == earned + value and book.sell_find(0) == 0,
			"The sold painting stays gone on reload while its pile remains")
	check(book.hand == id and book.price() == held and book.total_left() == left,
			"Reload preserves the hand and the unfinished cleanup")


func run() -> void:
	await load_scene("user://journal-%d.json" % Time.get_ticks_usec())
	var book := game.book
	check(game.hud.game == game, "HUD binding")
	await press(KEY_ESCAPE)
	game.hud._action("finds")
	check(game.mode == "finds" and not book.discovered(0), "Locked journal")
	await press(KEY_END)
	check(game.selected == 24, "Last journal entry")
	await press(KEY_UP)
	check(game.selected == 19, "Journal grid")
	game.trade(false)
	check(book.gold == 0, "Locked sale")
	await press(KEY_ESCAPE)
	check(game.mode == "pause", "Journal return")
	game.hud._action("map")
	check(game.mode == "map", "Map")
	await press(KEY_ESCAPE)
	check(game.mode == "pause", "Map return")
	await press(KEY_ESCAPE)
	check(book.capacity() == 1 and book.found_count() == 0, "Empty hands at spawn")
	await face_find()
	check(not book.exposed(0) and not book.discovered(0) and book.total_left() == book.total_pieces(),
			"Aiming alone leaves the painting and debris in place")
	var units := book.units(0)
	var receipts := 0
	var value := int(book.finds[0]["gold"])
	for piece in range(units):
		var id := Vector2i(0, piece)
		var quote := book.value(id)
		check(face_piece(id), "Cannot target %s at %s" % [book.title(id), game.loose.spot(0, piece)])
		await left_click()
		check(book.masks[0] == (1 << (piece+1))-1 and book.hand == id and quote > 0 and book.price() == quote,
				"Individual piece and price for %s" % book.title(id))
		if piece == 0:
			check(face_piece(Vector2i(0, 1)), "Aim at another piece with a full hand")
			check(game.collect(0) == 0, "Hand capacity exceeded")
			stay_out_of_range()
			await left_click()
			check(book.gold == 0 and book.price() == quote, "Remote sale accepted")
			await recover_painting(id)
			book = game.book
		if piece == units - 1:
			check(book.exposed(0) and book.discovered(0) and not game.find_models[0].visible
					and game.pickup == -1 and not game.marker.visible and not game.toast.contains(book.finds[0]["name"]),
					"Clearing the pile leaves the recovered painting hidden without another hint")
		check(meet_warden(), "Could not approach the Warden")
		await left_click()
		receipts += quote
		check(book.price() == 0 and book.gold == receipts + value and book.voyage.load_count == piece + 2,
				"Hand-carried receipt %d after the journal sale" % piece)
	var gross := receipts + value
	await press(KEY_E)
	check(game.mode == "tools", "Warden opens shop")
	game.hud._action("buy", 0)
	check(book.levels[0] == 0 and book.gold == gross and gross >= book.cost(0), "Premature broom purchase")
	var spent := book.cost(1)
	game.hud._action("buy", 1)
	check(book.capacity() == 5 and book.gold == gross - spent and book.locked(0), "Five-slot bag")
	spent += book.cost(1)
	game.hud._action("buy", 1)
	check(book.capacity() == 10 and book.gold == gross - spent and not book.locked(0), "Ten-slot bag")
	spent += book.cost(0)
	game.hud._action("buy", 0)
	check(book.levels[0] == 1 and book.gold == gross - spent and book.reach() > 2.5, "First broom")
	check(not book.locked(2) and book.locked(3) and book.total_earned() == gross, "Sorting and Warden prerequisites")
	await press(KEY_ESCAPE)
	await press(KEY_N)
	check(game.mode == "notes", "Field notes")
	await press(KEY_ESCAPE)
	check(game.mode == "walk", "Resume walk")
	await test_broom()
	var save_file := game.save_path
	var reload_book := Temple.Ledger.new(save_file)
	check(reload_book.load_game() and reload_book.sold[0] and reload_book.levels == book.levels
			and reload_book.masks == book.masks and reload_book.gold == book.gold and reload_book.scrap == 1
			and reload_book.voyage.load_count == book.voyage.load_count, "Reload early progress and hold load")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_file))
	if errors == 0:
		print("PASS | journal, %d individual pickups, remote rejection, Warden receipts, manual recovery, equipment changes, input cancellation, stroke and save" % units)
	quit(0 if errors == 0 else 1)
