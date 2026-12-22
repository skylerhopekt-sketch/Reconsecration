extends Camera3D
## Only visible at lethal contact. The hand-stitched veil collapses around a
## death mask. Keep the portrait on its own layer, even against a solid wall.
const LAYER := 1 << 18
const RUSH := .13
const END := .62
var _head := Node3D.new()
var _jaw := Node3D.new()
var _game
var _age := 0.
var _batch: SurfaceTool
var _count := 0
var _rng := RandomNumberGenerator.new()


func setup(game) -> void:
	_game = game
	name = "BehindTheVeil"
	_rng.seed = 4467
	near = .018
	cull_mask = LAYER
	var night := Environment.new()
	night.background_mode = Environment.BG_COLOR
	night.background_color = Color("030409")
	environment = night
	add_child(_head)
	_head.add_child(_jaw)
	_jaw.position = Vector3(0,-.112,.008)
	# Sculpt one surface per moving part. Deeply recessed sockets under
	# pinched brows, cold light caught in the creases of the winding cloth.
	_start()
	for i in 4:
		_hood(i)
	_mask()
	_teeth(false)
	_end(_head)
	_start()
	_teeth(true)
	_end(_jaw)
	hide()


func _start() -> void:
	_count = 0
	_batch = SurfaceTool.new()
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.vertex_color_use_as_albedo = true
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	_batch.set_material(skin)


func _end(parent: Node3D) -> void:
	var figure := MeshInstance3D.new()
	figure.mesh = _batch.commit()
	figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	figure.layers = LAYER
	parent.add_child(figure)


func _vertex(v: Vector3, color: Color) -> void:
	_batch.set_color(color.srgb_to_linear())
	_batch.add_vertex(v)
	_count += 1


func _stitch(start: int, i: int, j: int, width: int) -> void:
	if i == 0 or j == 0:
		return
	var end := start + j*width + i
	for k in [end-width-1,end-width,end,end,end-1,end-width-1]:
		_batch.add_index(k)


func _hood(layer: int) -> void:
	var start := _count
	for j in 8:
		for i in 121:
			var a := TAU*i/120.
			var crease := sin(13.*a+layer*1.2+.15*j)+.37*sin(31.*a)
			var r := .422+.014*j+.091*layer+.013*crease
			var edge := 1.-float(j)/7.
			var dye := Color("03040a").lerp(Color("91c7c5"),(.20+.09*crease)*edge*edge+.04)
			_vertex(Vector3(r*sin(a),.05+1.51*r*cos(a),-.09+.09*layer+.03*crease+.13*edge),dye)
			_stitch(start,i,j,121)


func _mask() -> void:
	var start := _count
	for j in 129:
		var y := .65-j*.0096
		var width := .43*sqrt(maxf(.01,1.-pow((y-.05)/.62,2.)))*(.68+.32*smoothstep(-.54,.09,y))
		for i in 161:
			var u := (i-80)/80.
			var x := u*width
			var side := signf(x)
			var d := absf(x)
			var grain := _rng.randf_range(-1.,1.)
			var fold := sin(130.*x+sin(23.*y+side)+.7*sin(y*51.))
			var eye := Vector2((d-.195)/.153,(y-.139+.16*(.195-d))/.115).length()
			var pit := 1.-smoothstep(.67,1.12,eye+.03*grain)
			var brow := exp(-pow((eye-1.18)*5.,2.))*smoothstep(.11,.25,y)
			var cheek := exp(-pow((d-.296)*16.,2.)-pow((y+.034)*16.,2.))
			var nose := exp(-pow(x*15.,2.)-pow((y-.025)*8.,2.))
			var nose_hole := 1.-smoothstep(.49,1.,Vector2((d-.034-y*.12)*29.,(y+.025)*19.).length())
			var maw := Vector2(x/(.176+.023*fold), (y+.372+.019*sin(21.*x))/.294).length()
			var hole := 1.-smoothstep(.98,1.18,maw+.025*grain)
			var z := -.15*u*u-.34*(y-.1)*(y-.1)-.068*pit+.04*brow+.037*cheek+.056*nose
			# The folds run into an open mouth, like a wet shroud drawn tight.
			var value := clampf(.74-.57*u*u-.32*absf(y)+.28*brow+.23*cheek+.13*nose+.089*grain+.052*fold,0.,1.)
			var tint := Color("12111b").lerp(Color("c1dcd1"),value)
			if fold < -.89 and absf(y) > .05:
				tint = tint.darkened(.24)
			tint = tint.lerp(Color("07070d"),maxf(pit,nose_hole))
			tint = tint.lerp(Color("17060c"),1.-smoothstep(.94,1.36,maw))
			tint = tint.lerp(Color("010103"),hole)
			var ember := Vector2((d-.187)*25.,(y-.132-side*.006)*22.).length()
			tint = tint.lerp(Color("ff2815"),maxf(1.-smoothstep(.68,.93,ember),.47*exp(-.39*ember*ember)))
			if ember < .43:
				tint = Color("fff4d5")
			_vertex(Vector3(x,y,z-.12*hole+.003*fold+.002*grain),tint)
			_stitch(start,i,j,161)


func _teeth(lower: bool) -> void:
	# Two uneven arcs, with individual slivers of enamel catching the light.
	for tooth in 15:
		var start := _count
		var arc := (tooth-7)/7.
		var length := _rng.randf_range(.077,.128) + (.048 if absf(arc) > .64 else 0.)
		var lean := _rng.randf_range(-.012,.012)
		for j in 6:
			var t := j/5.
			var y := -.096-.058*arc*arc-length*t
			if lower:
				y = -.243+.051*arc*arc+length*t
			for i in 9:
				var a := TAU*i/8.
				var radius := .014*(1.-.87*pow(t,1.7))
				var x := arc*.173+sin(a)*radius+lean*t
				var z := .021+.013*cos(a)-.05*arc*arc-.017*t*t
				var color := Color("220d14").lerp(Color("efd9ad"),(.62+.31*cos(a))*smoothstep(.01,.6,t))
				_vertex(Vector3(x,y,z),color)
				_stitch(start,i,j,9)


func begin() -> void:
	_age = 0.
	_game._release_actions()
	_game.player.velocity = Vector3.ZERO
	_game.eyes.hide()
	_game.focus_kind = ""
	_game.toast = ""
	global_transform = _game.eyes.global_transform
	show()
	make_current()
	step(0.)
	reset_physics_interpolation()


func step(dt: float) -> bool:
	var before := _age
	_age += dt
	if before < RUSH and _age >= RUSH:
		_game.scare.hit("hunter")
	# A violent stop, a recoil and a second snap into darkness.
	var rush := smoothstep(.005,RUSH,_age)
	var bite := smoothstep(.47,END,_age)
	var rattle := exp(-maxf(_age-RUSH,0.)*8.)
	var distance := 2.68-1.73*rush+.082*sin(36.*_age)*rattle-.45*bite
	_head.position = Vector3(.19*(1.-rush)+.025*sin(49.*_age)*rattle,.04+.19*bite,-distance)
	_head.rotation = Vector3(-.17+.2*rush,.16*sin(15.*_age)*rattle,.34-.48*rush+.07*sin(31.*_age))
	_jaw.position.y = -.112-.202*rush+.022*sin(_age*54.)+.18*bite
	fov = 60.-9.*rush
	return _age >= END


func close() -> void:
	if visible:
		hide()
		_game.eyes.show()
		_game.eyes.make_current()
	_age = 0.
