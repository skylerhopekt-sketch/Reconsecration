extends SceneTree
## Exercise the same key transitions as a player, with a 60 Hz simulation step.
const Scene := preload("res://temple.tscn")
var game
var slot := "user://jump-%d.json" % Time.get_ticks_usec()
var failures := 0


func _initialize() -> void:
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 32
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1


func key(code: Key, down: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap(code: Key) -> void:
	key(code, true)
	key(code, false)


func ticks(count: int) -> void:
	for frame in count:
		await physics_frame


func menus() -> void:
	var floor_y: float = game.player.position.y
	for code: Key in [KEY_ESCAPE, KEY_TAB, KEY_M, KEY_N]:
		tap(code)
		await ticks(2)
		var menu: String = game.mode
		check(menu != "walk", "Entered a menu with %s" % OS.get_keycode_string(code))
		tap(KEY_SPACE)
		await ticks(2)
		check(game.mode == menu and game.player.position.y == floor_y, "Space stays in " + menu)
		tap(KEY_ESCAPE)
		await ticks(4)
		check(game.mode == "walk" and game.player.is_on_floor(), "Menu Space cannot trigger on resume from " + menu)
	# Press and pause within a single tick. A pending jump must expire.
	tap(KEY_SPACE)
	tap(KEY_ESCAPE)
	await ticks(2)
	check(game.mode == "pause", "Esc immediately pauses before the jump")
	tap(KEY_ESCAPE)
	await ticks(4)
	check(game.player.is_on_floor(), "No pending jump after pause")


func jump(moving: bool) -> float:
	var origin: Vector3 = game.player.position
	var highest := origin.y
	check(game.player.is_on_floor(), "Jump begins on the office deck")
	var forward: Vector3 = -game.player.basis.z
	if moving:
		key(KEY_W, true)
	# A quick tap must survive to the next physics tick. Holding the key
	# through landing must never grant another jump.
	key(KEY_SPACE, true)
	if not moving:
		key(KEY_SPACE, false)
	await ticks(2)
	check(not game.player.is_on_floor() and game.player.velocity.y > 0, "Space gives upward velocity")
	var previous_y: float = game.player.velocity.y
	var descended := false
	var extra_impulse := false
	var advance := 0.0
	for frame in 100:
		if frame == 4:
			if moving:
				key(KEY_SPACE, true, true)
			else:
				tap(KEY_SPACE)
		await physics_frame
		if game.player.is_on_floor():
			break
		highest = maxf(highest, game.player.position.y)
		if game.player.velocity.y > previous_y + .01:
			extra_impulse = true
		previous_y = game.player.velocity.y
		if previous_y < 0 and not descended:
			descended = true
			advance = forward.dot(game.player.position - origin)
			if not moving:
				tap(KEY_SPACE)
	key(KEY_W, false)
	check(descended and highest > origin.y + .15, "Reached an apex and descended")
	check(not extra_impulse, "No second jump on the rise or fall")
	check(game.player.is_on_floor() and absf(game.player.position.y - origin.y) < .02, "Returned to the floor")
	check(advance > .15 if moving else absf(advance) < .01, "Horizontal travel during the jump")
	if moving:
		key(KEY_SPACE, true, true)
	await ticks(12)
	check(game.player.is_on_floor(), "A held key or echo cannot relaunch on landing")
	key(KEY_SPACE, false)
	return highest - origin.y


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	check(game.mode == "front", "Loaded title screen")
	tap(KEY_SPACE)
	game.open("walk")
	await ticks(14)
	check(game.player.is_on_floor(), "Space on the title screen leaves the player grounded")
	await menus()
	var first := await jump(false)
	var second := await jump(true)
	check(absf(first-second) < .03, "Standing and moving use the same jump height")
	# Travel back to the regular post. Space and E while facing away must
	# never open upgrades, even with the Warden just behind the player.
	game.player.position = game.warden.position + Vector3(-1.15, 0, .45)
	game.player.position.y = .03
	game.player.rotation.y = PI * .5
	await ticks(10)
	check(game.plan().distance_to(game.warden_plan()) < game.book.warden_radius(), "Inside trading range")
	tap(KEY_SPACE)
	await ticks(4)
	check(not game.player.is_on_floor() and game.focus_kind != "warden", "Jumping beside the Warden")
	tap(KEY_E)
	await ticks(4)
	check(game.mode == "walk" and game.book.gold == 0, "Off-target E in midair")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | Space jump %.2f m | landing, movement, no double jump, held key, menus and off-target E" % first)
	quit(1 if failures else 0)
