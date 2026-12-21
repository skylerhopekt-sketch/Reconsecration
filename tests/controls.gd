extends SceneTree
## Drive the real menu through viewport input. A graphical run with
## -- --screens DIR can additionally capture the controls and equipment.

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
	# A disposable profile lets the buttons exercise all three main items.
	game.book.gold = 400
	game.buy(1)
	game.buy(1)
	game.buy(0)
	game.book.bell = true
	check(game.book.buy_lantern(), "Lantern setup")
	game._sync_gear()
	await key(KEY_TAB)
	check(game.mode == "kit", "Tab opens equipment")
	await capture("Reconsecration-Equipment.png")
	for index in [2, 0, 1]:
		await click("equip", index)
		check(game.mode == "walk" and game.book.equipped == index, "Select main item %d" % index)
		check(game.lamp.visible and game.book.lantern_lit, "Lantern retained")
		await key(KEY_TAB)
	await click("lantern")
	check(game.mode == "walk" and game.broom_equipped and not game.lamp.visible, "Independent belt slot")
	check(game.held_button == MOUSE_BUTTON_NONE and game.pressed_button == MOUSE_BUTTON_NONE
			and game.book.total_left() == 1632 and game.wait == 0, "Menu clicks stay in menus")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not errors:
		print("PASS | Esc tabs, keyboard and click navigation, main slot and independent lantern")
	quit(1 if errors else 0)
