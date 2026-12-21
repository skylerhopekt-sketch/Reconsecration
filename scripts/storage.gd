extends Node3D
## Furniture positions in plan metres. Local +Z is the face of each cabinet.
## Only the moving drawer or lid changes transform. The carcass stays solid.
const Plan := preload("res://scripts/storage_plan.gd")
const REACH := 2.50
const PITCH := .295
const TOP := .888
const FILING := [1, 2, 3, 6, 8]
const POSITIONS := [
	Vector2(-7.32,13.5), Vector2(-8.98,16.24), Vector2(-28.52,17.5), Vector2(-16.42,20.19),
	Vector2(-16.8,14.95), Vector2(-19.5,5.52), Vector2(8.98,16.24), Vector2(28.42,17.5),
	Vector2(10.65,14.9), Vector2(19.52,5.6), Vector2(16.99,20.1), Vector2(4.1,-16.8),
	Vector2(-1,-41.6), Vector2(-18,-42.55), Vector2(18,-42.55), Vector2(-7.24,27.5)
]
const FACING := [
	Vector2.RIGHT, Vector2.DOWN, Vector2.RIGHT, Vector2.DOWN,
	Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.LEFT,
	Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.DOWN,
	Vector2.DOWN, Vector2.DOWN, Vector2.DOWN, Vector2.RIGHT
]
const NAMES := [
	"Nave dresser", "Gallery files", "Council files", "Archive files",
	"Vestry dresser", "Laundry chest", "Passage files", "Linen dresser",
	"Sheet music files", "Bell keeper’s trunk", "Baptistry dresser", "Courtyard chest",
	"Sexton’s trunk", "West grave chest", "East grave chest", "Sanctuary dresser"
]
const FINISH := """
shader_type spatial;
uniform sampler2D oak : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
void fragment(){
	bool timber = UV2.x < .5;
	vec3 sample_color = timber ? texture(oak,UV).rgb : texture(brass,UV).rgb;
	vec3 ref = timber ? vec3(.24,.117,.041) : vec3(.38,.19,.057);
	ALBEDO = COLOR.rgb * clamp(sample_color / ref,vec3(.42),vec3(1.58));
	ROUGHNESS = UV2.y;
	METALLIC = timber ? .04 : .67;
}
"""
const GOLD := Color("c29456")
const DARK := Color("352519")
const IRON := Color("48433b")
const EDGE := Color("927451")
var _game
var _cases: Array[StaticBody3D] = []
var _parts: Array[MeshInstance3D] = []
var _amount := PackedFloat32Array()
var _open := -1
var _material := ShaderMaterial.new()
var _surface: SurfaceTool
var _contents: Node3D
var _key_mesh: ArrayMesh
var _key_finish := StandardMaterial3D.new()


func setup(game) -> void:
	_game = game
	name = "SearchableFurniture"
	var shader := Shader.new()
	shader.code = FINISH
	_material.shader = shader
	_material.set_shader_parameter("oak", preload("res://assets/gear/oak.jpg"))
	_material.set_shader_parameter("brass", preload("res://assets/gear/brass.jpg"))
	_key_finish.albedo_color = Color("efbf64")
	_key_finish.metallic = .72
	_key_finish.roughness = .29
	_key_finish.emission_enabled = true
	_key_finish.emission = Color("c77c2d")
	_key_finish.emission_energy_multiplier = .24
	_amount.resize(Plan.BINS)
	for room in range(POSITIONS.size()):
		var unit := StaticBody3D.new()
		unit.name = NAMES[room]
		add_child(unit)
		_cases.append(unit)
		var pos: Vector2 = POSITIONS[room]
		var front: Vector2 = FACING[room]
		var floor_y := float(game.layout["piles"][room*6][2]) - .015
		unit.position = Vector3(pos.x, floor_y, -pos.y)
		unit.rotation.y = atan2(front.x, -front.y)
		var chest := Plan.count(room) == 1
		var steel := room in FILING
		var width := .76 if steel else (1.04 if chest else 1.14)
		# Include the protruding handle in the front face of the collider.
		# Up close the downward ray at the bottom pull can otherwise hit floor.
		var depth := .64 if chest else .68
		var offset := (depth-.61)*.5
		var size := Vector3(width, .66 if chest else 1.095, depth)
		var box := BoxShape3D.new()
		box.size = size
		var collision := CollisionShape3D.new()
		collision.shape = box
		collision.position = Vector3(0,size.y*.5,offset)
		unit.add_child(collision)
		var grid: AStarGrid2D = game.grid
		var span := Vector2(size.x, size.z) if front.x == 0.0 else Vector2(size.z, size.x)
		var margin := span*.5 + Vector2.ONE*.33
		var center := pos + front*offset
		var first := Vector2i(((center-margin)/grid.cell_size).ceil())
		var end := Vector2i(((center+margin)/grid.cell_size).floor()) + Vector2i.ONE
		grid.fill_solid_region(Rect2i(first,end-first).intersection(grid.region),true)
		var finish := Color("415353") if steel else Color("794728")
		if room % 3 == 1:
			finish = finish.darkened(.18)
		elif room % 3 == 2:
			finish = finish.lerp(Color("75624d"),.32)
		_build_case(unit,width,chest,steel,finish)
		for k in range(Plan.count(room)):
			_begin()
			if chest:
				_lid(width,finish)
			else:
				_drawer(width,steel,finish,k)
			var part := _commit(unit,"Lid" if chest else "Drawer%d" % (k+1))
			_parts.append(part)
	reset()


func point(bin: int) -> Vector3:
	var room := Plan.room(bin)
	if Plan.count(room) == 1:
		return _parts[bin].to_global(Vector3(0,.027,.626))
	return _parts[bin].to_global(Vector3(0,0,.376))


func approach(bin: int) -> Vector2:
	var room := Plan.room(bin)
	return POSITIONS[room] + FACING[room]*1.31


func label(bin: int) -> String:
	var room := Plan.room(bin)
	if Plan.count(room) == 1:
		return NAMES[room]
	return "%s  ·  %s drawer" % [NAMES[room],["upper","middle","lower"][bin-Plan.first(room)]]


func focus() -> int:
	var eyes: Camera3D = _game.eyes
	var origin := eyes.global_position
	var ray := PhysicsRayQueryParameters3D.create(origin,origin-eyes.global_basis.z*REACH,1,[_game.player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return -1
	var room := _cases.find(hit.collider)
	if room < 0:
		return -1
	if Plan.count(room) == 1:
		return Plan.first(room)
	var unit := _cases[room]
	var local := unit.to_local(hit.position)
	if local.z < .37 or local.y < .12 or local.y > 1.05:
		return -1
	return Plan.first(room) + clampi(roundi((TOP-local.y)/PITCH),0,2)


func show_bin(bin: int) -> void:
	if bin >= 0 and bin < _parts.size():
		_open = bin
		refresh_contents()
		set_process(true)


func shut() -> void:
	_open = -1
	_clear_contents()
	set_process(true)


func reset() -> void:
	_open = -1
	_clear_contents()
	_amount.fill(0.0)
	for i in range(_parts.size()):
		_pose(i)
	set_process(false)


func _clear_contents() -> void:
	if is_instance_valid(_contents):
		_contents.free()
	_contents = null


func refresh_contents() -> void:
	_clear_contents()
	if _open < 0:
		return
	var room := Plan.room(_open)
	var chest := Plan.count(room) == 1
	var door := Plan.key_in(_open)
	var key_present: bool = door >= 0 and not _game.book.keys_held[door]
	# Keep the contents attached to the sliding box, never to a hinged lid.
	_contents = Node3D.new()
	_contents.name = "Contents"
	var parent: Node3D = _cases[room] if chest else _parts[_open]
	parent.add_child(_contents)
	_contents.position.y = .349 if chest else .002
	var pieces: Array = _game.book.bins[_open]
	var columns := clampi(pieces.size(),1,4)
	var span := .849 if chest else (.526 if room in FILING else .902)
	var pitch := span / columns
	for j in range(pieces.size()):
		var id: Vector2i = pieces[j]
		var item := MeshInstance3D.new()
		item.name = "Piece_%02d_%02d" % [id.x,id.y]
		item.mesh = _game.loose.piece(id.x,id.y).mesh
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The source pivots include uneven bottle bottoms and folded paper.
		# Fit the rotated bounds and settle the lowest point on the tray.
		var yaw := .32 * sin(13.0*id.x + 7.0*id.y)
		var pose := Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
		var bounds := pose * item.mesh.get_aabb()
		var limit := Vector3(pitch*.90,.161 if chest else .115,.147)
		var fits := limit / bounds.size.max(Vector3.ONE*.001)
		var factor := minf(1.0,minf(fits.x,minf(fits.y,fits.z)))
		var x := (j%columns - (columns-1)*.5)*pitch
		var z := .057 if j < columns else -.105
		var pivot := Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
		pose.basis = pose.basis.scaled(Vector3.ONE*factor)
		pose.origin = Vector3(x,0,z) - pivot*factor
		item.transform = pose
		_contents.add_child(item)
	if key_present:
		_add_key(chest)


func _add_key(chest: bool) -> void:
	var height := .16 if chest else .099
	_begin()
	_block(Vector3(0,height*.5,.178),Vector3(.188,height,.078),Color("63302a"))
	_block(Vector3(0,height,.178),Vector3(.191,.004,.08),Color("963e30"))
	_commit(_contents,"KeyRest")
	if not _key_mesh:
		_begin()
		# Pierced bow, stepped barrel and two unequal wards.
		_block(Vector3(.023,0,0),Vector3(.105,.009,.009),GOLD,true)
		var center := Vector3(-.05,0,0)
		for i in range(24):
			var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/24)
			var b := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/24)
			var top := center + Vector3.UP*.004
			var bottom := center - Vector3.UP*.004
			_face(top+a*.026,top+b*.026,top+b*.017,top+a*.017)
			_face(bottom+a*.026,bottom+b*.026,top+b*.026,top+a*.026)
			_face(bottom+b*.017,bottom+a*.017,top+a*.017,top+b*.017)
		for x in [-.023,-.013,.038]:
			_block(Vector3(x,0,0),Vector3(.005,.012,.016),GOLD,true)
		_block(Vector3(.054,0,.009),Vector3(.009,.008,.024),GOLD,true)
		_block(Vector3(.069,0,.006),Vector3(.009,.008,.018),GOLD,true)
		_key_mesh = _surface.commit()
	var key := MeshInstance3D.new()
	key.name = "BrassKey"
	key.mesh = _key_mesh
	key.material_override = _key_finish
	key.position = Vector3(0,height+.008,.178)
	key.rotation.y = .089
	_contents.add_child(key)


func _pose(bin: int) -> void:
	var room := Plan.room(bin)
	var t := smoothstep(0.0,1.0,_amount[bin])
	if Plan.count(room) == 1:
		_parts[bin].position = Vector3(0,.554,-.289)
		_parts[bin].rotation.x = -.46*PI*t
	else:
		_parts[bin].position = Vector3(0, TOP-PITCH*(bin-Plan.first(room)), .35*t)


func _process(delta: float) -> void:
	var moving := false
	for i in range(_parts.size()):
		var goal := 1.0 if i == _open else 0.0
		if _amount[i] != goal:
			_amount[i] = move_toward(_amount[i], goal, delta*2.65)
			_pose(i)
			moving = true
	if not moving:
		set_process(false)


func _begin() -> void:
	_surface = SurfaceTool.new()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func _commit(parent: Node3D, title: String) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = title
	mesh.mesh = _surface.commit()
	mesh.material_override = _material
	parent.add_child(mesh)
	return mesh


func _face(a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	var n := (b-a).cross(c-a).normalized()
	var tangent := (b-a).normalized()
	var bitangent := n.cross(tangent)
	for p: Vector3 in [a,c,b,a,d,c]:
		_surface.set_normal(n)
		_surface.set_uv(Vector2(p.dot(tangent),p.dot(bitangent))*1.9)
		_surface.add_vertex(p)


func _block(center: Vector3,size: Vector3,tint: Color,metal: bool = false) -> void:
	_surface.set_color(tint.srgb_to_linear())
	_surface.set_uv2(Vector2(1,.42) if metal else Vector2(0,.63))
	var half := size*.5
	for axis in range(3):
		var n := Vector3.ZERO
		var u := Vector3.ZERO
		var v := Vector3.ZERO
		n[axis] = half[axis]
		u[(axis+1)%3] = half[(axis+1)%3]
		v[(axis+2)%3] = half[(axis+2)%3]
		_face(center+n-u-v,center+n+u-v,center+n+u+v,center+n-u+v)
		_face(center-n-u-v,center-n-u+v,center-n+u+v,center-n+u-v)


func _bolt(at: Vector3, radius := .009) -> void:
	_surface.set_color(GOLD.srgb_to_linear())
	_surface.set_uv2(Vector2(1,.34))
	for i in range(8):
		var a := Vector3.RIGHT.rotated(Vector3.BACK,TAU*i/8)*radius
		var b := Vector3.RIGHT.rotated(Vector3.BACK,TAU*(i+1)/8)*radius
		var peak := at + Vector3.BACK*radius*.6
		var normal := (b-a).cross(peak-at-a).normalized()
		for p: Vector3 in [at+a,peak,at+b]:
			_surface.set_normal(normal)
			_surface.set_uv(Vector2(p.x,p.y))
			_surface.add_vertex(p)


func _build_case(unit: Node3D,w: float,chest: bool,steel: bool,wood: Color) -> void:
	_begin()
	var h := .554 if chest else 1.05
	var trim := IRON if steel or chest else wood.darkened(.27)
	_block(Vector3(0,h*.5,-.266),Vector3(w-.04,h,.045),wood.darkened(.38),steel)
	_block(Vector3(0,.095,0),Vector3(w,.073,.601),trim,steel or chest)
	_block(Vector3(0,.137,0),Vector3(w-.019,.016,.582),EDGE,true)
	for s in [-1,1]:
		_block(Vector3(s*(w*.5-.043),h*.5+.05,0),Vector3(.058,h-.10,.567),wood,steel)
		for side in [-1,1]:
			_block(Vector3(s*(w*.5-.079),.043,side*.225),Vector3(.101,.086,.097),trim,steel)
		_block(Vector3(s*(w*.5-.044),h*.5+.05,.287),Vector3(.037,h-.10,.015),trim,steel or chest)
		for yy in [.175,h-.043]:
			_bolt(Vector3(s*(w*.5-.044),yy,.296))
	if chest:
		for j in range(4):
			_block(Vector3(0,.194+j*.102,.255),Vector3(w-.14,.099,.052),wood.darkened(j*.04))
		_block(Vector3(0,.337,0),Vector3(w-.143,.021,.466),DARK)
		for s in [-1,1]:
			_block(Vector3(s*(w*.5-.041),.539,0),Vector3(.082,.024,.59),IRON,true)
			_block(Vector3(0,.539,s*.265),Vector3(w-.164,.024,.06),IRON,true)
			_block(Vector3(s*.343,.342,.284),Vector3(.048,.412,.022),IRON,true)
			for yy in [.185,.306,.489]:
				_bolt(Vector3(s*.343,yy,.297))
		_block(Vector3(0,.477,.289),Vector3(.092,.127,.024),EDGE,true)
		_block(Vector3(0,.456,.303),Vector3(.018,.044,.007),DARK)
	else:
		_block(Vector3(0,h,0),Vector3(w,.031,.591),trim,steel)
		_block(Vector3(0,h+.026,0),Vector3(w+.01,.032,.61),wood,steel)
		for i in range(2):
			_block(Vector3(0,TOP-PITCH*(i+.5),.255),Vector3(w-.12,.021,.063),trim,steel)
	_commit(unit,"Carcass")


func _drawer(w: float,steel: bool,wood: Color,index: int) -> void:
	var panel := w-.158
	# A real open box rides forward on each pair of runners.
	_block(Vector3(0,-.013,.006),Vector3(panel,.026,.493),DARK)
	_block(Vector3(0,-.006,-.23),Vector3(panel,.206,.023),wood.darkened(.33),steel)
	for s in [-1,1]:
		_block(Vector3(s*(panel*.5-.011),-.014,0),Vector3(.022,.187,.49),wood.darkened(.28),steel)
	_block(Vector3(0,0,.263),Vector3(panel,.26,.048),wood.darkened(index*.045),steel)
	if steel:
		_block(Vector3(0,.073,.291),Vector3(.168,.056,.013),EDGE,true)
		_block(Vector3(0,.073,.3),Vector3(.148,.039,.006),Color("e1c999"))
		for i in range(index+1):
			_block(Vector3((i-index*.5)*.019,.073,.304),Vector3(.005,.028,.003),DARK)
	else:
		_block(Vector3(0,0,.291),Vector3(panel-.041,.217,.011),wood.darkened(.34))
		_block(Vector3(0,0,.301),Vector3(panel-.07,.188,.018),wood)
		for s in [-1,1]:
			_block(Vector3(0,s*.071,.312),Vector3(panel-.129,.005,.005),EDGE,true)
	for s in [-1,1]:
		_block(Vector3(s*.096,0,.305),Vector3(.044,.058,.04),EDGE,true)
		_block(Vector3(s*.096,0,.346),Vector3(.022,.024,.051),GOLD,true)
		for yy in [-.019,.019]:
			_bolt(Vector3(s*.096,yy,.326),.006)
	_block(Vector3(0,0,.37),Vector3(.224,.024,.023),GOLD,true)
	_block(Vector3(0,-.014,.369),Vector3(.167,.005,.018),IRON,true)


func _lid(w: float,wood: Color) -> void:
	for j in range(5):
		_block(Vector3(0,.046,.061+j*.115),Vector3(w-.013,.086,.113),wood.darkened(.05*j))
	for s in [-1,1]:
		_block(Vector3(s*.343,.094,.291),Vector3(.05,.013,.586),IRON,true)
		_block(Vector3(s*.343,.045,.584),Vector3(.05,.101,.016),IRON,true)
		_bolt(Vector3(s*.343,.05,.594))
		_block(Vector3(s*.339,0,0),Vector3(.114,.027,.023),EDGE,true)
	_block(Vector3(0,.027,.59),Vector3(.081,.103,.028),GOLD,true)
	_block(Vector3(0,.027,.617),Vector3(.141,.023,.025),EDGE,true)
