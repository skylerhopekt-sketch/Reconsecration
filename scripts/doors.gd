extends Node3D
## Paired pocket doors sit inside the gallery partitions. The keyring controls
## access. Once found, a key works from either side once unlocked.

const REACH := 2.55
const TRAVEL := 1.15
const HALF_WIDTH := 1.30
const SECONDS := .67

class Door:
	var frame := Node3D.new()
	var center: Vector2
	var across_x: bool
	var leaves: Array[StaticBody3D] = []
	var opening := false
	var progress := 0.0

	# Distance along the opening and distance through the threshold.
	func offsets(point: Vector2) -> Vector2:
		var delta := (point - center).abs()
		return delta if across_x else Vector2(delta.y, delta.x)

	func place() -> void:
		var travel := smoothstep(0.0, 1.0, progress) * TRAVEL
		leaves[0].position.x = -HALF_WIDTH * .5 - travel
		leaves[1].position.x = HALF_WIDTH * .5 + travel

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


func _pair(mesh: ArrayMesh, point: Vector2, across_x: bool) -> void:
	var door := Door.new()
	door.center = point
	door.across_x = across_x
	door.frame.name = "Threshold%02d" % _doors.size()
	door.frame.position = Vector3(point.x, 0, -point.y)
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
		shape.size = Vector3(HALF_WIDTH, 3.25, .116)
		collider.shape = shape
		collider.position.y = 1.625
		leaf.add_child(collider)
		door.leaves.append(leaf)
	door.place()
	_doors.append(door)
	# Reserve every threshold for the initial placement pass, even on reload.
	_barriers.append(door)


func reset() -> void:
	_barriers.clear()
	for index in range(_doors.size()):
		var door := _doors[index]
		door.opening = not locked(index) and _game.book.opened[index]
		door.progress = 1.0 if door.opening else 0.0
		door.place()
		if not door.opening:
			_barriers.append(door)


func locked(index: int) -> bool:
	return not _game.book.keys_held[index]


func is_open(index: int) -> bool:
	return _doors[index].opening


func blocks(point: Vector2) -> bool:
	for door in _barriers:
		var d := door.offsets(point)
		if d.x < HALF_WIDTH and d.y < .33:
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
		if absf(local.x) > HALF_WIDTH or local.y < .16 or local.y > 3.25:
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
	if here.x < 1.85 and here.y < .8:
		return true
	if not drone.moving or here.length_squared() > 49.0:
		return false
	for i in range(drone._next, mini(drone._next + 23, drone._route.size())):
		var d := door.offsets(drone._route[i])
		if d.x < HALF_WIDTH and d.y < .22:
			return true
	return false


func _obstruction(door: Door) -> String:
	var player := door.offsets(_game.plan())
	if player.x < 1.64 and player.y < .46:
		return "Step clear of the threshold"
	if _warden_passage(door):
		return "The Warden needs passage"
	if _game.robots.in_threshold(door):
		return "A robot is in the doorway"
	for piece in _game.loose.motion.nearby(door.center, 1.65):
		var d := door.offsets(piece.p)
		if d.x < HALF_WIDTH and d.y < .33:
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
	if not _game.book.set_door(index, not door.opening):
		return
	door.opening = not door.opening
	if not door.opening and not door in _barriers:
		_barriers.append(door)
	_game.play("door", -5.0, .86 if door.opening else 1.07)


func tick(dt: float) -> void:
	for index in range(_doors.size()):
		var door := _doors[index]
		if locked(index) or (door.opening and door.progress == 1.0):
			continue
		if not door.opening:
			var player := door.offsets(_game.plan())
			if _warden_passage(door) or (door.progress > 0 and player.x < 1.64 and player.y < .45):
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
