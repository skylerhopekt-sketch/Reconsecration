extends RefCounted
## Floor contacts in plan metres. Sleeping props stay in the same spatial
## index as moving props, so targeting and collisions always agree.

const Levels := preload("res://scripts/levels.gd")
const CELL := 1.0
const MAX_RADIUS := .27
const SHOE := .31
const MAX_SPEED := 7.0

class Piece:
	var id: Vector2i
	var mesh: MeshInstance3D
	var p: Vector2
	var yaw: float
	var radius: float
	var mass := 1.0
	var drag := 4.9
	var velocity := Vector2.ZERO
	var spin := 0.0
	var hard: bool
	var on_furniture: bool

var _game
var _loose
var _all: Dictionary[Vector2i, Piece] = {}
var _cells: Dictionary = {}
var _awake: Dictionary[Vector2i, Piece] = {}
var _changed: Dictionary[Vector2i, Piece] = {}
var _quiet := 0.0
var _dirty := false
var _elapsed := 0.0
var _resting := 0.0


func rebuild(game, loose) -> void:
	_game = game
	_loose = loose
	_all.clear()
	_cells.clear()
	_awake.clear()
	_changed.clear()
	_quiet = 0.0
	_dirty = false
	_elapsed = 0.0
	_resting = 0.0
	for i in range(game.points.size()):
		for k in range(loose._offset[i], loose._offset[i + 1]):
			var obj: MeshInstance3D = loose._props[k]
			if not obj.visible:
				continue
			var body := Piece.new()
			body.id = Vector2i(i, k - loose._offset[i])
			body.mesh = obj
			body.p = Levels.plan(obj.position)
			body.yaw = obj.rotation.y
			body.radius = clampf(loose._radii[k], .08, MAX_RADIUS)
			body.on_furniture = loose.is_decor(body.id) and (obj.position.y - Levels.surface(body.p) > .36 or not loose._clear(body.p))
			body.hard = i % 6 in [1, 4] or loose._types[k] == "Bottle"
			match loose._types[k]:
				"Sack":
					body.mass = 2.6
					body.drag = 7.0
					body.radius = .225
				"Bedroll", "Blanket", "SleepingMat", "CardboardMat":
					body.mass = 3.2
					body.drag = 8.0
				"PaperCup", "FoodCarton", "Carton", "Newspaper", "DeskPapers", "SheetMusic", "Spectacles":
					body.mass = .60
				"SodaCan", "TinCan", "Bottle":
					body.mass = .78
					body.drag = 3.85
				"Rag", "TrashBag":
					body.drag = 6.4
				"Pipe", "OldBook", "Pan", "Handwheel", "Gear":
					body.mass = 1.52
					body.drag = 5.5
			if game.book.poses.has(body.id):
				var pose: Vector3 = game.book.poses[body.id]
				var point := Vector2(pose.x, pose.y)
				if loose._clear(point):
					body.on_furniture = false
					body.p = point
					body.yaw = pose.z
					_display(body)
				else:
					game.book.poses.erase(body.id)
			_all[body.id] = body
			_insert(body, _cell(body.p))


func _cell(p: Vector2) -> Vector2i:
	return Vector2i((p / CELL).floor())


func _insert(body: Piece, at: Vector2i) -> void:
	if not _cells.has(at):
		_cells[at] = []
	_cells[at].append(body)


func _erase(body: Piece, at: Vector2i) -> void:
	_cells[at].erase(body)
	if _cells[at].is_empty():
		_cells.erase(at)


func remove(id: Vector2i) -> void:
	var body := _all.get(id) as Piece
	if body:
		_erase(body, _cell(body.p))
		_all.erase(id)
		_awake.erase(id)
		_changed.erase(id)


func nearby(p: Vector2, radius: float) -> Array[Piece]:
	var low := _cell(p - Vector2.ONE * radius)
	var high := _cell(p + Vector2.ONE * radius)
	var result: Array[Piece] = []
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			var cell := Vector2i(x, y)
			if _cells.has(cell):
				result.append_array(_cells[cell])
	return result


func _contact(body: Piece, speed: float) -> void:
	if _quiet > 0.0 or speed < 1.15:
		return
	var distance: float = body.p.distance_to(_game.plan())
	if distance > 8.0:
		return
	var sample := "tin" if body.hard else "paper"
	_game.play(sample + str(randi_range(1, 2)), -3.0 - 2.1 * distance, randf_range(.86, 1.10))
	_quiet = .18


func _strike(body: Piece, direction: Vector2, speed: float, turn: float) -> void:
	if body.on_furniture:
		# A deliberate nudge pulls a raised item down to a clear place by
		# the player. Boots and other rolling props cannot touch a shelf.
		var here: Vector2 = _game.plan()
		var spot := body.p
		for step in range(1, 21):
			spot = body.p.lerp(here, .05 * step)
			if _loose._clear(spot):
				break
		if not _loose._clear(spot):
			return
		_erase(body, _cell(body.p))
		body.p = spot
		body.on_furniture = false
		_insert(body, _cell(body.p))
		direction = (here - spot).normalized()
		speed = minf(speed, 1.7)
	var impulse := speed / pow(body.mass, .32)
	body.velocity = (direction * impulse + body.velocity * .13).limit_length(MAX_SPEED)
	body.spin = clampf(body.spin * .2 + impulse * turn, -9.0, 9.0)
	_awake[body.id] = body
	_contact(body, impulse)


func nudge(id: Vector2i, forward: Vector2) -> void:
	var body := _all.get(id) as Piece
	if body:
		_strike(body, forward, 2.55, .73)


func push(hits: Array[Vector2i], forward: Vector2, rank: int) -> int:
	var count := 0
	var from: Vector2 = _game.plan()
	for id in hits:
		var body := _all.get(id) as Piece
		if body:
			# Keep the stroke straight. Off-centre bristle contact adds spin.
			var offset := forward.cross(body.p - from)
			_strike(body, forward, 4.45 + .18 * rank, clampf(offset * 2.5, -1.5, 1.5) + .16)
			count += 1
	return count


func _boots(old: Vector2, here: Vector2, dt: float) -> void:
	var travel := here - old
	var distance := travel.length()
	if distance < .0002 or distance > .35:
		return
	var ahead := travel / distance
	for body in nearby(here, SHOE + MAX_RADIUS):
		if body.on_furniture:
			continue
		var offset := body.p - here
		var contact := SHOE + body.radius
		if offset.length_squared() >= contact * contact:
			continue
		var normal := offset.normalized() if offset.length_squared() > .0001 else ahead
		var approach := ahead.dot(normal)
		if approach <= 0.0 or body.velocity.dot(normal) > approach * distance / dt:
			continue
		var speed := .85 + distance / dt * (.45 + .50 * approach)
		var turn := ahead.cross(normal)
		_strike(body, (normal + ahead * .36).normalized(), speed, turn * 2.1 + .32)


func _move(body: Piece, delta: Vector2) -> void:
	# The navigation cells have a capsule margin around every wall, pew
	# and headstone. Axis-separated moves allow sliding along their faces.
	var old := _cell(body.p)
	for axis in range(2):
		if is_zero_approx(delta[axis]):
			continue
		var next := body.p
		next[axis] += delta[axis]
		if _loose._clear(next):
			body.p = next
		elif body.velocity[axis] * delta[axis] > 0.0:
			_contact(body, absf(body.velocity[axis]))
			body.velocity[axis] *= -.14
			body.spin *= .52
	var cell := _cell(body.p)
	if cell != old:
		_erase(body, old)
		_insert(body, cell)
	_changed[body.id] = body


func _collide(body: Piece) -> void:
	for other in nearby(body.p, body.radius + MAX_RADIUS):
		if other == body or other.on_furniture:
			continue
		var delta := other.p - body.p
		var gap := body.radius + other.radius
		if delta.length_squared() >= gap * gap:
			continue
		var length := delta.length()
		var n := delta / length if length > .0001 else Vector2.RIGHT
		var share := other.mass / (body.mass + other.mass)
		var overlap := gap - length
		if overlap > .001:
			_move(body, -n * overlap * share)
			_move(other, n * overlap * (1.0 - share))
		var relative := body.velocity - other.velocity
		var speed := relative.dot(n)
		if speed <= .06:
			continue
		var impulse := n * (1.28 * speed)
		body.velocity -= impulse * share
		other.velocity += impulse * (1.0 - share)
		other.spin = clampf(other.spin + n.cross(relative) * .56, -8.0, 8.0)
		_awake[other.id] = other
		_contact(other, speed)


func _advance(dt: float) -> void:
	for body: Piece in _awake.values():
		body.velocity = body.velocity.limit_length(MAX_SPEED)
		_move(body, body.velocity * dt)
		_collide(body)
		body.yaw = wrapf(body.yaw + body.spin * dt, -PI, PI)
		var room: int = _game.area_at(body.p)
		var grip := 1.38 if room >= 11 and room <= 14 else 1.0
		if room in [1, 2, 3, 4, 6, 7, 8]:
			grip = 1.22
		body.velocity = body.velocity.move_toward(Vector2.ZERO, dt * body.drag * grip)
		body.spin = move_toward(body.spin, 0.0, dt * 10.0 * grip)
		if body.velocity.length_squared() < .0036 and absf(body.spin) < .08:
			body.velocity = Vector2.ZERO
			body.spin = 0.0
			_awake.erase(body.id)


func _display(body: Piece) -> void:
	var room: int = _game.area_at(body.p)
	var height := float(_game.layout["piles"][room * 6][2])
	body.mesh.position = Levels.point(body.p, height)
	body.mesh.rotation.y = body.yaw


func step(old: Vector2, here: Vector2, dt: float) -> void:
	_quiet = maxf(0.0, _quiet - dt)
	_boots(old, here, dt)
	if not _awake.is_empty():
		# At maximum speed a step covers at most 6 cm, less than one radius.
		var steps := maxi(1, ceili(dt * 120.0 - .00001))
		for n in range(steps):
			_advance(dt / steps)
		for body: Piece in _changed.values():
			_display(body)
			_game.book.poses[body.id] = Vector3(body.p.x, body.p.y, body.yaw)
		_changed.clear()
		_dirty = true
		_resting = 0.0
	if _dirty:
		_elapsed += dt
		if _awake.is_empty():
			_resting += dt
		if _resting >= .32 or _elapsed >= 2.0:
			flush()


func flush() -> void:
	if _dirty:
		_dirty = not _game.book.save_game()
		_elapsed = 0.0
		_resting = 0.0
