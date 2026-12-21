extends RefCounted
## A sealed roll of liners and the same film gathered around a full load.
## Both meshes use one surface with separate foil, paper and film finishes.
const FINISH := """
shader_type spatial;
render_mode cull_disabled;
uniform bool held = false;
void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.0);
	if (held) {
		POSITION.z = mix(POSITION.z,POSITION.w,.92);
	}
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = UV2.x;
	METALLIC = UV2.y;
	EMISSION = COLOR.rgb * (held ? .18 : .058);
}
"""
const INK := Color("152333")
const FOLD := Color("324158")
const GOLD := Color("e2b457")
const CORD := Color("af7636")
const PAPER := Color("702f26")
static var _roll: ArrayMesh
static var _sack: ArrayMesh


class Form:
	var tool := SurfaceTool.new()

	func _init() -> void:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	func finish(tint: Color, roughness: float = .35, metal: float = .0) -> void:
		tool.set_color(tint.srgb_to_linear())
		tool.set_uv2(Vector2(roughness,metal))

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		var n := (b-a).cross(c-a).normalized()
		for p: Vector3 in [a,c,b,a,d,c]:
			tool.set_normal(n)
			tool.add_vertex(p)

	func join(previous: PackedVector3Array, row: PackedVector3Array) -> void:
		for i in row.size():
			quad(previous[i-1],previous[i],row[i],row[i-1])

	func ring(radius: float, y: float, at: Vector3 = Vector3.ZERO, n: int = 48) -> PackedVector3Array:
		var row := PackedVector3Array()
		for i in n:
			row.append(at + Vector3(radius*sin(TAU*i/n),y,radius*cos(TAU*i/n)))
		return row

	func band(radius: float, lower: float, upper: float, at: Vector3 = Vector3.ZERO, n: int = 48) -> void:
		join(ring(radius,lower,at,n),ring(radius,upper,at,n))

	func build(size: Vector3, held: bool) -> ArrayMesh:
		var data := tool.commit_to_arrays()
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var box := AABB(vertices[0],Vector3.ZERO)
		for p in vertices:
			box = box.expand(p)
		var base := box.get_center()
		base.y = box.position.y
		var factor := size/box.size
		for i in vertices.size():
			vertices[i] = (vertices[i]-base)*factor
			normals[i] = (normals[i]/factor).normalized()
		data[Mesh.ARRAY_VERTEX] = vertices
		data[Mesh.ARRAY_NORMAL] = normals
		var model := ArrayMesh.new()
		model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		var shader := Shader.new()
		shader.code = FINISH
		var skin := ShaderMaterial.new()
		skin.shader = shader
		skin.set_shader_parameter("held",held)
		model.surface_set_material(0,skin)
		return model


static func roll() -> ArrayMesh:
	if _roll:
		return _roll
	var form := Form.new()
	# The compressed film has shallow creases where the paper pinches it.
	var prior := PackedVector3Array()
	for layer in range(21):
		var t := layer/20.0
		var row := PackedVector3Array()
		for i in range(64):
			var a := TAU*i/64
			var r := .0518 + .00056*sin(11*a+3*t) + .00027*sin(23*a-4*t)
			var y := t*.285 + .0012*sin(4*a+7*t)
			row.append(Vector3(r*sin(a),y,r*cos(a)))
		if layer:
			form.finish(INK.lerp(FOLD,.13+.09*sin(layer*4.0)),.28)
			form.join(prior,row)
		prior = row
	# Stepped edges expose thin, tightly wound layers around a hollow core.
	form.finish(Color("704c31"),.84)
	form.band(.013,0,.285)
	for y in [0.0,.285]:
		var sign_y := -1.0 if y == 0.0 else 1.0
		var last := form.ring(.013,y)
		for i in 21:
			var radius := .016 + i*.00186
			var edge := form.ring(radius,y+sign_y*(.00034 if i%2 else -.00025))
			form.finish(Color("b38a5b") if i == 0 else (INK if i%2 else FOLD),.54)
			form.join(last,edge)
			last = edge
	form.finish(PAPER,.72)
	form.band(.053,.088,.197)
	form.finish(GOLD,.36,.71)
	for h in [.092,.098,.185,.191]:
		form.band(.0536,h,h+.0018)
	# Curved gilt compass rose in the Warden's colours.
	for i in range(32):
		var a := TAU*i/32
		var b := TAU*(i+1)/32
		form.finish(GOLD,.32,.69)
		form.quad(_seal(a,.032),_seal(a,.035),_seal(b,.035),_seal(b,.032))
		if i%4 == 0:
			var length := .028 if i%8 == 0 else .023
			form.quad(_seal(a,.005),_seal(a-.37,.012),_seal(a,length),_seal(a+.37,.012))
	_roll = form.build(Vector3(.108,.285,.108),true)
	return _roll


static func _seal(angle: float, radius: float) -> Vector3:
	var around := cos(angle)*radius/.054
	return Vector3(.054*sin(around),.1425+radius*sin(angle),.054*cos(around))


static func sack() -> ArrayMesh:
	if _sack:
		return _sack
	var form := Form.new()
	# The long folds converge into a twisted neck. Above the tie the two
	# layers spring apart into a thin, scalloped fringe.
	var profile := [
		Vector2(.001,0), Vector2(.145,0), Vector2(.196,.019), Vector2(.224,.061),
		Vector2(.230,.113), Vector2(.222,.176), Vector2(.209,.238), Vector2(.187,.302),
		Vector2(.148,.354), Vector2(.095,.397), Vector2(.059,.423), Vector2(.029,.446),
		Vector2(.027,.457), Vector2(.044,.477), Vector2(.064,.496), Vector2(.080,.53)
	]
	var previous := PackedVector3Array()
	for j in profile.size():
		var row := PackedVector3Array()
		var p: Vector2 = profile[j]
		var gather := smoothstep(.26,.46,p.y)
		var twist := .12*sin(8.0*p.y) + .27*gather
		for i in 72:
			var a := TAU*i/72
			var crease := .55*cos(9*a+twist) + .31*sin(17*a) + .24*sin(23*a+.53)
			var r := p.x*(1.0+.055*cos(3*a+6*p.y)+(.052+.206*gather)*crease)
			var y := p.y
			if j > 1:
				y += (.008+.012*gather)*sin(4*a+.76*j)*(.35 if j in [11,12] else 1.0)
			var offset := Vector3(-.019*gather,y,.013*gather)
			row.append(offset + Vector3(r*sin(a+twist),0,r*cos(a+twist)*.89))
		if j:
			form.finish(INK.lerp(FOLD,.30+.12*sin(j*4.5)),.37 if j < 9 else .29)
			form.join(previous,row)
		previous = row
	# Wrap the neck twice, then trail the two ends down the shoulder.
	var knot := Vector3(-.019,.451,.013)
	form.finish(CORD,.71)
	form.band(.047,-.011,.012,knot,24)
	for y in [-.008,0.0,.008]:
		form.finish(GOLD,.55)
		form.band(.0474,y,y+.003,knot,24)
	for side in [-1,1]:
		var last := knot + Vector3(0,0,.048)
		var edge := Vector3.RIGHT*.006
		for j in range(1,9):
			var t := j/8.0
			var next := last + Vector3(side*.0065,-.005-.006*t,.010+.005*t)
			var strip := Vector3(.006*cos(t*3),.004*sin(t*3),.003)
			form.finish(GOLD.lerp(CORD,.57*t),.65)
			form.quad(last-edge,last+edge,next+strip,next-strip)
			edge = strip
			last = next
	_sack = form.build(Vector3(.46,.55,.40),false)
	return _sack
