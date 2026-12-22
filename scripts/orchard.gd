extends Node3D
## The iron fence shelters this single citrus tree beside the cemetery gate.
const CENTER := Vector3(5.65, 0, 18.9)
const BRANCHES := [
	Vector3(-1.68, 1.63, .88), Vector3(-.76, 1.29, 1.31),
	Vector3(.37, 1.76, 1.21), Vector3(1.36, 1.43, .83)
]
const REACH := 2.55
static var _model: ArrayMesh

# Keep the original grain and branch geometry. The seal runs through the
# lower bark, then a wave of warm light lifts it from the roots to the crown.
const BLIGHT := """
shader_type spatial;
uniform float release_amount = 0.0;
varying vec3 wood;
void vertex() {
	wood = VERTEX;
}
void fragment() {
	float front = release_amount * 7.0 - 0.55;
	float dark = smoothstep(front - 0.27, front + 0.27, wood.y);
	float thread = wood.y * 13.0 + 4.0 * wood.x + 1.6 * sin(wood.z * 17.0 + wood.y * 3.0)
		+ 0.57 * sin(wood.x * 31.0 + wood.y * 12.0);
	float vein = 1.0 - smoothstep(0.04, 0.18, abs(sin(thread)));
	vein *= (1.0 - smoothstep(1.25, 2.2, wood.y)) * (0.65 + 0.2 * sin(2.3 * TIME - wood.y * 4.2));
	ALBEDO = mix(COLOR.rgb, COLOR.rgb * 0.25 + vec3(0.024, 0.009, 0.018), dark);
	EMISSION = dark * vein * vec3(0.74, 0.037, 0.014)
		+ vec3(0.84, 0.46, 0.12) * 3.0 * dark * (1.0 - dark);
	ROUGHNESS = 0.93;
}
"""

const UNFURL := """
shader_type spatial;
uniform float release_amount = 0.0;
varying float growth;
void vertex() {
	vec3 stem = vec3(UV, UV2.x);
	float delay = stem.y * 0.08 + 0.12 * UV2.y;
	growth = smoothstep(delay, delay + 0.35, release_amount);
	VERTEX = mix(stem, VERTEX, growth);
	VERTEX.y += 0.4 * length(VERTEX.xz - stem.xz) * sin(3.14159 * growth);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.54;
	EMISSION = vec3(0.31, 0.18, 0.035) * sin(3.14159 * growth);
}
"""


static func _start(rough: float, glow := Color.BLACK) -> SurfaceTool:
	var coat := StandardMaterial3D.new()
	coat.vertex_color_use_as_albedo = true
	coat.roughness = rough
	if glow != Color.BLACK:
		coat.emission_enabled = true
		coat.emission = glow
		coat.emission_energy_multiplier = .17
	var batch := SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	batch.set_material(coat)
	return batch


static func _face(batch: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	batch.set_color(color.srgb_to_linear())
	batch.set_normal((b-a).cross(c-a).normalized())
	batch.add_vertex(a)
	batch.add_vertex(c)
	batch.add_vertex(b)


static func _leaf(batch: SurfaceTool, base: Vector3, tip: Vector3, across: Vector3, tint: Color) -> void:
	# Folded blade, raised midrib, paler underside and pointed tip.
	var up := across.cross(tip-base).normalized()
	var ridge := base.lerp(tip, .47) + up * across.length() * .54
	for s: int in [-1, 1]:
		var rim := base.lerp(tip, .42) + across * s
		var end := base.lerp(tip, .72) + across * (.69*s)
		var front := tint.lightened(.062) if s < 0 else tint
		var back := tint.lerp(Color("a6ae62"),.29)
		_face(batch,base,rim,ridge,front)
		_face(batch,rim,end,ridge,front.darkened(.04))
		_face(batch,end,tip,ridge,front)
		_face(batch,ridge,rim,base,back)
		_face(batch,ridge,end,rim,back)
		_face(batch,ridge,tip,end,back)


static func _rind(t: float, a: float) -> Vector3:
	var u := t * PI
	var r := .082 * pow(maxf(0.0, sin(u)), .83)
	var dimple := .00034 * sin(39*u + 3*sin(a*7)) * cos(23*a+26*u)
	r *= 1.0 + .022*sin(3*a+u) + .009*sin(7*a-2*u) + dimple*12.0
	# The blossom end narrows sharply to the pointed nipple.
	var y := -.098*cos(u) - .023*exp(-t*t*103) + .009*exp(-pow((1.0-t)*9.0,2.0))
	return Vector3(r*sin(a), y, r*cos(a))


static func lemon() -> Mesh:
	if _model:
		return _model
	_model = ArrayMesh.new()
	var peel := _start(.43, Color("ffae12"))
	peel.set_uv2(Vector2(0,.43))
	var rng := RandomNumberGenerator.new()
	rng.seed = 37914
	const ROWS := 42
	const SIDES := 64
	# Reuse the same vertices and normals on both sides of each rind seam.
	for row in ROWS+1:
		var t := float(row)/ROWS
		for col in SIDES:
			var a := TAU*col/SIDES
			var ring := _rind(t, a+.004) - _rind(t, a-.004)
			var axis := _rind(t+.001, a) - _rind(t-.001, a)
			var normal := ring.cross(axis).normalized()
			if row == 0 or row == ROWS:
				normal = Vector3.DOWN if row == 0 else Vector3.UP
			var patch := .23 + .14*sin(a*3.0+2.7*t) + rng.randf_range(-.15,.16)
			var tone := Color("ffd52a").lerp(Color("ee9518"), patch)
			if row == 0:
				tone = Color("a3661e")
			if t > .82:
				tone = tone.lerp(Color("b3b532"), smoothstep(.82,1,t)*.74)
			peel.set_normal(normal)
			peel.set_color(tone.srgb_to_linear())
			peel.add_vertex(_rind(t,a))
	for row in ROWS:
		for col in SIDES:
			var i := row * SIDES + col
			var j := row * SIDES + (col+1)%SIDES
			if row > 0:
				for k in [i,i+SIDES,j]:
					peel.add_index(k)
			if row < ROWS - 1:
				for k in [j,i+SIDES,j+SIDES]:
					peel.add_index(k)
	peel.commit(_model)
	var calyx := _start(.57)
	calyx.set_uv2(Vector2(0,.57))
	for j in 7:
		var radial := Vector3.RIGHT.rotated(Vector3.UP,TAU*j/7)
		var side := radial.cross(Vector3.UP)
		var crown := Vector3.UP*.115
		_face(calyx,crown,radial*.031+Vector3.UP*.094,side*.013+Vector3.UP*.104,Color("698033"))
		_face(calyx,crown,-side*.013+Vector3.UP*.104,radial*.031+Vector3.UP*.094,Color("47572b"))
		var a := radial*.005
		var b := radial.rotated(Vector3.UP,TAU/7)*.005
		var h := Vector3.UP*.111
		_face(calyx,a+h,b+h,b+h*1.27,Color("72763a"))
		_face(calyx,b+h*1.27,a+h*1.27,a+h,Color("555427"))
	_leaf(calyx,Vector3(0,.128,0),Vector3(.119,.056,.024),Vector3(.016,.024,.023),Color("447137"))
	calyx.commit(_model)
	return _model


var _game
var plucking := -1
var _ripe: Array[MeshInstance3D] = []
var _green: Array[MeshInstance3D] = []
var _tree_index := 1
var _trunk := StaticBody3D.new()
var _bark := MeshInstance3D.new()
var _crown := MeshInstance3D.new()
var _blight := ShaderMaterial.new()
var _unfurl := ShaderMaterial.new()
var _health := -1
var _release: Tween


func rite_point() -> Vector3:
	return global_position + Vector3.UP * 1.15


func rite_approach() -> Vector3:
	return global_position + Vector3(0, .03, 1.70)


func rite_focus() -> bool:
	if _game.level != 0 or _game.book.tree_free(_tree_index):
		return false
	var eye: Camera3D = _game.eyes
	var start := eye.global_position
	if Vector2(start.x - global_position.x, start.z - global_position.z).length_squared() > 2.7 * 2.7:
		return false
	# The aim point lies inside the trunk. Check the first collider on the
	# reticle ray so the cemetery fence can still obstruct the rite.
	var query := PhysicsRayQueryParameters3D.create(start, start - eye.global_basis.z * 2.7,
		1, [_game.player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).get("collider") == _trunk


func point(i: int) -> Vector3:
	return CENTER + BRANCHES[i]


func approach(i: int) -> Vector3:
	var p := point(i)
	return Vector3(p.x, .03, p.z + 1.52)


func fruit(i: int) -> MeshInstance3D:
	return _ripe[i]


func focus() -> int:
	if _game.level != 0 or _health != 1 or _game.eyes.global_position.distance_squared_to(position) > 30.0:
		return -1
	var eye: Camera3D = _game.eyes
	var aim := -eye.global_basis.z
	var best := -1
	var closest := INF
	for i in _ripe.size():
		var direction := point(i) - eye.global_position
		var depth := direction.dot(aim)
		if depth < .04 or direction.length_squared() > REACH*REACH:
			continue
		# The short stem and its green bud share the ripe fruit's target.
		var miss := direction - aim * depth
		if miss.length_squared() > .143 * .143:
			continue
		var distance := miss.length_squared() / (depth * depth)
		if distance < closest and _game._visible_from_here(point(i)):
			best = i
			closest = distance
	return best


func refresh() -> void:
	_refresh_tree(_game.book.fruit_time)


func _refresh_tree(timers: Array) -> void:
	var healthy: bool = _game.book.tree_free(_tree_index)
	if _health != int(healthy):
		var returning := _health == 0 and healthy
		_health = int(healthy)
		if _release and _release.is_valid():
			_release.kill()
		_crown.visible = healthy
		_progress(0.0 if returning or not healthy else 1.0)
		if returning:
			_release = create_tween()
			_release.tween_method(_progress, 0.0, 1.0, 1.65)
	for i in _ripe.size():
		_ripe[i].visible = healthy and timers[i] <= 0.0
		_green[i].visible = healthy and i != plucking and not _ripe[i].visible


func _progress(amount: float) -> void:
	_blight.set_shader_parameter("release_amount", amount)
	_unfurl.set_shader_parameter("release_amount", amount)
	# Return to the original materials when the animation is over.
	_bark.material_override = _blight if amount < 1.0 else null
	_crown.material_override = _unfurl if amount < 1.0 else null


func setup(game) -> void:
	_game = game
	name = "LemonTree"
	position = CENTER
	var new_growth := StandardMaterial3D.new()
	new_growth.albedo_color = Color("89a536")
	new_growth.roughness = .44
	for i in BRANCHES.size():
		var ripe := MeshInstance3D.new()
		ripe.name = "Lemon%d" % i
		ripe.mesh = lemon()
		ripe.position = BRANCHES[i]
		ripe.rotation.y = i * 1.72
		_ripe.append(ripe)
		add_child(ripe)
		var green := MeshInstance3D.new()
		green.name = "Bud%d" % i
		green.mesh = ripe.mesh
		green.material_override = new_growth
		green.rotation = ripe.rotation
		green.scale = Vector3.ONE * .42
		green.position = ripe.position + Vector3.UP * .081
		_green.append(green)
		add_child(green)
	_trunk_collision(game.grid)
	_grow()
	_sunlight()
	refresh()


func _trunk_collision(grid: AStarGrid2D) -> void:
	# Reserve only the trunk and exposed roots. The paved crosswalk passes
	# under the fruiting branches, south of the planting strip.
	var shape := CylinderShape3D.new()
	var collider := CollisionShape3D.new()
	shape.radius = .31
	shape.height = 2.55
	collider.shape = shape
	_trunk.position.y = shape.height * .5
	_trunk.add_child(collider)
	add_child(_trunk)
	var at := Vector2(position.x, -position.z)
	var mid := Vector2i((at / grid.cell_size).round())
	var margin := shape.radius + .33
	var span := ceili(margin / grid.cell_size.x)
	for i in range(-span,span+1):
		for j in range(-span,span+1):
			var cell := mid + Vector2i(i,j)
			if grid.get_point_position(cell).distance_squared_to(at) <= margin * margin:
				grid.set_point_solid(cell,true)


func _sunlight() -> void:
	# A narrow shaft of warm light opens onto the road below the crown.
	var sunlight := SpotLight3D.new()
	sunlight.name = "Shaft of light"
	sunlight.position = Vector3(-1.85,6.85,2.73)
	sunlight.light_color = Color("ffe5a2")
	sunlight.light_energy = 13.0
	sunlight.spot_range = 10.2
	sunlight.spot_angle = 33.0
	sunlight.spot_attenuation = 1.35
	sunlight.spot_angle_attenuation = 1.3
	sunlight.shadow_enabled = true
	sunlight.distance_fade_enabled = true
	sunlight.distance_fade_begin = 23.0
	sunlight.distance_fade_length = 12.0
	add_child(sunlight)
	sunlight.look_at(CENTER + Vector3(.15,.12,.64))
	var bounce := OmniLight3D.new()
	bounce.position = Vector3(-.19,1.44,2.19)
	bounce.light_color = Color("ffdb84")
	bounce.light_energy = 1.84
	bounce.omni_range = 4.35
	add_child(bounce)


var _wood: SurfaceTool
var _greenery: SurfaceTool
var _rng := RandomNumberGenerator.new()


func _grow() -> void:
	_rng.seed = 372041
	_wood = _start(.91)
	_greenery = _start(.48)
	var leader := PackedVector3Array([
		Vector3(0,-.045,0), Vector3(.035,.16,.088), Vector3(-.093,.43,.056),
		Vector3(.078,.85,-.054), Vector3(.016,1.19,.084), Vector3(-.104,1.55,.031),
		Vector3(.103,1.88,-.051), Vector3(.271,2.27,.004), Vector3(.202,2.68,.179),
		Vector3(.492,3.02,.103), Vector3(.618,3.52,-.109), Vector3(1.10,4.13,.15)
	])
	_limb(leader, [.32,.235,.189,.172,.15,.13,.123,.106,.089,.068,.047,.016], 24)
	for i in 8:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU*i/8)
		var offset := d.rotated(Vector3.UP,_rng.randf_range(-.46,.46))
		_limb([leader[2], d*.16+Vector3.UP*.163, offset*.326+Vector3.UP*.042,
			d*_rng.randf_range(.42,.67)-Vector3.UP*.018], [.081,.113,.074,.018], 7)
	# A fork behind each fruit lets the player see the bud during regrowth.
	for i in BRANCHES.size():
		var fruit_at: Vector3 = BRANCHES[i]
		var fork := fruit_at + Vector3(.086,.36,-.049)
		var shoulder := Vector3(fork.x*.62,2.41+(i%2)*.24,.39)
		var limb := [leader[6], leader[7].lerp(shoulder,.46), shoulder,
				shoulder.lerp(fork,.61)+Vector3(-.07,.086,.036),fork]
		_limb(limb,[.068,.059,.042,.028,.014],9)
		_limb([fork, fruit_at + Vector3.UP*.246,fruit_at+Vector3.UP*.133],[.012,.008,.005],5)
		_spray(limb[2], Vector3(.19,.42,.63))
		for side: float in [-1.,1.]:
			_spray(fork,Vector3(.34*side,.155,-.199))
	# A winter gale has bent the upper scaffolds towards the east.
	for i in 12:
		var a := i * 2.399963
		var branch := Vector3(cos(a),0,sin(a))
		var root := leader[6 + i/3]
		var width := 1.88-.068*i
		var end := root + branch*width + Vector3(.24,1.28+.07*(i%3),0)
		var path := [root,root + branch*.39 + Vector3(.09,.38,0),
				root.lerp(end,.59) + Vector3(-.105,.17,.05), end]
		_limb(path,[.061,.061,.039,.017],8)
		for j in 5:
			var start: Vector3 = path[2].lerp(end,j*.25)
			var heading := branch.rotated(Vector3.UP, (1.17 if j%2 else -1.17) + _rng.randf_range(-.32,.32))
			var tip := start + heading*.48 + Vector3(.24,_rng.randf_range(.24,.68),-.07)
			var bend := start.lerp(tip,.55) + Vector3(-.08,.04,.022)
			_limb([start,bend,tip],[.021,.014,.007],6)
			for k in 3:
				var origin := bend.lerp(tip,.5*k)
				var angle := a + 2.14*k + _rng.randf_range(-.37,.37)
				var aim := Vector3(cos(angle)*.4+.155, _rng.randf_range(-.09,.34), sin(angle)*.4)
				_spray(origin, aim)
	_spray(leader[-1],Vector3(.54,.16,-.07))
	_finish_tree("Citrus")


func _finish_tree(label: String) -> void:
	_wood.index()
	_greenery.index()
	_bark.name = label
	_bark.mesh = _wood.commit()
	_crown.name = "Leaves"
	_crown.mesh = _greenery.commit()
	add_child(_bark)
	add_child(_crown)
	_blight.shader = Shader.new()
	_blight.shader.code = BLIGHT
	_unfurl.shader = Shader.new()
	_unfurl.shader.code = UNFURL
	_wood = null
	_greenery = null


func _blade(base: Vector3, tip: Vector3, across: Vector3, tint: Color) -> void:
	# Every vertex of a leaf grows from its own attachment on the twig.
	_greenery.set_uv(Vector2(base.x, base.y))
	_greenery.set_uv2(Vector2(base.z, fposmod(base.x * 13.0 + base.y * 7.0, 1.0)))
	_leaf(_greenery, base, tip, across, tint)


func _limb(path: PackedVector3Array, radii: Array, sides: int) -> void:
	# Carry a local frame along the bend so the bark ridges follow the grain.
	var previous := PackedVector3Array()
	var across := Vector3.FORWARD
	var phase := _rng.randf_range(0,TAU)
	for i in path.size():
		var tangent := path[maxi(i-1,0)].direction_to(path[mini(path.size()-1,i+1)])
		if absf(tangent.dot(across)) > .98:
			across = Vector3.RIGHT if absf(tangent.x) < .9 else Vector3.UP
		var side := tangent.cross(across).normalized()
		across = side.cross(tangent).normalized()
		var rim := PackedVector3Array()
		for j in sides:
			var angle := TAU*j/sides + phase + i*.116
			var r: float = radii[i] * (1.0 + .098*sin(7*angle+i*.32) + _rng.randf_range(-.058,.058))
			rim.append(path[i] + (across*cos(angle) + side*sin(angle))*r)
		if i:
			for j in sides:
				var tint := Color("533528").lerp(Color("9e8153"), .36+.25*sin(13*j+phase)+_rng.randf_range(-.09,.08))
				if i < 3 and sides > 10 and j%3 == 0:
					tint = tint.lerp(Color("65703b"), .59)
				_face(_wood, previous[j-1], previous[j], rim[j], tint)
				_face(_wood, rim[j], rim[j-1], previous[j-1], tint.darkened(.065))
		previous = rim
	for j in sides:
		_face(_wood,previous[j-1],previous[j],path[-1],Color("997249"))


func _spray(origin: Vector3, growth: Vector3) -> void:
	var bend := origin + growth*.45 + Vector3(-.014,.036,.01)
	var tip := origin + growth
	_limb([origin,bend,tip],[.011,.007,.003],5)
	for j in 11:
		var t := (j+.3)/11.0
		var base := origin.lerp(bend,t*2.0) if t < .5 else bend.lerp(tip,(t-.5)*2.0)
		var angle := atan2(growth.z,growth.x) + j*2.399963
		var length := _rng.randf_range(.13,.244)
		var axis := Vector3(cos(angle),_rng.randf_range(-.59,.68),sin(angle))
		var blade := (axis + growth*.71).normalized()
		var across := Vector3.UP.cross(blade).normalized().rotated(blade, _rng.randf_range(-.69,.69))
		var tint := Color("234e2f").lerp(Color("94aa48"),_rng.randf_range(.015,.65))
		_blade(base,base+blade*length,across*length*.217,tint)
