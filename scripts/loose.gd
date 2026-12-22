extends Node3D
## One physical prop per ledger bit. A collected piece keeps its place in the
## layout so a reload never rearranges the remaining rubbish.
const Levels := preload("res://scripts/levels.gd")
const CryptPlan := preload("res://scripts/crypt_plan.gd")
const Plan := preload("res://scripts/storage_plan.gd")
const Catalog := preload("res://scripts/salvage.gd")
const Camp := preload("res://scripts/camp.gd")
const Candles := preload("res://scripts/candles.gd")
const Furnishings := preload("res://scripts/room_clutter.gd")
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
var _meshes: Array[Mesh] = []
var _sack_mesh := preload("res://scripts/bag_models.gd").sack()
var _radii := PackedFloat32Array()
var _types := PackedStringArray()
var motion := preload("res://scripts/motion.gd").new()
var fallen: Dictionary[Vector2i, MeshInstance3D] = {}
var _selected: MeshInstance3D
var _rim := ShaderMaterial.new()
var _glow := StandardMaterial3D.new()
# Temporary 2D spatial hash. Each point stores its reserved radius in z.
var _occupied: Dictionary = {}


func setup(game) -> void:
	_game = game
	_grid = game.grid
	_rim.shader = Shader.new()
	_rim.shader.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, blend_mix, cull_back;
void fragment() {
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = vec3(0.94, 0.60, 0.21);
	ALPHA = 0.018 + 0.64 * pow(edge, 2.4);
}
"""
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow.albedo_color = Color(1.0, 0.75, 0.35, 0.37)
	_glow.emission_enabled = true
	_glow.emission = Color(1.0, 0.66, 0.23)
	_glow.emission_energy_multiplier = 0.85
	var library := MODELS.instantiate()
	var entries: Array = JSON.parse_string(FileAccess.get_file_as_string(CATALOGUE))
	var variants := {}
	for entry: Dictionary in entries:
		var original := library.get_node(NodePath(entry["node"])) as MeshInstance3D
		var bounds := original.mesh.get_aabb()
		var radius := maxf(bounds.size.x, bounds.size.z) * 0.535
		if entry["node"] in ["OldBook", "Newspaper", "FoodCarton", "Rag"]:
			radius *= 1.09
		variants[entry.node] = [original.mesh, radius]
	library.free()
	for id: String in ["Lumber","Stone","Glass","Metal"]:
		var fragment: Mesh = preload("res://scripts/work_models.gd").model(id)
		var size := fragment.get_aabb().size
		variants[id] = [fragment, maxf(size.x,size.z)*.535]
	for pos: Vector3 in game.find_points:
		_reserve(Vector2(pos.x, -pos.z), 0.285)
	var architecture := game.get_node("Architecture") as Node3D
	var decor := Camp.extract(architecture)
	decor.append_array(Candles.extract(architecture))
	decor.append_array(Furnishings.extract(architecture))
	if decor.size() != Catalog.decor.size():
		push_error("Expected %d pieces of set dressing, found %d" % [Catalog.decor.size(), decor.size()])
		return
	for i in range(game.points.size()):
		_offset.append(_props.size())
		_cluster(i, variants, decor)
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
	if Levels.cellar(p):
		return Levels.cellar_clear(p)
	if Levels.below(p):
		return CryptPlan.clear(p)
	var cell := Vector2i((p / _grid.cell_size).round())
	return _grid.region.has_point(cell) and not _grid.is_point_solid(cell) and not _game.doors.blocks(p)


func is_decor(id: Vector2i) -> bool:
	return id.x == _game.book.FRUIT or id.y >= Catalog.variants[id.x].size()


func _cluster(i: int, pool: Dictionary, decor: Array[Dictionary]) -> void:
	var anchor: Node3D = _game.piles[i]
	for slot in range(_game.book.units(i)):
		var id := Vector2i(i, slot)
		var obj := MeshInstance3D.new()
		obj.name = "Pickup%02d_%02d" % [i, slot]
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		anchor.add_child(obj)
		var kind := Catalog.kind(id)
		if is_decor(id):
			var extra: Array = Catalog.extras[i][slot - Catalog.variants[i].size()]
			var entry: Dictionary = decor[extra[1]]
			if entry.type != kind:
				push_error("Unexpected clutter at %s: %s, expected %s" % [id,entry.type,kind])
			obj.mesh = entry.mesh
			obj.global_transform = entry.transform
			Candles.attach_light(obj, entry)
			var box := obj.get_aabb()
			var radius := clampf(maxf(box.size.x,box.size.z)*.48,.05,.27)
			_radii.append(radius)
			var at := Vector2(obj.position.x, -obj.position.z)
			if obj.position.y <= .38:
				_reserve(at, radius)
				if box.size.x > 1.0:
					for dx: float in [-.68,-.35,.35,.68]:
						_reserve(at+Vector2.RIGHT.rotated(obj.rotation.y)*dx, .27)
		else:
			var variant: Array = Catalog.variants[i][slot]
			var size: float = variant[1]
			_radii.append(float(pool[kind][1]) * size)
			obj.mesh = pool[kind][0]
			obj.rotation.y = variant[2]
			obj.scale = Vector3.ONE * size
		_props.append(obj)
		_meshes.append(obj.mesh)
		_rest.append(obj.transform)
		_centers.append(obj.get_aabb().get_center())
		_types.append(kind)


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
			obj.position = Levels.point(point, height)
			_rest[index] = obj.transform


func add_lemon(id: Vector2i) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = _game.orchard.lemon()
	add_child(obj)
	fallen[id] = obj
	return obj


func piece(i: int, s: int) -> MeshInstance3D:
	if i == _game.book.FRUIT:
		return fallen.get(Vector2i(i,s))
	return _props[_offset[i] + s]


func label(i: int, s: int) -> String:
	return _game.book.title(Vector2i(i, s))


func spot(i: int, s: int) -> Vector3:
	if i == _game.book.FRUIT:
		return piece(i,s).global_position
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
			if bin >= _game.book.SACK_BIN:
				continue # The sack lead is tracked instead.
			var point: Vector3 = _game.container_point(bin) if bin >= 0 else spot(i, slot)
			var at := Levels.plan(point)
			if Levels.below(at) and not _game.catacombs.unlocked():
				continue
			var door := Plan.door_for_room(_game.area_at(at))
			if door >= 0 and _game.doors.locked(door):
				continue
			var distance := p.distance_squared_to(at)
			# Prioritize this floor, then the lift. Survey across the burial
			# gates only after every accessible surface room is clear.
			if Levels.below(at) != Levels.below(p) or Levels.cellar(at) != Levels.cellar(p):
				distance += 20000.0
			elif Levels.layer(p) != Levels.layer(at):
				distance = 10000.0 + at.distance_squared_to(Levels.STOPS[Levels.layer(at)])
			if distance < best:
				best = distance
				id = Vector2i(i, slot)
	return id


func reset() -> void:
	highlight(-1, -1)
	for fruit: MeshInstance3D in fallen.values():
		fruit.queue_free()
	fallen.clear()
	for i in range(_offset.size() - 1):
		var mask: int = _game.book.masks[i]
		for k in range(_offset[i], _offset[i + 1]):
			var obj := _props[k]
			obj.transform = _rest[k]
			obj.transparency = 0.0
			var slot := k - _offset[i]
			var id := Vector2i(i, slot)
			var packed: bool = _game.book.sack_heads.has(id)
			obj.visible = (mask & (1 << slot)) == 0 and _game.book.stored(id) < 0
			if obj.has_node("WickLight"):
				obj.get_node("WickLight").visible = not packed
			if packed:
				obj.mesh = _sack_mesh
				obj.scale = Vector3.ONE
			else:
				obj.mesh = _meshes[k]
			_types[k] = _game.book.kind(id)
			_centers[k] = obj.get_aabb().get_center()
	motion.rebuild(_game, self)


# A roll binds the actual nearby IDs. The first piece lends its place on
# the floor to the tied sack, so brushes and footsteps can move it.
func wrap_clump(head: Vector2i) -> int:
	var first = motion._all.get(head)
	if not first or first.on_furniture or head.x == _game.book.FRUIT or _game.book.sack_heads.has(head):
		return 0
	var ids: Array[Vector2i] = [head]
	var nearby := motion.nearby(first.p, 1.2)
	nearby.sort_custom(func(a, b): return first.p.distance_squared_to(a.p) < first.p.distance_squared_to(b.p))
	for body in nearby:
		if body == first or body.on_furniture or body.id.x == _game.book.FRUIT or _game.book.sack_heads.has(body.id):
			continue
		if first.p.distance_to(body.p) > 1.2:
			break
		if body.p.distance_to(_game.plan()) > _game.REACH or not _game._visible_from_here(spot(body.id.x, body.id.y)):
			continue
		if not _clear(first.p.lerp(body.p, .5)):
			continue
		ids.append(body.id)
		if ids.size() == _game.book.SACK_CAPACITY:
			break
	if not _game.book.wrap(ids, Vector3(first.p.x,first.p.y,first.yaw)):
		return 0
	reset()
	return ids.size()


func untie(head: Vector2i) -> bool:
	var first = motion._all.get(head)
	if not first or not _game.book.sack_heads.has(head):
		return false
	var bin: int = _game.book.sack_heads[head]
	var poses := _spill_spots(first.p, _game.area_at(first.p), _game.book.bins[bin])
	if not _game.book.unwrap(head, poses):
		return false
	reset()
	return true


# Search from the container outwards for spots in the same room.
func _spill_spots(center: Vector2, room: int, items: Array) -> Array[Vector3]:
	for body in motion.nearby(center, 3.2):
		_reserve(body.p, body.radius)
	for pos: Vector3 in _game.find_points:
		_reserve(Vector2(pos.x, -pos.z), .285)
	_reserve(_game.plan(), .34)
	var positions: Array[Vector3] = []
	var trial := 0
	for id: Vector2i in items:
		var radius := .23 if _game.book.sack_heads.has(id) else _radii[_offset[id.x] + id.y]
		while trial < 700:
			var p := center + Vector2.RIGHT.rotated(trial * GOLDEN_ANGLE) * (.092 * sqrt(trial))
			trial += 1
			if not _clear(p) or _game.area_at(p) != room or not _fits(p, radius):
				continue
			if not _game._visible_from_here(Levels.point(p, .18)):
				continue
			_reserve(p, radius)
			positions.append(Vector3(p.x, p.y, randf_range(-PI, PI)))
			break
	_occupied.clear()
	return positions


func tip_out(bin: int) -> int:
	var items: Array = _game.book.bins[bin].duplicate()
	var poses := _spill_spots(_game.storage.approach(bin), Plan.room(bin), items)
	var count := 0
	for i in poses.size():
		if _game.book.spill(bin, items[i], poses[i]):
			count += 1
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
		focused.material_overlay = _rim if _game.book.kind(Vector2i(i,s)) in ["Sack","TrashBag"] else _glow
