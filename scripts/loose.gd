extends Node3D
## One physical prop per ledger bit. A collected piece keeps its place in the
## layout so a reload never rearranges the remaining rubbish.
const Plan := preload("res://scripts/storage_plan.gd")
const MODELS := preload("res://assets/items.glb")
const CATALOGUE := "res://assets/items.json"
const GOLDEN_ANGLE := 2.399963229728653
const BUCKET := 0.65

var _game
var _grid: AStarGrid2D
var _offset := PackedInt32Array()
var _props: Array[MeshInstance3D] = []
var _rest: Array[Transform3D] = []
var _centers := PackedVector3Array()
var _names := PackedStringArray()
var _radii := PackedFloat32Array()
var _types := PackedStringArray()
var motion := preload("res://scripts/motion.gd").new()
var _selected: MeshInstance3D
var _glow := StandardMaterial3D.new()
# Temporary 2D spatial hash. Each point stores its reserved radius in z.
var _occupied: Dictionary = {}


func setup(game) -> void:
	_game = game
	_grid = game.grid
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow.albedo_color = Color(1.0, 0.75, 0.35, 0.37)
	_glow.emission_enabled = true
	_glow.emission = Color(1.0, 0.66, 0.23)
	_glow.emission_energy_multiplier = 0.85
	var library := MODELS.instantiate()
	var entries: Array = JSON.parse_string(FileAccess.get_file_as_string(CATALOGUE))
	var variants := {"trash": [], "scrap": []}
	for entry: Dictionary in entries:
		var original := library.get_node(NodePath(entry["node"])) as MeshInstance3D
		var bounds := original.mesh.get_aabb()
		var radius := maxf(bounds.size.x, bounds.size.z) * 0.535
		if entry["node"] in ["OldBook", "Newspaper", "FoodCarton", "Rag"]:
			radius *= 1.09
		variants[entry["kind"]].append([original.mesh, str(entry["name"]), radius, bounds.get_center(), entry["node"]])
	library.free()
	for pos: Vector3 in game.find_points:
		_reserve(Vector2(pos.x, -pos.z), 0.285)
	for i in range(game.points.size()):
		_offset.append(_props.size())
		_cluster(i, variants["scrap" if i % 6 in [1, 4] else "trash"])
	_offset.append(_props.size())
	for room in range(game.book.rooms.size()):
		_arrange(room)
	_occupied.clear()
	# Reserve thresholds during layout, then restore saved openings before
	# validating the positions of pieces pushed through those doors.
	_game.doors.reset()
	reset()


func _reserve(p: Vector2, radius: float) -> void:
	var key := Vector2i((p / BUCKET).floor())
	if not _occupied.has(key):
		_occupied[key] = []
	_occupied[key].append(Vector3(p.x, p.y, radius))


func _fits(p: Vector2, radius: float) -> bool:
	var key := Vector2i((p / BUCKET).floor())
	for x in range(key.x - 1, key.x + 2):
		for y in range(key.y - 1, key.y + 2):
			var cell := Vector2i(x, y)
			if not _occupied.has(cell):
				continue
			for other: Vector3 in _occupied[cell]:
				var gap := maxf(0.35, radius + other.z + 0.008)
				if p.distance_squared_to(Vector2(other.x, other.y)) < gap * gap:
					return false
	return true


func _clear(p: Vector2) -> bool:
	var cell := Vector2i((p / _grid.cell_size).round())
	return _grid.region.has_point(cell) and not _grid.is_point_solid(cell) and not _game.doors.blocks(p)


func _cluster(i: int, pool: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 729533 + 104729 * i
	var room := floori(i / 6.0)
	var count := int(_game.book.rooms[room]["units"])
	var anchor: Node3D = _game.piles[i]
	var deck: Array = []
	for slot in range(count):
		# Draw without replacement for variety, independently of the save state.
		if deck.is_empty():
			deck = pool.duplicate()
		var variant: Array = deck.pop_at(rng.randi_range(0, deck.size() - 1))
		var size := rng.randf_range(0.82, 0.99)
		_radii.append(float(variant[2]) * size)
		var obj := MeshInstance3D.new()
		obj.name = "Pickup%02d_%02d" % [i, slot]
		obj.mesh = variant[0]
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		obj.rotation.y = rng.randf_range(-PI, PI)
		obj.scale = Vector3.ONE * size
		anchor.add_child(obj)
		_props.append(obj)
		_rest.append(obj.transform)
		_centers.append(variant[3])
		_names.append(variant[1])
		_types.append(variant[4])


func _arrange(room: int) -> void:
	# Expand all six spirals together. Even a cramped corner gets its own
	# patch of floor before a neighbouring cluster reaches that patch.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3089 + 1297 * room
	var origins := PackedVector2Array()
	var phases := PackedFloat32Array()
	var cursors := PackedInt32Array([0, 0, 0, 0, 0, 0])
	for k in range(6):
		var origin: Vector2 = _game.points[room * 6 + k]
		if not _clear(origin):
			origin = _grid.get_point_position(_game._nearest_cell(origin))
		origins.append(origin)
		phases.append(rng.randf_range(0.0, TAU))
	for slot in range(int(_game.book.rooms[room]["units"])):
		for k in range(6):
			var i := room * 6 + k
			var index := _offset[i] + slot
			var radius := _radii[index]
			var origin := origins[k]
			var point := origin
			for attempt in range(540):
				var spiral := cursors[k]
				cursors[k] += 1
				var t := phases[k] + GOLDEN_ANGLE * spiral + rng.randf_range(-0.036, 0.036)
				var r := 0.114 * sqrt(float(spiral) + rng.randf_range(0.08, 0.39))
				var trial := origin + Vector2.from_angle(t) * r
				if not _clear(trial) or _game.area_at(trial) != room:
					continue
				if not _fits(trial, radius):
					continue
				if r > 0.45 and not _clear(origin.lerp(trial, 0.5)):
					continue
				point = trial
				break
			_reserve(point, radius)
			var height := float(_game.layout["piles"][i][2])
			var obj := _props[index]
			obj.position = Vector3(point.x, height, -point.y)
			_rest[index] = obj.transform


func piece(i: int, s: int) -> MeshInstance3D:
	return _props[_offset[i] + s]


func label(i: int, s: int) -> String:
	return _names[_offset[i] + s]


func spot(i: int, s: int) -> Vector3:
	var index := _offset[i] + s
	return _props[index].global_transform * _centers[index]


# One search on demand, including displaced pieces from every room.
# The bell locks onto an item ID so rolling scrap stays marked.
func nearest(p: Vector2) -> Vector2i:
	var best := INF
	var id := Vector2i(-1, -1)
	for i in range(_offset.size() - 1):
		if _game.book.left[i] == 0:
			continue
		for k in range(_offset[i], _offset[i + 1]):
			var slot := k - _offset[i]
			if _game.book.masks[i] & (1 << slot):
				continue
			var bin: int = _game.book.stored(Vector2i(i, slot))
			var point: Vector3 = _game.storage.point(bin) if bin >= 0 else spot(i, slot)
			var at := Vector2(point.x, -point.z)
			var door := Plan.door_for_room(_game.area_at(at))
			if door >= 0 and _game.doors.locked(door):
				continue
			var distance := p.distance_squared_to(at)
			if distance < best:
				best = distance
				id = Vector2i(i, slot)
	return id


func reset() -> void:
	highlight(-1, -1)
	for i in range(_offset.size() - 1):
		var mask: int = _game.book.masks[i]
		for k in range(_offset[i], _offset[i + 1]):
			var obj := _props[k]
			obj.transform = _rest[k]
			obj.transparency = 0.0
			var slot := k - _offset[i]
			obj.visible = (mask & (1 << slot)) == 0 and _game.book.stored(Vector2i(i, slot)) < 0
	motion.rebuild(_game, self)


# Reuse the layout spatial hash to scatter the actual contents in clear
# spots within reach of the furniture. Anything that cannot fit stays inside.
func tip_out(bin: int) -> int:
	var center: Vector2 = _game.storage.approach(bin)
	for body in motion.nearby(center, 3.2):
		_reserve(body.p, body.radius)
	for pos: Vector3 in _game.find_points:
		_reserve(Vector2(pos.x, -pos.z), .285)
	_reserve(_game.plan(), .34)
	var count := 0
	var trial := 0
	for id: Vector2i in _game.book.bins[bin].duplicate():
		var radius := _radii[_offset[id.x] + id.y]
		while trial < 700:
			var p := center + Vector2.RIGHT.rotated(trial * GOLDEN_ANGLE) * (.092 * sqrt(trial))
			trial += 1
			if not _clear(p) or _game.area_at(p) != Plan.room(bin) or not _fits(p, radius):
				continue
			if not _game._visible_from_here(Vector3(p.x, .18, -p.y)):
				continue
			if _game.book.spill(bin, id, Vector3(p.x, p.y, randf_range(-PI, PI))):
				_reserve(p, radius)
				count += 1
			break
	_occupied.clear()
	if count:
		reset()
	return count


func highlight(i: int, s: int = -1) -> void:
	var focused: MeshInstance3D = piece(i, s) if i >= 0 and s >= 0 else null
	if focused == _selected:
		return
	if is_instance_valid(_selected):
		_selected.material_overlay = null
	_selected = focused
	if focused:
		focused.material_overlay = _glow
