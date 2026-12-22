extends RefCounted
## The figure, the winding sheet and the singer are generated once, on the
## first descent. Coordinates for the sheet run lengthwise along +Z.


static func _mesh(parent: Node3D, shape: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.position = at
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.vertex_color_use_as_albedo = true
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	if color.a < 1:
		finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		finish.roughness = .74
	part.material_override = finish
	parent.add_child(part)
	return part


# Each section gives height, half-width and half-depth. Staggered pleats
# catch light around a curved shoulder or at the loose edge of the veil.
static func _cloth(parent: Node3D, sections: Array, color: Color, veil := false) -> MeshInstance3D:
	const SIDES := 40
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sections.size():
		var ring: Vector3 = sections[i]
		for j in SIDES:
			var angle := j*TAU/SIDES
			var pleat := sin(11.*angle+.92*ring.x)
			var radius := 1.+.055*pleat
			var fade := smoothstep(-.05,.82,ring.x) if veil else 1.
			var shade := .81+.16*pleat
			builder.set_color(Color(shade,shade,shade,fade))
			builder.set_normal(Vector3(cos(angle),0,sin(angle)))
			builder.add_vertex(Vector3(ring.y*cos(angle)*radius,ring.x,ring.z*sin(angle)*radius))
			if i > 0:
				var a: int = i*SIDES+j
				var b: int = i*SIDES+(j+1)%SIDES
				for index in [a-SIDES,b,a,b-SIDES,b,a-SIDES]:
					builder.add_index(index)
	return _mesh(parent,builder.commit(),Vector3.ZERO,color)


static func _oval(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 16
	sphere.rings = 8
	var part := _mesh(parent,sphere,at,color)
	part.scale = size
	return part


static func line(parent: Node3D, a: Vector3, b: Vector3, width: float, color: Color) -> MeshInstance3D:
	var rod := CylinderMesh.new()
	rod.radial_segments = 8
	rod.rings = 0
	rod.height = 1.
	rod.top_radius = width*.5
	rod.bottom_radius = width*.5
	var part := _mesh(parent,rod,(a+b)*.5,color)
	part.quaternion = Quaternion(Vector3.UP,a.direction_to(b))
	part.scale.y = a.distance_to(b)
	return part


static func apparition() -> Node3D:
	var woman := Node3D.new()
	woman.name = "El Naddaha"
	var silk := Color("8aded658")
	var hair := Color("0c253caa")
	var skin := Color("c6e4dda1")
	var gold := Color("f7ce77da")
	_cloth(woman,[Vector3(-.06,.62,.38),Vector3(.25,.47,.31),Vector3(.81,.27,.19),
		Vector3(1.11,.225,.166),Vector3(1.28,.178,.13),Vector3(1.55,.252,.177),
		Vector3(1.67,.26,.122),Vector3(1.74,.094,.094)],silk,true)
	# The head is pitched forward. Copper ornaments frame the hollow eyes.
	_oval(woman,Vector3(0,1.886,-.047),Vector3(.405,.491,.433),hair)
	_oval(woman,Vector3(0,1.867,.062),Vector3(.285,.386,.301),skin)
	_oval(woman,Vector3(0,1.783,.198),Vector3(.045,.071,.017),hair)
	_cloth(woman,[Vector3(1.592,.202,.187),Vector3(1.611,.191,.18),
		Vector3(1.718,.101,.096)],Color("dab56567"))
	for side: int in [-1,1]:
		_oval(woman,Vector3(.062*side,1.899,.2),Vector3(.077,.032,.022),hair)
		_oval(woman,Vector3(.162*side,1.767,.101),Vector3(.037,.113,.033),gold)
		var strand := _oval(woman,Vector3(.18*side,1.573,.014),Vector3(.127,.888,.28),hair)
		strand.rotation.z = side*.143
		var shoulder := Vector3(.223*side,1.616,0)
		var elbow := Vector3(.417*side,1.335,.192)
		var wrist := Vector3(.49*side,1.472,.529)
		line(woman,shoulder,elbow,.132,silk)
		line(woman,elbow,wrist,.087,skin)
		var sleeve := _cloth(woman,[Vector3(.19,.134,.091),Vector3(1.11,.116,.072),
			Vector3(1.39,.093,.105)],silk,true)
		sleeve.position = Vector3(.404*side,0,.192)
		var hand := _oval(woman,wrist+Vector3(0,.013,.068),Vector3(.09,.054,.171),skin)
		hand.rotation.x = -.4
		line(woman,wrist.lerp(elbow,.16),wrist.lerp(elbow,.24),.102,gold)
	return woman


static func shroud() -> Node3D:
	var bag := Node3D.new()
	bag.name = "Bound canvas"
	var sheet := _cloth(bag,[Vector3(-.97,.001,.001),Vector3(-.93,.132,.13),
		Vector3(-.76,.18,.154),Vector3(-.632,.174,.142),Vector3(-.55,.286,.177),
		Vector3(-.24,.278,.202),Vector3(.085,.255,.17),Vector3(.47,.2,.144),
		Vector3(.78,.15,.144),Vector3(.89,.183,.169),Vector3(.944,.001,.001)],Color("514b41"))
	sheet.rotation.x = PI*.5
	for band: Vector3 in [Vector3(-.42,.313,.216),Vector3(.052,.278,.194),Vector3(.585,.203,.166)]:
		var wrap := _cloth(bag,[band-Vector3.UP*.031,band+Vector3.UP*.031],Color("2c1b15"))
		wrap.rotation.x = PI*.5
		_oval(bag,Vector3(0,band.z,band.x),Vector3(.096,.048,.096),Color("c4924f"))
	line(bag,Vector3(0,.195,-.535),Vector3(0,.17,.869),.014,Color("b79864"))
	return bag


# A breath, a rising third, a suspended note, then a fall back to the
# tonic. Shape the vowel with harmonics and two reflections off the walls.
static func song() -> AudioStreamWAV:
	const RATE := 12000
	const NOTES := [247.,293.66,329.63,311.13,246.94,220.,246.94]
	const FRAMES := RATE*6
	var bytes := PackedByteArray()
	bytes.resize(FRAMES*2)
	var phase := 0.
	for i in FRAMES:
		var t := float(i)/RATE
		var u := minf(6.,t*1.35)
		var note := floori(u)
		var pitch := lerpf(NOTES[maxi(0,note-1)],NOTES[note],smoothstep(0.,.24,u-note))
		phase += TAU*pitch*(1.+.008*sin(t*33.3))/RATE
		var breath := smoothstep(0.,.39,t)*(1.-smoothstep(4.6,5.34,t))
		var wave := .36*sin(phase)+.24*sin(2.*phase)+.11*sin(3.*phase)+.052*sin(4.*phase)
		wave += .039*sin(9.*phase)+.024*sin(10.*phase)
		var value := wave*breath*23000.
		if i >= 2351:
			value += .32*bytes.decode_s16((i-2351)*2)
		if i >= 4127:
			value += .17*bytes.decode_s16((i-4127)*2)
		bytes.encode_s16(i*2,clampi(roundi(value),-32767,32767))
	var song_loop := AudioStreamWAV.new()
	song_loop.format = AudioStreamWAV.FORMAT_16_BITS
	song_loop.mix_rate = RATE
	song_loop.data = bytes
	song_loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	song_loop.loop_end = FRAMES
	return song_loop
