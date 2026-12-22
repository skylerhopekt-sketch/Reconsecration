extends SceneTree
## Visit both ends of the underground route using actual E and movement input.
const Scene := preload("res://temple.tscn")
const Ledger := preload("res://scripts/ledger.gd")
var slot := "user://catacombs-%d.json" % Time.get_ticks_usec()
var game
var failures := 0


func _initialize() -> void:
	Engine.physics_ticks_per_second = 480
	Engine.time_scale = 8.
	Engine.max_physics_steps_per_frame = 32
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail + " at " + str(game.player.position))
		failures += 1


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func ticks(frames: int) -> void:
	for frame in frames:
		await physics_frame


func press(code: Key, frames := 3) -> void:
	key(code, true)
	key(code, false)
	await ticks(frames)


# Navigation tests fund a real flask. El Naddaha's route exercises the
# workbench, both oil blessings and the G key separately.
static func light_ward(world) -> bool:
	var book: Ledger = world.book
	if not book.lantern and not book.buy_lantern():
		return false
	if book.rites.ward_fuel <= 0.0 and book.rites.ward_flasks() == 0:
		if not book.buy_supply("olive_oil"):
			return false
		if not book.consecrate("supply:olive_oil:%d" % book.rites.count("olive_oil"), ["lord"]):
			return false
	if not book.ward_lit:
		world.toggle_ward()
	return book.ward_lit and book.rites.ward_fuel > 0.0


func walk(x: float, z: float) -> void:
	var goal := Vector2(x,z)
	var pos: Vector2 = Vector2(game.player.position.x,game.player.position.z)
	var look := pos.direction_to(goal)
	game.player.rotation.y = atan2(-look.x,-look.y)
	game.eyes.rotation.x = -.15
	key(KEY_W, true)
	for n in 550:
		await physics_frame
		pos = Vector2(game.player.position.x,game.player.position.z)
		if (goal-pos).dot(look) < .19:
			break
	key(KEY_W, false)
	await ticks(10)
	pos = Vector2(game.player.position.x,game.player.position.z)
	check(pos.distance_to(goal) < .36 and game.player.is_on_floor(), "Reach %s on foot" % goal)


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	game.book.sleep()
	var crypt = game.catacombs
	game.player.position = Vector3(-8.5,.03,35.45)
	game.player.rotation.y = 0
	await ticks(10)
	check(crypt.focus() < 0, "Require aim at the grille")
	game.player.rotation.y = PI
	await ticks(3)
	check(game.focus_kind == "catacombs" and crypt.focus() == 0 and game.prompt() == "Locked", "West gate conceals the key")
	await press(KEY_E, 54)
	check(not crypt.inside() and not crypt.unlocked(), "No passage without the key")
	var index := -1
	for i in game.book.finds.size():
		if game.book.finds[i].id == "key":
			index = i
			break
	var key_point: Vector3 = game.find_points[index]
	game.player.position = Vector3(key_point.x,.02,key_point.z + 1.15)
	game.player.rotation.y = 0.
	var toward: Vector3 = key_point - game.eyes.global_position
	game.eyes.rotation.x = atan2(toward.y,absf(toward.z))
	await ticks(8)
	check(game.focus_kind == "find" and game.focus_index == index, "Target the key through untouched litter")
	await press(KEY_E)
	check(crypt.unlocked(), "Key opens the route immediately")
	check(game.book.sell_find(index) > 0 and crypt.unlocked(), "Selling the key retains access")
	var restored := Ledger.new(slot)
	check(restored.load_game() and restored.sold[index] and restored.discovered(index), "Save keeps discovery after sale")
	check(light_ward(game), "The sale funds a lantern and one consecrated flask")
	game.player.position = Vector3(-8.5,.03,35.45)
	game.player.rotation.y = PI
	game.eyes.rotation.x = 0.
	await ticks(8)
	await press(KEY_E, 55)
	check(crypt.inside() and not game.moon.visible and game.level == 0, "Underground lighting and level")
	if crypt.inside():
		check(not game.lazarus.visible and not crypt._hall._sockets.is_visible_in_tree()
			and game.lazarus.focus() == "", "No vigil, sockets or prompts before the Council Room report")
		check(not crypt._hall._cup.is_visible_in_tree() and not crypt._hall._drain.is_visible_in_tree()
			and not crypt._hall._winch.is_visible_in_tree(), "Cistern fittings hidden on the first descent")
		await walk(-8.5,47.2)
		check(absf(game.player.position.y + 13) < .03, "Descend west stairs")
		await press(KEY_M)
		check(game.mode == "map", "Underground map")
		var fuel: float = game.book.rites.ward_fuel
		await ticks(15)
		check(game.book.ward_lit and game.book.rites.ward_fuel == fuel, "Reading the map preserves ward fuel")
		await process_frame
		await press(KEY_ESCAPE)
		# Complete a circuit of the two galleries before entering the chapel.
		await walk(-8.5,60.65)
		await walk(8.5,60.65)
		await walk(8.5,47.2)
		await walk(0.,47.2)
		await walk(0.,50.65)
		game.player.rotation.y = PI
		game.eyes.rotation.x = -.41
		await ticks(3)
		check(crypt.focus() == crypt.VALVE and game.prompt().contains("Light"), "Aim at the gas wheel")
		await press(KEY_E)
		check(game.prompt().contains("Extinguish"), "Open the gas valve")
		await walk(0.,47.2)
		await walk(8.5,47.2)
		await walk(8.5,37.4)
		check(absf(game.player.position.y + 10) < .03 and crypt.focus() == 1, "Ascend east stairs")
		await press(KEY_E,55)
		check(not crypt.inside() and game.player.position.distance_to(Vector3(8.5,0,35.45)) < .05, "Exit east gate")
		check(game.eyes.environment == game.sky_world and game.moon.visible, "Restore the exterior sky")
		game.player.rotation.y = PI
		await ticks(2)
		await press(KEY_E,55)
		check(crypt.inside() and game.book.ward_lit and game.book.rites.burned == 1, "Return with the same ward")
	game.restart()
	await ticks(6)
	check(not crypt.inside() and not crypt.unlocked() and game.moon.visible, "New game closes both gates")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | mausoleum aim, key sale and save, stairs, gallery circuit, chapel valve, return and reset")
	quit(1 if failures else 0)
