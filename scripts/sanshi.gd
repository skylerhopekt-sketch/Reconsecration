extends Node3D
## Each vessel has its own spirit. Only a concealed charm breaks its binding.
const Levels := preload("res://scripts/levels.gd")
const Altar := preload("res://scripts/sanshi_altar.gd")
const Worm := preload("res://scripts/sanshi_worm.gd")
const SITES := [Vector3(7.24,.01,-2.15),Vector3(-9.78,5.6,-19.2),Vector3(6.9,15.6,-11.5)]
const PLACES := ["Nave","Scriptorium","Nave roof"]
const STOCK := {"paper":Vector3(-14,.875,-27.09),"ink":Vector3(-20.89,6.48,-18.58)}
const REACH := 1.65
const HIT := .22
const CLOSE := .61
const END := .74
var _game
var altars: Array[Altar] = []
var worms: Array[Worm] = []
var lamps: Array[OmniLight3D] = []
var _supplies := {"paper":[], "ink":[]}
var fed := -1
var _time := 0.
var _attack := -1
var _elapsed := 0.
var _start := Vector3.ZERO
var _camera: Camera3D
var _impact := false
var _vanish := -1
var _fade := 0.


func setup(game) -> void:
	name = "Sanshi"
	_game = game
	for i in SITES.size():
		var altar := Altar.new()
		add_child(altar)
		altar.position = SITES[i]
		altar.rotation.y = -PI*.5
		altar.setup(i)
		altars.append(altar)
		_block(altar.position,Vector3(.79,1.24,1.55),Vector2(1.69,1.69))
		var light := OmniLight3D.new()
		altar.add_child(light)
		light.position = Vector3(0,1.36,.52)
		light.omni_range = 2.85
		light.light_size = .18
		lamps.append(light)
		var worm := Worm.new()
		add_child(worm)
		worm.setup(i)
		worms.append(worm)
	_stock()
	reset()


func _block(at: Vector3, size: Vector3, radius: Vector2) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = at + Vector3.UP*size.y*.5
	var shape := BoxShape3D.new()
	shape.size = size
	var box := CollisionShape3D.new()
	box.shape = shape
	body.add_child(box)
	# Leave robot routes and random litter outside the feeding circle.
	var p := Levels.plan(at)
	var grid: AStarGrid2D = _game.grid
	var first := Vector2i(((p-radius)/grid.cell_size).ceil())
	var end := Vector2i(((p+radius)/grid.cell_size).floor())+Vector2i.ONE
	grid.fill_solid_region(Rect2i(first,end-first).intersection(grid.region),true)


func _piece(mesh: PrimitiveMesh, pos: Vector3, color: String, glow := 0., parent: Node3D = null) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = .58
	if glow > 0.:
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = glow
	mesh.material = mat
	part.mesh = mesh
	part.position = pos
	if not parent:
		parent = self
	parent.add_child(part)
	return part


func _box(pos: Vector3, size: Vector3, color: String, glow := 0., parent: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _piece(mesh,pos,color,glow,parent)


func _unit(kind: String) -> Node3D:
	var group := Node3D.new()
	_supplies[kind].append(group)
	add_child(group)
	return group


func _stock() -> void:
	for i in 3:
		var paper := _unit("paper")
		for j in range(i*3,i*3+3):
			var sheet: Vector3 = STOCK.paper+Vector3(.014*sin(j*1.4),.009*j,0)
			_box(sheet,Vector3(.2,.008,.37),"e7ad32" if j%2 else "ffdb54",.52,paper).rotation.y = .09*cos(j)
	var base: Vector3 = STOCK.ink
	_block(base-Vector3.UP*.88,Vector3(.66,.88,.7),Vector2(.67,.69))
	for x in [-.255,.255]:
		for z in [-.26,.26]:
			_box(base+Vector3(x,-.45,z),Vector3(.074,.88,.074),"522c22")
	_box(base-Vector3.UP*.046,Vector3(.66,.09,.7),"713f28")
	_box(base-Vector3.UP*.099,Vector3(.61,.018,.66),"c3974f")
	for offset in [Vector3(-.13,0,.115),Vector3(.12,0,.055),Vector3(-.04,0,-.126)]:
		var ink := _unit("ink")
		for row in [[.098,.074,.148,.074,"511c19"],[.074,.063,.045,.17,"be712d"],
				[.068,.08,.031,.208,"2a1417"],[.068,.068,.007,.226,"fa2f15"]]:
			var pot := CylinderMesh.new()
			pot.bottom_radius = row[0]
			pot.top_radius = row[1]
			pot.height = row[2]
			_piece(pot,base+offset+Vector3.UP*row[3],row[4],.72 if row[3] > .22 else .06,ink)
	var brush: Node3D = _supplies.ink[0]
	_box(base+Vector3(.24,.023,-.042),Vector3(.025,.025,.44),"e9b048",0.,brush).rotation.y = -.19
	_box(base+Vector3(.193,.023,.20),Vector3(.027,.028,.07),"d93c19",.55,brush).rotation.y = -.19


func _remaining(kind: String) -> int:
	return _game.book.sanshi.remaining(kind) if _game.book.archive.has_read("fu_recipe") else 0


func _refresh_stock() -> void:
	for kind: String in STOCK:
		var count := _remaining(kind)
		for i in _supplies[kind].size():
			_supplies[kind][i].visible = i < count


func reset() -> void:
	if _camera:
		_game.eyes.show()
		_game.eyes.make_current()
		_camera.queue_free()
		_camera = null
	_impact = false
	_elapsed = 0.
	fed = -1
	_attack = -1
	_vanish = -1
	_refresh_stock()
	for i in altars.size():
		_refresh(i)
		_idle(i)


func _refresh(i: int) -> void:
	var clear: bool = _game.book.sanshi.cleared[i]
	altars[i].set_state(clear,fed == i)
	lamps[i].light_color = Color("ffd693" if clear else "ff993d" if fed == i else "ff4025")
	worms[i].visible = not clear or _vanish == i


func _idle(i: int) -> void:
	var worm := worms[i]
	if not worm.visible:
		return
	var scale_factor := .49 if fed == i else .79
	var y := 1.12 if fed == i else 1.56
	var origin := altars[i].to_global(Vector3(.16*sin(_time*1.42),y+.08*sin(_time*2.),.51))
	worm.global_position = origin
	worm.scale = Vector3.ONE*scale_factor
	var point: Vector3 = _game.eyes.global_position
	if origin.distance_squared_to(point) > 25. or Vector2(point.x-origin.x,point.z-origin.z).length() < .01:
		point = origin+altars[i].basis.z
	worm.look_at(point,Vector3.UP,true)
	worm.pose(_time,0.,_fade if _vanish == i else 0.)


func _aim(point: Vector3, reach: float, cosine: float) -> bool:
	var eye: Camera3D = _game.eyes
	var delta := point-eye.global_position
	return delta.length() <= reach and -eye.global_basis.z.dot(delta.normalized()) > cosine and _game._visible_from_here(point)


func focus() -> String:
	var i: int = _game.level
	for kind: String in STOCK:
		if _remaining(kind) > 0 and _aim(STOCK[kind]+Vector3.UP*.12,2.55,.97):
			return kind
	if fed == i or _game.book.sanshi.cleared[i] or _game.book.offering().is_empty():
		return ""
	for h in [1.42,.91]:
		if _aim(altars[i].to_global(Vector3(0,h,.48)),2.9,.928):
			return "sanshi"
	return ""


func label(kind: String) -> String:
	if kind != "sanshi":
		return "E   ·   Take" if _remaining(kind) > 0 else ""
	if _game.book.sanshi.cleared[_game.level] or fed == _game.level or _game.book.offering().is_empty():
		return ""
	return "E   ·   Offer"


func interact(kind: String) -> void:
	if _game.mode != "walk" or kind != focus():
		return
	var book = _game.book
	if kind == "sanshi":
		_offer()
	elif book.gather_fu(kind):
		_refresh_stock()
		_game.play("paper2" if kind == "paper" else "tin2")


func _offer() -> void:
	var i: int = _game.level
	if fed == i:
		return
	var book = _game.book
	var charmed: bool = book.sanshi.charms > 0 and book.archive.has_read("sanshi")
	var before: int = book.cargo.size()
	if not book.offer_sanshi(i,charmed):
		return
	if before > book.cargo.size():
		_game.delivery_requested = false
		if book.hand.x < 0:
			_game._clear_hand()
		_game.gear.fill_ratio(float(book.cargo.size())/book.capacity())
	if book.hand.x < 0:
		_game.gear.action("give")
	_game.play("paper1",-4,.68)
	if charmed:
		_vanish = i
		_fade = 0.
		_game.play("ignite",-5,.73)
		if book.knots_untied():
			_game.notify(_game._completion(),4.)
	else:
		fed = i
	_refresh(i)


func striking() -> bool:
	return _attack >= 0


func tick(delta: float) -> bool:
	var i: int = _game.level
	_time += delta
	_refresh_stock()
	if striking():
		_strike(delta)
		return true
	var feet: Vector3 = _game.player.position
	if fed >= 0 and feet.distance_to(SITES[fed]) > 4.:
		var previous := fed
		fed = -1
		_refresh(previous)
	if _vanish >= 0:
		_fade = minf(1.,_fade+delta*.85)
		_idle(_vanish)
		if _fade >= 1.:
			worms[_vanish].hide()
			_vanish = -1
			_game.play("bell",-11,1.45)
	var distance := feet.distance_to(SITES[i])
	if distance > 28.:
		return false
	altars[i].animate(_time)
	lamps[i].light_energy = 1.05+.14*sin(4.3*_time)
	if _game.book.sanshi.cleared[i]:
		return false
	if _game.book.ward_lit and _game.spirits.protects(altars[i].to_global(Vector3(0,1.48,.51)),.4):
		worms[i].hide()
	else:
		worms[i].show()
		_idle(i)
	if fed == i or distance > REACH or _game.book.offering() or _game.book.ward_lit:
		return false
	if not _game._visible_from_here(altars[i].to_global(Vector3(0,1.41,.48))):
		return false
	_attack = i
	_elapsed = 0.
	_impact = false
	_start = worms[i].global_position
	_game._release_actions()
	_game.player.velocity = Vector3.ZERO
	_game._walk_speed = 0.
	_game.focus_kind = ""
	_game.toast = ""
	_game.loose.highlight(-1,-1)
	# The attack cuts to the vessel even if the player backs into it.
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.environment = _game.eyes.environment
	_camera.near = .025
	_camera.global_position = _game.eyes.global_position
	_game.eyes.hide()
	_camera.make_current()
	_strike(0.)
	return true


func _strike(delta: float) -> void:
	_elapsed += delta
	var worm := worms[_attack]
	var eye := _camera.global_position
	var axis := eye.direction_to(_start)
	if axis.is_zero_approx():
		axis = -altars[_attack].basis.z
	var up := Vector3.BACK if absf(axis.y) > .999 else Vector3.UP
	var rush := minf(1.,_elapsed/HIT)
	var bite := smoothstep(HIT+.02,HIT+.23,_elapsed)
	var distance := lerpf(maxf(eye.distance_to(_start),.42),.41,rush*rush)-.065*bite
	worm.global_position = eye+axis*distance
	worm.look_at(eye,up,true)
	worm.rotate_object_local(Vector3.BACK,.4*rush-.61*bite)
	worm.scale = Vector3.ONE*lerpf(.79,1.2,rush)
	worm.pose(_time,.84*smoothstep(0.,HIT-.04,_elapsed)+.16*bite,0.)
	_camera.look_at(worm.global_position,up)
	_camera.fov = lerpf(69.,56.,rush)
	if not _impact and _elapsed >= HIT:
		_impact = true
		_game.scare.hit("worm")
	if _elapsed >= END:
		_game._wake_after_death()


func draw_signal(hud) -> void:
	if striking() and _elapsed > CLOSE:
		hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color(.018,.002,.003,smoothstep(CLOSE,END,_elapsed)))
