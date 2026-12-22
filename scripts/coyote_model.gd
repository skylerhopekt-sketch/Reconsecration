extends Node3D
## A seated coyote, facing +Z. The paws rest on the parent's XZ plane.
## All the sculpture profiles below are in millimetres in the same rest pose.

const BLACK := Color("201b21")
const SABLE := Color("493735")
const GRIZZLE := Color("716052")
const RUSSET := Color("ae5c31")
const OCHRE := Color("c28548")
const FAWN := Color("dda562")
const WHEAT := Color("f1ce92")
const BONE := Color("ffedce")
const AMBER := Color("ffb435")

# Opaque fur picks up real light from the room. The guard hairs catch a
# second, moving gold light at grazing angles, even in a dark sanctuary.
const COAT := """
shader_type spatial;
render_mode cull_disabled;
void fragment() {
	float fur = UV2.x;
	float hair = UV.x * 180.0 + 2.2 * sin(UV.y * 17.0 + UV.x * 12.0);
	float detail = 1.0 - smoothstep(0.6, 3.0, fwidth(hair));
	float streak = sin(hair) * sin(1.72 * hair + UV.y * 21.0);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);
	float light = 0.88 + 0.12 * sin(2.4 * TIME + UV.y * 7.0);
	vec3 coat = COLOR.rgb * (1.0 + 0.24 * fur * detail * streak);
	ALBEDO = coat;
	ROUGHNESS = mix(0.37, 0.93, fur);
	EMISSION = coat * (0.25 + UV2.y) + vec3(2.42, 0.98, 0.24) * edge * fur * light;
}
"""

var _skin := ShaderMaterial.new()
var _surface := SurfaceTool.new()
var _vertex_count := 0
var _origin := Vector3.ZERO
var _breast: MeshInstance3D
var _head: MeshInstance3D
var _jaw: MeshInstance3D
var _ears: Array[MeshInstance3D] = []
var _eyes: Array[MeshInstance3D] = []


func _start(hinge := Vector3.ZERO) -> void:
	_origin = hinge
	_vertex_count = 0
	_surface.clear()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish(parent: Node3D, hinge: Vector3, label: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = _surface.commit()
	part.material_override = _skin
	part.position = (_origin-hinge)*.001
	parent.add_child(part)
	return part


# Each row holds x, y, z, the two radii, coat and optional bib colours.
# On the brush and muzzle the sections follow a horizontal spine instead.
func _loft(rows: Array, horizontal := false, sides := 24, fur := 1., glow := 0.,
		model_space := Transform3D.IDENTITY) -> void:
	var points := PackedVector3Array()
	var shades := PackedColorArray()
	var lengths := PackedFloat32Array()
	var last := rows.size()-1
	var centers := PackedVector3Array()
	for row: Array in rows:
		centers.append(Vector3(row[0],row[1],row[2]))
	for i in rows.size():
		var row: Array = rows[i]
		var right := Vector3.RIGHT
		var outer := Vector3.BACK
		if horizontal:
			var axis := centers[mini(last,i+1)]-centers[maxi(i-1,0)]
			right = axis.cross(Vector3.UP).normalized()
			outer = Vector3.UP
		lengths.append(0. if i == 0 else lengths[i-1]+centers[i-1].distance_to(centers[i])*.001)
		for j in sides:
			var angle := TAU*j/sides
			var position3: Vector3 = centers[i]+right*row[3]*sin(angle)+outer*row[4]*cos(angle)
			points.append((model_space*position3-_origin)*.001)
			var tone: Color = row[5]
			if row.size() > 6:
				var edge: float = row[7] if row.size() > 7 else .55
				tone = tone.lerp(row[6],smoothstep(edge-.21,edge+.16,cos(angle)))
			shades.append(tone.srgb_to_linear())
	var start := _vertex_count
	_vertex_count += rows.size()*(sides+1)
	for i in rows.size():
		for j in sides+1:
			var k := j%sides
			var at := i*sides+k
			var across := points[i*sides+(k+1)%sides]-points[i*sides+(k+sides-1)%sides]
			var along := points[mini(i+1,last)*sides+k]-points[maxi(i-1,0)*sides+k]
			_surface.set_normal(across.cross(along).normalized())
			_surface.set_color(shades[at])
			_surface.set_uv(Vector2(TAU*j/sides,lengths[i]))
			_surface.set_uv2(Vector2(fur,glow))
			_surface.add_vertex(points[at])
			if i > 0 and j > 0:
				var d := start+i*(sides+1)+j
				var a := d-sides-2
				for index in [a,d,a+1,a,d-1,d]:
					_surface.add_index(index)


func _oval(at: Vector3, radii: Vector3, color: Color, angles := Vector3.ZERO,
		fur := 1., glow := 0.) -> void:
	var rows := []
	for i in 9:
		var a := lerpf(-1.564,1.564,i/8.)
		rows.append([0,radii.y*sin(a),0,radii.x*cos(a),radii.z*cos(a),color])
	_loft(rows,false,16,fur,glow,Transform3D(Basis.from_euler(angles),at))


func _legs() -> void:
	_loft([[0,5,-163,86,118,GRIZZLE],[0,76,-161,188,209,GRIZZLE],
		[0,226,-142,212,229,SABLE,GRIZZLE],[0,380,-80,184,207,GRIZZLE,FAWN],
		[0,532,-16,161,182,GRIZZLE,WHEAT],[0,673,21,134,154,SABLE,WHEAT],
		[0,742,32,74,89,SABLE]])
	for s: int in [-1,1]:
		# Folded thigh, hock and the foot beside each straight foreleg.
		_loft([[175*s,2,-111,46,133,SABLE],[192*s,58,-112,94,168,GRIZZLE],
			[198*s,167,-97,103,182,GRIZZLE,OCHRE],[185*s,283,-79,114,156,OCHRE,FAWN],
			[172*s,352,-46,93,111,GRIZZLE,FAWN],[138*s,414,-43,32,62,GRIZZLE]])
		_oval(Vector3(220*s,44,7),Vector3(56,42,119),FAWN)
		# The wrists taper before the paws flatten and spread on the slab.
		_loft([[115*s,34,226,40,50,WHEAT],[115*s,91,204,42,42,WHEAT],
			[117*s,140,187,35,38,FAWN],[118*s,262,165,39,42,OCHRE,FAWN],
			[126*s,380,143,47,58,OCHRE,FAWN],[134*s,435,107,52,79,GRIZZLE,OCHRE],
			[132*s,543,65,67,98,GRIZZLE,OCHRE],[118*s,651,27,57,86,GRIZZLE],
			[94*s,717,20,20,56,SABLE]])
		for foot in 2:
			var x := (115 if foot == 0 else 216)*s
			var z := 242 if foot == 0 else 100
			_oval(Vector3(x,37,z),Vector3(55,37,73),WHEAT)
			for i in 4:
				var edge := i == 0 or i == 3
				var toe := Vector3(x+(i-1.5)*26,26,z+(38 if edge else 53))
				_oval(toe,Vector3(16,25,31),FAWN if edge else WHEAT)
				_oval(toe+Vector3(0,-10,27),Vector3(5,7,11),GRIZZLE,Vector3(.34,0,0),0.)
	# The black-tipped brush curls from the rump to the opposite paw.
	_loft([[25,172,-321,49,55,GRIZZLE],[225,128,-352,78,82,GRIZZLE,SABLE],
		[368,104,-228,93,97,OCHRE,GRIZZLE],[415,109,-44,104,108,FAWN,GRIZZLE],
		[408,112,132,107,111,FAWN,GRIZZLE],[362,112,262,103,110,FAWN,GRIZZLE],
		[284,94,372,93,92,WHEAT,OCHRE],[197,75,419,77,73,WHEAT,GRIZZLE],
		[120,61,438,64,60,OCHRE,SABLE],[51,46,431,55,44,SABLE,BLACK],
		[-31,34,406,34,32,BLACK],[-101,19,365,1,1,BLACK]],true)


func _ruff() -> void:
	_loft([[0,300,94,8,12,OCHRE,FAWN],[0,375,103,51,49,OCHRE,FAWN],
		[0,455,105,87,88,OCHRE,WHEAT,.2],
		[0,543,71,122,151,GRIZZLE,WHEAT,.39],[0,634,48,158,196,GRIZZLE,BONE,.54],
		[0,701,43,178,198,SABLE,WHEAT,.32],[0,795,76,165,161,GRIZZLE,WHEAT,.43],
		[0,887,101,141,131,GRIZZLE,BONE,.34],[0,997,143,119,88,OCHRE,BONE],
		[0,1053,147,78,72,OCHRE]])
	for s: int in [-1,1]:
		for i in 4:
			var x := 112+i*9
			var y := 588+i*52
			var z := 158-i*35
			_loft([[(x+54)*s,y-47,z-33,1,1,FAWN],[(x+9)*s,y+42,z-5,44,54,OCHRE,WHEAT],
				[(x-29)*s,y+111,z+12,41,52,GRIZZLE,FAWN],[(x-40)*s,y+144,z+5,9,16,GRIZZLE]],false,12)


func _face() -> void:
	_loft([[0,842,175,49,62,WHEAT],[0,889,188,125,104,FAWN,BONE],
		[0,938,185,151,122,FAWN,WHEAT,.28],[0,985,177,148,131,OCHRE,FAWN],
		[0,1035,165,135,137,GRIZZLE,FAWN,.38],[0,1088,146,122,114,SABLE,OCHRE,.58],
		[0,1125,135,81,84,SABLE,GRIZZLE],[0,1139,128,19,25,SABLE],[0,1141,128,1,1,SABLE]])
	for s: int in [-1,1]:
		# Tapered cheek whiskers flare beneath the dark eye stripes.
		for i in 3:
			var x := 124+i*16
			var y := 844+i*41
			var z := 167-i*23
			_loft([[x*s,y,z-66,1,1,WHEAT],[(x-6)*s,y+59,z+12,33,91,FAWN,BONE],
				[100*s,y+107,z+31,38,89,OCHRE,WHEAT],[82*s,y+146,z+22,18,41,GRIZZLE]],false,14)
		_oval(Vector3(95*s,952,266),Vector3(60,32,23),WHEAT,Vector3(0,.57*s,.17*s))
		_oval(Vector3(78*s,993,287),Vector3(61,30,25),SABLE,Vector3(0,.54*s,.23*s))
		_oval(Vector3(74*s,1025,276),Vector3(49,14,23),WHEAT,Vector3(0,.46*s,.15*s))
		_oval(Vector3(44*s,967,323),Vector3(15,47,18),SABLE,Vector3(-.43,.42*s,.48*s))
	# Long nasal bridge, pale whisker pads, lip and charcoal nose leather.
	_loft([[0,948,242,99,82,FAWN,OCHRE],[0,951,306,67,66,WHEAT,OCHRE,.08],
		[0,935,374,52,48,BONE,FAWN,.14],[0,927,442,48,38,BONE,OCHRE,.36],
		[0,924,477,33,27,WHEAT,GRIZZLE],[0,924,492,7,11,SABLE]],true)
	_oval(Vector3(0,888,397),Vector3(51,11,87),BLACK,Vector3.ZERO,0.)
	for s: int in [-1,1]:
		_oval(Vector3(29*s,914,437),Vector3(25,25,48),BONE)
		for i in 3:
			_oval(Vector3((32+i*8)*s,912+i*5,482-i*8),Vector3(2,2,3),GRIZZLE,Vector3.ZERO,0.)
	_loft([[0,911,473,9,11,BLACK],[0,930,475,36,29,BLACK],
		[0,951,476,41,29,BLACK],[0,960,473,36,26,SABLE],[0,966,469,16,13,SABLE],
		[0,968,469,1,1,BLACK]],false,20,0.)
	for s: int in [-1,1]:
		_oval(Vector3(21*s,944,501),Vector3(11,6,4),Color("09090b"),Vector3(0,.36*s,-.3*s),0.)


func _ear(s: int) -> void:
	_loft([[77*s,1037,134,51,49,SABLE],[93*s,1091,123,69,53,GRIZZLE,FAWN,.29],
		[117*s,1149,114,74,47,OCHRE,WHEAT,.32],[137*s,1207,112,55,36,OCHRE,FAWN,.39],
		[157*s,1271,116,26,22,SABLE,OCHRE],[164*s,1301,118,9,10,SABLE],
		[165*s,1311,118,1,1,BLACK]])
	_loft([[91*s,1091,170,2,3,WHEAT],[112*s,1135,160,46,11,RUSSET,SABLE,.21],
		[133*s,1197,148,37,9,RUSSET,BLACK,.07],[151*s,1254,140,16,6,RUSSET,SABLE],
		[161*s,1289,131,1,1,GRIZZLE]],false,16,.38)
	for i in 3:
		var x := 87+i*19
		_loft([[x*s,1091,161,12,11,FAWN],[(x+5)*s,1122,171,11,8,WHEAT],
			[(x+19)*s,1168-i*10,165,1,1,WHEAT]],false,10)


func _eye(s: int) -> void:
	var at := Vector3(76*s,996,309)
	var tilt := Vector3(0,.45*s,.19*s)
	_oval(at,Vector3(33,19,12),BLACK,tilt,0.)
	_oval(at+Vector3(3*s,0,6),Vector3(19,15,11),AMBER,tilt,0.,2.4)
	_oval(at+Vector3(4*s,1,16),Vector3(7,11,4),BLACK,tilt,0.)
	_oval(at+Vector3(-2,7,19),Vector3(3,3,3),BONE,tilt,0.,5.)


func build() -> void:
	if _head:
		return
	var shader := Shader.new()
	shader.code = COAT
	_skin.shader = shader
	var chest := Vector3(0,448,18)
	var neck := Vector3(0,938,134)
	_start()
	_legs()
	_finish(self,Vector3.ZERO,"Paws and brush")
	_start(chest)
	_ruff()
	_breast = _finish(self,Vector3.ZERO,"Ruff")
	_start(neck)
	_face()
	_head = _finish(_breast,chest,"Head")
	_start(Vector3(0,882,265))
	_loft([[0,869,225,57,45,WHEAT],[0,873,306,55,34,BONE,BLACK],
		[0,874,378,46,25,BONE,BLACK],[0,876,434,38,21,BONE,BLACK],
		[0,877,464,27,17,WHEAT,BLACK],[0,881,478,1,1,SABLE]],true,16)
	_oval(Vector3(0,883,390),Vector3(31,8,63),Color("9d4a43"),Vector3.ZERO,0.)
	_jaw = _finish(_head,neck,"Jaw")
	for s: int in [-1,1]:
		_start(Vector3(98*s,1085,118))
		_ear(s)
		_ears.append(_finish(_head,neck,"Ear%d" % s))
		_start(Vector3(76*s,996,309))
		_eye(s)
		_eyes.append(_finish(_head,neck,"Eye%d" % s))
	_surface.clear()


func pose(time: float, speaking: bool) -> void:
	var breath := sin(time*2.03)
	var listen := smoothstep(.25,.86,sin(.94*time))
	_breast.scale = Vector3(1.+.012*breath,1.+.009*breath,1.+.015*breath)
	_head.rotation = Vector3(.048+.034*breath,.079*sin(.81*time),.033*sin(1.32*time)+.11*listen)
	var syllable := maxf(0.,sin(17.*time)+.55*sin(24.1*time))
	_jaw.rotation.x = .035+.14*syllable if speaking else .008
	if speaking:
		_head.rotation.x += .021*sin(7.4*time)
	for i in 2:
		var twitch := smoothstep(.91,1.,sin(time*2.1+3.7*i))
		_ears[i].rotation.z = (1.-2.*i)*(.026*breath+.24*twitch)
		_ears[i].rotation.y = (1.-2.*i)*(.12+.21*twitch)
		_eyes[i].scale.y = 1.-.96*smoothstep(.996,1.,sin(time*1.36))
