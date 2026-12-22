extends RefCounted
## The old south doors and gallery doors share a workshop. Both faces have
## recessed planks, pointed panels, forged straps and gilt ring pulls.
enum { WALNUT, OAK, IRON, BRASS }
var _finishes: Array[StandardMaterial3D] = []
var _parts := {}
var _cube := BoxMesh.new()
var _stud := CylinderMesh.new()


func _init() -> void:
	_stud.radial_segments = 10
	_stud.rings = 0
	_stud.top_radius = .5
	_stud.bottom_radius = .5
	_stud.height = 1.0
	for i in 4:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://assets/temple_%s.jpg" % ["walnut","oak","iron","brass"][i])
		mat.albedo_color = Color(["ac907a","bd8c66","9d9697","ffe7bf"][i])
		mat.metallic = [.0,.0,.55,.65][i]
		mat.roughness = [.78,.67,.52,.38][i]
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(1.4,.72,1.4)
		if i <= OAK:
			mat.normal_enabled = true
			mat.normal_texture = load("res://assets/temple_wood_n.png")
			mat.normal_scale = .51
		_finishes.append(mat)


func _append(index: int, mesh: PrimitiveMesh, at: Vector3, basis: Basis) -> void:
	if not _parts.has(index):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(_finishes[index])
		_parts[index] = tool
	_parts[index].append_from(mesh, 0, Transform3D(basis, at))


func _finish() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for tool: SurfaceTool in _parts.values():
		tool.commit(mesh)
	_parts.clear()
	return mesh


func _box(mat: int, x: float, y: float, z: float, w: float, h: float, d: float, angle := 0.0) -> void:
	_append(mat, _cube, Vector3(x,y,z), Basis(Vector3.BACK,angle) * Basis.from_scale(Vector3(w,h,d)))


func _bar(mat: int, a: Vector2, b: Vector2, z: float, width: float) -> void:
	var p := (a+b)*.5
	_box(mat, p.x,p.y,z,a.distance_to(b)+.003,width,.014,(b-a).angle())


func _boss(mat: int, x: float, y: float, z: float, r: float, d: float) -> void:
	_append(mat, _stud, Vector3(x,y,z), Basis(Vector3.RIGHT, PI*.5) * Basis.from_scale(Vector3(2*r,d,2*r)))


func _ring(mat: int, x: float, y: float, z: float, r: float, gauge: float) -> void:
	var ring := TorusMesh.new()
	ring.rings = 24
	ring.ring_segments = 6
	ring.inner_radius = r - gauge
	ring.outer_radius = r + gauge
	_append(mat, ring, Vector3(x,y,z), Basis(Vector3.RIGHT, PI*.5))


func _lancet(x: float, side: float, span: float) -> void:
	for edge in [-1,1]:
		var last := Vector2(x + span*edge, 2.33)
		_box(OAK, last.x,1.949,side*.055,.036,.762,.032)
		for j in range(1,10):
			var t := float(j)/9
			var p := Vector2(x+edge*span*(1-t*t),2.33+.43*t)
			_bar(OAK,last,p,side*.062,.046)
			last = p
	_box(OAK,x,1.56,side*.056,2*span+.038,.052,.034)
	_box(WALNUT,x,2.085,side*.055,.082,.902,.031)
	_box(WALNUT,x,2.235,side*.052,.37,.094,.03)
	_box(BRASS,x,2.235,side*.072,.063,.063,.019,PI*.25)


func leaf(width: float) -> ArrayMesh:
	var half := width*.5
	_box(WALNUT,0,1.63,0,width-.003,3.216,.068)
	var boards := roundi(width/.143)
	var pitch := (width-.028)/boards
	for s in [-1.0, 1.0]:
		for j in boards:
			_box(OAK if j%3 else WALNUT, (j-(boards-1)*.5)*pitch,1.625,s*.035,pitch-.004,3.184,.014)
		for edge in [-1, 1]:
			_box(WALNUT,edge*(half-.068),1.628,s*.049,.126,3.187,.035)
			_box(BRASS,edge*(half-.108),1.631,s*.068,.009,3.163,.007)
		var panels := 2 if width > 1.5 else 1
		var span := (width-.32)/panels
		for j in panels:
			var x := (j-(panels-1)*.5)*span
			_lancet(x,s,span*.416)
			_box(WALNUT,x,.794,s*.052,.288,.288,.029,PI*.25)
			_box(BRASS,x,.794,s*.069,.219,.219,.01,PI*.25)
			_box(IRON,x,.794,s*.076,.19,.19,.013,PI*.25)
			_boss(BRASS,x,.794,s*.089,.062,.035)
		# The iron cross rails run all the way to the rebated edges.
		for y in [.325,1.149,2.952]:
			_box(IRON,0,y,s*.064,width-.017,.115,.022)
			for j in boards:
				_boss(BRASS,(j-(boards-1)*.5)*pitch,y,s*.078,.017,.019)
			for edge in [-1,1]:
				_box(IRON,edge*(half-.076),y,s*.073,.136,.136,.021,PI*.25)
				_boss(BRASS,edge*(half-.076),y,s*.085,.034,.021)
		_box(IRON,0,.131,s*.061,width-.022,.148,.027)
		_box(BRASS,0,.066,s*.075,width-.034,.015,.01)
		# Both pulls remain visible when their panels disappear into the jambs.
		var handle := half-.12
		_box(IRON,handle,1.39,s*.073,.161,.161,.026,PI*.25)
		_boss(BRASS,handle,1.39,s*.089,.076,.024)
		_boss(IRON,handle,1.39,s*.108,.048,.024)
		_box(BRASS,handle,1.39,s*.134,.044,.056,.071)
		_ring(BRASS,handle,1.31,s*.148,.079,.014)
	return _finish()


func _fan() -> void:
	# Match the two intersecting arcs of Blender/source/facade.py. The
	# backing is one solid fan of narrow planks under the moulded arris.
	const RADIUS := (2.05*2.05 + 2.46*2.46) / 4.10
	const SHIFT := RADIUS - 2.05
	const PITCH := 2.05/28.0
	for side in [-1.0, 1.0]:
		for j in 28:
			var u := j*PITCH
			var rise := sqrt(RADIUS*RADIUS - (u+SHIFT)*(u+SHIFT))
			_box(WALNUT,side*(u+PITCH*.5),3.34+rise*.5,0,PITCH,rise,.152)
		for s in [-1.0, 1.0]:
			var last := Vector2(side*2.05,3.34)
			for i in range(1,19):
				var angle := acos(SHIFT/RADIUS)*i/18.0
				var next := Vector2(side*(cos(angle)*RADIUS-SHIFT),3.34+RADIUS*sin(angle))
				_bar(OAK,last,next,s*(.079+.003*(i%2)),.174)
				_bar(BRASS,last,next,s*.094,.019)
				last = next
			for i in range(1,8):
				var angle := i*PI/16.0
				var spoke := Vector2(side*cos(angle),sin(angle))
				var start := Vector2(0,3.422)
				var distance := 1.77 + .375*spoke.y
				_bar(BRASS,start+spoke*.25,start+spoke*distance,s*.09,.023)
				var end := start + spoke*distance*.86
				_box(IRON,end.x,end.y,s*.103,.147,.147,.018,angle+PI*.25)
				_boss(BRASS,end.x,end.y,s*.116,.038,.022)
	for s in [-1.0,1.0]:
		_boss(IRON,0,4.313,s*.115,.64,.066)
		_ring(BRASS,0,4.313,s*.15,.569,.034)
		_ring(BRASS,0,4.313,s*.15,.513,.011)
		_box(BRASS,0,4.313,s*.161,.084,.831,.021)
		_box(BRASS,0,4.402,s*.157,.52,.084,.024)
		_box(BRASS,0,4.402,s*.173,.143,.143,.021,PI*.25)


func jamb_width(south: bool, side: float) -> float:
	return .094 if south else (.323 if side < 0 else .082)


func casing(width: float, south: bool) -> ArrayMesh:
	if south:
		_fan()
	for sign_x in [-1.0,1.0]:
		var span := jamb_width(south, sign_x)
		var x: float = sign_x*(width+span*.5)
		_box(WALNUT,x,1.624,0,span,3.234,.305)
		for sign_z in [-1,1]:
			_box(OAK,sign_x*(width+.023),1.63,sign_z*.166,.075,3.239,.052)
			_box(BRASS,sign_x*(width+.041),1.61,sign_z*.194,.019,3.179,.016)
	_box(WALNUT,0,3.298,0,width*2+.05,.112,.35)
	for s in [-1,1]:
		_box(OAK,0,3.32,s*.186,width*2+.15,.086,.045)
		_box(BRASS,0,3.317,s*.21,width*2+.11,.012,.012)
	return _finish()
