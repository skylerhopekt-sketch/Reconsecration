extends Node3D
## The field instructions reveal the hearth. Each step spends its ingredient once.
const Levels := preload("res://scripts/levels.gd")
const CENTER := Vector3(-13.25,0,5.25)
const TABLE := Vector3(-15.75,0,4.75)
const Model := preload("res://scripts/firepit_model.gd")
const JAR := -2
const VIGIL := -3
const BANKS := ["Northwest","Northeast","Southwest","Southeast"]
const ROOTS := ["Olive","Lemon"]
const VERBS := ["Lay lumber","Light fire","Pray"]
var model := Model.new()
var _matches := Node3D.new()
var _rim: StaticBody3D
var _game
var _candidates: Array[Vector2i] = []
var _index := 0
var _prayer_at := CENTER
var _recitation := 0.
var _verses := PackedStringArray()


func setup(game) -> void:
	name = "CourtyardFirepit"
	_game = game
	add_child(model)
	model.position = CENTER
	model.setup()
	var rim := CylinderShape3D.new()
	rim.radius = .93
	rim.height = .38
	_rim = _solid(CENTER+Vector3.UP*.19,rim,Vector2(.93,.93))
	var table := BoxShape3D.new()
	table.size = Vector3(1.2,.83,.70)
	_solid(TABLE+Vector3.UP*.415,table,Vector2(.60,.35))
	_table()
	reset()


func _solid(at: Vector3, shape: Shape3D, half: Vector2) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	var box := CollisionShape3D.new()
	box.shape = shape
	body.add_child(box)
	add_child(body)
	var grid: AStarGrid2D = _game.grid
	var p := Levels.plan(at)
	var pad := half+Vector2.ONE*.33
	var start := Vector2i(((p-pad)/grid.cell_size).ceil())
	var end := Vector2i(((p+pad)/grid.cell_size).floor())+Vector2i.ONE
	grid.fill_solid_region(Rect2i(start,end-start).intersection(grid.region),true)
	return body


func _piece(offset: Vector3, size: Vector3, color: String, angle := 0., holder: Node3D = null) -> void:
	var block := BoxMesh.new()
	block.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = .72
	block.material = mat
	var part := MeshInstance3D.new()
	part.mesh = block
	part.position = TABLE+offset
	part.rotation.x = angle
	if holder:
		holder.add_child(part)
	else:
		add_child(part)


func _table() -> void:
	for j in 5:
		_piece(Vector3(0,.805,(j-2)*.14),Vector3(1.2,.05,.138),"805537" if j%2 else "8c6143")
	for s in [-1.,1.]:
		_piece(Vector3(.413*s,.747,0),Vector3(.078,.066,.626),"503323")
		_piece(Vector3(0,.747,.264*s),Vector3(1.12,.066,.046),"513c2a")
		for t in [-1.,1.]:
			_piece(Vector3(.413*s+.029*t,.374,0),Vector3(.046,.86,.043),"444041",.55*t)
			_piece(Vector3(.512*s,.831,.258*t),Vector3(.025,.006,.025),"594030")
	_piece(Vector3(0,.371,0),Vector3(.947,.039,.043),"4b4541")
	# Brass matchbox beside the letter.
	add_child(_matches)
	_piece(Vector3(.39,.852,.087),Vector3(.102,.041,.157),"b88142",0.,_matches)
	_piece(Vector3(.39,.854,.087),Vector3(.107,.047,.101),"6a231c",0.,_matches)
	_piece(Vector3(.39,.878,.087),Vector3(.037,.002,.037),"e2bd74",0.,_matches)


func _reveal() -> void:
	var known: bool = _game.book.archive.has_read("firepit")
	model.visible = known
	_matches.visible = known
	_rim.process_mode = Node.PROCESS_MODE_INHERIT if known else Node.PROCESS_MODE_DISABLED


func reset() -> void:
	_recitation = 0.
	_candidates.clear()
	model.set_state(_game.book.pyre.stage)
	_reveal()


func _available() -> bool:
	var book = _game.book
	match book.pyre.stage:
		0: return book.pyre.donated_wood or book.restore.stock[0] > 0
		1: return book.pyre.donated_oil or book.rites.ward_flasks() > 0
		2: return book.archive.has_read("michael") and book.rites.known.has("michael")
		3:
			if book.pyre.trees.has(book.Pyre.RootStage.CARRIED) or book.lazarus.tapers.has(book.Lazarus.Stage.CARRIED):
				return true
			for id: Vector2i in book.cargo:
				if book.cursed(id):
					return true
	return false


func focus() -> bool:
	if not model.visible:
		return false
	var eye: Camera3D = _game.eyes
	var at := CENTER+Vector3.UP*.43
	var d := at-eye.global_position
	return d.length() < 3.2 and -eye.global_basis.z.dot(d.normalized()) > .927 and _game._visible_from_here(at) and _available()


func label() -> String:
	var book = _game.book
	if not model.visible or not _available():
		return ""
	return "E   ·   "+("Burn" if book.pyre.active else VERBS[book.pyre.stage])


func interact() -> void:
	if not focus():
		return
	var book = _game.book
	# The hearth itself shows the progress. Only disposing of an object
	# needs an inventory choice and confirmation.
	if not book.pyre.active:
		if book.tend_pyre():
			model.set_state(book.pyre.stage)
			if book.pyre.active:
				recite(CENTER)
			else:
				_game.gear.action("set")
				_game.play("stone1" if book.pyre.stage == 1 else "ignite",-4,.91)
		return
	_candidates.clear()
	_index = 0
	for i in 2:
		if book.pyre.trees[i] == book.Pyre.RootStage.CARRIED:
			_candidates.append(Vector2i(JAR,i))
	for i in book.lazarus.tapers.size():
		if book.lazarus.tapers[i] == book.Lazarus.Stage.CARRIED:
			_candidates.append(Vector2i(VIGIL,i))
	for id: Vector2i in book.cargo:
		if book.cursed(id):
			if id == book.hand:
				_index = _candidates.size()
			_candidates.append(id)
	_game.open("firepit")


func action(command: String) -> void:
	if _game.mode != "firepit" or not _game.book.pyre.active or not focus():
		return
	var book = _game.book
	match command:
		"pyre_prev","pyre_next":
			if _candidates.size() > 1:
				_index = posmod(_index+(1 if command == "pyre_next" else -1),_candidates.size())
		"pyre_burn":
			if _candidates.is_empty():
				return
			var id := _candidates[_index]
			if id.x == VIGIL:
				if book.burn_taper(id.y):
					_game.back()
					model.consume()
					_game.play("ignite",-3,.8)
					_game.notify(BANKS[id.y]+" taper burned")
				return
			if id.x == JAR:
				if book.burn_jar(id.y):
					_game.back()
					model.consume()
					_game.play("ignite",-3,.8)
					_game.notify(ROOTS[id.y]+" jar reduced to ash")
				return
			var title: String = book.title(id)
			if not book.burn_curse(id):
				return
			if book.hand.x < 0:
				_game._clear_hand()
			_game.delivery_requested = false
			_game.gear.fill_ratio(float(book.cargo.size())/book.capacity())
			_game.back()
			_game.play("ignite",-3,.8)
			model.consume()
			_game.notify(_game._completion() if book.completed else title+"   ·   Reduced to ash")


func recite(at: Vector3) -> void:
	_prayer_at = at
	_game.play("bell",-9,.89)
	_verses = str(_game.book.archive.find("michael").body).split("\n",false)
	_recitation = .001


func _process(delta: float) -> void:
	if not _game:
		return
	if model.visible != _game.book.archive.has_read("firepit"):
		_reveal()
	if not model.visible or _game.mode not in ["walk","firepit"]:
		return
	if _game.player.position.distance_squared_to(CENTER) < 45.*45.:
		model.animate(delta)
	if _recitation > 0. and _game.mode == "walk":
		_recitation += delta
		if _recitation >= 16. or _game.player.position.distance_to(_prayer_at) > 6.:
			_recitation = 0.


func draw_signal(hud) -> void:
	if _recitation <= 0. or _verses.size() != 11:
		return
	var step := mini(4,floori(_recitation/3.2))
	var offsets := [0,2,4,7,9,11]
	var mid: float = hud.size.x*.5
	var y: float = hud.size.y-303
	hud.draw_rect(Rect2(mid-385,y,770,135),Color("0b1113ed"))
	hud._center("Elder Denis Fague",mid,y+31,710,17,hud.GOLD)
	for i in range(offsets[step],offsets[step+1]):
		hud._center(_verses[i],mid,y+62+29*(i-offsets[step]),710,22,hud.IVORY,hud.serif)


func draw(hud) -> void:
	if _candidates.is_empty() or not _game.book.pyre.active:
		return
	var book = _game.book
	var p: Vector2 = hud._window("The consecrated fire",660,370)
	var mid := p.x+330
	var id := _candidates[_index]
	var icon := "lamp"
	var title: String
	var cost := ""
	match id.x:
		JAR:
			title = ROOTS[id.y]+" root jar"
		VIGIL:
			title = BANKS[id.y]+" black taper"
		_:
			icon = book.kind(id)
			title = "Black candle" if icon == "Candle" else "Spent black tapers"
			cost = "   ·   Value %d gold" % book.value(id)
	hud._badge(icon,Vector2(mid,p.y+136),39,hud.GOLD)
	hud._center(title,mid,p.y+218,420,24,hud.IVORY,hud.serif)
	hud._center("%d / %d%s" % [_index+1,_candidates.size(),cost],mid,p.y+247,416,17,hud.GOLD)
	if _candidates.size() > 1:
		hud._button(Rect2(p.x+40,p.y+118,144,44),"Previous","pyre_prev")
		hud._button(Rect2(p.x+476,p.y+118,144,44),"Next","pyre_next")
	hud._button(Rect2(mid-244,p.y+280,228,49),"Keep","back")
	hud._button(Rect2(mid+16,p.y+280,228,49),"Burn","pyre_burn",-1,true,true)
