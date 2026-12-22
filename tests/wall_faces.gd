extends SceneTree
## Exercise washable faces on the real imported and generated geometry.
const Scene := preload("res://temple.tscn")
const Levels := preload("res://scripts/levels.gd")
var game
var errors := 0
var save := "user://wall-faces-%d.json" % Time.get_ticks_usec()


func _initialize() -> void:
	Engine.physics_ticks_per_second = 480
	Engine.time_scale = 8.
	Engine.max_physics_steps_per_frame = 32
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		errors += 1


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func aim(index: int) -> void:
	var at: Vector3 = game.washing.approach(index)
	game.level = Levels.layer(Levels.plan(at))
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	await ticks(5)
	var d: Vector3 = game.washing.point(index) - game.eyes.global_position
	game.player.rotation.y = atan2(-d.x, -d.z)
	game.eyes.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await ticks(3)


func scrub(index: int) -> void:
	await aim(index)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	await ticks(96)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)
	await ticks(2)
	check(game.book.restore.washed[index], "Real scrub on face %d" % index)
	check(game.washing.wall_focus() == -1, "Already washed face %d" % index)


# Count exposed triangles in a wall plane using the actual finish name.
func triangles(mark: int, material: String, axis: int, plane: float) -> int:
	var mesh: ArrayMesh = game.washing._walls._nodes[mark].mesh
	var i := mesh.surface_find_by_name(material)
	if i < 0:
		return 0
	var arrays := mesh.surface_get_arrays(i)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count := 0
	for j in range(0, ids.size(), 3):
		if absf(v[ids[j]][axis] - plane) < .001 and absf(v[ids[j+1]][axis] - plane) < .001 and absf(v[ids[j+2]][axis] - plane) < .001:
			count += 1
	return count


func check_ground() -> void:
	await scrub(26)
	check(triangles(26,"plaster clean",0,-9.5) > 0, "Archive east face has clean plaster")
	check(triangles(26,"plaster",0,-18.5) > 0, "Archive west remains dirty")
	check(triangles(26,"plaster",2,-28.45) > 0, "Archive north remains dirty")
	check(triangles(24,"plaster",2,-19.45) > 0, "Archive south remains dirty")
	for i in [40,41,42]:
		check(game.washing._marks[i].visible, "Other archive stain %d" % i)
	await scrub(42)
	check(triangles(24,"plaster clean",2,-19.45) > 0, "Wash the archive side of the partition")
	check(triangles(24,"plaster",2,-19.25) > 0, "Passage side stays dirty")
	check(triangles(24,"plaster",2,-15.75) > 0, "Other passage wall stays dirty")
	await scrub(34)
	check(triangles(-1,"limestone clean",2,-29.92) > 0, "Wash the nave north wall")
	check(triangles(-1,"limestone",2,-.001) > 0, "Nave south remains dirty")
	check(triangles(-1,"limestone",0,-7.955) > 0, "Nave west remains dirty")


func check_shelves() -> void:
	# A headless MultiMesh discards transforms. Inspect the real generator
	# just before batching and check every board against the end caps.
	var scriptorium := preload("res://scripts/upper.gd").new()
	scriptorium._grid = game.grid
	scriptorium._architecture = game.get_node("Architecture")
	scriptorium._scriptorium()
	var boards := 0
	for kind in ["walnut", "oak"]:
		for t: Transform3D in scriptorium._batches[kind]:
			if t.basis.z.length() < .5:
				continue
			var half := t.basis.z.length() * .5
			var near := -t.origin.z - half
			var far := -t.origin.z + half
			check(near > 17.08 and far < 21.42, "Board ends hidden by the uprights")
			boards += 1
	check(boards == 72, "Two four-bay cases with eight shelves and a back per bay")
	scriptorium.free()


func check_upper() -> void:
	game.suds = 3
	await scrub(63)
	var seen := {}
	for wall in game.upper._walls:
		seen[wall.mark] = true
		if wall.stain:
			check(wall.draw.visible, "Exterior streaks survive a partition scrub")
		else:
			var desired: Material = wall.clean if wall.mark == 63 else wall.dirty
			check(wall.draw.material_override == desired, "Separate upper finish %d" % wall.mark)
	check(seen.size() == 10, "Two upper rooms and both sides of the organ screen")
	# Walk straight north along the western aisle under the arch.
	game.player.position = Vector3(-24, 5.63, -10)
	game.player.velocity = Vector3.ZERO
	game.player.rotation.y = 0
	game.eyes.rotation.x = 0
	await ticks(5)
	var event := InputEventKey.new()
	event.keycode = KEY_W
	event.physical_keycode = KEY_W
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await ticks(96)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await ticks(4)
	check(game.player.position.z < -14.5 and game.player.is_on_floor(), "Unbroken choir to scriptorium aisle")


func run() -> void:
	game = Scene.instantiate()
	game.save_path = save
	root.add_child(game)
	game.book.keys_held.fill(true)
	game.book.opened.fill(true)
	game.doors.reset()
	game.open("walk")
	game.book.restore.kit = true
	game.equip(game.book.WASH)
	game.suds = 3
	game.hud.hide()
	var count := 0
	for i in game.washing.EXTRA_START:
		if game.washing.MARKS[i][2] == Vector3.UP:
			continue
		await aim(i)
		var start := Vector2(0,2) if game.level == 0 else Vector2(70,1)
		var goal := Levels.plan(game.washing.approach(i))
		check(not game.grid.get_point_path(game.cell(start),game.cell(goal)).is_empty(), "Reach wall %d" % i)
		check(game.washing.wall_focus() == i and game.focus_index == i and game.focus_kind == "wash", "Target wall %d" % i)
		count += 1
	check(count == 50, "All individual faces have survey targets")
	await check_ground()
	await check_upper()
	check_shelves()
	game.queue_free()
	await process_frame
	if FileAccess.file_exists(save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save))
	print("Wall faces | ",count," targets | ",errors," errors")
	quit(1 if errors else 0)
