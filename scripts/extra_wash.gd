extends Node3D
## Blender batches plots by row and the three basins into a single mesh.
## Stable ledger order follows the plot boxes in layout.json, then sinks
## from south to north. The geometry itself carries the stain.
const GRAVES := 84
const MARKS := [
	["Grave · W01 / 01", Vector3(-4.15,0.54,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W01 / 02", Vector3(-6.325,1.08,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W01 / 03", Vector3(-8.5,1.08,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W01 / 04", Vector3(-10.675,0.58,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W01 / 05", Vector3(-12.85,0.58,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W01 / 06", Vector3(-21.15,0.58,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W01 / 07", Vector3(-23.325,0.54,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W01 / 08", Vector3(-25.5,0.54,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W02 / 01", Vector3(-4.15,0.94,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W02 / 02", Vector3(-6.325,0.58,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W02 / 03", Vector3(-8.5,0.58,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W02 / 04", Vector3(-10.675,0.58,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W02 / 05", Vector3(-12.85,0.54,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W02 / 06", Vector3(-21.15,0.54,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W02 / 07", Vector3(-23.325,1.08,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W02 / 08", Vector3(-25.5,0.58,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W03 / 01", Vector3(-4.15,0.54,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W03 / 02", Vector3(-6.325,0.58,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W03 / 03", Vector3(-8.5,0.58,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W03 / 04", Vector3(-10.675,0.58,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W03 / 05", Vector3(-12.85,0.54,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W03 / 06", Vector3(-21.15,0.58,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W03 / 07", Vector3(-23.325,1.08,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W03 / 08", Vector3(-25.5,0.58,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W04 / 01", Vector3(-4.15,0.58,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W04 / 02", Vector3(-6.325,0.58,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W04 / 03", Vector3(-8.5,0.58,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W04 / 04", Vector3(-10.675,0.54,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W04 / 05", Vector3(-12.85,0.58,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W04 / 06", Vector3(-21.15,0.94,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W04 / 07", Vector3(-23.325,0.58,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W04 / 08", Vector3(-25.5,0.58,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W05 / 01", Vector3(-4.15,0.94,37.41), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W05 / 02", Vector3(-12.85,0.54,37.41), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W05 / 03", Vector3(-21.15,0.58,37.41), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W05 / 04", Vector3(-23.325,0.54,37.41), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W05 / 05", Vector3(-25.5,1.08,37.41), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W06 / 01", Vector3(-4.15,0.58,40.56), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W06 / 02", Vector3(-12.85,0.58,40.56), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W06 / 03", Vector3(-21.15,0.54,40.56), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W06 / 04", Vector3(-23.325,1.08,40.56), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · W06 / 05", Vector3(-25.5,1.08,40.56), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E01 / 01", Vector3(4.15,0.58,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E01 / 02", Vector3(6.325,0.54,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E01 / 03", Vector3(8.5,0.58,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E01 / 04", Vector3(10.675,1.08,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E01 / 05", Vector3(12.85,0.54,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E01 / 06", Vector3(21.15,0.54,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E01 / 07", Vector3(23.325,0.58,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E01 / 08", Vector3(25.5,0.54,24.81), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E02 / 01", Vector3(4.15,0.94,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E02 / 02", Vector3(6.325,0.58,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E02 / 03", Vector3(8.5,0.58,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E02 / 04", Vector3(10.675,0.54,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E02 / 05", Vector3(12.85,1.08,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E02 / 06", Vector3(21.15,0.58,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E02 / 07", Vector3(23.325,0.58,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E02 / 08", Vector3(25.5,0.58,27.96), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E03 / 01", Vector3(4.15,1.08,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E03 / 02", Vector3(6.325,0.58,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E03 / 03", Vector3(8.5,0.54,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E03 / 04", Vector3(10.675,0.58,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E03 / 05", Vector3(12.85,0.54,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E03 / 06", Vector3(21.15,0.54,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E03 / 07", Vector3(23.325,0.58,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E03 / 08", Vector3(25.5,0.58,31.11), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E04 / 01", Vector3(4.15,0.58,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E04 / 02", Vector3(6.325,1.08,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E04 / 03", Vector3(8.5,0.54,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E04 / 04", Vector3(10.675,0.58,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E04 / 05", Vector3(12.85,0.54,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E04 / 06", Vector3(21.15,0.94,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E04 / 07", Vector3(23.325,0.54,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E04 / 08", Vector3(25.5,0.58,34.26), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E05 / 01", Vector3(4.15,0.94,37.41), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E05 / 02", Vector3(12.85,0.58,37.41), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E05 / 03", Vector3(21.15,0.58,37.41), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E05 / 04", Vector3(23.325,0.54,37.41), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E05 / 05", Vector3(25.5,0.58,37.41), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E06 / 01", Vector3(4.15,1.08,40.56), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E06 / 02", Vector3(12.85,0.54,40.56), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E06 / 03", Vector3(21.15,1.08,40.56), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E06 / 04", Vector3(23.325,0.54,40.56), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Grave · E06 / 05", Vector3(25.5,0.54,40.56), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Laundry sink · 1", Vector3(-26.48,.844,-5.216), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Laundry sink · 2", Vector3(-26.48,.844,-6.866), Vector3.UP, Vector2.ZERO, 0, "493926"],
	["Laundry sink · 3", Vector3(-26.48,.844,-8.516), Vector3.UP, Vector2.ZERO, 0, "493926"],
]
const REACH := 3.2
const SINKS := "Laundry • Wash copper and mangle"
# Keep the original batches. The plot centres are spaced 2.175 m apart on
# either side of the walk, with three omissions beside each mausoleum.
const FINISH := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap;
uniform float clean[87];
uniform float grain;
uniform float rough;
uniform int surface_kind;
varying vec3 p;
varying flat float amount;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	int index;
	if (surface_kind >= 3) {
		index = 84 + int(round((-p.z - 5.216) / 1.65));
	} else {
		float x = abs(p.x);
		int col = x < 17. ? int(round((x - 4.15) / 2.175)) : 5 + int(round((x - 21.15) / 2.175));
		int row = int(round((p.z - 24.25) / 3.15));
		index = (p.x < 0. ? 0 : 42);
		if (row < 4) {
			index += row * 8 + col;
		} else {
			index += 32 + (row - 4) * 5 + max(col - 3, 0);
		}
	}
	amount = clean[clamp(index, 0, 86)];
}

void fragment() {
	vec3 base = texture(stone, UV).rgb;
	float flecks = texture(dirt, UV * 1.37 + vec2(.19, .32)).r;
	float wipe = smoothstep(.04, .94, amount * 1.28 - flecks * .25);
	bool basin = surface_kind == 3;
	if (surface_kind == 0 || basin) {
		float tide = 1. - smoothstep(.08, 1.36, p.y);
		vec3 tint = basin ? vec3(.49, .32, .19) : vec3(.32, .38, .21);
		vec3 soiled = base * mix(vec3(.88), tint, clamp(.18 + tide * .6 + flecks * 1.6, 0., 1.));
		vec3 rinsed = basin ? mix(base, vec3(.80, .76, .66), .67) : base * 1.18 + vec3(.062, .055, .042);
		ALBEDO = mix(soiled, rinsed, wipe);
		ROUGHNESS = mix(.93, basin ? .26 : .63, wipe);
		NORMAL_MAP_DEPTH = grain * (1. - wipe * (basin ? .74 : .3));
	} else {
		// Preserve the cut lettering and the stems of memorial flowers.
		float dz = mod(p.z - 24.25 + 1.575, 3.15) - 1.575;
		bool lichen = surface_kind == 1 && (abs(dz - .583) < .002 || abs(p.y - .2115) < .0015);
		bool ash = surface_kind == 2 && abs(p.y - .086) < .001;
		bool water = surface_kind == 4;
		if ((lichen || ash || water) && wipe > .75) discard;
		ALBEDO = water ? vec3(.035, .039, .021) + flecks * .14 : base;
		ROUGHNESS = water ? .16 : rough;
		NORMAL_MAP_DEPTH = water ? .12 : grain;
	}
	NORMAL_MAP = texture(relief, UV).rgb;
}
"""

var _game
var _first: int
var _materials := {}
var _clean := PackedFloat32Array()
var _hulls: Dictionary[Vector2i, int] = {}


func setup(game, first_index: int) -> void:
	_game = game
	_first = first_index
	name = "GravesAndBasins"
	_clean.resize(MARKS.size())
	for i in MARKS.size():
		var p: Vector3 = MARKS[i][1]
		var center := Vector2(p.x, p.z - .56) if i < GRAVES else Vector2(-27.043, p.z)
		_hulls[Vector2i((center * 1000.).round())] = i
	var shader := Shader.new()
	shader.code = FINISH
	var masonry := {"stone2":0, "stone3":0, "limestone":0, "slate":0, "marble":0, "moss":1, "ash":2}
	var ceramic := {"plaster":3, "stone3":3, "limestone":3, "slate":3, "leak":4, "water":4}
	for node in game.get_node("Architecture").get_children():
		if node.name != SINKS and not node.name.begins_with("Churchyard • Row "):
			continue
		var kinds := ceramic if node.name == SINKS else masonry
		var mesh: Mesh = node.mesh
		for i in mesh.get_surface_count():
			var original := mesh.surface_get_material(i) as BaseMaterial3D
			var key := original.resource_name
			if not kinds.has(key):
				continue
			var kind: int = kinds[key]
			var id := str(kind) + key
			if not _materials.has(id):
				var mat := ShaderMaterial.new()
				mat.shader = shader
				mat.set_shader_parameter("stone", original.albedo_texture)
				mat.set_shader_parameter("relief", original.normal_texture)
				mat.set_shader_parameter("dirt", preload("res://assets/temple_leak.jpg"))
				mat.set_shader_parameter("grain", original.normal_scale)
				mat.set_shader_parameter("rough", original.roughness)
				mat.set_shader_parameter("surface_kind", kind)
				mat.set_shader_parameter("clean", _clean)
				_materials[id] = mat
			node.set_surface_override_material(i, _materials[id])


func approach(index: int) -> Vector3:
	var p: Vector3 = MARKS[index - _first][1]
	if index - _first < GRAVES:
		# The fourth row faces an aisle narrower than the navigation grid.
		return Vector3(p.x, .03, p.z + (1.015 if is_equal_approx(p.z, 34.26) else -2.135))
	return Vector3(-25.2, .03, p.z)


func refresh(washed: Array[bool]) -> void:
	var changed := false
	for i in MARKS.size():
		var end := 1.0 if washed[i + _first] else 0.0
		if end != _clean[i]:
			_clean[i] = end
			changed = true
	if changed:
		_update_finish()


func scrub(index: int, ratio: float) -> void:
	var i := index - _first
	var amount := 1.0 if _game.book.restore.washed[index] else clampf(ratio, 0., 1.)
	if _clean[i] != amount:
		_clean[i] = amount
		_update_finish()


func _update_finish() -> void:
	for mat: ShaderMaterial in _materials.values():
		mat.set_shader_parameter("clean", _clean)


func focus() -> int:
	if _game.level != 0:
		return -1
	var eyes: Camera3D = _game.eyes
	var origin := eyes.global_position
	if origin.z < 20 and origin.x > -23.:
		return -1
	var end := origin - eyes.global_basis.z * REACH
	var ray := PhysicsRayQueryParameters3D.create(origin, end, 1, [_game.player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.collider.get_parent() != _game.get_node("Boundaries"):
		return -1
	var p: Vector3 = hit.collider.global_position
	var key := Vector2i((Vector2(p.x, p.z) * 1000.).round())
	var i: int = _hulls.get(key, -1)
	if i < 0 or _game.book.restore.washed[_first + i]:
		return -1
	# The player collider is as tall as the monument over the whole plot.
	# Reject empty air above the ledger and below each basin.
	if i < GRAVES:
		var lid := .93 if MARKS[i][1].y > 1.0 else .23
		var ledger := AABB(Vector3(p.x - .67, 0, p.z - 1.13), Vector3(1.34, lid, 2.26))
		var stone := AABB(Vector3(p.x - .54, 0, p.z + .38), Vector3(1.08, p.y * 2., .64))
		if ledger.intersects_segment(origin, end) == null and stone.intersects_segment(origin, end) == null:
			return -1
	elif hit.position.y < .44:
		return -1
	return _first + i
