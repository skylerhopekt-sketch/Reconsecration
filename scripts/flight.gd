extends Node3D
## Warden shares the player's walkable grid. Navigation uses (world X, -world Z).
## The origin stays at the floating helm so interaction rays follow the drone.

const FRAME: PackedScene = preload("res://assets/warden.glb")
const START := Vector2(1.40, 4.20)
const HEIGHT := 1.43
const SPEED := 6.0

var _game
var _grid: AStarGrid2D
var _frame: Node3D
var _visor: OmniLight3D
var _jets: OmniLight3D
var _route := PackedVector2Array()
var _next := 0
var _flash := 0.0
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


# A contract specifies a fixed post. The route is chosen once per order.
# Neither the player's location nor their cargo can change it in flight.
func reset() -> void:
	_route.clear()
	_next = 0
	_flash = 0.0
	_take_post()
	_visor.light_energy = .095
	_jets.light_energy = .67


func _post(room: int) -> Vector2:
	if room == 0:
		return START
	return _grid.get_point_position(_station_cell(room))


func _take_post() -> void:
	var room: int = _game.book.station
	var seat := _post(room)
	global_position = Vector3(seat.x, HEIGHT, -seat.y)
	var face: Vector2 = (Vector2(0, 2) if room == 0 else _game.points[room * 6]) - seat
	rotation = Vector3(0, atan2(face.x, -face.y), 0)


func dispatch(room: int) -> bool:
	if moving or room < 0 or room >= _game.book.rooms.size() or room == _game.book.station:
		return false
	var here := Vector2(global_position.x, -global_position.z)
	var route := _grid.get_point_path(_game._nearest_cell(here), _game._nearest_cell(_post(room)))
	if route.is_empty() or not _game.book.assign_station(room):
		return false
	_route = route
	_next = 0
	return true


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
		if _game.area_at(point) != room:
			continue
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


func paid() -> void:
	_flash = 1.0


func _advance(delta: float) -> void:
	var budget := delta * SPEED
	var position_2d := Vector2(global_position.x, -global_position.z)
	while moving and budget > 0.0:
		var target := _route[_next]
		var length := position_2d.distance_to(target)
		if length > budget:
			position_2d = position_2d.move_toward(target, budget)
			break
		position_2d = target
		budget -= length
		_next += 1
	if moving:
		var direction := _route[_next] - position_2d
		global_position = Vector3(position_2d.x, HEIGHT, -position_2d.y)
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, -direction.y), 1.0 - exp(-9.0 * delta))
	else:
		_take_post()


func tick(delta: float) -> void:
	if moving:
		_advance(delta)
	_flash = maxf(0.0, _flash - delta * 2.1)
	_visor.light_energy = .095 + 2.6 * _flash * _flash
	_jets.light_energy = .98 if moving else .67
