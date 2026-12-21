extends SceneTree
## Drive the real menu through viewport input. A graphical run with
## -- --screens DIR can additionally capture the menus and searchable furniture.

const Scene := preload("res://temple.tscn")
var game
var slot := "user://controls-%d.json" % Time.get_ticks_usec()
var errors := 0
var folder := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--screens":
		folder = args[1]
	run.call_deferred()


func check(value: bool, detail: String) -> void:
	if not value:
		push_error(detail)
		errors += 1


func key(code: Key) -> void:
	var input := InputEventKey.new()
	input.keycode = code
	for down in [true, false]:
		input.pressed = down
		root.push_input(input, true)
	await process_frame
	await process_frame


func click(action: String, index: int = -1) -> void:
	var box := Rect2()
	for entry in game.hud.hits:
		if entry.action == action and (index < 0 or entry.index == index):
			box = entry.box
			break
	if not box.has_area():
		check(false, "Missing " + action)
		return
	var event := InputEventMouseButton.new()
	event.position = box.get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	for down in [true, false]:
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	await process_frame


func capture(file: String) -> void:
	if folder.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.get_width() < 1000:
		check(false, "Viewport capture unavailable")
		return
	check(image.save_png(folder.path_join(file)) == OK, "Capture " + file)


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await process_frame
	await process_frame
	await key(KEY_ESCAPE)
	check(game.mode == "pause", "Esc opens controls")
	await capture("Reconsecration-Controls.png")
	await click("map")
	check(game.mode == "map" and not game.muted, "Map tab")
	await capture("Reconsecration-Map.png")
	await key(KEY_M)
	check(game.mode == "pause", "Map returns to pause")
	await click("notes")
	check(game.mode == "notes", "Notes tab")
	await key(KEY_N)
	check(game.mode == "pause", "Notes returns to pause")
	await click("guide")
	check(game.mode == "walk" and game.guide_warden, "Compass tab")
	await key(KEY_X)
	check(not game.guide_warden, "Compass toggle")
	game.open("tools")
	await process_frame
	await process_frame
	await capture("Reconsecration-Shop.png")
	await key(KEY_ESCAPE)
	# Exercise a real drawer from the viewport, with the default one-piece hand.
	var bin: int = game.Plan.KEYS[0]
	var at: Vector2 = game.storage.approach(bin)
	game.player.position = Vector3(at.x, .03, -at.y)
	await physics_frame
	await physics_frame
	var delta: Vector3 = game.storage.point(bin) - game.eyes.global_position
	game.player.rotation.y = atan2(-delta.x, -delta.z)
	game.eyes.rotation.x = atan2(delta.y, Vector2(delta.x, delta.z).length())
	await key(KEY_E)
	await physics_frame
	await process_frame
	if game.mode == "storage" and game.active_bin == bin:
		if not folder.is_empty():
			for frame in 26:
				await process_frame
		await capture("Reconsecration-Storage.png")
		var piece: Vector2i = game.book.bins[bin][0]
		await click("take_stored", 0)
		check(game.book.hand == piece, "Take one item from the drawer")
		await click("take_key")
		check(game.bin_key() == -1 and game.book.hand == piece, "Key and cargo have separate places")
		await click("deposit", 0)
		check(game.book.stored(piece) == bin and game.book.cargo.is_empty(), "Store the held item")
		await key(KEY_ESCAPE)
		check(game.mode == "walk" and game.active_bin == -1, "Esc closes a drawer")
	else:
		check(false, "Aimed E opens the first key drawer")
	# A disposable profile lets the buttons exercise all four main items.
	game.book.gold = 400
	game.buy(1)
	game.buy(1)
	game.buy(0)
	check(game.book.buy_roll(), "Roll setup")
	game.book.bell = true
	var wanted := ["Candle","Spectacles","PocketBook","Bedroll","Nest","LedgerBook","IronStrap"]
	for id: Vector2i in game.book.Catalog.decor:
		if wanted.has(game.book.kind(id)):
			wanted.erase(game.book.kind(id))
			check(game.book.clean(id.x,id.y) == 1, "Staging inventory item")
	check(wanted.is_empty(), "Representative inventory")
	game.loose.reset()
	var before: int = game.book.total_left()
	check(game.book.buy_lantern(), "Lantern setup")
	game._sync_gear()
	await key(KEY_TAB)
	check(game.mode == "kit", "Tab opens equipment")
	await capture("Reconsecration-Inventory.png")
	await click("documents")
	check(game.mode == "documents" and game.hud.reader.records.is_empty(), "Empty journal from inventory")
	await capture("Reconsecration-Journal.png")
	await key(KEY_ESCAPE)
	check(game.mode == "kit", "Return from journal to inventory")
	for index in [2, 3, 0, 1]:
		await click("equip", index)
		check(game.mode == "walk" and game.book.equipped == index, "Select main item %d" % index)
		check(game.lamp.visible and game.book.lantern_lit, "Lantern retained")
		await key(KEY_TAB)
	await click("lantern")
	check(game.mode == "walk" and game.broom_equipped and not game.lamp.visible, "Independent belt slot")
	check(game.held_button == MOUSE_BUTTON_NONE and game.pressed_button == MOUSE_BUTTON_NONE
			and game.book.total_left() == before and game.wait == 0, "Menu clicks stay in menus")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not errors:
		print("PASS | Esc tabs, keyboard and click navigation, main slot and independent lantern")
	quit(1 if errors else 0)
