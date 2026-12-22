extends Node3D
## A winding sheet in the shape of a bell, with a single eye in the mask.
## The origin is level with its gaze, facing +Z. Sculpting units are mm.

const SOOT := Color("0c0a0f")
const PIT := Color("170e13")
const ROBE := Color("37303a")
const ASH := Color("867875")
const IVORY := Color("e8d4b2")
const INK := Color("650f0e")
const FIRE := Color("ec2411")
const VEIL := """
shader_type spatial;
render_mode cull_disabled;
uniform float wind = 0.0;
void vertex() {
	float fall = max(0.0, -VERTEX.y - 0.42);
	float fold = UV.x * 18.0 + wind * 8.0 + 9.0 * fall;
	VERTEX.xz += UV2.x * fall * vec2(0.082 * sin(fold), 0.05 * cos(fold));
}
void fragment() {
	float edge = pow(1.0 - min(abs(dot(NORMAL, VIEW)), 1.0), 3.5);
	float thread = UV.x * 790.0 + sin(UV.y * 24.0) * 5.0;
	float weave = sin(thread) * (1.0 - smoothstep(0.1, 3.0, fwidth(thread)));
	vec3 dye = COLOR.rgb * (1.0 + UV2.x * 0.18 * weave);
	ALBEDO = dye;
	ROUGHNESS = mix(0.61, 0.96, UV2.x);
	EMISSION = dye * (0.56 + UV2.y) + UV2.x * edge * vec3(0.52, 0.13, 0.055);
}
"""

var _finish := ShaderMaterial.new()
var _surface := SurfaceTool.new()
var _count := 0
var _mask: MeshInstance3D
var _jaw: MeshInstance3D
var _arms: Array[MeshInstance3D] = []
var _wrists: Array[MeshInstance3D] = []
var _hands: Array[MeshInstance3D] = []


func _part(parent: Node3D, label: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = _surface.commit()
	part.material_override = _finish
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	_surface.clear()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_count = 0
	return part


func _vertex(p: Vector3, normal: Vector3, dye: Color, uv: Vector2,
		effect: Vector2, cols: int) -> void:
	_surface.set_normal(normal)
	_surface.set_color(dye.srgb_to_linear())
	_surface.set_uv(uv)
	_surface.set_uv2(effect)
	_surface.add_vertex(p*.001)
	if uv.x > 0. and uv.y > 0.:
		var a := _count-cols-1
		for index in [a,_count,a+1,a,_count-1,_count]:
			_surface.add_index(index)
	_count += 1


# Horizontal sections, from the chin to the crown or the hem to the collar.
# Each set gives height, depth, radii across and back, and colour.
func _loft(rows: Array, folds := 0, sides := 24, pose3 := Transform3D.IDENTITY,
		glow := 0.) -> void:
	var last := rows.size()-1
	for i in rows.size():
		var row: Array = rows[i]
		var before: Array = rows[maxi(0,i-1)]
		var after: Array = rows[mini(last,i+1)]
		for j in sides+1:
			var u := float(j)/sides
			var theta := TAU*u
			var fold := sin(theta*folds+i*.21) if folds else 0.
			var r := 1.+.085*fold
			var x := sin(theta)*r
			var z := cos(theta)*r
			var pt := Vector3(x*row[2],row[0],row[1]+z*row[3])
			var rise := Vector3(x*(after[2]-before[2]),after[0]-before[0],after[1]-before[1]+z*(after[3]-before[3]))
			var normal := Vector3(z*row[2],0,-x*row[3]).cross(rise).normalized()
			var dye: Color = row[4]
			if folds:
				dye = dye.lerp(SOOT,.38-.38*fold)
			_vertex(pose3*pt,pose3.basis*normal,dye,Vector2(u,float(i)/last),
					Vector2(1. if folds else 0.,glow),sides+1)


func _oval(p: Vector3, radii: Vector3, dye: Color, tilt := 0., glow := 0.) -> void:
	var rings := []
	for i in 9:
		var a := lerpf(-1.566,1.566,i/8.)
		rings.append([radii.y*sin(a),0,radii.x*cos(a),radii.z*cos(a),dye])
	_loft(rings,0,18,Transform3D(Basis(Vector3.BACK,tilt),p),glow)


func _bone(a: Vector3, b: Vector3, r: float, tip: float, dye: Color) -> void:
	var shaft := Transform3D(Basis(Quaternion(Vector3.UP,a.direction_to(b))),a)
	var length := a.distance_to(b)
	_loft([[-r*.55,0,r*.48,r*.48,dye],[0,0,r,r,dye],
		[length*.55,0,(r+tip)*.37,(r+tip)*.37,dye],
		[length,0,tip,tip,dye],[length+tip*.45,0,.1,.1,dye]],0,9,shaft)


func _face() -> void:
	# Inner cowl, black recess, bone plate and protruding cheek arches.
	_loft([[-357,-112,157,136,SOOT],[-198,-86,248,157,ROBE],
		[36,-84,227,175,ASH],[159,-91,188,159,ROBE],
		[246,-119,122,99,ROBE],[331,-168,2,2,INK]],12,60)
	_oval(Vector3(0,-49,24),Vector3(175,251,65),SOOT)
	_loft([[-115,82,43,42,ASH],[-93,78,62,56,IVORY],
		[-60,46,118,65,ASH],[-37,39,139,75,IVORY],
		[6,34,131,73,ASH],[64,35,136,95,IVORY],
		[137,12,99,89,IVORY],[175,-12,45,62,ASH],[190,-39,1,1,ROBE]])
	for side: int in [-1,1]:
		_oval(Vector3(side*100,-56,83),Vector3(27,55,29),ASH,-side*.39)
		_oval(Vector3(side*95,-35,100),Vector3(43,20,19),IVORY,side*.3)
		_bone(Vector3(side*58,-48,119),Vector3(side*74,-116,103),7.,1.,INK)
		_bone(Vector3(side*20,30,129),Vector3(side*45,125,101),9.,1.,INK)
		_oval(Vector3(side*12,-66,129),Vector3(9,16,6),PIT,side*.22)
		for k in 3:
			var x := (9.+16.*k)*side
			_bone(Vector3(x,-104,129.-k*3.),Vector3(x,-130.+k*2.,128.-k*3.),9.,5.,IVORY)
	# The single eye sits forward of the brow. A narrow pupil cuts the ember.
	_oval(Vector3(0,0,115),Vector3(115,50,22),PIT)
	_oval(Vector3(0,0,129),Vector3(89,35,17),INK,0.,1.)
	_oval(Vector3(0,0,143),Vector3(35,35,13),FIRE,0.,3.6)
	_oval(Vector3(0,0,154),Vector3(10,30,5),SOOT)
	_oval(Vector3(-14,14,157),Vector3(5,5,4),IVORY,0.,3.)
	_mask = _part(self,"The painted eye")

	# Rest coordinates about the hinge just below the cheekbones.
	_oval(Vector3(0,-45,19),Vector3(56,76,44),PIT)
	_oval(Vector3(0,-29,50),Vector3(48,61,17),SOOT)
	_oval(Vector3(0,-90,58),Vector3(56,21,28),ASH)
	for side: int in [-1,1]:
		_bone(Vector3(side*82,9,-6),Vector3(side*45,-91,52),15.,11.,ASH)
		for k in 3:
			var x := (8.+16.*k)*side
			_bone(Vector3(x,-83,79.-k*4.),Vector3(x,-60.-k*3.,77.-k*4.),8.,4.,IVORY)
	_jaw = _part(_mask,"Lower jaw")
	_jaw.position = Vector3(0,-.09,.05)


func _mantle() -> void:
	_loft([[-1320,-982,12,11,SOOT],[-985,-602,301,238,ROBE],
		[-658,-353,214,180,ASH],[-481,-274,285,208,ROBE],
		[-362,-230,380,226,ASH],[-281,-204,369,184,ROBE],
		[-193,-159,205,128,SOOT]],16,72)
	# Broken strips trail behind the shoulders. Give each strip its own torn
	# length, camber and dye border, then move their loose ends in the shader.
	for i in 17:
		var phase := TAU*i/17.
		var reach := 1220.+292.*sin(i*2.31)
		for j in 17:
			var v := j/16.
			var length := v*reach
			var width := 73.*(1.-v*v)
			for k in 7:
				var u := k/6.
				var angle := phase+.19*v+.14*sin(7.*v+i)
				var normal := Vector3(sin(angle),0,cos(angle))
				var edge := Vector3(cos(angle),0,-sin(angle))
				var p := Vector3(0,-315.-length,-218.-length*(.3+.42*v))
				p += normal*(298.+198.*v+37.*sin(i+9.*v)+19.*cos(u*TAU))
				p += edge*(u-.5)*width*2.1
				p.x *= 1.14
				p.z += 75.*v*sin(15.*v+phase)
				var dye := ASH if i%3 == 0 else ROBE
				if k == 0 or k == 6:
					dye = INK
				_vertex(p,normal,dye.lerp(SOOT,.82*v),Vector2(u,v),Vector2(1,0),7)
	_part(self,"Torn pall")


# Elbow and wrist joints carry meshes along their local Y axes.
func _arm(side: int) -> void:
	_loft([[0,0,118,114,ROBE],[86,0,141,129,ASH],[265,0,87,76,ROBE],
		[397,0,67,59,ASH],[441,0,38,36,INK]],9,38)
	_arms.append(_part(self,"Sleeve%d" % side))
	for s: int in [-1,1]:
		_bone(Vector3(23*s,0,0),Vector3(19*s,432,0),25.,18.,ASH)
	_loft([[0,0,51,48,SOOT],[86,0,73,59,ROBE],[119,0,81,65,INK],[137,0,80,66,ASH]],8,36)
	_wrists.append(_part(self,"Forearm%d" % side))
	_oval(Vector3(0,42,0),Vector3(52,75,31),ASH)
	for i in 5:
		var x := (i-2.28)*side
		var span := 1.-absf(i-2.3)*.11
		var knuckle := Vector3(22.*x,90,13)
		var joint := Vector3(47.*x,192.*span,48)
		if i == 0:
			knuckle = Vector3(-39*side,31,11)
			joint = Vector3(-98*side,71,52)
		var curl := Vector3(joint.x*.94,joint.y+32.*span,104)
		var tip := Vector3(joint.x*.76,joint.y+21.*span,142)
		_bone(knuckle,joint,13.,10.,IVORY)
		_bone(joint,curl,10.,7.,ASH)
		_bone(curl,tip,7.,.15,INK)
	_hands.append(_part(self,"Fingers%d" % side))


func setup() -> void:
	if _mask:
		return
	var shader := Shader.new()
	shader.code = VEIL
	_finish.shader = shader
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_mantle()
	_face()
	_arm(-1)
	_arm(1)
	_surface.clear()
	pose(0.,0.)


func _link(part: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	part.position = a
	part.quaternion = Quaternion(Vector3.UP,a.direction_to(b))
	part.scale.y = a.distance_to(b)/.433


func pose(progress: float, time: float) -> void:
	_finish.set_shader_parameter("wind",time)
	var open := smoothstep(.02,.49,progress)
	var seize := smoothstep(.52,1.,progress)
	_mask.rotation = Vector3(.39*(1.-open)-.06*seize,.04*sin(time*9.),.34*(1.-seize)+.032*sin(19.*time))
	_jaw.rotation.x = .04+.54*seize+.041*sin(time*33.)
	for i in 2:
		var side := 2.*i-1.
		var lift := .045*side*sin(time*7.)
		var shoulder := Vector3(.28*side,-.325,-.23)
		var elbow := Vector3(.39*side,-.74,-.41).lerp(Vector3(.73*side,-.38+lift,-.15),open)
		var wrist := Vector3(.14*side,-.56,-.03).lerp(Vector3(.94*side,-.2+lift,.18),open)
		elbow = elbow.lerp(Vector3(.59*side,-.54,.042),seize)
		wrist = wrist.lerp(Vector3(.27*side,-.19,.21),seize)
		_link(_arms[i],shoulder,elbow)
		_link(_wrists[i],elbow,wrist)
		_hands[i].position = wrist
		_hands[i].rotation = Vector3(.47-.58*seize,side*(-.21-.31*seize),side*(.19+.44*seize))
