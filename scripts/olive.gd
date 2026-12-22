extends "res://scripts/orchard.gd"
## Split trunk, long silver blades and six low clusters on independent timers.
const SITE := preload("res://scripts/courtyard.gd").OLIVE
const TIPS := [
	Vector3(-1.94,1.64,-.22),Vector3(-1.36,1.31,1.22),Vector3(.37,1.84,1.87),
	Vector3(1.86,1.41,.68),Vector3(1.38,1.65,-1.34),Vector3(-.51,1.43,-1.88)
]


func point(i: int) -> Vector3:
	return SITE + TIPS[i]


func approach(i: int) -> Vector3:
	var toward := Vector3(TIPS[i].x,0,TIPS[i].z).normalized()
	return Vector3(point(i).x,.03,point(i).z) + toward * 1.35


func setup(game) -> void:
	_game = game
	name = "OliveTree"
	position = SITE
	_trunk_collision(game.grid)
	_grow()
	var drupe := SphereMesh.new()
	drupe.radius = .054
	drupe.height = .154
	drupe.radial_segments = 16
	drupe.rings = 8
	for i in TIPS.size():
		var cluster := MeshInstance3D.new()
		cluster.name = "Olives%d" % i
		cluster.position = TIPS[i]
		add_child(cluster)
		_ripe.append(cluster)
		for j in 3:
			var fruit_mesh := cluster if j == 0 else MeshInstance3D.new()
			if j:
				cluster.add_child(fruit_mesh)
				fruit_mesh.position = Vector3(.084 if j == 1 else -.081,.053,.026 if j == 1 else -.033)
			fruit_mesh.mesh = drupe
			fruit_mesh.rotation.z = [0.08,.45,-.34][j]
			var wax := StandardMaterial3D.new()
			wax.albedo_color = [Color("899533"),Color("483353"),Color("b2b64f")][j]
			wax.roughness = .28
			wax.rim_enabled = true
			wax.rim = .54
			fruit_mesh.material_override = wax
		var bud := MeshInstance3D.new()
		bud.mesh = drupe
		bud.scale = Vector3.ONE * .43
		bud.position = cluster.position + Vector3.UP*.05
		var green := StandardMaterial3D.new()
		green.albedo_color = Color("758642")
		bud.material_override = green
		_green.append(bud)
		add_child(bud)
	refresh()


func refresh() -> void:
	for i in _ripe.size():
		_ripe[i].visible = _game.book.rites.olive_time[i] <= 0.0
		_green[i].visible = not _ripe[i].visible


func _grow() -> void:
	_rng.seed = 317101
	_wood = _start(.94)
	_greenery = _start(.62)
	var fork := Vector3(-.11,1.22,.06)
	_limb([Vector3(0,-.05,0),Vector3(.08,.26,.04),Vector3(-.16,.74,.05),fork],
			[.49,.36,.30,.27],26)
	for i in 10:
		var ray := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/10)
		_limb([fork*.56,ray*.3+Vector3.UP*.22,ray*.59+Vector3.UP*.065,
			ray.rotated(Vector3.UP,.21)*_rng.randf_range(.9,1.42)-Vector3.UP*.034],[.10,.16,.087,.015],8)
	for i in TIPS.size():
		var low: Vector3 = TIPS[i]
		var tip := low + Vector3.UP*.32
		var radial := Vector3(low.x,0,low.z).normalized()
		var elbow := fork + radial*.51 + Vector3.UP*(.48+i%2*.3)
		var arch := radial*1.28 + Vector3.UP*(2.49+i%3*.2)
		_limb([fork,elbow,arch,arch.lerp(tip,.56)+Vector3.UP*.08,tip],
				[.16,.136,.083,.048,.018],12)
		_limb([tip,low+Vector3.UP*.136,low+Vector3.UP*.062],[.018,.01,.005],6)
		for side in [-1,1]:
			_spray(tip,radial.rotated(Vector3.UP,side*1.28)*.38+Vector3.UP*.03)
		for j in 5:
			var heading := radial.rotated(Vector3.UP,(j-2)*.42)
			var start := elbow if j%2 else arch
			var high := heading * _rng.randf_range(1.4,2.72) + Vector3.UP*_rng.randf_range(3.15,4.54)
			var bend := start.lerp(high,.59)+Vector3(-.16,.04,.17)
			_limb([start,bend,high],[.058,.034,.009],8)
			for k in 7:
				var stem := bend.lerp(high,k/6.0)
				var twig := heading.rotated(Vector3.UP,k*2.4)*_rng.randf_range(.42,.78)
				twig.y = _rng.randf_range(-.24,.49)
				_spray(stem,twig)
	var model := ArrayMesh.new()
	for batch in [_wood,_greenery]:
		batch.index()
		batch.commit(model)
	var trunk := MeshInstance3D.new()
	trunk.mesh = model
	add_child(trunk)
	_greenery = null
	_wood = null


func _spray(origin: Vector3, growth: Vector3) -> void:
	var bend := origin + growth*.52 + Vector3.UP*.065
	var tip := origin + growth
	_limb([origin,bend,tip],[.014,.009,.002],5)
	for j in 10:
		var t := j*.106
		var base := origin.lerp(bend,t*2.0) if t < .5 else bend.lerp(tip,t*2.0-1.0)
		for side in [-1,1]:
			var aim := growth.normalized().rotated(Vector3.UP,side*_rng.randf_range(.6,1.25))
			aim.y += _rng.randf_range(-.37,.36)
			var blade := aim.normalized()*_rng.randf_range(.15,.27)
			var across := Vector3.UP.cross(aim).normalized().rotated(aim.normalized(),j*.7)
			var silver := Color("405238").lerp(Color("c3cda5"),_rng.randf_range(.03,.91))
			_leaf(_greenery,base,base+blade,across*.028,silver)
