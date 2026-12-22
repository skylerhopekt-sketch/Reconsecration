extends Node3D
## Candle sockets and the two eyes painted on the western tablet.
const Plan := preload("res://scripts/crypt_plan.gd")
const Stage := preload("res://scripts/lazarus_state.gd").Stage
const BLOOD := Vector3(-30.119,-11.26,53.74)
const PAINT := """
shader_type spatial;
render_mode cull_disabled;
uniform float clean;
float grit(vec2 p) {
	return fract(sin(dot(floor(p),vec2(17.3,81.1)))*4312.1);
}
void fragment() {
	// Pigment pools at the tear ducts. Each rivulet follows a different crack.
	vec2 p = UV - vec2(0.5,0.35);
	float grain = grit(UV*490.0);
	float dry = grit(UV*118.0);
	float x = abs(p.x) - 0.222;
	float y = p.y + 0.115*x + 0.009*sin(UV.x*54.0);
	float lid = 0.112 - 3.16*x*x;
	float trace = 0.017 - abs(abs(y)-lid);
	float iris = 0.051-length(vec2(x,y*0.62));
	float tear = -1.0;
	for (int i = 0; i < 7; i++) {
		float k = float(i);
		float lane = x + 0.149 - k*0.044 + 0.004*sin(y*30.0 + k + p.x*22.0);
		float tip = 0.23 + 0.35*grit(vec2(k,sign(p.x)));
		float line = (0.011 - y*0.014) - abs(lane);
		tear = max(tear,min(min(y - lid + 0.018,tip-y),line));
		tear = max(tear,0.009-length(vec2(lane,(y-tip)*0.52)));
	}
	float edge = max(max(trace,iris),tear);
	float wipe = UV.y + 0.044*sin(23.0*UV.x) + 0.036*dry;
	if (edge + 0.009*grain + 0.007*dry < 0.008 || wipe < clean*1.14 || clean >= 1.0) {
		discard;
	}
	ALBEDO = mix(vec3(0.071,0.002,0.005),vec3(0.35,0.005,0.009),0.65*grain+0.35*dry);
	ROUGHNESS = 0.32+dry*0.33;
	EMISSION = ALBEDO*0.14;
}
"""
var _ink := ShaderMaterial.new()
var _wax: Array[MeshInstance3D] = []
var _glow: Array[OmniLight3D] = []
var _black: ArrayMesh
var _white: ArrayMesh


static func socket(i: int, inner := true) -> Vector3:
	var bank: Rect2 = Plan.TOMBS[i]
	var side := 1. if i%2 == 0 else -1.
	var z := bank.end.y + .34 if i < 2 else bank.position.y - .34
	return Vector3(bank.get_center().x + side*(.92 if inner else -.92),-11.92,z)


func setup(candles) -> void:
	_white = candles._taper()
	_black = candles._taper(true)
	for i in Plan.TOMBS.size():
		for inner in [true,false]:
			var wax := MeshInstance3D.new()
			wax.position = socket(i,inner) + Vector3.UP*.022
			wax.mesh = _black
			wax.scale = Vector3.ONE*1.25
			add_child(wax)
			var glow := OmniLight3D.new()
			glow.position = wax.position+Vector3.UP*.33
			glow.omni_range = 1.52
			glow.light_size = .092
			glow.light_color = Color("ffac50")
			glow.light_energy = .18
			add_child(glow)
			if inner:
				_wax.append(wax)
				_glow.append(glow)
	_ink.shader = Shader.new()
	_ink.shader.code = PAINT
	var stain := MeshInstance3D.new()
	var surface := QuadMesh.new()
	surface.size = Vector2(1.72,1.28)
	surface.material = _ink
	stain.mesh = surface
	stain.rotation.y = PI*.5
	stain.position = BLOOD
	stain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stain)


func refresh(state) -> void:
	for i in _wax.size():
		var step: int = state.tapers[i]
		_wax[i].visible = step == Stage.BLACK or step == Stage.WHITE
		_wax[i].mesh = _white if step == Stage.WHITE else _black
		_glow[i].visible = _wax[i].visible
		_glow[i].light_color = Color("ffe1a8") if step == Stage.WHITE else Color("ffac50")
		_glow[i].light_energy = .35 if step == Stage.WHITE else .18
	set_wash(float(state.released))


func set_wash(fraction: float) -> void:
	_ink.set_shader_parameter("clean",fraction)
