extends Node3D
## Replacements occupy the authored wick positions. Keep their meshes separate
## from salvage so a relit taper cannot be swept up or sold a second time.

const Catalog := preload("res://scripts/salvage.gd")
const NONE := Vector2i(-1, -1)
const WICK := Vector3(0.0, 0.242, 0.0)
const BURN := """
shader_type spatial;
render_mode cull_disabled;
varying float flicker;

void vertex() {
	float phase = dot(MODEL_MATRIX[3].xyz, vec3(21.0, 3.0, 31.0));
	flicker = sin(TIME * 7.5 + phase) * 0.65 + sin(TIME * 17.2 + phase * 2.0) * 0.35;
	if (UV.y > 0.0) {
		VERTEX.x += UV.y * UV.y * (0.004 + 0.008 * flicker);
		VERTEX.y += UV.y * 0.006 * flicker;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.55;
	EMISSION = COLOR.rgb * UV.x * (1.0 + 0.08 * flicker);
}
"""

var _game
var spots: Dictionary[Vector2i, Transform3D] = {}
var models: Dictionary[Vector2i, MeshInstance3D] = {}
var _lights: Array[OmniLight3D] = []
var _groups: Array[Array] = []
var _preview := MeshInstance3D.new()
var _preview_frame := -1


func setup(game) -> void:
	name = "WhiteCandles"
	_game = game
	var taper := _taper()
	for id: Vector2i in Catalog.decor:
		if Catalog.kind(id) != "Candle":
			continue
		# Loose may already show a saved displacement or a sack in this slot.
		var k: int = game.loose._offset[id.x] + id.y
		var original: MeshInstance3D = game.loose.piece(id.x, id.y)
		spots[id] = original.get_parent_node_3d().global_transform * game.loose._rest[k]
		var model := MeshInstance3D.new()
		model.name = "Taper%d_%d" % [id.x, id.y]
		model.mesh = taper
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(model)
		model.global_transform = spots[id]
		models[id] = model
		_group(id)

	var ghost := StandardMaterial3D.new()
	ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.albedo_color = Color(1.0, 0.79, 0.44, 0.32)
	_preview.name = "Placement"
	_preview.mesh = taper
	_preview.material_override = ghost
	_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_preview)
	reset()


# One short-range light for each cluster of adjacent tapers.
func _group(id: Vector2i) -> void:
	for group in _groups:
		var first: Vector2i = group[0]
		if spots[first].origin.distance_to(spots[id].origin) < 1.1:
			group.append(id)
			return
	_groups.append([id])
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.63, 0.28)
	lamp.light_size = 0.10
	lamp.omni_range = 1.65
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 9.0
	lamp.distance_fade_length = 5.0
	add_child(lamp)
	_lights.append(lamp)


func reset() -> void:
	_preview.hide()
	for i in _groups.size():
		var center := Vector3.ZERO
		var count := 0
		for id: Vector2i in _groups[i]:
			var lit: bool = _game.book.relit.has(id)
			models[id].visible = lit
			if lit:
				center += spots[id] * WICK
				count += 1
		var lamp := _lights[i]
		lamp.visible = count > 0
		if count > 0:
			lamp.global_position = center / float(count) + Vector3.UP * 0.04
			lamp.light_energy = 0.085 * sqrt(float(count))


func focus() -> Vector2i:
	_preview.hide()
	var eye: Camera3D = _game.eyes
	var best := 0.992
	var chosen := NONE
	# Include occupied positions in the aim test. The crosshair can then pick
	# a dark taper even if the next one over has already been removed.
	for id: Vector2i in spots:
		var at := spots[id] * (WICK * 0.5)
		var delta := at - eye.global_position
		if Vector2(delta.x, delta.z).length_squared() > _game.REACH * _game.REACH or absf(delta.y) > 2.2:
			continue
		var aim := -eye.global_basis.z.dot(delta.normalized())
		if aim > best:
			best = aim
			chosen = id
	if chosen == NONE or not _game.book.candle_vacant(chosen):
		return NONE
	if not _game._piece_visible(chosen, spots[chosen] * (WICK * 0.5)):
		return NONE
	if _game.book.white_candles > 0:
		_preview.global_transform = spots[chosen]
		_preview_frame = Engine.get_physics_frames()
		_preview.show()
	return chosen


func _physics_process(_delta: float) -> void:
	# Another interaction or a menu can take priority over focus().
	if _preview.visible and Engine.get_physics_frames() > _preview_frame:
		_preview.hide()


func place(id: Vector2i) -> bool:
	if not spots.has(id) or not _game.book.place_white_candle(id):
		return false
	reset()
	return true


# Shared turned profile in millimetres. Each row holds height, radius,
# colour, incandescence and the part of the flame that sways in the draft.
func _taper(black := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var finish := ShaderMaterial.new()
	finish.shader = Shader.new()
	finish.shader.code = BURN
	st.set_material(finish)
	var wax := [
		[0, 0, "957b56", 0.06, 0], [0, 37, "957b56", 0.06, 0],
		[3, 39, "eac984", 0.22, 0], [8, 39, "9c7439", 0.14, 0],
		[10, 36, "e7d5b9", 0.13, 0], [16, 36, "f9f4e5", 0.18, 0],
		[147, 35, "fffef9", 0.24, 0], [195, 35, "fff5de", 0.37, 0],
		[213, 35, "ffdfa6", 0.64, 0], [217, 33, "fff0c9", 0.82, 0],
		[217, 30, "ffefc0", 0.89, 0], [210, 24, "ffc475", 0.84, 0],
		[209, 0, "ffa240", 0.54, 0]
	]
	if black:
		for i in range(4,10):
			wax[i][2] = "231f29" if i < 8 else "522d29"
			wax[i][3] = .07
	var count := _ring(st, wax, 20, 0)
	count = _ring(st, [
		[208, 2, "392427", 0.07, 0], [224, 2, "3a1b13", 0.07, 0],
		[228, 1, "f15213", 0.9, 0]
	], 6, count)
	_ring(st, [
		[224, 0, "bb6536", 0.8, 0], [229, 9, "ff9020", 1.9, 0.1],
		[238, 12, "fff4a8", 3.7, 0.3], [255, 8, "ffba35", 2.6, 0.6],
		[278, 0, "ff7115", 1.7, 1.0]
	], 10, count)
	return st.commit()


func _ring(st: SurfaceTool, rows: Array, sides: int, index: int) -> int:
	for i in rows.size():
		var row: Array = rows[i]
		var prev: Array = rows[maxi(0, i - 1)]
		var next: Array = rows[mini(rows.size() - 1, i + 1)]
		var dr: float = next[1] - prev[1]
		var dy: float = next[0] - prev[0]
		var dye := Color(row[2]).srgb_to_linear()
		for j in sides + 1:
			var a := TAU * j / sides
			var radial := Vector3(sin(a), 0.0, cos(a))
			st.set_normal((radial * dy - Vector3.UP * dr).normalized())
			st.set_color(dye)
			st.set_uv(Vector2(row[3], row[4]))
			st.add_vertex((radial * row[1] + Vector3.UP * row[0]) * 0.001)
			if i > 0 and j > 0:
				var first := index - sides - 2
				for k in [first, index, first + 1, first, index - 1, index]:
					st.add_index(k)
			index += 1
	return index
