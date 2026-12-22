extends Node3D
## Stonework is instanced by finish. Coordinates are metres from the crypt
## floor with south along +Z, directly beneath the pair of family vaults.
const Plan := preload("res://scripts/crypt_plan.gd")
const Vigil := preload("res://scripts/lazarus_altar.gd")
const WHEEL := Vector3(0, .91, 52.22)
const TILE := {"stone2": 2.3, "stone3": 2.8, "marble": 2.7, "slate": 1.9,
	"iron": .77, "brass": .78, "black": 1., "ivory": 2.6}
var lit := false
var _parts := {}
var _gas_points: Array[Vector3] = []
var _gas: Node3D
var _wheel: Node3D
var _sockets: Node3D
var _cup: Node3D
var _drain_mount: Node3D
var _winch_mount: Node3D
var _drain: Node3D
var _water: MeshInstance3D
var _winch: Node3D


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
	_solid(Vector3(0,-.22,53.75),Vector3(Plan.LONG_WALL*2,.44,17.5))
	_block("black",Vector3(0,-.18,53.75),Vector3(20.2,.29,17.5))
	for i in 20:
		for j in 20:
			_block("slate" if i in [6,13] or j in [4,15] else "stone3",
				Vector3((i-9.5)*1.01,-.06,45+(j+.5)*.875), Vector3(1.002,.12,.867))
	_wall(Vector3(0,2.4,44.8),Vector3(13.,4.8,.4))
	_wall(Vector3(0,2.4,62.7),Vector3(61.4,4.8,.4))
	_block("stone3", Vector3(0,5,53.75), Vector3(61.4,.46,17.5))
	for x: float in gates:
		_stair(x)
		var side := signf(x)
		_wing(int(side))
		var divider: Rect2 = Plan.DIVIDERS[0 if side < 0 else 1]
		_wall(Vector3(divider.get_center().x,2.4,divider.get_center().y),Vector3(.4,4.8,divider.size.y))
		_wall(Vector3(side*5.075,2.4,54),Vector3(3.65,4.8,9))
		for i in 6:
			var z := 45.15+i*3.4
			_arch(x,0,z,1.42,.36)
			if i < 5:
				_arch(x,0,z+1.7,1.61,3.41,false)
			if i % 2 == 1:
				_lamp(Vector3(x,2.77,z),true)
		for i in 4:
			_tomb_face(Vector3(side*10.08,0,50.69+i*2.37),-side)
			_tomb_face(Vector3(side*10.52,0,50.69+i*2.37),side)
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
	for point in _gas_points:
		_flame(point,_gas)
	_batch(architecture,_gas)
	for i in 16:
		var p := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/16.)*.27
		_beam("brass",p,p.rotated(Vector3.BACK,TAU/16.),.039)
		if i%4 == 0:
			_beam("iron",Vector3.ZERO,p,.033)
	_block("brass_round", Vector3.ZERO, Vector3(.125,.114,.125), Basis(Vector3.RIGHT, PI*.5))
	_batch(architecture,_wheel)
	_fittings(architecture)
	set_gas(false)


func set_gas(on: bool) -> void:
	lit = on
	_gas.visible = on
	_wheel.rotation.z = .72 if on else 0.


func _wall(at: Vector3, size: Vector3) -> void:
	_block("stone2",at,size)
	_solid(at,size)
	# Return the courses at corners with a slight height step. Lapped
	# mouldings would otherwise place two surfaces on the same plane.
	var step := .006 if size.x > size.z else 0.
	for y in [.18,2.62,3.87]:
		_block("slate",Vector3(at.x,y,at.z),Vector3(size.x+.096,.18+step,size.z+.096))
		_block("stone3",Vector3(at.x,y+.125,at.z),Vector3(size.x+.13,.065+step,size.z+.13))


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
		_block(finish, loc, Vector3(.43 if i == 8 else .32,(tangent.length()+.13)*PI/17.,depth+.003*(i%2)),
			Basis(Vector3.BACK,angle))
	if not ribs:
		return
	for side in [-1,1]:
		var post := Vector3(x+side*r,base,z)
		_block("stone3_round",post+Vector3.UP*1.11,Vector3(.34,2.22,.34))
		for y in [.12,.29,2.04,2.19]:
			var lip: bool = y in [.12,2.19]
			_block("slate" if lip else "stone3",post+Vector3.UP*y,
				Vector3(.467,.16,.487) if lip else Vector3(.46,.16,.48))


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
		_block("brass",p+Vector3(side*.12,.067,0),Vector3(.047,.048,.235))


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


func _wing(side: int) -> void:
	var west := side < 0
	var center := 20.2 * side
	var mid := Vector3(center,-.44 if west else -2.11,53.75)
	_block("black",mid,Vector3(20.2,.21,17.5))
	for i in 20:
		for j in 20:
			# The lip of the cistern covers the cut edges of the paving.
			if not west and i >= 8 and i < 12 and j >= 5 and j < 15:
				continue
			var edge := i in [3,7,12,16] or j in [4,15]
			var tile := ("marble" if edge else "stone3") if west else ("stone3" if edge else "slate")
			_block(tile,Vector3(center+(i-9.5)*1.01,-.06,45+(j+.5)*.875),Vector3(1.002,.12,.867))
	_wall(Vector3(30.5*side,2.4,53.75),Vector3(.4,4.8,17.5))
	# Separate the wall courses from the stair risers and their returns.
	_wall(Vector3(20.59*side,2.4,44.8),Vector3(20.18,4.8,.4))
	if west:
		_ossuary()
	else:
		_cistern()
	# These run on the handwheel circuit in the burial chapel.
	for z in [47.12,60.62]:
		for x in [14.28,26.12]:
			var point := Vector3(side*x,2.81,z)
			_lamp(point,true)
			_block("iron_round",point+Vector3.UP*1.55,Vector3(.029,1.19,.029))
			_gas_points.append(point)
		_light(Vector3(center,2.8,z),Color("dca980") if west else Color("8bbeca"),2.5,7.5,self)


func _ossuary() -> void:
	# A pair of burial aisles flanks a cross-shaped gallery. The old
	# reliquaries face the crossing, with sealed niches on their short ends.
	for bank: Rect2 in Plan.TOMBS:
		var p := Vector3(bank.get_center().x,0,bank.get_center().y)
		_wall(p+Vector3.UP*2.4,Vector3(bank.size.x,4.8,bank.size.y))
		for s: int in [-1,1]:
			_tomb_face(p+Vector3.RIGHT*s*1.851,s)
			for j in [-1,0,1]:
				_reliquary(p+Vector3(j*1.12,0,s*1.55),s)
	for j in 7:
		if j != 3:
			_tomb_face(Vector3(-30.28,0,46.66+j*2.36),1)
	_west_tomb()
	for z in [49.72,52.38,55.72,58.38]:
		_arch(-20.2,0,z,2.52,.43)
		_arch(-28.35,0,z,1.91,.38)
		_arch(-12.25,0,z,1.72,.38)
	# The crossing has a suspended brass corona with eight little flames.
	var ring := Vector3(-20.2,2.91,54.05)
	for j in 16:
		var ray := Vector3.RIGHT.rotated(Vector3.UP,j*PI/8)
		var tip := ring+ray*1.28
		_beam("brass",tip,ring+ray.rotated(Vector3.UP,PI/8)*1.28,.055+.003*(j%2))
		if j%4 == 0:
			_beam("iron",tip,ring+Vector3.UP*1.51,.022)
		if j%2 == 0:
			_block("brass_round",tip+Vector3.UP*.064,Vector3(.139,.09,.139))
			_block("wick_round",tip+Vector3.UP*.18,Vector3(.069,.149,.069))
	_block("iron_round",ring+Vector3.UP*1.644,Vector3(.038,.569,.038))
	_light(ring+Vector3.DOWN*.4,Color("ffb05d"),4.3,7.8,self)
	for x in [-28.42,-12.17]:
		_light(Vector3(x,2.2,54.06),Color("91adcc"),2.2,6.4,self)
	for z in [45.145,62.355]:
		_cross(Vector3(-20.2,2.27,z),2.37)


func _west_tomb() -> void:
	# Marble bed beneath the painted tablet, with a brass-edged step.
	var p := Vector3(-29.9,0,Vigil.BLOOD.z)
	_solid(p+Vector3.UP*.48,Vector3(.8,.96,2.49))
	_block("slate",p+Vector3.UP*.11,Vector3(.8,.22,2.49))
	_block("stone3",p+Vector3.UP*.51,Vector3(.68,.60,2.39))
	_block("brass",p+Vector3.UP*.814,Vector3(.75,.038,2.43))
	_block("ivory",p+Vector3.UP*.905,Vector3(.8,.15,2.49))
	_block("slate",p+Vector3(-.33,1.74,0),Vector3(.14,1.52,2.48))
	_block("marble",p+Vector3(-.30,1.74,0),Vector3(.15,1.38,2.36))
	for s in [-1.,1.]:
		_block("brass",p+Vector3(-.22,1.74,s*1.155),Vector3(.023,1.33,.017))
		_block("brass",p+Vector3(-.22,1.74+s*.66,0),Vector3(.023,.018,2.33))
		_cross(p+Vector3(-.213,1.74,s*.981),.40)


func _reliquary(p: Vector3, side: int) -> void:
	# Three open bone shelves built into a marble-lined niche.
	var out := Vector3.BACK*side
	_block("black",p+Vector3.UP*1.412+out*.011,Vector3(.98,2.24,.082))
	for s: int in [-1,1]:
		_block("marble",p+Vector3(s*.513,1.412,side*.068),Vector3(.092,2.26,.153))
	for j in 4:
		var shelf := p+Vector3.UP*(.349+j*.69)
		_block("stone3",shelf+out*.097,Vector3(1.024,.104,.237))
		if j == 3:
			break
		# Long bones lie on either side of each cranium.
		var at := shelf+out*.099+Vector3.UP*.224
		var tilt := sin(at.x*13.+at.z*4.+j*27.)
		var face := Basis(Vector3.UP,(PI if side<0 else 0.)+tilt*.31)
		var turn := face*Basis(Vector3.RIGHT,PI*.5)
		_block("ivory_round",at,Vector3(.222,.146,.251),turn)
		_block("ivory",at+face*Vector3(0,-.103,.036),Vector3(.142,.138,.116),face)
		_block("black",at+face*Vector3(0,-.111,.096),Vector3(.112,.016,.009),face)
		_block("black",at+face*Vector3(0,-.065,.096),Vector3(.026,.034,.009),face*Basis(Vector3.BACK,PI*.25))
		for s: int in [-1,1]:
			var cheek := face*Vector3(.066*s,-.047,.067)
			_block("ivory_round",at+cheek,Vector3(.066,.049,.043),turn)
			_block("black_round",at+face*Vector3(.045*s,-.018,.093),Vector3(.061,.027,.058),turn)
			for k in 3:
				_block("ivory_round",at+Vector3(.307*s,.071*k-.143,0),Vector3(.047,.26,.047),Basis(Vector3.BACK,PI*.5+.08*s*k))


func _cistern() -> void:
	# A sealed stone curb and iron guard surround the lowered water surface.
	var size := Plan.BASIN.size
	var center := Plan.BASIN.get_center()
	var basin := Vector3(center.x,0,center.y)
	_solid(basin+Vector3.UP*.572,Vector3(size.x,1.144,size.y))
	# A real lined well beneath the animated surface. The continuous walk
	# collider stays under the curb even with the sluice fully open.
	_block("slate",basin+Vector3.DOWN*1.89,Vector3(size.x,.18,size.y))
	for side in [-1,1]:
		_block("stone2",basin+Vector3(side*2.23,-.98,0),Vector3(.54,1.84,8.3))
		_block("stone2",basin+Vector3(0,-.98,side*4.12),Vector3(4.2,1.84,.47))
	for s: int in [-1,1]:
		for across: bool in [false,true]:
			var axis := Vector3.RIGHT if across else Vector3.BACK
			var half := size.x*.5 if across else size.y*.5
			var p := basin+(Vector3.BACK*4.121 if across else Vector3.RIGHT*2.23)*s
			_block("stone2",p,Vector3(5.,.572,.465) if across else Vector3(.536,.57,7.78))
			_block("marble",p+Vector3.UP*.329,Vector3(5.13,.12,.535) if across else Vector3(.6,.116,7.73))
			for y in [.73,1.091]:
				var offset := axis*(half-.228)
				_beam("brass" if y>1 else "iron",p+Vector3.UP*y-offset,p+Vector3.UP*y+offset,.059 if across else .064)
			var count := 4 if across else 7
			for j in count:
				var post := p+axis*((half-.23)*(2.*j/count-1.))
				_block("iron_round",post+Vector3.UP*.74,Vector3(.053,.77,.053))
				_block("brass_round",post+Vector3.UP*1.134,Vector3(.093,.072,.093))
	for bed: Rect2 in Plan.PUMPS:
		var p := Vector3(bed.get_center().x,0,bed.get_center().y)
		_solid(p+Vector3.UP*2.4,Vector3(bed.size.x,4.8,bed.size.y))
		_block("stone3",p+Vector3.UP*.355,Vector3(bed.size.x,.71,bed.size.y))
		_block("slate",p+Vector3.UP*.711,Vector3(1.32,.15,6.63))
		for i: int in [-1,0,1]:
			var axis := p+Vector3.BACK*(i*2.4)
			_block("iron_round",axis+Vector3.UP*2.76,Vector3(.813,4.1,.813))
			for y in [.92,1.73,3.48,4.56]:
				_block("brass_round",axis+Vector3.UP*y,Vector3(.93,.103,.93))
			# Overhead feed pipes connect the pumps to the central channel.
			var dir := signf(p.x-basin.x)
			_block("iron_round",axis+Vector3(-2.35*dir,3.24,0),Vector3(.3,4.7,.3),Basis(Vector3.BACK,PI*.5))
			_block("iron_round",axis+Vector3(-4.6*dir,2.61,0),Vector3(.37,1.52,.37))
			_block("brass_round",axis+Vector3(-4.6*dir,1.88,0),Vector3(.437,.13,.437))
		for z in [-1.29,1.29]:
			_block("iron",p+Vector3(0,2.390,z),Vector3(.25,3.47,1.98))
			for j in 9:
				_block("slate",p+Vector3(0,1.02+.347*j,z),Vector3(.407,.11,1.966))
	for z in [50.98,53.75,56.52]:
		_arch(12.1,0,z,1.58,.421)
		_arch(28.5,0,z,1.76,.421)
		_arch(20.2,0,z,5.9,.437,false)
	for x in [12.09,28.57]:
		_lamp(Vector3(x,2.797,53.75),false)
	for z in [51.2,56.3]:
		_light(Vector3(20.2,.79,z),Color("61b8b0"),2.9,5.7,self)
	for x in [16.15,24.21]:
		_light(Vector3(x,2.3,53.75),Color("87abbe"),1.84,5.1,self)


# Keep the full assembly of each mechanism together, including its brackets.
func _mount(architecture: Node3D, title: String) -> Node3D:
	var group := Node3D.new()
	group.name = title
	group.hide()
	add_child(group)
	_batch(architecture,group)
	return group


func _fittings(architecture: Node3D) -> void:
	for i in Plan.TOMBS.size():
		var toward := Vector3.BACK if i < 2 else Vector3.FORWARD
		for inner in [true,false]:
			var base := Vigil.socket(i,inner) - position
			_block("brass",base-toward*.17-Vector3.UP*.052,Vector3(.20,.049,.42))
			_beam("iron",base-Vector3.UP*.068,base-Vector3.UP*.32-toward*.31,.045)
			_block("brass_round",base-Vector3.UP*.017,Vector3(.245,.039,.245))
			_block("black_round",base+Vector3.UP*.004,Vector3(.165,.009,.165))
			_block("brass_round",base+Vector3.UP*.011,Vector3(.111,.018,.111))
			_block("black_round",base+Vector3.UP*.021,Vector3(.082,.004,.082))
	_sockets = _mount(architecture,"Vigil sockets")
	# The northern rail carries a fluted pouring cup, a winch and a drain.
	var cup := Vector3(19.2,1.13,49.45)
	for j in 5:
		var width := .22+.048*j
		_block("brass_round",cup+Vector3.UP*(.044*j-.09),Vector3(width,.047,width))
	_block("black_round",cup+Vector3.UP*.114,Vector3(.365,.014,.365))
	_block("brass_round",cup+Vector3(0,-.015,.42),Vector3(.094,.78,.094),Basis(Vector3.RIGHT,PI*.5))
	_block("brass_round",cup+Vector3(0,-.22,.8),Vector3(.092,.47,.092))
	_cup = _mount(architecture,"Pouring cup")
	_block("iron_round",Vector3(21.45,.56,49.62),Vector3(.173,1.19,.173))
	_block("iron_round",Vector3(21.45,1.06,49.47),Vector3(.148,.54,.148),Basis(Vector3.RIGHT,PI*.5))
	_drain_mount = _mount(architecture,"Drain pipe")
	for side in [-1,1]:
		_block("iron",Vector3(20.24+side*.209,.8,49.47),Vector3(.067,.87,.162))
		_beam("iron",Vector3(20.24+side*.209,1.12,49.48),Vector3(20.24,1.4,50.74),.054)
	_block("brass_round",Vector3(20.24,1.4,50.74),Vector3(.24,.123,.24),Basis(Vector3.BACK,PI*.5))
	_beam("black",Vector3(20.24,1.24,49.47),Vector3(20.24,1.51,50.74),.027)
	_winch_mount = _mount(architecture,"Hoist")
	_drain = Node3D.new()
	_drain.name = "Drain handwheel"
	_drain.position = Vector3(21.45,1.06,49.24)
	_drain_mount.add_child(_drain)
	for j in 24:
		var ray := Vector3.RIGHT.rotated(Vector3.BACK,j*TAU/24.)*.323
		_beam("brass",ray,ray.rotated(Vector3.BACK,TAU/24.),.046)
		if j%4 == 0:
			_beam("iron",Vector3.ZERO,ray,.041)
	_block("brass_round",Vector3.ZERO,Vector3(.14,.127,.14),Basis(Vector3.RIGHT,PI*.5))
	_block("ivory_round",Vector3(.32,0,-.08),Vector3(.059,.176,.059),Basis(Vector3.RIGHT,PI*.5))
	_batch(architecture,_drain)
	_winch = Node3D.new()
	_winch.name = "Windlass"
	_winch.position = Vector3(20.24,1.12,49.38)
	_winch_mount.add_child(_winch)
	var axle := Basis(Vector3.BACK,PI*.5)
	for i in range(-5,6):
		_block("black_round",Vector3.RIGHT*.032*i,Vector3(.29,.031,.29),axle)
	for s in [-1,1]:
		_block("brass_round",Vector3.RIGHT*.18*s,Vector3(.36,.032,.36),axle)
	_block("iron_round",Vector3.ZERO,Vector3(.1,.58,.1),axle)
	_block("brass",Vector3(.28,0,-.127),Vector3(.034,.04,.303))
	_block("ivory_round",Vector3(.36,0,-.262),Vector3(.066,.16,.066),axle)
	_batch(architecture,_winch)
	var surface := PlaneMesh.new()
	surface.size = Vector2(4.04,7.84)
	surface.subdivide_width = 48
	surface.subdivide_depth = 92
	var glaze := ShaderMaterial.new()
	glaze.shader = Shader.new()
	glaze.shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform float purity = 0.0;
uniform float hour = 0.0;
varying float ripple;
void vertex() {
	vec2 p = VERTEX.xz;
	float d = length(p + vec2(1.0,3.5));
	ripple = sin(8.5*p.x + 3.0*p.y + hour*1.7)
		+ sin(12.0*p.y + hour*1.25 + cos(3.0*p.x - hour))
		+ sin(d*17.5 - hour*4.0);
	VERTEX.y += ripple*0.009;
}
void fragment() {
	float crest = smoothstep(1.2, 3.0, ripple);
	ALBEDO = mix(vec3(0.008,0.035,0.048),vec3(0.028,0.17,0.19),purity);
	ALBEDO += vec3(0.055,0.12,0.125)*crest;
	ROUGHNESS = 0.17;
	METALLIC = 0.32;
	EMISSION = purity * vec3(0.04,0.14,0.13) * (0.23 + crest);
}
"""
	_water = MeshInstance3D.new()
	_water.name = "Cistern water"
	_water.mesh = surface
	_water.material_override = glaze
	_water.position = Vector3(20.2,-.2,53.75)
	add_child(_water)


func reveal(book) -> void:
	_sockets.visible = book.knows_lazarus()
	var nile = book.nile
	_cup.visible = book.informed("water") and (nile.purified or (nile.ears and nile.mixed and book.rites.marks.has("bowl")))
	_drain_mount.visible = book.informed("drain") and nile.purified
	_winch_mount.visible = book.informed("haul") and nile.drained


func cistern_state(time: float, purity: float, drained: float, raised: float) -> void:
	_water.visible = drained < 1.
	_water.position.y = lerpf(-.2,-1.84,drained)
	var glaze := _water.material_override as ShaderMaterial
	glaze.set_shader_parameter("purity",purity)
	glaze.set_shader_parameter("hour",time)
	_drain.rotation.z = -minf(1.,drained*2.)*TAU*1.5
	_winch.rotation.x = -raised*TAU*4.
