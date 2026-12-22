extends Node3D
## Local coordinates are metres above the deck. +X runs towards the hitch,
## +Z through the open doorway. Group the many small details by finish.
const FRAME := Color("252932")
const STEEL := Color("a0a8ad")
const SHALE := Color("575559")
const SIDING := Color("d9d6c9")
const IVORY := Color("fff1ce")
const BRASS := Color("e1ad58")
const WALNUT := Color("b59788")
const SAGE := Color("96a59b")
const WINE := Color("93382f")
const GLOW := Color("ffd081")

var targets := {}
var _batches := {}
var _grid: AStarGrid2D


func build(grid: AStarGrid2D) -> void:
	_grid = grid
	_chassis()
	_shell()
	_stair()
	_bed()
	_desk()
	_shrine()
	_press()
	_commit()
	_grid = null


func _solid(at: Vector3, size: Vector3, use := "", obstacle := true, turn := Basis.IDENTITY) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.transform = Transform3D(turn, at)
	body.add_child(collision)
	add_child(body)
	if use != "":
		body.name = use.capitalize()
		targets[body] = use
	if obstacle:
		var p := to_global(at)
		var center := Vector2(p.x,-p.z)
		var half := Vector2(size.z,size.x)*.5 + Vector2.ONE*.33
		var first := Vector2i(((center-half)/_grid.cell_size).ceil())
		var last := Vector2i(((center+half)/_grid.cell_size).floor())
		_grid.fill_solid_region(Rect2i(first,last-first+Vector2i.ONE), true)


func _part(kind: String, tint: Color, at: Vector3, size: Vector3, finish: String, turn: Basis) -> void:
	var key := finish + "_" + kind
	if not _batches.has(key):
		_batches[key] = []
	_batches[key].append([Transform3D(turn * Basis.from_scale(size),at),tint.srgb_to_linear()])


func _box(tint: Color, x: float, y: float, z: float, w: float, h: float, d: float,
		finish := "paint", turn := Basis.IDENTITY) -> void:
	_part("box",tint,Vector3(x,y,z),Vector3(w,h,d),finish,turn)


func _oval(tint: Color, at: Vector3, size: Vector3, finish := "paint") -> void:
	_part("oval",tint,at,size,finish,Basis.IDENTITY)


func _rod(tint: Color, a: Vector3, b: Vector3, r: float, finish := "metal") -> void:
	var angle := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	_part("rod",tint,(a+b)*.5,Vector3(r*2,a.distance_to(b),r*2),finish,angle)


func _light(at: Vector3, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.omni_range = reach
	lamp.light_color = Color("ffd99c")
	lamp.light_energy = energy
	lamp.light_size = .13
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 22
	lamp.distance_fade_length = 12
	add_child(lamp)


func _label(words: String, at: Vector3, height: float) -> void:
	var signboard := Label3D.new()
	signboard.text = words
	signboard.font = preload("res://assets/display.ttf")
	signboard.font_size = 72
	signboard.pixel_size = height / 72
	signboard.outline_size = 0
	signboard.modulate = Color("ffdf97")
	signboard.position = at
	add_child(signboard)


func _commit() -> void:
	var rod := CylinderMesh.new()
	rod.radial_segments = 20
	rod.rings = 0
	rod.height = 1
	var oval := SphereMesh.new()
	oval.radial_segments = 20
	oval.rings = 10
	var shapes := {"rod":rod,"oval":oval,"box":BoxMesh.new()}
	for key: String in _batches:
		var finish := key.get_slice("_",0)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = .76
		match finish:
			"oak", "cloth":
				mat.albedo_texture = preload("res://assets/gear/oak.jpg") if finish == "oak" else preload("res://assets/gear/upholstery.jpg")
				mat.uv1_triplanar = true
				mat.uv1_world_triplanar = true
				mat.uv1_scale = Vector3.ONE * 1.14
			"metal":
				mat.metallic = .58
				mat.roughness = .37
			"pane":
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.albedo_color = Color(1,1,1,.24)
				mat.roughness = .12
			"flame":
				mat.emission_enabled = true
				mat.emission = Color("ffb553")
				mat.emission_energy_multiplier = 3.6
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = shapes[key.get_slice("_",1)]
		batch.use_colors = true
		batch.instance_count = _batches[key].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,_batches[key][i][0])
			batch.set_instance_color(i,_batches[key][i][1])
		var draw := MultiMeshInstance3D.new()
		draw.name = key
		draw.multimesh = batch
		draw.material_override = mat
		add_child(draw)
	_batches.clear()


func _chassis() -> void:
	# Twin axles and the levelling legs below the skirting.
	for s: int in [-1,1]:
		_box(FRAME,0,-.196,1.64*s,10,.176,.112,"metal")
		for t: int in [-1,1]:
			var p := Vector3(4.37*t,-.84,1.64*s)
			_box(STEEL,p.x,-.817,p.z,.39,.046,.33,"metal")
			_rod(FRAME,p,p+Vector3.UP*.68,.065)
			for u: int in [-1,1]:
				_rod(STEEL,p+Vector3.RIGHT*(.16*u),p+Vector3.UP*.39,.024)
		for x: float in [-1.14,-.34]:
			var axle := Vector3(x,-.47,1.54*s)
			_rod(Color("1b1917"),axle,axle+Vector3.BACK*(s*.24),.37,"paint")
			_rod(STEEL,axle,axle+Vector3.BACK*(s*.254),.218)
			_rod(FRAME,axle,axle+Vector3.BACK*(s*.28),.117)
		_rod(FRAME,Vector3(4.92,-.21,1.64*s),Vector3(6.65,-.26,0),.08)
	_box(FRAME,6.51,-.24,0,.78,.13,.174,"metal")
	_rod(STEEL,Vector3(6.45,-.84,0),Vector3(6.45,-.045,0),.045)
	_solid(Vector3(5.96,-.49,0),Vector3(1.92,.70,2.1))


func _shell() -> void:
	_solid(Vector3(0,-.42,0),Vector3(10,.84,4),"",false)
	_solid(Vector3(0,2.7,0),Vector3(10,.16,4),"",false)
	_box(FRAME,0,-.078,0,10.045,.115,4.045,"metal")
	for i in 20:
		_box(WALNUT if i%3 else Color.WHITE,0,-.015,-1.9+i*.2,10,.03,.198,"oak")
	_box(IVORY,0,2.663,0,10,.086,4)
	_box(FRAME,0,2.755,0,10.16,.12,4.14,"metal")
	_box(SHALE,0,2.834,0,10.2,.038,4.19,"metal")
	# Long elevations. The forward wall is divided at the actual window
	# openings. The full-height collision behind each pane keeps the glass solid.
	_solid(Vector3(0,1.31,-1.94),Vector3(10,2.62,.12))
	_solid(Vector3(0,2.46,1.94),Vector3(1.6,.32,.12),"",false)
	_siding(0,-1.94,10,0,2.62)
	_siding(0,1.94,1.6,2.30,2.62)
	for s: int in [-1,1]:
		_solid(Vector3(s*2.9,1.31,1.94),Vector3(4.2,2.62,.12))
		_solid(Vector3(s*4.94,1.31,0),Vector3(.12,2.62,3.76))
		_siding(s*1.665,1.94,1.73,0,2.62)
		_siding(s*4.685,1.94,.63,0,2.62)
		_siding(s*3.45,1.94,1.84,0,1.06)
		_siding(s*3.45,1.94,1.84,2.18,2.62)
		_window(s*3.45)
		_box(SHALE,4.94*s,.53,0,.12,1.06,3.76)
		_box(SIDING,4.94*s,1.84,0,.12,1.56,3.76)
		for i in 38:
			_box(SHALE,5*s,.53,-1.85+.1*i,.028,1.05,.019)
			_box(SIDING,5*s,1.84,-1.85+.1*i,.028,1.55,.019)
		for k: int in [-1,1]:
			_box(STEEL,4.991*s,1.31,1.991*k,.081,2.63,.08,"metal")
		_box(STEEL,.80*s,1.16,1.94,.067,2.32,.211,"metal")
		_box(FRAME,s*2.9,.045,1.859,4.14,.09,.032)
		_box(FRAME,4.86*s,.045,0,.032,.09,3.75)
		_box(STEEL,3*s,2.59,0,1.25,.047,.24,"metal")
		_box(IVORY,3*s,2.55,0,1.18,.046,.19,"flame")
		_light(Vector3(3*s,2.31,0),1.53,3.3)
	_box(FRAME,0,.045,-1.859,9.76,.09,.032)
	# Door folded back against its hinges, house light over the landing.
	_box(SHALE,-1.574,1.145,2.079,1.556,2.29,.08,"metal")
	_box(FRAME,-1.574,1.145,2.127,1.42,2.16,.023)
	_box(SHALE,-1.574,1.145,2.144,1.38,2.12,.021)
	_box(BRASS,-2.14,1.09,2.181,.127,.23,.071,"metal")
	_box(STEEL,-2.04,1.12,2.231,.23,.038,.048,"metal")
	_box(FRAME,0,2.425,2.071,.58,.189,.17,"metal")
	_box(GLOW,0,2.414,2.168,.48,.104,.038,"flame")
	_light(Vector3(0,2.29,2.39),2.02,3.74)
	_box(FRAME,1.542,1.68,2.054,1.194,.331,.066)
	_label("SITE  OFFICE",Vector3(1.542,1.69,2.094),.138)
	# Wall-mounted heat pump and conduit at the hitch end.
	_box(STEEL,5.18,2.019,.53,.39,.669,1.24)
	_box(FRAME,5.386,2.019,.53,.038,.549,1.051)
	for i in 10:
		_box(STEEL,5.427,1.78+.052*i,.53,.054,.023,1.065,"metal")
	_rod(STEEL,Vector3(5.063,0,1.67),Vector3(5.063,1.98,1.67),.028)
	_box(SHALE,5.097,.941,1.67,.231,.531,.293,"metal")
	_solid(Vector3(5.18,1.97,.53),Vector3(.39,.77,1.24))


func _siding(x: float, z: float, width: float, low: float, high: float) -> void:
	var n := maxi(roundi(width*10),1)
	for upper: bool in [false,true]:
		var bottom := maxf(1.06,low) if upper else low
		var top := high if upper else minf(high,1.06)
		if top <= bottom:
			continue
		var tint := SIDING if upper else SHALE
		_box(tint,x,(bottom+top)*.5,z,width,top-bottom,.12)
		for i in n:
			_box(tint,x+width*((i+.5)/n-.5),(bottom+top)*.5,z+signf(z)*.062,
					.021,top-bottom-.01,.024)


func _window(x: float) -> void:
	_box(Color("89acbf"),x,1.62,1.94,1.84,1.12,.013,"pane")
	for i in [-1,0,1]:
		_box(SIDING,x+.90*i,1.62,1.94,.053,1.134,.181)
	for s: int in [-1,1]:
		_box(SIDING,x,1.62+.56*s,1.94,1.95,.066,.202)
	_box(STEEL,x,1.564,1.94,1.77,.029,.043,"metal")
	_box(STEEL,x,1.01,1.97,1.98,.033,.301,"metal")
	_box(SAGE,x,2.19,1.81,1.962,.118,.111,"cloth")
	for i in 4:
		_box(SIDING,x,2.146-i*.053,1.804,1.806,.033,.056)


func _stair() -> void:
	# Five steel treads share a single inclined collider. The top face runs
	# exactly from the landing edge to the courtyard, without a step at either end.
	var slope := Basis(Vector3.RIGHT, atan2(.84,1.55))
	_solid(Vector3(0,-.055,2.525),Vector3(1.5,.11,1.05),"",false)
	_solid(Vector3(0,-.42,3.825)-slope.y*.05,Vector3(1.5,.10,Vector2(.84,1.55).length()),"",false,slope)
	_box(STEEL,0,-.056,2.525,1.5,.112,1.05,"metal")
	for i in 5:
		_box(STEEL,0,-.113-i*.168,3.205+i*.31,1.5,.058,.29,"metal")
		_box(FRAME,0,-.081-i*.168,3.303+i*.31,1.43,.007,.049)
	for s: int in [-1,1]:
		_solid(Vector3(s*.758,.075,3.3),Vector3(.075,1.83,2.6))
		for z: float in [2.11,3.05,4.57]:
			var top := .15 if z > 4 else 1.
			_rod(STEEL,Vector3(s*.752,-.84,z),Vector3(s*.752,top,z),.032)
		for h: float in [-.12,.52,1.]:
			_rod(STEEL,Vector3(s*.752,h,2.11),Vector3(s*.752,h,3.05),.03)
			_rod(STEEL,Vector3(s*.752,h,3.05),Vector3(s*.752,h-.84,4.57),.03)


func _bed() -> void:
	_solid(Vector3(-3.48,.29,1.09),Vector3(2.39,.58,1.27),"bed")
	_box(FRAME,-3.48,.307,1.09,2.39,.113,1.264,"metal")
	_box(IVORY,-3.48,.429,1.09,2.322,.159,1.229)
	_box(SAGE,-3.179,.533,1.09,1.691,.073,1.242,"cloth")
	_oval(IVORY,Vector3(-4.328,.56,1.09),Vector3(.576,.212,1.045))
	for s: int in [-1,1]:
		for t: int in [-1,1]:
			_box(FRAME,-3.48+s*1.144,.199,1.09+t*.56,.081,.398,.081,"metal")
		_box(SAGE,-3.179,.403,1.09+s*.625,1.691,.316,.035,"cloth")
		_box(IVORY,-2.68+s*.056,.572,1.09,.037,.008,1.239)
	_box(IVORY,-3.934,.579,1.09,.225,.043,1.247)
	_box(WALNUT,-4.667,.512,1.09,.093,.713,1.278,"oak")
	# A woven bedside rug stays below the floor pickups.
	_box(WINE,-3.28,.004,-.035,2.52,.008,.837,"cloth")
	for s: int in [-1,1]:
		_box(BRASS,-3.28+s*1.16,.01,-.035,.04,.004,.823)


func _table(x: float, h: float, w: float) -> void:
	_box(Color.WHITE,x,h-.048,-1.45,w,.096,.805,"oak")
	for i: int in [-1,1]:
		for j: int in [-1,1]:
			_box(WALNUT,x+i*(w*.5-.088),h*.5-.044,-1.45+j*.312,.129,h-.088,.129,"oak")


func _desk() -> void:
	_table(-3.24,.77,2.71)
	_solid(Vector3(-3.24,.38,-1.45),Vector3(2.71,.76,.805))
	_box(SHALE,-4.01,.344,-1.454,.728,.687,.686,"metal")
	for i in 3:
		_box(SAGE,-4.01,.128+i*.205,-1.097,.695,.187,.042)
		_box(STEEL,-4.01,.161+i*.205,-1.048,.165,.041,.063,"metal")
	# Filing tray, survey notes, mug and adjustable task lamp.
	_box(FRAME,-4.142,.807,-1.439,.459,.074,.526)
	_box(IVORY,-4.142,.844,-1.439,.431,.052,.497)
	_box(IVORY,-3.199,.777,-1.357,.489,.012,.476)
	for i in 11:
		_box(SHALE,-3.225,.784,-1.526+i*.032,.321,.002,.004)
	_box(WINE,-3.012,.791,-1.374,.014,.014,.198)
	_rod(IVORY,Vector3(-2.73,.77,-1.31),Vector3(-2.73,.933,-1.31),.078,"paint")
	_rod(FRAME,Vector3(-2.73,.933,-1.31),Vector3(-2.73,.935,-1.31),.068,"paint")
	_rod(FRAME,Vector3(-2.223,.77,-1.622),Vector3(-2.223,.811,-1.622),.14)
	_rod(BRASS,Vector3(-2.223,.81,-1.622),Vector3(-2.118,1.21,-1.722),.017)
	_rod(BRASS,Vector3(-2.118,1.21,-1.722),Vector3(-2.43,1.28,-1.38),.017)
	_oval(SAGE,Vector3(-2.43,1.241,-1.38),Vector3(.31,.195,.276),"metal")
	_oval(GLOW,Vector3(-2.43,1.174,-1.38),Vector3(.227,.093,.187),"flame")
	_light(Vector3(-2.43,1.095,-1.38),.28,1.22)
	_box(WALNUT,-3.25,1.65,-1.829,2.179,1.206,.09,"oak")
	_box(Color("a17857"),-3.25,1.65,-1.776,2.079,1.106,.027)
	for i in 5:
		var x := -4.017+.379*i
		var y := 1.68+.111*sin(i*2.)
		_box(IVORY,x,y,-1.749,.314,.466,.012,"paint",Basis(Vector3.BACK,sin(i*7.)*.091))
		_oval(WINE,Vector3(x,y+.196,-1.735),Vector3.ONE*.033)
		for j in 6:
			_box(SHALE,x,y+.132-.048*j,-1.742,.192+.033*sin(j+i),.008,.002)


func _shrine() -> void:
	_table(0,.90,2.08)
	_solid(Vector3(0,.45,-1.45),Vector3(2.08,.9,.805),"shrine")
	_solid(Vector3(0,1.66,-1.69),Vector3(1.994,1.52,.367),"shrine")
	_box(WALNUT,0,1.629,-1.81,1.894,1.629,.113,"oak")
	_box(BRASS,0,1.672,-1.738,1.694,1.407,.053,"metal")
	_box(Color("243b50"),0,1.679,-1.702,1.645,1.369,.031)
	# A gilded nimbus around an olivewood cross. The dedication reads
	# clearly above the altar linen, even before the interaction prompt.
	_rod(BRASS,Vector3(0,1.917,-1.69),Vector3(0,1.917,-1.656),.306)
	_rod(Color("74391e"),Vector3(0,1.917,-1.657),Vector3(0,1.917,-1.642),.278)
	for i in 24:
		var d := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/24.)
		var p := Vector3(0,1.917,-1.655)
		_rod(BRASS,p+d*.321,p+d*(.385 if i%2 else .414),.006)
	_box(BRASS,0,1.748,-1.61,.129,1.069,.077,"metal")
	_box(BRASS,0,1.918,-1.602,.736,.124,.078,"metal")
	_box(Color.WHITE,0,1.748,-1.543,.085,1.025,.049,"oak")
	_box(Color.WHITE,0,1.918,-1.538,.697,.079,.048,"oak")
	_label("JESUS  CHRIST",Vector3(0,1.111,-1.563),.106)
	_box(WINE,0,.907,-1.421,.69,.014,.763,"cloth")
	_box(WINE,0,.663,-1.035,.691,.499,.019,"cloth")
	for s: int in [-1,1]:
		_box(BRASS,s*.306,.664,-1.021,.019,.493,.009)
		_box(IVORY,s*.118,.945,-1.292,.231,.057,.302,"paint",Basis(Vector3.BACK,.097*s))
		for i in 8:
			_box(SHALE,s*.118,.977,-1.392+i*.028,.162,.004,.004,"paint",Basis(Vector3.BACK,.097*s))
		for i in 2:
			var base := Vector3(s*(.612+i*.21),.90,-1.327-i*.21)
			var height := .269+i*.109
			_rod(BRASS,base,base+Vector3.UP*.052,.094)
			_rod(IVORY,base+Vector3.UP*.052,base+Vector3.UP*height,.054,"paint")
			_oval(GLOW,base+Vector3.UP*(height+.053),Vector3(.04,.093,.04),"flame")
		_light(Vector3(s*.69,1.43,-1.213),.35,1.61)
	_light(Vector3(0,2.039,-1.098),.48,1.83)


func _press() -> void:
	_table(3.15,.801,2.688)
	_solid(Vector3(3.15,.401,-1.45),Vector3(2.688,.802,.805),"press")
	_solid(Vector3(3.15,1.398,-1.45),Vector3(1.252,1.194,.68),"press")
	var axis := Vector3(3.15,0,-1.411)
	# Basket press with steel hoops, threaded spindle and sliding tommy bar.
	_rod(STEEL,axis+Vector3.UP*.801,axis+Vector3.UP*.868,.352)
	for i in 18:
		var turn := Basis(Vector3.UP, TAU*i/18)
		var p := axis + turn.z*.271
		_box(Color.WHITE,p.x,1.076,p.z,.09,.413,.053,"oak",turn)
	for h in [.926,1.209]:
		_rod(FRAME,axis+Vector3.UP*h,axis+Vector3.UP*(h+.047),.306)
	for s: int in [-1,1]:
		_box(WALNUT,3.15+s*.489,1.23,-1.411,.142,.872,.186,"oak")
		_box(FRAME,3.15+s*.489,1.58,-1.411,.151,.141,.21,"metal")
	_box(Color.WHITE,3.15,1.667,-1.411,1.214,.153,.201,"oak")
	_rod(STEEL,axis+Vector3.UP*1.24,axis+Vector3.UP*1.96,.044)
	for i in 12:
		_rod(FRAME,axis+Vector3.UP*(1.3+i*.024),axis+Vector3.UP*(1.31+i*.024),.054)
	_rod(BRASS,axis+Vector3(-.42,1.91,0),axis+Vector3(.42,1.91,0),.023)
	for i in 3:
		var base := Vector3(3.916+i*.188,.801,-1.419)
		_rod(Color("496339"),base,base+Vector3.UP*.29,.077,"paint")
		_rod(Color("496339"),base+Vector3.UP*.29,base+Vector3.UP*.413,.033,"paint")
		_rod(BRASS,base+Vector3.UP*.413,base+Vector3.UP*.452,.035)
		_rod(IVORY,base+Vector3.UP*.071,base+Vector3.UP*.195,.078,"paint")
	_box(FRAME,3.15,.703,-1.038,1.274,.23,.036)
	_label("OLIVE  PRESS",Vector3(3.15,.701,-1.014),.117)
