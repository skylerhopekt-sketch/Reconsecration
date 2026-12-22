extends Node3D
## The service court takes in the two former strips of woodland between
## the entrance walk and the ends of the cemetery wall.
const Parts := preload("res://scripts/candles.gd")
const Office := preload("res://scripts/site_office.gd")
const WARDEN := Vector2(-13, -9)
const SPAWN := Vector3(-21.35, .87, 9)
const YAW := -PI * .5
const BED := Vector3(-20, 1.37, 12.48)
const SHRINE := Vector3(-22.6, 2.25, 9)
const PRESS := Vector3(-22.44, 2.02, 5.85)
const FLOOR := .84
const OLIVE := Vector3(19, 0, 9)

var _office := Office.new()
var _game


# Plan coordinates for the floor solver, including the office landing and
# the same continuous incline as the collision hull under the open treads.
static func deck(p: Vector2) -> float:
	if p.x < -23.0 or p.x > -16.4:
		return 0.0
	var offset := absf(p.y + 9.0)
	if p.x <= -19.0 and offset <= 5.0:
		return FLOOR
	if p.x > -19.0 and offset <= .75:
		return FLOOR * clampf((-16.4 - p.x) / 1.55, 0, 1)
	return 0.0


# Replace just the two lateral runs in the authored layout. The 64 x 80
# terrain hull already supports both new wings. The south rails are shared
# with the cemetery. Do this before building either collision or the grid.
static func expand_bounds(boxes: Array) -> void:
	for pair: Array in boxes:
		var p: Array = pair[0]
		if absf(p[0]) == 12 and p[1] == -9 and pair[1][1] == 18:
			p[0] = signf(p[0]) * 27
	for side: int in [-1, 1]:
		boxes.append([[side * 19.5, 0, 1.172], [15, .428, 2.344]])


func setup(game) -> void:
	name = "Courtyard"
	_game = game
	var architecture: Node3D = game.get_node("Architecture")
	# Keep the original winter trees just beyond the relocated railings.
	for side: int in [-1, 1]:
		var wood := architecture.find_child("The winter wood*%s" % ("west" if side < 0 else "east"), true, false) as Node3D
		if wood:
			wood.position.x += side * 15
	_ironwork(architecture)
	_paving(architecture)
	_north_verge(architecture)
	add_child(_office)
	_office.name = "SiteOffice"
	_office.position = Vector3(-21, FLOOR, 9)
	_office.rotation.y = PI * .5
	_office.build(game.grid)


func focus() -> String:
	var eye: Camera3D = _game.eyes
	var start := eye.global_position
	if absf(start.x + 21) > 2 or absf(start.z - 9) > 5 or start.y > 3.5:
		return ""
	var query := PhysicsRayQueryParameters3D.create(start, start - eye.global_basis.z * 2.65,
			1, [_game.player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return _office.targets.get(hit.get("collider"), "")


func _ironwork(architecture: Node3D) -> void:
	# Material batches contain both gate leaves and the long rails. Move
	# complete connected islands so that posts, finials and links stay intact.
	# Only the runtime copy changes, even when loading a second game.
	var fence := architecture.find_child("Ironwork*Court and gates", true, false) as MeshInstance3D
	var source := fence.mesh as ArrayMesh
	var widened := ArrayMesh.new()
	for i in source.get_surface_count():
		var data := source.surface_get_arrays(i)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var moved := points.duplicate()
		for island: PackedInt32Array in Parts._groups(data):
			var bounds := AABB(points[island[0]], Vector3.ZERO)
			for index in island:
				bounds = bounds.expand(points[index])
			var center := bounds.get_center()
			if absf(center.x) > 11.73 and center.z > .25 and center.z < 17.75:
				var dx := 15.0 * signf(center.x)
				for index in island:
					moved[index] = points[index] + Vector3.RIGHT * dx
		data[Mesh.ARRAY_VERTEX] = moved
		Parts._add(widened, data, source.surface_get_material(i), source.surface_get_name(i))
	fence.mesh = widened
	# Reuse the transverse runs on the north edge of the burial ground,
	# complete with matching stone piers at the two outside corners.
	var yard := architecture.find_child("Ironwork*Churchyard", true, false) as MeshInstance3D
	var rail := ArrayMesh.new()
	source = yard.mesh as ArrayMesh
	for i in source.get_surface_count():
		var data := source.surface_get_arrays(i)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for j in range(0, indices.size(), 3):
			var c := (points[indices[j]] + points[indices[j+1]] + points[indices[j+2]]) / 3.0
			if absf(c.z - 18.0) <= .25:
				for k in 3:
					keep.append(indices[j+k])
		if not keep.is_empty():
			Parts._add(rail, Parts._part(data,keep,Vector3(0,0,18)),
					source.surface_get_material(i), source.surface_get_name(i))
	var draw := MeshInstance3D.new()
	draw.mesh = rail
	draw.name = "NorthRail"
	add_child(draw)


func _north_verge(architecture: Node3D) -> void:
	# The winter landscape ends at z = .05. Behind the north rail the
	# collision hull spans the setbacks to both wings, but has no surface.
	# Lap the ground under the paving and carry it past the camera's far
	# plane for grazing views through the gaps between the buildings.
	var ground := PlaneMesh.new()
	ground.size = Vector2(228, 90)
	var bed := architecture.get_node("Burial ground • Bed and drainage") as MeshInstance3D
	var source := bed.mesh as ArrayMesh
	var moss := source.surface_get_material(source.surface_find_by_name("moss")).duplicate() as BaseMaterial3D
	moss.uv1_scale = Vector3(ground.size.x / 1.7, ground.size.y / 1.7, 1)
	moss.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	moss.cull_mode = BaseMaterial3D.CULL_BACK
	ground.material = moss
	var verge := MeshInstance3D.new()
	verge.name = "NorthVerge"
	verge.mesh = ground
	verge.position = Vector3(0, -.06, .25 - ground.size.y * .5)
	verge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(verge)


func _paving(architecture: Node3D) -> void:
	var original := architecture.find_child("Court*Paving", true, false) as MeshInstance3D
	var mesh := original.mesh as ArrayMesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 705
	var course := {"ash": [], "stone2": [], "stone3": [], "slate": [], "bronze": []}
	for side: int in [-1, 1]:
		course.ash.append(Transform3D(Basis.from_scale(Vector3(15,.16,18)), Vector3(side*19.5,-.107,9)))
		for i in 15:
			var x := side * (12.5+i)
			for j in 18:
				var finish := "stone2" if rng.randf() < .74 else "stone3"
				if j in [7,10] or i == 13:
					finish = "slate"
					var size := .16 if i % 2 == 0 else .09
					var diamond := Basis(Vector3.UP,PI*.25) * Basis.from_scale(Vector3(size,.006,size))
					course.bronze.append(Transform3D(diamond, Vector3(x,.002,j+.5)))
				course[finish].append(Transform3D(Basis.from_scale(Vector3(.985,.097,.984)),
						Vector3(x,rng.randf_range(-.054,-.049),j+.5)))
	# Match the UV scale of the old approach. One draw per finish.
	for key: String in course:
		var finish := mesh.surface_get_material(mesh.surface_find_by_name(key)).duplicate() as BaseMaterial3D
		finish.uv1_triplanar = true
		finish.uv1_world_triplanar = true
		finish.uv1_scale = Vector3.ONE * .42
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = BoxMesh.new()
		batch.instance_count = course[key].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,course[key][i])
		var draw := MultiMeshInstance3D.new()
		draw.multimesh = batch
		draw.material_override = finish
		add_child(draw)
	# A flush brass curb surrounds the olive's soil. Keep the earth below
	# pickup height so objects landing under the branches remain visible.
	for rim: bool in [true, false]:
		var disk := CylinderMesh.new()
		disk.radial_segments = 48
		disk.rings = 0
		disk.top_radius = 2.36 if rim else 2.30
		disk.bottom_radius = disk.top_radius
		disk.height = .04
		var finish := StandardMaterial3D.new()
		finish.albedo_texture = preload("res://assets/gear/brass.jpg") if rim else preload("res://assets/gear/oak.jpg")
		finish.albedo_color = Color.WHITE if rim else Color("766750")
		finish.metallic = .66 if rim else .0
		finish.roughness = .36 if rim else .93
		var draw := MeshInstance3D.new()
		draw.mesh = disk
		draw.material_override = finish
		draw.position = OLIVE + Vector3.DOWN * (.011 if rim else .007)
		add_child(draw)
