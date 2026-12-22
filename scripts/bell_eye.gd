extends Node3D
## The west face of the great bell, between its lip moulding and crown studs.
## Sample the same 64-sided lathe as Blender/source/east_decor.py. UV is in
## metres of arc and height so the paint stays on the bronze at any angle.
const PROFILE := [
	Vector2(2.459,.768), Vector2(2.58,.704), Vector2(2.771,.643),
	Vector2(3.045,.588), Vector2(3.326,.553), Vector2(3.659,.536)
]
const EDGES := 13
const RAISE := .003
const BLOOD := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform float opening : hint_range(0., 1.);
uniform float scrub : hint_range(0., 1.);

// A single stroke drains into thin streams. The beads are wider at the ends.
float trail(vec2 p, float horizontal, float depth, float width) {
	float down = -p.y;
	float x = p.x-horizontal-.003*sin(43.*down+horizontal*31.);
	float stream = width*(1.-.67*smoothstep(0.,depth,down))-abs(x);
	float bead = width*.97-length(vec2(x,down-depth)*vec2(1.,.65));
	return max(bead,min(stream,depth-down));
}

void fragment() {
	vec2 p = UV;
	float aa = clamp(length(fwidth(p))*.5,.0009,.025);
	float grain = sin(152.*p.x+117.*p.y)*sin(75.*p.x-212.*p.y);
	grain *= 1.-smoothstep(.003,.011,aa);
	float x = p.x/.61;
	float arch = max(0.,1.-x*x);
	float seam = -.058*arch+.012*x;
	float lower = seam-.124*arch*opening;
	float upper = seam+.307*arch*opening;
	float ragged = .004*sin(42.*p.x)+.003*sin(91.*p.x+1.3)+.005*grain;
	float taper = 1.-smoothstep(.53,.71,abs(p.x));
	float edge = min(upper-p.y,p.y-lower);
	float lids = max(.048*taper-abs(p.y-upper),.036*taper-abs(p.y-lower));
	lids = min(.71-abs(p.x),lids+ragged);
	// The old blood stays fixed as the lids pull apart.
	float blood = trail(p,-.47,.198,.019);
	blood = max(blood,trail(p,-.302,.373,.024));
	blood = max(blood,trail(p,-.247,.269,.01));
	blood = max(blood,trail(p,.052,.429,.031));
	blood = max(blood,trail(p,.273,.295,.018));
	blood = max(blood,trail(p,.493,.178,.024));
	blood = min(blood+.003*grain,seam-p.y);
	float brow = .30*arch+.014*x;
	float slash = min(.016*arch-abs(p.y-brow)+.6*ragged,.565-abs(p.x));
	float paint = max(max(blood,lids),slash);
	float aperture = smoothstep(-aa,aa,edge-.008)*smoothstep(.03,.19,opening);
	float coat = smoothstep(-aa,aa,paint);
	float bristles = sin(366.*(p.y-upper)+1.7*sin(54.*p.x));
	float stain = .77+.19*grain+.12*bristles*(1.-smoothstep(.002,.009,aa));
	vec3 crimson = vec3(.39,.005,.003)*stain;
	vec3 glow = crimson*(.19+1.28*opening);

	// The iris stays round on the casting while the lids travel over it.
	vec2 q = p-vec2(.0,.023);
	float r = length(q);
	float angle = atan(q.y,q.x+.00001);
	float rays = sin(angle*37.+2.*sin(angle*17.))*sin(angle*62.+r*21.);
	rays *= 1.-smoothstep(.003,.013,aa);
	float rim = 1.-smoothstep(.176-aa,.182+aa,r);
	float pupil = 1.-smoothstep(.087-aa,.087+aa,length(q*vec2(1.25,.82)));
	float glint = 1.-smoothstep(.018-aa,.019+aa,length(q-vec2(-.056,.078)));
	vec3 white = vec3(1.54,.79,.42)*(.63+.37*smoothstep(.0,.065,edge));
	vec3 iris = vec3(1.18,.175,.013)*(.89+.38*rays)*(1.-smoothstep(.097,.186,r));
	vec3 gaze = mix(white,vec3(.036,.003,.002)+iris,rim);
	gaze = mix(gaze,vec3(.004,.001,.001),pupil)+vec3(2.6,1.9,1.4)*glint;

	// A ragged wipe clears the lids, rivulets and luminous eye together.
	float wipe = .5+.52*p.x+.13*p.y+.042*sin(26.*p.y)+.023*grain;
	float remaining = smoothstep(scrub-.04,scrub+.04,clamp(wipe,.05,.95));
	ALBEDO = mix(crimson,gaze*.34,aperture);
	EMISSION = mix(glow,gaze,aperture);
	ROUGHNESS = mix(.27+.07*grain,.41,aperture);
	SPECULAR = mix(.47,.11,aperture);
	ALPHA = max(coat,aperture)*remaining;
}
"""

var openness := 0.
var washed := 0.
var _paint := ShaderMaterial.new()
var _skin := MeshInstance3D.new()


func setup(center: Vector3) -> void:
	name = "BellEye"
	position = center
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stride := EDGES*2+1
	for i in PROFILE.size():
		var ring: Vector2 = PROFILE[i]
		var section: Vector2 = PROFILE[mini(i+1,PROFILE.size()-1)]-PROFILE[maxi(i-1,0)]
		for j in stride:
			var theta := (j-EDGES)*TAU/64.
			var radial := Vector3(-cos(theta),0.,sin(theta))
			surface.set_normal((radial*section.x-Vector3.UP*section.y).normalized())
			surface.set_uv(Vector2(theta*.59,ring.x-3.))
			surface.add_vertex(radial*(ring.y+RAISE)+Vector3.UP*ring.x)
			if i > 0 and j > 0:
				var v := i*stride+j
				for idx in [v-stride-1,v-1,v,v-stride-1,v,v-stride]:
					surface.add_index(idx)
	var shader := Shader.new()
	shader.code = BLOOD
	_paint.shader = shader
	_paint.set_shader_parameter("opening",openness)
	_paint.set_shader_parameter("scrub",washed)
	_skin.name = "BloodOnBronze"
	_skin.mesh = surface.commit()
	_skin.material_override = _paint
	_skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_skin)


func set_open(amount: float) -> void:
	var value := clampf(amount,0.,1.)
	if value == openness:
		return
	openness = value
	_paint.set_shader_parameter("opening",value)


func set_wash(fraction: float) -> void:
	var value := clampf(fraction,0.,1.)
	if value == washed:
		return
	washed = value
	_paint.set_shader_parameter("scrub",value)
	visible = value < 1.
	_skin.visible = visible
