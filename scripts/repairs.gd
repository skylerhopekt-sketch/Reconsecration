extends Node3D
## Every repair is a surface in the world. The local XY plane follows the
## stone, lead or joinery, with +Z pointing out toward the player.
const Levels := preload("res://scripts/levels.gd")
const RepairPlan := preload("res://scripts/repair_plan.gd")
const RepairMeshes := preload("res://scripts/repair_meshes.gd")
const COUNT := len(RepairPlan.PART_IDS)
const REACH := 3.0
# Description, center, outward normal, half size in local metres.
const SITES := [
	["West lancet", Vector3(-7.847, 2.62, -7.993), Vector3.RIGHT, Vector2(.39, .78)],
	["East lancet", Vector3(7.847, 2.62, -12.007), Vector3.LEFT, Vector2(.39, .78)],
	["Scriptorium rose", Vector3(-27.295, 9, -19.15), Vector3.RIGHT, Vector2(.69, .69)],
	["Roof oculus", Vector3(0, 16.84, -4.716), Vector3.BACK, Vector2(.49, .49)],
	["Nave marble", Vector3(.5, .004, -6.5), Vector3.UP, Vector2(.494, .494)],
	["Court paving", Vector3(-1.5, .004, 7.5), Vector3.UP, Vector2(.491, .491)],
	["Scriptorium paving", Vector3(-12.625, 5.604, -19.625), Vector3.UP, Vector2(.371, .371)],
	["Roof flagstone", Vector3(-5.40625, 15.604, -10.6413), Vector3.UP, Vector2(.4, .309)],
	["Nave pew", Vector3(3.28, .73, -3.838), Vector3.BACK, Vector2(1.07, .207)],
	["Court bench", Vector3(-6.628, .828, 9), Vector3.RIGHT, Vector2(1.16, .054)],
	["Organ wind chest", Vector3(-26.348, 6.49, -8.25), Vector3.RIGHT, Vector2(.95, .55)],
	["Choir stall rail", Vector3(-17.2, 5.977, -11.464), Vector3.BACK, Vector2(1.239, .106)],
	# Front face of the cracked glass, including the original Blender
	# offsets from the wall. The exterior battens extend beyond the glass.
	["West passage mirror I", Vector3(-11.525, 2.275, -15.843), Vector3.FORWARD, Vector2(.51, .78)],
	["West passage mirror II", Vector3(-18.825, 2.275, -15.843), Vector3.FORWARD, Vector2(.51, .78)],
	["West passage mirror III", Vector3(-16.475, 2.275, -19.157), Vector3.BACK, Vector2(.51, .78)],
	["West passage mirror IV", Vector3(-9.175, 2.275, -19.157), Vector3.BACK, Vector2(.51, .78)],
	["East passage mirror I", Vector3(11.525, 2.275, -15.843), Vector3.FORWARD, Vector2(.51, .78)],
	["East passage mirror II", Vector3(18.825, 2.275, -15.843), Vector3.FORWARD, Vector2(.51, .78)],
	["East passage mirror III", Vector3(16.475, 2.275, -19.157), Vector3.BACK, Vector2(.51, .78)],
	["East passage mirror IV", Vector3(9.175, 2.275, -19.157), Vector3.BACK, Vector2(.51, .78)],
	["Council transom", Vector3(-24.5, 2.91, -13.148), Vector3.FORWARD, Vector2(1.36, 1.4)],
	["Council looking glass", Vector3(-24.5, 2.85, -21.846), Vector3.BACK, Vector2(1.15, 1.4)],
	["Drawing room transom", Vector3(24.5, 2.91, -21.852), Vector3.BACK, Vector2(1.36, 1.4)],
	["Drawing room looking glass", Vector3(28.846, 2.85, -17.5), Vector3.LEFT, Vector2(1.15, 1.4)],
	["Archive window", Vector3(-18.419, 2.6, -23.95), Vector3.RIGHT, Vector2(1.31, 1.15)],
	["Baptistry window", Vector3(18.419, 2.6, -23.95), Vector3.LEFT, Vector2(1.31, 1.15)],
	["Vestry window", Vector3(-9.581, 2.6, -11.05), Vector3.LEFT, Vector2(1.31, 1.15)],
	["Music room window", Vector3(9.581, 2.6, -11.05), Vector3.RIGHT, Vector2(1.31, 1.15)],
	["Laundry window", Vector3(-23.4, 2.6, -3.581), Vector3.FORWARD, Vector2(1.31, 1.15)],
	["Bell chamber window", Vector3(23.4, 2.6, -3.581), Vector3.FORWARD, Vector2(1.31, 1.15)],
	["Western burial walk", Vector3(-17, .015, 33.25), Vector3.UP, Vector2(2.8, 10.75)],
	["Central burial walk", Vector3(0, .015, 33.25), Vector3.UP, Vector2(2.8, 10.75)],
	["Eastern burial walk", Vector3(17, .015, 33.25), Vector3.UP, Vector2(2.8, 10.75)],
	["Burial crosswalk", Vector3(0, .015, 21), Vector3.UP, Vector2(27, 1.5)],
	["Archive oak floor", Vector3(-12.787, .004, -21.075), Vector3.UP, Vector2(9, 9)],
	["Music room walnut floor", Vector3(15.504, .004, -13.175), Vector3.UP, Vector2(9, 9)],
]
var _game
var _pieces := RepairMeshes.new()
var _frames: Array[Node3D] = []
var _finishes := {}
var _surfaces := {}
var _rng := RandomNumberGenerator.new()


func point(index: int) -> Vector3:
	return SITES[index][1]


func label(index: int) -> String:
	return SITES[index][0]


func approach(index: int) -> Vector3:
	var p := point(index)
	var normal: Vector3 = SITES[index][2]
	p.y = Levels.surface(Levels.plan(p)) + .03
	if index == 34:
		return p + Vector3.FORWARD * 1.46
	# Stand clear of furniture under the council and drawing room glass.
	var clearance := 1.46
	if index in [20, 21]:
		clearance = 2.5
	elif index in [22, 27, 28]:
		clearance = 2.1
	return p + (Vector3.BACK if normal == Vector3.UP else normal) * clearance


func prepare(architecture: Node) -> void:
	_pieces.prepare(architecture, SITES)


func setup(game) -> void:
	name = "Repairs"
	_game = game
	for i in COUNT:
		var frame := Node3D.new()
		frame.name = label(i)
		frame.position = point(i)
		var normal: Vector3 = SITES[i][2]
		frame.basis = Basis.looking_at(-normal, Vector3.FORWARD if normal == Vector3.UP else Vector3.UP)
		add_child(frame)
		_frames.append(frame)
		_rng.seed = 473 + i * 137
		for fixed in [false, true]:
			var half: Vector2 = SITES[i][3]
			if i >= 12 and (not fixed or i >= 34):
				var fragment := MeshInstance3D.new()
				fragment.name = "Restored" if fixed else "Damaged"
				fragment.mesh = _pieces.floors[i] if fixed else _pieces.debris[i]
				fragment.transform = frame.transform.affine_inverse()
				frame.add_child(fragment)
				continue
			if i >= 30:
				_walk(i)
			elif i >= 12:
				var clear := Node3D.new()
				clear.name = "Restored"
				frame.add_child(clear)
				continue
			elif i < 4:
				_glazing(i, half, fixed)
			elif i < 8:
				_paving(i, half, fixed)
			else:
				_timber(i, half, fixed)
			var part := MeshInstance3D.new()
			part.name = "Restored" if fixed else "Damaged"
			var mesh := ArrayMesh.new()
			for tool: SurfaceTool in _surfaces.values():
				tool.commit(mesh)
			_surfaces.clear()
			part.mesh = mesh
			frame.add_child(part)
	_finishes.clear()
	refresh()


func refresh() -> void:
	for i in _frames.size():
		var fixed: bool = _game.book.restore.fixed[i]
		_frames[i].get_child(0).visible = not fixed
		_frames[i].get_child(1).visible = fixed


func focus() -> int:
	var eye: Camera3D = _game.eyes
	var ray := -eye.global_basis.z
	for i in _frames.size():
		if _game.book.restore.fixed[i] or Levels.layer(Levels.plan(point(i))) != _game.level:
			continue
		var frame := _frames[i]
		var facing := -ray.dot(frame.global_basis.z)
		if facing < .075:
			continue
		var depth := (eye.global_position - frame.global_position).dot(frame.global_basis.z) / facing
		if depth < .04 or depth > REACH:
			continue
		var hit := eye.global_position + ray * depth
		var local := frame.to_local(hit)
		var half: Vector2 = SITES[i][3]
		if i >= 34:
			if not _pieces.on_plank(i, hit):
				continue
		elif i >= 30 and i <= 32 and hit.z >= 18 and hit.z < 19.5:
			if absf(local.x) > half.x:
				continue
		elif absf(local.x) > half.x + .035 or absf(local.y) > maxf(.14, half.y):
			continue
		if i < 4 and (Vector2(local.x, local.y) / half).length_squared() > 1.0:
			continue
		# The court bench has a single collision hull around seat and back.
		# Stop the sight ray at its front edge when targeting the missing slat.
		if i == 9:
			hit -= ray * minf(depth - .02, .65 / facing)
		if _game._visible_from_here(hit):
			return i
	return -1


func _surface(key: String) -> SurfaceTool:
	if not _finishes.has(key):
		var mat := StandardMaterial3D.new()
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_texture = load("res://assets/temple_%s.jpg" % key)
		mat.roughness = .78
		if key in ["ice", "amber", "pale", "sapphire", "garnet"]:
			mat.emission_enabled = true
			mat.emission_texture = mat.albedo_texture
			mat.emission_energy_multiplier = .92
			mat.roughness = .25
		if key == "brass":
			mat.metallic = .68
			mat.roughness = .31
		_finishes[key] = mat
	if not _surfaces.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(_finishes[key])
		_surfaces[key] = tool
	return _surfaces[key]


func _face(key: String, depth: float, a: Vector2, b: Vector2, c: Vector2) -> void:
	var tool := _surface(key)
	var corners := [a, c, b] if (b-a).cross(c-a) > 0 else [a, b, c]
	for v: Vector2 in corners:
		tool.set_uv(v * .78 + Vector2(.44, .51))
		tool.set_normal(Vector3.BACK)
		tool.add_vertex(Vector3(v.x, v.y, depth))


func _strip(key: String, z: float, a: Vector2, b: Vector2, width: float) -> void:
	var side := (a - b).orthogonal().normalized() * (width * .5)
	_face(key, z, a - side, a + side, b + side)
	_face(key, z, a - side, b + side, b - side)


func _glazing(i: int, half: Vector2, fixed: bool) -> void:
	# The two lancets and the Scriptorium rose reveal their original Blender
	# tracery when mended. The roof gains a new twelve-pointed glass light.
	var radius := minf(half.x, half.y) * (.96 if i == 3 else .42)
	for j in 12:
		var a := Vector2.from_angle(j * TAU / 12)
		var b := a.rotated(TAU / 12)
		if i == 3 or fixed:
			_strip("brass", .002, a * radius, b * radius, .021)
		if i == 3:
			_face("sapphire", 0, Vector2.ZERO, a * radius, b * radius)
			var v := a.rotated(PI / 12)
			_face("amber" if j % 2 else "ice", .003, a * .127, b * .127, v * .436)
			_face("pale", .004, a * .105, b * .105, Vector2.ZERO)
	if fixed:
		return
	# Unequal radial fractures with a dark recess and small lit facets on
	# the broken edge. Each spoke forks before it meets the lead.
	var edge: Array[Vector2] = []
	for j in 22:
		edge.append(half * Vector2.from_angle(j * TAU / 22) * _rng.randf_range(.27, .69))
	for j in edge.size():
		var a := edge[j - 1]
		var b := edge[j]
		_face("black", .006, Vector2.ZERO, a, b)
		_face("ice" if j % 3 else "pale", .007, a, b, a.lerp(b, .45) * .90)
		if j % 2:
			continue
		var bend := a.lerp(b, .32) * 1.3
		var tip := (a / half).normalized() * half * .97
		_strip("black", .008, a, bend, .023)
		_strip("black", .008, bend, tip, .012)
		_strip("pale", .009, bend, tip, .004)
		_strip("black", .008, bend, tip.lerp(b, .44), .009)


func _paving(i: int, half: Vector2, fixed: bool) -> void:
	var stone: String = ["marble", "limestone", "stone3", "stone2"][i - 4]
	_strip(stone if fixed else "black", 0, Vector2.LEFT * half.x, Vector2.RIGHT * half.x, 2 * half.y)
	var corners := [half, Vector2(-half.x, half.y), -half, Vector2(half.x, -half.y)]
	for j in 4:
		var a: Vector2 = corners[j - 1]
		var b: Vector2 = corners[j]
		if fixed:
			_strip("brass", .001, a * .92, b * .92, .009)
			continue
		for k in 3:
			var u := a.lerp(b, k / 3.0)
			var v := a.lerp(b, (k + 1) / 3.0)
			var tip := u.lerp(v, .45) * _rng.randf_range(.13, .55)
			var bevel := _rng.randf_range(.016, .088)
			_face("leak", .001, u, v, tip)
			_face(stone, .002, u.lerp(v, bevel), v.lerp(u, bevel), tip * 1.09)
			_strip("limestone", .003, tip * .91, tip + (v - u) * .18, .028)


func _walk(id: int) -> void:
	# Use the original runs and coursing. Broad ashlar with pale outer
	# stones and a slate border replaces the puddles and fractured flags.
	if id == 33:
		_courses(-27, 27, 19.5, 22.5, 57, 5, true)
	else:
		_courses(-2.8, 2.8, 22.5, 44, 6, 34, false)
		_courses(-2.8, 2.8, 18, 19.5, 6, 2, false)


func _courses(left: float, right: float, near_z: float, far_z: float, cols: int, rows: int, crosswalk: bool) -> void:
	var pitch := (right - left) / cols
	var height := (far_z - near_z) / rows
	for row in rows:
		var y := point(33 if crosswalk else 30).z - near_z - (row + .5) * height
		for col in cols:
			var x := left + pitch * col
			var border := row == 0 or row == rows - 1 if crosswalk else col == 0 or col == cols - 1
			var key := "limestone" if border else ("stone3" if (row + col) % 3 else "stone2")
			_strip(key, -.003, Vector2(x + .007, y), Vector2(x + pitch - .007, y), height - .014)


func _plank(wood: String, start: Vector2, end: Vector2, width: float) -> void:
	# A return on each plank exposes real end grain through the gaps.
	_strip(wood, .018, start, end, width)
	var mid := start.lerp(end, .5)
	var half := Vector2(absf(start.x - end.x), width) * .5
	var corners := [half, Vector2(-half.x, half.y), -half, Vector2(half.x, -half.y)]
	var tool := _surface(wood)
	for j in 4:
		var a: Vector2 = mid + corners[j - 1]
		var b: Vector2 = mid + corners[j]
		var normal := (b - a).orthogonal().normalized()
		var side := Vector3(normal.x, normal.y, 0)
		var p := Vector3(a.x, a.y, .018)
		var q := Vector3(b.x, b.y, .018)
		var inset := Vector3.FORWARD * .061
		for v: Vector3 in [p, q, p + inset, q, q + inset, p + inset]:
			tool.set_uv((Vector2(v.x, v.y) + normal * (v.z - .018)) * .78 + Vector2(.44, .51))
			tool.set_normal(side)
			tool.add_vertex(v)


func _timber(i: int, half: Vector2, fixed: bool) -> void:
	var rows := 5 if i == 10 else (3 if i == 8 else 1)
	var pitch := half.y * 2 / rows
	if i != 9 and not fixed:
		_strip("black", 0, Vector2.LEFT * half.x, Vector2.RIGHT * half.x, half.y * 2)
	for j in rows:
		var y := (j + .5) * pitch - half.y
		var wood := "oak" if j % 2 or i == 9 else "walnut"
		for s: float in [-1., 1.]:
			var start := Vector2(half.x * s, y)
			var split := 0.0 if fixed else s * _rng.randf_range(.18, .47)
			var end := Vector2(split, y)
			_plank(wood, start, end, pitch - .007)
			if not fixed:
				for k in 8:
					var a := end + Vector2.UP * pitch * (k * .125 - .5)
					var b := a + Vector2.UP * pitch * .125
					var tip := a + Vector2(-s * _rng.randf_range(.024, .16), .005)
					_face("oak" if k % 3 else "leak", .018, a, b, tip)
			var pin := start - Vector2.RIGHT * s * .074
			_strip("brass", .02, pin - Vector2.RIGHT * .012, pin + Vector2.RIGHT * .012, .024)
	if fixed:
		for sign_y: int in [-1, 1]:
			var y := sign_y * (half.y - .019)
			_strip("brass", .021, Vector2(-half.x, y), Vector2(half.x, y), .008)
