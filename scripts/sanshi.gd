extends Node3D
## Each vessel has its own spirit. Only a concealed charm breaks its binding.
const Levels := preload("res://scripts/levels.gd")
const Altar := preload("res://scripts/sanshi_altar.gd")
const Worm := preload("res://scripts/sanshi_worm.gd")
const SITES := [Vector3(-7.24,.01,-1.65),Vector3(-9.78,5.6,-19.2),Vector3(6.9,15.6,-11.5)]
const PLACES := ["Nave","Scriptorium","Nave roof"]
const STOCK := {"paper":Vector3(-14,.875,-27.09),"ink":Vector3(-20.89,6.48,-18.58)}
const TITLES := {"paper":"Yellow paper","ink":"Red cinnabar ink"}
const REACH := 1.65
var _game
var altars: Array[Altar] = []
var worms: Array[Worm] = []
var lamps: Array[OmniLight3D] = []
var fed := -1
var warning := ""
var _time := 0.
var _attack := -1
var _elapsed := 0.
var _start := Vector3.ZERO
var _facing := Vector2.ZERO
var _vanish := -1
var _fade := 0.


func setup(game) -> void:
	name = "Sanshi"
	_game = game
	for i in SITES.size():
		var altar := Altar.new()
		add_child(altar)
		altar.position = SITES[i]
		altar.rotation.y = PI*.5 if i == 0 else -PI*.5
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


func _piece(mesh: PrimitiveMesh, pos: Vector3, color: String, glow := 0.) -> MeshInstance3D:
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
	add_child(part)
	return part


func _box(pos: Vector3, size: Vector3, color: String, glow := 0.) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _piece(mesh,pos,color,glow)


func _stock() -> void:
	for j in 9:
		var sheet: Vector3 = STOCK.paper+Vector3(.014*sin(j*1.4),.009*j,0)
		_box(sheet,Vector3(.2,.008,.37),"e7ad32" if j%2 else "ffdb54",.52).rotation.y = .09*cos(j)
	var base: Vector3 = STOCK.ink
	_block(base-Vector3.UP*.88,Vector3(.66,.88,.7),Vector2(.67,.69))
	for x in [-.255,.255]:
		for z in [-.26,.26]:
			_box(base+Vector3(x,-.45,z),Vector3(.074,.88,.074),"522c22")
	_box(base-Vector3.UP*.046,Vector3(.66,.09,.7),"713f28")
	_box(base-Vector3.UP*.099,Vector3(.61,.018,.66),"c3974f")
	for offset in [Vector3(-.13,0,.115),Vector3(.12,0,.055),Vector3(-.04,0,-.126)]:
		for row in [[.098,.074,.148,.074,"511c19"],[.074,.063,.045,.17,"be712d"],
				[.068,.08,.031,.208,"2a1417"],[.068,.068,.007,.226,"fa2f15"]]:
			var pot := CylinderMesh.new()
			pot.bottom_radius = row[0]
			pot.top_radius = row[1]
			pot.height = row[2]
			_piece(pot,base+offset+Vector3.UP*row[3],row[4],.72 if row[3] > .22 else .06)
	_box(base+Vector3(.24,.023,-.042),Vector3(.025,.025,.44),"e9b048").rotation.y = -.19
	_box(base+Vector3(.193,.023,.20),Vector3(.027,.028,.07),"d93c19",.55).rotation.y = -.19


func reset() -> void:
	fed = -1
	_attack = -1
	_vanish = -1
	warning = ""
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
		if _aim(STOCK[kind]+Vector3.UP*.12,2.55,.97):
			return kind
	for h in [1.42,.91]:
		if _aim(altars[i].to_global(Vector3(0,h,.48)),2.9,.928):
			return "sanshi"
	return ""


func label(kind: String) -> String:
	if kind != "sanshi":
		if not _game.book.archive.has("fu_recipe"):
			return TITLES[kind]+"   ·   Find the recipe in the Archive"
		return "E   ·   Take "+TITLES[kind].to_lower()+"   ·   %d / 3" % _game.book.sanshi.get(kind)
	if _game.book.sanshi.cleared[_game.level]:
		return "Sanshi   ·   The vessel is empty"
	if fed == _game.level:
		return "Sanshi   ·   Sated until you leave"
	if _game.book.offering().is_empty():
		return "Sanshi   ·   Bring a lemon or olive"
	return "E   ·   Offer a "+_game.book.offering() if _game.book.offering() == "lemon" else "E   ·   Offer an olive"


func interact(kind: String) -> void:
	if kind != focus():
		return
	var book = _game.book
	if kind == "sanshi":
		if fed != _game.level and not book.sanshi.cleared[_game.level] and book.offering():
			_game.open("offering")
	elif book.gather_fu(kind):
		_game.play("paper2" if kind == "paper" else "tin2")
		_game.notify(TITLES[kind]+"   ·   %d / 3" % book.sanshi.get(kind),1.2)
	elif book.archive.has("fu_recipe"):
		_game.notify(TITLES[kind]+"   ·   Pouch full")


func offer(charmed: bool) -> void:
	var i: int = _game.level
	if _game.mode != "offering" or fed == i or focus() != "sanshi":
		return
	var book = _game.book
	var before: int = book.cargo.size()
	if not book.offer_sanshi(i,charmed):
		return
	if before > book.cargo.size():
		_game.delivery_requested = false
		if book.hand.x < 0:
			_game._clear_hand()
		_game.gear.fill_ratio(float(book.cargo.size())/book.capacity())
	_game.back()
	_game.play("paper1",-4,.68)
	if charmed:
		_vanish = i
		_fade = 0.
		_game.play("ignite",-5,.73)
		_game.notify(_game._completion() if book.knots_untied() else "Binding broken   ·   %d of 3 vessels empty" % book.sanshi.cleared.count(true),4.)
	else:
		fed = i
		_game.notify("The worm feeds. You are safe until you leave.")
	_refresh(i)


func striking() -> bool:
	return _attack >= 0


func tick(delta: float) -> bool:
	var i: int = _game.level
	_time += delta
	warning = ""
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
	if fed == i or distance > 3.75 or _game.book.offering() or _game.book.ward_lit:
		return false
	if not _game._visible_from_here(altars[i].to_global(Vector3(0,1.41,.48))):
		return false
	warning = "Keep back   ·   The Sanshi hunger for lemons or olives"
	if distance > REACH:
		return false
	_attack = i
	_elapsed = 0.
	_start = worms[i].global_position
	_facing = Vector2(_game.player.rotation.y,_game.eyes.rotation.x)
	_game._release_actions()
	_game.player.velocity = Vector3.ZERO
	_game.play("creak",-1,.43)
	return true


func _strike(delta: float) -> void:
	var worm := worms[_attack]
	var eye: Vector3 = _game.eyes.global_position
	var d := _start-eye
	var turn := smoothstep(0.,.28,_elapsed)
	_game.player.rotation.y = lerp_angle(_facing.x,atan2(-d.x,-d.z),turn)
	_game.eyes.rotation.x = lerpf(_facing.y,atan2(d.y,Vector2(d.x,d.z).length()),turn)
	var bite := smoothstep(.19,.76,_elapsed)
	worm.position = _start.lerp(eye+d.normalized()*.485,bite)
	worm.look_at(eye,Vector3.UP,true)
	worm.scale = Vector3.ONE*lerpf(.79,1.25,bite)
	worm.pose(_time,bite,0.)
	if _elapsed < .63 and _elapsed+delta >= .63:
		_game.play("stone2",1.,.45)
	_elapsed += delta
	if _elapsed >= 1.19:
		_game._wake_after_death("The Sanshi devoured you. Bring a lemon or olive from the courtyard.")


func draw_signal(hud) -> void:
	if striking():
		hud.draw_rect(Rect2(Vector2.ZERO,hud.size),Color(.055,.008,.004,smoothstep(.65,.92,_elapsed)))
	elif warning:
		var mid: float = hud.size.x*.5
		hud.draw_rect(Rect2(mid-286,128,572,45),Color("190c09ed"))
		hud._center(warning,mid,158,555,20,Color("ffbc82"),hud.serif)
