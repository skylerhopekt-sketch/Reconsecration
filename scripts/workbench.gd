extends Node3D
## East courtyard, between the two raised beds. Local +Z faces the nave walk.
const Models := preload("res://scripts/work_models.gd")
const CENTER := Vector3(9.65, 0, 9)
const TOP := .96
const REACH := 2.65
const OAK := 0
const IRON := 1
const BRASS := 2
const LIGHT := 3
const HELD := """
shader_type spatial;
render_mode shadows_disabled, fog_disabled;
void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = mix(POSITION.z, POSITION.w, .92);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = .46;
	EMISSION = COLOR.rgb * .19;
}
"""

var _game
var _solid := StaticBody3D.new()
var _kit := Node3D.new()
var _held := Node3D.new()
var _bucket: MeshInstance3D
var _sponge: MeshInstance3D
var _motion := 0.0
var _clock := 0.0
var _dip := .52
var _sections: Array[SurfaceTool] = []


func setup(game) -> void:
	_game = game
	name = "EastWorkBench"
	position = CENTER
	rotation.y = -PI * .5
	add_child(_solid)
	# Table and tool board also provide actual surfaces for the interaction ray.
	_box_shape(Vector3(0, .545, 0), Vector3(2.24, 1.09, .86))
	_box_shape(Vector3(0, 1.64, -.325), Vector3(2.24, 1.1, .16))
	var grid: AStarGrid2D = game.grid
	var half := Vector2(.43, 1.12) + Vector2.ONE * .33
	var center := Vector2(CENTER.x, -CENTER.z)
	var first := Vector2i(((center-half) / grid.cell_size).ceil())
	var last := Vector2i(((center+half) / grid.cell_size).floor())
	grid.fill_solid_region(Rect2i(first,last-first+Vector2i.ONE), true)
	_table()
	_kit.name = "WashKit"
	add_child(_kit)
	_prop(_kit, "bucket", Vector3(-.5, TOP, .04), -.24)
	_prop(_kit, "soap", Vector3(-.09, TOP, .15), -.35)
	_prop(_kit, "sponge", Vector3(.18, TOP, .14), .29)
	_held.name = "HeldWashKit"
	game.eyes.add_child(_held)
	_bucket = _prop(_held, "bucket", Vector3.ZERO, 0)
	var soap := _prop(_bucket, "soap", Vector3(.037, .227, .037), -.62)
	_sponge = _prop(_held, "sponge", Vector3.ZERO, 0)
	var shader := Shader.new()
	shader.code = HELD
	var material := ShaderMaterial.new()
	material.shader = shader
	for part in [_bucket, soap, _sponge]:
		part.material_override = material
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.ignore_occlusion_culling = true
	refresh()
	equip(false)


func point() -> Vector3:
	return CENTER + Vector3.UP * 1.07


func approach() -> Vector3:
	return CENTER + Vector3(-2, .03, 0)


func under_reticle() -> bool:
	if _game.level != 0:
		return false
	var eyes: Camera3D = _game.eyes
	var eye := eyes.global_position
	if to_local(eye).z <= .42 or eye.distance_squared_to(point()) > 10.0:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye, eye - eyes.global_basis.z * REACH,
			1, [_game.player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.get("collider") == _solid


func refresh() -> void:
	_kit.visible = not _game.book.restore.kit


func equip(enabled: bool) -> void:
	_held.visible = enabled
	_motion = 0
	_dip = .52
	animate(0, false)


func animate(delta: float, active: bool) -> void:
	if not _held.visible:
		return
	_clock += delta
	_motion = move_toward(_motion, 1.0 if active else 0.0, delta * 6.0)
	if delta > 0 and _game.pressed_button == MOUSE_BUTTON_RIGHT:
		_dip = 0.0
	_dip = minf(.52, _dip + delta)
	var dip := smoothstep(.0, .22, _dip) - smoothstep(.28, .52, _dip)
	var width := get_viewport().get_visible_rect().size.aspect() / (16.0/9.0)
	var field := tan(deg_to_rad(_game.eyes.fov) * .5) / .74
	var factor := minf(width, 1.0) * field
	var sweep := sin(_clock * 11.6)
	var press := cos(_clock * 23.2)
	var sway := sin(_clock * 1.82) * .008
	# Park the pail at the edge of the frame, leaving the reticle and lantern clear.
	_bucket.scale = Vector3.ONE * .56 * factor
	_bucket.position = Vector3((.555 - .102*dip) * width, -.514 + sway + .091*dip, -.62 / field)
	_bucket.rotation = Vector3(.10, -.51, sway * 2)
	_sponge.scale = Vector3.ONE * factor
	_sponge.position = Vector3((.302 + _motion * (.136*sweep - .222)) * width * field,
			(-.205 + sway + _motion * (.111 + .038*press)) * field, -.52 - _motion * .093)
	_sponge.rotation = Vector3(.54 + .48*_motion, -.34 + .21*sweep*_motion, -.09 + .13*sweep*_motion)
	if dip > 0:
		_sponge.position = _sponge.position.lerp(_bucket.transform * Vector3(-.02, .22, .058), dip)
		_sponge.rotation.x = lerpf(_sponge.rotation.x, .13, dip)


func _prop(parent: Node3D, id: String, at: Vector3, yaw: float) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = id.capitalize()
	item.mesh = Models.model(id)
	item.position = at
	item.rotation.y = yaw
	parent.add_child(item)
	return item


func _box_shape(at: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	collider.position = at
	_solid.add_child(collider)


func _box(coat: int, at: Vector3, size: Vector3, angle := 0.0) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	_sections[coat].append_from(shape, 0, Transform3D(Basis(Vector3.BACK,angle),at))


func _rod(coat: int, a: Vector3, b: Vector3, radius: float) -> void:
	var shape := CylinderMesh.new()
	shape.radial_segments = 12
	shape.rings = 0
	shape.height = a.distance_to(b)
	shape.top_radius = radius
	shape.bottom_radius = radius
	var turn := Basis(Quaternion(Vector3.UP, a.direction_to(b)))
	_sections[coat].append_from(shape, 0, Transform3D(turn, a.lerp(b,.5)))


func _table() -> void:
	for i in 4:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = [Color("eac4a6"),Color("607280"),Color("ffe7bd"),Color("ffcb71")][i]
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(1.05, .74, 1.08)
		mat.metallic = .66 if i in [IRON,BRASS] else .0
		mat.roughness = .42 if i in [IRON,BRASS] else .74
		if i == LIGHT:
			mat.emission_enabled = true
			mat.emission = Color("ffbd64")
			mat.emission_energy_multiplier = 3.1
		elif i == OAK:
			mat.albedo_texture = preload("res://assets/gear/oak.jpg")
		else:
			mat.albedo_texture = preload("res://assets/gear/brass.jpg")
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(mat)
		_sections.append(tool)
	# Oak plank top, iron shoes and a low tool rack.
	for i in 4:
		_box(OAK,Vector3(0,TOP-.061,-.318+i*.212),Vector3(2.22,.122,.207))
	for i in 3:
		_box(OAK,Vector3(0,.19,-.22+i*.22),Vector3(2.04,.066,.212))
	for s in [-1.0, 1.0]:
		for t in [-1.0, 1.0]:
			var p := Vector3(.97*s,0,.295*t)
			_box(OAK,p+Vector3.UP*.42,Vector3(.14,.84,.14))
			_box(IRON,p+Vector3.UP*.065,Vector3(.155,.13,.155))
			_box(IRON,p+Vector3.UP*.779,Vector3(.15,.11,.15))
		_box(IRON,Vector3(s*1.027,.891,0),Vector3(.066,.13,.864))
		_box(OAK,Vector3(s*.98,1.56,-.323),Vector3(.145,1.23,.15))
		_box(BRASS,Vector3(s*.98,2.137,-.323),Vector3(.174,.061,.171))
		for x in [s*.98,s*.91]:
			_rod(BRASS,Vector3(x,.899,.406),Vector3(x,.899,.439),.014)
		var drawer := Vector3(s*.429,.732,.318)
		_box(OAK,drawer,Vector3(.846,.193,.086))
		_box(BRASS,drawer+Vector3.BACK*.049,Vector3(.171,.072,.018))
		_rod(IRON,drawer+Vector3(-.054,0,.092),drawer+Vector3(.054,0,.092),.014)
		for t in [-1,1]:
			_rod(BRASS,drawer+Vector3(.054*t,0,.049),drawer+Vector3(.054*t,0,.092),.013)
	for i in 8:
		_box(OAK,Vector3(-.79+.226*i,1.578,-.35),Vector3(.222,1.176,.089))
	_box(IRON,Vector3(0,2.03,-.262),Vector3(1.87,.245,.078))
	for h in [1.933,2.127]:
		_box(BRASS,Vector3(0,h,-.216),Vector3(1.855,.014,.024))
	_box(OAK,Vector3(0,2.195,-.29),Vector3(2.218,.083,.337))
	_tools()
	var skin := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	for tool in _sections:
		tool.commit(mesh)
	_sections.clear()
	skin.mesh = mesh
	add_child(skin)
	var label := Label3D.new()
	label.text = "W O R K B E N C H"
	label.font = preload("res://assets/display.ttf")
	label.font_size = 82
	label.pixel_size = .00186
	label.outline_size = 0
	label.modulate = Color("ffdf97")
	label.position = Vector3(0,2.03,-.214)
	add_child(label)
	var light := OmniLight3D.new()
	light.position = Vector3(-.53,1.81,.34)
	light.light_color = Color("ffd39a")
	light.light_energy = 2.7
	light.omni_range = 4.18
	light.light_size = .21
	add_child(light)


func _tools() -> void:
	# Iron vice with a brass spindle and sliding handle.
	_box(IRON,Vector3(.762,1.003,.18),Vector3(.285,.086,.317))
	for z in [.147,.338]:
		_box(IRON,Vector3(.762,1.09,z),Vector3(.213,.139,.076))
		_box(BRASS,Vector3(.762,1.144,z),Vector3(.239,.067,.083))
	_rod(IRON,Vector3(.762,1.052,.076),Vector3(.762,1.052,.428),.034)
	_rod(BRASS,Vector3(.762,.924,.421),Vector3(.762,1.178,.421),.011)
	for y in [.924,1.178]:
		_rod(IRON,Vector3(.762,y-.014,.421),Vector3(.762,y+.014,.421),.022)
	# Scriber, square and a beech mallet hung on the board.
	for x in [-.43,-.08,.31,.68]:
		_rod(BRASS,Vector3(x,1.747,-.327),Vector3(x,1.747,-.18),.021)
	_box(BRASS,Vector3(-.43,1.55,-.232),Vector3(.185,.432,.031))
	for i in 11:
		_box(IRON,Vector3(-.364,1.37+i*.034,-.214),Vector3(.047 if i%2 else .03,.006,.007))
	_box(IRON,Vector3(-.073,1.517,-.235),Vector3(.057,.452,.044))
	_box(BRASS,Vector3(.018,1.721,-.235),Vector3(.241,.065,.051))
	for s in [-1,1]:
		_rod(IRON,Vector3(.31,1.72,-.228),Vector3(.31+s*.114,1.283,-.228),.012)
	_rod(OAK,Vector3(.68,1.29,-.234),Vector3(.68,1.774,-.234),.027)
	_box(OAK,Vector3(.68,1.688,-.214),Vector3(.28,.113,.116))
	for s in [-1,1]:
		_box(IRON,Vector3(.68+s*.105,1.688,-.214),Vector3(.022,.119,.121))
	# A caged lamp hangs over the basin.
	var lamp := Vector3(-.76,1.715,-.112)
	_rod(BRASS,lamp,lamp+Vector3.UP*.45,.013)
	_rod(LIGHT,lamp-Vector3.UP*.103,lamp+Vector3.UP*.103,.063)
	for s in [-1,1]:
		_rod(IRON,lamp+Vector3.UP*.105*s,lamp+Vector3.UP*.137*s,.086)
	for i in 6:
		var r := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/6) * .074
		_rod(BRASS,lamp+r-Vector3.UP*.108,lamp+r+Vector3.UP*.108,.006)
