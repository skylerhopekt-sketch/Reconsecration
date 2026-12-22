extends ColorRect
## A single hit on the cut to the creature. All five attacks own their
## choreography and cue the sound on contact, irrespective of camera.
const SHOCK := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float age;
uniform vec3 edge;
void fragment() {
	vec2 p = SCREEN_UV - .5;
	float r = dot(p,p);
	float kick = exp(-age * 15.);
	vec2 shake = vec2(sin(96.*age), cos(82.*age)) * vec2(.017,.025) * kick;
	vec2 at = SCREEN_UV + shake - p * (.076 * kick);
	vec2 trail = p * (kick*.094 + .007);
	vec3 rgb = textureLod(screen,at,0.).rgb * .55;
	for (int i=1; i<=3; i++) {
		rgb += textureLod(screen,at-trail*float(i),0.).rgb * .15;
	}
	float rim = smoothstep(.028,.32,r);
	float strength = 1.-smoothstep(.17,.40,age);
	rgb *= 1.-.88*rim*strength;
	COLOR = vec4(rgb + edge * rim * kick * .62,1.);
}
"""
const RATE := 24000
# Fundamental, vocal resonances and trail tint.
const VOICES := {
	"worm": [113., 377., 1510., Color("823622")],
	"bell": [258., 1064., 2540., Color("ba1e12")],
	"naddaha": [394., 698., 1980., Color("307f86")],
	"lazarus": [79., 516., 1240., Color("a52a16")],
	"hunter": [162., 930., 2140., Color("537581")]
}
var _game
var _effect := ShaderMaterial.new()
var _age := 0.
var last := ""


func setup(game) -> void:
	_game = game
	name = "Impact"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_effect.shader = Shader.new()
	_effect.shader.code = SHOCK
	material = _effect
	finish()
	if not game.voices.is_empty():
		for id: String in VOICES:
			game.samples["impact_"+id] = sound(id)


# Precompute the short, band-limited bursts before play, never on contact.
# A pitch fall, a throat with two resonances, and a stone-room slapback.
func sound(id: String) -> AudioStreamWAV:
	var voice: Array = VOICES[id]
	var rng := RandomNumberGenerator.new()
	rng.seed = id.hash()
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 1.28))
	var phi := 0.
	var breath := 0.
	var a := 0.
	var b := 0.
	var c := 0.
	var rate := TAU / RATE
	var delay := int(.093 * RATE)
	for i in samples.size():
		var t := float(i) / RATE
		var snap := exp(-t * 31.)
		var air := rng.randf_range(-1.,1.)
		breath = lerpf(breath,air,.38)
		var pitch: float = voice[0] * (1.11 + .91*snap - .52*t + .043*sin(77.*t))
		var stutter := 1.
		match id:
			"bell":
				pitch = 245. + 6.*sin(33.*t)
			"lazarus":
				stutter = .65 + .35*sin(95.*t+sin(33.*t))
			"worm":
				stutter = .35 + .65*pow(absf(sin(49.*t+3.*sin(22.*t))),3.)
			"naddaha":
				pitch += 104.*sin(11.*t) + 17.*sin(61.*t)
			"hunter":
				pitch *= 1. + .17*sin(15.*t)
		phi += pitch * rate
		var rasp := sin(phi) + .36*sin(2.08*phi) + .24*sin(3.*phi+.9)
		var grain := breath * (.55 + .45*sin(phi))
		a += rate*(voice[1] + 49.*rasp)
		b += rate*(voice[2] + 137.*rasp)
		c += rate*(49. + 222.*snap)
		var cry := (rasp*.44 + grain*.84 + .29*sin(a+rasp) + .18*sin(b)) * stutter
		if id == "bell":
			cry = .55*sin(phi) + .36*sin(a) + .2*sin(b) + .22*grain
		var body := .74*sin(c)*exp(-t*8.) + (air-breath)*snap
		var direct := (body+cry*exp(-t*3.7))*smoothstep(0.,.003,t)
		if i >= delay:
			direct += samples[i-delay]*.32
		samples[i] = direct
	var pcm := PackedByteArray()
	pcm.resize(samples.size()*2)
	for i in samples.size():
		var tail := smoothstep(0.,.065,float(samples.size()-i)/RATE)
		pcm.encode_s16(i*2,roundi(27000.*tanh(samples[i])*tail))
	var stream := AudioStreamWAV.new()
	stream.mix_rate = RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = pcm
	return stream


func hit(id: String) -> void:
	if not last.is_empty() or not VOICES.has(id):
		return
	last = id
	_age = 0.
	_game.toast = ""
	_game.play("impact_"+id,-3.)
	_effect.set_shader_parameter("edge",Vector3(VOICES[id][3].r,VOICES[id][3].g,VOICES[id][3].b))
	_effect.set_shader_parameter("age",0.)
	show()
	set_process(true)


func finish() -> void:
	last = ""
	hide()
	set_process(false)


func _process(delta: float) -> void:
	_age += delta
	_effect.set_shader_parameter("age",_age)
	if _age >= .4:
		hide()
		set_process(false)
