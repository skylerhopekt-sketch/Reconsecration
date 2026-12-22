extends Node3D
## World coordinates. One contiguous service cellar and a natural vault
## directly beneath the courtyard. The controller supplies the walkable hull.
const FLOOR := -8.0
const ROOF := -2.5
const TREES := [Vector3(19,FLOOR,9),Vector3(5.65,FLOOR,18.9)]
const JARS := [Vector3(18.23,-7.38,9),Vector3(5.65,-7.38,18.13)]
const MASONRY := [Color("746d61"),Color("7a736c"),Color("625c59"),Color("8e8473")]
const ROCK := [Color("584e46"),Color("675d51"),Color("4b4941"),Color("6a6459")]
const MORTAR := Color("302f2d")
const IRON := Color("443932")
const GOLD := Color("c1904a")
const WAX := Color("aa211c")
const ROPE := Color("c59c62")
enum { STONE, BARK, METAL, GLAZE, GLOW }
const FINISH := """
shader_type spatial;
varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec3 p = pos;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.84;
	if (UV.x < 0.5) {
		// Folded bands of mineral deposits, with damp seams along the grain.
		float ripple = sin(p.x*2.7+p.z*3.2)+sin(4.5*p.z-1.6*p.x+1.9*p.y);
		float layer = sin(p.y*19.5+p.x*3.4+p.z*2.2+ripple*1.8);
		float sand = sin(p.y*109.0+p.x*71.0-ripple*12.0)*sin(p.z*83.0-p.x*45.0);
		float wet = smoothstep(0.65,1.0,layer)*0.64;
		ALBEDO *= 0.92+0.09*layer+0.09*ripple+0.11*sand;
		ROUGHNESS -= wet*0.6;
	} else if (UV.x < 1.5) {
		float vein = 2.1*sin(p.y*5.1+p.x*4.5)+1.6*sin(p.z*8.1-p.y*2.8);
		float grain = sin((p.x+p.z)*102.0+vein*4.6);
		ALBEDO *= 0.93+0.13*grain+0.15*sin((p.x-p.z)*37.0+vein);
	} else if (UV.x < 2.5) {
		METALLIC = 0.58;
		ROUGHNESS = 0.42;
	} else if (UV.x < 3.5) {
		ROUGHNESS = 0.22;
	} else {
		EMISSION = COLOR.rgb*2.6;
	}
}
"""

var _mesh: SurfaceTool
var _surface: int = STONE
var _material := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()
var _jars: Array[MeshInstance3D] = []
var _buds: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _clock := 0.0


func setup() -> void:
	if not _jars.is_empty():
		return
	_rng.seed = 607513
	_material.shader = Shader.new()
	_material.shader.code = FINISH
	_begin(STONE)
	_cellar()
	_finish("Masonry and ladder")
	_begin(STONE)
	_cave()
	_finish("Limestone vault")
	for i in 2:
		var centre: Vector3 = TREES[i]
		var front := centre.direction_to(Vector3(JARS[i].x,FLOOR,JARS[i].z))
		var wood := Color("847356") if i == 0 else Color("97603e")
		_begin(BARK)
		_root_system(centre,front,wood,i)
		_finish("Olive roots" if i == 0 else "Lemon roots")
		_begin(GLAZE)
		_jar(JARS[i],front,i)
		_jars.append(_finish("Sealed jar %d" % i))
		_begin(BARK)
		_sprouts(JARS[i],front,i)
		_buds.append(_finish("New growth %d" % i))
		_lights.append(_light(JARS[i]+front*.53+Vector3.UP*.35,Color("ff592d"),1.0,3.5))
		_light(centre-front*.81+Vector3.UP*3.98,Color("86babb"),1.12,5.2)
	refresh([0,0])


func refresh(stages: Array[int], informed := false) -> void:
	for i in _jars.size():
		var stage := stages[i]
		_jars[i].visible = informed and stage == 0
		_buds[i].visible = stage == 3
		_lights[i].visible = informed or _buds[i].visible
		_lights[i].light_color = Color("ffce7a") if stage == 3 else Color("ff492c") if stage == 0 else Color("87a4aa")
		_lights[i].omni_range = 5.2 if stage == 3 else 3.5
	animate(0.0)


func animate(delta: float) -> void:
	_clock += delta
	for i in _lights.size():
		var pulse := sin(2.76*_clock+2.1*i)+.34*sin(5.52*_clock+1.2*i)
		_lights[i].light_energy = 1.62+.04*pulse if _buds[i].visible else .84+.21*pulse if _jars[i].visible else .31


func _light(p: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = p
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.light_size = .18
	add_child(lamp)
	return lamp


# SurfaceTool batches stone, wood and metal in a single draw per section.
func _begin(style: int) -> void:
	_surface = style
	_mesh = SurfaceTool.new()
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish(label: String) -> MeshInstance3D:
	_mesh.index()
	var draw := MeshInstance3D.new()
	draw.name = label
	draw.mesh = _mesh.commit()
	draw.material_override = _material
	add_child(draw)
	_mesh = null
	return draw


func _tri(a: Vector3, b: Vector3, c: Vector3, outwards: Vector3, tint: Color) -> void:
	var n := (c-a).cross(b-a)
	if n.length_squared() < 1.0e-16:
		return
	var flip := n.dot(outwards)<0.0
	_mesh.set_uv(Vector2(_surface,0))
	_mesh.set_normal((-n if flip else n).normalized())
	_mesh.set_color(tint.srgb_to_linear())
	_mesh.add_vertex(a)
	_mesh.add_vertex(c if flip else b)
	_mesh.add_vertex(b if flip else c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, tint: Color) -> void:
	_tri(a,b,c,normal,tint)
	_tri(a,c,d,normal,tint)


func _box(p: Vector3, size: Vector3, tint: Color, frame := Basis.IDENTITY) -> void:
	var edges := [frame.x*size.x*.5,frame.y*size.y*.5,frame.z*size.z*.5]
	for i in 3:
		var x: Vector3 = edges[(i+1)%3]
		var y: Vector3 = edges[(i+2)%3]
		for s: int in [-1,1]:
			var n: Vector3 = edges[i]*s
			var c := p+n
			_quad(c-x-y,c+x-y,c+x+y,c-x+y,n,tint)


func _radial(angle: float) -> Vector3:
	return Vector3(cos(angle),0,sin(angle))


# Transport the cross-section along the bend so the bark follows each fork.
func _tube(path: Array, radii: Array, tint: Color, sides := 7) -> void:
	var prev := PackedVector3Array()
	var axis := Vector3.RIGHT
	for j in path.size():
		var p: Vector3 = path[j]
		var tangent: Vector3 = path[mini(j+1,path.size()-1)]-path[maxi(0,j-1)]
		tangent = tangent.normalized()
		if absf(axis.dot(tangent)) > .97:
			axis = Vector3.UP if absf(tangent.y)<.9 else Vector3.RIGHT
		var across := tangent.cross(axis).normalized()
		axis = across.cross(tangent)
		var ring := PackedVector3Array()
		for k in sides:
			var a := TAU*k/sides
			var r: float = radii[j]
			if _surface == BARK:
				r *= 1.0+.093*sin(3*a+j*.48)
			ring.append(p+(axis*cos(a)+across*sin(a))*r)
		for k in sides:
			var n := (k+1)%sides
			if j:
				var normal := (ring[k]+ring[n])*.5-p
				var c := tint.darkened(.135) if _surface == BARK and k%3 == 0 else tint
				_quad(prev[k],prev[n],ring[n],ring[k],normal,c)
			if j == 0 or j == path.size()-1:
				_tri(ring[k],ring[n],p,-tangent if j == 0 else tangent,tint)
		prev = ring


func _bar(a: Vector3, b: Vector3, radius: float, tint: Color, sides := 8) -> void:
	_tube([a,b],[radius,radius],tint,sides)


func _cellar() -> void:
	_box(Vector3(12.5,FLOOR-.082,-2.5),Vector3(21.1,.134,15.12),MORTAR)
	for i in 15:
		for j in 11:
			_box(Vector3(2.7+1.4*i,FLOOR-.042,-10+(j+.5)*15.0/11),Vector3(1.389,.08,1.352),
				MASONRY[_rng.randi_range(0,3)].darkened(.27))
	_box(Vector3(12.5,ROOF+.105,-2.5),Vector3(21.1,.21,15.1),Color("51473f"))
	_wall(Vector3(2,FLOOR,-10),Vector3(23,FLOOR,-10),Vector3.BACK)
	_wall(Vector3(2,FLOOR,-10),Vector3(2,FLOOR,5),Vector3.RIGHT)
	_wall(Vector3(23,FLOOR,-10),Vector3(23,FLOOR,5),Vector3.LEFT)
	for s: int in [-1,1]:
		var edge := 2.0 if s < 0 else 14.5
		for side: int in [-1,1]:
			_wall(Vector3(edge,FLOOR,5),Vector3(edge+8.5,FLOOR,5),Vector3.BACK*side)
		for z: float in [-9.8,-6.35,-2.5,1.35,4.8]:
			var x := 12.5+s*10.34
			_box(Vector3(x,FLOOR+2.72,z),Vector3(.207,5.44,.38),Color("85776a"))
			for y: float in [.22,4.45,5.22]:
				_box(Vector3(x,FLOOR+y,z),Vector3(.265,.24,.536),Color("544c44"))
			_box(Vector3(x-s*.61,FLOOR+4.88,z),Vector3(1.64,.32,.32),
				Color("726655"),Basis(Vector3.BACK,-s*PI*.25))
	for x: float in [5.45,9.0,16.,19.55]:
		_box(Vector3(x,FLOOR+2.75,-9.834),Vector3(.42,5.5,.22),Color("716459"))
	for z: float in [-9.8,-6.35,-2.5,1.35,4.8]:
		_box(Vector3(12.5,ROOF-.136,z),Vector3(20.8,.28,.33),Color("4e4038"))
	_arch()
	_ladder()
	_lantern(Vector3(6.65,FLOOR+4.31,-9.49))
	_lantern(Vector3(12.5,FLOOR+3.77,4.64))


func _wall(a: Vector3, b: Vector3, inward: Vector3) -> void:
	var along := a.direction_to(b)
	var length_m := a.distance_to(b)
	var basis := Basis(along,Vector3.UP,along.cross(Vector3.UP))
	_box((a+b)*.5+Vector3.UP*2.75-inward*.004,Vector3(length_m,5.5,.009),MORTAR,basis)
	var step := length_m/ceilf(length_m/1.14)
	for y in 12:
		var start := -.5*step if y%2 else 0.0
		while start < length_m-.002:
			var left := maxf(0,start)
			var right := minf(length_m,start+step)
			var p := a+along*(left+right)*.5+Vector3.UP*((y+.5)*5.5/12)
			var deep := _rng.randf_range(.045,.082)
			_box(p+inward*deep*.5,Vector3(right-left-.014,.442,deep),MASONRY[_rng.randi_range(0,3)],basis)
			start += step


func _arch() -> void:
	var centre := Vector3(12.5,FLOOR+2.5,5)
	for s: int in [-1,1]:
		for j in 6:
			_box(Vector3(12.5+2.18*s,FLOOR+(j+.5)*2.5/6,5),Vector3(.36,.405,.49),MASONRY[j%4])
	# Fill the spandrels above the opening and pick out each voussoir.
	for i in 19:
		var a := PI*i/19
		var b := PI*(i+1)/19
		var mid := (a+b)*.5
		var u := Vector3(cos(a),sin(a),0)
		var v := Vector3(cos(b),sin(b),0)
		for side: int in [-1,1]:
			var front := Vector3.BACK*side
			var p := centre+front*.122
			_quad(p+u*2.16,p+v*2.16,p+Vector3(v.x*2.16,3,0),p+Vector3(u.x*2.16,3,0),front,MORTAR)
		var key := i == 9
		var h := .48 if key else .345
		_box(centre+(u+v).normalized()*(2.0+h*.5),Vector3(h,.361,.56 if key else .47),
			Color("c4af8a") if key else MASONRY[i%4],Basis(Vector3.BACK,mid))


func _ladder() -> void:
	_surface = BARK
	for side: int in [-1,1]:
		_box(Vector3(6.65+side*.39,FLOOR+2.72,-9.8),Vector3(.075,5.44,.086),Color("744b2a"))
	for j in 16:
		var p := Vector3(6.65,FLOOR+.26+j*.325,-9.8)
		_bar(p-Vector3.RIGHT*.422,p+Vector3.RIGHT*.422,.034,Color("af7c4f"))
	_surface = METAL
	for side: int in [-1,1]:
		for y: float in [.1,1.64,3.26,4.88]:
			_box(Vector3(6.65+side*.39,FLOOR+y,-9.848),Vector3(.095,.102,.205),IRON)
	_box(Vector3(6.65,ROOF-.057,-9.37),Vector3(1.37,.13,1.23),IRON)
	for j in 6:
		_box(Vector3(6.125+.21*j,ROOF-.13,-9.36),Vector3(.195,.025,1.143),Color("584439"))


func _lantern(p: Vector3) -> void:
	_surface = METAL
	_bar(p+Vector3.UP*.13,Vector3(p.x,ROOF,p.z),.018,IRON)
	_bar(p-Vector3.UP*.225,p-Vector3.UP*.15,.158,GOLD,12)
	_tube([p+Vector3.UP*.159,p+Vector3.UP*.25],[.2,.085],GOLD,12)
	for i in 6:
		var spoke := p+_radial(i*PI/3)*.117
		_bar(spoke-Vector3.UP*.16,spoke+Vector3.UP*.16,.011,IRON,6)
	_surface = GLOW
	_bar(p-Vector3.UP*.154,p+Vector3.UP*.164,.103,Color("ffc067"),12)
	_light(p+Vector3.DOWN*.23,Color("ffbf79"),2.45,7.65)


func _cave() -> void:
	# A flat walking surface with colour shifts across the sediment. The
	# split ceiling and scarps overlap at their seams to keep out daylight.
	_box(Vector3(12.5,FLOOR-.098,13.5),Vector3(21.2,.192,17.0),Color("55483c"))
	_scarp(Vector3(2,FLOOR,5),Vector3(2,FLOOR,22),Vector3.RIGHT)
	_scarp(Vector3(23,FLOOR,5),Vector3(23,FLOOR,22),Vector3.LEFT)
	_scarp(Vector3(2,FLOOR,22),Vector3(23,FLOOR,22),Vector3.FORWARD)
	for x in 21:
		for z in 17:
			var p := _vault(x,z)
			var q := _vault(x+1,z)
			var r := _vault(x+1,z+1)
			var s := _vault(x,z+1)
			_quad(p,q,r,s,Vector3.DOWN,ROCK[_rng.randi_range(0,3)].darkened(.22))
			if _rng.randf()<.16:
				var h := _rng.randf_range(.35,1.43)
				var at := p.lerp(r,.5)
				for k in 3:
					var tip := at+Vector3(_rng.randf_range(-.28,.28),0,_rng.randf_range(-.28,.28))
					_tube([tip+Vector3.UP*.43,tip-Vector3.UP*h*.36,tip-Vector3.UP*h],
						[.29,.11,.009],ROCK[(z+k)%4],6)
					h *= .65
	_light(Vector3(12.6,FLOOR+4.1,13.6),Color("7494a2"),.78,9.2)


func _vault(x: int, z: int) -> Vector3:
	var y := ROOF-.245+.134*sin(x*3.57+z*1.86)+.088*cos(x-z*2.87)
	return Vector3(1.95+x*1.005,y,4.95+z*1.006)


func _scarp(a: Vector3, b: Vector3, inward: Vector3) -> void:
	var count := ceili(a.distance_to(b)*1.36)
	var last := PackedVector3Array()
	for row in 10:
		var belt := PackedVector3Array()
		for j in count+1:
			var t := float(j)/count
			var p := a.lerp(b,t)
			var rise := row*.655-.185
			if j > 0 and j < count:
				p += inward*_rng.randf_range(.025,.278)+a.direction_to(b)*_rng.randf_range(-.225,.225)
				rise += .12*sin(t*17.23+row*.46)
			belt.append(p+Vector3.UP*rise)
			if row > 0 and j > 0:
				var tint: Color = ROCK[_rng.randi_range(0,3)]
				if row <= 2:
					tint = tint.lerp(Color("343929"),.52)
				_quad(last[j-1],last[j],belt[j],belt[j-1],inward,tint)
		last = belt


func _root_system(base: Vector3, front: Vector3, tint: Color, tree: int) -> void:
	var up := Vector3.UP
	var right := up.cross(front)
	var offset := tree*1.78
	# Three thick strands lock together as the taproot drops out of the roof.
	for j in 3:
		var path := []
		var widths := []
		for k in 16:
			var t := k/15.0
			var a := offset+j*TAU/3.0+4.24*t+.33*sin(11.0*t+j)
			var centre := base+up*(5.92*t-.13)
			centre += right*.08*sin(8.0*t)+front*.08*sin(10.0*t)
			path.append(centre+_radial(a)*(.145+.036*cos(t*15)))
			widths.append(.142+.146*pow(t,4)+.067*pow(1.0-t,5)+.021*sin(j+t*19))
		_tube(path,widths,tint.darkened(j*.125),10)
	for j in 9:
		var a := j*TAU/9+offset
		var ray := _radial(a)
		var side := up.cross(ray)
		var span := _rng.randf_range(1.85,3.05)
		var start := base+up*_rng.randf_range(2.85,4.1)
		var elbow := base+ray*.73+up*_rng.randf_range(4.04,4.58)+side*.23
		var fork := base+ray*span*.62+up*_rng.randf_range(4.36,4.99)
		var tip := base+ray*span+side*.37+up*5.76
		_tube([start,start.lerp(elbow,.57)-side*.22,elbow,fork,
			fork.lerp(tip,.52)-side*.31,tip],[.135,.203,.169,.118,.091,.04],tint.darkened(j*.027),9)
		for s: int in [-1,1]:
			var knot := fork+side*s*.55+up*.06
			var split := knot+ray*.28+side*s*.27+up*.43
			_tube([elbow,fork,knot,split,split+up*.93+side*s*.35],[.052,.077,.061,.04,.008],tint,7)
			# Fine pendant roots have their own twists and side shoots.
			var strand := knot+side*s*.18-up*_rng.randf_range(.35,1.26)
			var kink := knot.lerp(strand,.56)+ray*.15
			_tube([knot,kink,strand,strand+up*-.36+side*.14],[.044,.026,.019,.002],tint.darkened(.21),6)
			_tube([kink,kink+side*.18-up*.11,kink-up*.44+side*.22],[.014,.011,.002],tint,5)
	# Curl the lower roots around the vessel, leaving its front exposed.
	for j in 8:
		var ray := _radial(j*TAU/8+offset)
		var toe := base+ray*.54
		_tube([base+up*1.42,base+ray*.264+up*.87,
			toe+up*.37-ray*.094,toe-up*.065],[.098,.148,.129,.07],tint.darkened(.23),8)
	var seat := base+front*.77+up*.322
	_tube([base+up*.31,seat-front*.23-up*.086,seat],[.275,.222,.175],tint.darkened(.27),10)
	for s: int in [-1,1]:
		var arm := right*s
		var wrist := seat+arm*.231+up*.07
		_tube([base+up*1.84,base+front*.29+arm*.19+up*1.31,
			wrist-front*.16+up*.45,wrist,seat+front*.10],[.139,.13,.088,.072,.036],tint,9)
		_tube([wrist,wrist+arm*.048+front*.055+up*.18,
			wrist+front*.044+up*.227],[.035,.018,.003],tint.lightened(.11),6)
		_tube([seat,seat+arm*.19-up*.081,base+arm*.23+front*.524-up*.04],[.095,.083,.042],tint.darkened(.18),7)


func _jar(p: Vector3, front: Vector3, tree: int) -> void:
	var up := Vector3.UP
	var right := up.cross(front)
	var body := Color("243e37") if tree == 0 else Color("55311f")
	# Glazed belly, turned foot, a short neck and a raised shoulder.
	var profile := [-.26,-.24,-.197,-.152,.084,.13,.163,.181,.219,.234]
	var radii := [.118,.139,.141,.168,.17,.154,.107,.102,.113,.113]
	var points := []
	for y: float in profile:
		points.append(p+up*y)
	_tube(points,radii,body,24)
	_bar(p+up*.208,p+up*.261,.089,Color("7e512c"),18)
	# A deep red wax cap runs down over the lip in uneven fingers.
	_tube([p+up*.204,p+up*.231,p+up*.262,p+up*.28],[.124,.131,.114,.087],WAX,22)
	for j in 11:
		var outward := _radial(j*2.4)
		var drop := _rng.randf_range(.025,.085)
		var start := p+outward*.115+up*.236
		_tube([start,start-up*.035,start-up*(.039+drop)-outward*.005],
			[.021,.017,.008],WAX.darkened(.12),6)
	_surface = BARK
	for j in 4:
		var path := []
		var widths := []
		for k in 25:
			var a := k*TAU/24
			var y := .156+.012*j+.006*cos(a*3.0+.96*j)
			path.append(p+_radial(a)*(.126-.004*j)+up*y)
			widths.append(.008)
		_tube(path,widths,ROPE,5)
	for s: int in [-1,1]:
		var shoulder := p+front*.132+right*s*.046+up*.17
		_tube([shoulder,p+front*.171+right*s*.044+up*.089,
			p+front*.174+right*s*.012+up*.024],[.007,.007,.007],ROPE,6)
	_surface = METAL
	for y: float in [-.156,.081]:
		_bar(p+up*y,p+up*(y+.012),.172,GOLD.darkened(.3),24)
	var seal := p+front*.177+up*.014
	_surface = GLAZE
	_bar(seal-front*.012,seal+front*.015,.056,WAX,18)
	_surface = GLOW
	for s: int in [-1,1]:
		var face := seal+front*.017
		_tube([face-up*.033,face+right*.024*s,face+up*.033],[.003,.003,.003],Color("ff722b"),5)
	_bar(seal+front*.012,seal+front*.021,.008,Color("ffb740"))


func _sprouts(p: Vector3, front: Vector3, tree: int) -> void:
	var side := Vector3.UP.cross(front)
	for j in 5:
		var root := p-Vector3.UP*.273+side*(j-2)*.059
		var tip := root+side*(j-2)*.081+Vector3.UP*(.48+.19*sin(j*1.88))
		var elbow := root.lerp(tip,.49)+front*.083
		_tube([root,elbow,tip],[.012,.01,.004],Color("74924a"),6)
		for k in 5:
			var b := root.lerp(tip,(k+1)*.2)
			b += front*.083*(1.0-absf((k+1)*.4-1.0))
			var end := b+side*(.137 if k%2 else -.137)+Vector3.UP*.091
			var w := (.031 if tree == 0 else .054)
			var mid := b.lerp(end,.5)+front*.023
			var color := Color("a6b969") if tree == 0 else Color("88ad42")
			for s: int in [-1,1]:
				var rib := b.lerp(end,.5)+Vector3.UP*w*s
				_quad(b,rib,end,mid,front,color)
				_quad(b,rib,end,mid,-front,color.darkened(.23))
		_surface = GLOW
		_bar(tip,tip+Vector3.UP*.032,.013,Color("ffd16d"))
		_surface = BARK
