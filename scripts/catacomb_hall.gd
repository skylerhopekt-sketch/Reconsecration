extends Node3D
## Stonework is instanced by finish. Coordinates are metres from the crypt
## floor with south along +Z, directly beneath the pair of family vaults.
const WHEEL := Vector3(0, .91, 52.22)
const TILE := {"stone2": 2.3, "stone3": 2.8, "marble": 2.7, "slate": 1.9,
	"iron": .77, "brass": .78, "black": 1., "ivory": 2.6}
var lit := false
var _parts := {}
var _gas: Node3D
var _wheel: Node3D


func _block(finish: String, at: Vector3, size: Vector3, rotation := Basis.IDENTITY) -> void:
	if not _parts.has(finish):
		_parts[finish] = []
	_parts[finish].append(Transform3D(rotation * Basis.from_scale(size), at))


func _solid(at: Vector3, size: Vector3, rotation := Basis.IDENTITY) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.transform = Transform3D(rotation, at)
	add_child(body)


func _beam(finish: String, a: Vector3, b: Vector3, width: float) -> void:
	var up := a.direction_to(b)
	var side := up.cross(Vector3.FORWARD if absf(up.z) < .95 else Vector3.RIGHT).normalized()
	_block(finish, (a+b)*.5, Vector3(width,a.distance_to(b)+.006,width), Basis(side,up,side.cross(up)))


func _glow(tint: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = energy
	mat.albedo_color = tint
	return mat


func _batch(architecture: Node3D, parent: Node3D) -> void:
	var finishes := {"wick": _glow(Color("ffb15b"), 3.6)}
	for piece: MeshInstance3D in architecture.find_children("*","MeshInstance3D",true,false):
		var mesh := piece.mesh as ArrayMesh
		if not mesh:
			continue
		for i in mesh.get_surface_count():
			var key := mesh.surface_get_name(i)
			if key in TILE and not finishes.has(key):
				var mat := mesh.surface_get_material(i).duplicate() as BaseMaterial3D
				mat.uv1_triplanar = true
				mat.uv1_world_triplanar = true
				mat.uv1_scale = Vector3.ONE / float(TILE[key])
				mat.vertex_color_use_as_albedo = true
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				finishes[key] = mat
		if finishes.size() == TILE.size() + 1:
			break
	var rng := RandomNumberGenerator.new()
	rng.seed = 1818
	for key: String in _parts:
		var draw := MultiMeshInstance3D.new()
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		if key.ends_with("_round"):
			var drum := CylinderMesh.new()
			drum.radial_segments = 12
			drum.rings = 0
			drum.height = 1.
			drum.top_radius = .5
			drum.bottom_radius = .5
			batch.mesh = drum
		else:
			batch.mesh = BoxMesh.new()
		batch.instance_count = _parts[key].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i, _parts[key][i])
			var tone := rng.randf_range(.68, .98)
			batch.set_instance_color(i, Color(tone,tone,tone))
		draw.multimesh = batch
		draw.name = key
		draw.material_override = finishes[key.trim_suffix("_round")]
		parent.add_child(draw)
	_parts.clear()


func _light(at: Vector3, tint: Color, energy: float, reach: float, parent: Node3D) -> void:
	var source := OmniLight3D.new()
	source.position = at
	source.omni_range = reach
	source.light_color = tint
	source.light_energy = energy
	source.light_size = .12
	parent.add_child(source)


# Both exterior grilles bear the numeral on the Grave Robber's Key.
func entrances(architecture: Node3D, gates: Array) -> void:
	for x: float in gates:
		var plate := Vector3(x, 2.07, 36.54)
		_block("brass", plate, Vector3(.79,.31,.047))
		_block("black", plate + Vector3.FORWARD*.03, Vector3(.74,.26,.026))
		for n in [-1,1]:
			_beam("brass",plate+Vector3(-.18+.067*n,.088,-.05),plate+Vector3(-.18-.067*n,-.088,-.05),.019)
			_beam("brass",plate+Vector3(-.015+.064*n,.088,-.05),plate+Vector3(-.015,-.088,-.05),.019)
		for i in 3:
			_block("brass", plate+Vector3(.112+i*.07,0,-.05), Vector3(.018,.186,.018))
		for side in [-1,1]:
			_block("brass", plate+Vector3(.182,.088*side,-.05), Vector3(.19,.016,.018))
		_light(plate + Vector3(0,.36,-.68),Color("ffbb77"),.95,2.1,self)
	_batch(architecture,self)


func build(architecture: Node3D, gates: Array) -> void:
	_gas = Node3D.new()
	_wheel = Node3D.new()
	add_child(_gas)
	add_child(_wheel)
	_wheel.position = WHEEL
	# The lowest course forms one continuous floor for physics. Stone joints
	# are only visual, so players never catch a toe between paving slabs.
	_solid(Vector3(0,-.22,53.75),Vector3(20.2,.44,17.5))
	_block("black",Vector3(0,-.18,53.75),Vector3(20.2,.29,17.5))
	for i in 20:
		for j in 20:
			_block("slate" if i in [6,13] or j in [4,15] else "stone3",
				Vector3((i-9.5)*1.01,-.06,45+(j+.5)*.875), Vector3(1.002,.12,.867))
	_wall(Vector3(0,2.4,44.8),Vector3(13.,4.8,.4))
	_wall(Vector3(0,2.4,62.7),Vector3(20.8,4.8,.4))
	_block("stone3", Vector3(0,5,53.75), Vector3(20.6,.46,17.5))
	for x: float in gates:
		_stair(x)
		var side := signf(x)
		_wall(Vector3(side*10.3,2.4,53.75),Vector3(.4,4.8,17.5))
		_wall(Vector3(side*5.075,2.4,54),Vector3(3.65,4.8,9))
		for i in 6:
			var z := 45.15+i*3.4
			_arch(x,0,z,1.42,.36)
			if i < 5:
				_arch(x,0,z+1.7,1.61,3.41,false)
			if i % 2 == 1:
				_lamp(Vector3(x,2.77,z),true)
		for i in 7:
			_tomb_face(Vector3(side*10.08,0,46.25+i*2.33),-side)
		for i in 4:
			_tomb_face(Vector3(side*3.23,0,50.63+i*2.25),-side)
			_tomb_face(Vector3(side*6.92,0,50.63+i*2.25),side)
		# A pale pool at each turn remains visible when the gas is shut.
		for z in [47.25,60.75]:
			_light(Vector3(x,2.8,z), Color("84afcc"),2.1,6.,self)
			_lamp(Vector3(side*4.85,3.12,z),true)
			_block("iron_round",Vector3(side*4.85,4.48,z),Vector3(.026,.72,.026))
			# Recessed iron ventilation grilles face the cross passages.
			var face := Vector3(side*5.07,1.42,49.5 if z < 50 else 58.5)
			var outward := Vector3.FORWARD if z < 50 else Vector3.BACK
			_block("slate",face + outward*.038,Vector3(1.96,2.31,.092))
			_block("black",face + outward*.087,Vector3(1.7,2.08,.022))
			for k in range(-5,6):
				_block("iron_round",face+outward*.112+Vector3.RIGHT*k*.149,Vector3(.041,2.14,.041))
			for h in [-.83,0.,.83]:
				_block("brass",face+outward*.128+Vector3.UP*h,Vector3(1.81,.036,.026))
	for i in 4:
		_arch(0,0,49.62+i*2.92,3.03,.5)
	for z in [45.14,62.36]:
		_cross(Vector3(0,2.16,z), 1.9)
		_light(Vector3(0,2.4,z + (1. if z < 50 else -1.)),Color("90b2ba"),1.9,6.,self)
		_block("iron_round",Vector3(0,3.85,z),Vector3(.04,2.1,.04))
	_sarcophagus()
	_batch(architecture,self)
	# The gas fixtures and handwheel move independently of the stonework.
	for x: float in gates:
		for i in [1,3,5]:
			_flame(Vector3(x,2.77,45.15+i*3.4),_gas)
	for x in [-4.85,4.85]:
		for z in [47.25,60.75]:
			_flame(Vector3(x,3.12,z),_gas)
	_batch(architecture,_gas)
	for i in 16:
		var p := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/16.)*.27
		_beam("brass",p,p.rotated(Vector3.BACK,TAU/16.),.039)
		if i%4 == 0:
			_beam("iron",Vector3.ZERO,p,.033)
	_block("brass_round", Vector3.ZERO, Vector3(.125,.114,.125), Basis(Vector3.RIGHT, PI*.5))
	_batch(architecture,_wheel)
	set_gas(false)


func set_gas(on: bool) -> void:
	lit = on
	_gas.visible = on
	_wheel.rotation.z = .72 if on else 0.


func _wall(at: Vector3, size: Vector3) -> void:
	_block("stone2",at,size)
	_solid(at,size)
	for y in [.18,2.62,3.87]:
		_block("slate",Vector3(at.x,y,at.z),Vector3(size.x+.096,.18,size.z+.096))
		_block("stone3",Vector3(at.x,y+.125,at.z),Vector3(size.x+.13,.065,size.z+.13))


func _stair(x: float) -> void:
	_wall(Vector3(x,4.8,35.92),Vector3(3.24,3.6,.4))
	_block("black",Vector3(x,4.38,36.138),Vector3(2.13,2.76,.08))
	for i in 15:
		_block("iron_round",Vector3(x+.145*(i-7),4.38,36.21),Vector3(.043,2.76,.043))
	for y in [3.2,4.07,5.24,5.64]:
		_block("iron",Vector3(x,y,36.23),Vector3(2.14,.081,.063))
	for side in [-1,1]:
		_block("brass",Vector3(x+side*.16,4.28,36.305),Vector3(.042,.34,.084))
		_wall(Vector3(x+side*1.8,3.3,40.53),Vector3(.4,6.6,9.06))
		_beam("brass", Vector3(x+side*1.27,3.94,39),Vector3(x+side*1.27,.94,45),.068)
		for i in 6:
			_block("iron_round",Vector3(x+side*1.27,3.47-.6*i,39+1.2*i),Vector3(.039,.94,.039))
	_solid(Vector3(x,2.8,37.5), Vector3(3.2,.4,3))
	_block("stone3",Vector3(x,2.8,37.5),Vector3(3.2,.4,3))
	_block("stone2",Vector3(x,6.76,40.5),Vector3(3.2,.4,9))
	# Close the change in headroom between the landing and the barrel vault.
	_block("stone2",Vector3(x,5.61,44.94),Vector3(3.2,2.1,.17))
	var tilt := Basis(Vector3.RIGHT, atan2(3.,6.))
	_solid(Vector3(x,1.5,42)-tilt.y*.1,Vector3(3.2,.2,sqrt(45.)),tilt)
	for i in 20:
		_block("stone3",Vector3(x,2.81-i*.15,39.15+i*.30),Vector3(3.2,.23,.3))
		_block("slate",Vector3(x,2.89-i*.15,39.301+i*.30),Vector3(3.2,.049,.032))
	for i in 4:
		_arch(x,3. if i == 0 else 3.-(i-1)*1.12,36.45+i*2.22,1.43,.4)
	_light(Vector3(x,5.2,37.6),Color("83afcf"),2.3,5.7,self)
	_lamp(Vector3(x,4.08,41.91),false)
	_block("iron_round",Vector3(x,5.91,41.91),Vector3(.026,1.49,.026))


func _arch(x: float, base: float, z: float, r: float, depth: float, ribs := true) -> void:
	var rise := minf(r,2.24)
	var foot := Vector3(x,base+2.23,z)
	for i in 17:
		var a := (i+.5)*PI/17.
		var loc := foot + Vector3(cos(a)*r, sin(a)*rise, 0)
		var tangent := Vector2(-sin(a)*r,cos(a)*rise)
		var angle := atan2(-tangent.x,tangent.y)
		var finish := "ivory" if ribs and i == 8 else ("stone3" if ribs else "stone2")
		_block(finish, loc, Vector3(.43 if i == 8 else .32,(tangent.length()+.13)*PI/17.,depth),
			Basis(Vector3.BACK,angle))
	if not ribs:
		return
	for side in [-1,1]:
		var post := Vector3(x+side*r,base,z)
		_block("stone3_round",post+Vector3.UP*1.11,Vector3(.34,2.22,.34))
		for y in [.12,.29,2.04,2.19]:
			_block("slate" if y in [.12,2.19] else "stone3", post+Vector3.UP*y,Vector3(.46,.16,.48))


func _tomb_face(at: Vector3, side: float) -> void:
	# Courses of inset loculi with metal pulls and recessed brass crosses.
	for i in 3:
		var p := at+Vector3(side*.046,.69+i*.741,0)
		_block("black",p,Vector3(.11,.721,2.09))
		_block("stone3" if i != 1 else "marble", p+Vector3.RIGHT*side*.049,Vector3(.108,.648,2.017))
		for edge in [-1,1]:
			_block("brass",p+Vector3(side*.12,.016,edge*.768),Vector3(.042,.086,.22))
			_block("iron",p+Vector3(side*.118,edge*.27,0),Vector3(.035,.015,1.9))
		_block("brass",p+Vector3.RIGHT*side*.12,Vector3(.04,.413,.051))
		_block("brass",p+Vector3(side*.12,.067,0),Vector3(.04,.048,.235))


func _cross(at: Vector3, height: float) -> void:
	_block("brass",at,Vector3(.069*height,height,.09))
	_block("brass",at+Vector3.UP*.19*height,Vector3(.56*height,.068*height,.095))


func _flame(at: Vector3, parent: Node3D) -> void:
	_block("wick_round",at,Vector3(.126,.26,.126))
	_light(at,Color("ffa65a"),3.4,6.4,parent)


func _lamp(at: Vector3, gas: bool) -> void:
	_block("iron_round",at+Vector3.UP*.64,Vector3(.028,.96,.028))
	for sign_y in [-1,1]:
		_block("brass_round",at+Vector3.UP*sign_y*.175,Vector3(.263,.058,.263))
		_block("iron_round",at+Vector3.UP*sign_y*.23,Vector3(.157,.069,.157))
	for i in 6:
		_block("iron_round",at+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/6.)*.108,Vector3(.019,.33,.019))
	if not gas:
		_flame(at,self)


func _sarcophagus() -> void:
	_solid(Vector3(0,.64,54),Vector3(1.66,1.28,3.1))
	for step in [["slate",.11,1.66,.22,3.1],["marble",.28,1.52,.16,2.98],["stone2",.7,1.38,.71,2.83],
			["slate",1.08,1.53,.112,2.99],["marble",1.18,1.66,.124,3.1],["ivory",1.29,1.4,.092,2.9]]:
		_block(step[0],Vector3(0,step[1],54),Vector3(step[2],step[3],step[4]))
	_block("brass",Vector3(0,1.355,54),Vector3(.109,.043,2.4))
	_block("brass",Vector3(0,1.355,53.5),Vector3(.94,.044,.105))
	_block("iron_round", WHEEL+Vector3.BACK*.21, Vector3(.1,.42,.1), Basis(Vector3.RIGHT,PI*.5))
	for side in [-1,1]:
		_block("iron_round",Vector3(side*.57,.19,52.34),Vector3(.114,.88,.114))
		_block("brass_round",Vector3(side*.57,.65,52.34),Vector3(.166,.083,.166))
		_block("iron_round",Vector3(side*.297,.53,52.34),Vector3(.078,.59,.078),Basis(Vector3.BACK,PI*.5))
		_lamp(Vector3(side*1.16,2.91,53.92),false)
		_block("iron_round",Vector3(side*1.16,4.12,53.92),Vector3(.025,1.43,.025))
	_light(Vector3(0,3.4,56.85),Color("7994b6"),2.95,6.5,self)
