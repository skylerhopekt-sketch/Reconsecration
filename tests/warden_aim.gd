extends SceneTree
## Exercise aim and pickup through viewport events at the same trading post.
const Scene := preload("res://temple.tscn")
const DEBRIS := Vector2i(1, 0)
var game
var slot := "user://warden-aim-%d.json" % Time.get_ticks_usec()
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1


func settle() -> void:
	for frame in 3:
		await physics_frame


func press(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	for down in [true, false]:
		key.pressed = down
		root.push_input(key, true)
	await settle()


func aim(point: Vector3) -> void:
	var d: Vector3 = point - game.eyes.global_position
	game.player.rotation.y = atan2(-d.x, -d.z)
	game.eyes.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await settle()


func miss(point: Vector3, detail: String) -> void:
	var price: int = game.book.price()
	var gold: int = game.book.gold
	await aim(point)
	check(game.focus_kind != "warden" and not game.prompt().begins_with("Warden"), detail + " prompt")
	await press(KEY_E)
	check(game.mode == "walk" and game.book.price() == price and game.book.gold == gold, detail + " interaction")
	if game.mode != "walk":
		game.open("walk")


func check_obstruction(center: Vector3) -> void:
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 2.0, .1)
	collider.shape = box
	wall.add_child(collider)
	game.add_child(wall)
	wall.global_position = center.lerp(game.eyes.global_position, .5)
	await miss(center, "Warden behind a wall")
	wall.queue_free()
	await settle()


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	check(game.mode == "front", "Loaded title screen")
	game.open("walk")
	var center: Vector3 = game.warden.global_position
	# Put one real scrap directly beneath the hovering Warden. Looking down
	# keeps the same horizontal bearing and changes only the camera pitch.
	game.player.position = Vector3(center.x, .03, center.z + 1.75)
	game.book.poses[DEBRIS] = Vector3(center.x, -center.z, 0)
	game.loose.reset()
	await settle()
	var floor_item: Vector3 = game.loose.spot(DEBRIS.x, DEBRIS.y)
	check(game.plan().distance_to(game.warden_plan()) < game.book.warden_radius()
			and game._visible_from_here(center), "In range with clear view of Warden")
	check(Vector2(floor_item.x-center.x, floor_item.z-center.z).length() < .1, "Scrap below Warden")

	await miss(center + Vector3.RIGHT * 1.6, "Beside the shoulder")
	await miss(center + Vector3.UP * 1.8, "Above the helm")
	await miss(game.eyes.global_position + Vector3.BACK, "Back turned")
	await miss(floor_item, "Facing scrap with free hand")
	check(Vector2i(game.target, game.target_slot) == DEBRIS and game.prompt().contains(game.book.title(DEBRIS)),
			"Debris keeps its reticle and price prompt")
	for page in [KEY_ESCAPE, KEY_TAB]:
		await press(page)
		var menu := "pause" if page == KEY_ESCAPE else "kit"
		check(game.mode == menu, "Open " + menu + " while looking down")
		game.open("tools")
		check(game.mode == menu, "A menu shortcut cannot bypass aim from " + menu)
		game.open("walk")
		await settle()

	var quote: int = game.book.value(DEBRIS)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	for down in [true, false]:
		click.pressed = down
		root.push_input(click, true)
	await settle()
	check(game.mode == "walk" and game.book.hand == DEBRIS and game.book.price() == quote,
			"Left click picks up the exact piece while inside trading radius")
	await miss(floor_item, "Carrying scrap while looking down")
	await miss(game.eyes.global_position + Vector3.BACK, "Carrying scrap with back turned")
	await check_obstruction(center)
	await aim(center)
	check(game.focus_kind == "warden" and game.book.hand == DEBRIS, "Direct aim offers handover")
	await press(KEY_E)
	check(game.mode == "walk" and game.book.cargo.is_empty() and game.book.gold == quote, "Aimed E sells once")
	await press(KEY_E)
	check(game.mode == "tools", "Aimed E with empty hand opens upgrades")
	await press(KEY_ESCAPE)
	check(game.mode == "walk", "Escape resumes play")

	# The range upgrade extends reach while keeping a precise target.
	game.player.position = Vector3(center.x, .03, center.z - 5.2)
	await miss(center, "Outside base range")
	game.book.levels[3] = game.book.tools[3].cost.size()
	await aim(center)
	check(game.focus_kind == "warden", "Direct aim works at extended range")
	await miss(center + Vector3.RIGHT * 1.4, "A narrow miss at extended range")
	game.book.levels[3] = 0
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | Warden targeting, nearby scrap pickup, E sale, shop, menu shortcuts and upgraded range")
	quit(1 if failures else 0)
