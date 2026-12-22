extends Node3D
## Local +Z faces the player. The room owns the collider and pooled light.
## Parts sharing a primitive are instanced together, even across finishes.
enum { WOOD, METAL, GLAZE, MATTE, LAMP, FLAME }
const ROSE := Color("642924")
const SHADOW := Color("28161a")
const RED := Color("ac3122")
const BRASS := Color("ca8740")
const GOLD := Color("f6c572")
const BRONZE := Color("775034")
const PORCELAIN := Color("e7d7b8")
const LEAF := Color("59743c")
const ACCENTS := [Color("8c2520"), Color("176158"), Color("374c7c")]
const TILES := [Color("295453"), Color("30536d"), Color("65402d")]
const FINISH := """
shader_type spatial;
uniform vec3 votive : source_color;
uniform float clock;
varying flat float surface_id;
varying vec3 pos;

void vertex() {
	surface_id = floor(INSTANCE_CUSTOM.x*10.0+0.5);
	pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	if (surface_id > 4.5) {
		float tip = VERTEX.y+0.5;
		VERTEX.x += tip*tip*0.19*sin(clock*6.1+pos.x*9.0+sin(clock*11.3));
	}
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.68;
	if (surface_id < 0.5) {
		float x = pos.x+pos.z;
		float vein = sin(x*9.0+pos.y*27.0);
		float grain = sin(177.0*pos.y+vein*3.1+sin(x*14.0));
		ALBEDO *= 0.96+0.10*grain+0.06*vein;
		ROUGHNESS = 0.39;
	} else if (surface_id < 1.5) {
		METALLIC = 0.62;
		ROUGHNESS = 0.35;
	} else if (surface_id < 2.5) {
		ROUGHNESS = 0.25;
	} else if (surface_id > 3.5) {
		float flicker = 1.0+0.06*sin(clock*7.3+pos.x*5.7)+0.04*sin(clock*13.2);
		ALBEDO = votive*0.2;
		EMISSION = votive*flicker*(surface_id > 4.5 ? 3.2 : 1.1);
	}
}
"""

var cleared := false
var fed := false
var _level: int
var _accent: Color
var _finish := ShaderMaterial.new()
var _shapes := {}
var _batches := {}
var _worms := Node3D.new()
var _seal := Node3D.new()
var _gift := Node3D.new()


func setup(index: int) -> void:
	_level = posmod(index, 3)
	_accent = ACCENTS[_level]
	_finish.shader = Shader.new()
	_finish.shader.code = FINISH
	_prepare_shapes()
	_cabinet()
	_pavilion()
	_medallion()
	_offerings()
	_commit(self)

	_worms.name = "Binding"
	add_child(_worms)
	_coils()
	_commit(_worms)
	_seal.name = "Cinnabar"
	add_child(_seal)
	_paper_charm()
	_commit(_seal)
	_gift.name = "FreshOffering"
	add_child(_gift)
	_fruit(Vector3(0,.843,.285), .084, true)
	_commit(_gift)
	_shapes.clear()
	set_state(cleared, fed)


func set_state(new_cleared: bool, new_fed: bool) -> void:
	cleared = new_cleared
	fed = new_fed
	_worms.visible = not cleared
	_seal.visible = cleared
	_gift.visible = fed or cleared
	var glow := Color("ff4622")
	if cleared:
		glow = Color("ffdf98")
	elif fed:
		glow = Color("ff992b")
	_finish.set_shader_parameter("votive", glow)


func animate(time: float) -> void:
	_finish.set_shader_parameter("clock", time + _level * 1.87)


func _prepare_shapes() -> void:
	var post := CylinderMesh.new()
	post.height = 1.0
	post.radial_segments = 12
	post.rings = 0
	var dish := CylinderMesh.new()
	dish.bottom_radius = .25
	dish.height = 1.0
	dish.radial_segments = 24
	dish.rings = 0
	var oval := SphereMesh.new()
	oval.radial_segments = 14
	oval.rings = 7
	var rim := TorusMesh.new()
	rim.inner_radius = .465
	rim.outer_radius = .5
	rim.rings = 32
	rim.ring_segments = 6
	_shapes = {"Box":BoxMesh.new(), "Post":post, "Bowl":dish, "Oval":oval, "Rim":rim}


func _commit(root: Node3D) -> void:
	for key: String in _batches:
		var pieces: Array = _batches[key]
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = _shapes[key]
		mesh.use_colors = true
		mesh.use_custom_data = true
		mesh.instance_count = pieces.size()
		for i in pieces.size():
			mesh.set_instance_transform(i, pieces[i][0])
			mesh.set_instance_color(i, pieces[i][1])
			mesh.set_instance_custom_data(i, Color(.1 * pieces[i][2], 0, 0))
		var draw := MultiMeshInstance3D.new()
		draw.name = key
		draw.multimesh = mesh
		draw.material_override = _finish
		root.add_child(draw)
	_batches.clear()


func _part(shape: String, tint: Color, p: Vector3, size: Vector3, surface: int,
		turn := Basis.IDENTITY) -> void:
	if not _batches.has(shape):
		_batches[shape] = []
	var frame := Transform3D(turn * Basis.from_scale(size), p)
	_batches[shape].append([frame, tint.srgb_to_linear(), surface])


func _box(tint: Color, x: float, y: float, z: float, w: float, h: float, d: float,
		surface := WOOD, turn := Basis.IDENTITY) -> void:
	_part("Box", tint, Vector3(x,y,z), Vector3(w,h,d), surface, turn)


func _rod(tint: Color, a: Vector3, b: Vector3, r: float, surface := METAL) -> void:
	var turn := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	_part("Post", tint, (a+b)*.5, Vector3(r*2,a.distance_to(b),r*2), surface, turn)


func _rim(p: Vector3, diameter: float, tint := GOLD) -> void:
	_part("Rim", tint, p, Vector3.ONE*diameter, METAL, Basis(Vector3.RIGHT,PI*.5))


func _cabinet() -> void:
	_box(SHADOW,0,.36,0,1.29,.55,.654)
	_box(ROSE,0,.128,0,1.38,.085,.72)
	_box(BRASS,0,.167,0,1.383,.013,.724,METAL)
	_box(ROSE,0,.614,0,1.37,.10,.708)
	_box(BRASS,0,.654,0,1.402,.019,.74,METAL)
	_box(SHADOW,0,.679,0,1.454,.043,.77)
	_box(ROSE,0,.715,0,1.49,.03,.804)
	_box(BRASS,0,.705,.403,1.48,.007,.005,METAL)
	for side: int in [-1,1]:
		var x := side*.318
		for z: float in [-.282,.282]:
			_box(SHADOW,side*.576,.05,z,.135,.10,.135)
			_box(BRONZE,side*.576,.028,z,.144,.026,.144,METAL)
		_box(ROSE,x,.367,.329,.606,.38,.048)
		_box(_accent,x,.368,.355,.528,.302,.014)
		for sy: int in [-1,1]:
			_box(BRASS,x,.368+sy*.141,.365,.505,.007,.006,METAL)
			_box(BRASS,x+.25*sy,.368,.365,.007,.289,.006,METAL)
			for edge: int in [-1,1]:
				var p := Vector3(x+edge*.25,.368+sy*.141,.367)
				_rod(BRASS,p-Vector3(edge*.068,0,0),p-Vector3(0,sy*.068,0),.004)
		# Brass pulls set into raised octagonal escutcheons.
		_box(BRONZE,side*.146,.38,.369,.107,.107,.011,METAL,Basis(Vector3.BACK,PI*.25))
		_part("Oval",GOLD,Vector3(side*.146,.391,.385),Vector3(.044,.044,.032),METAL)
		_rim(Vector3(side*.146,.345,.39),.103)
		for j in 3:
			var bar := Basis(Vector3.BACK,PI*.25)
			_box(BRASS,side*(.336+j*.059),.368,.365,.036,.036,.008,METAL,bar)
	_box(SHADOW,0,.769,-.193,1.302,.078,.382)
	_box(BRASS,0,.81,-.193,1.33,.013,.41,METAL)
	_box(ROSE,0,.829,-.193,1.337,.031,.425)


func _pavilion() -> void:
	_box(SHADOW,0,1.35,-.304,1.06,1.02,.094)
	_box(_accent,0,1.36,-.246,.804,.96,.032)
	_box(ROSE,0,1.81,-.128,1.28,.115,.415)
	_box(BRASS,0,1.797,.084,1.28,.018,.012,METAL)
	for side: int in [-1,1]:
		var x := side*.499
		_rod(RED,Vector3(x,.84,-.135),Vector3(x,1.79,-.135),.054,WOOD)
		for y: float in [.87,.931,1.652,1.712]:
			_rod(BRASS,Vector3(x,y-.014,-.135),Vector3(x,y+.014,-.135),.061)
		_box(ROSE,x,1.723,-.127,.185,.051,.31)
		_box(BRASS,x,1.746,-.127,.212,.016,.343,METAL)
		_box(BRASS,side*.386,1.36,-.226,.013,.935,.01,METAL)
		for j in 4:
			_box(ROSE,x-side*.022*j,1.618+.036*j,-.147,.115+.065*j,.033,.126)
		_lantern(.644*side)
	_roof()


func _lantern(x: float) -> void:
	var y := 1.46+.024*_level
	_rod(BRASS,Vector3(x,y+.13,.06),Vector3(x,2.014,.06),.005)
	_part("Oval",RED,Vector3(x,y,.06),Vector3(.172,.276,.172),LAMP)
	for j in 9:
		var dy := (j-4)*.03
		var width := .181*sqrt(1.0-pow(dy/.138,2))
		_part("Rim",ROSE,Vector3(x,y+dy,.06),Vector3.ONE*width,WOOD)
	for side: int in [-1,1]:
		var cap := Vector3(x,y+side*.132,.06)
		_rod(BRASS,cap-Vector3.UP*.015,cap+Vector3.UP*.015,.047)
	_rod(BRASS,Vector3(x,y-.185,.06),Vector3(x,y-.14,.06),.006)
	_part("Oval",GOLD,Vector3(x,y-.18,.06),Vector3.ONE*.032,METAL)
	_part("Bowl",RED,Vector3(x,y-.247,.06),Vector3(.043,.115,.043),MATTE,Basis(Vector3.RIGHT,PI))


func _roof() -> void:
	# Ridge and outer cornices rise at different rates. Thin, overlapping
	# glazed tiles connect them. The round seams hide changes in roof slope.
	var tile: Color = TILES[_level]
	for j in range(-10,11):
		var u := j*.1
		var x := u*.727
		var lift := .201*pow(absf(u),3)
		var peak := Vector3(x,2.044+.07*u*u,-.126)
		for z: float in [-.394,.215]:
			var lip := Vector3(x,1.844+lift,z)
			var turn := Basis.looking_at(peak.direction_to(lip),Vector3.UP)
			_part("Box",tile,(peak+lip)*.5,Vector3(.077,.052,peak.distance_to(lip)),GLAZE,turn)
			_rod(tile.lightened(.14),lip+Vector3.UP*.023,peak+Vector3.UP*.023,.017,GLAZE)
			_part("Oval",BRASS,lip,Vector3.ONE*.039,METAL)
			if j > -10:
				var prev := Vector3(x-.0727,1.844+.201*pow(absf(u-.1),3),z)
				_rod(GOLD,prev-Vector3.UP*.02,lip-Vector3.UP*.02,.012)
		if j > -10:
			var last := Vector3(x-.0727,2.044+.07*(u-.1)*(u-.1),-.126)
			_rod(tile,last+Vector3.UP*.031,peak+Vector3.UP*.031,.038,GLAZE)
	for side: int in [-1,1]:
		var tip := Vector3(side*.774,2.185,-.126)
		_rod(BRASS,Vector3(side*.688,2.131,-.126),tip,.022)
		_part("Oval",GOLD,tip,Vector3.ONE*.045,METAL)
	for j in _level+1:
		var x := (j-_level*.5)*.094
		_part("Oval",GOLD,Vector3(x,2.138,-.126),Vector3(.069,.124,.069),METAL)


func _medallion() -> void:
	var p := Vector3(0,1.39,-.201)
	_rod(BRONZE,p-Vector3.BACK*.039,p+Vector3.BACK*.022,.34)
	_rod(SHADOW,p+Vector3.BACK*.022,p+Vector3.BACK*.03,.313,WOOD)
	_rim(Vector3(0,1.39,-.166),.679)
	_rim(Vector3(0,1.39,-.163),.433,BRASS)
	# Eight trigrams, beginning at the top and running clockwise.
	var trigrams := [7, 6, 2, 4, 0, 1, 5, 3]
	for j in 8:
		var rot := Basis(Vector3.BACK,-j*PI*.25)
		for i in 3:
			var at := Vector3(0,1.39,-.161) + rot.y*(.243+i*.024)
			if (trigrams[j] & (1 << i)) != 0:
				_part("Box",GOLD,at,Vector3(.112,.014,.011),METAL,rot)
			else:
				for side: int in [-1,1]:
					_part("Box",GOLD,at+rot.x*side*.033,Vector3(.046,.014,.011),METAL,rot)
	_part("Oval",GOLD,Vector3(0,1.39,-.152),Vector3.ONE*.052,LAMP)


func _coils() -> void:
	# Three segmented bodies wind inwards toward one point of light.
	for j in 3:
		var last := Vector3.ZERO
		for i in 20:
			var t := i/19.0
			var a := (j+_level*.22)*TAU/3.0+t*2.45
			var p := Vector3(0,1.39,-.164)+Vector3(cos(a),sin(a),0)*(.189-.135*t)
			var r := .004+.016*t
			if i > 0:
				_rod(BRASS,last,p,r)
			_part("Oval",GOLD,p,Vector3.ONE*r*2.14,METAL)
			last = p
		_part("Oval",RED,last+Vector3.BACK*.018,Vector3.ONE*.019,LAMP)


func _paper_charm() -> void:
	var paper := Color("ffcb3a")
	var ink := Color("ad2315")
	_box(paper,0,1.39,-.109,.151,.435,.005,MATTE)
	for side: int in [-1,1]:
		_box(ink,side*.064,1.39,-.105,.003,.41,.002,MATTE)
		_box(ink,0,1.39+side*.204,-.105,.13,.003,.002,MATTE)
		for i in 3:
			_box(ink,side*.026,1.552-i*.019,-.104,.055,.007,.003,MATTE,
				Basis(Vector3.BACK,side*-.34))
	_box(ink,0,1.45,-.104,.009,.223,.003,MATTE)
	_box(ink,0,1.463,-.104,.096,.009,.003,MATTE)
	_box(ink,0,1.402,-.104,.068,.068,.003,MATTE,Basis(Vector3.BACK,PI*.25))
	_box(paper,0,1.402,-.101,.045,.045,.003,MATTE,Basis(Vector3.BACK,PI*.25))
	_box(ink,0,1.402,-.098,.011,.047,.003,MATTE)
	_box(ink,0,1.402,-.098,.047,.011,.003,MATTE)
	for j in 3:
		var y := 1.34-j*.03
		_box(ink,0,y,-.104,.1-j*.015,.008,.003,MATTE,Basis(Vector3.BACK,.29))
	_box(ink,0,1.232,-.104,.051,.051,.003,MATTE)
	_box(paper,0,1.232,-.101,.031,.031,.003,MATTE)
	_box(ink,0,1.232,-.098,.021,.021,.003,MATTE)


func _offerings() -> void:
	for side: int in [-1,1]:
		_candle(side*.618)
		var x := side*.343
		var p := Vector3(x,.73,.198)
		_bowl(p,.351, PORCELAIN)
		for row in 3:
			var count := 8-row*3
			for i in count:
				var a := TAU*(i+.36*row)/count
				var at := p+Vector3(cos(a)*(.119-.043*row),.123+row*.063,sin(a)*(.119-.043*row))
				_fruit(at,.083,(side==1) != (_level==1))
		_fruit(p+Vector3(0,.311,0),.082,_level==2)
		# Shorter, second stack on the raised shelf.
		p = Vector3(side*.31,.845,-.107)
		_bowl(p,.228,BRONZE)
		for i in 6:
			var a := i*TAU/6
			_fruit(p+Vector3(.068*cos(a),.081,.068*sin(a)),.063,side<0)
		_fruit(p+Vector3(0,.127,0),.073,side>0)
	_bowl(Vector3(0,.73,.285),.208,BRASS)
	# Three incense sticks rise above the censer's ring handles.
	_part("Oval",BRONZE,Vector3(0,.914,-.045),Vector3(.226,.141,.198),METAL)
	_rod(GOLD,Vector3(0,.964,-.045),Vector3(0,.982,-.045),.104)
	_rod(SHADOW,Vector3(0,.981,-.045),Vector3(0,.985,-.045),.091,MATTE)
	for side: int in [-1,1]:
		_rim(Vector3(.116*side,.951,-.045),.067)
	for i in range(-1,2):
		var tip := Vector3(.084*i,1.197-.026*i,-.04)
		_rod(ROSE,Vector3(.03*i,.977,-.04),tip,.004,MATTE)
		_part("Oval",RED,tip,Vector3.ONE*.011,LAMP)


func _bowl(p: Vector3, width: float, tint: Color) -> void:
	_rod(BRASS,p,p+Vector3.UP*width*.078,width*.25)
	_part("Bowl",tint,p+Vector3.UP*width*.176,Vector3(width,width*.21,width),GLAZE)
	_part("Rim",GOLD,p+Vector3.UP*width*.28,Vector3.ONE*width*1.019,METAL)


func _fruit(p: Vector3, size: float, lemon: bool) -> void:
	var color := Color("edb72e") if lemon else Color("818235")
	var angle := sin(p.x*71.0+p.y*28.0+p.z*54.0)
	var turn := Basis(Vector3.BACK,angle*.87)
	_part("Oval",color.lightened(.09+.09*angle),p,Vector3(1,1.22,1)*size,MATTE,turn)
	if angle > -.4:
		_part("Oval",LEAF,p+turn.y*size*.53+turn.x*size*.24,
			Vector3(.73,.112,.32)*size,MATTE,turn)


func _candle(x: float) -> void:
	var p := Vector3(x,.73,.204)
	_rod(BRONZE,p,p+Vector3.UP*.039,.081)
	_rod(BRASS,p,p+Vector3.UP*.221,.021)
	_part("Oval",GOLD,p+Vector3.UP*.102,Vector3.ONE*.071,METAL)
	_bowl(p+Vector3.UP*.201,.138,BRASS)
	_rod(RED,p+Vector3.UP*.235,p+Vector3.UP*.414,.036,MATTE)
	_rod(SHADOW,p+Vector3.UP*.414,p+Vector3.UP*.431,.004,MATTE)
	_part("Oval",GOLD,p+Vector3.UP*.449,Vector3(.027,.067,.026),FLAME)
