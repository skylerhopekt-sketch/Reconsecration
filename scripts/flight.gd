extends Node3D
## Warden shares the player's walkable grid. Navigation uses (world X, -world Z).
## The origin stays at the floating helm so interaction rays follow the drone.

const Levels := preload("res://scripts/levels.gd")
const FRAME: PackedScene = preload("res://assets/warden.glb")
const NAVE := Vector2(1.40, 4.20)
const HEIGHT := 1.43
const SPEED := 6.0
const CLIMB := 3.0
const TURN_SPEED := PI
const ROUND_TRIP := preload("res://scripts/voyage.gd").ROUND_TRIP

var _game
var _grid: AStarGrid2D
var _frame: Node3D
var _visor: OmniLight3D
var _jets: OmniLight3D
var _route := PackedVector2Array()
var _next := 0
var _flash := 0.0
var _armor: Array[MeshInstance3D] = []
var _targets: Array[TriangleMesh] = []
var _dump := false
var _inbound := false
var _home_yaw := 0.0
var _distance := PackedFloat64Array()
var moving: bool:
	get:
		return _next < _route.size() or (_game != null and _game.book.voyage.away())


func setup(game) -> void:
	_game = game
	_grid = game.grid
	name = "Warden"
	_frame = FRAME.instantiate() as Node3D
	add_child(_frame)
	_armor.assign(_frame.find_children("*","MeshInstance3D",true,false))
	for part in _armor:
		_targets.append(part.mesh.generate_triangle_mesh())
	_visor = _lamp(Vector3(0, .20, .45), Color(1, .66, .29), 1.35)
	_jets = _lamp(Vector3(0, -.69, .02), Color(1, .49, .18), 1.85)
	reset()


# Test the visible armour itself so the gaps between the fins remain usable.
func under_reticle() -> bool:
	return not moving and armor_in_sight()


func armor_in_sight() -> bool:
	if not is_visible_in_tree():
		return false
	var camera: Camera3D = _game.eyes
	for i in _armor.size():
		var part := _armor[i]
		var inv := part.global_transform.affine_inverse()
		var hit := _targets[i].intersect_ray(inv * camera.global_position, inv.basis * -camera.global_basis.z)
		if not hit.is_empty() and _game._visible_from_here(part.to_global(hit.position)):
			return true
	return false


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
	_distance.clear()
	_next = 0
	_flash = 0.0
	_dump = false
	_inbound = false
	_fade(0.0)
	_take_post()
	_visor.light_energy = .095
	_jets.light_energy = .67
	if _game.book.voyage.away():
		_depart()
		# A loaded trip never replays the departure.
		_dump_pose(0.0,true)


func _post(room: int) -> Vector2:
	if room == 0:
		return NAVE
	if room == 11:
		return Levels.Courtyard.WARDEN
	return _grid.get_point_position(_station_cell(room))


func _take_post() -> void:
	_frame.rotation.y = 0.0
	var room: int = _game.book.station
	var seat := _post(room)
	var face: Vector2 = (Vector2(0, 2) if room == 0 else _game.points[room * 6]) - seat
	if room == 11:
		face = Vector2.LEFT
	# Rebuild the exact rest basis. Carrying over the in-flight scale
	# accumulates rounding error over repeated departures and arrivals.
	var heading := Basis(Vector3.UP, atan2(face.x, -face.y))
	global_transform = Transform3D(heading, Vector3(seat.x, HEIGHT, -seat.y))


# Turn the armour, its targeting meshes and its lights together. The post
# remains fixed so watching someone walk past never moves the trading point.
func _watch(delta: float) -> void:
	if _game.level != 0:
		return
	var offset := to_local(_game.player.global_position)
	if Vector2(offset.x, offset.z).length_squared() > .01:
		_frame.rotation.y = rotate_toward(_frame.rotation.y, atan2(offset.x, offset.z), TURN_SPEED * delta)


func _begin_flight() -> void:
	rotation.y += _frame.rotation.y
	_frame.rotation.y = 0.0


func dispatch(room: int) -> bool:
	if moving or room < 0 or room >= Levels.GROUND_ROOMS or room == _game.book.station:
		return false
	var here := Vector2(global_position.x, -global_position.z)
	var route := _grid.get_point_path(_game._nearest_cell(here), _game._nearest_cell(_post(room)))
	if route.is_empty() or not _game.book.assign_station(room):
		return false
	_begin_flight()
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


func _fade(amount: float) -> void:
	visible = amount < 1.0
	for part in _armor:
		part.transparency = amount


func _airway() -> PackedVector2Array:
	# Allow for both turbines and pauldrons at cruising height. Pocket
	# doors monitor _route and open ahead of an authorized flight.
	var grid := AStarGrid2D.new()
	grid.region = _game.GROUND_REGION
	grid.cell_size = _grid.cell_size
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for collider: CollisionShape3D in _game.find_children("*","CollisionShape3D",true,false):
		if not collider.shape is BoxShape3D or _game.doors.is_ancestor_of(collider):
			continue
		var size := (collider.global_basis * (collider.shape as BoxShape3D).size).abs()
		var at := collider.global_position
		if at.y + size.y*.5 <= .8 or at.y - size.y*.5 >= 2.35:
			continue
		var center := Vector2(at.x,-at.z)
		var margin := Vector2(size.x,size.z)*.5 + Vector2.ONE*.82
		var first := Vector2i(((center-margin)/grid.cell_size).ceil())
		var end := Vector2i(((center+margin)/grid.cell_size).floor())+Vector2i.ONE
		grid.fill_solid_region(Rect2i(first,end-first).intersection(grid.region),true)
	var home := Vector2(global_position.x,-global_position.z)
	var sky := Levels.Courtyard.WARDEN
	match _game.book.station:
		# The courtyard post is itself the launch point for indoor flights.
		# Give its own trips a short, clear run toward the graveyard gate.
		11: sky += Vector2(0,-3)
		12: sky = Vector2(0,-30)
		13: sky = Vector2(-17,-30)
		14: sky = Vector2(17,-30)
	# The first post is tucked by a pew. Rise above its arm before
	# turning down the aisle. All other posts have full clearance.
	var start: Vector2i = _game._nearest_cell(home)
	if _game.book.station == 0:
		start = _game._nearest_cell(Vector2(1,4))
	var route := grid.get_point_path(start,_game._nearest_cell(sky))
	if route.is_empty():
		push_error("No Warden flight path from the assigned post")
		return route
	if not route[0].is_equal_approx(home):
		route.insert(0,home)
	return route


func _depart() -> void:
	_begin_flight()
	_dump = true
	_inbound = false
	_home_yaw = rotation.y
	_route = _airway()
	_next = 0
	_distance = PackedFloat64Array([0.0])
	for i in range(1,_route.size()):
		_distance.append(_distance[-1]+_route[i-1].distance_to(_route[i]))


func _dump_pose(delta: float, restored: bool = false) -> void:
	if _route.is_empty():
		hide()
		return
	# Sample the ledger's clock directly so pausing, saving and reloading
	# do not alter the one-minute round trip. Reverse the same air lane.
	var remaining: float = _game.book.voyage.seconds
	if not _inbound and (restored or remaining <= ROUND_TRIP*.5):
		_inbound = true
		_route.reverse()
	var phase := remaining if _inbound else ROUND_TRIP-remaining
	var cruise := _distance[-1]/SPEED
	var ramp := minf(.48,cruise)
	var travel := clampf(phase-.32,0,cruise+ramp)
	var ascent := maxf(0,phase-.32-cruise-ramp)
	if ascent >= CLIMB:
		_next = _route.size()
		if visible:
			_fade(1.0)
		return
	var dim := smoothstep(CLIMB-.95,CLIMB,ascent)
	_fade(dim)
	# Integrate a constant-speed leg with symmetric acceleration ramps.
	var distance := SPEED * (travel-.5*ramp + (maxf(0,ramp-travel)**2
			- maxf(0,travel-cruise)**2)/(2*ramp))
	var j := clampi(_distance.bsearch(distance),1,_distance.size()-1)
	var part := inverse_lerp(_distance[j-1],_distance[j],distance)
	_next = _route.size()-j if _inbound else j
	var p := _route[_next-1].lerp(_route[_next],1.0-part if _inbound else part)
	var heading := _route[mini(_next+2,_route.size()-1)] - _route[_next-1]
	var yaw := atan2(heading.x,-heading.y)
	var lift := smoothstep(.12,.66,phase)
	var pitch := .074*lift*(1.0-smoothstep(0,.55,ascent))
	global_position = Vector3(p.x,HEIGHT+.22*lift+4.0*ascent*ascent,-p.y)
	rotation.y = lerp_angle(_home_yaw,lerp_angle(rotation.y,yaw,1.0-exp(-9.0*delta)),lift)
	rotation.x = pitch
	_jets.light_energy = (.67 + 1.28*lift + .3*sin(phase*17.0)*lift)*(1.0-dim)
	_visor.light_energy = (.095 + 2.6*_flash*_flash)*(1.0-dim)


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
	_flash = maxf(0.0, _flash - delta * 2.1)
	if _game.book.voyage.away():
		if not _dump:
			_depart()
		_dump_pose(delta)
		return
	if _dump:
		reset()
		return
	if moving:
		_advance(delta)
	else:
		_watch(delta)
	_visor.light_energy = .095 + 2.6 * _flash * _flash
	_jets.light_energy = .98 if moving else .67
