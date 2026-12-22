extends Node3D
## Pale watchers gather along the paths. Only the red-eyed pursuer can kill,
## and only by reaching the player on the same side of a portal.
const Levels := preload("res://scripts/levels.gd")
const POSTS := [Vector3(-3,1.24,9), Vector3(13,1.24,8), Vector3(0,1.24,28),
		Vector3(0,16.84,-11), Vector3(0,-11.76,48)]
const EDGE := .48
const GRACE := 4.0
const SPEED := 4.2
const CONTACT := .67
const DARK := .28
const OFFICE := Rect2(-23,4,4,10)
const SHELTER := "The dead walk outside. Turn right to the bed and press E to sleep until dawn."
const GATHER := "Apparitions gather. Sprint to shelter or press G to burn consecrated oil."
const HUNT := "An apparition gives chase. Hold Shift to outrun it."
enum { SAFE, COURT, ROOF, CRYPT }
var _game
var _time := 0.0
var _exposure := 0.0
var _zone: int = SAFE
var _warned := false
var _watchers: Array[MeshInstance3D] = []
var _attack := MeshInstance3D.new()
var _repath := 0.0
var _waypoint := Vector3.ZERO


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
	_attack.name = "Pursuer"
	_attack.mesh = veil
	_attack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_attack.scale = Vector3.ONE*1.19
	add_child(_attack)
	var ember := SphereMesh.new()
	ember.radius = .019
	ember.height = .043
	ember.radial_segments = 8
	ember.rings = 4
	var fire := StandardMaterial3D.new()
	fire.albedo_color = Color("ff6d44")
	fire.emission_enabled = true
	fire.emission = Color("ff3116")
	fire.emission_energy_multiplier = 3.5
	ember.material = fire
	for s: int in [-1,1]:
		var eye := MeshInstance3D.new()
		eye.mesh = ember
		eye.position = Vector3(.055*s,.475,.143)
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_attack.add_child(eye)
	reset()


func reset() -> void:
	_time = 0.0
	_zone = SAFE
	_warned = false
	_end_chase()
	for i in _watchers.size():
		_watchers[i].position = POSTS[i]
		_watchers[i].hide()


func _end_chase() -> void:
	_exposure = 0.0
	_attack.hide()
	_repath = 0.0
	if _game.toast in [SHELTER,GATHER,HUNT]:
		_game.toast = ""


func grace() -> float:
	return GRACE + 20.0*clampf(_game.book.progress(),0.,1.)


func striking() -> bool:
	return _attack.visible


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
	if a.is_equal_approx(b):
		return true
	var ray := PhysicsRayQueryParameters3D.create(a,b,1,[_game.player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _region(daylight: float) -> int:
	if _game.cellar.inside() or _game.catacombs._gate >= 0:
		return SAFE
	if _game.catacombs.inside():
		# Let the song, drowning and farewell play out without a second death.
		if _game.naddaha._exposure > 0.0 or _game.naddaha._release > 0.0:
			return SAFE
		return CRYPT
	if daylight >= DARK or _game.level == 1:
		return SAFE
	if _game.level == 2:
		return ROOF
	var feet: Vector3 = _game.player.global_position
	if feet.z <= 0.0 or OFFICE.has_point(Vector2(feet.x,feet.z)):
		return SAFE
	return COURT


func tick(delta: float, daylight: float) -> bool:
	if _game.book.ward_lit and _exposure > 0.0:
		_end_chase()
	if _game.mode != "walk":
		return false
	var zone := _region(daylight)
	if zone != _zone:
		reset()
		_zone = zone
	if zone == SAFE:
		var feet: Vector3 = _game.player.global_position
		var inside: bool = _game.level == 0 and feet.y >= 0.0 and OFFICE.has_point(Vector2(feet.x,feet.z))
		if not inside or daylight >= DARK:
			_warned = false
		elif not _warned and not _game.book.ward_lit and (_game.toast.is_empty() or _game.toast.begins_with("Turn right to the bed")):
			_game.notify(SHELTER,7.0)
			_warned = true
		return false
	_time += delta
	var quiet := grace()
	_patrol(delta,0.0 if zone == CRYPT else daylight,(quiet-GRACE)/20.0)
	if _game.book.ward_lit:
		return false
	if striking():
		return _pursue(delta)
	# The interval grows with restoration. Running speed and contact
	# distance remain fixed once a spirit takes form.
	var before := _exposure
	_exposure += delta
	if (before < quiet-GRACE and _exposure >= quiet-GRACE) or (before == 0.0 and quiet == GRACE):
		_game.notify(GATHER,GRACE)
		_game.play("creak",-8,.56)
	if _exposure < quiet or not _appear():
		return false
	_game.notify(HUNT,3.0)
	_game.play("stone2",-3,.48)
	return _pursue(minf(delta,_exposure-quiet))


func _appear() -> bool:
	var player: CharacterBody3D = _game.player
	var centre := player.global_position+Vector3.UP*1.24
	var motion := Vector3(player.velocity.x,0,player.velocity.z)
	# A running player gets an open escape route. A stationary player sees
	# the hood take shape in front of them whenever the room allows it.
	var direction := -motion.normalized() if motion.length() > .25 else -player.global_basis.z
	for gap: float in [4.6,3.2,1.85]:
		for angle: float in [0.0,.53,-.53,1.21,-1.21,1.7,-1.7,2.35,-2.35,PI]:
			var spot := centre+direction.rotated(Vector3.UP,angle)*gap
			if _zone == COURT and (spot.z<.2 or OFFICE.has_point(Vector2(spot.x,spot.z))):
				continue
			if not _clear(centre,spot):
				continue
			_attack.global_position = spot
			_attack.show()
			_attack.reset_physics_interpolation()
			return true
	return false


func _chase_goal(at: Vector3, target: Vector3, delta: float) -> Vector3:
	if _clear(at,target):
		_repath = 0.0
		return target
	# Use the same floor-aware paths as the guide when a wall interrupts
	# sight. Never teleport the spirit to the other side of an obstacle.
	_repath -= delta
	if _repath <= 0.0 or (at != _waypoint and at.distance_to(_waypoint) < .12):
		_repath = .34
		_waypoint = at
		var start: Vector2i = _game._nearest_cell(Levels.plan(at))
		var end: Vector2i = _game._nearest_cell(_game.plan())
		var grid: AStarGrid2D = _game.grid
		if not grid.region.has_point(start) or not grid.region.has_point(end):
			return at
		var route := grid.get_point_path(start,end)
		for i in range(mini(12,route.size()-1),-1,-1):
			var next := Levels.point(route[i],1.24)
			if _clear(at,next):
				_waypoint = next
				break
	return _waypoint


func _pursue(delta: float) -> bool:
	var target: Vector3 = _game.player.global_position+Vector3.UP*1.24
	var at := _attack.global_position
	var next := at.move_toward(_chase_goal(at,target,delta),SPEED*delta)
	if at != next and _clear(at,next):
		_attack.global_position = next
	var toward := target-_attack.global_position
	_attack.rotation.y = atan2(toward.x,toward.z)
	_attack.transparency = .035+.032*sin(_time*6.0)
	if toward.length() > CONTACT or not _clear(_attack.global_position,target):
		return false
	_game.play("creak",-1,.43)
	reset()
	_game._wake_after_death("An apparition claimed you. Burn consecrated oil to keep the dead at bay.")
	return true


func _patrol(delta: float, daylight: float, progress: float) -> void:
	var eye: Vector3 = _game.eyes.global_position
	for i in _watchers.size():
		var watcher := _watchers[i]
		var home: Vector3 = POSTS[i]
		var region := CRYPT if i == 4 else ROOF if i == 3 else COURT
		# Restored ground stays quiet for a larger part of each cycle.
		var absent := fposmod(_time+i*3.74,18.0) < progress*14.0
		if region != _zone or absent or eye.distance_to(home) > 24:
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
