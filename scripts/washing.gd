extends Node3D
## Permanent marks have stable indices in the restoration ledger. The first
## mark is the actual altar drawing left in the scene after candle extraction.
const Levels := preload("res://scripts/levels.gd")
const Candles := preload("res://scripts/candles.gd")
const Plan := preload("res://scripts/wall_plan.gd")
const Extra := preload("res://scripts/extra_wash.gd")
const REACH := 3.2
const SPILL := 0
const RUNOFF := 1
const TRACKS := 2
const DROPPINGS := 3
# Label, world centre, outward normal, extent, stain shape and pigment.
# Coordinates include the thickness of the inlaid floors and carpet runners.
const SURFACES := [
	["Ritual circle · chalk, ash and wax", Vector3(0,.013,-24.25), Vector3.UP, Vector2(3.94,3.94), SPILL, ""],
	["Dried blood", Vector3(0,.009,-15.3), Vector3.UP, Vector2(2.3,1.6), SPILL, "561f15"],
	["Smoke streaks", Vector3(-7.941,1.66,-4.24), Vector3.RIGHT, Vector2(.95,1.93), RUNOFF, "261e19"],
	["Rust runoff", Vector3(7.941,1.68,-20.78), Vector3.LEFT, Vector2(.98,1.98), RUNOFF, "914625"],
	["Muddy tracks", Vector3(-11,.007,-17.5), Vector3.UP, Vector2(2.8,1.4), TRACKS, "261809"],
	["Ink spill", Vector3(-24.25,.008,-17.5), Vector3.UP, Vector2(2.35,1.76), SPILL, "140e1d"],
	["Congealed ink", Vector3(-14,.005,-24), Vector3.UP, Vector2(1.91,1.7), SPILL, "1b1721"],
	["Hardened tallow", Vector3(-14,.005,-10.8), Vector3.UP, Vector2(2.17,1.41), SPILL, "d1b874"],
	["Rust stain", Vector3(-23,.005,-8), Vector3.UP, Vector2(2.57,1.83), SPILL, "80381f"],
	["Coal dust", Vector3(16.1,.007,-17.5), Vector3.UP, Vector2(2.77,1.43), TRACKS, "1c1918"],
	["Wine stain", Vector3(24.5,.008,-17.5), Vector3.UP, Vector2(2.48,2.22), SPILL, "4e151d"],
	["Candle wax", Vector3(14,.005,-11), Vector3.UP, Vector2(2.13,1.61), SPILL, "d0b374"],
	["Bearing grease", Vector3(22.5,.005,-8), Vector3.UP, Vector2(2.32,2.03), SPILL, "2e2012"],
	["Mineral crust", Vector3(14,.005,-24), Vector3.UP, Vector2(2.28,1.65), SPILL, "937937"],
	["Caked mud", Vector3(0,.006,10), Vector3.UP, Vector2(2.6,2.04), SPILL, "432618"],
	["Lichen", Vector3(-17,.019,31), Vector3.UP, Vector2(2.56,2.02), SPILL, "384119"],
	["Grave soil", Vector3(0,.019,28), Vector3.UP, Vector2(2.79,1.48), TRACKS, "2a1b10"],
	["Bird droppings", Vector3(17,.019,38), Vector3.UP, Vector2(2.22,1.85), DROPPINGS, "d7d3b1"],
	["Water damage", Vector3(-8.902,7.33,-8.25), Vector3.LEFT, Vector2(1.84,2.06), RUNOFF, "59361b"],
	["Tallow on velvet", Vector3(-21.8,5.611,-8.25), Vector3.UP, Vector2(2.15,1.46), SPILL, "d3b280"],
	["Soot streaks", Vector3(-18.7,7.34,-13.19), Vector3.FORWARD, Vector2(2.1,2.08), RUNOFF, "2c2826"],
	["Boot prints", Vector3(-24.34,5.606,-19), Vector3.UP, Vector2(2.66,1.64), TRACKS, "452514"],
	["Guano", Vector3(-7.2,15.607,-18), Vector3.UP, Vector2(2.92,2.36), DROPPINGS, "cec9a7"],
	["Chimney soot", Vector3(5.52,15.607,-24), Vector3.UP, Vector2(2.82,2.03), SPILL, "171819"],
	["Rain streaks", Vector3(-10.92,2.16,-19.246), Vector3.BACK, Vector2(.4,1.4), RUNOFF, "483722"],
	["Lamp soot", Vector3(-20.004,2.24,-19.29), Vector3.LEFT, Vector2(.38,1.46), RUNOFF, "241d1a"],
	["Ink spatter", Vector3(-9.504,2.1,-23.95), Vector3.LEFT, Vector2(1.58,1.34), RUNOFF, "22192c"],
	["Candle smoke", Vector3(-9.504,2.27,-8.55), Vector3.LEFT, Vector2(1.18,1.54), RUNOFF, "31221d"],
	["Boiler rust", Vector3(-18.904,2.5,-6.85), Vector3.LEFT, Vector2(1.28,.84), RUNOFF, "7c341d"],
	["Mildew", Vector3(15.86,2.23,-15.754), Vector3.FORWARD, Vector2(.45,1.53), RUNOFF, "31321b"],
	["Tobacco tar", Vector3(28.996,2.26,-15.51), Vector3.LEFT, Vector2(.38,1.54), RUNOFF, "532810"],
	["Roof seepage", Vector3(17.54,2.15,-6.554), Vector3.FORWARD, Vector2(.97,1.36), RUNOFF, "553c23"],
	["Bell grease", Vector3(23.4,2.5,-12.496), Vector3.BACK, Vector2(1.38,.79), RUNOFF, "302820"],
	["Algae streaks", Vector3(18.496,2.21,-26.92), Vector3.LEFT, Vector2(1.52,1.57), RUNOFF, "29351f"],
	# End walls of the nave, then the unmarked sides of each gallery.
	["Salt bloom", Vector3(6.57,2.12,-29.916), Vector3.BACK, Vector2(1.62,1.34), RUNOFF, "b7ad91"],
	["Rain under the lintel", Vector3(-3.38,2.2,-.005), Vector3.FORWARD, Vector2(1.41,1.27), RUNOFF, "372d23"],
	["Smoke trails", Vector3(-17.1,2.13,-15.754), Vector3.FORWARD, Vector2(.44,1.32), RUNOFF, "342922"],
	["Rust streak", Vector3(-28.996,2.08,-19.53), Vector3.RIGHT, Vector2(.32,1.14), RUNOFF, "743a20"],
	["Dried wax", Vector3(-20.5,2.17,-21.996), Vector3.BACK, Vector2(.19,1.32), RUNOFF, "957b49"],
	["Lamp oil", Vector3(-20.5,2.08,-13.004), Vector3.FORWARD, Vector2(.19,1.24), RUNOFF, "302017"],
	["Mildew", Vector3(-18.496,2.1,-21.4), Vector3.RIGHT, Vector2(.59,1.24), RUNOFF, "383621"],
	["Ink drips", Vector3(-9.895,2.19,-28.446), Vector3.BACK, Vector2(.12,1.33), RUNOFF, "20192c"],
	["Soot", Vector3(-11.48,2.15,-19.454), Vector3.FORWARD, Vector2(1.44,1.32), RUNOFF, "242222"],
	["Tallow streaks", Vector3(-18.496,2.12,-11.23), Vector3.RIGHT, Vector2(.59,1.25), RUNOFF, "b39661"],
	["Damp plaster", Vector3(-11.63,2.04,-15.546), Vector3.BACK, Vector2(1.31,1.09), RUNOFF, "4b4131"],
	["Water damage", Vector3(-17.35,2.2,-6.554), Vector3.FORWARD, Vector2(1.29,1.23), RUNOFF, "614126"],
	["Verdigris", Vector3(-27.896,2.5,-11.90), Vector3.RIGHT, Vector2(.23,.73), RUNOFF, "274137"],
	["Limescale", Vector3(-20.05,2.5,-12.496), Vector3.BACK, Vector2(1.26,.76), RUNOFF, "bfb99f"],
	["Boiler soot", Vector3(-20.65,2.5,-3.504), Vector3.FORWARD, Vector2(.31,.69), RUNOFF, "322b23"],
	["Soot streaks", Vector3(12.15,2.2,-19.246), Vector3.BACK, Vector2(.44,1.26), RUNOFF, "372c25"],
	["Tobacco stains", Vector3(20.004,2.15,-19.35), Vector3.RIGHT, Vector2(.43,1.31), RUNOFF, "5b3a22"],
	["Damp plaster", Vector3(20.5,2.14,-21.996), Vector3.BACK, Vector2(.19,1.25), RUNOFF, "443c31"],
	["Dried wax", Vector3(20.5,2.15,-13.004), Vector3.FORWARD, Vector2(.19,1.32), RUNOFF, "957b49"],
	["Rain streaks", Vector3(9.504,2.16,-13.25), Vector3.RIGHT, Vector2(.54,1.36), RUNOFF, "553c23"],
	["Mold", Vector3(18.496,2.1,-14.63), Vector3.LEFT, Vector2(.78,1.28), RUNOFF, "3a392a"],
	["Candle smoke", Vector3(16.88,2.16,-15.546), Vector3.BACK, Vector2(1.72,1.31), RUNOFF, "291f1a"],
	["Rust runoff", Vector3(18.904,2.5,-5.78), Vector3.RIGHT, Vector2(1.43,.73), RUNOFF, "834329"],
	["Mineral crust", Vector3(27.896,2.5,-11.75), Vector3.LEFT, Vector2(.57,.72), RUNOFF, "b0a184"],
	["Bearing grease", Vector3(20.98,2.5,-3.504), Vector3.FORWARD, Vector2(1.2,.71), RUNOFF, "302820"],
	["Algae bloom", Vector3(9.504,2.16,-26.95), Vector3.RIGHT, Vector2(1.63,1.33), RUNOFF, "2c3921"],
	["Rain streaks", Vector3(16.88,2.18,-28.446), Vector3.BACK, Vector2(.32,1.28), RUNOFF, "483722"],
	["Limescale", Vector3(11.13,2.14,-19.454), Vector3.FORWARD, Vector2(1.57,1.35), RUNOFF, "b5ac94"],
	# Upper choir, stacks and the two faces of the organ screen.
	["Organ soot", Vector3(-27.598,7.63,-11.45), Vector3.RIGHT, Vector2(.82,1.72), RUNOFF, "26201b"],
	["Lamp oil", Vector3(-21.18,7.64,-12.81), Vector3.BACK, Vector2(.71,1.74), RUNOFF, "553824"],
	["Mildew", Vector3(-12.37,7.75,-3.87), Vector3.FORWARD, Vector2(1.46,1.52), RUNOFF, "372f21"],
	["Roof seepage", Vector3(-27.598,7.7,-15.31), Vector3.RIGHT, Vector2(1.32,1.74), RUNOFF, "554126"],
	["Smoke streaks", Vector3(-8.902,7.7,-22.83), Vector3.LEFT, Vector2(1.67,1.66), RUNOFF, "261e19"],
	["Dried ink", Vector3(-18.29,7.59,-25.63), Vector3.BACK, Vector2(1.32,1.95), RUNOFF, "201828"],
	["Lampblack", Vector3(-14.18,7.71,-5.6), Vector3.LEFT, Vector2(.37,1.73), RUNOFF, "201c16"],
	["Rust streaks", Vector3(-13.82,7.69,-5.2), Vector3.RIGHT, Vector2(.88,1.79), RUNOFF, "793e25"],
]
const EXTRA_START := len(SURFACES)
const MARKS := SURFACES + Extra.MARKS
const COUNT := len(MARKS)
# The same weathered texture as the masonry, broken up at different scales
# to make pooling rims, individual drops and worn boot treads. Scrubbing
# removes the edges first and cuts a moving swath across the residue.
const STAIN := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap;
uniform vec4 pigment : source_color;
uniform float seed;
uniform int kind;
uniform float clean;

float hash(vec2 id) {
	vec3 q = fract(vec3(id.xyx) * vec3(.1031, .103, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 f = fract(p);
	vec2 i = floor(p);
	vec2 u = f*f*(3.-2.*f);
	return mix(mix(hash(i), hash(i+vec2(1,0)),u.x),
			mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)),u.x),u.y);
}

void fragment() {
	vec2 p = UV*2.-1.;
	vec2 q = p + vec2(seed, -seed);
	float grain = noise(q*65.)*.56 + noise(q*181.)*.44;
	float ragged = noise(q*5.)*.47 + noise(q*17.)*.33 + grain*.20;
	float body = .58-length(p) + 1.36*(ragged-.5);
	float edge = 1.-smoothstep(.77,.99,length(p));
	if (kind == 1) {
		float run = noise(vec2(q.x*17., seed))*.6 + noise(vec2(q.x*65., seed))*.4;
		body = .24 + (ragged-.5)*.82 - abs(p.x)*.53 - abs(p.y+.33)*.56;
		body += (run-.31)*(.59+p.y*.32);
		edge = 1.-smoothstep(.76,.99,max(abs(p.x),abs(p.y)));
	} else if (kind == 2) {
		float step_id = floor(UV.x*4.);
		float side = mod(step_id,2.)*2.-1.;
		vec2 foot = vec2(fract(UV.x*4.)*2.-1., p.y-side*.24);
		foot.y -= foot.x*.09*side;
		float tread = smoothstep(.07,.25,abs(sin(foot.x*16.+abs(foot.y)*7.)));
		float toe = length((foot-vec2(.21,0.))*vec2(1.55,4.5));
		float heel = length((foot+vec2(.58,0.))*vec2(3.9,5.6));
		body = .65-min(heel,toe)*.62 + (ragged-.5)*1.62 - .33*(1.-tread);
		edge = 1.-smoothstep(.83,.99,max(abs(p.x),abs(p.y)));
	} else if (kind == 3) {
		vec2 spot = q*5.;
		vec2 cell = floor(spot);
		vec2 drift = vec2(hash(cell),hash(-cell))*.4+.3;
		float drop = length((fract(spot)-drift)*vec2(1.,.76));
		body = (hash(cell+1.)*.37-drop)*2. + (ragged-.51)*.7;
	}
	float variation = texture(stone, q*1.2).r;
	float rim = 1.-smoothstep(.01,.16,abs(body));
	float stain = mix(.3,1.,smoothstep(-.06,.29,body)) + .25*rim;
	float cut = smoothstep(-.15,.14,p.x*.47+.5 + .15*(grain-.5) - clean*1.35+.17);
	ALBEDO = pigment.rgb * (.55 + variation*3.2 + grain*.42 + .46*rim);
	ROUGHNESS = clamp(.61+grain*.26-.23*rim,.18,.96);
	ALPHA = edge * cut * stain * smoothstep(-.08,.055,body) * (.63+.31*grain) * (1.-.42*clean);
}
"""

var _game
var _walls := preload("res://scripts/ground_walls.gd").new()
var _marks: Array[Node3D] = []
var _extra := Extra.new()


func setup(game) -> void:
	_game = game
	name = "WashableMarks"
	assert(COUNT == MARKS.size())
	var finishes := preload("res://scripts/wall_finishes.gd").new()
	_walls.setup(game.get_node("Architecture"), finishes)
	game.upper.setup_finishes(finishes)
	var drawing := game.get_node("Architecture").find_child(Candles.FLOOR,true,false) as MeshInstance3D
	_marks.append(drawing)
	var shader := Shader.new()
	shader.code = STAIN
	var texture := load("res://assets/temple_leak.jpg")
	for i in range(1, EXTRA_START):
		var mark := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = MARKS[i][3]
		mark.mesh = quad
		mark.name = "Mark%02d" % i
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("stone",texture)
		material.set_shader_parameter("pigment",Color(MARKS[i][5]))
		material.set_shader_parameter("seed",i*.861)
		material.set_shader_parameter("kind",MARKS[i][4])
		mark.material_override = material
		add_child(mark)
		mark.global_position = MARKS[i][1]
		var normal: Vector3 = MARKS[i][2]
		if normal == Vector3.UP:
			mark.rotation.x = -PI*.5
		else:
			mark.basis = Basis(Vector3.UP.cross(normal),Vector3.UP,normal)
		_marks.append(mark)
	add_child(_extra)
	_extra.setup(game, EXTRA_START)
	# Graves and sinks carry their grime directly on the model. Their
	# survey anchors still expose the same position and visibility API.
	for i in range(EXTRA_START, COUNT):
		var anchor := Marker3D.new()
		anchor.name = "Mark%02d" % i
		add_child(anchor)
		anchor.global_position = point(i)
		_marks.append(anchor)
	refresh()


func point(index: int) -> Vector3:
	# The physical wall hull also covers its projecting skirting. Keep
	# the aim point just outside it and the pigment flush with the wall.
	var center: Vector3 = MARKS[index][1]
	var normal: Vector3 = MARKS[index][2]
	return center if normal == Vector3.UP else center + normal*.045


func label(index: int) -> String:
	return MARKS[index][0]


func approach(index: int) -> Vector3:
	if index >= EXTRA_START:
		return _extra.approach(index)
	var p := point(index)
	var normal: Vector3 = MARKS[index][2]
	if normal == Vector3.UP:
		# Look along narrow galleries and across the wider rooms.
		normal = Vector3.RIGHT if index in [4,9] else Vector3.BACK
	var feet := p + normal*1.36
	# Aim past the council seats, archive bookcase and wash copper.
	match index:
		37: feet.z = -19.12
		41: feet.x = -10.
		46: feet = Vector3(-25.45,0,-10.92)
	feet.y = Levels.surface(Levels.plan(p)) + .03
	return feet


func focus() -> int:
	var eyes: Camera3D = _game.eyes
	var ray := -eyes.global_basis.z
	var best := REACH
	var found := -1
	for i in EXTRA_START:
		if _game.book.restore.washed[i] or Levels.layer(Levels.plan(point(i))) != _game.level:
			continue
		var normal: Vector3 = MARKS[i][2]
		var dot := ray.dot(normal)
		if dot >= -.001:
			continue
		var distance := (point(i)-eyes.global_position).dot(normal) / dot
		if distance <= 0 or distance > best:
			continue
		var hit := eyes.global_position + ray * distance
		var offset := hit - point(i)
		var half: Vector2 = MARKS[i][3] * .5
		# Intersect the actual surface under the reticle. Check reach and
		# occlusion at the rim of the circle even if its centre is far away.
		var lateral := offset.x if normal.x == 0 else offset.z
		var vertical := offset.z if normal.y == 1 else offset.y
		var uv := Vector2(lateral,vertical) / half
		if MARKS[i][4] in [TRACKS,RUNOFF]:
			if maxf(absf(uv.x),absf(uv.y)) > .95:
				continue
		elif uv.length_squared() > 1.:
			continue
		if _game._visible_from_here(hit):
			found = i
			best = distance
	return found if found >= 0 else _extra.focus()


# The bell points to the heaviest runoff, but a player with the sponge
# can start on the exposed wall anywhere along the same section.
func wall_focus() -> int:
	if _game.level > 1:
		return -1
	var eyes: Camera3D = _game.eyes
	var ray := PhysicsRayQueryParameters3D.create(eyes.global_position,
			eyes.global_position - eyes.global_basis.z * REACH, 1, [_game.player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or absf(hit.normal.y) > .01:
		return -1
	var parent: Node = hit.collider.get_parent()
	if parent != _game.get_node("Boundaries") and parent != _game.upper:
		return -1
	# Architectural walls have tall, narrow box hulls. Reject floors,
	# pillars, bookcases, and the backs of walls facing the grounds.
	var shape := hit.collider.get_child(0) as CollisionShape3D
	if not shape or not shape.shape is BoxShape3D:
		return -1
	var size: Vector3 = shape.shape.size
	if size.y < 3.75 or minf(size.x,size.z) > .55:
		return -1
	var point_inside: Vector3 = hit.position + hit.normal * .12
	if point_inside.y < Levels.HEIGHTS[_game.level] + .7:
		return -1
	var room: int = _game.area_at(Levels.plan(point_inside))
	var mark := Plan.target(room, hit.position, hit.normal)
	if mark < 0 or _game.book.restore.washed[mark]:
		return -1
	# Reject narrow ends of slabs, columns and unrelated hulls, even
	# where they face in the same direction as a dirty wall.
	var center: Vector3 = MARKS[mark][1]
	return mark if absf((hit.position - center).dot(hit.normal)) < .06 else -1


func refresh() -> void:
	_walls.refresh(_game.book.restore.washed)
	_game.upper.refresh_finishes(_game.book.restore.washed)
	_extra.refresh(_game.book.restore.washed)
	for i in COUNT:
		_marks[i].visible = not _game.book.restore.washed[i]
		scrub(i, 0.)


func scrub(index: int, ratio: float) -> void:
	var amount := clampf(ratio,0.,1.)
	if index >= EXTRA_START:
		_extra.scrub(index, amount)
		return
	var mark := _marks[index] as MeshInstance3D
	if index == 0:
		mark.transparency = amount
	else:
		mark.material_override.set_shader_parameter("clean",amount)
