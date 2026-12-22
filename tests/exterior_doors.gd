extends SceneTree
## Walk through both entrance pairs and verify that people, loose objects
## and authorised machines agree on what constitutes an open threshold.
const Scene = preload("res://temple.tscn")
const Levels := preload("res://scripts/levels.gd")
const Ledger := preload("res://scripts/ledger.gd")
var game
var slot := "user://entrances-%d.json" % Time.get_ticks_usec()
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
	for frame in count:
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
	await ticks(48)


func face(p: Vector2, north: bool) -> void:
	game.level = Levels.layer(p)
	game.player.position = Levels.point(p,.03)
	game.player.velocity = Vector3.ZERO
	game.player.rotation.y = 0 if north else PI
	game.eyes.rotation.x = 0
	await ticks(6)


func walk() -> void:
	key(KEY_W, true)
	await ticks(45)
	key(KEY_W, false)
	await ticks(12)


func check_pair(index: int) -> void:
	var doors = game.doors
	var door = doors._doors[index]
	var at: Vector2 = door.center
	var before := at + Vector2.UP * 1.26
	var after := at + Vector2.DOWN * 1.26
	await face(before, true)
	check(not doors.locked(index) and not doors.is_open(index), "Starts closed and unkeyed %d" % index)
	check(game.focus_kind == "door" and game.focus_index == index, "Outside focus %d" % index)
	check(not game.loose._clear(at) and not game._visible_from_here(Levels.point(after,.8)), "Solid closed panels %d" % index)
	await walk()
	check(game.plan().y < at.y - .30, "Physical barrier %d" % index)
	await interact()
	check(game.loose._clear(at) and game._visible_from_here(Levels.point(after,.8)), "Open sightline %d" % index)
	await face(before, true)
	await walk()
	check(game.plan().y > at.y+.64, "Walk inside %d" % index)
	await face(after, false)
	check(game.focus_kind == "door" and game.focus_index == index, "Inside focus %d" % index)
	var id := Vector2i(0,0)
	game.book.poses[id] = Vector3(at.x,at.y,0)
	game.loose.reset()
	await interact()
	check(doors.is_open(index), "Debris blocks closure %d" % index)
	game.book.poses.erase(id)
	game.loose.reset()
	await face(at + Vector2.DOWN*.20, false)
	await interact()
	check(doors.is_open(index), "Player blocks closure %d" % index)
	await face(after, false)
	await interact()
	check(not doors.is_open(index) and not game.loose._clear(at), "Close from inside %d" % index)
	await interact()
	await walk()
	check(game.plan().y < at.y-.64, "Walk outside %d" % index)
	check(door.leaves[0].get_child(0).mesh.get_surface_count() == 4, "Oak, walnut, brass and iron %d" % index)


func check_robot(index: int) -> void:
	var doors = game.doors
	var at: Vector2 = doors._doors[index].center
	var fleet = game.robots
	var unit = fleet._units[0]
	var start := at + Vector2.DOWN*1.05
	var end := at + Vector2.UP*1.05
	fleet._station(0,start,game.area_at(start))
	fleet._prepare_routes(unit)
	unit.route = fleet._nav.get_point_path(game._nearest_cell(start), game._nearest_cell(end))
	var waited := false
	for i in 94:
		doors.tick(.06)
		fleet._move(unit, end, .09, .06)
		if doors.is_open(index) and doors._doors[index].progress < 1.:
			waited = true
			check(unit.p.y > at.y+.35, "Wait for clearance %d" % index)
	check(waited and unit.p.y < at.y-.6 and not doors.is_open(index), "Sweeper passage and closure %d" % index)


func check_warden() -> void:
	# Stage the flight from the nave so it crosses the south doors.
	game.book.station = 0
	game.warden.reset()
	var doors = game.doors
	var door = doors._doors[doors.SOUTH]
	var trip = game.book.voyage
	trip.accept(trip.space())
	game.warden.tick(.02)
	var flights := [false,false]
	for i in 3100:
		game.tick_voyage(.02)
		doors.tick(.02)
		game.warden.tick(.02)
		if absf(game.warden_plan().y - door.center.y) < .33:
			check(door.progress >= 1., "The Warden clears the entrance")
			flights[0 if i < 1500 else 1] = true
	check(flights == [true,true] and door.progress == 0, "Return to the previous state after both flights")


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await ticks(8)
	for index in [game.doors.SOUTH, game.doors.GALLERY]:
		await check_pair(index)
	var save := Ledger.new(slot)
	check(save.load_game() and save.entrances == [true,true] and save.keys_held.count(true) == 0, "Independent save")
	save.entrances[1] = false
	check(save.save_game() and game.book.load_game(), "Reload threshold flags")
	game.doors.reset()
	check(game.doors.is_open(game.doors.SOUTH) and not game.doors.is_open(game.doors.GALLERY), "Independent re-entry")
	game.restart()
	await ticks(6)
	check(game.book.entrances == [false,false] and game.book.opened.count(true) == 0, "Fresh start")
	check_warden()
	game.book.robots = 1
	for index in [game.doors.SOUTH, game.doors.GALLERY]:
		check_robot(index)
	game.book.robots = 0
	check(game.book.entrances == [false,false], "Automatic trips leave manual choices intact")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if failures == 0:
		print("PASS | South and gallery doors, both directions, obstructions, independent saves, Warden and sweepers")
	quit(1 if failures else 0)
