extends RefCounted
## A shared set of physical models for the workshop, salvage and catalogue.
## Vertex colours are linear. The local origin is the centre of the footprint.

const WOOD := Color("936137")
const RUST := Color("9e5635")
const IRON := Color("52616a")
const GOLD := Color("dcab61")
const MILK := Color("f1e4b0")
const INK := Color("293b47")
const GLASS := [Color("29759b"), Color("b63f44"), Color("e8a340"), Color("269792")]
static var _cache := {}


class Form:
	var surfaces := {}
	var tool: SurfaceTool
	var rng := RandomNumberGenerator.new()

	func _init() -> void:
		rng.seed = 63724

	func finish(roughness: float, metal := 0.0) -> void:
		var key := Vector2(roughness, metal)
		if not surfaces.has(key):
			var skin := StandardMaterial3D.new()
			skin.vertex_color_use_as_albedo = true
			skin.roughness = roughness
			skin.metallic = metal
			tool = SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			tool.set_material(skin)
			surfaces[key] = tool
		tool = surfaces[key]

	func mesh() -> ArrayMesh:
		var out := ArrayMesh.new()
		for part: SurfaceTool in surfaces.values():
			part.commit(out)
		return out

	func primitive(shape: PrimitiveMesh, at: Vector3, tone: Color, turn := Basis.IDENTITY) -> void:
		var arrays := shape.get_mesh_arrays()
		var normal := turn.inverse().transposed()
		tool.set_color(tone.srgb_to_linear())
		for j in arrays[Mesh.ARRAY_INDEX]:
			tool.set_normal((normal * arrays[Mesh.ARRAY_NORMAL][j]).normalized())
			tool.add_vertex(at + turn * arrays[Mesh.ARRAY_VERTEX][j])

	func box(at: Vector3, size: Vector3, tone: Color, turn := Basis.IDENTITY) -> void:
		var shape := BoxMesh.new()
		shape.size = size
		primitive(shape, at, tone, turn)

	func rod(a: Vector3, b: Vector3, radius: float, tone: Color, sides := 10, taper := 1.0) -> void:
		var shape := CylinderMesh.new()
		shape.radial_segments = sides
		shape.rings = 0
		shape.bottom_radius = radius
		shape.top_radius = radius * taper
		shape.height = a.distance_to(b)
		primitive(shape, a.lerp(b, .5), tone, Basis(Quaternion(Vector3.UP, a.direction_to(b))))

	func oval(at: Vector3, radii: Vector3, tone: Color, detail := 8) -> void:
		var shape := SphereMesh.new()
		shape.radial_segments = detail
		shape.rings = maxi(3, detail / 2 - 1)
		primitive(shape, at, tone, Basis.from_scale(radii * 2.0))

	func triangle(a: Vector3, b: Vector3, c: Vector3, tone: Color) -> void:
		tool.set_normal((b - a).cross(c - a).normalized())
		tool.set_color(tone.srgb_to_linear())
		for p: Vector3 in [a, c, b]:
			tool.add_vertex(p)

	func outline(points: PackedVector2Array, base: float, height: float, tone: Color, bevel := .0) -> void:
		# Face each cap outwards. A smaller top ring catches the bevel light.
		if not Geometry2D.is_polygon_clockwise(points):
			points.reverse()
		var center := Vector2.ZERO
		for p in points:
			center += p
		center /= points.size()
		var lo := PackedVector3Array()
		var hi := PackedVector3Array()
		for p in points:
			var tip := p.lerp(center, bevel)
			lo.append(Vector3(p.x, base, p.y))
			hi.append(Vector3(tip.x, base + height, tip.y))
		var tri := Geometry2D.triangulate_polygon(points)
		for i in range(0, tri.size(), 3):
			var a := tri[i]
			var b := tri[i + 1]
			var c := tri[i + 2]
			triangle(hi[a], hi[c], hi[b], tone)
			triangle(lo[a], lo[b], lo[c], tone.darkened(.23))
		for i in points.size():
			var edge := tone.darkened(rng.randf_range(.09, .26))
			triangle(lo[i-1], lo[i], hi[i], edge)
			triangle(hi[i], hi[i-1], lo[i-1], edge)

	func rounded(size: Vector2, y: float, h: float, radius: float, color: Color, bevel := 0.0) -> void:
		var edge := PackedVector2Array()
		for i in 4:
			var corner := Vector2.from_angle((i + .5) * PI / 2).sign() * (size * .5 - Vector2.ONE * radius)
			for j in 6:
				edge.append(corner + radius * Vector2.from_angle((i + j * .2) * PI / 2))
		outline(edge, y, h, color, bevel)


static func model(id: String) -> Mesh:
	if _cache.has(id):
		return _cache[id]
	var form := Form.new()
	match id:
		"Lumber": _lumber(form)
		"Stone": _stone(form)
		"Glass": _glass(form)
		"Metal": _metal(form)
		"bucket": _bucket(form)
		"soap": _soap(form)
		"sponge": _sponge(form)
		"pane": _pane(form)
		"tile": _tile(form)
		"rail": _rail(form)
		_:
			push_error("Missing workshop model " + id)
			return null
	var mesh := form.mesh()
	var box := mesh.get_aabb()
	var pivot := box.get_center()
	pivot.y = box.position.y
	var centered := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var data := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		for j in points.size():
			points[j] -= pivot
		data[Mesh.ARRAY_VERTEX] = points
		centered.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		centered.surface_set_material(i, mesh.surface_get_material(i))
	_cache[id] = centered
	return centered


static func _lumber(f: Form) -> void:
	f.finish(.76)
	var edge := PackedVector2Array([
		Vector2(-.14,-.037), Vector2(.115,-.037), Vector2(.069,-.026), Vector2(.14,-.012),
		Vector2(.087,-.008), Vector2(.107,.009), Vector2(.061,.013), Vector2(.131,.037),
		Vector2(-.14,.037)])
	for j in 2:
		var turn := Basis(Vector3.UP, .37 if j == 0 else -.24)
		var base := Vector3(0, .023 * j, .02 - .04 * j)
		var rim := PackedVector2Array()
		for p in edge:
			var v := base + turn * Vector3(p.x, 0, p.y)
			rim.append(Vector2(v.x, v.z))
		f.outline(rim, base.y, .023, WOOD if j == 0 else Color("b9834d"), .013)
		for i in 16:
			var start := f.rng.randf_range(-.132, -.02)
			var end := f.rng.randf_range(-.018, .064)
			var center := Vector3((start+end)*.5, .023, f.rng.randf_range(-.032,.032))
			f.box(base + turn * center, Vector3(end-start, .0007, f.rng.randf_range(.0005,.002)),
					WOOD.darkened(.28) if i % 3 else Color("ddaa76"), turn)
	f.finish(.53,.65)
	for x: float in [-.113, -.065]:
		var at := Vector3(x, .046, x * .24 - .02)
		var head := at + Vector3(.012,.029,.009)
		f.rod(at, head, .0028, RUST)
		f.rod(head, head + Vector3.UP * .003, .007, IRON, 6)


static func _stone(f: Form) -> void:
	f.finish(.76)
	var slab := PackedVector2Array([Vector2(-.132,-.053),Vector2(-.084,-.097),Vector2(.073,-.086),
		Vector2(.132,-.018),Vector2(.096,.093),Vector2(-.029,.083),Vector2(-.122,.036)])
	f.outline(slab, 0, .051, Color("89847b"), .08)
	f.outline(slab, .051, .015, Color("b6b1a1"), .03)
	for i in slab.size():
		slab[i] *= .88
	f.outline(slab, .066, .046, Color("d5c9af"), .11)
	for i in 9:
		var p := Vector3(f.rng.randf_range(-.071,.056), .1126, f.rng.randf_range(-.031,.031))
		f.box(p, Vector3(f.rng.randf_range(.008,.038),.0012,.0018),Color("a59981"),Basis(Vector3.UP, .45))
	for i in 3:
		var a := Vector3(-.088,.113,-.035) + Vector3(.024,0,.018) * i
		var b := a + Vector3(.024,0,.018)
		f.rod(a,b,.0016,Color("64584b"),5)


static func _glass(f: Form) -> void:
	f.finish(.15,.18)
	for i in 4:
		var turn := Basis(Vector3.UP, i * 1.55)
		var ring := PackedVector2Array()
		for p: Vector3 in [Vector3(.008,0,.013),Vector3(.072,0,.129),Vector3(.124,0,.069),Vector3(.097,0,.01)]:
			var v := turn * p
			ring.append(Vector2(v.x,v.z))
		var y := .004 * i
		f.outline(ring, y, .011, GLASS[i], .08)
		var a := turn * Vector3(.069,y+.012,.124)
		var b := turn * Vector3(.119,y+.012,.067)
		f.rod(a,b,.004,INK,6)
		f.rod(a*.8 + Vector3.UP*.009,b*.8 + Vector3.UP*.009,.002,GOLD,6)
		f.rod(a, turn * Vector3(.017,y+.012,.023),.0015,Color("a4dfed"),6)


static func _metal(f: Form) -> void:
	f.finish(.49,.74)
	f.box(Vector3(0,.009,.025),Vector3(.248,.018,.075),IRON)
	f.box(Vector3(-.069,.05,-.012),Vector3(.109,.10,.014),RUST)
	f.box(Vector3(-.069,.097,-.058),Vector3(.109,.013,.086),IRON)
	for x: float in [-.113, -.024]:
		f.box(Vector3(x,.097,-.058),Vector3(.006,.014,.086),RUST)
	for p in [Vector3(-.074,.104,-.061),Vector3(.084,.018,.025),Vector3(.015,.018,.025)]:
		f.rod(p, p + Vector3.UP*.005,.023,RUST,14)
		f.rod(p, p + Vector3.UP*.016,.015,Color("98a2a3"),6)
		f.rod(p, p + Vector3.UP*.019,.009,INK,12)
	f.rod(Vector3(-.125,.014,.061),Vector3(-.014,.014,.061),.014,Color("a37047"),12)
	for x: float in [-.107,-.068,-.031]:
		f.rod(Vector3(x,.014,.061),Vector3(x+.006,.014,.061),.0155,IRON,12)


static func _bucket(f: Form) -> void:
	var tin := Color("72878c")
	f.finish(.41,.66)
	# Roll the rim and flare the staves around the water. Open above the waterline.
	for i in 48:
		var a := Vector3(cos(i*TAU/48),0,sin(i*TAU/48))
		var b := Vector3(cos((i+1)*TAU/48),0,sin((i+1)*TAU/48))
		var c := tin.darkened(f.rng.randf_range(0,.105))
		var p := a*.121
		var q := b*.121
		var u := a*.167 + Vector3.UP*.279
		var v := b*.167 + Vector3.UP*.279
		f.triangle(p,u,v,c)
		f.triangle(p,v,q,c)
		f.triangle(u,p,q,IRON)
		f.triangle(u,q,v,IRON)
		f.rod(u,v,.0068,Color("bbc3bf"),6)
		if i%4 == 0:
			f.rod(p,u,.0023,IRON,5)
	for h: float in [.008,.047,.21]:
		var r := .122 + h * .166
		f.rod(Vector3.UP * h, Vector3.UP * (h+.009),r+.002,Color("aebbb9"),48)
	for s in [-1,1]:
		var p := Vector3(.16*s,.241,0)
		f.box(p,Vector3(.014,.066,.049),IRON)
		f.rod(p,p+Vector3.RIGHT*.024*s,.013,GOLD,12)
	var last := Vector3(.18,.241,0)
	for i in range(1,25):
		var t := i*PI/24
		var next := Vector3(.18*cos(t),.241+.162*sin(t),-.085*sin(t))
		f.rod(last,next,.014 if i in range(10,16) else .0045,WOOD if i in range(10,16) else IRON,8)
		last = next
	f.finish(.21)
	f.rod(Vector3.UP*.22,Vector3.UP*.234,.157,Color("76a8ae"),48)
	for i in 58:
		var p := Vector3.RIGHT.rotated(Vector3.UP,f.rng.randf()*TAU) * f.rng.randf_range(.067,.136)
		var r := f.rng.randf_range(.004,.02)
		f.oval(p + Vector3.UP*.234, Vector3(r,r*.53,r),Color("deefeb").darkened(f.rng.randf_range(0,.14)))


static func _soap(f: Form) -> void:
	f.finish(.36)
	f.rounded(Vector2(.134,.083),0,.024,.021,Color("c9ac78"))
	f.rounded(Vector2(.134,.083),.024,.015,.021,MILK,.109)
	f.rounded(Vector2(.118,.072),.039,.004,.02,Color("fff1c8"),.1)
	for i in 8:
		var arm := Vector3.RIGHT.rotated(Vector3.UP,i * PI / 4)
		f.rod(Vector3.UP*.043 + arm*.006,Vector3.UP*.043 + arm*.023,.0028,Color("ba9759"),6,.32)
	f.oval(Vector3.UP*.043,Vector3(.007,.001,.007),Color("caae76"))
	for i in 7:
		f.oval(Vector3(-.034+i*.005,.025,.041),Vector3(.001,.006,.0008),Color("96754d"))


static func _sponge(f: Form) -> void:
	f.finish(.76)
	f.rounded(Vector2(.176,.11),0,.012,.013,Color("365843"))
	f.rounded(Vector2(.176,.11),.012,.009,.013,Color("66816a"))
	f.rounded(Vector2(.175,.109),.021,.045,.014,Color("e4a437"),.016)
	f.rounded(Vector2(.172,.107),.066,.009,.014,Color("f6c25c"),.072)
	# Small recessed-looking pores and wet rims break up the broad faces.
	for i in 108:
		var x := f.rng.randf_range(-.074,.074)
		var z := f.rng.randf_range(-.042,.042)
		var r := f.rng.randf_range(.0009,.0039)
		var tint := Color("a26229").lerp(Color("f7d788"),f.rng.randf())
		if i<68:
			f.oval(Vector3(x,.075,z),Vector3(r,.00045,r*.8),tint,6)
		else:
			f.oval(Vector3(x,f.rng.randf_range(.026,.06),.054),Vector3(r,.67*r,.0008),tint,6)


static func _pane(f: Form) -> void:
	f.finish(.19,.22)
	var center := Vector3.UP * .005
	for i in 8:
		var a := Vector3.RIGHT.rotated(Vector3.UP,i * PI / 4)
		var b := Vector3.RIGHT.rotated(Vector3.UP,(i+1) * PI / 4)
		f.triangle(center,center+a*.128,center+b*.128,GLASS[2 if i%2 else 0])
		f.rod(center,center+a*.128,.0032,INK)
		f.rod(center+a*.128,center+b*.128,.006,INK)
		f.rod(center+a*.092,center+b*.092,.002,GOLD)
	f.rod(Vector3.ZERO,Vector3.UP*.014,.026,GOLD,8)


static func _tile(f: Form) -> void:
	f.finish(.76)
	f.rounded(Vector2(.25,.25),0,.021,.008,Color("938d7c"))
	f.rounded(Vector2(.25,.25),.021,.006,.008,Color("f2e6c9"),.039)
	for i in 4:
		var t := Basis(Vector3.UP,i * PI / 2)
		f.box(t * Vector3(0,.027,.105),Vector3(.216,.002,.007),INK,t)
	for i in 8:
		var a := Vector3.RIGHT.rotated(Vector3.UP,i * PI / 4)
		var b := a.rotated(Vector3.UP,PI / 8)
		var c := a.rotated(Vector3.UP,PI / 4)
		var y := Vector3.UP * .028
		f.triangle(y,y+a*.093,y+b*.045,INK)
		f.triangle(y,y+b*.045,y+c*.093,Color("b69a56"))


static func _rail(f: Form) -> void:
	f.finish(.45,.77)
	for s in [-1.0, 1.0]:
		f.rod(Vector3(-.14,.01,.07*s),Vector3(.14,.01,.07*s),.012,IRON)
		var tip := Vector3(0,.01,.07*s)
		for t in [-1.0,1.0]:
			f.rod(tip,Vector3(.079*t,.01,0),.006,GOLD,8)
			f.rod(Vector3(.12*t,.01,0),Vector3(.12*t,.01,.086*s),.009,IRON,8)
			f.oval(Vector3(.12*t,.01,.087*s),Vector3.ONE*.014,GOLD)
