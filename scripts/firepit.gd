extends Node3D
## The ring is permanent. Each step spends its ingredient only once.
const Levels := preload("res://scripts/levels.gd")
const CENTER := Vector3(-13.25,0,5.25)
const TABLE := Vector3(-15.75,0,4.75)
const Model := preload("res://scripts/firepit_model.gd")
const JAR := -2
const VIGIL := -3
const BANKS := ["Northwest","Northeast","Southwest","Southeast"]
const ROOTS := ["Olive","Lemon"]
const VERBS := ["Lay the lumber","Light with consecrated oil","Recite the prayer"]
var model := Model.new()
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
	_solid(CENTER+Vector3.UP*.19,rim,Vector2(.93,.93))
	var table := BoxShape3D.new()
	table.size = Vector3(1.2,.83,.70)
	_solid(TABLE+Vector3.UP*.415,table,Vector2(.60,.35))
	_table()
	reset()


func _solid(at: Vector3, shape: Shape3D, half: Vector2) -> void:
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


func _piece(offset: Vector3, size: Vector3, color: String, angle := 0.) -> void:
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
	_piece(Vector3(.39,.852,.087),Vector3(.102,.041,.157),"b88142")
	_piece(Vector3(.39,.854,.087),Vector3(.107,.047,.101),"6a231c")
	_piece(Vector3(.39,.878,.087),Vector3(.037,.002,.037),"e2bd74")


func reset() -> void:
	_recitation = 0.
	_candidates.clear()
	model.set_state(_game.book.pyre.stage)


func focus() -> bool:
	var eye: Camera3D = _game.eyes
	var at := CENTER+Vector3.UP*.43
	var d := at-eye.global_position
	return d.length() < 3.2 and -eye.global_basis.z.dot(d.normalized()) > .927 and _game._visible_from_here(at)


func label() -> String:
	var book = _game.book
	if not book.archive.has("firepit"):
		return "Firepit   ·   Read the instructions on the nearby table"
	if book.pyre.stage == 3:
		return "E   ·   Burn cursed objects"
	return "E   ·   Firepit   ·   "+VERBS[book.pyre.stage]


func interact() -> void:
	if not focus():
		return
	var book = _game.book
	if not book.archive.has("firepit") or book.archive.unread("firepit"):
		_game.notify("Read the sheet on the table beside the firepit.")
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
	if _game.mode != "firepit" or not focus():
		return
	var book = _game.book
	match command:
		"pyre_advance":
			if not book.tend_pyre():
				return
			model.set_state(book.pyre.stage)
			if book.pyre.stage < 3:
				_game.play("stone1" if book.pyre.stage == 1 else "ignite",-4,.91)
				return
			_game.back()
			recite(CENTER)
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
					_game.notify(BANKS[id.y]+" taper burned   ·   Set a white candle in its place")
				return
			if id.x == JAR:
				if book.burn_jar(id.y):
					_game.back()
					model.consume()
					_game.play("ignite",-3,.8)
					_game.notify("Jar reduced to ash   ·   Bless the "+ROOTS[id.y].to_lower()+" tree with St. Michael’s prayer",4.)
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
	if not _game or _game.mode not in ["walk","firepit"]:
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
	var book = _game.book
	var stage: int = book.pyre.stage
	if stage == 3:
		_burn_menu(hud)
		return
	var known: bool = book.rites.known.has("michael")
	var prayer := stage == 2 and known
	var height := 674. if prayer else 514.
	var p: Vector2 = hud._window("A Fire for Cursed Things",804,height)
	var mid := p.x+402.
	var counts := [book.restore.stock[0]+int(book.pyre.donated_wood),book.rites.ward_flasks()+int(book.pyre.donated_oil),int(known)]
	var labels := ["Lumber","Consecrated olive oil","St. Michael"]
	for i in 3:
		var x := mid+241.*(i-1)
		var tint: Color = hud.VERDIGRIS if stage > i else hud.GOLD if stage == i else hud.MUTED
		hud.draw_rect(Rect2(x-116,p.y+120,232,118),Color("192327"))
		hud.draw_rect(Rect2(x-116,p.y+120,232,118),tint,false)
		if i == 1:
			hud.shrine_menu.supply_icon(hud,"olive_oil",Vector2(x,p.y+152),46)
		else:
			hud._icon("Lumber" if i == 0 else "journal",Vector2(x,p.y+152),44,tint)
		hud._center(labels[i],x,p.y+199,208,19,hud.IVORY,hud.serif)
		var note := "Ready" if counts[i] else "Missing"
		if i < 2:
			note = "%d available" % counts[i]
		hud._center("Complete" if stage > i else note,x,p.y+222,211,15,tint)
	if prayer:
		var lines := str(book.archive.find("michael").body).split("\n",false)
		for i in lines.size():
			hud._center(lines[i],mid,p.y+280+i*25,712,20,hud.IVORY,hud.serif)
	else:
		var steps := ["Lay one measure of lumber in the ring.","Light the wood with one flask of consecrated oil.","Find the prayer on the Vestry dresser."]
		var hints := ["Reclaim lumber at the workbench or order it through the Warden.","Consecrate olive oil at the trailer shrine.","The third brass key opens the Vestry."]
		hud._center(steps[stage],mid,p.y+305,711,24,hud.IVORY,hud.serif)
		if book.needs_bundle():
			hints[stage] = "Ask the Warden for fire supplies in the supply pouch."
		hud._center(hints[stage],mid,p.y+344,711,17,hud.GOLD)
	hud._rule(p.x+46,p.y+height-122,712)
	hud._button(Rect2(mid-272,p.y+height-94,192,49),"Leave","back")
	hud._button(Rect2(mid-62,p.y+height-94,334,49),VERBS[stage],"pyre_advance",-1,counts[stage]>0,true)


func _burn_menu(hud) -> void:
	var book = _game.book
	var p: Vector2 = hud._window("The consecrated fire",724,494)
	var mid := p.x+362
	if _candidates.is_empty():
		hud._badge("lamp",Vector2(mid,p.y+201),53,hud.GOLD)
		hud._center("Bring a root jar, black candle or spent tapers.",mid,p.y+307,621,23,hud.IVORY,hud.serif)
		hud._center("Untie sacks before burning their contents.",mid,p.y+344,621,17,hud.GOLD)
		hud._button(Rect2(mid-120,p.y+394,240,50),"Leave","back")
		return
	var id := _candidates[_index]
	var icon := "lamp"
	var title: String
	var source: String
	var hint: String
	match id.x:
		JAR:
			title = ROOTS[id.y]+" root jar"
			source = "Witchcraft jar"
			hint = "Bless the tree after the glass has melted."
		VIGIL:
			title = BANKS[id.y]+" black taper"
			source = "Western Ossuary"
			hint = "Return a white candle to this socket after the wax burns away."
		_:
			icon = book.kind(id)
			title = "Black candle" if icon == "Candle" else "Spent black tapers"
			source = "In hand" if book.hand == id else "Bag slot %d" % (book.cargo.find(id)+1)
			hint = "Burning destroys this item permanently. You forgo %d gold." % book.value(id)
	hud._badge(icon,Vector2(mid,p.y+181),53,hud.GOLD)
	hud._center(title,mid,p.y+268,430,25,hud.IVORY,hud.serif)
	hud._center("%s    ·    %d / %d" % [source,_index+1,_candidates.size()],mid,p.y+301,480,17,hud.GOLD)
	if _candidates.size() > 1:
		hud._button(Rect2(p.x+55,p.y+168,152,44),"Previous","pyre_prev")
		hud._button(Rect2(p.x+517,p.y+168,152,44),"Next","pyre_next")
	hud._center(hint,mid,p.y+356,625,18,hud.PAPER)
	hud._button(Rect2(mid-273,p.y+395,220,51),"Keep it","back")
	hud._button(Rect2(mid-35,p.y+395,308,51),"Burn in the fire","pyre_burn",-1,true,true)
