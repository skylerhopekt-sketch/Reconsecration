extends Node3D
## The mouth sits at the origin, looking down +Z. Loft sections are in mm.
## UV holds distance down the spine and jaw travel. UV2 holds luminescence
## and the amount of spectral light caught by the surface.

const PIT := Color("09040c")
const GUM := Color("5a1724")
const LIP := Color("bb4438")
const IVORY := Color("f7e5bf")
const HORN := Color("98724d")
const HIDE := Color("23212c")
const SHELL := Color("564453")
const AURAS := [Color("8ef3c3"), Color("ffbd76"), Color("9ccafa")]

const SPIRIT := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 aura : source_color;
uniform float phase;
uniform float clock;
uniform float strike;
uniform float vanish;

vec3 spine(float s) {
	float w = smoothstep(0.15, 1.2, s);
	float wave = s * 6.0 - clock * 2.2 + phase;
	return vec3(0.21 * w * sin(wave) * (1.0 - 0.55 * strike),
		-0.65 * pow(max(0.0, (s - 0.14) / 1.31), 1.35) + 0.065 * w * cos(wave),
		-s + 0.12 * w);
}

void vertex() {
	float s = UV.x;
	float gape = smoothstep(0.0, 0.87, strike);
	float pulse = sin(clock * 3.6 - s * 15.0 + phase);
	VERTEX.xy *= 1.0 + min(UV.y, 1.0) * (-0.31 + 0.58 * gape + 0.038 * pulse);
	// The long hooks spread apart and begin to close over the viewer.
	if (UV.y > 1.0) {
		float fold = smoothstep(0.85, 1.0, strike);
		VERTEX.xy += normalize(VERTEX.xy) * (UV.y - 1.0) * (0.12 * gape - 0.21 * fold);
		VERTEX.z += 0.04 * fold * (UV.y - 1.0);
	}
	if (s > 0.0) {
		vec3 forward = normalize(spine(s - 0.015) - spine(s + 0.015));
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), forward));
		mat3 bend = mat3(right, cross(forward, right), forward);
		VERTEX = spine(s) + bend * vec3(VERTEX.xy * (1.0 + 0.04 * pulse), VERTEX.z + s);
		NORMAL = bend * NORMAL;
	}
	float decay = smoothstep(0.0, 1.0, vanish);
	VERTEX.xy *= 1.0 - decay;
	VERTEX.z *= 1.0 - decay * decay;
}

void fragment() {
	float rim = pow(1.0 - min(abs(dot(NORMAL, VIEW)), 1.0), 2.8);
	float surge = 0.5 + 0.5 * sin(phase + clock * 4.0 - UV.x * 15.0);
	vec3 dye = COLOR.rgb;
	ALBEDO = dye;
	ROUGHNESS = 0.34 + 0.22 * UV2.y;
	EMISSION = dye * (0.39 + 0.42 * strike + UV2.x * (0.84 + surge * 0.42 + strike))
		+ aura * (UV2.y * (0.08 + rim * 0.86) + vanish * vanish * 2.0);
}
"""

static var _shader: Shader
var _skin := ShaderMaterial.new()
var _mesh := MeshInstance3D.new()
var _surface := SurfaceTool.new()
var _count := 0


func setup(index: int) -> void:
	var variant := posmod(index, 3)
	var aura: Color = AURAS[variant]
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SPIRIT
	_skin.shader = _shader
	_skin.set_shader_parameter("aura", aura)
	_skin.set_shader_parameter("phase", variant * TAU / 3.0)
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_body(aura)
	_fangs(18, 135.0, 7.0, 59.0)
	_fangs(13, 95.0, -75.0, 38.0)
	_crown(aura, variant)
	_mesh.name = "The hungry one"
	_mesh.mesh = _surface.commit()
	_surface.clear()
	_mesh.material_override = _skin
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.custom_aabb = AABB(Vector3(-0.65, -1.05, -1.75), Vector3(1.3, 1.75, 2.1))
	add_child(_mesh)


func pose(time: float, strike: float, vanish: float) -> void:
	_mesh.visible = vanish < 1.0
	_skin.set_shader_parameter("clock", time)
	_skin.set_shader_parameter("strike", strike)
	_skin.set_shader_parameter("vanish", vanish)


func _vertex(p: Vector3, normal: Vector3, dye: Color, jaw: float, glow: float,
		rim: float, spine: bool, row: int, col: int, stride: int) -> void:
	_surface.set_normal(normal)
	_surface.set_color(dye.srgb_to_linear())
	_surface.set_uv(Vector2(maxf(0.0, -p.z * 0.001) if spine else 0.0, jaw))
	_surface.set_uv2(Vector2(glow, rim))
	_surface.add_vertex(p * 0.001)
	if col > 0 and row > 0:
		var a := _count - stride - 1
		for i in [a, _count, a + 1, a, _count - 1, _count]:
			_surface.add_index(i)
	_count += 1


func _body(aura: Color) -> void:
	# One continuous surface from the throat up over the lip and down the spine.
	# Each row gives Z, radius, colour, jaw travel, luminescence and edge light.
	var rows := [
		[-295, 0, PIT, 0.0, 0.0, 0.0], [-235, 49, PIT, 0.4, 0.0, 0.0],
		[-177, 50, GUM, 0.6, 0.1, 0.0], [-153, 73, PIT, 0.75, 0.0, 0.0],
		[-115, 68, GUM, 0.85, 0.1, 0.0], [-90, 102, PIT, 1.0, 0.0, 0.0],
		[-62, 90, LIP, 1.0, 0.1, 0.0], [-32, 120, GUM, 1.0, 0.0, 0.0],
		[-11, 143, PIT, 1.0, 0.0, 0.0], [9, 125, GUM, 1.0, 0.1, 0.0],
		[26, 144, LIP, 1.0, 0.3, 0.0], [22, 161, GUM, 1.0, 0.1, 0.0],
		[12, 172, HIDE, 0.85, 0.0, 0.2], [6, 182, aura, 0.8, 0.7, 0.3],
		[3, 191, SHELL, 0.75, 0.1, 0.4], [-27, 210, HIDE, 0.6, 0.0, 0.6],
		[-88, 226, SHELL, 0.4, 0.0, 0.6], [-135, 203, HIDE, 0.2, 0.0, 0.3],
		[-150, 179, HIDE, 0.0, 0.0, 0.2],
	]
	for segment in 13:
		var z := -150 - 100 * segment
		var r := 209.0 * (1.0 - pow(segment / 13.0, 1.55))
		rows.append_array([
			[z - 9, r * 0.83, aura, 0.0, 0.5, 0.5],
			[z - 19, r * 0.87, HIDE, 0.0, 0.0, 0.4],
			[z - 37, r * 0.99, SHELL, 0.0, 0.0, 0.6],
			[z - 64, r, HIDE, 0.0, 0.0, 0.6],
			[z - 85, r * 0.94, SHELL, 0.0, 0.0, 0.6],
			[z - 99, r * 0.8, HIDE, 0.0, 0.0, 0.3],
		])
	rows.append([-1450, 0, aura, 0.0, 0.5, 0.7])
	const SIDES := 60
	for i in rows.size():
		var row: Array = rows[i]
		var prev: Array = rows[maxi(0, i - 1)]
		var next: Array = rows[mini(i + 1, rows.size() - 1)]
		var dz: float = next[0] - prev[0]
		var dr: float = next[1] - prev[1]
		for j in SIDES + 1:
			var a := TAU * j / SIDES
			var radial := Vector3(sin(a), cos(a), 0.0)
			var r: float = row[1] * (1.0 + 0.037 * sin(12.0 * a + i * 0.28))
			var p := radial * r + Vector3.BACK * float(row[0])
			var normal := (Vector3.BACK * dr - radial * dz).normalized()
			_vertex(p, normal, row[2], row[3], row[4], row[5], i >= 16, i, j, SIDES + 1)


# Elliptical cross-sections along a curved hook, tooth or jewel.
# Each row gives centre, half-width, half-depth, colour, jaw travel and glow.
func _tube(rows: Array, side: Vector3, sides: int, rim: float) -> void:
	for i in rows.size():
		var row: Array = rows[i]
		var start: Vector3 = rows[maxi(0, i - 1)][0]
		var end: Vector3 = rows[mini(i + 1, rows.size() - 1)][0]
		var up := (end - start).cross(side).normalized()
		for j in sides + 1:
			var a := TAU * j / sides
			var p: Vector3 = row[0] + side * cos(a) * row[1] + up * sin(a) * row[2]
			var n: Vector3 = (side * cos(a) * row[2] + up * sin(a) * row[1]).normalized()
			_vertex(p, n, row[3], row[4], row[5], rim, false, i, j, sides + 1)


func _fangs(number: int, radius: float, z: float, length: float) -> void:
	for i in number:
		var a := TAU * (i + 0.5) / number
		var radial := Vector3(sin(a), cos(a), 0.0)
		var back := Vector3.BACK
		var root := radial * radius + back * z
		var tip := length * (0.88 + 0.12 * sin(i * 13.8))
		_tube([
			[root + radial * 11.0, 17, 14, GUM, 1.0, 0.0],
			[root + back * 11.0, 14, 12, HORN, 1.0, 0.1],
			[root - radial * tip * 0.45 + back * 26.0, 9, 7, IVORY, 1.1, 0.3],
			[root - radial * tip + back * 19.0, 0.2, 0.2, IVORY, 1.32, 0.6],
		], radial.cross(back), 7, 0.12)


func _crown(aura: Color, variant: int) -> void:
	var hooks := 4 + 2 * variant
	var back := Vector3.BACK
	for i in hooks:
		var a := TAU * (i + 0.5) / hooks
		var r := Vector3(sin(a), cos(a), 0.0)
		var side := r.cross(back)
		var w := 57.0 - variant * 8.0
		_tube([
			[r * 174.0 - back * 78.0, w, 37, HIDE, 0.35, 0.0],
			[r * 206.0 - back * 24.0, w * 1.12, 42, SHELL, 0.65, 0.1],
			[r * 207.0 + back * 21.0, w * 0.84, 33, HIDE, 0.8, 0.0],
			[r * 205.0 + back * 38.0, w * 0.82, 30, HORN, 0.9, 0.2],
			[r * 193.0 + back * 93.0, w * 0.59, 24, IVORY, 1.05, 0.2],
			[r * 157.0 + back * 147.0, w * 0.32, 14, IVORY, 1.38, 0.3],
			[r * 85.0 + back * 168.0, 0.2, 0.2, IVORY, 1.9, 0.6],
		], side, 12, 0.32)
		var eye := Vector3(sin(a + PI / hooks), cos(a + PI / hooks), 0.0)
		_tube([
			[eye * 187.0 - back * 64.0, 36, 24, HIDE, 0.6, 0.0],
			[eye * 203.0 - back * 20.0, 39, 26, HIDE, 0.72, 0.0],
			[eye * 202.0 + back * 4.0, 26, 14, HORN, 0.75, 0.2],
			[eye * 202.0 + back * 8.0, 22, 12, aura, 0.75, 1.2],
			[eye * 202.0 + back * 17.0, 5, 9, aura, 0.75, 1.7],
			[eye * 202.0 + back * 18.0, 0.2, 0.2, PIT, 0.75, 0.0],
		], eye.cross(back), 12, 0.45)
