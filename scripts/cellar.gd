extends Node3D
## One open route from the Nave. The grid and dropped cargo use the same
## lower strip as the catacombs, with an impassable gap between the two.
const Levels := preload("res://scripts/levels.gd")
const Cavern := preload("res://scripts/root_cavern.gd")
const Pyre := preload("res://scripts/pyre_state.gd")
const HATCH_PLAN := Vector2(6.65,9)
const EXIT_PLAN := Vector2(6.65,-71.75)
const HATCH := Vector3(6.65,.055,-9)
const LADDER := Vector3(6.65,-6.48,-9.69)
const SITES := [
	Vector2(5.5,-5.8),Vector2(12,-5.8),Vector2(19,-5.8),
	Vector2(5.5,1.1),Vector2(12,1.1),Vector2(19,1.1),
	Vector2(5,9),Vector2(10,12),Vector2(15.4,8.5),
	Vector2(9.3,18.5),Vector2(15.7,17.9),Vector2(20.2,14.1)
]
const TREE := ["Olive","Lemon"]
var _game
var _hall := Cavern.new()
var _dark := Environment.new()
var _tree := -1


func inside() -> bool:
	return _game != null and _game.player.position.y < -5. and _game.player.position.z < 30.


func setup(game) -> void:
	name = "Cellar"
	_game = game
	_hatch()
	add_child(_hall)
	_hall.setup()
	_hall.hide()
	_dark.background_mode = Environment.BG_COLOR
	_dark.background_color = Color("090b0d")
	_dark.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_dark.ambient_light_color = Color("92afc4")
	_dark.ambient_light_energy = .17
	_dark.fog_enabled = true
	_dark.fog_light_color = Color("617e81")
	_dark.fog_light_energy = .16
	_dark.fog_density = .024
	_dark.tonemap_mode = Environment.TONE_MAPPER_ACES
	_dark.glow_enabled = true
	_dark.glow_intensity = .3
	_slab(Vector3(12.5,-8.12,6),Vector3(21,.24,32))
	for x in [2.,23.]:
		_slab(Vector3(x,-5.25,6),Vector3(.5,5.5,32))
	for z in [-10.,22.]:
		_slab(Vector3(12.5,-5.25,z),Vector3(21,5.5,.5))
	for x in [6.25,18.75]:
		_slab(Vector3(x,-5.25,5),Vector3(8.5,5.5,.6))
	for base: Vector3 in Cavern.TREES:
		var trunk := CylinderShape3D.new()
		trunk.height = 5.5
		trunk.radius = .62
		_solid(base+Vector3.UP*2.75,trunk)
	var grid: AStarGrid2D = game.grid
	var first: Vector2i = game.cell(Levels.CELLAR_BOUNDS.position)
	var end: Vector2i = game.cell(Levels.CELLAR_BOUNDS.end)
	for x in range(first.x,end.x):
		for y in range(first.y,end.y):
			var cell := Vector2i(x,y)
			if Levels.cellar_clear(Vector2(cell)*grid.cell_size):
				grid.set_point_solid(cell,false)


func _solid(at: Vector3, shape: Shape3D) -> void:
	var body := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = shape
	body.add_child(box)
	body.position = at
	add_child(body)


func _slab(at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_solid(at,shape)


func _board(at: Vector3, size: Vector3, color: String, metal := false) -> void:
	var block := BoxMesh.new()
	block.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = .51 if metal else .84
	mat.metallic = .48 if metal else 0.
	block.material = mat
	var part := MeshInstance3D.new()
	part.mesh = block
	part.position = HATCH + at
	add_child(part)


func _hatch() -> void:
	_board(Vector3(0,-.03,0),Vector3(1.67,.046,1.85),"211d19")
	for i in 8:
		_board(Vector3((i-3.5)*.19,-.013,0),Vector3(.185,.027,1.68),
			["583927","704a32","69432e"][i%3])
	for side in [-1.,1.]:
		_board(Vector3(.794*side,-.008,0),Vector3(.071,.045,1.84),"544738",true)
		_board(Vector3(0,-.008,.879*side),Vector3(1.53,.045,.074),"6a5941",true)
		_board(Vector3(0,.01,.572*side),Vector3(1.54,.017,.122),"34302a",true)
		for j in 5:
			_board(Vector3((j-2)*.337,.023,.572*side),Vector3(.032,.011,.032),"b28852",true)
		_board(Vector3(.41+.13*side,.052,0),Vector3(.026,.1,.049),"866039",true)
	_board(Vector3(.41,.108,0),Vector3(.31,.034,.048),"bc9158",true)


func reset() -> void:
	_hall.hide()
	_tree = -1


func _process(delta: float) -> void:
	if _hall.visible:
		_hall.animate(delta)


func _aim(at: Vector3, threshold: float) -> bool:
	var eye: Camera3D = _game.eyes
	var d := at-eye.global_position
	return d.length() < 3.1 and -eye.global_basis.z.dot(d.normalized()) > threshold and _game._visible_from_here(at)


func focus() -> String:
	_tree = -1
	if inside():
		if _aim(LADDER,.86):
			return "ladder"
		for i in 2:
			if _game.book.pyre.trees[i] == Pyre.RootStage.BURIED and _aim(Cavern.JARS[i],.95):
				_tree = i
				return "jar"
	elif _aim(HATCH,.93):
		return "hatch"
	elif _game.olive.rite_focus():
		_tree = 0
		return "tree"
	elif _game.orchard.rite_focus():
		_tree = 1
		return "tree"
	return ""


func label(kind: String) -> String:
	match kind:
		"hatch": return "E   ·   Descend to the temple basement"
		"ladder": return "E   ·   Climb to the Nave"
	if _tree < 0:
		return ""
	var book = _game.book
	if not book.archive.has("witch_jars") or book.archive.unread("witch_jars"):
		return "Read the sealed page on the hatch in the east aisle of the Nave"
	var tree: String = TREE[_tree]
	if kind == "jar":
		return "E   ·   Take witchcraft jar   ·   "+tree+" roots"
	match book.pyre.trees[_tree]:
		Pyre.RootStage.BURIED: return tree+"   ·   Search beneath the roots"
		Pyre.RootStage.CARRIED: return tree+"   ·   Burn its jar in the blessed fire"
		Pyre.RootStage.BURNED: return "E   ·   Bless the "+tree.to_lower()+" tree   ·   St. Michael"
	return ""


func interact(kind: String) -> void:
	if focus() != kind:
		return
	match kind:
		"hatch","ladder":
			_cross(kind == "hatch")
		"jar":
			if _game.book.take_jar(_tree):
				_hall.refresh(_game.book.pyre.trees)
				_game.play("stone1",-5,.82)
				_game.notify(TREE[_tree]+" root jar   ·   Carry it to the blessed fire")
			else:
				_game.notify(label(kind))
		"tree":
			if _game.book.bless_tree(_tree):
				var tree = _game.olive if _tree == 0 else _game.orchard
				tree.refresh()
				_game.firepit.recite(tree.rite_point())
				_game.notify(_game._completion() if _game.book.knots_untied() else TREE[_tree]+"   ·   The first fruit has set")
			else:
				_game.notify(label(kind))


func _cross(down: bool) -> void:
	var player: CharacterBody3D = _game.player
	_game._release_actions()
	_game.play("creak",-5,.85)
	_hall.refresh(_game.book.pyre.trees)
	_hall.visible = down
	_game.moon.visible = not down
	_game.eyes.environment = _dark if down else _game.sky_world
	player.position = Levels.point(EXIT_PLAN if down else HATCH_PLAN+Vector2.DOWN*1.42,.035)
	player.rotation.y = PI if down else 0.
	_game.eyes.rotation.x = -.16 if down else -.54
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	_game._last_feet = player.position
	_game.area = _game.area_at(_game.plan())
	_game.last_goal = -1
	_game.focus_kind = ""
	_game._guide()
	_game._sleep_fade.modulate.a = 1.
	create_tween().tween_property(_game._sleep_fade,"modulate:a",0.,.48)


func draw_map(hud) -> void:
	const SCALE := 14.
	var p: Vector2 = hud._window("Under the courtyard",874,674)
	var origin := p+Vector2(190,252)
	var floor_rect := Rect2(origin+Vector2(2,-10)*SCALE,Vector2(21,32)*SCALE)
	hud.draw_rect(floor_rect,Color("354344"))
	hud.draw_rect(floor_rect,hud.RULE,false)
	for x in [2.,14.5]:
		hud.draw_rect(Rect2(origin+Vector2(x,4.78)*SCALE,Vector2(8.5,.44)*SCALE),hud.INK)
	hud._icon("gate",origin+Vector2(HATCH.x,HATCH.z)*SCALE,27)
	for i in 2:
		var root: Vector3 = Cavern.TREES[i]
		var tint: Color = hud.VERDIGRIS if _game.book.tree_free(i) else hud.GOLD
		var at := origin+Vector2(root.x,root.z)*SCALE
		hud.draw_circle(at,9,tint)
		hud.draw_circle(at,14,tint,false)
		var x := p.x+562
		var y := p.y+162+184*i
		var room := Levels.CELLAR_ROOM+i
		hud._label(_game.book.rooms[room].name,x,y,284,25,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
		var left := 0
		for pile in range(room*6,room*6+6):
			left += _game.book.left[pile]
		hud._label("%d pieces left" % left,x,y+36,263,17,hud.GOLD)
		hud._center(_game.book.rooms[room].name,origin.x+175,p.y+225+i*198,262,20,hud.IVORY,hud.serif)
		if _game.book.archive.has("witch_jars"):
			var state: String = ["Jar at the roots","Jar carried","Awaiting blessing","Freed"][_game.book.pyre.trees[i]]
			hud._label(TREE[i]+"   ·   "+state,x,y+79,265,17,tint)
			hud._center(TREE[i],at.x,at.y+31,100,15,tint)
	for i in _game.book.robots:
		var robot: Vector3 = _game.robots.point(i)
		if Levels.cellar(Levels.plan(robot)) and i != _game.robots.held:
			hud._badge("robot",origin+Vector2(robot.x,robot.z)*SCALE,11,hud.VERDIGRIS)
	if _game.ping_time > 0:
		var mark: Vector3 = _game.ping_point()
		if Levels.cellar(Levels.plan(mark)):
			hud._badge("survey",origin+Vector2(mark.x,mark.z)*SCALE,13,hud.BRIGHT)
	var player: Vector3 = _game.player.position
	var marker := origin+Vector2(player.x,player.z)*SCALE
	var tip := Vector2.UP.rotated(-_game.player.rotation.y)
	hud.draw_circle(marker,9,hud.INK)
	hud.draw_colored_polygon(PackedVector2Array([marker+tip*16,marker+tip.rotated(2.35)*10,
		marker-tip*4,marker+tip.rotated(-2.35)*10]),hud.VERDIGRIS)
	hud._rule(p.x+46,p.y+581,780)
	hud._icon("gate",p+Vector2(78,622),28)
	hud._label("Ladder to the east aisle of the Nave",p.x+109,p.y+628,472,18,hud.PAPER)
	hud._button(Rect2(p.x+613,p.y+599,205,46),"Back","back")
