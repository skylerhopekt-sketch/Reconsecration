extends Node3D
## Warden shares the player's walkable grid. Navigation uses (world X, -world Z).
## The origin stays at the floating helm so interaction rays follow the drone.

const FRAME: PackedScene = preload("res://assets/warden.glb")
const START := Vector2(1.40, 4.20)
const HEIGHT := 1.43
const SPEED := 6.0
const STOP := 1.60
const REPATH := 0.23

var _game
var _grid: AStarGrid2D
var _frame: Node3D
var _visor: OmniLight3D
var _jets: OmniLight3D
var _route := PackedVector2Array()
var _next := 0
var _station := 0
var _destination := Vector2i.ZERO
var _retry := 0.0
var _phase := 0.0
var _flash := 0.0
var _thrust := 0.0
var recalling := false
var moving: bool:
	get:
		return _next < _route.size()


func setup(game) -> void:
	_game = game
	_grid = game.grid
	name = "Warden"
	_frame = FRAME.instantiate() as Node3D
	add_child(_frame)
	_visor = _lamp(Vector3(0, .20, .45), Color(1, .66, .29), 1.35)
	_jets = _lamp(Vector3(0, -.69, .02), Color(1, .49, .18), 1.85)
	reset()


func _lamp(offset: Vector3, tint: Color, radius: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = offset
	light.light_color = tint
	light.omni_range = radius
	light.light_size = .17
	light.shadow_enabled = false
	_frame.add_child(light)
	return light


func reset() -> void:
	_station = 0
	_phase = 0.0
	_flash = 0.0
	_thrust = 0.0
	_idle()
	global_position = Vector3(START.x, HEIGHT, -START.y)
	var facing: Vector2 = _game.plan() - START
	rotation = Vector3(0, atan2(facing.x, -facing.y), 0)
	_frame.rotation = Vector3.ZERO
	_visor.light_energy = .095
	_jets.light_energy = .67


func _here() -> Vector2:
	return Vector2(global_position.x, -global_position.z)


func _idle() -> void:
	recalling = false
	_route.clear()
	_next = 0
	_retry = 0.0


func _path_to(cell: Vector2i) -> void:
	_destination = cell
	var start: Vector2i = _game._nearest_cell(_here())
	_route = _grid.get_point_path(start, cell)
	# During pursuit, avoid stepping backwards to the rounded start cell.
	_next = 1 if _route.size() > 1 else 0
	_retry = REPATH


func _clear(cell: Vector2i) -> bool:
	return _grid.region.has_point(cell) and not _grid.is_point_solid(cell)


func _station_cell(room: int) -> Vector2i:
	# Stand to one side of the first pile, away from the broom and the eye line.
	var first := room * 6
	var anchor: Vector2 = _game.points[first]
	var base: Vector2i = _game._nearest_cell(anchor)
	var best := base
	var score := -INF
	for i in range(16):
		var offset := Vector2.RIGHT.rotated(i * TAU / 16.0)
		var cell := base + Vector2i((offset * 5.0).round())
		if not _clear(cell):
			continue
		# Reject the other side of a partition, even when it is close in plan.
		var passage := true
		for j in range(1, 5):
			var test := Vector2i(Vector2(base).lerp(Vector2(cell), j * .2).round())
			if not _clear(test):
				passage = false
				break
		if not passage:
			continue
		var point := _grid.get_point_position(cell)
		var clearance := 1.55
		for k in range(first, mini(first + 6, _game.points.size())):
			clearance = minf(clearance, point.distance_to(_game.points[k]))
		# Leave the pauldrons space to swing as the player walks past.
		for dir in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not _clear(cell + dir * 2):
				clearance -= .44
		if clearance > score:
			best = cell
			score = clearance
	return best


func _near(p: Vector2, distance: float) -> bool:
	var at := _here()
	if at.distance_squared_to(p) > distance * distance:
		return false
	# A station through a wall is still a flight away.
	var steps := ceili(at.distance_to(p) / .125)
	for j in range(1, steps - 2):
		var aim := at.lerp(p, float(j) / steps)
		var cell := Vector2i(((aim - _grid.offset) / _grid.cell_size).round())
		if not _clear(cell):
			return false
	return true


func recall() -> void:
	var player: Vector2 = _game.plan()
	if _near(player, STOP):
		_idle()
		return
	recalling = true
	_path_to(_game._nearest_cell(player))


func paid() -> void:
	_flash = 1.0


func _advance(delta: float) -> void:
	var budget := delta * SPEED
	var position_2d := _here()
	while moving and budget > 0.0:
		var target := _route[_next]
		var length := position_2d.distance_to(target)
		if length > budget:
			position_2d = position_2d.move_toward(target, budget)
			break
		position_2d = target
		budget -= length
		_next += 1
	global_position = Vector3(position_2d.x, HEIGHT, -position_2d.y)


func tick(delta: float) -> void:
	var player: Vector2 = _game.plan()
	var cargo: int = _game.book.trash + _game.book.scrap
	var unlocked: int = _game.book.unlocked
	_retry = maxf(0.0, _retry - delta)
	# Keep the previous station accessible until the last load is settled.
	if unlocked != _station and cargo == 0 and _retry == 0.0:
		_idle()
		_path_to(_station_cell(unlocked))
		if not _route.is_empty():
			_station = unlocked
	var full: bool = _game.book.levels[3] >= 4 and cargo >= _game.book.capacity()
	if full and not recalling and not _near(player, STOP + .23):
		recall()
	if recalling:
		if _near(player, STOP):
			_idle()
		elif _retry == 0.0:
			var goal: Vector2i = _game._nearest_cell(player)
			if not moving or goal != _destination:
				_path_to(goal)
			else:
				_retry = REPATH
	_advance(delta)
	_phase += delta
	_flash = maxf(0.0, _flash - delta * 2.1)
	var pulse := _flash * _flash
	_thrust = lerpf(_thrust, 1.0 if moving else 0.0, 1.0 - exp(-6.0 * delta))
	global_position.y = HEIGHT + .039 * sin(2.24 * _phase) + .009 * sin(4.65 * _phase)
	var facing := player - _here()
	if facing.length_squared() > .025:
		rotation.y = lerp_angle(rotation.y, atan2(facing.x, -facing.y), 1.0 - exp(-7.0 * delta))
	_frame.rotation.x = .013 * sin(1.95 * _phase) + .046 * _thrust
	_frame.rotation.z = .018 * sin(1.69 * _phase)
	_visor.light_energy = .095 + 2.6 * pulse + .015 * sin(2.4 * _phase)
	_jets.light_energy = .67 + .31 * _thrust + .83 * pulse + .047 * sin(8.7 * _phase)
