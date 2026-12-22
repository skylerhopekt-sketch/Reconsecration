extends Node3D
## The watchers walk after dusk. Each keeps to its own stretch of open ground.
## A ward follows both lights on the moving lantern, including the rear halo.
const POSTS := [Vector3(-3,1.24,9), Vector3(13,1.24,8), Vector3(0,1.24,28),
		Vector3(0,1.24,-11), Vector3(0,-11.76,48)]
const EDGE := .48
var _game
var _time := 0.0
var _watchers: Array[MeshInstance3D] = []


func setup(game) -> void:
	_game = game
	name = "NightWatch"
	var veil := _veil()
	for post in POSTS:
		var watcher := MeshInstance3D.new()
		watcher.mesh = veil
		watcher.position = post
		watcher.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(watcher)
		_watchers.append(watcher)
	reset()


func reset() -> void:
	_time = 0
	for i in _watchers.size():
		_watchers[i].position = POSTS[i]
		_watchers[i].hide()


func protects(at: Vector3, padding := 0.0) -> bool:
	if not _game.book.ward_lit:
		return false
	var glow: OmniLight3D = _game.lantern_glow
	if at.distance_to(glow.global_position) <= glow.omni_range + padding:
		return true
	var beam: SpotLight3D = _game.lamp
	var local := beam.to_local(at)
	# Use the actual spot cone. Padding keeps the folds clear of its edge.
	var angle := deg_to_rad(beam.spot_angle)
	return local.length() <= beam.spot_range + padding and (
		Vector2(local.x,local.y).length()*cos(angle) + local.z*sin(angle) <= padding)


func _clear(a: Vector3, b: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(a,b,1,[_game.player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func tick(delta: float, daylight: float) -> void:
	if daylight >= .28:
		if _time > 0:
			reset()
		return
	_time += delta
	var eye: Vector3 = _game.eyes.global_position
	for i in _watchers.size():
		var watcher := _watchers[i]
		var home: Vector3 = POSTS[i]
		var crypt := i == POSTS.size()-1
		if _game.level != 0 or crypt != _game.catacombs.inside() or eye.distance_to(home) > 24:
			watcher.hide()
			watcher.position = home
			continue
		var phase := _time*.41+i*1.61
		var current := watcher.position
		var goal := home + Vector3(sin(phase),0,cos(phase)) * 1.34
		var toward := Vector3(eye.x-current.x,0,eye.z-current.z)
		var length := toward.length()
		var near := length < 13 and _clear(current,eye)
		if near:
			goal = current + toward - toward.normalized()*1.12
			goal = home + (goal-home).limit_length(10.0)
		var step := current.move_toward(goal,delta*.82)
		step.y = home.y + .10*sin(phase*3.2)
		# A moving beam can sweep across an entire body in a single tick.
		# Fade out on contact and withdraw before allowing it to reappear.
		if protects(step,EDGE) or protects(current,EDGE):
			var away := -toward.normalized() if length > .01 else Vector3.BACK
			step = current + away * delta * 3.2
			if current.distance_to(home) > 13.0 or not _clear(current,step):
				step = home
			watcher.position = step
			watcher.hide()
			continue
		if not _clear(current,step):
			step = current
		watcher.position = step
		watcher.rotation.y = atan2(toward.x,toward.z)
		watcher.transparency = clampf(.12 + daylight*3.15 + .055*sin(phase*4),0,1)
		watcher.show()


func _veil() -> ArrayMesh:
	var cloth := StandardMaterial3D.new()
	cloth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloth.vertex_color_use_as_albedo = true
	cloth.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var batch := SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	batch.set_material(cloth)
	# Hood, mantle, trailing pleats. The hem thins into the air.
	var rings := [Vector3(.018,.72,.42),Vector3(.16,.61,.50),Vector3(.195,.36,.43),
		Vector3(.315,.22,.36),Vector3(.255,-.12,.24),Vector3(.35,-.57,.14),Vector3(.406,-1.02,0)]
	const SIDES := 32
	for row in rings.size():
		var band: Vector3 = rings[row]
		for k in SIDES:
			var a := TAU*k/SIDES
			var fold := sin(7*a+row*.23)
			var r := band.x*(1.0+fold*.115)
			var ink := Color("9abfc0").lerp(Color("e5fff5"),.4+fold*.37)
			if row in [1,2] and cos(a) > .57:
				ink = Color("142333")
			ink.a = band.z
			batch.set_color(ink.srgb_to_linear())
			batch.add_vertex(Vector3(sin(a)*r,band.y+fold*.019*row,cos(a)*r*.77-.009*row*row))
			if row > 0:
				var start := (row-1)*SIDES
				var j := start + (k+1)%SIDES
				for vertex in [start+k,j,j+SIDES,j+SIDES,start+k+SIDES,start+k]:
					batch.add_index(vertex)
	return batch.commit()
