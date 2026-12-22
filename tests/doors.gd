extends SceneTree
## From each side of the eight gallery thresholds, test the same interaction
## that the player uses. Movement and visibility use the actual physics scene.

const Scene = preload("res://temple.tscn")
const Plan = preload("res://scripts/storage_plan.gd")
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


func load_scene() -> void:
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await ticks(10)


func check_locked_warden() -> void:
	game.book.levels[3] = 2
	check(not game.warden.dispatch(2) and game.book.station == 11, "No Warden bypass into the locked Council Room")
	game.book.levels[3] = 0
	var center: Vector2 = game.doors._doors[2].center
	game.warden.position = Vector3(center.x + .5, 1.43, -center.y)
	await ticks(46)
	check(game.doors.locked(2) and not game.doors.is_open(2), "Warden cannot open a locked door")
	game.warden.reset()


func check_pair(i: int) -> void:
	var door = game.doors._doors[i]
	var axis := Vector2.DOWN if door.across_x else Vector2.RIGHT
	var center: Vector2 = door.center
	var before := center - axis * 1.25
	var after := center + axis * 1.25
	await face(before, axis)
	check(game.focus_kind == "door" and game.focus_index == i, "Front of doorway %d" % i)
	check(game.doors.locked(i) and not game.doors.is_open(i), "Starts locked %d" % i)
	check(not game.loose._clear(center), "Debris stopped at threshold %d" % i)
	var remaining: int = game.book.total_left()
	var point := Vector3(after.x, .1, -after.y)
	await interact()
	check(not game.doors.is_open(i) and not game.book.opened[i], "Locked E rejected %d" % i)
	check(not game._visible_from_here(point), "Door occludes item %d" % i)
	if i == 0:
		key(KEY_W, true)
		await ticks(48)
		key(KEY_W, false)
		await ticks(10)
		check(game.plan().y < center.y - .29, "Player stopped by closed panels")
		await face(before, axis)
	for bin in range(Plan.BINS):
		if Plan.key_in(bin) == i:
			check(game.book.claim_key(bin), "Claim matching key %d" % i)
			break
	check(not game.doors.locked(i) and not game.doors.is_open(i), "Key alone leaves panels closed %d" % i)
	await interact()
	check(game.doors.is_open(i) and game.book.opened[i] and game.loose._clear(center), "Single press opens %d" % i)
	check(game._visible_from_here(point), "Sightline through opening %d" % i)
	await interact()
	check(not game.doors.is_open(i) and not game.loose._clear(center), "Closed to debris %d" % i)
	await face(after, -axis)
	check(game.focus_kind == "door" and game.focus_index == i, "Rear of doorway %d" % i)
	await interact()
	check(game.doors.is_open(i) and game.book.keys_held[i], "Reopened from inside with retained key %d" % i)
	check(game.book.total_left() == remaining and game.book.price() == 0, "E leaves loose pieces untouched %d" % i)
	if i == 0:
		key(KEY_W, true)
		await ticks(48)
		key(KEY_W, false)
		await ticks(10)
		check(game.plan().y < center.y - .5, "Player crossed reopened threshold")


func check_reload() -> void:
	# Leave the last door shut, with an object lying on an open threshold.
	await interact()
	var center: Vector2 = game.doors._doors[0].center
	var rest: Array = game.loose._rest.duplicate()
	var id := Vector2i(0, 0)
	game.book.poses[id] = Vector3(center.x, center.y, 0)
	check(game.book.save_game(), "Save doorway positions")
	await load_scene()
	for i in range(8):
		check(not game.doors.locked(i) and game.doors.is_open(i) == (i != 7), "Open state restored %d" % i)
	check(game.loose._rest == rest, "Initial placements independent of saved door states")
	var piece: Vector3 = game.loose.piece(id.x, id.y).position
	check(Vector2(piece.x, -piece.z).is_equal_approx(center), "Saved debris remains in open threshold")
	game.book.poses.erase(id)
	game.loose.reset()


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
	# The Warden now approaches the Archive through the courtyard doors.
	for frame in range(1000):
		if not game.warden.moving:
			break
		await physics_frame
	check(not game.warden.moving and game.doors.is_open(0), "Warden can pass on assignment")
	await face(center - Vector2.DOWN * 1.25, Vector2.DOWN)
	await interact()
	game.restart()
	for i in range(8):
		check(game.doors.locked(i) and not game.doors.is_open(i), "Restart relocks door %d" % i)
	check(not game.loose._clear(center), "Restart restores debris barrier")


func run() -> void:
	await load_scene()
	check(game.doors._doors.size() == 10, "Eight gallery doors and two public entrances")
	await check_locked_warden()
	for i in Plan.ORDER:
		await check_pair(i)
	await check_reload()
	await check_obstructions()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | 8 key locks | E, sightlines, player and debris barriers, Warden passage, reload and restart")
	quit(1 if failures else 0)
