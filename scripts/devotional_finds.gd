extends Node3D
## Site keys stay fixed when a prop moves. These are personal belongings,
## separate from the salvage totals and the Warden's cargo hold.
const SITES := [
	["nave", "light", Vector3(-1.03,.035,-3.62)],
	["gallery", "labor", Vector3(-13.25,5.635,-8.4)],
	["walk", "peace", Vector3(.32,.035,31.45)],
	["gate", "rock_salt", Vector3(2.25,.035,16.6)],
	["cistern", "rock_salt", Vector3(11.65,-12.96,47.7)],
	["tree", "sidr", Vector3(16.25,.035,10.2)],
	["graves", "sidr", Vector3(-1.4,.035,21.35)]
]
var _game
var models: Array[Node3D] = []


func _part(parent: Node3D, size: Vector3, offset: Vector3, color: String, shine := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	node.mesh = box
	node.position = offset
	var coat := StandardMaterial3D.new()
	coat.albedo_color = Color(color)
	coat.emission_enabled = shine
	coat.emission = Color(color)
	coat.emission_energy_multiplier = .62
	node.material_override = coat
	parent.add_child(node)
	return node


func setup(game) -> void:
	name = "PrayerLeaves"
	_game = game
	for site in SITES:
		var prop := Node3D.new()
		prop.name = site[0]
		add_child(prop)
		models.append(prop)
		prop.position = site[2]
		prop.rotation.y = -.35 + models.size()*.91
		match site[1]:
			"rock_salt":
				for j in 7:
					var size := .062+j*.009
					var chip := _part(prop,Vector3.ONE*size,Vector3(.105*cos(j),.036,.086*sin(j)),
						"e0b9a3" if j%2 else "ffe9db",j == 6)
					chip.rotation = Vector3(j*.61,j*.42,j*.18)
			"sidr":
				for j in 7:
					var leaf := _part(prop,Vector3(.11,.036,.245),Vector3(.055*(j-3),.02+j*.006,.025*abs(j-3)),
						"7e9953" if j%2 else "a3ae5c",j == 4)
					var shape := SphereMesh.new()
					shape.radius = .5
					shape.height = 1
					leaf.mesh = shape
					leaf.scale = Vector3(.11,.036,.245)
					leaf.rotation.y = -.26*(j-3)
				_part(prop,Vector3(.37,.035,.045),Vector3(0,.055,.115),"b98950")
			_:
				_part(prop,Vector3(.34,.028,.46),Vector3.ZERO,"642e24")
				_part(prop,Vector3(.318,.012,.438),Vector3(0,.019,0),"e8d5a1",true)
				for j in 5:
					_part(prop,Vector3(.204-.024*(j%3),.003,.008),Vector3(0,.026,.015+.033*j),"755337")
				_part(prop,Vector3(.022,.005,.135),Vector3(0,.027,-.106),"903e22")
				_part(prop,Vector3(.097,.006,.02),Vector3(0,.028,-.126),"903e22")
				_part(prop,Vector3(.037,.005,.137),Vector3(.111,.03,.217),"912722")
	refresh()


func refresh() -> void:
	for i in models.size():
		var site: Array = SITES[i]
		models[i].visible = not _game.book.rites.known.has(site[1]) and not _game.book.rites.collected.has(site[0])


func focus() -> int:
	var eye: Camera3D = _game.eyes
	for i in models.size():
		if not models[i].visible:
			continue
		var spot := models[i].position + Vector3.UP*.045
		var offset := spot-eye.global_position
		if offset.length_squared() > 7.84 or -eye.global_basis.z.dot(offset.normalized()) < .987:
			continue
		if _game._visible_from_here(spot):
			return i
	return -1


func label(i: int) -> String:
	var id: String = SITES[i][1]
	if _game.book.rites.PRAYERS.has(id):
		return "Learn   ·   " + str(_game.book.rites.PRAYERS[id].name)
	return "Gather   ·   " + str(_game.book.rites.SUPPLIES[id].name)


func take(i: int) -> void:
	if i != focus() or i < 0:
		return
	var id: String = SITES[i][1]
	if _game.book.rites.PRAYERS.has(id):
		if not _game.book.learn_prayer(id):
			return
		_game.notify("Journal   ·   %s   ·   P to read" % _game.book.rites.PRAYERS[id].name, 4.0)
		_game.play("ignite")
	elif _game.book.collect_supply(id,SITES[i][0]):
		_game.notify("Pouch   ·   " + str(_game.book.rites.SUPPLIES[id].name))
	else:
		_game.notify("Pouch full")
		return
	_game.gear.action("take")
	_game.play("paper1")
	refresh()
