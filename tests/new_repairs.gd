extends SceneTree
## Exercise the geometry that comes from Blender, including the damage
## hidden inside the same mesh batches as walls and window frames.
const Scene := preload("res://temple.tscn")
const Plan := preload("res://scripts/repair_plan.gd")
const Levels := preload("res://scripts/levels.gd")
const BATTENS := {20: 5, 22: 3, 24: 2, 25: 1, 26: 1, 27: 1, 28: 2, 29: 2}
var game
var failures := 0


func _initialize() -> void:
	Engine.physics_ticks_per_second = 180
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func faces(mesh: ArrayMesh) -> int:
	var count := 0
	for s in mesh.get_surface_count():
		var indices := mesh.surface_get_array_index_len(s)
		count += indices if indices > 0 else mesh.surface_get_array_len(s)
	return floori(count / 3.0)


func inspect_meshes() -> void:
	var repairs = game.repairs
	var pieces = repairs._pieces
	var architecture := game.get_node("Architecture") as Node
	var source := preload("res://assets/temple.glb").instantiate()
	# The repair extractor receives the full two-bay room. Compare all
	# retained and removed faces to that geometry, including its new window.
	var belfry: MeshInstance3D = source.get_node("East Bell Chamber masonry")
	var single := faces(belfry.mesh)
	preload("res://scripts/bell_extension.gd")._masonry(belfry)
	check(faces(belfry.mesh) > single and faces(belfry.mesh) < 2*single, "Add a bay without doubling the end walls")
	for group: String in pieces.GROUPS:
		var original := faces(source.get_node(group).mesh)
		var detached := 0
		for id: int in pieces.GROUPS[group]:
			detached += faces(pieces.debris[id])
		check(faces(architecture.get_node(group).mesh) + detached == original, "Complete mesh split " + group)
	source.free()
	for i in range(12, 30):
		# galleries.py builds each crack from 38 capped rods plus 21
		# facets. A batten is a box and four pairs of nail shafts and heads.
		var mesh: ArrayMesh = pieces.debris[i]
		check(faces(mesh) == 477 + 172 * int(BATTENS.get(i, 0)), "Full glass and board damage %d" % i)
	for i in range(30, 34):
		var paved: MeshInstance3D = repairs._frames[i].get_child(1)
		check(faces(paved.mesh) == (570 if i == 33 else 432), "Unbroken courses %d" % i)
	for i in [34, 35]:
		var planks: int = 10 if i == 34 else 19
		check(faces(pieces.debris[i]) == planks * 44 and faces(pieces.floors[i]) == planks * 44,
				"Bevelled boards in both states %d" % i)
		check(pieces.floors[i].surface_get_name(0) == pieces.WOODS[i], "Match original timber %d" % i)
		check(pieces.on_plank(i, repairs.point(i)) and not pieces.on_plank(i, Vector3.ZERO),
				"Only rotten boards accept repair %d" % i)


func aim(i: int) -> void:
	var pos: Vector3 = game.repairs.approach(i)
	var route = game.grid.get_point_path(game.cell(Vector2(0, 2)), game.cell(Levels.plan(pos)))
	check(game.loose._clear(Levels.plan(pos)) and not route.is_empty(), "Walkable approach %d" % i)
	game.player.position = pos
	game.player.velocity = Vector3.ZERO
	for tick in 5:
		await physics_frame
	var to_site: Vector3 = game.repairs.point(i) - game.eyes.global_position
	game.player.rotation.y = atan2(-to_site.x, -to_site.z)
	game.eyes.rotation.x = atan2(to_site.y, Vector2(to_site.x, to_site.z).length())
	for tick in 4:
		await physics_frame
	check(game.focus_kind == "repair" and game.focus_index == i, "Repair focus %d" % i)


func run() -> void:
	game = Scene.instantiate()
	var path := "user://new-repairs-%d.json" % Time.get_ticks_usec()
	game.save_path = path
	root.add_child(game)
	game.book.keys_held.fill(true)
	game.book.opened.fill(true)
	game.doors.reset()
	game.open("walk")
	var restore = game.book.restore
	var repairs = game.repairs
	for part in Plan.COUNTS.size():
		check(Plan.PART_IDS.count(part) == restore.required(part), "Recipe maximum %d" % part)
	inspect_meshes()
	restore.unlocked = true
	for i in range(12, repairs.COUNT):
		# Repair glass before washing and the walks and boards afterwards.
		if i == 30:
			restore.washed.fill(true)
			game.washing.refresh()
		await aim(i)
		if game.focus_kind != "repair" or game.focus_index != i:
			continue
		var part: int = Plan.PART_IDS[i]
		restore.parts[part] += 1
		game.interact()
		check(restore.fixed[i] and restore.parts[part] == 0 and repairs.focus() != i, "Spend one part %d" % i)
		check(not game.book.repair(i), "Cannot repeat repair %d" % i)
	for clean in [false, true]:
		restore.washed.fill(clean)
		game.washing.refresh()
		repairs.refresh()
		for i in range(12, repairs.COUNT):
			var frame: Node3D = repairs._frames[i]
			check(not frame.get_child(0).visible and frame.get_child(1).visible, "Independent from washing %d" % i)
	root.remove_child(game)
	game.free()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if failures == 0:
		print("PASS | 18 glass repairs, 4 burial walks, 29 boards across 2 floors, independent washing")
	quit(1 if failures else 0)
