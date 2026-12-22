extends Node3D
## The west triforium. Positions in this file are physical metres measured
## east, north and up from the gallery floor. Only the navigation grid shifts.
const Levels := preload("res://scripts/levels.gd")
const PARTITION := 13.0
const Plan := preload("res://scripts/wall_plan.gd")
const SITES := [
	Vector2(-10.9, 6.3), Vector2(-11.3, 10.7), Vector2(-17.6, 6.6),
	Vector2(-18.8, 10.3), Vector2(-23.7, 6.8), Vector2(-24.4, 10.2),
	Vector2(-11.6, 16.6), Vector2(-12.6, 22.8), Vector2(-18.4, 15.7),
	Vector2(-19.0, 22.8), Vector2(-24.8, 16.6), Vector2(-24.4, 22.4),
]
const TILE := {
	"slate": 1.9, "marble": 2.7, "stone2": 2.3, "stone3": 2.8, "ivory": 2.6,
	"plaster": 3.2, "leak": 1.8, "oak": 1.8, "walnut": 2., "velvet": 1.4,
	"brass": .78, "iron": .77, "steel": .88, "black": 1., "carpet": 1.1,
}
var _grid: AStarGrid2D
var _architecture: Node3D
var _batches := {}
var _walls: Array[Dictionary] = []


func setup(game) -> void:
	name = "WestTriforium"
	position.y = Levels.HEIGHTS[1]
	_grid = game.grid
	_architecture = game.get_node("Architecture")
	# Open the landing continuously into the gallery before carving out
	# walls, choir stalls and scriptorium stacks.
	_region(-28, 3.5, -8.5, 26, false)
	_region(-12.9, .0, -8.5, 4, false)
	_shell()
	_bridge()
	_gallery()
	_scriptorium()
	_batch_meshes()
	_architecture = null
	_grid = null


func setup_finishes(finishes) -> void:
	for wall in _walls:
		if not wall.stain:
			wall.clean = finishes.clean(wall.dirty)


func refresh_finishes(washed: Array[bool]) -> void:
	for wall in _walls:
		var clean := washed[wall.mark]
		if wall.stain:
			wall.draw.visible = not clean
		else:
			wall.draw.material_override = wall.clean if clean else wall.dirty


func _region(x0: float, n0: float, x1: float, n1: float, solid: bool) -> void:
	var offset := Vector2(Levels.STRIDE, 0)
	var first := Vector2i(((Vector2(x0,n0) + offset) / _grid.cell_size).ceil())
	var last := Vector2i(((Vector2(x1,n1) + offset) / _grid.cell_size).floor())
	_grid.fill_solid_region(Rect2i(first, last-first+Vector2i.ONE), solid)


func _block(x: float, n: float, w: float, d: float, h: float, base := 0.) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w,h,d)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.position = Vector3(x,base+h*.5,-n)
	body.add_child(collider)
	add_child(body)
	if base + h > .02 and base < 1.8:
		_region(x-w*.5-.33, n-d*.5-.33, x+w*.5+.33, n+d*.5+.33, true)


func _box(material: String, x: float, n: float, y: float, w: float, d: float, h: float,
		rotation := Basis.IDENTITY) -> void:
	var basis := rotation * Basis.from_scale(Vector3(w,h,d))
	if not _batches.has(material):
		_batches[material] = []
	_batches[material].append(Transform3D(basis, Vector3(x,y,-n)))


func _wall_box(material: String, x: float, n: float, y: float, w: float, d: float, h: float) -> void:
	# Split at actual room boundaries, including both faces of the
	# freestanding organ screen. Collision stays whole throughout.
	if x == Plan.CHOIR_SCREEN:
		_box("wall%d_%s" % [Plan.SCREEN_WEST, material], x-w*.25,n,y,w*.5,d,h)
		_box("wall%d_%s" % [Plan.SCREEN_EAST, material], x+w*.25,n,y,w*.5,d,h)
		return
	var choir := Plan.NORTH if n == PARTITION else Plan.SOUTH
	var scriptorium := Plan.SOUTH if n == PARTITION else Plan.NORTH
	if n != PARTITION and d > w:
		choir = Plan.WEST if x < Plan.CHOIR_SCREEN else Plan.EAST
		scriptorium = choir
	var south := n - d * .5
	var north := n + d * .5
	var cut := clampf(PARTITION, south, north)
	if south < cut:
		_box("wall%d_%s" % [Plan.FACES[16][choir], material], x, (south + cut) * .5, y, w, cut - south, h)
	if cut < north:
		_box("wall%d_%s" % [Plan.FACES[17][scriptorium], material], x, (cut + north) * .5, y, w, north - cut, h)


func _beam(material: String, a: Vector3, b: Vector3, w: float, d: float) -> void:
	var mid := a.lerp(b,.5)
	# The long axis follows the beam. Use the transverse axis for its width.
	var up := a.direction_to(b)
	var transverse := Vector3.FORWARD if absf(up.z) < .95 else Vector3.RIGHT
	var side := up.cross(transverse).normalized()
	_box(material,mid.x,-mid.z,mid.y,w,d,a.distance_to(b)+.012,Basis(side,up,side.cross(up)))


func _batch_meshes() -> void:
	# Use the imported stone, timber, metal and their normal maps at the same
	# physical scale as the original Blender sets. One draw per finish.
	var finishes := {}
	for part: MeshInstance3D in _architecture.find_children("*","MeshInstance3D",true,false):
		var mesh := part.mesh as ArrayMesh
		if mesh == null:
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
		if finishes.size() == TILE.size():
			break
	var rng := RandomNumberGenerator.new()
	rng.seed = 972
	for key: String in _batches:
		var wall := key.begins_with("wall")
		var material := key.get_slice("_", 1) if wall else key
		var draw := MultiMeshInstance3D.new()
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		if key.begins_with("gable"):
			batch.mesh = PrismMesh.new()
		elif key.begins_with("pipe"):
			var cylinder := CylinderMesh.new()
			cylinder.radial_segments = 12
			cylinder.rings = 0
			cylinder.height = 1
			cylinder.top_radius = .5
			cylinder.bottom_radius = .5
			batch.mesh = cylinder
		else:
			batch.mesh = BoxMesh.new()
		batch.use_colors = true
		batch.instance_count = _batches[key].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i, _batches[key][i])
			var tone := rng.randf_range(.64,1.)
			# Keep the same tint on either side of a split wall.
			if wall and material != "leak":
				tone = .9
			batch.set_instance_color(i,Color(tone,tone,tone))
		draw.name = key
		draw.multimesh = batch
		draw.material_override = finishes[material.trim_prefix("pipe").trim_prefix("gable")]
		if wall:
			_walls.append({
				"mark": key.get_slice("_", 0).trim_prefix("wall").to_int(), "draw": draw, "stain": material == "leak",
				"dirty": draw.material_override, "clean": null
			})
		add_child(draw)
	_batches.clear()


func _fitting(source: String, origin: Vector3, at: Vector3, scale_factor: float, yaw := 0.) -> void:
	var model := _architecture.find_child(source, true, false) as MeshInstance3D
	var fitting := MeshInstance3D.new()
	fitting.mesh = model.mesh
	fitting.name = source
	fitting.basis = Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale_factor)
	fitting.position = at - fitting.basis * origin
	add_child(fitting)


func _light(at: Vector3, color: String, energy: float, reach: float) -> void:
	var bulb := OmniLight3D.new()
	bulb.position = at
	bulb.light_color = Color(color)
	bulb.light_energy = energy
	bulb.omni_range = reach
	bulb.light_size = .58
	bulb.distance_fade_enabled = true
	bulb.distance_fade_begin = 24
	bulb.distance_fade_length = 9
	add_child(bulb)


func _wall(x: float, n: float, w: float, d: float) -> void:
	_wall_box("plaster",x,n,3.1,w,d,6.2)
	_wall_box("stone2",x,n,.29,w+.055,d+.055,.58)
	_wall_box("ivory",x,n,.62,w+.11,d+.11,.095)
	_wall_box("stone3",x,n,3.28,w+.105,d+.105,.22)
	_wall_box("ivory",x,n,3.43,w+.17,d+.17,.08)
	_wall_box("stone2",x,n,5.96,w+.22,d+.22,.44)
	_block(x,n,w+.08,d+.08,6.2)


func _column(x: float, n: float) -> void:
	_block(x,n,.68,.68,3.4)
	for band in [[.19,.38,.71],[.43,.12,.62],[3.03,.15,.56],[3.16,.13,.62],[3.31,.18,.73]]:
		_box("stone3",x,n,band[0],band[2],band[2],band[1])
	for dx: float in [-.155, .155]:
		for dn: float in [-.155, .155]:
			_box("pipeivory",x+dx,n+dn,1.74,.24,.24,2.62)


func _arch(a: Vector2, b: Vector2, peak: float, thick: float) -> void:
	# A pair of rising arcs meet at the pointed crown.
	for side in [a,b]:
		var spring := Vector3(side.x,3.35,-side.y)
		var apex := Vector3((a.x+b.x)*.5,peak,-(a.y+b.y)*.5)
		var last := spring
		for k in range(1,11):
			var t := k*.1
			var p := spring.lerp(apex,t*t)
			p.y = lerpf(3.35,peak,t)
			# Seat the joints inside the next voussoir instead of laying
			# two identical broad faces over one another at each join.
			var depth := thick + .005 * ((k + int(side == a)) % 2)
			_beam("stone3",last,p,thick,depth)
			_beam("ivory",last-Vector3.UP*.10,p-Vector3.UP*.10,thick*.55,depth*.55)
			last = p


func _shell() -> void:
	_box("stone2",-18.25,14.75,-.21,19.5,22.5,.38)
	_block(-18.25,14.75,19.5,22.5,.4,-.4)
	for i in 26:
		for j in 30:
			var paving := "marble" if (i+j)%2 == 0 else "stone3"
			if i in [4,21] or j in [3,26]:
				paving = "slate"
			_box(paving,-27.625+i*.75,3.875+j*.75,-.018,.744,.744,.036)
	_wall(-27.82,14.75,.36,22.47)
	_wall(-8.68,14.75,.36,22.47)
	_wall(-18.25,25.82,19.09,.36)
	_wall(-19.62,3.68,16.41,.36)
	_wall(-26.825,13,1.65,.36)
	_wall(-17.5,13,9,.36)
	_wall(-8.92,13,.36,.36)
	for n in [4.75,11.66]:
		_wall(Plan.CHOIR_SCREEN,n,.34,2.46 if n < 6 else 2.32)
	for x in [-24,-11]:
		for side in [-2,2]:
			_column(x+side,13)
		_arch(Vector2(x-2,13),Vector2(x+2,13),5.34,.385)
		_wall_box("stone2",x,13,5.83,4.01,.36,.74)
	_arch(Vector2(-14,6),Vector2(-14,10.5),5.55,.33)
	for n in [3.88,12.6]:
		for x in [-26.8,-20.35,-14]:
			_column(x,n)
	for x in [-26.8,-20.35]:
		for n in [3.88,12.6]:
			_arch(Vector2(x,n),Vector2(x+6.4,16.48-n),5.92,.21)
	_box("walnut",-18.25,14.75,6.28,19.6,22.66,.24)
	for i in 16:
		_box("oak",-18.25,3.58+1.49*i,6.04,19.25,.145,.24)
	# Slate and standing seams visible from the higher roof walk.
	for s in [-1,1]:
		var angle := Basis(Vector3.BACK,-s*.19)
		_box("slate",-18.25+s*4.88,14.75,7.31,10,22.9,.13,angle)
		for j in 29:
			_box("iron",-18.25+s*4.88,3.45+j*.805,7.39,10,.038,.075,angle)
	_box("iron",-18.25,14.75,8.29,.3,22.9,.16)
	for n in [3.57,25.93]:
		_box("gablestone2",-18.25,n,7.26,19.62,.22,1.92)
		_box("ivory",-18.25,n,6.36,19.84,.36,.12)
		for s in [-1,1]:
			_beam("iron",Vector3(-18.25+s*9.79,6.4,-n),Vector3(-18.25,8.29,-n),.22,.35)
	# Damp marks fan down from the cornice and broken roof joints.
	var rng := RandomNumberGenerator.new()
	rng.seed = 36211
	for edge: float in [-27.625,-8.875]:
		for patch in 6:
			var n := rng.randf_range(4.55,24.8)
			for k in 12:
				var length := rng.randf_range(.34,2.7)*(1.-absf(k-5.5)*.068)
				_wall_box("leak",edge,n+.075*k,3.28-length*.5,.022+.005*patch,.074,length)


func _bridge() -> void:
	# The roof of the ground passage doubles as the choir's open loggia.
	_block(-10.75,1.75,4.5,3.5,.29,-.29)
	_box("stone2",-10.75,1.75,-.159,4.5,3.5,.262)
	for i in 6:
		for j in 5:
			_box("slate" if i in [0,5] or j == 0 else "marble",-12.625+i*.75,.35+j*.7,-.015,.744,.694,.03)
	# Balustrades stop at the east wall of the well, leaving the sill free.
	_block(-10.65,.14,4.2,.23,1.33)
	_block(-8.62,1.78,.23,3.45,1.33)
	for end in [false,true]:
		var length := 3.15 if end else 4.04
		var at := Vector2(-8.62,.14)
		var dir := Vector2.DOWN if end else Vector2.LEFT
		var mid := at + dir*length*.5
		_box("stone3",mid.x,mid.y,.16,.21 if end else length,length if end else .21,.32)
		_box("brass",mid.x,mid.y,1.24,.12 if end else length,length if end else .12,.08)
		var count := 18 if end else 23
		for i in range(1,count):
			var p := at + dir * (length*i/count)
			_box("iron",p.x,p.y,.765,.055,.055,.895)
			_box("brass",p.x,p.y,.82,.078,.078,.10)
		for i in range(1,4):
			var p := at + dir * (length*i/3.0)
			_box("stone2",p.x,p.y,.794,.22,.22,1.02)
			_box("ivory",p.x,p.y,1.34,.27,.27,.09)
	_box("stone2",-8.62,.14,.7,.29,.29,1.4)
	_wall_box("stone3",-10,3.68,4.77,2.9,.36,2.92)
	_arch(Vector2(-11.36,3.55),Vector2(-8.64,3.55),4.78,.23)
	_fitting("Rose of the north wall",Vector3(0,10.15,-29.82),Vector3(-10,4.98,-3.42),.24)
	_light(Vector3(-10,4.25,-2.45),"abc9ff",2.6,6.)
	_light(Vector3(-10,3.1,-5.5),"ffbd80",2.4,7)


func _gallery() -> void:
	# A bank of stopped pipes flanks the boarded-up wind chest.
	_block(-27.01,8.25,1.3,5.04,3.15)
	_box("walnut",-27.02,8.25,.91,1.27,5.04,1.82)
	for y in [.18,1.58,1.79]:
		_box("brass",-27.02,8.25,y,1.31,5.1,.053)
	for i in 28:
		var n := 5.89+i*.175
		var length := 1.23+2.38*absf(sin(i*.17))+.22*cos(i*.54)
		_box("pipesteel",-26.73,n,1.82+length*.5,.156,.156,length)
		for y in [1.96,2.25,1.80+length]:
			_box("pipebrass",-26.73,n,y,.17,.17,.048)
		_box("black",-26.655,n,2.18,.02,.071,.069)
	for s in [-1,1]:
		var n: float = 8.25+s*3.62
		for x in [-23.46,-17.2]:
			# Keep the entire western arch open to the scriptorium aisle.
			if s > 0 and x < -20:
				continue
			_block(x,n,4.86,.79,1.57)
			_box("walnut",x,n+.32*s,.78,4.85,.15,1.56)
			_box("oak",x,n,.49,4.82,.68,.1)
			_box("brass",x,n+.32*s,1.55,4.84,.17,.056)
			for k in 7:
				_box("walnut",x-2.37+.79*k,n,.47,.103,.78,.94)
		_box("brass",-19.86,8.25+s*.98,.006,12.1,.04,.005)
	_box("velvet",-19.86,8.25,.002,12.1,2.23,.005)
	_fitting("West Chandelier",Vector3(-24.5,5,-17.5),Vector3(-20.35,6.07,-8.25),1.32)
	_light(Vector3(-20.35,4.02,-8.25),"ffb370",5.5,10)
	_light(Vector3(-24.5,2.95,-8.3),"a4caff",2.8,7.8)
	_fitting("Rose of the north wall",Vector3(0,10.15,-29.82),Vector3(-18.2,3.26,-12.7),.57)
	_light(Vector3(-18.2,3.3,-11.45),"82bcff",3.2,6)


func _scriptorium() -> void:
	for x in [-21.75,-15.5]:
		_block(x,19.25,.96,4.5,3.06)
		# Boards and backing stop inside each bay. The old full-length
		# boards shared exposed end faces with the two outside uprights.
		for bay in 4:
			var center := 17.6 + 1.1 * bay
			_box("walnut",x,center,1.46,.17,1.002,2.92)
			for i in 8:
				_box("oak",x,center,.15+.4*i,.91,1.012,.066)
		for k in 5:
			_box("walnut",x,17.05+1.1*k,1.53,.96,.10,3.06)
		_box("brass",x,19.25,2.99,.98,4.55,.046)
		_arch(Vector2(x,17),Vector2(x,21.5),5.65,.19)
		for n in [17.05,21.45]:
			_box("oak",x,n,3.17,.54,.33,.29)
	for x in [-23.48,-13.12]:
		_fitting("Archive • The wall of deeds",Vector3(-14,0,-28.45),Vector3(x,0,-25.62),1.)
		_block(x,25.14,8.1,.91,4.42)
		_block(x-2.33,24.36,.75,.77,3.4)
	for x in [-27.4,-9.1]:
		var angle := PI*.5 if x < -15 else -PI*.5
		_fitting("Rose of the north wall",Vector3(0,10.15,-29.82),Vector3(x,3.4,-19.15),.58,angle)
		_light(Vector3(x+signf(angle),3.35,-19.15),"95c3ff",4.,8.8)
	_fitting("East Chandelier",Vector3(24.5,5,-17.5),Vector3(-18.58,6.08,-19.15),1.35)
	_light(Vector3(-18.58,4.16,-19.15),"ffd3a2",6.,10.5)
	_box("carpet",-18.58,19.26,.002,2.42,11.95,.005)
	for x in [-19.67,-17.49]:
		_box("brass",x,19.26,.006,.036,11.95,.005)
