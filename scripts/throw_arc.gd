extends RefCounted
## Swept ballistics between the player's hand and the floor contact solver.
## Keep the launch deck even when the apex crosses the floor above it.
const Levels := preload("res://scripts/levels.gd")

var body
var _query := PhysicsShapeQueryParameters3D.new()
var _position: Vector3
var _speed: Vector3
var _radius: float
var _face: Basis
var _grip: Transform3D
var _age := 0.0
var _bounce := true


static func plan(v: Vector3, floor_id: int) -> Vector2:
	if floor_id < 0:
		return Vector2(v.x, -v.z - Levels.VAULT_OFFSET)
	return Vector2(v.x + Levels.STRIDE * floor_id, -v.z)


func _init(piece, game) -> void:
	body = piece
	var sphere := SphereShape3D.new()
	_radius = clampf(body.radius * .78, .055, .205)
	sphere.radius = _radius
	_query.shape = sphere
	_query.collision_mask = 1
	_query.exclude = [game.player.get_rid()]
	var eye: Camera3D = game.eyes
	# Sweep out from the eye so the release cannot start past a nearby wall.
	_position = eye.global_position
	_travel(game.get_world_3d().direct_space_state, eye.global_basis * Vector3(.09, -.115, -.52))
	var held: MeshInstance3D = game.carried
	_grip = Transform3D(body.mesh.basis, _position)
	if is_instance_valid(held):
		var center := held.to_global(held.get_aabb().get_center())
		if center.distance_to(eye.global_position) < .95:
			_grip = Transform3D(held.global_basis, center)
	var force := 7.8 / pow(body.mass, .26)
	_speed = -eye.global_basis.z * force + Vector3.UP * 1.35 + game.player.velocity * .35
	body.spin = 5.3 / sqrt(body.mass)
	_face = body.mesh.basis
	body.mesh.visible = true
	_show()


func _show() -> void:
	var tilt := sin(_age * 10.0) * minf(_age * 5., .85)
	var basis := Basis(Vector3.UP, body.yaw) * Basis(Vector3.RIGHT, tilt) * _face
	# Motion starts on the click. In the first few frames let the mesh follow
	# the glove out of its close-up pose, rotating around its own centre.
	var pose := Transform3D(basis, _position)
	if _age < .095:
		pose = _grip.interpolate_with(pose, smoothstep(0., .095, _age))
	pose.origin -= pose.basis * body.mesh.get_aabb().get_center()
	body.mesh.transform = pose


# Sweep a sphere against the actual doors, furniture, walls and paving.
func _travel(space: PhysicsDirectSpaceState3D, move: Vector3) -> Vector3:
	_query.transform = Transform3D(Basis.IDENTITY, _position)
	_query.motion = move
	var hit := space.cast_motion(_query)
	if hit[0] >= 1.0:
		_position += move
		return Vector3.ZERO
	_query.motion = Vector3.ZERO
	var touch := _position + move * hit[1] + move.normalized() * .002
	_query.transform = Transform3D(Basis.IDENTITY, touch)
	var info := space.get_rest_info(_query)
	_position += move * hit[0]
	return info.get("normal", -move.normalized())


func step(game, dt: float) -> bool:
	_age += dt
	_speed.y -= 16.0 * dt
	var old := _position
	var normal := _travel(game.get_world_3d().direct_space_state, _speed * dt)
	var under := Levels.below(body.p) or Levels.cellar(body.p)
	var p := plan(_position, -1 if under else Levels.layer(body.p))
	var safe: bool = game.loose._clear(p) and game.book._valid_pose(Vector3(p.x,p.y,0.0))
	# Never throw over a perimeter or a closed door. A low pew may still be
	# cleared in an arc. Keep the last reachable point for a blocked landing.
	if safe:
		body.p = p
	elif p.distance_to(body.p) > 1.6 or (not under and game.doors.blocks(p)):
		_position = old
		normal = Vector3(-_speed.x, 0, -_speed.z).normalized()
	var base := Levels.surface(body.p)
	if _position.y < base + _radius:
		_position.y = base + _radius
		normal = Vector3.UP
	body.yaw = wrapf(body.yaw + body.spin * dt, -PI, PI)
	if normal != Vector3.ZERO and _speed.dot(normal) < 0.0:
		var impact := -_speed.dot(normal)
		game.loose.motion._contact(body, impact)
		var floor_hit := normal.y > .65
		if floor_hit and (not _bounce or impact < 2.0 or not safe):
			_speed *= .48 if safe else .0
			return true
		if floor_hit:
			_bounce = false
		_speed = _speed.slide(normal) * .67 + normal * impact * (.29 if body.hard else .14)
		_position += normal * .004
		body.spin *= .63
	_show()
	return _age > 2.3


func land() -> void:
	body.velocity = Vector2(_speed.x, -_speed.z)
	body.mesh.basis = _face
