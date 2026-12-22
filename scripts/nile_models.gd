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


# Close work for the instant beneath the water. The travelling figure
# stays translucent above the cistern. Here the sockets and throat are
# recessed into a solid head, lit by the same cold glow at every hour.
const DROWNED := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float cry = 0.0;
varying vec3 face;
void vertex() {
	face = VERTEX * 1000.0;
	VERTEX.y += 0.063 * (1.0 - cry) * smoothstep(44.0,154.0,-face.y);
}
void fragment() {
	vec2 p = face.xy;
	float x = abs(p.x);
	vec3 black = vec3(0.002,0.005,0.012);
	vec3 ice = vec3(0.34,0.84,0.81);
	float ripple = sin(p.y * 0.32 + 3.0*sin(0.05*p.x));
	float rim = smoothstep(21.0,110.0,face.z);
	float grain = sin(p.x*3.6 + ripple) * sin(p.y*2.4 + sin(p.x));
	vec3 skin = mix(black,vec3(0.24,0.49,0.49),rim*rim);
	skin *= 0.83 + 0.07*ripple + 0.05*grain + 0.18*sin(p.x*0.061);
	// Rivulets of dark water below the sockets and a pair of bright
	// irises suspended inside them. Keep the eyes open as the jaw drops.
	vec2 e = vec2(x-38.0,p.y-12.0-0.1*(x-38.0));
	float tear = abs(sin(x*0.37 + 0.33*sin(p.y*0.18)));
	skin *= 1.0 - (1.0-smoothstep(0.1,0.66,tear)) * 0.83 *
		(1.0-smoothstep(2.0,21.0,abs(e.x))) * smoothstep(-84.0,-10.0,p.y);
	float socket = length(e/vec2(26.0,18.0));
	skin = mix(black,skin,smoothstep(0.72,1.4,socket));
	float iris = length(e);
	skin += ice * (1.0-smoothstep(4.2,6.3,iris)) * 1.9;
	skin *= 0.03+0.97*smoothstep(2.0,2.7,iris);
	skin += vec3(0.94,1.0,1.0)*(1.0-smoothstep(0.45,1.35,length(e-vec2(2.1,2.6))));
	float nose = length(vec2((x-8.0)/5.4,(p.y+34.0)/2.6));
	skin = mix(black,skin,smoothstep(0.44,1.25,nose));
	vec2 lips = vec2(p.x/31.0,(p.y+95.0)/50.0);
	float mouth = length(lips);
	skin = mix(vec3(0.035,0.023,0.044),skin,smoothstep(0.92,1.24,mouth));
	skin = mix(black,skin,smoothstep(0.91,0.99,mouth));
	float tip = 0.73 + 0.19*pow(abs(sin(p.x*0.42)),2.0);
	float teeth = smoothstep(tip,tip+0.05,abs(lips.y)) * (1.0-smoothstep(0.92,0.98,mouth));
	skin += vec3(0.35,0.48,0.37)*teeth;
	skin *= 1.0-smoothstep(68.0,100.0,p.y+0.005*x*x);
	ALBEDO = skin;
}
"""


static func drowned() -> MeshInstance3D:
	const SIDES := 80
	const ROWS := 92
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ROWS+1:
		var y := lerpf(-.166,.145,float(i)/ROWS)
		var radius := sqrt(maxf(0.,1.-pow((y+.0105)/.1555,2.)))
		var jaw := smoothstep(.041,.165,-y)
		for j in SIDES+1:
			var a := TAU*j/SIDES
			var x := sin(a)*radius*(.094-.026*jaw)
			var z := cos(a)*radius*.108+.044*jaw
			var eye := Vector2((absf(x)-.038)/.038,(y-.012)/.029)
			var throat := Vector2(x/.031,(y+.095)/.050)
			var ridge := Vector2(x/.018,(y+.022)/.043)
			if cos(a) > 0.:
				z -= .021*(1.-smoothstep(.18,1.13,eye.length()))
				z -= .050*(1.-smoothstep(.46,.99,throat.length()))
				z += .027*(1.-smoothstep(.13,1.,ridge.length()))
			st.add_vertex(Vector3(x,y,z))
			if i and j:
				var b := i*(SIDES+1)+j
				for k in [b-SIDES-2,b-1,b,b-SIDES-2,b,b-SIDES-1]:
					st.add_index(k)
	var head := MeshInstance3D.new()
	head.name = "The singer beneath the water"
	head.mesh = st.commit()
	var shader := Shader.new()
	shader.code = DROWNED
	var skin := ShaderMaterial.new()
	skin.shader = shader
	head.material_override = skin
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Wet strands float outward. Each ribbon curls separately around the
	# face, clearing the eyes and the copper drops on both ears.
	st.clear()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first := 0
	for side: int in [-1,1]:
		for strand in 33:
			var phase := strand*2.396
			var start := Vector3(side*(.034+.031*sin(phase)),.125,.065)
			var ear := Vector3(side*(.093+.015*cos(phase)),.008,.051+.019*sin(phase))
			var end := Vector3(side*(.192+.147*sin(phase)),.238*cos(phase)-.165,.095+.085*sin(phase*2.))
			for j in 25:
				var t := j/24.
				var center := start.lerp(ear,t*2.) if t <= .5 else ear.lerp(end,2.*t-1.)
				center.x += .009*sin(phase+8.*t)
				center.z += .019*cos(12.*t+phase)
				var width := (.003+.006*(strand%3))*(1.-t*t)
				for edge in [-1,1]:
					st.set_color(Color("102031") if edge == 1 else Color("315963"))
					st.add_vertex(center+Vector3.RIGHT*edge*width)
				if j:
					for k in [first-2,first-1,first,first-1,first,first+1]:
						st.add_index(k)
				first += 2
	var locks := _mesh(head,st.commit(),Vector3.ZERO,Color.WHITE)
	locks.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	locks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side: int in [-1,1]:
		var drop := _oval(head,Vector3(side*.096,-.053,.09),Vector3(.014,.051,.014),Color("cf9650"))
		drop.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return head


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
