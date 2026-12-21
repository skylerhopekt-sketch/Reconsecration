extends SceneTree
## From each side of the eight gallery thresholds, test the same interaction
## that the player uses. Movement and visibility use the actual physics scene.

const Scene = preload("res://temple.tscn")
var game
var slot := "user://doors-%d.json" % Time.get_ticks_usec()
var failures := 0


func _initialize() -> void:
	Engine.physics_ticks_per_second = 360
	Engine.time_scale = 6.0
	Engine.max_physics_steps_per_frame = 32
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func ticks(count: int) -> void:
	for frame in range(count):
		await physics_frame


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func interact() -> void:
	key(KEY_E, true)
	key(KEY_E, false)
	await ticks(46)


func face(p: Vector2, direction: Vector2) -> void:
	game.player.position = Vector3(p.x, .03, -p.y)
	game.player.velocity = Vector3.ZERO
	game.player.rotation.y = atan2(-direction.x, direction.y)
	game.eyes.rotation.x = 0.0
	await ticks(6)


func check_pair(i: int) -> void:
	var door = game.doors._doors[i]
	var axis := Vector2.DOWN if door.across_x else Vector2.RIGHT
	var center: Vector2 = door.center
	var before := center - axis * 1.25
	var after := center + axis * 1.25
	await face(before, axis)
	check(game.focus_kind == "door" and game.focus_index == i, "Front of doorway %d" % i)
	check(game.doors.is_open(i) and game.loose._clear(center), "Starts open %d" % i)
	# Several pieces in the unmodified campaign straddle the east thresholds.
	# Interacting with the door leaves those pieces and the hand unchanged.
	var trapped: Array[Vector2i] = []
	for piece in game.loose.motion.nearby(center, 1.65):
		var d: Vector2 = door.offsets(piece.p)
		if d.x < 1.3 and d.y < .33:
			trapped.append(piece.id)
	if not trapped.is_empty():
		var stock: int = game.book.total_left()
		await interact()
		check(game.doors.is_open(i) and stock == game.book.total_left(), "Obstructed threshold %d" % i)
		for id in trapped:
			game.book.clean(id.x, id.y)
			game.book.sell()
		game.loose.reset()
	var remaining: int = game.book.total_left()
	var point := Vector3(after.x, .1, -after.y)
	check(game._visible_from_here(point), "Sightline through opening %d" % i)
	await interact()
	check(not game.doors.is_open(i) and not game.loose._clear(center), "Closed to debris %d" % i)
	check(not game._visible_from_here(point), "Door occludes item %d" % i)
	if i == 0:
		key(KEY_W, true)
		await ticks(48)
		key(KEY_W, false)
		await ticks(10)
		check(game.plan().y < center.y - .29, "Player stopped by closed panels")
	await face(after, -axis)
	check(game.focus_kind == "door" and game.focus_index == i, "Rear of doorway %d" % i)
	await interact()
	check(game.doors.is_open(i) and game.loose._clear(center), "Opened from inside %d" % i)
	check(game.book.total_left() == remaining and game.book.price() == 0, "E leaves loose pieces untouched %d" % i)
	if i == 0:
		key(KEY_W, true)
		await ticks(48)
		key(KEY_W, false)
		await ticks(10)
		check(game.plan().y < center.y - .5, "Player crossed reopened threshold")


func check_obstructions() -> void:
	var center: Vector2 = game.doors._doors[0].center
	await face(center - Vector2.DOWN * .17, Vector2.DOWN)
	await interact()
	check(game.doors.is_open(0), "Player in the threshold prevents closure")
	await face(center - Vector2.DOWN * 1.25, Vector2.DOWN)
	game.book.poses[Vector2i(0, 0)] = Vector3(center.x, center.y, 0)
	game.loose.reset()
	await interact()
	check(game.doors.is_open(0), "Debris in the threshold prevents closure")
	game.book.poses.clear()
	game.loose.reset()
	await interact()
	check(not game.doors.is_open(0), "Clear threshold closes")
	game.book.levels[3] = 2
	check(game.warden.dispatch(3), "Route to Archive while closed")
	for frame in range(500):
		if not game.warden.moving:
			break
		await physics_frame
	check(not game.warden.moving and game.doors.is_open(0), "Warden can pass on assignment")
	await face(center - Vector2.DOWN * 1.25, Vector2.DOWN)
	await interact()
	game.restart()
	check(game.doors.is_open(0) and game.loose._clear(center), "Restart restores passage")


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await ticks(10)
	check(game.doors._doors.size() == 8, "All eight doorways present")
	for i in range(8):
		await check_pair(i)
	await check_obstructions()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | 8 paired doors | E, sightlines, player and debris barriers, thresholds, Warden route, restart")
	quit(1 if failures else 0)
