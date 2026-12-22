extends Node3D
## Local origin at ground level. Two static meshes and a single animated
## surface share the hearth. The controller owns all fuel and interactions.
const STONE := [Color("908476"), Color("786d64"), Color("988570"), Color("817971"), Color("726861")]
const ASH := [Color("312b29"), Color("716962"), Color("978d7d"), Color("504b47")]
const COAL := Color("231e1c")
const BARK := [Color("663e28"), Color("4e3024"), Color("714c30"), Color("855331")]
const HEART := Color("cc9158")
const FIRE := """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform float elapsed;
uniform float blessing;
uniform float flare;
varying vec3 radiance;
varying float strength;

// UV.x staggers the flames, UV.y measures height along a tongue.
// UV2 holds its height and base. Negative heights identify rising sparks.
void vertex() {
	float phase_offset = UV.x;
	float t = elapsed;
	float h = UV.y;
	float phase = phase_offset + 5.3*t;
	float energy = 0.87 + 0.13*sin(phase) + 0.06*sin(9.7*t-phase_offset);
	float spread = mix(0.51,1.0,blessing);
	if (UV2.x < 0.0) {
		float age = fract(phase_offset*1.31+t*(0.47+0.21*sin(phase_offset)));
		float a = phase_offset+age*2.3+0.25*sin(2.0*t+phase_offset);
		float r = (0.06+0.27*UV2.y+0.19*age)*spread;
		VERTEX.xz += r*vec2(cos(a),sin(a));
		VERTEX.y += 0.36+age*spread*(0.62+0.77*UV2.y)+0.30*flare*age;
		radiance = mix(vec3(2.1,0.29,0.03),vec3(3.6,1.48,0.22),blessing);
		strength = sin(age*3.141593)*energy*(0.22+blessing+flare);
	} else if (UV2.x == 0.0) {
		// Banked coals show between the timbers.
		radiance = vec3(1.35,0.16,0.014);
		strength = (0.45+0.19*sin(phase*0.45))*(0.45+blessing+flare);
	} else {
		float rise = mix(0.38,1.0,blessing) + 0.59*flare;
		vec2 drift = vec2(sin(phase-5.0*h),cos(phase*0.92-3.0*h));
		vec2 radial = vec2(cos(phase_offset),sin(phase_offset));
		VERTEX.xz *= spread*(0.95+0.11*sin(phase+h*3.0)+0.18*flare);
		VERTEX.xz += (0.082*drift+0.035*radial)*h*h*rise;
		VERTEX.y = UV2.y+h*UV2.x*rise*energy;
		vec3 oil = mix(vec3(1.9,0.80,0.065),vec3(1.1,0.10,0.012),h);
		vec3 sacred = mix(vec3(0.045,0.34,1.65),vec3(0.82,1.0,1.38),smoothstep(0.10,0.58,h));
		sacred = mix(sacred,vec3(1.54,0.62,0.09),smoothstep(0.57,0.94,h));
		radiance = mix(oil,sacred,blessing) + flare*vec3(0.95,0.54,0.19);
		strength = (0.20+0.20*energy)*(1.0-smoothstep(0.55,1.0,h));
	}
}
void fragment() {
	ALBEDO = radiance;
	ALPHA = clamp(strength,0.0,1.0);
}
"""

var stage := 0
var _elapsed := 0.0
var _burst := 0.0
var _rng := RandomNumberGenerator.new()
var _mesh: SurfaceTool
var _wood: MeshInstance3D
var _fire: MeshInstance3D
var _light: OmniLight3D
var _flame := ShaderMaterial.new()


func setup() -> void:
	if _light != null:
		return
	_rng.seed = 73191
	var matte := StandardMaterial3D.new()
	matte.vertex_color_use_as_albedo = true
	matte.roughness = .94
	_begin()
	_masonry()
	_ash_bed()
	_finish("Blackened stone",matte)
	_begin()
	_firewood()
	_wood = _finish("Split wood",matte)
	_begin()
	_flames()
	_flame.shader = Shader.new()
	_flame.shader.code = FIRE
	_fire = _finish("Flame and sparks",_flame)
	_fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fire.custom_aabb = AABB(Vector3(-.75,0,-.75),Vector3(1.5,2.65,1.5))
	_light = OmniLight3D.new()
	_light.name = "Hearth glow"
	_light.light_size = .29
	_light.shadow_enabled = false
	add_child(_light)
	set_state(stage)


func set_state(value: int) -> void:
	var next := clampi(value,0,3)
	if stage != next:
		_burst = 0.0
	stage = next
	if _light == null:
		return
	_wood.visible = stage >= 1
	_fire.visible = stage >= 2
	_light.visible = _fire.visible
	_flame.set_shader_parameter("blessing",1.0 if stage == 3 else 0.0)
	_light.light_color = Color("ffdfab") if stage == 3 else Color("ff9e44")
	_light.omni_range = 5.8 if stage == 3 else 2.85
	animate(0.0)


func consume() -> void:
	if stage >= 2:
		_burst = 1.0


func animate(delta: float) -> void:
	if stage < 2 or _light == null:
		return
	_elapsed += delta
	_burst = maxf(0.0,_burst-delta*1.32)
	var pulse := smoothstep(0.0,.9,_burst)*smoothstep(0.0,.12,1.0-_burst)
	var flicker := .98+.07*sin(8.8*_elapsed)+.044*sin(16.7*_elapsed)+.05*sin(5.6*_elapsed)
	_light.position = Vector3(.041*sin(_elapsed*3.1),.54+.19*(stage-2)+.17*pulse,.03*cos(_elapsed*4.2))
	_light.light_energy = (2.75 if stage == 3 else 1.12)*flicker + 2.35*pulse
	_flame.set_shader_parameter("elapsed",_elapsed)
	_flame.set_shader_parameter("flare",pulse)


func _begin() -> void:
	_mesh = SurfaceTool.new()
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish(label: String, material: Material) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.name = label
	_mesh.index()
	model.mesh = _mesh.commit()
	_mesh = null
	model.material_override = material
	add_child(model)
	return model


# Flat facets keep the chipped edges readable in grazing firelight.
func _triangle(a: Vector3, b: Vector3, c: Vector3, outward: Vector3, tint: Color) -> void:
	var normal := (c-a).cross(b-a)
	if normal.length_squared() < 1.0e-16:
		return
	var reverse := normal.dot(outward) < 0.0
	_mesh.set_normal((-normal if reverse else normal).normalized())
	_mesh.set_color(tint.srgb_to_linear())
	_mesh.add_vertex(a)
	_mesh.add_vertex(c if reverse else b)
	_mesh.add_vertex(b if reverse else c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3, tint: Color) -> void:
	_triangle(a,b,c,outward,tint)
	_triangle(a,c,d,outward,tint)


func _radial(angle: float) -> Vector3:
	return Vector3(cos(angle),0,sin(angle))


func _masonry() -> void:
	# Stagger the joints. Each wedge has a chipped shoulder and a dark
	# inner face, with the soot fading towards the outside of the coping.
	for row in 2:
		var count := 15
		for j in count:
			var a := (j+.5*row)*TAU/count
			var sweep := PI/count-_rng.randf_range(.003,.011)
			var outer := _rng.randf_range(.884,.923)-row*.014
			var inner := _rng.randf_range(.583,.616)-row*.015
			var base := .147*row
			var height := .16+row*_rng.randf_range(-.015,.022)
			var core := _radial(a)*((outer+inner)*.5)+Vector3.UP*(base+height*.5)
			var tint: Color = STONE[_rng.randi_range(0,STONE.size()-1)]
			var belt := PackedVector3Array()
			var crown := PackedVector3Array()
			var foot := PackedVector3Array()
			# Walk the eight corners clockwise around a rough trapezoid.
			for v: Vector2 in [Vector2(-.80,0),Vector2(.82,0),Vector2(1,.12),Vector2(1,.89),
					Vector2(.85,1),Vector2(-.83,1),Vector2(-1,.90),Vector2(-1,.13)]:
				var p := _radial(a+sweep*v.x)*lerpf(inner,outer,v.y)
				var inset := p.lerp(Vector3(core.x,0,core.z),_rng.randf_range(.10,.23))
				foot.append(p.lerp(inset,.26)+Vector3.UP*base)
				belt.append(p+Vector3.UP*(base+height-_rng.randf_range(.025,.055)))
				crown.append(inset+Vector3.UP*(base+height+_rng.randf_range(-.01,.01)))
			for k in 8:
				var n := (k+1)%8
				var outward := (belt[k]+belt[n])*.5-core
				outward.y = 0
				var soot := clampf((.807-Vector2(belt[k].x,belt[k].z).length())*3.9,0.0,.83)
				var side := tint.darkened(soot)
				_quad(foot[k],foot[n],belt[n],belt[k],outward,side.darkened(.12))
				_quad(belt[k],belt[n],crown[n],crown[k],outward+Vector3.UP*.12,side)
				_triangle(crown[k],crown[n],core+Vector3.UP*height*.54,Vector3.UP,tint.darkened(soot*.49))


func _ash_bed() -> void:
	var centre := Vector3.UP*.041
	for j in 36:
		var a := _radial(TAU*j/36)*.65+Vector3.UP*.023
		var b := _radial(TAU*(j+1)/36)*.65+Vector3.UP*.023
		_triangle(centre,a,b,Vector3.UP,COAL)
	for j in 195:
		var p := _radial(_rng.randf()*TAU)*sqrt(_rng.randf())*.566+Vector3.UP*.032
		var r := _rng.randf_range(.022,.086)
		var tint: Color = COAL if j%3 == 0 else ASH[_rng.randi_range(0,ASH.size()-1)]
		var peak := p+Vector3.UP*_rng.randf_range(.009,.043)
		for k in 5:
			var a := p+_radial(TAU*k/5+j)*r
			var b := p+_radial(TAU*(k+1)/5+j)*r
			_triangle(a,b,peak,Vector3.UP,tint)


func _firewood() -> void:
	# Cross-laid billets leave air channels. Short split kindling sits above.
	for side: int in [-1,1]:
		_log(Vector3(0,.119,side*.198),.14,.908,.071)
		_log(Vector3(side*.182,.232,0),1.67,.852,.065)
		_log(Vector3(side*.076,.334,-side*.106),.61,.716,.051)
	for j in 5:
		_log(Vector3(.03*j-.064,.31,.08*sin(j*2.3)),j*1.8,.43,.019)


func _log(p: Vector3, angle: float, length_m: float, radius: float) -> void:
	var axis := _radial(angle)
	var lateral := axis.cross(Vector3.UP)
	var front := p+axis*length_m*.5
	var back := p-axis*length_m*.5
	var ring := PackedVector3Array()
	for j in 12:
		var t := TAU*j/12
		# One flat split face cuts across the irregular bark.
		var section := Vector3.UP*minf(sin(t),.77)+lateral*cos(t)
		ring.append(section*radius*_rng.randf_range(.91,1.1))
	for j in 12:
		var a := ring[j]
		var b := ring[(j+1)%12]
		var c: Color = HEART.darkened(.17) if j in [1,2,3,4] else BARK[_rng.randi_range(0,BARK.size()-1)]
		_quad(front+a,front+b,back+b,back+a,a+b,c)
		if radius > .03 and j%3 == 1:
			var mid := p+(a+b)*.51
			var crack := mid-axis*length_m*.32
			var splinter := mid+axis*length_m*.23
			_triangle(crack,splinter,mid+(a-b)*.14,a+b,c.darkened(.66))
		for end: Vector3 in [front,back]:
			var outward := end-p
			_quad(end+a,end+b,end+b*.86,end+a*.86,outward,c.darkened(.14))
			_quad(end+a*.86,end+b*.86,end+b*.55,end+a*.55,outward,HEART)
			_quad(end+a*.55,end+b*.55,end+b*.46,end+a*.46,outward,HEART.darkened(.32))
			_triangle(end+a*.46,end+b*.46,end,outward,HEART.darkened(.7 if j == 4 else .09))


func _flames() -> void:
	# A volumetric cluster of curved, tapered meshes works from every side.
	for j in 13:
		var phase_offset := j*2.39996
		var radius := sqrt(j/12.0)*.327
		var pos := _radial(phase_offset)*radius+Vector3.UP*(.278+_rng.randf_range(0,.043))
		var height := (.98-radius*1.62)*_rng.randf_range(.84,1.13)
		var width := _rng.randf_range(.079,.147)
		for band in 7:
			var lower := band/7.0
			var upper := (band+1)/7.0
			for k in 7:
				var a := k*TAU/7
				var b := (k+1)*TAU/7
				var left := _section(pos,a,width,lower)
				var right := _section(pos,b,width,lower)
				var tip_l := _section(pos,a,width,upper)
				var tip_r := _section(pos,b,width,upper)
				_fire_vertex(left,phase_offset,lower,height,pos.y)
				_fire_vertex(right,phase_offset,lower,height,pos.y)
				_fire_vertex(tip_l,phase_offset,upper,height,pos.y)
				if band < 6:
					_fire_vertex(right,phase_offset,lower,height,pos.y)
					_fire_vertex(tip_r,phase_offset,upper,height,pos.y)
					_fire_vertex(tip_l,phase_offset,upper,height,pos.y)
	for j in 78:
		var spark := j < 34
		var p := Vector3.ZERO if spark else _radial(j*2.4)*_rng.randf_range(.09,.49)+Vector3.UP*.079
		var r := _rng.randf_range(.002,.006) if spark else _rng.randf_range(.012,.034)
		var h := -1.0 if spark else 0.0
		var drift := _rng.randf()
		var phase_offset := j*1.87
		for k in 4:
			_fire_vertex(p+_radial(k*PI*.5)*r,phase_offset,0,h,drift)
			_fire_vertex(p+_radial((k+1)*PI*.5)*r,phase_offset,0,h,drift)
			_fire_vertex(p+Vector3.UP*r*(4.7 if spark else .59),phase_offset,0,h,drift)


func _section(p: Vector3, angle: float, width: float, h: float) -> Vector3:
	var bulge := (1.0-h)*(.6+.82*sin(PI*h))
	return p+_radial(angle+h*.85)*width*bulge


func _fire_vertex(p: Vector3, phase_offset: float, fraction: float, height: float, base: float) -> void:
	_mesh.set_normal(Vector3.UP)
	_mesh.set_uv(Vector2(phase_offset,fraction))
	_mesh.set_uv2(Vector2(height,base))
	_mesh.add_vertex(p)
