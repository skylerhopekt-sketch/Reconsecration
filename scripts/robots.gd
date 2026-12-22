extends Node3D
## Floor sweepers prefer local work, then search the rest of the storey.
## A bin remains unpaid until the player unloads it or the machine makes
## a physical delivery to the Warden. Deliveries preserve the last work site.

const Levels := preload("res://scripts/levels.gd")
const CryptPlan := preload("res://scripts/crypt_plan.gd")
const Ledger := preload("res://scripts/ledger.gd")
const REACH := .32
const SEPARATION := .49
const EMPTY := Vector2i(-1, -1)
const DOCK := .6
enum Job { SWEEP, DELIVER, RETURN }
enum Grid { MAIN, CRYPT, CELLAR }


class Unit:
	var body := MeshInstance3D.new()
	var brushes: Array[MeshInstance3D] = []
	var lamp := OmniLight3D.new()
	var lens := StandardMaterial3D.new()
	var p := Vector2.ZERO
	var area := 0
	var goal := EMPTY
	var route := PackedVector2Array()
	var next := 0
	var job := Job.SWEEP
	var resume_at := Vector2.ZERO
	var cooldown := 0.0
	var retry := 0.0

	func release(delay: float) -> void:
		goal = EMPTY
		route.clear()
		next = 0
		retry = delay


var _game
var _units: Array[Unit] = []
var _passenger: Unit
var _landing := Vector2.ZERO
var _nav: AStarGrid2D
var _grids: Dictionary[int, AStarGrid2D] = {}
var _blocked: Array[Vector2i] = []
var held := -1
var carried := MeshInstance3D.new()


func setup(game) -> void:
	_game = game
	name = "Sweepers"
	var body := _chassis()
	var brush := _brush()
	for i in range(Ledger.MAX_ROBOTS):
		var unit := Unit.new()
		unit.body.name = "Sweeper%d" % (i + 1)
		unit.body.mesh = body
		add_child(unit.body)
		for side in [-1, 1]:
			var rotor := MeshInstance3D.new()
			rotor.mesh = brush
			rotor.position = Vector3(side * .147, .018, -.144)
			unit.brushes.append(rotor)
			unit.body.add_child(rotor)
		var eye := MeshInstance3D.new()
		eye.mesh = _cylinder(.021, .019, .021)
		eye.position = Vector3(0, .166, -.148)
		unit.lens.emission_enabled = true
		unit.lens.emission_energy_multiplier = 2.4
		eye.material_override = unit.lens
		unit.body.add_child(eye)
		unit.lamp.position = Vector3(0, .19, -.15)
		unit.lamp.omni_range = .51
		unit.lamp.light_energy = .16
		unit.body.add_child(unit.lamp)
		_units.append(unit)
	_prepare_carried(body)
	reset()


func reset() -> void:
	_cancel_ride()
	held = -1
	carried.hide()
	for unit in _units:
		unit.body.hide()
	for i in _game.book.robots:
		# Save the player's assignment, never a transient spot inside the
		# lift or on a delivery. Two posts can coincide after a robot moves.
		var post: Vector2 = _game.book.robot_posts[i]
		if not post.is_finite() or not _free(_units[i],post):
			post = Vector2((i * 2 - 1) * .66, 2.2)
			if not _free(_units[i],post):
				post.x *= -1
		_station(i,post,_game.area_at(post))


func _prepare_carried(body: ArrayMesh) -> void:
	# Use the fleet's actual chassis. Apply the same near-depth range as the
	# first-person sleeves so a wall cannot cut through a carried machine.
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode shadows_disabled, fog_disabled;
uniform vec4 tint : source_color;
uniform sampler2D grain : source_color, hint_default_white, repeat_enable;
uniform float metal;
uniform float rough;
varying vec3 local;
void vertex() {
	local = VERTEX * 4.;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.);
	POSITION.z = mix(POSITION.z, POSITION.w, .92);
}
void fragment() {
	ALBEDO = tint.rgb * texture(grain, local.xz + local.y).rgb;
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = ALBEDO * .16;
}
"""
	carried.name = "CarriedSweeper"
	carried.mesh = body
	carried.position = Vector3(.19,-.2,-.36)
	carried.scale = Vector3.ONE * .5
	carried.rotation.x = deg_to_rad(26.0)
	carried.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	carried.ignore_occlusion_culling = true
	for i in body.get_surface_count():
		var source := body.surface_get_material(i) as StandardMaterial3D
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("tint", source.albedo_color)
		mat.set_shader_parameter("metal", source.metallic)
		mat.set_shader_parameter("rough", source.roughness)
		if source.albedo_texture:
			mat.set_shader_parameter("grain", source.albedo_texture)
		carried.set_surface_override_material(i, mat)
	_game.eyes.add_child(carried)


func pick_up(index: int) -> bool:
	if held >= 0 or index < 0 or index != focus():
		return false
	if _game.book.hand.x >= 0:
		_game.notify("Free your hand before lifting the robot")
		return false
	_game.equip(Ledger.HAND)
	var unit := _units[index]
	unit.release(0)
	unit.body.hide()
	held = index
	carried.show()
	_game.play("tin2", -8, .86)
	return true


func _grid_for(p: Vector2) -> int:
	if Levels.cellar(p):
		return Grid.CELLAR
	return Grid.CRYPT if Levels.below(p) else Grid.MAIN


func _placement() -> Vector2:
	if held < 0:
		return Vector2.INF
	# Trace the first visible surface. A tabletop, pew, shaft or patch of
	# floor seen through another storey cannot act as a landing pad.
	var eye: Camera3D = _game.eyes
	var from := eye.global_position
	var ray := PhysicsRayQueryParameters3D.create(from, from - eye.global_basis.z * 4.0,
			1, [_game.player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < .96:
		return Vector2.INF
	var p := Levels.plan(hit.position)
	if _grid_for(p) != _grid_for(_game.plan()):
		return Vector2.INF
	if Levels.layer(p) != _game.level or absf(hit.position.y - Levels.surface(p)) > .12:
		return Vector2.INF
	var distance: float = p.distance_to(_game.plan())
	if distance < .45 or distance > 2.5 or not _free(_units[held], p):
		return Vector2.INF
	return p


func can_place() -> bool:
	return _placement().is_finite()


func place() -> bool:
	if held < 0:
		return false
	var p := _placement()
	if not p.is_finite():
		_game.notify("Aim at clear floor within reach", 1.3)
		return false
	var index := held
	held = -1
	carried.hide()
	_station(index, p, _game.area_at(p))
	_game.book.robot_posts[index] = p
	_game.book.save_game()
	_game.play("tin2", -6, .73)
	return true


func _load_count(index: int) -> int:
	return _game.book.bins[Ledger.ROBOT_BIN + index].size()


func activity(i: int) -> String:
	var unit := _units[i]
	if i == held:
		return "Carried"
	if unit == _passenger:
		return "Lift"
	if unit.job != Job.SWEEP:
		if unit.retry > 0.0 or (unit.job == Job.DELIVER and _game.warden.moving):
			return "Waiting"
		return "Hauling" if unit.job == Job.DELIVER else "Returning"
	if _load_count(i) >= _game.book.robot_capacity():
		return "Full"
	if unit.goal == EMPTY:
		return "Idle" if unit.retry > .6 else "Scanning"
	if unit.next >= unit.route.size():
		return "Collecting"
	return "Sweeping"


func status() -> String:
	var labels := PackedStringArray()
	for i in _game.book.robots:
		labels.append("%d · %s %d/%d" % [i+1, activity(i), _load_count(i), _game.book.robot_capacity()])
	return "     ".join(labels)


func in_threshold(door) -> bool:
	for i in _game.book.robots:
		if i == held or _grid_for(_units[i].p) != Grid.MAIN:
			continue
		var gap: Vector2 = door.offsets(_units[i].p)
		if gap.x < door.half_width and gap.y < .4:
			return true
	return false


func point(index: int) -> Vector3:
	if index == held:
		return carried.global_position
	return _units[index].body.global_position + Vector3.UP * .12


func focus() -> int:
	var eyes: Camera3D = _game.eyes
	var best := .98
	var result := -1
	for i in range(_game.book.robots):
		if i == held or _units[i] == _passenger or Levels.layer(_units[i].p) != _game.level:
			continue
		if _grid_for(_units[i].p) != _grid_for(_game.plan()):
			continue
		var d := point(i) - eyes.global_position
		var score := -eyes.global_basis.z.dot(d.normalized())
		if score > best and Vector2(d.x,d.z).length_squared() <= 2.5 * 2.5 and _game._visible_from_here(point(i)):
			best = score
			result = i
	return result


func _free(unit: Unit, p: Vector2) -> bool:
	if not _game.loose._clear(p):
		return false
	if _passenger and _passenger != unit and _landing.distance_squared_to(p) < SEPARATION * SEPARATION:
		return false
	for other in _units:
		if other != unit and other.body.visible and other.p.distance_squared_to(p) < SEPARATION * SEPARATION:
			return false
	return true


func _place(unit: Unit) -> void:
	unit.area = _game.area_at(unit.p)
	var height := float(_game.layout["piles"][unit.area * 6][2]) - .015
	unit.body.position = Levels.point(unit.p, height)


func _station(index: int, at: Vector2, area: int) -> void:
	var unit := _units[index]
	if unit == _passenger:
		_cancel_ride()
	unit.job = Job.SWEEP
	unit.body.show()
	unit.area = area
	unit.p = at
	# A brief stop on recall leaves time to take items by hand.
	var full := _load_count(index) >= int(_game.book.robot_capacity())
	unit.release(2.0 if full else 0.0)
	unit.cooldown = _game.book.robot_interval()
	_place(unit)
	_signal_lamp(unit, full)


func deploy(index: int) -> bool:
	if index < 0 or index >= _game.book.robots or index == held:
		return false
	var here: Vector2 = _game.plan()
	if _grid_for(here) != Grid.MAIN:
		return false
	var unit := _units[index]
	var previous := unit.area
	unit.area = _game.area_at(here)
	var front := Vector2(-sin(_game.player.rotation.y), cos(_game.player.rotation.y))
	# A recall should put the lid within reach, on the player's side of a wall.
	for distance: float in [.95, .66, .40, 0.0]:
		for i in range(12):
			var angle := (1 if i % 2 else -1) * ceili(i / 2.0) * TAU / 12.0
			var p := here + front.rotated(angle) * distance
			if _game.area_at(p) != unit.area or not _free(unit, p):
				continue
			var clear := true
			for k in range(1, 6):
				var step := here.lerp(p, k / 6.0)
				if not _game.loose._clear(step) or _game.area_at(step) != unit.area:
					clear = false
					break
			if clear:
				_station(index, p, unit.area)
				return true
	unit.area = previous
	if not unit.body.visible:
		_station(index, here, _game.area_at(here))
		return true
	_game.notify("Find a clear patch of floor", 1.5)
	return false


func _eligible(unit: Unit, piece) -> bool:
	if not piece or not piece.mesh.visible or Levels.layer(piece.p) != Levels.layer(unit.p):
		return false
	if _grid_for(piece.p) != _grid_for(unit.p):
		return false
	if piece.mesh.position.y - Levels.surface(piece.p) > .08:
		return false
	if _game.book.sack_heads.has(piece.id) or _game.loose.is_decor(piece.id):
		return false
	for other in _units:
		if other != unit and other.body.visible and other.goal == piece.id:
			return false
	return true


func _start_cell(unit: Unit) -> Vector2i:
	# Two sweepers meeting nose to nose can snap to overlapping grid cells.
	# Leave via the nearest free cell on this side of the other machine.
	var base := _cell(unit.p)
	var best := base
	var distance := .42
	for x in range(-2, 3):
		for y in range(-2, 3):
			var cell := base + Vector2i(x, y)
			var p := Vector2(cell) * _nav.cell_size
			var d := p.distance_to(unit.p)
			if d < distance and _free(unit, p) and _free(unit, unit.p.lerp(p, .5)):
				best = cell
				distance = d
	return best


func _cell(p: Vector2) -> Vector2i:
	if _grid_for(p) == Grid.MAIN:
		return _game._nearest_cell(p)
	# A piece against a tomb or cave wall can round onto a solid cell.
	var base := Vector2i((p / _nav.cell_size).round())
	if _nav.is_in_boundsv(base) and not _nav.is_point_solid(base):
		return base
	var best := base
	var distance := REACH
	for dx in range(-1,2):
		for dy in range(-1,2):
			var cell := base + Vector2i(dx,dy)
			var d := p.distance_to(Vector2(cell)*_nav.cell_size)
			if d < distance and _nav.is_in_boundsv(cell) and not _nav.is_point_solid(cell):
				best = cell
				distance = d
	return best


func _prepare_routes(unit: Unit) -> void:
	# Walls and furniture are static. Give the machines a private copy
	# so a parked unit never blocks the player grid or Warden navigation.
	for cell in _blocked:
		_nav.set_point_solid(cell, false)
	_blocked.clear()
	var floor_grid := _grid_for(unit.p)
	var grid: AStarGrid2D = _game.grid
	if not _grids.has(floor_grid):
		_nav = AStarGrid2D.new()
		_nav.region = grid.region
		_nav.cell_size = grid.cell_size
		if floor_grid != Grid.MAIN:
			var start := Levels.CELLAR_BOUNDS.position
			var end := Levels.CELLAR_BOUNDS.end
			if floor_grid == Grid.CRYPT:
				start = Vector2(-CryptPlan.LONG_WALL,-CryptPlan.SOUTH-CryptPlan.OFFSET)
				end = Vector2(CryptPlan.LONG_WALL,-36.-CryptPlan.OFFSET)
			var first := Vector2i((start/grid.cell_size).floor())
			_nav.region = Rect2i(first, Vector2i((end/grid.cell_size).ceil())-first+Vector2i.ONE)
		_nav.diagonal_mode = grid.diagonal_mode
		_nav.default_compute_heuristic = grid.default_compute_heuristic
		_nav.default_estimate_heuristic = grid.default_estimate_heuristic
		_nav.update()
		for x in range(_nav.region.position.x,_nav.region.end.x):
			for y in range(_nav.region.position.y,_nav.region.end.y):
				var cell := Vector2i(x,y)
				var blocked: bool
				match floor_grid:
					Grid.CRYPT: blocked = not CryptPlan.clear(Vector2(cell)*grid.cell_size)
					Grid.CELLAR: blocked = not Levels.cellar_clear(Vector2(cell)*grid.cell_size)
					_: blocked = grid.is_point_solid(cell)
				if blocked:
					_nav.set_point_solid(cell)
		_grids[floor_grid] = _nav
	_nav = _grids[floor_grid]
	for door in _game.doors._barriers:
		if floor_grid != Grid.MAIN or door.exterior:
			continue # Unkeyed gates admit a sweeper on approach.
		var half := Vector2(door.half_width,.33)
		_obstacle(door.center, half if door.across_x else Vector2(half.y,half.x))
	if _passenger and _passenger != unit:
		_obstacle(_landing, Vector2.ONE * (SEPARATION+.04), true)
	for other in _units:
		if other != unit and other.body.visible:
			_obstacle(other.p, Vector2.ONE * (SEPARATION+.04), true)


func _obstacle(at: Vector2, half: Vector2, round_body := false) -> void:
	var start := Vector2i(((at-half) / _nav.cell_size).ceil())
	var end := Vector2i(((at+half) / _nav.cell_size).floor())
	for x in range(start.x, end.x+1):
		for y in range(start.y, end.y+1):
			var cell := Vector2i(x,y)
			if not _nav.is_in_boundsv(cell) or _nav.is_point_solid(cell):
				continue
			if round_body and (Vector2(cell)*_nav.cell_size).distance_to(at) > half.x:
				continue
			_nav.set_point_solid(cell)
			_blocked.append(cell)


func _search(unit: Unit) -> void:
	# Spend the pickup interval making a pass across nearby debris. A piece
	# directly under the intake is still eligible if it is the last one.
	var local := []
	var remote := []
	var stride := minf(3.8, unit.cooldown * _game.book.robot_speed() * .7)
	for piece in _game.loose.motion._all.values():
		if not _eligible(unit, piece):
			continue
		var distance := unit.p.distance_to(piece.p)
		var room: int = _game.area_at(piece.p)
		if room == unit.area:
			local.append([absf(distance - stride),piece])
		else:
			remote.append([distance,piece])
	if local.is_empty() and remote.is_empty():
		unit.release(1.8)
		return
	_prepare_routes(unit)
	var start := _start_cell(unit)
	_nav.set_point_solid(start,false)
	for choices: Array in [local, remote]:
		choices.sort_custom(func(a,b): return a[0] < b[0])
		# Probe other rooms once per scan if a closed door cuts them off.
		# Re-evaluate when the doors open or the other robot moves.
		var cut_off := {}
		for choice in choices:
			var piece = choice[1]
			var room: int = _game.area_at(piece.p)
			if cut_off.has(room) or not _free(unit, piece.p):
				continue
			var end := _cell(piece.p) if _grid_for(piece.p) != Grid.MAIN else Vector2i((piece.p / _nav.cell_size).round())
			if not _nav.is_in_boundsv(end) or _nav.is_point_solid(end):
				continue
			var path := _nav.get_point_path(start, end)
			if path.is_empty():
				if room != unit.area:
					cut_off[room] = true
				continue
			unit.route = path
			unit.next = 0
			unit.goal = piece.id
			return
	unit.release(1.8)


func _move(unit: Unit, destination: Vector2, stop: float, dt: float) -> bool:
	var budget: float = dt * _game.book.robot_speed()
	while budget > 0.0 and unit.next < unit.route.size() and unit.p.distance_to(destination) > stop:
		var next := unit.route[unit.next]
		var direction := next - unit.p
		var updated := unit.p.move_toward(next, budget)
		if _grid_for(updated) == Grid.MAIN and not _game.doors.robot_passage(updated):
			_place(unit)
			return false
		if not _free(unit, updated):
			# The other unit or a moving door has changed the route.
			_place(unit)
			unit.release(.6)
			return false
		if direction.length_squared() > .00001:
			var angle := atan2(-direction.x, direction.y)
			unit.body.rotation.y = lerp_angle(unit.body.rotation.y, angle, 1.0 - exp(-dt*9))
		budget -= direction.length()
		unit.p = updated
		if unit.p == next:
			unit.next += 1
	_place(unit)
	return true


func _advance(unit: Unit, dt: float) -> void:
	var piece = _game.loose.motion._all.get(unit.goal)
	if not _eligible(unit, piece) or unit.route[-1].distance_to(piece.p) > REACH:
		unit.release(.2)
		return
	if not _move(unit, piece.p, .16, dt):
		return
	if unit.p.distance_to(piece.p) <= REACH:
		if unit.p.distance_to(piece.p) <= .16:
			unit.next = unit.route.size()
		if unit.cooldown <= 0.0:
			if _game.book.vacuum(_units.find(unit), unit.goal):
				piece.mesh.hide()
				_game.loose.motion.remove(unit.goal)
				unit.cooldown = _game.book.robot_interval()
				if unit.p.distance_to(_game.plan()) < 5.0:
					_game.play("scrub1", -11, 1.3)
			unit.release(.3)
	elif unit.next == unit.route.size():
		unit.release(.2)


func _signal_lamp(unit: Unit, full: bool) -> void:
	var tint := Color("ff632d") if full else Color("66cabc") if unit.goal != EMPTY else Color("eda448")
	if unit.lamp.light_color != tint:
		unit.lens.albedo_color = tint
		unit.lens.emission = tint
		unit.lamp.light_color = tint


func _at_post(unit: Unit) -> bool:
	if _game.warden.moving or _game.book.voyage.away() or unit.p.distance_to(_game.warden_plan()) > DOCK:
		return false
	var ray := PhysicsRayQueryParameters3D.create(unit.body.global_position + .18 * Vector3.UP,
			_game.warden.global_position, 1, [_game.player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _handoff(unit: Unit, index: int) -> void:
	var sites := {}
	for id: Vector2i in _game.book.bins[Ledger.ROBOT_BIN + index]:
		sites[id.x] = true
	var gold: int = _game.book.sell_robot(index)
	unit.release(.5)
	if gold <= 0:
		return
	for site in sites:
		_game.size_pile(site, false)
	_game.warden.paid()
	_game.play("sell")
	if _game.book.voyage.away():
		_game._depart(gold)
	else:
		_game.notify("Robot %d   ·   +%d gold" % [index + 1, gold])
	_game._guide()
	if _load_count(index) == 0:
		unit.job = Job.RETURN


func _stop(level: int, index: int) -> Vector2:
	# Leave a lane clear for a second sweeper waiting for the same car.
	return Levels.STOPS[level] + Vector2.UP * (.5 if index == 1 else -.5)


func _cancel_ride() -> void:
	if _passenger:
		_game.lift.cancel_freight()
		_passenger = null


func _board(unit: Unit, index: int, to: int) -> void:
	var exit := _stop(to, index)
	unit.release(.35)
	if _passenger or not _free(unit, exit):
		return
	_landing = exit
	_passenger = unit
	_game.lift.start_freight(Levels.layer(unit.p), to, unit.body, Levels.point(exit, .015))


func ride(delta: float) -> bool:
	if not _passenger:
		return false
	if _game.lift.step_freight(delta):
		_passenger.p = _landing
		_place(_passenger)
		_passenger.release(0)
		_passenger = null
	return true


func _mausoleum(unit: Unit, index: int, below: bool) -> Vector2:
	# Keep one lane for each robot. The work site determines the gate on
	# both legs, even when the Warden moves while a load is in transit.
	var gate: float = _game.catacombs.GATES[0 if unit.resume_at.x < 0 else 1]
	return Vector2(gate + (-.5 if index == 0 else .5), -37.5-CryptPlan.OFFSET if below else -35.5)


func _hatch(index: int, cellar: bool) -> Vector2:
	# Separate arrival lanes let two loaded units cross in opposite directions.
	var landing: Vector2 = _game.cellar.EXIT_PLAN if cellar else _game.cellar.HATCH_PLAN
	return landing + Vector2(.4 if index == 1 else -.4, 0)


func _cross_gate(unit: Unit, exit: Vector2) -> void:
	# Only the short passage between grids uses a transition. The cellar
	# hatch is public. The mausoleum still requires the Grave Robber’s Key.
	unit.release(_game.catacombs.CROSSING)
	if (Levels.below(unit.p) or Levels.below(exit)) and not _game.catacombs.unlocked():
		return
	if not _free(unit, exit):
		return
	unit.p = exit
	_place(unit)
	unit.body.reset_physics_interpolation()


func _travel(unit: Unit, index: int, delta: float) -> void:
	var selling := unit.job == Job.DELIVER
	if selling:
		if _load_count(index) == 0:
			# The player took the last item in transit.
			unit.job = Job.RETURN
			unit.release(0)
			return
		if _game.warden.moving or _game.book.voyage.away():
			unit.release(.3)
			return
		if _at_post(unit):
			_handoff(unit, index)
			return
	var target: Vector2 = _game.warden_plan() if selling else unit.resume_at
	var here := Levels.layer(unit.p)
	var there := Levels.layer(target)
	var below := Levels.below(unit.p)
	var cellar := Levels.cellar(unit.p)
	if cellar != Levels.cellar(target):
		target = _hatch(index, cellar)
		if unit.p.distance_to(target) < .21:
			_cross_gate(unit, _hatch(index, not cellar))
			return
	elif below != Levels.below(target):
		target = _mausoleum(unit, index, below)
		if unit.p.distance_to(target) < .21:
			_cross_gate(unit, _mausoleum(unit, index, not below))
			return
	elif here != there:
		target = _stop(here, index)
		if unit.p.distance_to(target) < .21:
			_board(unit, index, there)
			return
	elif not selling and unit.p.distance_to(target) < DOCK:
		unit.job = Job.SWEEP
		unit.release(0)
		return

	# Cache the route while the post is stationary. A closing door or
	# another sweeper makes _move release it for a fresh attempt.
	if unit.next >= unit.route.size():
		_prepare_routes(unit)
		var start := _start_cell(unit)
		var end := _cell(target)
		_nav.set_point_solid(start, false)
		unit.route = _nav.get_point_path(start, end)
		unit.next = 0
		if unit.route.is_empty():
			unit.release(1.25)
			return
	_move(unit, target, .1, delta)


func tick(delta: float) -> void:
	var riding := _passenger
	ride(delta)
	var capacity: int = _game.book.robot_capacity()
	for i in range(_game.book.robots):
		if i == held:
			continue
		var unit := _units[i]
		unit.cooldown = clampf(unit.cooldown - delta, 0, _game.book.robot_interval())
		unit.retry = maxf(0, unit.retry - delta)
		if unit == riding:
			continue
		if unit.retry <= 0.0:
			if unit.job == Job.SWEEP:
				var count := _load_count(i)
				if count < capacity and unit.goal == EMPTY:
					_search(unit)
				# Also deliver a partial load once this floor runs out of work.
				if count >= capacity or (count > 0 and unit.goal == EMPTY):
					unit.resume_at = unit.p
					unit.job = Job.DELIVER
					unit.release(0)
			if unit.job != Job.SWEEP:
				_travel(unit, i, delta)
			elif unit.goal != EMPTY:
				_advance(unit, delta)
		if unit.goal != EMPTY:
			unit.brushes[0].rotate_y(delta * 10.0)
			unit.brushes[1].rotate_y(-delta * 10.0)
		_signal_lamp(unit, _load_count(i) >= capacity)


# Static details are batched by finish and shared between both machines.
func _cylinder(radius: float, height: float, top: float = -1) -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.bottom_radius = radius
	cylinder.top_radius = radius if top < 0 else top
	cylinder.height = height
	cylinder.radial_segments = 40 if radius > .06 else 10
	cylinder.rings = 0
	return cylinder


func _disc(st: SurfaceTool, radius: float, y: float, height: float, top: float = -1) -> void:
	st.append_from(_cylinder(radius, height, top), 0, Transform3D(Basis.IDENTITY, Vector3.UP * y))


func _box(st: SurfaceTool, p: Vector3, size: Vector3, rotation := 0.0) -> void:
	var box := BoxMesh.new()
	box.size = size
	st.append_from(box, 0, Transform3D(Basis(Vector3.UP, rotation), p))


func _finish(st: SurfaceTool, mesh: ArrayMesh, tint: Color, metal: float, texture: Texture2D = null) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = metal
	mat.roughness = .68 - metal * .32
	mat.albedo_texture = texture
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 4.0
	st.set_material(mat)
	st.commit(mesh)
	st.clear()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


func _chassis() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Rubber bumper, recessed drive wheels and inlet.
	_disc(st, .194, .056, .055)
	_disc(st, .223, .079, .042)
	_disc(st, .218, .105, .013)
	for side in [-1, 1]:
		_box(st, Vector3(side*.13, .022, .042), Vector3(.038, .044, .108))
	_box(st, Vector3(0, .033, -.186), Vector3(.184, .031, .036))
	_finish(st, mesh, Color("282629"), .08)
	# Iron drum with a fitted lid and a small viewing port.
	_disc(st, .218, .121, .03, .20)
	_disc(st, .159, .143, .01)
	_disc(st, .096, .152, .009)
	_box(st, Vector3(0, .153, -.148), Vector3(.064, .026, .048))
	_finish(st, mesh, Color("5c6260"), .67, preload("res://assets/gear/upholstery.jpg"))
	_disc(st, .193, .1365, .012, .184)
	_disc(st, .086, .156, .009, .081)
	for i in range(4):
		var angle := i*PI*.5
		var at := Vector3(0,.164,.05).rotated(Vector3.UP, angle)
		_box(st, at, Vector3(.027, .006, .024), angle+PI*.25)
	_finish(st, mesh, Color("d9c8a2"), .1)
	_disc(st, .2235, .096, .006)
	_disc(st, .213, .118, .007)
	_disc(st, .098, .149, .008)
	# Brass cross and four flared arms on the enamel centre.
	_box(st, Vector3(0,.164,0),Vector3(.024,.008,.125))
	_box(st, Vector3(0,.164,0),Vector3(.125,.008,.024))
	for i in range(4):
		var angle := i * PI * .5
		_box(st, Vector3(0,.166,.061).rotated(Vector3.UP,angle), Vector3(.041,.008,.013),angle)
	for i in range(16):
		var angle := i * TAU / 16.0 + .19635
		var pos := Vector3(sin(angle)*.172, .145, cos(angle)*.172)
		st.append_from(_cylinder(.006, .009, .004), 0, Transform3D(Basis.IDENTITY, pos))
	_finish(st, mesh, Color("ffdea2"), .76, preload("res://assets/gear/brass.jpg"))
	for i in range(-5,6):
		_box(st, Vector3(i * .012, .149, .124), Vector3(.006, .004, .036))
	_finish(st, mesh, Color("171719"), .12)
	return mesh


func _brush() -> ArrayMesh:
	var st := SurfaceTool.new()
	var mesh := ArrayMesh.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(9):
		var angle := i * TAU / 9.0
		for k in range(-1,2):
			var a := angle + .06*k
			_box(st, Vector3(0, 0, .058).rotated(Vector3.UP, a), Vector3(.004,.014,.09), a+.17)
	_finish(st, mesh, Color("6f5e44"), .08)
	_disc(st, .031, .009, .025, .021)
	_finish(st, mesh, Color("c99b55"), .69)
	return mesh
