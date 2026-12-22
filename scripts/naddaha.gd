extends Node3D
## Physical events in the east gallery. All irreversible transitions go
## through the ledger. Transient motion, the song and camera are local.
const Models := preload("res://scripts/nile_models.gd")
const Plan := preload("res://scripts/crypt_plan.gd")
const POUR := Vector3(19.2,-11.87,49.45)
const DRAIN := Vector3(21.45,-11.94,49.24)
const HAUL := Vector3(20.24,-11.88,49.32)
const FUNERAL := Vector3(0,-11.55,55.38)
const PULLEY := Vector3(20.24,-11.6,50.74)
const BED := Vector3(20.24,-14.59,51.08)
const BIER := Vector3(0,-11.415,54.25)
const HEARING := 2.7
const LURE_TIME := 7.
const FALL_TIME := 2.3
const CONTACT := .10
const STRIKE := .58
const DRAIN_TIME := 2.6
const RITES_TIME := 2.6
const RELEASE_TIME := 5.8

var _game
var _song := AudioStreamPlayer.new()
var _overlay := Control.new()
var _spirit: Node3D
var _face: MeshInstance3D
var _camera: Camera3D
var _shot := 0.
var _hit := false
var _bag: Node3D
var _rope: MeshInstance3D
var _stream: MeshInstance3D
var _seals: Array[MeshInstance3D] = []
var _time := 0.
var _exposure := 0.
var _plunge := 0.
var _aim := Vector3.ZERO
var _purity := 0.
var _empty := 0.
var _hoist := 0.
var _rite := 0.
var _release := 0.
var _active := false
var _holding := false


func setup(game) -> void:
	_game = game
	name = "Cistern"
	add_child(_song)
	var canvas := CanvasLayer.new()
	canvas.layer = 2
	add_child(canvas)
	canvas.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw)
	reset()


func _build() -> void:
	_spirit = Models.apparition()
	add_child(_spirit)
	_face = Models.drowned()
	_face.hide()
	add_child(_face)
	_bag = Models.shroud()
	add_child(_bag)
	_rope = Models.line(self,PULLEY-Vector3.UP,PULLEY,.028,Color("72563a"))
	_stream = Models.line(self,Vector3(19.2,-13.26,50.25),Vector3(19.2,-12.315,50.25),.042,Color("afe4eee5"))
	for i in 7:
		var loop := TorusMesh.new()
		loop.inner_radius = .307
		loop.outer_radius = .327
		loop.rings = 24
		loop.ring_segments = 5
		var seal := MeshInstance3D.new()
		seal.mesh = loop
		var light := StandardMaterial3D.new()
		light.albedo_color = Color("f5cf84")
		light.emission_enabled = true
		light.emission = light.albedo_color
		light.emission_energy_multiplier = 2.
		seal.material_override = light
		seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seal.hide()
		add_child(seal)
		_seals.append(seal)
	_song.stream = Models.song()


func reset() -> void:
	if striking():
		_game.eyes.show()
		_game.eyes.make_current()
		_camera.queue_free()
		_camera = null
		_face.hide()
	_shot = 0.
	_hit = false
	_active = false
	_holding = false
	_exposure = 0.
	_plunge = 0.
	_rite = 0.
	_release = 0.
	_song.stop()
	_overlay.hide()
	hide()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_E and not event.echo:
		_holding = event.pressed and _active and _game.mode == "walk"
		if not _holding:
			_rite = 0.


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_holding = false
		_rite = 0.


func _process(_delta: float) -> void:
	if not _active:
		return
	var walking: bool = _game.mode == "walk" and _game.catacombs._gate < 0
	_overlay.visible = walking and not striking() and (_plunge > 0. or _rite > 0. or hauling())
	_song.stream_paused = not walking or _game.muted or _game.book.nile.ears
	if not walking:
		_holding = false
		_rite = 0.


func compelled() -> bool:
	return _exposure >= LURE_TIME and not _game.book.nile.ears


func striking() -> bool:
	return is_instance_valid(_camera)


func _strike() -> void:
	# The full fall remains rescuable. Only the fatal instant cuts away
	# to the submerged view, isolated beneath the cistern floor.
	_song.stop()
	_spirit.hide()
	_overlay.hide()
	_game._release_actions()
	_game.player.velocity = Vector3.ZERO
	_camera = Camera3D.new()
	_camera.position = BED+Vector3.DOWN*5.
	_camera.environment = _game.eyes.environment
	_camera.near = .018
	_camera.far = 1.4
	_camera.fov = 45.
	add_child(_camera)
	_game.eyes.hide()
	_camera.make_current()
	_face.show()
	_frame()
	_camera.reset_physics_interpolation()
	_face.reset_physics_interpolation()


func _frame() -> void:
	var surge := minf(1.,_shot/CONTACT)
	var drift := smoothstep(CONTACT,STRIKE,_shot)
	var gasp := smoothstep(.011,CONTACT+.07,_shot)
	# Her head breaks upwards into view. The open mouth stays below the
	# eyeline even as the current slowly rolls her past the lens.
	_face.position = _camera.position+Vector3(.058*(1.-surge),lerpf(-.29,.032,surge)+.011*drift,lerpf(-.71,-.371,surge)+.013*drift)
	_face.rotation = Vector3(lerpf(-.44,.045,surge),.17*(1.-surge),lerpf(.49,-.112,surge)+.155*drift)
	_face.material_override.set_shader_parameter("cry",gasp)
	if not _hit and _shot >= CONTACT:
		_hit = true
		_game.scare.hit("naddaha")


func hauling() -> bool:
	return _game.book.nile.hauling


func guide(wish: Vector3, delta: float) -> Vector3:
	if not _game.catacombs.inside():
		return wish
	if hauling():
		return Vector3.ZERO if _hoist < 1. and _active else wish.limit_length(1.4)
	if not compelled():
		return wish
	var player: CharacterBody3D = _game.player
	var toward := player.position.direction_to(_aim)
	player.rotation.y = lerp_angle(player.rotation.y,atan2(-toward.x,-toward.z),minf(1.,delta*4.8))
	_game.eyes.rotation.x = move_toward(_game.eyes.rotation.x,-.86 if _plunge > 0. else -.34,delta*1.6)
	return Vector3.ZERO if _plunge > 0. else toward*1.65


# Cross the rail with the camera only. The body stays on the navigable
# side, so breaking the song with cotton always leaves a safe place to stand.
func apply_camera() -> void:
	if _plunge <= 0. or not _active or not compelled() or striking():
		return
	var player: CharacterBody3D = _game.player
	var progress := smoothstep(0.,1.84,_plunge)
	var offset := (_aim-player.position)*progress
	offset.y = .47*sin(PI*progress) - 2.45*smoothstep(.44,1.,progress)
	_game.eyes.position += player.basis.inverse()*offset


func _sing(delta: float) -> bool:
	var position3: Vector3 = _game.player.position
	var here := Vector2(position3.x,position3.z)
	# Neither pump intrudes into this narrow band. The shortest segment
	# to the rectangular rail is clear from every point that can hear her.
	var lip := here.clamp(Plan.BASIN.position,Plan.BASIN.end)
	var distance := here.distance_to(lip)
	if _game.book.nile.ears or _game.book.nile.drained or distance > HEARING:
		_song.stop()
		_exposure = 0.
		_plunge = 0.
		return false
	if not _song.playing and not _game.muted:
		_song.play()
	_exposure = minf(LURE_TIME,_exposure+delta)
	_song.volume_db = -18.+11.*(_exposure/LURE_TIME)-5.*smoothstep(.8,HEARING,distance)
	if not compelled():
		return false
	# Approach the nearest edge or corner. Keep the aim well inside the
	# water so that the eye passes the width of the stone lip on the fall.
	var destination := lip.clamp(Plan.BASIN.position+Vector2.ONE,Plan.BASIN.end-Vector2.ONE)
	_aim = Vector3(destination.x,position3.y,destination.y)
	if distance <= .55 or _plunge > 0.:
		_plunge += delta
		if _plunge >= FALL_TIME:
			_strike()
			return true
	return false


func _focus_at(point: Vector3, radius: float) -> bool:
	var eye: Vector3 = _game.eyes.global_position
	var forward: Vector3 = -_game.eyes.global_basis.z
	var depth := forward.dot(point-eye)
	return depth > 0. and depth < 2.65 and (eye+forward*depth).distance_to(point) <= radius and _game._visible_from_here(point.move_toward(eye,.19))


func focus() -> String:
	if not _game.catacombs.inside() or _game.catacombs._gate >= 0 or compelled():
		return ""
	var book = _game.book
	var nile = book.nile
	if nile.released or not book.informed("cotton"):
		return ""
	if nile.hauling or nile.hauled:
		if _focus_at(FUNERAL,.64) or _focus_at(BIER,.59):
			if nile.hauling:
				return "lay"
			if book.informed("funeral"):
				return "funeral"
		return ""
	if not nile.ears:
		return ""
	if nile.mixed and book.informed("water") and book.rites.marks.has("bowl") and _focus_at(POUR,.47):
		return "pour"
	if nile.purified and not nile.drained and _focus_at(DRAIN,.47):
		return "drain"
	if nile.drained and _empty >= 1. and _game.robots.held < 0 and book.hand.x < 0 and _focus_at(HAUL,.4):
		return "haul"
	return ""


func label(action: String) -> String:
	match action:
		"pour": return "E   ·   Pour"
		"drain": return "E   ·   Turn"
		"haul": return "E   ·   Haul"
		"lay": return "E   ·   Lay down"
		"funeral": return "Hold E   ·   Recite"
	return ""


func interact(action: String) -> void:
	if action == "" or action != focus():
		return
	var book = _game.book
	match action:
		"pour":
			if book.pour_bowl():
				_game.gear.action("give")
				_game.play("tin2",-9,.83)

		"drain":
			if book.drain_cistern():
				_game.gear.action("turn")
				_game.play("creak",-2,.71)

		"haul":
			if book.haul_bag():
				_game.gear.action("lift")
				_game.play("creak",-3,.58)
				_hoist = 0.
		"lay":
			if book.place_bag():
				_game.gear.action("set")
				_game.play("stone1",-3,.68)

		"funeral":
			# A tap alone never performs the rites. Looking away or
			# releasing E cancels the gesture without consuming anything.
			if _holding:
				_rite = .001


func _funeral(delta: float) -> void:
	if _rite <= 0.:
		return
	if not _holding or focus() != "funeral" or _game.mode != "walk":
		_rite = 0.
		return
	_rite += delta
	if _rite >= RITES_TIME:
		_rite = 0.
		if _game.book.funeral_rites():
			_release = RELEASE_TIME
			_game.play("tin2",-7,.65)
			_game.toast = ""


# Only the live transition speaks. The permanent release flag also exists
# when a completed game loads and when the player comes back to the chapel.
func farewell() -> Dictionary:
	if _release <= 0.:
		return {}
	return _game.book.archive.find(_game.book.nile.PAGES.funeral).get("after_rite",{})


func _figure(player: Vector3) -> void:
	var nile = _game.book.nile
	_spirit.hide()
	if nile.released and _release <= 0.:
		return
	var at := Vector3(20.2+.69*sin(.62*_time),-13.03+.068*sin(1.7*_time),53.75+.92*cos(.75*_time))
	if nile.released:
		at = BIER+Vector3.UP*(.1+1.22*(1.-_release/RELEASE_TIME))
	elif nile.hauled:
		at = BIER+Vector3.UP*.1
	elif nile.drained:
		at.y -= .38
	if at.distance_to(player) > 18.:
		return
	# Her voice travels across the ward. Her feet, sleeves and head all
	# remain outside both the moving cone and the halo of the lantern.
	for height: float in [.27,1.,1.67]:
		if _game.spirits.protects(at+Vector3.UP*height,.93):
			return
	_spirit.position = at
	_spirit.rotation.y = atan2(player.x-at.x,player.z-at.z)
	_spirit.scale = Vector3.ONE*(smoothstep(0.,1.45,_release) if nile.released else 1.)
	_spirit.show()


func _canvas(delta: float) -> void:
	var nile = _game.book.nile
	if nile.hauling:
		_hoist = minf(1.,_hoist+delta/1.65)
	_bag.visible = nile.drained and (not nile.released or _release > 0.)
	_rope.visible = _bag.visible and not nile.hauled and _hoist < .68
	var upper := BED+Vector3.UP*3.12
	var raised := BED.lerp(upper,smoothstep(0.,.68,_hoist))
	if _rope.visible:
		_rope.position = (PULLEY+raised)*.5
		_rope.scale.y = PULLEY.y-raised.y
	if not _bag.visible:
		return
	_bag.rotation = Vector3.ZERO
	_bag.scale = Vector3.ONE
	if nile.hauled:
		_bag.position = BIER
		if nile.released:
			_bag.scale *= smoothstep(.5,2.6,_release)
	elif nile.hauling:
		var player: CharacterBody3D = _game.player
		var sway := minf(1.,player.velocity.length())*sin(_time*5.)*.027
		var carried := player.to_global(Vector3(-.32,.58+sway,-.061))
		var lower := smoothstep(.68,1.,_hoist)
		_bag.position = raised.lerp(carried,lower)
		_bag.position.y += .43*sin(PI*lower)
		_bag.rotation.y = lerp_angle(0.,player.rotation.y,lower)
		_bag.rotation.x = .412*lower
	else:
		_bag.position = BED


func _bindings() -> void:
	for i in _seals.size():
		var ring := _seals[i]
		ring.visible = _rite > 0. or _release > 0.
		if not ring.visible:
			continue
		var opening := 1.-smoothstep(1.,RELEASE_TIME,_release) if _release > 0. else 0.
		var phase := TAU*i/_seals.size()+_time*(.75+opening)
		ring.rotation = Vector3(1.12,phase,.34*sin(phase))
		ring.position = BIER+Vector3(.21*cos(phase),.19+.052*i+.95*opening,.58*sin(phase))
		ring.scale = Vector3.ONE*(smoothstep(0.,1.,_release) if _release > 0. else smoothstep(.35*i,.35*i+.44,_rite))


func tick(delta: float) -> bool:
	if striking():
		_shot += delta
		_frame()
		if _shot >= STRIKE:
			_game.drown()
		return true
	if not _game.catacombs.inside():
		if _active:
			reset()
		return false
	var nile = _game.book.nile
	if not _active:
		if not _spirit:
			_build()
		_active = true
		_purity = float(nile.purified)
		_empty = float(nile.drained)
		_hoist = float(nile.hauling or nile.hauled)
		show()
	_time += delta
	if _release > 0.:
		_release = maxf(0.,_release-delta)
		if _release == 0. and _game.book.knots_untied():
			_game.notify("The temple stands reconsecrated.",5.)
	_funeral(delta)
	if _sing(delta):
		return true
	_purity = move_toward(_purity,float(nile.purified),delta/1.6)
	_empty = move_toward(_empty,float(nile.drained),delta/DRAIN_TIME)
	_stream.visible = _purity > 0. and _purity < 1.
	_figure(_game.player.position)
	_canvas(delta)
	_bindings()
	_game.catacombs._hall.cistern_state(_time,_purity,_empty,_hoist)
	_overlay.queue_redraw()
	return false


func _draw() -> void:
	var center := _overlay.size*.5
	var tint := Color("9edece")
	var title := ""
	var fraction := 0.
	if _rite > 0.:
		title = "Hold E"
		fraction = _rite/RITES_TIME
		tint = Color("f2cd91")
	elif hauling():
		if _hoist < 1.:
			title = "Hauling"
			fraction = _hoist
		else:
			title = "Q   ·   Set down"
	if title != "":
		var banner := Rect2(center.x-232.,center.y-145.,464.,44.)
		_overlay.draw_rect(banner,Color("080f15d9"))
		_overlay.draw_string(_game.hud.plain,banner.position+Vector2(0,28),title,HORIZONTAL_ALIGNMENT_CENTER,464,18,tint)
		_overlay.draw_rect(Rect2(banner.position+Vector2.DOWN*42.,Vector2(464.*fraction,2.)),tint)
	if _plunge > 0.:
		_overlay.draw_rect(Rect2(Vector2.ZERO,_overlay.size),Color(.012,.045,.065,smoothstep(1.43,2.06,_plunge)))
