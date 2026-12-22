extends Node3D
## The north bell and three glazed lanterns sit on the nave's original vault.
## Geometry is local to the deck. Navigation shares a separate band of the grid.
const Levels := preload("res://scripts/levels.gd")
const SITES := [
	Vector2(-8.5, 5.5), Vector2(4.5, 6), Vector2(-6, 15.5),
	Vector2(4.5, 17), Vector2(-7, 25.5), Vector2(4.75, 27)
]
const LANTERNS := [7.5, 16.0, 24.5]
const COPING := Vector3(0, .49, 0)
const SHIFT := Vector2(Levels.STRIDE * 2, 0)
var _grid: AStarGrid2D
var _batches := {}
var _rng := RandomNumberGenerator.new()


func setup(game) -> void:
	name = "NaveRoof"
	position.y = Levels.HEIGHTS[2]
	_grid = game.grid
	_rng.seed = 1689
	_deck(-11.5, 8, 1.5, 30.5, 24, 46)
	_deck(-11.5, -8.5, 0, 1.5, 4, 2)
	_deck(-13, -11.5, 0, 3.55, 2, 5)
	_rail(Vector3(-12.78, 0, -.14), Vector3(-8.68, 0, -.14))
	_rail(Vector3(-12.78, 0, -3.36), Vector3(-11.30, 0, -3.36))
	_rail(Vector3(-11.3, 0, -3.36), Vector3(-11.3, 0, -30.3))
	_rail(Vector3(-8.7, 0, -.32), Vector3(-8.7, 0, -1.7))
	_rail(Vector3(-8.7, 0, -1.7), Vector3(7.8, 0, -1.7))
	_rail(Vector3(7.8, 0, -1.7), Vector3(7.8, 0, -30.3))
	_rail(Vector3(-11.3, 0, -30.3), Vector3(7.8, 0, -30.3))
	for i in 7:
		var n := 1.7 + i * 28.6 / 6
		# Corbels carry the projecting west walk over the choir gallery.
		_beam("stone2", Vector3(-8.12, -3.4, -n), Vector3(-11.31, -.17, -n), .51)
		_box("stone3", Vector3(-9.78, -.38, -n), Vector3(3.28, .33, .8))
		for x: float in [-11.3, 7.8]:
			if x > 0 or i != 0:
				_pier(Vector3(x, 0, -n), i % 3 == 0)
	for n: float in LANTERNS:
		_skylight(n)
	_belfry()
	_commit()
	_grid = null


func _solid(at: Vector3, size: Vector3, wall := true) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	var p := SHIFT + Vector2(at.x, -at.z)
	var half := Vector2(size.x, size.z) * .5
	if wall:
		half += Vector2.ONE * .33
	var first := Vector2i(((p - half) / _grid.cell_size).ceil())
	var end := Vector2i(((p + half) / _grid.cell_size).floor()) + Vector2i.ONE
	_grid.fill_solid_region(Rect2i(first, end - first), wall)


func _deck(west: float, east: float, south: float, north: float, cols: int, rows: int) -> void:
	var center := Vector3((west + east) / 2, -.17, -(north + south) / 2)
	var size := Vector3(east - west, .34, north - south)
	_solid(center, size, false)
	_box("slate", center - Vector3.UP * .016, size)
	var w := size.x / cols
	var d := size.z / rows
	for j in rows:
		for i in range(cols + j % 2):
			var a := west + (i - (j % 2) * .5) * w
			var lo := maxf(a, west)
			var hi := minf(a + w, east)
			var pos := Vector3((lo + hi) / 2, -.031, -south - d * (j + .5))
			# Persistent damp has darkened the stones by the runnels.
			var gutter := minf(pos.x - west, east - pos.x) < 1.15
			var finish := "leak" if gutter and _rng.randf() < .4 else "stone2"
			_box(finish, pos, Vector3(hi - lo - .012, .06, d - .012))
	for x: float in [west + .56, east - .56]:
		_box("iron", Vector3(x, .002, center.z), Vector3(.19, .008, size.z))
		for j in rows * 3:
			if _rng.randf() < .09:
				continue
			var at := Vector3(x, .009, -south - d * (j + .5) / 3)
			_box("bronze", at, Vector3(.2, .011, .033))


func _rail(a: Vector3, b: Vector3) -> void:
	var span := (b - a).abs()
	var center := (a + b) / 2
	_solid(center + Vector3.UP * .59, span + Vector3(.34, 1.18, .34))
	# Return the short runs into the longer rail at each corner.
	var inset := Vector3(.012,.008,.012) if span.x > 0. else Vector3.ZERO
	_box("stone2", center + Vector3.UP * .21, span + Vector3(.34, .42, .34) - inset)
	_box("stone3", center + COPING, span + Vector3(.4, .14, .4) - inset)
	_box("iron", center + Vector3.UP * 1.09, span + Vector3(.09, .1, .09) - inset)
	_box("bronze", center + Vector3.UP * 1.154, span + Vector3(.12, .03, .12) - inset)
	var sections := ceili(span.length() / .46)
	var step := (b - a) / sections
	for i in sections:
		var p := a + step * i + Vector3.UP * .81
		_box("iron", p, Vector3(.044, .54, .044))
		for side: int in [-1, 1]:
			var peak := p + step * .5 + Vector3.UP * (.25 * side)
			_beam("iron", p, peak, .021)
			_beam("iron", peak, p + step, .021)
		_box("brass", p, Vector3(.074, .074, .074))


func _pier(p: Vector3, spired: bool) -> void:
	_solid(p + Vector3.UP * .69, Vector3(.68, 1.38, .68))
	_box("limestone", p + Vector3.UP * .65, Vector3(.54, 1.30, .54))
	for h: float in [.1, .49, 1.27]:
		_box("stone3", p + Vector3.UP * h, Vector3(.68, .154, .68))
	_box("slate", p + Vector3.UP * 1.371, Vector3(.71, .058, .71))
	if spired:
		_box("limestone", p + Vector3.UP * 1.75, Vector3(.39, .72, .39))
		for side: int in [-1, 1]:
			for face: int in [-1, 1]:
				var q := p + Vector3(.195 * side, 1.78, .195 * face)
				_box("stone3", q, Vector3(.11, .8, .11))
				_box("limestone", q + Vector3.UP * .63, Vector3(.17, .51, .17), "spire")
		_box("slate", p + Vector3.UP * 2.96, Vector3(.63, 1.85, .63), "spire")
		_box("brass", p + Vector3.UP * 3.91, Vector3(.095, .37, .095))
	else:
		_box("amber", p + Vector3.UP * 1.57, Vector3(.21, .35, .21))
		_box("bronze", p + Vector3.UP * 1.856, Vector3(.49, .24, .49), "spire")
		_glow(p + Vector3.UP * 1.64, Color("ffae60"), 1.48, 4.5)


func _skylight(n: float) -> void:
	var p := Vector3(0, 0, -n)
	_solid(p + Vector3.UP * .83, Vector3(3.96, 1.66, 5.54))
	_box("limestone", p + Vector3.UP * .244, Vector3(3.78, .488, 5.38))
	_box("slate", p + Vector3.UP * .51, Vector3(3.96, .126, 5.54))
	_box("bronze", p + Vector3.UP * .597, Vector3(3.87, .057, 5.42))
	var peak := p + Vector3.UP * 2.15
	for side: int in [-1, 1]:
		var eave := p + Vector3(1.87 * side, .61, 0)
		for j in 13:
			var offset := Vector3.BACK * ((j - 6) * .44)
			_beam("bronze" if j % 3 == 0 else "iron", eave + offset, peak + offset, .066)
			if j == 12:
				break
			for k in 5:
				var a := eave.lerp(peak, k * .2) + offset
				var b := eave.lerp(peak, (k + 1) * .2) + offset
				var mid := (a + b) / 2 + Vector3.BACK * .22
				var tint := "ice" if (j + k) % 2 else "sapphire"
				if (k == 0 or k == 4) and j % 3 == 1:
					tint = "amber"
				if _rng.randf() < .12:
					tint = "iron" # Sheet metal repairs in the old glazing.
				_box(tint, mid, Vector3(.471, .025, .416), "block", atan2(b.y - a.y, b.x - a.x))
				_beam("iron", a, a + Vector3.BACK * .44, .029)
				_beam("iron", a + Vector3.BACK * .44, b, .018)
		var end := p + Vector3.BACK * (side * 2.648)
		_box("slate", end + Vector3.UP * 1.366, Vector3(3.74, 1.556, .072), "gable")
		# Twelve rays around the blind oculus in each gable.
		var hub := end + Vector3(0, 1.24, .05 * side)
		for i in 12:
			var v := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 12)
			var w := v.rotated(Vector3.BACK, TAU / 12)
			_beam("brass", hub, hub + v * .46, .032)
			_beam("amber", hub + v * .45, hub + w * .45, .052)
		_box("bronze", hub, Vector3(.18, .18, .12))
		_glow(hub + Vector3.BACK * (.25 * side), Color("ffb568"), .68, 3.2)
	_box("bronze", peak, Vector3(.143, .158, 5.41))
	for i in range(-3, 4):
		_box("brass", peak + Vector3(0, .196, .88 * i), Vector3(.167, .374, .167), "spire")


func _belfry() -> void:
	var p := Vector3(0, 0, -30.22)
	_solid(p + Vector3.UP * 2.2, Vector3(3.5, 4.4, .66))
	for s: int in [-1, 1]:
		var foot := p + Vector3.RIGHT * (1.38 * s)
		_box("limestone", foot + Vector3.UP * 1.96, Vector3(.51, 3.92, .56))
		for h: float in [.23, 1.18, 3.68, 3.9]:
			_box("stone3", foot + Vector3.UP * h, Vector3(.69, .16, .69))
		_box("slate", foot + Vector3.UP * 4.73, Vector3(.69, 1.64, .69), "spire")
		_beam("limestone", foot + Vector3.UP * 3.89, p + Vector3.UP * 5.79, .52)
		_beam("slate", foot + Vector3.UP * 4.26, p + Vector3.UP * 6.16, .32)
	_box("bronze", p + Vector3.UP * 6.52, Vector3(.116, 1.79, .116))
	_box("brass", p + Vector3.UP * 6.92, Vector3(.941, .105, .109))
	_box("iron", p + Vector3.UP * 3.88, Vector3(2.76, .244, .3))
	_box("iron", p + Vector3.UP * 2.89, Vector3(.095, 1.91, .095))
	_box("bronze", p + Vector3.UP * 1.94, Vector3(.239, .26, .239), "ring")
	for i in 15:
		var t := i / 14.0
		var d := .81 + .83 * pow(1 - t, 4) - .57 * pow(t, 9)
		var band := i in [1, 3, 10]
		var at := p + Vector3.UP * (2.24 + 1.49 * t)
		_box("brass" if band else "bronze", at, Vector3(d, .109, d), "ring")
	_glow(p + Vector3(0, 1.6, 1), Color("ef9550"), 2.8, 5.9)


func _glow(at: Vector3, tint: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.omni_range = reach
	lamp.light_energy = energy
	lamp.light_color = tint
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 24
	lamp.distance_fade_length = 8
	add_child(lamp)


func _beam(finish: String, a: Vector3, b: Vector3, width: float) -> void:
	var axis := (b - a).normalized()
	var angle := Basis.looking_at(axis, Vector3.UP if absf(axis.y) < .99 else Vector3.RIGHT)
	var size := Vector3(width, width, a.distance_to(b) + .009)
	_queue(finish, "block", Transform3D(angle * Basis.from_scale(size), (a + b) * .5))


func _box(finish: String, at: Vector3, size: Vector3, kind := "block", roll := 0.0) -> void:
	_queue(finish, kind, Transform3D(Basis(Vector3.BACK, roll) * Basis.from_scale(size), at))


func _queue(finish: String, kind: String, pose: Transform3D) -> void:
	if not _batches.has(finish):
		_batches[finish] = {}
	var batch: Dictionary = _batches[finish]
	if not batch.has(kind):
		batch[kind] = []
	batch[kind].append(pose)


func _finish(key: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var metal := key in ["brass", "iron", "bronze"]
	var pane := key in ["ice", "sapphire", "amber"]
	var relief := "metal" if metal else ("pane" if pane else "stone")
	mat.albedo_texture = load("res://assets/temple_%s.jpg" % key)
	mat.normal_enabled = true
	mat.normal_texture = load("res://assets/temple_%s_n.png" % relief)
	mat.roughness = .25 if pane else (.43 if metal else .76)
	mat.metallic = .68 if metal else .04
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * (1.28 if metal or pane else .43)
	mat.vertex_color_use_as_albedo = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if pane:
		mat.emission_enabled = true
		mat.emission_texture = mat.albedo_texture
		mat.emission_energy_multiplier = 1.9 if key == "amber" else .46
	return mat


func _commit() -> void:
	# Batch by finish and primitive so that the paving, ironwork and glazing
	# cost a fixed number of draw calls regardless of the number of panes.
	var ring := CylinderMesh.new()
	ring.radial_segments = 24
	ring.height = 1
	ring.rings = 0
	var spire := CylinderMesh.new()
	spire.radial_segments = 8
	spire.height = 1
	spire.top_radius = .001
	spire.rings = 0
	var shapes := {"block": BoxMesh.new(), "ring": ring, "spire": spire, "gable": PrismMesh.new()}
	for finish: String in _batches:
		var mat := _finish(finish)
		for kind: String in _batches[finish]:
			var poses: Array = _batches[finish][kind]
			var mesh := MultiMesh.new()
			mesh.transform_format = MultiMesh.TRANSFORM_3D
			mesh.use_colors = true
			mesh.mesh = shapes[kind]
			mesh.instance_count = poses.size()
			for i in poses.size():
				mesh.set_instance_transform(i, poses[i])
				var shade := _rng.randf_range(.68, 1.0)
				mesh.set_instance_color(i, Color(shade, shade, shade))
			var model := MultiMeshInstance3D.new()
			model.name = "%s_%s" % [finish, kind]
			model.multimesh = mesh
			model.material_override = mat
			add_child(model)
	_batches.clear()
