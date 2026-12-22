extends Node3D
## Both family vaults open into the same hall. The crossing only skips the
## sealed part of each existing mausoleum. Below the gates the stairs, aisles
## and crossing are continuous, with their own collision under the graveyard.
const Hall := preload("res://scripts/catacomb_hall.gd")
const HEIGHT := -13.0
const GATES := [-8.5, 8.5]
const VALVE := 2
const CROSSING := .8
var _game
var _key := -1
var _below := false
var _gate := -1
var _time := 0.0
var _hall: Hall
var _dark := Environment.new()
var _veil := ColorRect.new()


func setup(game) -> void:
	_game = game
	for i in game.book.finds.size():
		if game.book.finds[i].id == "key":
			_key = i
			break
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	layer.add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.color = Color.BLACK
	_veil.hide()
	_dark.background_mode = Environment.BG_COLOR
	_dark.background_color = Color("07090b")
	_dark.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_dark.ambient_light_color = Color("8ca6b8")
	_dark.ambient_light_energy = .32
	_dark.fog_enabled = true
	_dark.fog_light_color = Color("576774")
	_dark.fog_light_energy = .25
	_dark.fog_density = .032
	_dark.ssao_enabled = true
	_dark.ssao_intensity = 2.6
	_dark.tonemap_mode = Environment.TONE_MAPPER_ACES
	_dark.glow_enabled = true
	_dark.glow_intensity = .25
	var plates := Hall.new()
	add_child(plates)
	plates.entrances(game.get_node("Architecture"), GATES)


func set_daylight(amount: float) -> void:
	_dark.ambient_light_energy = lerpf(.009,.32,amount)
	_dark.fog_light_energy = lerpf(.009,.25,amount)


func inside() -> bool:
	return _below


func unlocked() -> bool:
	# Sale exchanges the find for gold. The discovery still opens both gates.
	return _game.book.discovered(_key)


func reset() -> void:
	_gate = -1
	_below = false
	_game.lazarus.visit(false)
	_veil.hide()
	_game.eyes.environment = _game.sky_world
	_game.moon.show()
	if _hall:
		_hall.hide()
		_hall.set_gas(false)


func room_name() -> String:
	var p: Vector3 = _game.player.position
	var wing := Hall.Plan.zone(Vector2(p.x,-p.z-Hall.Plan.OFFSET))
	if wing:
		return Hall.Plan.WINGS[wing]
	if p.z < 45:
		return "West stair" if p.x < 0 else "East stair"
	if p.z < 49.5:
		return "North arcade"
	if p.z > 58.5:
		return "South arcade"
	if absf(p.x) < 3.25:
		return "Burial chapel"
	return "West vaults" if p.x < 0 else "East vaults"


# Intersect the reticle with the actual opening. The outer plane sits a
# centimetre in front of the solid collision hull of the Blender model.
func focus() -> int:
	if _gate >= 0 or _game.level != 0:
		return -1
	var eye: Vector3 = _game.eyes.global_position
	var aim: Vector3 = -_game.eyes.global_basis.z
	if absf(aim.z) < .04:
		return -1
	if _below and aim.z > 0:
		var d := (Hall.WHEEL.z - .06 - eye.z) / aim.z
		var wheel := Hall.WHEEL + Vector3.UP * HEIGHT
		if d > 0 and d < 2.6 and (eye + aim * d).distance_to(wheel) < .46:
			return VALVE
		return -1
	if (aim.z > 0) == _below:
		return -1
	var distance := ((36.38 if _below else 36.015) - eye.z) / aim.z
	if distance < 0 or distance > 2.75:
		return -1
	var hit := eye + aim * distance
	var i := 0 if hit.x < 0 else 1
	var base := HEIGHT + 3.0 if _below else .45
	if absf(hit.x - GATES[i]) <= 1.06 and hit.y >= base and hit.y < base + 2.82 and _game._visible_from_here(hit):
		return i
	return -1


func label(index: int) -> String:
	if index == VALVE:
		return "Gas valve   ·   " + ("Extinguish lamps" if _hall.lit else "Light the vaults")
	if _below:
		return "Return to the graveyard   ·   " + ("West" if index == 0 else "East")
	if not unlocked():
		return "Mausoleum XVIII   ·   Grave Robber’s Key required"
	if not _game.book.ward_lit:
		return "Descend   ·   Apparitions hunt below, day and night   ·   G for ward"
	return "Mausoleum XVIII   ·   Descend to the catacombs"


func interact(index: int) -> void:
	if index < 0 or index != focus():
		return
	if index == VALVE:
		_hall.set_gas(not _hall.lit)
		_game.play("creak", -7, .79)
		return
	if not _below and not unlocked():
		_game.notify("Locked   ·   Grave Robber’s Key required")
		_game.play("tin2", -9, .63)
		return
	_gate = index
	_game.spirits.reset()
	_time = 0.0
	_game._release_actions()
	_game.player.velocity = Vector3.ZERO
	_game.dropoff = false
	_game.target = -1
	_game.target_slot = -1
	_game.loose.highlight(-1)
	_game.focus_kind = ""
	_game.focus_index = -1
	_game.play("door", -5, .72)
	_veil.modulate.a = 0
	_veil.show()


func _place(index: int) -> void:
	var player: CharacterBody3D = _game.player
	if _below:
		player.position = Vector3(GATES[index], HEIGHT + 3.03, 37.42)
		player.rotation.y = PI
		_game.eyes.rotation.x = -.18
	else:
		# Between the family vault's threshold and the last row of graves.
		player.position = Vector3(GATES[index], .03, 35.45)
		player.rotation.y = -PI / 2 if index == 0 else PI / 2
		_game.eyes.rotation.x = 0
	_game.area = _game.area_at(_game.plan())
	_game.last_goal = -1
	_game._last_feet = player.position
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func _cross() -> void:
	if not _hall:
		_hall = Hall.new()
		_hall.name = "Burial galleries"
		add_child(_hall)
		_hall.position.y = HEIGHT
		_hall.build(_game.get_node("Architecture"), GATES)
		# Preserve the hand-operated gas circuit. The ambient pools fade
		# with the sky just like the ones on the upper floors.
		for child in _hall.get_children():
			if child is Light3D:
				_game.register_day_light(child)
	_below = not _below
	_hall.visible = _below
	_game.moon.visible = not _below
	_game.eyes.environment = _dark if _below else _game.sky_world
	_game.lazarus.visit(_below)
	_place(_gate)


# During normal play the same hand, broom and bag controls work on both
# sides of the gate. Only the short descent masks input and movement.
func tick(delta: float) -> bool:
	if _gate >= 0:
		_game.doors.tick(delta)
		_game.robots.tick(delta)
		_game.warden.tick(delta)
		_game._tick_ping(delta)
		_game.wait = maxf(0, _game.wait - delta)
		_game._release_actions()
		var previous := _time
		_time += delta
		_game.player.velocity = Vector3.ZERO
		if previous < CROSSING * .5 and _time >= CROSSING * .5:
			_cross()
		_veil.modulate.a = smoothstep(0., .43, .5 - absf(_time / CROSSING - .5))
		if _time >= CROSSING:
			_gate = -1
			_veil.hide()
		return true
	if _below and _game.player.position.y < HEIGHT - 2:
		_place(0)
		return true
	return false


func draw_map(hud) -> void:
	const SCALE := 15.5
	var p: Vector2 = hud._window("Catacombs", 1040, 674)
	var origin := p + Vector2(520,131-36*SCALE)
	var stone := Color("354344")
	var player: Vector3 = _game.player.position
	var area := Hall.Plan.zone(Vector2(player.x,-player.z-Hall.Plan.OFFSET))
	for side in [-1,1]:
		var center := origin + Vector2(side*8.5,40.5)*SCALE
		var flight := Rect2(center-Vector2(1.6,4.5)*SCALE,Vector2(3.2,9)*SCALE)
		hud.draw_rect(flight,stone)
		hud.draw_rect(flight,hud.RULE,false)
		for i in 20:
			var tread := center+Vector2(0,-1.48+i*.3)*SCALE
			hud.draw_line(tread-Vector2(21,0),tread+Vector2(21,0),hud.RULE)
		hud._icon("gate",center-Vector2(0,48),31)
		hud._center("West stair" if side < 0 else "East stair",center.x,p.y+120,121,15,hud.GOLD)
	# Draw all three wings without a line across any open passage.
	var span := Vector2(Hall.Plan.LONG_WALL*2,Hall.Plan.SOUTH-Hall.Plan.NORTH)
	var floor_rect := Rect2(origin+Vector2(-Hall.Plan.LONG_WALL,Hall.Plan.NORTH)*SCALE,span*SCALE)
	hud.draw_rect(floor_rect,stone)
	hud.draw_rect(floor_rect,hud.RULE,false)
	for i in 3:
		var x: float = origin.x + [0.,-20.2,20.2][i]*SCALE
		var tint: Color = hud.VERDIGRIS if i == area else hud.PAPER
		hud._center(Hall.Plan.WINGS[i],x,p.y+246,190,22,tint,hud.serif)
		if i == area:
			hud._diamond(Vector2(x,p.y+259),3.6,tint)
	for wall: Rect2 in Hall.Plan.DIVIDERS+Hall.Plan.BANKS+Hall.Plan.TOMBS+Hall.Plan.PUMPS+[Hall.Plan.TOMB,Hall.Plan.WEST_TOMB,Hall.Plan.BASIN]:
		var rect := Rect2(origin+wall.position*SCALE,wall.size*SCALE)
		hud.draw_rect(rect,Color("163237") if wall == Hall.Plan.BASIN else hud.INK)
		hud.draw_rect(rect,hud.RULE,false)
		if wall in Hall.Plan.BANKS or wall in Hall.Plan.TOMBS:
			hud._icon("graves",rect.get_center(),23,hud.MUTED)
		if wall == Hall.Plan.BASIN:
			hud._icon("font",rect.get_center(),34,hud.VERDIGRIS)
	if _game.book.knows_lazarus():
		var vigil = _game.book.lazarus
		var colors := [Color("b95046"),hud.GOLD,hud.MUTED,hud.IVORY]
		for i in vigil.tapers.size():
			var socket: Vector3 = _game.lazarus.taper_point(i)
			var spot := origin+Vector2(socket.x,socket.z)*SCALE
			hud._diamond(spot,6.,hud.INK)
			hud._diamond(spot,4.,colors[vigil.tapers[i]])
		var altar := origin + Hall.Plan.WEST_TOMB.get_center()*SCALE
		hud._badge("altar",altar,11,hud.VERDIGRIS if vigil.prayed else hud.GOLD)
		var status := "Dimidium-Lazarus   ·   At rest"
		if not vigil.released:
			status = "Ossuary   ·   %d carried   ·   %d burned   ·   %d / 4 white flames   ·   %s" % [
				vigil.tapers.count(vigil.Stage.CARRIED),vigil.tapers.count(vigil.Stage.BURNED)+vigil.lit(),
				vigil.lit(),"Prayer said" if vigil.prayed else "Prayer pending"]
		hud._center(status,origin.x,p.y+564,920,16,hud.VERDIGRIS if vigil.released else hud.PAPER)
	hud._icon("wheel",origin+Vector2(0,Hall.WHEEL.z)*SCALE,25,hud.BRIGHT)
	for i in _game.book.robots:
		var robot: Vector3 = _game.robots.point(i)
		if robot.y < -5. and robot.z > 30. and i != _game.robots.held:
			hud._badge("robot",origin+Vector2(robot.x,robot.z)*SCALE,11,hud.VERDIGRIS)
	if _game.ping_time > 0:
		var mark: Vector3 = _game.ping_point()
		if mark.y < -5.0 and mark.z > 30.:
			hud._badge("survey",origin+Vector2(mark.x,mark.z)*SCALE,13,hud.BRIGHT)
	var at := origin+Vector2(player.x,player.z)*SCALE
	var tip := Vector2.UP.rotated(-_game.player.rotation.y)
	hud.draw_circle(at,9,hud.INK)
	hud.draw_colored_polygon(PackedVector2Array([at+tip*16,at+tip.rotated(2.35)*10,
		at-tip*4,at+tip.rotated(-2.35)*10]),hud.VERDIGRIS)
	hud._rule(p.x+50,p.y+574,940)
	hud._label(room_name(),p.x+54,p.y+626,241,24,hud.IVORY,HORIZONTAL_ALIGNMENT_LEFT,hud.serif)
	for i in 4:
		var x := p.x+324+i*178
		var y := p.y+618
		hud._icon(["gate","graves","wheel","font"][i],Vector2(x,y),28)
		hud._label(["Mausoleum","Burial vaults","Gas valve","Basin"][i],x+26,y+6,126,16)
