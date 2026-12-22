extends Node3D
## Camera-mounted field equipment. Geometry is rebuilt only when the player
## changes a tool's rank. The broom, bag and cargo each use one draw call.

const SHAFT := Vector3(.39, .076, 1.0)
const SOCKET := Vector3(0, .014, .017)
const GRIP_DISTANCE := .96
const TEXTURES := ["oak", "upholstery", "brass"]
const TOOL_SHADER := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D oak : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D upholstery : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 bend = vec2(0.);
uniform bool held = true;
uniform vec3 has_map;
void vertex() {
	if (UV2.x > 3.5 && UV2.x < 4.5) {
		float tip = smoothstep(.058, .218, -VERTEX.y);
		VERTEX.xz += bend * tip * tip;
		VERTEX.y += 3.2 * dot(bend,bend) * tip;
	}
	// Keep the view model on the camera side of the nearest wall. Preserve
	// internal depth ordering and let the room's actual lamps light the mesh.
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (held) { POSITION.z = mix(POSITION.z, POSITION.w, .92); }
}
void fragment() {
	vec3 base = COLOR.rgb;
	float grade = UV2.x;
	if (grade > 2.5 && grade < 3.5) {
		base *= mix(vec3(1.), clamp(texture(brass,UV).rgb / vec3(.38,.19,.057),vec3(.42),vec3(1.7)),has_map.z);
	} else if (grade > 1.5 && grade < 2.5) {
		base *= mix(vec3(1.),clamp(texture(upholstery,UV).rgb / vec3(.55,.46,.31),vec3(.44),vec3(1.65)),has_map.y);
	} else if (grade > .5 && grade < 1.5) {
		base *= mix(vec3(1.),clamp(texture(oak,UV).rgb / vec3(.24,.117,.041),vec3(.35),vec3(2.0)),has_map.x);
	}
	ALBEDO = base;
	ROUGHNESS = UV2.y;
	METALLIC = (grade > 2.5 && grade < 3.5) ? .71 : .015;
	// A soft fill makes the dark side legible against an unlit wall.
	float fill = .12 + .23 * max(dot(NORMAL,normalize(vec3(-.6,.68,.5))),0.);
	EMISSION = base * fill;
	if (grade > 4.5) {
		EMISSION = base * 5.8;
	}
}
"""

const GLASS_SHADER := """
shader_type spatial;
render_mode cull_back, shadows_disabled, fog_disabled;
uniform float ember = 0.0;
void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = mix(POSITION.z, POSITION.w, .92);
}
void fragment() {
	float glint = pow(1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
	float soot = smoothstep(.62,1.0,UV.y);
	float edge = pow(abs(2.0*UV.x-1.0),8.0);
	float haze = 1.0 - smoothstep(.08,.68,length((UV-vec2(.5,.39))*vec2(.7,1.1)));
	ALBEDO = mix(vec3(.22,.085,.022),vec3(.052,.025,.012),soot);
	ROUGHNESS = .17 + .25*soot;
	EMISSION = vec3(.035,.014,.007) + vec3(1.0,.34,.054)*ember*(.22+.78*haze)
			+ vec3(.28,.22,.15)*glint;
	ALPHA = .30 + .19*edge + .22*soot + .18*glint;
}
"""

const PACK_LAYER := 1 << 18
const Arms := preload("res://scripts/field_arms.gd")
var arms: Arms
var _tool := MeshInstance3D.new()
var _bag := MeshInstance3D.new()
var _cargo := MeshInstance3D.new()
var _bell := MeshInstance3D.new()
var _clapper := MeshInstance3D.new()
var _ring_time := 1.4
var _bell_selected := false
var _lantern := MeshInstance3D.new()
var _glass := MeshInstance3D.new()
var _flame := MeshInstance3D.new()
var _panes := ShaderMaterial.new()
var _material := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()
var _surface: SurfaceTool
var _broom_rank := -1
var _bag_rank := -1
var _load := 0.0
var _shown_load := 0.0
var _cycle := 1.0
var _pushing := false
var _seconds := .5
var _pace := 0.0
var _weight := 0.0
var _time := 0.0


func _ready() -> void:
	var shader := Shader.new()
	shader.code = TOOL_SHADER
	_material.shader = shader
	var available := Vector3.ZERO
	for i in range(TEXTURES.size()):
		var file := "res://assets/gear/%s.jpg" % TEXTURES[i]
		if ResourceLoader.exists(file):
			_material.set_shader_parameter(TEXTURES[i], load(file))
			available[i] = 1.0
	_material.set_shader_parameter("has_map", available)
	_tool.name = "Broom"
	_bag.name = "CanvasBag"
	_cargo.name = "Salvage"
	_bell.name = "SurveyBell"
	_clapper.name = "Clapper"
	_lantern.name = "Lantern"
	_glass.name = "AmberGlass"
	_flame.name = "Flame"
	for part in [_tool, _bag, _cargo, _bell, _clapper, _lantern, _glass, _flame]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.ignore_occlusion_culling = true
		part.material_override = _material
		part.visible = false
	add_child(_tool)
	add_child(_bag)
	_bag.add_child(_cargo)
	add_child(_bell)
	_bell.add_child(_clapper)
	_clapper.position = Vector3.DOWN * .054
	_clapper.visible = true
	add_child(_lantern)
	_lantern.add_child(_glass)
	_lantern.add_child(_flame)
	_glass.material_override = _panes
	_glass.visible = true


func bind(game) -> void:
	arms = Arms.new()
	add_child(arms)
	arms.bind(game,self)
	# The satchel hangs on the rear of the plate carrier. Use a separate
	# layer so it cannot swing through the eyes when looking straight down.
	_bag.reparent(game.player,false)
	_bag.layers = PACK_LAYER
	_cargo.layers = PACK_LAYER
	game.eyes.cull_mask &= ~PACK_LAYER
	var pack := _material.duplicate() as ShaderMaterial
	pack.set_shader_parameter("held",false)
	_bag.material_override = pack
	_cargo.material_override = pack


func action(kind: String) -> void:
	if arms:
		arms.action(kind)


func set_accessories(lantern_owned: bool, lit: bool, bell_selected: bool) -> void:
	# Both fuels use the same handle. A dark lamp stays in the pack, so
	# sleep, exhausted oil and a resumed save all use the empty-hand pose.
	var drawn := lantern_owned and lit
	if drawn and not _lantern.mesh:
		_oil_lantern()
	if drawn and not _lantern.visible:
		action("light")
	_lantern.visible = drawn
	_flame.visible = drawn
	if not drawn:
		_panes.set_shader_parameter("ember", 0.0)
	if bell_selected and not _bell.mesh:
		_survey_bell()
	if _bell_selected != bell_selected:
		_bell_selected = bell_selected
		silence()
	stride(0, 0)


func ring() -> void:
	if not _bell.mesh:
		_survey_bell()
	_ring_time = 0.0
	_bell.visible = true
	stride(0, 0)


func stow_bell() -> void:
	_bell_selected = false
	silence()


func silence() -> void:
	_ring_time = 1.4
	_bell.visible = _bell_selected
	_clapper.rotation.x = 0.0
	stride(0, 0)


func equip(broom_level: int, bag_level: int, equipped: bool) -> void:
	if _broom_rank != broom_level:
		_broom_rank = broom_level
		if broom_level > 0:
			_start_mesh(179 + broom_level)
			_broom(clampi(broom_level, 1, 9))
			_tool.mesh = _surface.commit()
	if _bag_rank != bag_level:
		_bag_rank = bag_level
		if bag_level > 0:
			_start_mesh(1861)
			_satchel(clampi(bag_level, 1, 9))
			_bag.mesh = _surface.commit()
			if not _cargo.mesh:
				_start_mesh(197)
				_contents()
				_cargo.mesh = _surface.commit()
	_tool.visible = equipped and broom_level > 0
	_bag.visible = bag_level > 0
	if not _tool.visible:
		_cycle = 1.0
	stride(0, 0)


func swing(seconds: float, pushing: bool = false) -> void:
	if _tool.visible:
		_pushing = pushing
		_seconds = maxf(.14, seconds)
		_cycle = 0


func fill_ratio(value: float) -> void:
	_load = clampf(value, 0.0, 1.0)


func stride(speed: float, delta: float) -> void:
	_time += delta
	_weight = move_toward(_weight, clampf(speed / 4.8, 0, 1), delta * 4)
	_pace += speed * delta * 2.15
	var sway := sin(_pace) * _weight
	var bob := (cos(_pace * 2) * _weight + .28 * sin(_time * 1.68))
	var view := get_viewport().get_visible_rect().size
	var aspect := clampf(view.x / maxf(view.y, 1), 1.12, 2.36)
	var field := 1.0
	if get_parent() is Camera3D:
		field = tan(deg_to_rad((get_parent() as Camera3D).fov) * .5) / .7673
	var width := aspect * field / 1.77778
	if _lantern.visible:
		var pendulum := sin(_pace - .62) * _weight + .24 * sin(_time * 1.64)
		_lantern.scale = Vector3.ONE * .85 * minf(field, width)
		_lantern.position = Vector3(-.309*width + .009*pendulum, -.226*field + .007*bob, -.56)
		_lantern.rotation = Vector3(-.12 + .023*bob, .47 + .054*sway, .063*pendulum)
		if _flame.visible:
			var shimmer := .087*sin(17.3*_time) + .056*sin(23.7*_time) + .042*sin(8.4*_time)
			_flame.scale = Vector3(1.0 - .4*shimmer, 1.0 + shimmer, 1.0)
			_flame.rotation.z = -.13*pendulum + .052*sin(_time*12.7)
			_panes.set_shader_parameter("ember", 1.0 + shimmer)
	if _bell.visible:
		_ring_time = minf(1.4, _ring_time + delta)
		var t := _ring_time
		var lift := smoothstep(0.0, .21, t) - smoothstep(.88, 1.4, t)
		var stroke := maxf(t - .135, 0.0)
		var wave := sin(stroke * 17.0) * exp(-stroke * 3.9)
		_bell.position = Vector3((.357 - .051*lift)*width + .009*sway,
				(-.174 + .102*lift)*field + .007*bob, -.5 + .018*wave)
		_bell.scale = Vector3.ONE * (.88 + .12*lift) * minf(field, width)
		_bell.rotation = Vector3(-.29 - .52*wave, -.52, .13 - .34*wave + .038*sway)
		# The iron tongue lags behind the wrist, then settles inside the rim.
		_clapper.rotation.x = .63 * sin(stroke * 21.0) * exp(-stroke * 3.3)
		if t >= 1.4:
			_bell.visible = _bell_selected
			_clapper.rotation.x = 0.0
	_shown_load = move_toward(_shown_load, _load, delta * 3.1)
	if _bag.visible:
		_bag.position = Vector3(-.012*sway,1.432+.007*bob,.281)
		_bag.rotation = Vector3(.046,0,.028*sway)
		_bag.scale = Vector3.ONE*(1.+.012*_bag_rank+.032*_shown_load)
		_cargo.position.y = lerpf(-.141, .006, pow(_shown_load, .57))
		_cargo.visible = _shown_load > .0005
	if _tool.visible:
		_swing_pose(delta,width,field,sway,bob)
	if arms:
		arms.animate(delta,width,field,sway,bob)


func broom_grip() -> Vector3:
	return SOCKET + SHAFT.normalized()*GRIP_DISTANCE


func _swing_pose(delta: float, width: float, field: float, sway: float, bob: float) -> void:
	_cycle = minf(1.0, _cycle + delta / _seconds)
	var t := _cycle
	var grip := Vector3(.331+.009*sway,-.214+.007*bob,-.489)
	var slope := Vector2(.051+.013*sway,.017-.009*bob)
	var roll := -.034+.022*sway
	var bend: Vector2
	if _pushing:
		# Brace the wrist, drive forward, then lift the straw free for the return.
		var brace := smoothstep(0.,.11,t)-smoothstep(.11,.28,t)
		var thrust := smoothstep(.07,.48,t)-smoothstep(.51,1.,t)
		var lift := smoothstep(.46,.69,t)-smoothstep(.69,1.,t)
		grip += Vector3(.013,-.011,.029)*brace + Vector3(-.119,.054,-.226)*thrust
		grip.y += .034*lift
		slope += Vector2(.214,-.216)*thrust + Vector2(-.067,-.052)*lift
		roll += .158*thrust-.071*brace-.132*lift
		var load := smoothstep(.06,.27,t)-smoothstep(.41,.59,t)
		bend = Vector2(.023,.071)*(load-.24*lift)
	else:
		# Reach outside the pile and rake it in, curling the wrist as the
		# head passes the reticle. The tips spring back after the heel lifts.
		var reach := smoothstep(0.,.28,t)-smoothstep(.28,.64,t)
		var rake := smoothstep(.26,.64,t)-smoothstep(.64,1.,t)
		var lift := smoothstep(.55,.76,t)-smoothstep(.76,1.,t)
		grip += Vector3(.018,.037,-.174)*reach + Vector3(-.112,-.025,.053)*rake
		grip.y += .052*lift
		slope += Vector2(.113,-.195)*reach + Vector2(.434,-.155)*rake
		slope.y -= .064*lift
		roll += .18*reach-.135*rake+.084*lift
		var load := smoothstep(.28,.44,t)-smoothstep(.56,.69,t)
		bend = Vector2(.064,-.044)*(load-.28*lift)
	_material.set_shader_parameter("bend",bend)
	# Rotate the full-length shaft about the leather wrap. Scale the grip
	# and the glove together when the camera's aspect or field changes.
	var size := minf(width,field)
	var axis := Vector3(slope.x*width,slope.y*field,size).normalized()
	var basis := Basis(axis,roll)*Basis(Quaternion(SHAFT.normalized(),axis))
	_tool.basis = basis.scaled(Vector3.ONE*size)
	_tool.position = grip*Vector3(width,field,1.)-_tool.basis*broom_grip()


func _start_mesh(seed_value: int) -> void:
	_rng.seed = seed_value
	_surface = SurfaceTool.new()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish(tint: Color, kind: int) -> void:
	_surface.set_color(tint.srgb_to_linear())
	_surface.set_uv2(Vector2(float(kind), [.81, .49, .92, .34, .87, 1.0][kind]))


func _point(p: Vector3, n: Vector3, uv: Vector2) -> void:
	_surface.set_normal(n)
	_surface.set_uv(uv)
	_surface.add_vertex(p)


# Quadrilaterals and tapered tubes use clockwise winding in Godot. The ordered
# vertices passed in here follow the conventional outward right-hand normal.
func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var n := (b-a).cross(c-a).normalized()
	var u := (b-a).normalized()
	var v := n.cross(u)
	var x := Vector2((b-a).length(), 0)
	var y := Vector2((d-a).dot(u), (d-a).dot(v))
	var uv := Vector2(a.x + a.z, a.y) * 3.3
	x *= 3.3
	y *= 3.3
	_point(a,n,uv)
	_point(c,n,uv+x+y)
	_point(b,n,uv+x)
	_point(a,n,uv)
	_point(d,n,uv+y)
	_point(c,n,uv+x+y)


func _tube(a: Vector3, b: Vector3, r: float, end_r: float, sides: int = 10, caps: bool = true) -> void:
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y) < .91 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	var last := u
	var h := a.distance_to(b)
	var v0 := a.dot(axis) * 2.6
	for i in range(1, sides + 1):
		var theta := TAU * i / sides
		var next := u*cos(theta) + v*sin(theta)
		var a0 := a + r*last
		var a1 := a + r*next
		var b0 := b + end_r*last
		var b1 := b + end_r*next
		var x0 := float(i-1) / sides
		var x1 := float(i) / sides
		_point(a0,last,Vector2(x0,v0))
		_point(b1,next,Vector2(x1,v0+h*2.6))
		_point(a1,next,Vector2(x1,v0))
		_point(a0,last,Vector2(x0,v0))
		_point(b0,last,Vector2(x0,v0+h*2.6))
		_point(b1,next,Vector2(x1,v0+h*2.6))
		if caps:
			_point(a,-axis,Vector2.ZERO)
			_point(a0,-axis,Vector2(x0,1))
			_point(a1,-axis,Vector2(x1,1))
			_point(b,axis,Vector2.ZERO)
			_point(b1,axis,Vector2(x1,1))
			_point(b0,axis,Vector2(x0,1))
		last = next


func _block(at: Vector3, size: Vector3, bevel: float) -> void:
	var w := size.x*.5
	var h := size.y*.5
	var d := size.z*.5
	var b := minf(bevel, minf(h, minf(w,d))*.875)
	var prev: Array[Vector3] = []
	for k in range(4):
		var y: float = [-h,-h+b,h-b,h][k]
		var trim := b*.68 if k == 0 or k == 3 else 0.0
		var row: Array[Vector3] = []
		for p in [Vector2(w-b,d-trim),Vector2(w-trim,d-b),Vector2(w-trim,-d+b),Vector2(w-b,-d+trim),
				Vector2(-w+b,-d+trim),Vector2(-w+trim,-d+b),Vector2(-w+trim,d-b),Vector2(-w+b,d-trim)]:
			row.append(at + Vector3(p.x,y,p.y))
		for j in range(8):
			if k > 0:
				_face(prev[j-1],prev[j],row[j],row[j-1])
			if k == 0 or k == 3:
				var top := Vector3.UP if k == 3 else Vector3.DOWN
				var center := at + Vector3.UP*y
				for point: Vector3 in [center,row[j],row[j-1]] if k == 3 else [center,row[j-1],row[j]]:
					_point(point,top,Vector2(point.x,point.z)*3.3)
		prev = row


func _oil_lantern() -> void:
	var iron := Color("38322a")
	var brass := Color("aa7539")
	var worn := Color("d6aa66")
	var patina := Color("486056")
	_start_mesh(391)
	# Oil tank, wick adjuster, flared hood and slotted chimney.
	for ring_data: Vector4 in [
			Vector4(-.108,-.102,.059,.071), Vector4(-.102,-.094,.071,.071),
			Vector4(-.094,-.078,.065,.065), Vector4(-.078,-.066,.065,.055),
			Vector4(-.066,-.059,.071,.071), Vector4(.063,.070,.073,.073),
			Vector4(.070,.093,.073,.035), Vector4(.093,.116,.032,.032),
			Vector4(.116,.122,.042,.042), Vector4(.122,.132,.042,.012)]:
		_finish(brass if is_equal_approx(ring_data.z, .065) else iron, 3)
		_tube(Vector3.UP*ring_data.x,Vector3.UP*ring_data.y,ring_data.z,ring_data.w,24)
	for y in [-.102,-.079,-.062,.065,.093,.116]:
		var radius := .073 if y < .08 else (.035 if y < .1 else .043)
		if y == -.079:
			radius = .066
		_finish(worn if y != -.079 else patina,3)
		_tube(Vector3.UP*y,Vector3.UP*(y+.0025),radius,radius,24,false)
	_finish(brass,3)
	_tube(Vector3.DOWN*.060,Vector3.DOWN*.048,.029,.018,18)
	_tube(Vector3.DOWN*.048,Vector3.DOWN*.041,.013,.013,18)
	_tube(Vector3(0,-.086,.064),Vector3(0,-.086,.080),.006,.006,12)
	_badge(Vector3(0,-.086,.080),.013,worn)
	_finish(Color("1a1410"),0)
	_tube(Vector3.DOWN*.041,Vector3.DOWN*.033,.005,.004)
	for i in range(18):
		var normal := Vector3.BACK.rotated(Vector3.UP, TAU*i/18)
		var top := normal*.032 + Vector3.UP*.112
		_tube(top,top+Vector3.DOWN*.013,.0026,.0026,8)
	# Riveted uprights. Each pair of ribs frames a pointed arch.
	for i in range(6):
		var a := Vector3.BACK.rotated(Vector3.UP, (i-.5)*TAU/6)
		var b := Vector3.BACK.rotated(Vector3.UP, (i+.5)*TAU/6)
		var base := a*.065
		_finish(iron.lightened(.045),3)
		_tube(base+Vector3.DOWN*.060,base+Vector3.UP*.064,.004,.004,10)
		_finish(brass.lerp(patina,_rng.randf_range(0,.36)),3)
		_tube(base+Vector3.DOWN*.059,base+Vector3.DOWN*.041,.007,.0048)
		_tube(base+Vector3.UP*.032,base+Vector3.UP*.063,.0046,.007)
		_tube(a*.067+Vector3.UP*.069,a*.032+Vector3.UP*.093,.0015,.0015,6)
		for y in [-.05,.044]:
			_finish(worn,3)
			_tube(base+Vector3.UP*y,a*.073+Vector3.UP*y,.0034,.0023,8)
		for corner: Vector3 in [a,b]:
			var start := corner*.065 + Vector3.UP*.013
			var peak := (a+b)*.0325 + Vector3.UP*.062
			var control := corner*.065 + Vector3.UP*.046
			var last := start
			for k in range(1,7):
				var t := k/6.0
				var next := start.lerp(control,t).lerp(control.lerp(peak,t),t)
				_tube(last,next,.0019,.0019,7,false)
				last = next
	# Swinging bail, brass pivots and a dark leather grip.
	for side in [-1,1]:
		_finish(brass,3)
		_tube(Vector3(side*.059,.067,0),Vector3(side*.081,.067,0),.009,.007,14)
		_finish(iron.lightened(.07),3)
		_tube(Vector3(side*.075,.067,0),Vector3(side*.065,.139,0),.0035,.0035)
	for k in range(24):
		var a := PI*k/24
		var b := PI*(k+1)/24
		var grip := k >= 8 and k < 16
		var r := .007 if grip else .0035
		_finish(Color("522a17") if grip else iron.lightened(.07),2 if grip else 3)
		_tube(Vector3(.065*cos(a),.139+.052*sin(a),0),
				Vector3(.065*cos(b),.139+.052*sin(b),0),r,r,10,grip)
	_lantern.mesh = _surface.commit()
	_start_mesh(392)
	for i in range(6):
		var left := Vector3.BACK.rotated(Vector3.UP,(i-.5)*TAU/6)*.061
		var right := Vector3.BACK.rotated(Vector3.UP,(i+.5)*TAU/6)*.061
		var n := (left+right).normalized()
		for uv: Vector2 in [Vector2.ZERO,Vector2.ONE,Vector2.RIGHT,Vector2.ZERO,Vector2.DOWN,Vector2.ONE]:
			_point(left.lerp(right,uv.x)+Vector3.UP*lerpf(-.06,.065,uv.y),n,uv)
	_glass.mesh = _surface.commit()
	var shader := Shader.new()
	shader.code = GLASS_SHADER
	_panes.shader = shader
	_start_mesh(393)
	_finish(Color("fff1a4"),5)
	_tube(Vector3.ZERO,Vector3(.001,.014,0),.004,.009,14)
	_finish(Color("ffb23a"),5)
	_tube(Vector3(.001,.014,0),Vector3(-.002,.032,0),.009,.004,14)
	_finish(Color("e97019"),5)
	_tube(Vector3(-.002,.032,0),Vector3(.004,.052,0),.004,.0004,14)
	_flame.position = Vector3.DOWN * .034
	_flame.mesh = _surface.commit()


func _survey_bell() -> void:
	_start_mesh(816)
	var brass := Color("d19a51")
	var edge := Color("f1ce85")
	# Turned black oak, brass ferrules and the Warden's eight-point seal.
	_finish(Color("47271b"), 1)
	_tube(Vector3.DOWN*.049,Vector3.UP*.046,.011,.014,18)
	_finish(brass, 3)
	for y in [-.048, -.039, .035, .043]:
		_tube(Vector3.UP*y,Vector3.UP*(y+.005),.017,.016,20)
	_tube(Vector3.UP*.048,Vector3.UP*.054,.015,.008,20)
	# Radius and depth from the grip. Follow the casting around the lip
	# and back up to the crown so the mouth remains hollow as it tips.
	var profile := [Vector2(.006,.045),Vector2(.024,.049),Vector2(.033,.057),
			Vector2(.037,.066),Vector2(.039,.088),Vector2(.044,.108),
			Vector2(.054,.126),Vector2(.071,.141),Vector2(.073,.146),
			Vector2(.068,.149),Vector2(.060,.144),Vector2(.047,.128),
			Vector2(.037,.108),Vector2(.031,.071),Vector2(.025,.060),Vector2(.003,.054)]
	for j in range(1, profile.size()):
		var a: Vector2 = profile[j-1]
		var b: Vector2 = profile[j]
		_finish(edge if j in [8,9] else (brass if j < 8 else Color("6b4426")), 3)
		for i in range(40):
			var u := Vector3.BACK.rotated(Vector3.UP, TAU*i/40)
			var v := Vector3.BACK.rotated(Vector3.UP, TAU*(i+1)/40)
			_face(u*a.x + Vector3.DOWN*a.y, u*b.x + Vector3.DOWN*b.y,
					v*b.x + Vector3.DOWN*b.y, v*a.x + Vector3.DOWN*a.y)
	_finish(edge,3)
	for band: Vector2 in [Vector2(.066,.038),Vector2(.109,.046),Vector2(.115,.049)]:
		_tube(Vector3.DOWN*band.x,Vector3.DOWN*(band.x+.002),band.y,band.y+.001,40,false)
	_badge(Vector3(0,-.086,.038),.014,edge)
	_bell.mesh = _surface.commit()
	_start_mesh(817)
	_finish(Color("513a29"),3)
	_tube(Vector3.ZERO,Vector3.DOWN*.109,.003,.002,12)
	_finish(Color("b17a49"),3)
	_tube(Vector3.DOWN*.081,Vector3.DOWN*.091,.005,.013,16)
	_tube(Vector3.DOWN*.091,Vector3.DOWN*.098,.013,.012,16)
	_tube(Vector3.DOWN*.098,Vector3.DOWN*.105,.012,.004,16)
	_clapper.mesh = _surface.commit()


func _broom(rank: int) -> void:
	var t := (rank - 1) / 8.0
	var half := .126 + .143*t
	var depth := .033 + .017*t
	var stem := SHAFT.normalized()
	var socket := SOCKET
	var wood := Color("88542d").lerp(Color("402115"), t)
	var metal := Color("827466").lerp(Color("dfa85a"), t)
	var leather := Color("482518") if rank < 5 else Color("213c38")
	var fiber := Color("caa469").lerp(Color("ae8152"), t)
	_finish(wood, 1)
	_block(Vector3.ZERO,Vector3(half*2,.054,depth*2),.009)
	# Same 36 mm leather grip on every rank, with the hand between collars.
	var center := broom_grip()-stem*.019
	_tube(socket, center-stem*.07, .014+.003*t,.017,16)
	_tube(center+stem*.074,center+stem*.08,.018,.015,16)
	_finish(leather,2)
	_tube(center-stem*.072, center+stem*.072, .018,.018,16)
	_finish(metal,3)
	for side in [-1,1]:
		var collar: Vector3 = center+stem*.067*side
		_tube(collar,collar+stem*.008*side,.0195,.020,16)
	# A worn ferrule sits between the hardwood back and the shaped ash shaft.
	_block(Vector3(0,.019,.015),Vector3(.088+.046*t,.024,depth*1.39),.005)
	_tube(socket, socket+stem*(.083+.055*t), .032,.0195,16)
	for d in [.036,.077+.055*t]:
		var width := .025 if d < .05 else .021
		_tube(socket+stem*d, socket+stem*(d+.007), width+.002,width+.001,16)
	_finish(leather, 2)
	var grip := .22 - .043*t
	_tube(socket+stem*grip,socket+stem*(grip+.199),.019,.02,16)
	for i in range(10):
		var a := grip+.019*i
		_finish(leather.lightened(.045) if i%2 else leather.darkened(.15), 2)
		_tube(socket+stem*a,socket+stem*(a+.014),.0203,.0211,16)
	for d in [grip-.004,grip+.193]:
		_finish(metal,3)
		_tube(socket+stem*d,socket+stem*(d+.009),.021,.0215,16)
	for side in [-1,1]:
		if rank >= 2:
			_finish(metal, 3)
			_block(Vector3(side*(half-.013),0,0),Vector3(.024,.057,depth*2+.003),.004)
		if rank >= 4:
			_finish(metal.darkened(.18),3)
			_tube(Vector3(side*half*.74,.019,.006),socket+stem*(.163+.076*t),.0057,.004,8)
			_tube(Vector3(side*half*.735,.021,.006), Vector3(side*half*.735,.034,.006),.012,.009,12)
		_finish(metal,3)
		for i in range(1 + floori(rank / 3.0)):
			var at := Vector3(side*(half-.019-.025*i),0,depth)
			_tube(at,at+Vector3.BACK*.005,.0049,.004,9)
		if rank >= 6:
			_block(Vector3(side*half*.52,.011,depth), Vector3(half*.7,.003,.003),.001)
			_block(Vector3(side*half*.52,-.011,depth), Vector3(half*.7,.003,.003),.001)
	if rank >= 3:
		_finish(metal,3)
		_block(Vector3(0,-.023,0),Vector3(half*2+.002,.006,depth*2+.001),.0015)
	if rank >= 7:
		_badge(Vector3(0,.003,depth+.006),.021,metal)
	# Seeded tapered layers. Each bundle has a shadowed root, coarse straw,
	# pale split fibres and a handful of worn, deflected tips at the edge.
	var rows := 6 + floori(rank / 3.0)
	var tufts := 12 + rank*2
	for layer in range(rows):
		var f := float(layer) / (rows-1)
		var front := lerpf(-depth*.74, depth*.74, f)
		var exposure := .56 + .38*absf(f*2-1)
		for j in range(tufts):
			var across := 2.0*(j+.5)/tufts-1.0
			var origin := Vector3(across*half*.94,-.018,front)
			var splay := across*(.056 - .021*t)
			var end := origin + Vector3(splay,-.189 - t*.025,front*.74 - .017)
			var ragged := _rng.randf_range(-.012,.011) + .014*pow(absf(across),4)
			var tint := fiber.darkened(1.0 - exposure*_rng.randf_range(.74,1.03))
			_finish(tint.darkened(.24),4)
			_tube(origin,end+Vector3.UP*(ragged+.014),.0107,.0116,6)
			if layer > 0 and layer < rows-1 and j > 0 and j < tufts-1:
				continue
			for hair in range(10):
				var root := origin + Vector3(_rng.randf_range(-.009,.009),0,signf(front)*.008)
				var tip := end + Vector3(_rng.randf_range(-.018,.018),ragged+_rng.randf_range(-.023,.013),
						signf(front)*_rng.randf_range(.005,.023))
				var bow := root.lerp(tip,.49) + Vector3(_rng.randf_range(-.006,.006),0,signf(front)*.007)
				var w := Vector3(_rng.randf_range(.00088,.0026),0,_rng.randf_range(-.00085,.00085))
				var straw := tint.lerp(Color("ffda8c"),_rng.randf_range(.0,.29))
				_finish(straw.darkened(.2),4)
				_face(root-w,bow-w,bow+w,root+w)
				_finish(straw,4)
				_face(bow-w,tip-w*.31,tip+w*.31,bow+w)
	# Rows of tarred cord drawn tight over the root of the straw.
	for i in range(2 + floori(rank / 4.0)):
		var yy := -.045 - i*.011
		var ww := half+.009+i*.004
		var dd := depth+.014+i*.002
		_finish(metal if rank >= 5 and i == 1 else leather, 3 if rank >= 5 and i == 1 else 2)
		for side in [-1,1]:
			_tube(Vector3(-ww,yy,dd*side),Vector3(ww,yy,dd*side),.0037,.0037,7)
			_tube(Vector3(ww*side,yy,-dd),Vector3(ww*side,yy,dd),.0037,.0037,7)
	_finish(Color("ccac73"),2)
	for i in range(tufts):
		var x := (2.0*(i+.5)/tufts-1.0)*half
		_tube(Vector3(x-.003,-.039,depth+.018),Vector3(x+.002,-.063,depth+.021),.0015,.0015,5)


func _badge(p: Vector3, r: float, metal: Color) -> void:
	_finish(metal,3)
	_tube(p,p+Vector3.BACK*.003,r,r*.92,20)
	_finish(Color("1c2927"),3)
	_tube(p+Vector3.BACK*.003,p+Vector3.BACK*.004,r*.81,r*.81,20)
	_finish(metal.lightened(.16),3)
	var center := p+Vector3.BACK*.0045
	for i in range(8):
		var axis := Vector3(cos(i*PI/4),sin(i*PI/4),0)
		var tangent := Vector3(-axis.y,axis.x,0)
		var q := center+axis*r*.43
		_face(center+axis*r*.1,q-tangent*r*.137,center+axis*r*.79,q+tangent*r*.137)
	_tube(center,center+Vector3.BACK*.002,r*.145,r*.13,8)


func _rim(angle: float, h: float, offset: float = 0.0) -> Vector3:
	var folds := .004*cos(angle*6.0+.91) + .0038*cos(angle*11.0-h*4.0)
	var dip := .01*cos(angle*2.0+.21) + .004*sin(5.0*angle)
	var taper := 1.0 + h*.48
	return Vector3((.158+folds+offset)*taper*cos(angle), h+dip,
			(.099+folds+offset)*taper*sin(angle))


func _satchel(rank: int) -> void:
	var cloth := Color("967b53").lerp(Color("41564b"), minf(1,rank*.117))
	var rim := Color("51301e") if rank < 6 else Color("452320")
	var metal := Color("927354").lerp(Color("d4a05b"), rank*.11)
	var linen := Color("dabc8d")
	for i in range(64):
		var a := TAU*i/64
		var b := TAU*(i+1)/64
		for row in range(8):
			var high := -.026*row
			var low := high-.026
			_finish(cloth.darkened(.036*row),2)
			_face(_rim(a,high),_rim(b,high),_rim(b,low),_rim(a,low))
			_finish(Color("261d17").darkened(.065*row),2)
			_face(_rim(a,high,-.006),_rim(a,low,-.006),_rim(b,low,-.006),_rim(b,high,-.006))
		_finish(rim,2)
		_face(_rim(a,.001,.002),_rim(b,.001,.002),_rim(b,-.028,.002),_rim(a,-.028,.002))
		_tube(_rim(a,.002),_rim(b,.002),.0049,.0049,8,false)
		_finish(linen,2)
		for stitch_y in [-.006,-.022]:
			_tube(_rim(a,stitch_y,.003),_rim(lerpf(a,b,.61),stitch_y,.003),.00095,.00095,5)
	_finish(Color("160f0a"),2)
	_tube(Vector3(0,-.215,0),Vector3(0,-.199,0),.084,.082,32)
	# Two harness straps pass through brass keepers. A small rose appears
	# once the player has earned a reinforced bag.
	for sign_x in [-1,1]:
		var at := Vector3(.093*sign_x,-.072,.081)
		_finish(rim,2)
		_block(at,Vector3(.033,.157,.012),.003)
		_finish(metal,3)
		for side in [-1,1]:
			_block(at+Vector3(.019*side,.03,.010),Vector3(.004,.041,.007),.0016)
			_block(at+Vector3(0,.03+.0185*side,.010),Vector3(.041,.004,.007),.0015)
		_tube(at+Vector3(0,.01,.011),at+Vector3(0,.048,.013),.0017,.0019,7)
		_tube(at+Vector3.BACK*.005,at+Vector3.BACK*.01,.0048,.004,10)
		_finish(linen,2)
		for k in range(10):
			for side in [-1,1]:
				var thread := at + Vector3(.013*side,-.07+.008*k,.0066)
				_tube(thread,thread + Vector3.UP*.004,.0008,.0008,4)
		var prev := at + Vector3(0,.067,0)
		for i in range(1,19):
			var a := i*PI/18
			var point := Vector3(.093*sign_x + .03*sign_x*sin(a),-.005+.068*sin(a),.081*cos(a))
			var axis := Vector3.RIGHT*.012
			_finish(rim,2)
			_face(prev-axis,prev+axis,point+axis,point-axis)
			_finish(linen.darkened(.22),2)
			_tube(prev-axis,point-axis,.001,.001,4,false)
			_tube(prev+axis,point+axis,.001,.001,4,false)
			prev = point
	if rank >= 3:
		_badge(Vector3(0,-.057,.103),.022,metal)


func _contents() -> void:
	# Folded paper, a brass socket and an old book rise together in the sack.
	_finish(Color("755d40"),2)
	_block(Vector3(.009,-.033,-.005),Vector3(.206,.066,.105),.021)
	for j in range(5):
		_finish(Color("cfbb92").darkened(_rng.randf_range(.0,.31)),2)
		var x := -.094 + .031*j
		var start := Vector3(x,-.019,-.05)
		var end := Vector3(x+.032,-.021,-.05)
		var crest := Vector3(x+.006,_rng.randf_range(.023,.072),-.013)
		var edge := Vector3(x+.042,crest.y-.009,-.012)
		_face(start,end,edge,crest)
		_face(crest,edge,end+Vector3.BACK*.093,start+Vector3.BACK*.093)
	_finish(Color("a4794a"),3)
	var a := Vector3(.076,-.014,-.015)
	var b := Vector3(.064,.071,.002)
	var axis := (b-a).normalized()
	_tube(a,b,.024,.024,14)
	_tube(b,b+axis*.009,.028,.028,14)
	_finish(Color("241b16"),0)
	_tube(b+axis*.009,b+axis*.0098,.019,.018,14)
	_finish(Color("642e24"),2)
	_block(Vector3(-.027,.012,.041),Vector3(.107,.042,.024),.004)
	_finish(Color("c6ad7f"),0)
	_block(Vector3(-.027,.032,.041),Vector3(.098,.004,.017),.001)
