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


func inside() -> bool:
	return _below


func unlocked() -> bool:
	# Sale exchanges the find for gold. The discovery still opens both gates.
	return _game.book.discovered(_key)


func reset() -> void:
	_gate = -1
	_below = false
	_veil.hide()
	_game.eyes.environment = _game.sky_world
	_game.moon.show()
	if _hall:
		_hall.hide()
		_hall.set_gas(false)


func room_name() -> String:
	var p: Vector3 = _game.player.position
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
	_time = 0.0
	_game._release_actions()
	_game._end_ping()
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
	_below = not _below
	_hall.visible = _below
	_game.moon.visible = not _below
	_game.eyes.environment = _dark if _below else _game.sky_world
	_place(_gate)


# Called after move_and_slide and before surface fall recovery. Surface jobs
# continue, but a footstep here must never push a piece of trash overhead.
func tick(delta: float) -> bool:
	if not _below and _gate < 0:
		return false
	_game.doors.tick(delta)
	_game.robots.tick(delta)
	_game.warden.tick(delta)
	_game._tick_ping(delta)
	_game.wait = maxf(0, _game.wait - delta)
	_game.station_order = false
	var use: bool = _game.tap
	_game._release_actions()
	if _gate >= 0:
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
	if _game.player.position.y < HEIGHT - 2:
		_place(0)
	var travel: float = _game._last_feet.distance_to(_game.player.position) if _game.player.is_on_floor() else 0.
	_game.gear.stride(travel / maxf(delta, .0001), delta)
	_game.footfall += travel
	if _game.footfall > 1.5:
		_game.footfall = 0.
		_game.play("stone%d" % randi_range(1,3), -6, randf_range(.75,.88))
	var active := focus()
	_game.focus_index = active
	_game.focus_kind = "catacombs" if active >= 0 else ""
	if use and active >= 0:
		interact(active)
	return true


func draw_map(hud) -> void:
	var p: Vector2 = hud._window("Catacombs", 850, 691)
	var origin := p + Vector2(265, 383)
	const SCALE := 19.0
	var stone := Color("354344")
	for side in [-1,1]:
		var center := origin + Vector2(side * 8.5, -9.2) * SCALE
		var flight := Rect2(center - Vector2(1.6,4.8) * SCALE, Vector2(3.2,9.6) * SCALE)
		hud.draw_rect(flight, stone)
		hud.draw_rect(flight, hud.RULE, false)
		for i in 20:
			var tread := center + Vector2(0, -.8 + i * .3) * SCALE
			hud.draw_line(tread - Vector2(27,0), tread + Vector2(27,0), hud.RULE)
		hud._icon("gate", center - Vector2(0,62), 32)
		hud._center("West" if side < 0 else "East", center.x, p.y + 108, 94, 15, hud.GOLD)
	var floor_rect := Rect2(origin + Vector2(-10.1,-5) * SCALE, Vector2(20.2,17.5) * SCALE)
	hud.draw_rect(floor_rect, stone)
	hud.draw_rect(floor_rect, hud.RULE, false)
	for side in [-1,1]:
		var bank := Rect2(origin + Vector2(-6.9 if side < 0 else 3.25,-.5) * SCALE, Vector2(3.65,9) * SCALE)
		hud.draw_rect(bank, hud.INK)
		hud.draw_rect(bank, hud.RULE, false)
		for j in 4:
			hud._icon("graves", bank.position + Vector2(35,23 + j * 42), 22, hud.MUTED)
	hud.draw_rect(Rect2(origin + Vector2(-.83,2.45) * SCALE, Vector2(1.66,3.1) * SCALE), hud.INK)
	hud._icon("wheel", origin + Vector2(0,Hall.WHEEL.z - 50) * SCALE, 26, hud.BRIGHT)
	var at := origin + Vector2(_game.player.position.x,_game.player.position.z - 50) * SCALE
	var tip := Vector2.UP.rotated(-_game.player.rotation.y)
	hud.draw_circle(at, 9, hud.INK)
	hud.draw_colored_polygon(PackedVector2Array([at + tip * 16, at + tip.rotated(2.35) * 10,
		at - tip * 4, at + tip.rotated(-2.35) * 10]), hud.VERDIGRIS)
	hud._label(room_name(), p.x + 515, p.y + 221, 309, 24, hud.IVORY, HORIZONTAL_ALIGNMENT_LEFT, hud.serif)
	for i in 3:
		var x := p.x + 535
		var y := p.y + 272 + i * 56
		hud._icon(["gate","graves","wheel"][i], Vector2(x,y), 32)
		hud._label(["Mausoleum stair","Burial vaults","Gas valve"][i], x + 35, y + 6, 220, 17)
