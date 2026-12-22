extends Node3D
## Eight interior pairs use the keyring. The south portal and the gallery's
## outside landing are unkeyed. Each threshold is measured in its own plan.
const PortalWood := preload("res://scripts/portal_wood.gd")
const Levels := preload("res://scripts/levels.gd")
const SOUTH := 8
const GALLERY := 9

const REACH := 2.55
const TRAVEL := 1.15
const HALF_WIDTH := 1.30
const SECONDS := .67

class Door:
	var frame := Node3D.new()
	var center: Vector2
	var across_x: bool
	var leaves: Array[StaticBody3D] = []
	var half_width := HALF_WIDTH
	var travel := TRAVEL
	var exterior := false
	var hold := 0.0
	var opening := false
	var progress := 0.0

	# Distance along the opening and distance through the threshold.
	func offsets(point: Vector2) -> Vector2:
		var delta := (point - center).abs()
		return delta if across_x else Vector2(delta.y, delta.x)

	func place() -> void:
		var offset := smoothstep(0.0, 1.0, progress) * travel
		leaves[0].position.x = -half_width * .5 - offset
		leaves[1].position.x = half_width * .5 + offset

var _game
var _doors: Array[Door] = []
var _barriers: Array[Door] = []


func setup(game) -> void:
	_game = game
	name = "GalleryDoors"
	var leaf := _carve()
	# Centres of the lintels in additions.py and galleries.py, in plan metres.
	for side in [-1, 1]:
		_pair(leaf, Vector2(side * 14.0, 19.35), true)
		_pair(leaf, Vector2(side * 14.0, 15.65), true)
		_pair(leaf, Vector2(side * 19.9, 17.5), false)
		_pair(leaf, Vector2(side * 18.7, 9.2), false)

	var workshop := PortalWood.new()
	_portal(workshop, Vector2(0, -.316), 1.98)
	_portal(workshop, Vector2(Levels.STRIDE - 10.0, 3.68), 1.08)


func _portal(workshop: PortalWood, point: Vector2, width: float) -> void:
	var south := _doors.size() == SOUTH
	_pair(workshop.leaf(width), point, true, width)
	var door := _doors.back() as Door
	var casing := MeshInstance3D.new()
	casing.name = "SouthFan" if south else "GalleryCasing"
	casing.mesh = workshop.casing(width, south)
	door.frame.add_child(casing)
	# Cover the fixed timberwork too. A small thrown piece can reach the
	# fanlight, or pass between the moving leaf and the gallery's west wall.
	var head := Vector3(4.1, 2.55, .15) if south else Vector3(2.9, 2.98, .35)
	_fixed(door, Vector3.UP * (3.25 + head.y*.5), head)
	# Reserve the exposed handles on fully open leaves for every route.
	var grid: AStarGrid2D = _game.grid
	for sign_x in [-1.0,1.0]:
		var span := workshop.jamb_width(south, sign_x)
		_fixed(door, Vector3(sign_x*(width+span*.5), 1.625, 0), Vector3(span, 3.25, .305))
		var at := point + Vector2(sign_x*(width-.1),0)
		var margin := Vector2(.43,.48)
		var first := Vector2i(((at-margin)/grid.cell_size).ceil())
		var last := Vector2i(((at+margin)/grid.cell_size).floor())
		grid.fill_solid_region(Rect2i(first,last-first+Vector2i.ONE), true)


func _fixed(door: Door, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.position = center
	body.add_child(collider)
	door.frame.add_child(body)


func _pair(mesh: ArrayMesh, point: Vector2, across_x: bool, width := HALF_WIDTH) -> void:
	var door := Door.new()
	door.center = point
	door.exterior = _doors.size() >= SOUTH
	if door.exterior:
		door.half_width = width
		door.travel = width - .205
	door.across_x = across_x
	door.frame.name = "Threshold%02d" % _doors.size()
	door.frame.position = Levels.point(point)
	door.frame.rotation.y = 0.0 if across_x else PI * .5
	add_child(door.frame)
	for i in range(2):
		var leaf := StaticBody3D.new()
		leaf.name = "West" if i == 0 else "East"
		leaf.rotation.y = i * PI
		door.frame.add_child(leaf)
		var panel := MeshInstance3D.new()
		panel.mesh = mesh
		leaf.add_child(panel)
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(width, 3.25, .184 if door.exterior else .116)
		collider.shape = shape
		collider.position.y = 1.625
		leaf.add_child(collider)
		door.leaves.append(leaf)
	door.place()
	_doors.append(door)
	# Reserve every threshold for the initial placement pass, even on reload.
	_barriers.append(door)


func open_entrances() -> void:
	_game.book.entrances.fill(true)
	reset()


func reset() -> void:
	_barriers.clear()
	for index in range(_doors.size()):
		var door := _doors[index]
		door.hold = 0.0
		if door.exterior:
			door.opening = _game.book.entrances[index - SOUTH]
		else:
			door.opening = not locked(index) and _game.book.opened[index]
		door.progress = 1.0 if door.opening else 0.0
		door.place()
		if not door.opening:
			_barriers.append(door)


func locked(index: int) -> bool:
	return index < SOUTH and not _game.book.keys_held[index]


func is_open(index: int) -> bool:
	return _doors[index].opening


func blocks(point: Vector2) -> bool:
	for door in _barriers:
		var d := door.offsets(point)
		if d.x < door.half_width and d.y < .33:
			return true
	return false


func focus() -> int:
	# Both faces share a target, including the opening between retracted leaves.
	var eyes: Camera3D = _game.eyes
	var from := eyes.global_position
	var aim := -eyes.global_basis.z
	var nearest := REACH
	var result := -1
	for i in range(_doors.size()):
		var door := _doors[i]
		var normal := door.frame.global_basis.z
		var dot := normal.dot(aim)
		if absf(dot) < .04:
			continue
		var depth := normal.dot(door.frame.global_position - from) / dot
		if depth < 0.0 or depth > nearest:
			continue
		var local := door.frame.to_local(from + aim * depth)
		if absf(local.x) > door.half_width or local.y < .16 or local.y > 3.25:
			continue
		var ray := PhysicsRayQueryParameters3D.create(from, from + aim * depth, 1, [_game.player.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and not hit.collider in door.leaves:
			continue
		nearest = depth
		result = i
	return result


func _warden_passage(door: Door) -> bool:
	# A permit sends the Warden along a known route. Open just the doors
	# on that route, giving the leaves enough time to slide clear.
	var drone = _game.warden
	var here := door.offsets(_game.warden_plan())
	if here.x < door.half_width + .55 and here.y < .8:
		return true
	if not drone.moving or here.length_squared() > 49.0:
		return false
	for i in range(drone._next, mini(drone._next + 23, drone._route.size())):
		var d := door.offsets(drone._route[i])
		if d.x < door.half_width and d.y < .22:
			return true
	return false


func _obstruction(door: Door) -> String:
	var player := door.offsets(_game.plan())
	if player.x < door.half_width + .34 and player.y < .46:
		return "Step clear of the threshold"
	if _warden_passage(door):
		return "The Warden needs passage"
	if door.hold > 0 or _game.robots.in_threshold(door):
		return "A robot is in the doorway"
	for piece in _game.loose.motion.nearby(door.center, door.half_width + .35):
		var d := door.offsets(piece.p)
		if d.x < door.half_width and d.y < .33:
			return "Sweep the threshold clear"
	return ""


func interact(index: int) -> void:
	if index < 0 or index != focus():
		return
	if locked(index):
		_game.notify("Locked   ·   %s key required" % _game.book.door_name(index), 1.8)
		return
	var door := _doors[index]
	if door.opening:
		var reason := _obstruction(door)
		if not reason.is_empty():
			_game.notify(reason, 1.3)
			return
	if door.exterior:
		_game.book.entrances[index - SOUTH] = not door.opening
		_game.book.save_game()
	elif not _game.book.set_door(index, not door.opening):
		return
	_target(door, not door.opening)
	_game.play("door", -5.0, .86 if door.opening else 1.07)


func _target(door: Door, opening: bool) -> void:
	door.opening = opening
	if not opening and door not in _barriers:
		_barriers.append(door)
	elif opening and door.progress == 1.0:
		# A second tap or a machine can reverse a close before the next tick.
		_barriers.erase(door)


func robot_passage(next: Vector2) -> bool:
	# An autonomous trip may approach either unkeyed door. A robot waits
	# outside the moving panels until the whole threshold is clear.
	for i in [SOUTH, GALLERY]:
		var door := _doors[i]
		var d := door.offsets(next)
		if d.x <= door.half_width and d.y < .45:
			door.hold = .45
			return door.progress >= 1.0
	return true


func _traffic(index: int, door: Door, dt: float) -> void:
	# An automatic passage leaves the player's saved choice intact. A
	# stalled unit or fallen object keeps the doors from closing over it.
	if _game.book.entrances[index - SOUTH]:
		door.hold = 0.0
		return
	var should_open := door.hold > 0.0 or _warden_passage(door)
	door.hold = maxf(0, door.hold - dt)
	if not should_open and door.progress > 0.0 and not _obstruction(door).is_empty():
		should_open = true
	if should_open != door.opening:
		_target(door, should_open)
		if door.offsets(_game.plan()).length() < 7.0:
			_game.play("door", -8.0, .84 if should_open else 1.04)


func tick(dt: float) -> void:
	for index in range(_doors.size()):
		var door := _doors[index]
		if door.exterior:
			_traffic(index, door, dt)
			if not door.opening and door.progress == 0.0:
				continue
		if locked(index) or (door.opening and door.progress == 1.0):
			continue
		if not door.exterior and not door.opening:
			var player := door.offsets(_game.plan())
			if _warden_passage(door) or (door.progress > 0 and player.x < door.half_width + .34 and player.y < .45):
				if not _game.book.set_door(index, true):
					continue
				door.opening = true
			elif door.progress == 0.0:
				continue
		door.progress = move_toward(door.progress, 1.0 if door.opening else 0.0, dt / SECONDS)
		door.place()
		if door.progress == 1.0:
			_barriers.erase(door)


func _block(st: SurfaceTool, center: Vector3, size: Vector3, twist: float = 0.0) -> void:
	var box := BoxMesh.new()
	box.size = size
	st.append_from(box, 0, Transform3D(Basis(Vector3.BACK, twist), center))


func _frame(st: SurfaceTool, center: Vector3, w: float, h: float, trim: float, depth: float) -> void:
	for side in [-1, 1]:
		_block(st, center + Vector3.RIGHT * ((w - trim) * side * .5), Vector3(trim, h, depth))
		_block(st, center + Vector3.UP * ((h - trim) * side * .5), Vector3(w - 2 * trim, trim, depth))


func _surface(mesh: ArrayMesh, st: SurfaceTool, texture: Texture2D, metal: bool) -> void:
	var finish := StandardMaterial3D.new()
	finish.albedo_texture = texture
	finish.uv1_triplanar = true
	finish.uv1_scale = Vector3(1.4, .72, 1.4)
	finish.metallic = .72 if metal else .0
	finish.roughness = .37 if metal else .64
	finish.albedo_color = Color("fff4d6") if metal else Color("eabfa7")
	st.set_material(finish)
	st.commit(mesh)


func _carve() -> ArrayMesh:
	# One shared leaf with two surfaces. The brass lozenges echo the architrave.
	var mesh := ArrayMesh.new()
	var oak := SurfaceTool.new()
	var brass := SurfaceTool.new()
	oak.begin(Mesh.PRIMITIVE_TRIANGLES)
	brass.begin(Mesh.PRIMITIVE_TRIANGLES)
	_block(oak, Vector3(0, 1.632, 0), Vector3(1.296, 3.216, .061))
	for side in [-1.0, 1.0]:
		_frame(oak, Vector3(0, 1.632, .038 * side), 1.294, 3.216, .145, .019)
		_frame(brass, Vector3(0, 1.632, .048 * side), 1.18, 3.11, .006, .004)
		for panel in [Vector2(.621,.84), Vector2(1.951,1.61), Vector2(2.954,.19)]:
			var c := Vector3(0, panel.x, 0)
			_frame(oak, c + Vector3.BACK * .040 * side, .955, panel.y, .044, .021)
			_frame(brass, c + Vector3.BACK * .046 * side, .876, panel.y - .078, .012, .016)
			_frame(oak, c + Vector3.BACK * .037 * side, .854, panel.y - .10, .021, .014)
		for h in [.621, 1.951]:
			var c := Vector3(0, h, .034 * side)
			_block(brass, c, Vector3(.25, .25, .008), PI * .25)
			_block(oak, c + Vector3.BACK * .006 * side, Vector3(.222,.222,.008), PI * .25)
			_block(brass, c + Vector3.BACK * .011 * side, Vector3(.075,.075,.006), PI * .25)
		# The pull remains proud of the pocket so it can be grasped from either side.
		_block(brass, Vector3(.577, 1.215, .052 * side), Vector3(.098,.463,.012))
		_block(brass, Vector3(.577, .902, .052 * side), Vector3(.084,.084,.012), PI * .25)
		_block(oak, Vector3(.577, .915, .061 * side), Vector3(.021,.021,.008), PI * .25)
		_block(oak, Vector3(.577, .893, .061 * side), Vector3(.011,.03,.008))
		for h in [1.036, 1.394]:
			_block(brass, Vector3(.577, h, .084 * side), Vector3(.039,.032,.060))
		var pull := CylinderMesh.new()
		pull.height = .393
		pull.top_radius = .017
		pull.bottom_radius = .017
		pull.radial_segments = 12
		brass.append_from(pull, 0, Transform3D(Basis.IDENTITY, Vector3(.577, 1.215, .113 * side)))
	_surface(mesh, oak, preload("res://assets/gear/oak.jpg"), false)
	_surface(mesh, brass, preload("res://assets/gear/brass.jpg"), true)
	return mesh
