extends Node3D
## Freight lift in the west court. The cage is only accessible during a ride.
## Machines use the same cage. A passenger call takes the next free ride.

const Levels := preload("res://scripts/levels.gd")
const CENTER := Vector3(-10, 0, 9)
const BOARD := .84
const EXIT := .85
const FREIGHT_BOARD := 3.95
const IRON := 0
const BRASS := 1
const OAK := 2
const LIGHT := 3

var _game
var _car := Node3D.new()
var _gates: Array[Node3D] = []
var _coats: Array[StandardMaterial3D] = []
var _tools := {}
var _from := 0
var _to := 0
var _clock := 0.0
var _travel := 0.0
var _start: Vector3
var _yaw: float
var _pitch: float
var _freight: Node3D
var _exit: Vector3
var _queued := -1


func setup(game) -> void:
	_game = game
	name = "CourtLift"
	position = CENTER
	_finishes()
	_shaft()
	_cage()
	for level in Levels.HEIGHTS.size():
		_landing(level)
		if level > 0:
			_walkway(level)


func under_reticle() -> bool:
	var level: int = _game.level
	if _game.plan().distance_squared_to(Levels.STOPS[level]) > 6.25:
		return false
	# The gates face east in the court and north on both upper walks.
	var normal := Vector3.RIGHT if level == 0 else Vector3.FORWARD
	var camera: Camera3D = _game.eyes
	var aim := -camera.global_basis.z
	var inward := -aim.dot(normal)
	if inward < .1:
		return false
	var face: Vector3 = CENTER + Vector3.UP * Levels.HEIGHTS[level] + normal * 1.51
	var depth := (camera.global_position - face).dot(normal) / inward
	if depth <= 0 or depth > 2.65:
		return false
	var hit := camera.global_position + aim * depth
	var local := hit - face
	if absf(local.dot(normal.cross(Vector3.UP))) > 1.42 or local.y < .18 or local.y > 2.93:
		return false
	return _game._visible_from_here(hit)


func _call_car(from: int, to: int) -> void:
	_from = from
	_to = to
	_clock = 0.0
	_travel = .98 + absf(Levels.HEIGHTS[_to] - Levels.HEIGHTS[_from]) / 11.0
	_car.position.y = Levels.HEIGHTS[_from]


func start(destination: int) -> void:
	_game.player.velocity = Vector3.ZERO
	if _freight:
		_queued = destination
		return
	_call_car(_game.level, destination)
	_start = _game.player.position
	_yaw = _game.player.rotation.y
	_pitch = _game.eyes.rotation.x
	_game.play("door", -6, .82)


func start_freight(from: int, to: int, body: Node3D, exit: Vector3) -> void:
	_call_car(from, to)
	_freight = body
	_start = body.global_position
	_yaw = body.rotation.y
	_exit = exit


func cancel_freight() -> void:
	_freight = null
	_gates[_from].position.y = 0.0
	_gates[_to].position.y = 0.0


func _move_cage(board: float, exit: float) -> Vector3:
	var arrival := board + _travel
	var elapsed := _clock - arrival
	var lift := .45 if _freight else 2.36
	_gates[_from].position.y = lift * (smoothstep(0, .29, _clock) - smoothstep(board - .24, board, _clock))
	_gates[_to].position.y = lift * (smoothstep(-.10, .22, elapsed) - smoothstep(exit - .20, exit, elapsed))
	var progress := smoothstep(board, arrival, _clock)
	_car.position.y = lerpf(Levels.HEIGHTS[_from], Levels.HEIGHTS[_to], progress)
	return CENTER + Vector3.UP * _car.position.y


func step_freight(delta: float) -> bool:
	_clock += delta
	var elapsed := _clock - FREIGHT_BOARD - _travel
	var center := _move_cage(FREIGHT_BOARD, FREIGHT_BOARD) + Vector3.UP * .015
	var aboard := clampf((_clock - .21) / (FREIGHT_BOARD - .21), 0, 1)
	var depart := clampf((elapsed - .16) / (FREIGHT_BOARD - .16), 0, 1)
	_freight.global_position = _start.lerp(center, aboard).lerp(_exit, depart)
	var inward := PI * .5 if _from == 0 else PI
	var outward := -PI * .5 if _to == 0 else 0.0
	var yaw := lerp_angle(_yaw, inward, smoothstep(0, .56, _clock))
	_freight.rotation.y = lerp_angle(yaw, outward, smoothstep(-_travel, 0, elapsed))
	if elapsed < FREIGHT_BOARD:
		return false
	cancel_freight()
	return true


func step(delta: float) -> bool:
	if _queued >= 0:
		_game.robots.ride(delta)
		if not _freight:
			start(_queued)
			_queued = -1
		return false
	var before := _clock
	_clock += delta
	var arrival := BOARD + _travel
	if before < BOARD and _clock >= BOARD:
		_game.play("creak", -7, .78)
	if before < arrival and _clock >= arrival:
		_game.play("door", -6, .93)
	var elapsed := _clock - arrival
	var progress := smoothstep(BOARD, arrival, _clock)
	var center := _move_cage(BOARD, EXIT) + Vector3.UP * .03
	var entry := Levels.point(Levels.STOPS[_from], .03)
	var exit := Levels.point(Levels.STOPS[_to], .03)
	var aboard := smoothstep(.21, BOARD, _clock)
	var depart := smoothstep(.13, .79, elapsed)
	var facing := PI * .5 if _from == 0 else PI
	var out := -PI * .5 if _to == 0 else 0.0
	var player: CharacterBody3D = _game.player
	# Centre an oblique approach on the access path, then enter the car.
	player.position = _start.lerp(entry, smoothstep(0, .28, _clock)).lerp(center, aboard).lerp(exit, depart)
	var boarding := lerp_angle(_yaw, facing, smoothstep(0, .59, _clock))
	player.rotation.y = lerp_angle(boarding, out, progress)
	_game.eyes.rotation.x = lerpf(_pitch, 0.0, smoothstep(0, .52, _clock))
	if elapsed < EXIT:
		return false
	_game.level = _to
	player.position = exit
	player.rotation.y = out
	player.velocity = Vector3.ZERO
	return true


func _solid(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var part := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	part.shape = box
	body.position = center
	body.add_child(part)
	add_child(body)


func _grid(lo: Vector2, hi: Vector2, blocked: bool) -> void:
	var grid: AStarGrid2D = _game.grid
	var first := Vector2i((lo / grid.cell_size).ceil())
	var end := Vector2i((hi / grid.cell_size).floor()) + Vector2i.ONE
	grid.fill_solid_region(Rect2i(first, end - first).intersection(grid.region), blocked)


func _finishes() -> void:
	for i in 4:
		var mat := StandardMaterial3D.new()
		mat.roughness = [.49, .35, .73, .42][i]
		mat.metallic = [.63, .62, .0, .0][i]
		mat.albedo_color = [Color("5e7185"), Color("ffe2b3"), Color("c8aaa1"), Color("ffcf80")][i]
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(.85, .61, .85)
		if i == LIGHT:
			mat.emission_enabled = true
			mat.emission = Color("ffb658")
			mat.emission_energy_multiplier = 3.0
		elif i == OAK:
			mat.albedo_texture = preload("res://assets/gear/oak.jpg")
		else:
			mat.albedo_texture = preload("res://assets/gear/brass.jpg")
		_coats.append(mat)


# Batch the metalwork by finish. Only the cage and three gates move independently.
func _surface(coat: int) -> SurfaceTool:
	if not _tools.has(coat):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(_coats[coat])
		_tools[coat] = tool
	return _tools[coat]


func _mount(parent: Node3D) -> void:
	var mesh := ArrayMesh.new()
	for tool: SurfaceTool in _tools.values():
		tool.commit(mesh)
	_tools.clear()
	var skin := MeshInstance3D.new()
	skin.mesh = mesh
	parent.add_child(skin)


func _box(coat: int, at: Vector3, size: Vector3, basis_3d := Basis.IDENTITY) -> void:
	var box := BoxMesh.new()
	box.size = size
	_surface(coat).append_from(box, 0, Transform3D(basis_3d, at))


func _bar(coat: int, a: Vector3, b: Vector3, size: float) -> void:
	var length := a.distance_to(b)
	var angle := Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	_box(coat, (a + b) * .5, Vector3(size, length, size), angle)


func _shaft() -> void:
	_solid(Vector3(0, 9.5, 0), Vector3(3, 19, 3))
	var center := Vector2(CENTER.x, -CENTER.z)
	_grid(center - Vector2.ONE * 1.83, center + Vector2.ONE * 1.83, true)
	for side in [-1.0, 1.0]:
		for corner in [-1.0, 1.0]:
			var post := Vector3(side * 1.37, 0, corner * 1.37)
			_box(IRON, post + Vector3.UP * 9.65, Vector3(.23, 19.3, .23))
			for height: float in [0.19, 2.86, 5.48, 8.53, 11.8, 15.48, 18.54]:
				_box(BRASS, post + Vector3.UP * height, Vector3(.295, .12, .295))
			_box(BRASS, post + Vector3.UP * 19.15, Vector3(.19, .19, .19), Basis(Vector3.BACK, PI * .25))
	# Cross-bracing leaves the three landing entrances open.
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI * .5)
		var levels := [0.0, 2.95, 5.6, 8.6, 11.9, 15.6, 18.6]
		for j in range(1, levels.size()):
			var h: float = levels[j]
			var low: float = levels[j - 1]
			_box(IRON, turn * Vector3(0, h - .08, 1.37), Vector3(2.74, .16, .17), turn)
			if (i == 1 and j == 1) or (i == 2 and j in [3, 6]):
				continue
			for s in [-1, 1]:
				_bar(IRON, turn * Vector3(1.32 * s, low, 1.36), turn * Vector3(-1.32 * s, h, 1.36), .081)
			_box(BRASS, turn * Vector3(0, (h + low) * .5, 1.36), Vector3.ONE * .17, turn * Basis(Vector3.BACK, PI * .25))
	_box(IRON, Vector3(0, 18.69, 0), Vector3(3.18, .22, 3.18))
	var canopy := CylinderMesh.new()
	canopy.radial_segments = 4
	canopy.top_radius = .09
	canopy.bottom_radius = 2.22
	canopy.height = 2.15
	_surface(IRON).append_from(canopy, 0, Transform3D(Basis(Vector3.UP, PI * .25), Vector3(0, 19.86, 0)))
	_box(BRASS, Vector3(0, 21.16, 0), Vector3(.09, .76, .09))
	_box(BRASS, Vector3(0, 21.3, 0), Vector3(.45, .085, .085))
	_mount(self)


func _cage() -> void:
	_car.name = "Carriage"
	add_child(_car)
	for i in range(-5, 6):
		_box(OAK, Vector3(i * .212, -.08, 0), Vector3(.207, .16, 2.34))
	_box(IRON, Vector3(0, 2.49, 0), Vector3(2.35, .15, 2.35))
	_box(BRASS, Vector3(0, 2.37, 0), Vector3(.53, .09, .53), Basis(Vector3.UP, PI * .25))
	_box(LIGHT, Vector3(0, 2.31, 0), Vector3(.4, .06, .4), Basis(Vector3.UP, PI * .25))
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI * .5)
		_box(IRON, turn * Vector3(1.1, 1.21, 1.1), Vector3(.1, 2.42, .1))
		_box(BRASS, turn * Vector3(0, 2.28, 1.12), Vector3(2.26, .07, .048), turn)
		if i in [1, 2]:
			continue
		_box(OAK, turn * Vector3(0, .39, 1.1), Vector3(2.19, .8, .086), turn)
		_box(BRASS, turn * Vector3(0, .84, 1.05), Vector3(2.26, .061, .09), turn)
		for pin in range(-5, 6):
			_box(IRON, turn * Vector3(pin * .193, 1.57, 1.1), Vector3(.038, 1.68, .038))
	_mount(_car)


func _landing(level: int) -> void:
	var frame := Node3D.new()
	frame.name = "Landing%d" % level
	add_child(frame)
	frame.rotation.y = PI * .5 if level == 0 else PI
	frame.position = Vector3.UP * Levels.HEIGHTS[level] + frame.basis.z * 1.43
	_box(IRON, Vector3(0, 2.63, .042), Vector3(2.65, .43, .13))
	for s in [-1.0, 1.0]:
		_box(BRASS, Vector3(0, 2.63 + s * .174, .118), Vector3(2.56, .022, .037))
		_box(IRON, Vector3(s * 1.16, 1.22, -.03), Vector3(.24, 2.44, .18))
		_box(BRASS, Vector3(s * 1.16, 1.5, .072), Vector3(.21, .68, .055))
		_box(LIGHT, Vector3(s * 1.16, 1.5, .112), Vector3(.109, .54, .041))
		for h in [1.35, 1.65]:
			_box(IRON, Vector3(s * 1.16, h, .137), Vector3(.153, .019, .019))
	_box(IRON, Vector3(0, -.05, -.031), Vector3(2.3, .106, .48))
	_mount(frame)
	var plaque := Label3D.new()
	plaque.text = "L I F T   ·   " + ["G", "II", "R"][level]
	plaque.font = preload("res://assets/display.ttf")
	plaque.font_size = 80
	plaque.pixel_size = .0037
	plaque.modulate = Color("ffda91")
	plaque.outline_size = 0
	plaque.position = Vector3(0, 2.63, .125)
	frame.add_child(plaque)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.16, .67)
	lamp.light_color = Color("ffc687")
	lamp.light_energy = 2.6
	lamp.omni_range = 4.7
	frame.add_child(lamp)
	var gate := Node3D.new()
	frame.add_child(gate)
	_gates.append(gate)
	for h in [.18, 1.15, 2.14]:
		_box(IRON, Vector3(0, h, 0), Vector3(2.12, .13, .081))
		_box(BRASS, Vector3(0, h, .046), Vector3(2.12, .026, .012))
	for i in range(-5, 6):
		_box(IRON, Vector3(i * .19, 1.19, -.021), Vector3(.035, 2.37, .035))
	# Paired chevrons echo the lift symbol on the floor plan.
	for s in [-1.0, 1.0]:
		for t in [-1.0, 1.0]:
			var tip := Vector3(0, 1.15 + t * .78, .02)
			_bar(BRASS, Vector3(s * .73, 1.15, .02), tip, .043)
			_bar(LIGHT, Vector3(s * .226, 1.15 + t * .23, .051), Vector3(0, 1.15 + t * .46, .051), .035)
	_mount(gate)


func _walkway(level: int) -> void:
	var base: float = Levels.HEIGHTS[level]
	var x: float = Levels.STOPS[level].x
	_grid(Vector2(x - .95, -7.15), Vector2(x + .95, 0), false)
	_solid(Vector3(0, base - .115, -5), Vector3(3, .23, 7))
	for i in 28:
		_box(OAK, Vector3(0, base - .072, -1.625 - i * .25), Vector3(2.88, .144, .246))
	for s in [-1.0, 1.0]:
		_solid(Vector3(1.41 * s, base + .77, -5), Vector3(.18, 1.54, 7))
		_box(IRON, Vector3(1.39 * s, base - .1, -5), Vector3(.21, .33, 7))
		_box(IRON, Vector3(1.41 * s, base + .32, -5), Vector3(.08, .09, 7))
		_box(BRASS, Vector3(1.41 * s, base + 1.4, -5), Vector3(.1, .073, 7))
		for i in 8:
			var post := Vector3(1.41 * s, base, -1.5 - i)
			_box(IRON, post + Vector3.UP * .7, Vector3(.08, 1.4, .08))
			_box(BRASS, post + Vector3.UP * 1.46, Vector3(.117, .117, .117), Basis(Vector3.RIGHT, PI * .25))
			if i < 7:
				for sign in [-1, 1]:
					var edge := post + Vector3(0, .84, -.5 + sign * .5)
					_bar(IRON, edge, post + Vector3(0, 1.4, -.5), .034)
					_bar(IRON, edge, post + Vector3(0, .32, -.5), .034)
		_bar(IRON, Vector3(1.39 * s, base - 2.92, -1.37), Vector3(1.39 * s, base - .18, -5), .132)
	_mount(self)
