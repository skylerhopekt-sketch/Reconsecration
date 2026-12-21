extends Node3D
## Reconsecration • The First Vigil
## Layout and navigation use the plan's coordinates, in metres, with north at +Y.
## Convert into Godot's Y-up coordinates only at the boundary of the 3D world.

const Ledger = preload("res://scripts/ledger.gd")
const Plan := preload("res://scripts/storage_plan.gd")
const REACH := 2.5
const STEP := 0.25
const START := Vector3(0, 0.03, -2)
const LAYOUT := "res://assets/layout.json"
const NO_PING := Vector2i(-1, -1)
const PING_SECONDS := 12.0
const RING_INTERVAL := 6.0

@onready var player: CharacterBody3D = $Player
@onready var eyes: Camera3D = $Player/Eyes
@onready var lamp: SpotLight3D = $Player/Eyes/Lamp
@onready var hud = $Canvas/HUD
@onready var ambience: AudioStreamPlayer = $Ambience
var save_path := Ledger.DEFAULT_SAVE
var book: Ledger
var layout: Dictionary
var piles: Array[Node3D] = []
var scatter: Array[Node3D] = []
var find_models: Array[Node3D] = []
var points: Array[Vector2] = []
var find_points: Array[Vector3] = []
var grid := AStarGrid2D.new()
var ping_id := NO_PING
var ping_time := 0.0
var ping_wait := 0.0
var pulse := MeshInstance3D.new()
var pulse_material := StandardMaterial3D.new()
var last_cell := Vector2i(-999, -999)
var last_goal := -1
var guide := Vector2.ZERO
var path := PackedVector2Array()
var guide_distance := 0.0
var sky_world := Environment.new()
var yard: AudioStreamPlayer
var voices: Array[AudioStreamPlayer] = []
var samples := {}
var voice := 0
var exterior := 0.0
var footfall := 0.0
var stride := 0
var wait := 0.0
# A short click survives until the next physics tick. Only broom strokes repeat.
var pressed_button := MOUSE_BUTTON_NONE
var held_button := MOUSE_BUTTON_NONE
var tap := false
var focus_kind := ""
var focus_index := -1
var station_order := false
var guide_warden := false
var delivery_requested := false
var target_slot := -1
var broom_equipped: bool:
	get:
		return book != null and book.equipped == Ledger.BROOM
var storage := preload("res://scripts/storage.gd").new()
var active_bin := -1
var doors := preload("res://scripts/doors.gd").new()
var lantern_glow := OmniLight3D.new()
var gear := preload("res://scripts/gear.gd").new()
var loose := preload("res://scripts/loose.gd").new()
var warden := preload("res://scripts/flight.gd").new()
var carried: MeshInstance3D
var flight_tween: Tween
var dropoff := false
var last_end := Vector2i.ZERO
var marker: OmniLight3D
var marker_fade := 0.0


func plan() -> Vector2:
	return Vector2(player.position.x, -player.position.z)


func world(p: Array) -> Vector3:
	return Vector3(float(p[0]), float(p[2]), -float(p[1]))


func area_at(p: Vector2) -> int:
	var x := absf(p.x)
	var east := p.x > 0.0
	if p.y < -18.0:
		if x > 8.5:
			return 14 if east else 13
		return 12
	if p.y < 0.0:
		return 11
	if x > 18.7 and p.y < 12.8:
		return 9 if east else 5
	if x > 19.95:
		return 7 if east else 2
	if x > 8.1:
		if p.y > 19.35:
			return 10 if east else 3
		if p.y < 15.65:
			return 8 if east else 4
		return 6 if east else 1
	if p.y >= 21.5:
		return 15
	return 0


func _geometry() -> void:
	grid.region = Rect2i(-136, -188, 273, 325)
	grid.cell_size = Vector2.ONE * STEP
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	var solids := Node3D.new()
	solids.name = "Boundaries"
	add_child(solids)
	for pair: Array in layout["boxes"]:
		var at := world(pair[0])
		var dimensions := world(pair[1]).abs()
		# A body per obstacle lets the physics broad phase skip distant graves.
		var body := StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = dimensions
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		body.position = at
		solids.add_child(body)
		if at.y + dimensions.y * .5 <= .025 or at.y - dimensions.y * .5 >= 1.8:
			continue
		var center := Vector2(at.x, -at.z)
		var margin := Vector2(dimensions.x, dimensions.z) * .5 + Vector2.ONE * .33
		var first := Vector2i(((center - margin) / STEP).ceil())
		var end := Vector2i(((center + margin) / STEP).floor()) + Vector2i.ONE
		var rect := Rect2i(first, end - first).intersection(grid.region)
		if rect.has_area():
			grid.fill_solid_region(rect, true)
	for p: Array in layout["piles"]:
		var point := Vector2(p[0], p[1])
		var i := points.size()
		points.append(point)
		# The Blender still life remains in the source. In play each piece
		# needs its own transform, hit test and persistent inventory bit.
		var still := $Architecture.find_child("Pile%02d" % i, true, false) as Node3D
		if still:
			still.hide()
		var lot := Node3D.new()
		add_child(lot)
		lot.name = "Salvage%02d" % i
		piles.append(lot)
		scatter.append($Architecture.find_child("Scatter%02d" % i, true, false) as Node3D)
	for i in range(book.finds.size()):
		var model := $Architecture.find_child("Find%02d" % i, true, false) as Node3D
		find_models.append(model)
		var place := points[int(book.finds[i]["pile"])]
		var mesh := model as MeshInstance3D
		find_points.append(mesh.to_global(mesh.get_aabb().get_center()) if mesh else Vector3(place.x, .15, -place.y))
	for i in range(points.size()):
		size_pile(i, false)


func _nearest_cell(p: Vector2) -> Vector2i:
	var base := Vector2i((p / STEP).round())
	for radius in range(10):
		var best := Vector2i.ZERO
		var distance := INF
		for x in range(-radius, radius + 1):
			for y in range(-radius, radius + 1):
				if maxi(absi(x), absi(y)) != radius:
					continue
				var cell := base + Vector2i(x, y)
				if grid.region.has_point(cell) and not grid.is_point_solid(cell):
					var d := (Vector2(cell) * STEP).distance_squared_to(p)
					if d < distance:
						distance = d
						best = cell
		if distance < INF:
			return best
	return base


func _make_pulse() -> void:
	# A thin brass circle marks the contact patch. Its mesh respects depth,
	# while the compass can lead the player around intervening architecture.
	var ring := TorusMesh.new()
	ring.inner_radius = .236
	ring.outer_radius = .248
	ring.rings = 48
	ring.ring_segments = 6
	pulse_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pulse_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pulse_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pulse_material.albedo_color = Color("ffcc76")
	pulse.name = "SurveyPulse"
	pulse.mesh = ring
	pulse.material_override = pulse_material
	pulse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pulse.hide()
	add_child(pulse)


func ping_point() -> Vector3:
	if ping_id == NO_PING:
		return Vector3.ZERO
	var bin := book.stored(ping_id)
	if bin >= 0:
		return storage.point(bin)
	return loose.spot(ping_id.x, ping_id.y)


func _ping_label() -> String:
	var bin := book.stored(ping_id)
	return storage.label(bin) if bin >= 0 else loose.label(ping_id.x, ping_id.y)


func _end_ping() -> void:
	ping_id = NO_PING
	ping_time = 0.0
	pulse.hide()


func _tick_ping(dt: float) -> void:
	ping_wait = maxf(0.0, ping_wait - dt)
	if ping_id == NO_PING:
		return
	ping_time -= dt
	if ping_time <= 0.0 or book.masks[ping_id.x] & (1 << ping_id.y):
		_end_ping()
		return
	var t := fmod((PING_SECONDS - ping_time) / 1.35, 1.0)
	if book.stored(ping_id) >= 0:
		pulse.hide() # The sight marker tracks the handle, even as the drawer slides.
		return
	pulse.position = loose.piece(ping_id.x, ping_id.y).position + Vector3.UP * .027
	pulse.scale = Vector3.ONE * (.92 + .86 * t)
	pulse_material.albedo_color.a = (.93 - .72 * t) * minf(1.0, ping_time * 2)
	pulse.show()


func buy_lantern() -> void:
	if book.lantern:
		sales = "Lantern owned"
	elif not near_warden() or not _in_range():
		sales = "Visit the Warden to buy the lantern"
	elif book.buy_lantern():
		sales = "Lantern lit"
		_sync_gear()
		play("ignite")
	else:
		sales = "Lantern   ·   Requires %d more gold" % (book.LANTERN_PRICE - book.gold)
	hud.queue_redraw()


func buy_bell() -> void:
	if book.bell:
		sales = "Survey Bell owned"
	elif not book.bell_unlocked():
		sales = "Survey Bell   ·   Available at 50% reconsecration"
	elif book.total_left() == 0:
		sales = "The temple is clean"
	elif not near_warden() or not _in_range():
		sales = "Visit the Warden to buy the Survey Bell"
	elif book.buy_bell():
		book.equip(Ledger.SURVEY_BELL)
		_sync_gear()
		sales = "Survey Bell equipped"
		play("sell", -3, 1.12)
	else:
		sales = "Survey Bell   ·   Requires %d more gold" % (book.BELL_PRICE - book.gold)
	if mode == "walk":
		notify(sales)
	hud.queue_redraw()


func silence_bell() -> void:
	_end_ping()
	gear.silence()
	for stream in voices:
		if stream.playing and stream.stream == samples.get("survey"):
			stream.stop()
	_guide()
	toast = ""


func ring_bell() -> void:
	if book.completed:
		notify("The temple is clean")
		return
	if not book.bell:
		notify("Survey Bell   ·   Buy at the Warden after 50% reconsecration")
		return
	if ping_wait > 0.0:
		notify("Survey Bell   ·   Ready in %d s" % ceili(ping_wait), .9)
		return
	var id := loose.nearest(plan())
	if id == NO_PING:
		notify(key_hint() if book.total_left() > 0 else "The temple is clean   ·   Deliver the last load")
		return
	ping_id = id
	ping_time = PING_SECONDS
	ping_wait = RING_INTERVAL
	delivery_requested = false
	_tick_ping(0.0)
	_guide()
	gear.ring()
	play("survey", -3)
	var p := ping_point()
	var room := area_at(Vector2(p.x, -p.z))
	notify("%s   ·   %s" % [_ping_label(), book.rooms[room]["name"]], 2.4)


func _guide() -> void:
	var p := plan()
	var full := book.trash + book.scrap >= book.capacity()
	guide_warden = delivery_requested or (ping_time <= 0.0 and (full or (book.price() > 0 and book.total_left() == 0)))
	var goal := -1
	var destination := p
	if guide_warden:
		goal = -2
		destination = warden_plan()
	elif ping_time > 0.0:
		goal = ping_id.x
		var spot := ping_point()
		destination = Vector2(spot.x, -spot.z)
	if goal == -1:
		guide = p
		guide_distance = 0.0
		path.clear()
		last_goal = -1
		return
	var cell := _nearest_cell(p)
	var end := _nearest_cell(destination)
	if goal != last_goal or cell != last_cell or end != last_end:
		last_cell = cell
		last_goal = goal
		last_end = end
		path = grid.get_point_path(cell, end)
	guide = destination
	guide_distance = p.distance_to(destination)
	if path.size() > 6 and not (guide_warden and dropoff):
		guide = path[6]
		guide_distance = p.distance_to(path[0]) + path[-1].distance_to(destination)
		for i in range(1, path.size()):
			guide_distance += path[i - 1].distance_to(path[i])


func _lighting() -> void:
	var sky := Sky.new()
	var colors := ProceduralSkyMaterial.new()
	colors.sky_top_color = Color("172745")
	colors.sky_horizon_color = Color("8495b3")
	colors.ground_horizon_color = Color("718298")
	colors.ground_bottom_color = Color("273349")
	colors.sky_curve = .27
	colors.sun_angle_max = 2.5
	sky.sky_material = colors
	sky_world.background_mode = Environment.BG_SKY
	sky_world.sky = sky
	sky_world.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky_world.ambient_light_color = Color("a2b8de")
	sky_world.ambient_light_energy = .36
	sky_world.ambient_light_sky_contribution = .12
	sky_world.tonemap_mode = Environment.TONE_MAPPER_ACES
	sky_world.tonemap_exposure = 1.12
	sky_world.ssao_enabled = true
	sky_world.ssao_radius = .72
	sky_world.ssao_intensity = 2.4
	sky_world.glow_enabled = true
	sky_world.glow_intensity = .14
	sky_world.glow_bloom = .005
	sky_world.fog_enabled = true
	sky_world.fog_density = .0032
	sky_world.fog_light_color = Color("7489ab")
	sky_world.fog_light_energy = .48
	eyes.environment = sky_world
	eyes.far = 240.0
	var moon := DirectionalLight3D.new()
	moon.name = "December"
	moon.rotation_degrees = Vector3(-31.0, 34.0, 0.0)
	moon.light_color = Color("adc8ff")
	moon.light_energy = .74
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 69.0
	add_child(moon)
	for light: Array in layout["lights"]:
		var c: Array = light[2]
		var practical := OmniLight3D.new()
		practical.position = world(light[1])
		practical.light_color = Color(float(c[0]), float(c[1]), float(c[2]))
		practical.light_energy = clampf(float(light[3]) / 65.0, .25, 7.5)
		practical.light_size = float(light[4])
		practical.omni_range = float(light[5])
		practical.distance_fade_enabled = true
		practical.distance_fade_begin = 26.0
		practical.distance_fade_length = 14.0
		add_child(practical)
	for source in [[-3, 6, 6.5], [3, 22, 7.2], [0, 28, 5], [-25, 20, 3], [25, 15, 3]]:
		var glow := OmniLight3D.new()
		glow.position = world(source)
		glow.light_color = Color("98baff")
		glow.omni_range = 11.0
		glow.light_energy = 2.6
		add_child(glow)
	marker = OmniLight3D.new()
	marker.light_color = Color("ffcc76")
	marker.omni_range = 1.8
	marker.visible = false
	add_child(marker)


func _audio() -> void:
	if AudioServer.get_driver_name() == "Dummy":
		return
	for key in ["room", "yard", "bell", "sell", "door", "ignite", "creak", "scrub1", "scrub2", "scrub3",
			"survey", "brush", "tin1", "tin2", "paper1", "paper2",
			"stone1", "stone2", "stone3", "carpet1", "carpet2", "carpet3", "gravel1", "gravel2", "gravel3"]:
		var file := "res://audio/%s.wav" % key
		if ResourceLoader.exists(file):
			samples[key] = load(file)
	yard = AudioStreamPlayer.new()
	add_child(yard)
	for stream in [ambience, yard]:
		var key := "room" if stream == ambience else "yard"
		if samples.has(key):
			var bed := samples[key] as AudioStreamWAV
			bed.loop_mode = AudioStreamWAV.LOOP_FORWARD
			if bed.loop_end <= 0:
				bed.loop_end = int(bed.get_length() * bed.mix_rate)
			stream.stream = bed
			stream.volume_db = -2 if stream == ambience else -80
			stream.play()
	for i in range(8):
		var slot := AudioStreamPlayer.new()
		voices.append(slot)
		add_child(slot)


func play(key: String, db: float = -2.0, pitch: float = 1.0) -> void:
	if muted or voices.is_empty() or not samples.has(key):
		return
	var slot := voices[voice]
	voice = (voice + 1) % voices.size()
	slot.stream = samples[key]
	slot.volume_db = db
	slot.pitch_scale = pitch
	slot.play()


func _exit_tree() -> void:
	if is_instance_valid(loose):
		loose.motion.flush()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for stream in voices:
		stream.stop()
		stream.stream = null
	for stream in [ambience, yard]:
		if is_instance_valid(stream):
			stream.stop()
			stream.stream = null
	samples.clear()


func size_pile(i: int, _animate: bool = true) -> void:
	piles[i].visible = book.left[i] > 0
	if scatter[i]:
		scatter[i].hide()

	var find_no := book.find_at(i)
	if find_no >= 0 and find_models[find_no]:
		find_models[find_no].visible = not book.discovered(find_no)


# The journal, map, shop and pause screens all share one return stack. In
# particular, inspecting or selling a find after the ending returns to the record.
var mode := "walk"
var history: Array[String] = []
var area := 0
var target := -1
var guide_angle := 0.0
var note_time := 6.0
var toast := ""
var toast_time := 0.0
var pickup := -1
var pickup_time := 0.0
var selected := 0
var muted := false
var sales := ""


func _ready() -> void:
	book = Ledger.new(save_path)
	book.load_game()
	layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	if layout["piles"].size() != book.left.size():
		push_error("The temple plan and vigil ledger have different pile counts.")
		return
	_geometry()
	add_child(doors)
	doors.setup(self)
	add_child(storage)
	storage.setup(self)
	add_child(loose)
	loose.setup(self)
	_make_pulse()
	eyes.add_child(gear)
	add_child(warden)
	warden.setup(self)
	lantern_glow.name = "LanternGlow"
	lantern_glow.light_color = Color("ffbf75")
	lantern_glow.light_energy = 1.15
	lantern_glow.omni_range = 4.8
	lantern_glow.light_size = .19
	lantern_glow.position = Vector3(-.27, -.33, -.19)
	eyes.add_child(lantern_glow)
	_sync_gear()
	if book.hand.x >= 0:
		_lift(book.hand.x, book.hand.y, false, true)
	_lighting()
	_audio()
	hud.game = self
	eyes.rotation.x = -.085
	open("walk")
	_guide()
	if book.completed:
		open("end")
	else:
		open("front")


func notify(message: String, seconds: float = 2.6) -> void:
	toast = message
	toast_time = seconds


func open(page: String) -> void:
	if page == "walk":
		history.clear()
	elif page == mode:
		back()
		return
	elif page in history:
		history.resize(history.find(page))
	else:
		history.append(mode)
	_show(page)


func _show(page: String) -> void:
	if mode == "storage" and page != "storage":
		storage.shut()
		active_bin = -1
	if page != "walk":
		loose.motion.flush()
	mode = page
	_release_actions()
	station_order = false
	player.velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mode == "walk" else Input.MOUSE_MODE_VISIBLE
	sales = ""
	if mode == "finds":
		if pickup >= 0:
			selected = pickup
		elif not book.discovered(selected):
			for i in range(book.finds.size()):
				if book.discovered(i) and not book.sold[i]:
					selected = i
					break
		pickup = -1
	hud.queue_redraw()


func back() -> void:
	if mode == "walk":
		open("pause")
	elif history.is_empty():
		open("walk")
	else:
		_show(history.pop_back())


func quit_game() -> void:
	get_tree().quit()


func restart() -> void:
	book.reset()
	storage.reset()
	active_bin = -1
	doors.reset()
	loose.reset()
	_end_ping()
	ping_wait = 0.0
	gear.stow_bell()
	loose.highlight(-1, -1)
	focus_kind = ""
	focus_index = -1
	delivery_requested = false
	_clear_hand()
	_sync_gear()
	warden.reset()
	dropoff = false
	last_goal = -1
	for i in range(points.size()):
		size_pile(i, false)
	player.position = START
	player.rotation = Vector3.ZERO
	eyes.rotation.x = -.085
	target = -1
	pickup = -1
	selected = 0
	toast = ""
	area = 0
	note_time = 6.0
	marker.visible = false
	open("walk")
	_guide()
	play("door")


func mute() -> void:
	muted = not muted
	if muted:
		for stream in voices:
			stream.stop()
	notify("Sound off" if muted else "Sound on")


func _release_actions() -> void:
	pressed_button = MOUSE_BUTTON_NONE
	held_button = MOUSE_BUTTON_NONE
	tap = false


func equip(index: int) -> void:
	if not book.can_equip(index):
		return
	_release_actions()
	if book.equip(index):
		_sync_gear()
		target = -1
		target_slot = -1
		loose.highlight(-1)
	if mode != "walk":
		open("walk")


func cycle_tool(direction: int) -> void:
	var choice := book.equipped
	for _step in range(3):
		choice = posmod(choice + direction, 3)
		if book.can_equip(choice):
			equip(choice)
			return


func toggle_lantern() -> void:
	if book.toggle_lantern():
		_sync_gear()
		play("ignite" if book.lantern_lit else "creak", -8, 1.12)
		if mode != "walk":
			open("walk")
	else:
		notify("Lantern available from the Warden   ·   %d gold" % book.LANTERN_PRICE, 1.25)


func toggle_guide() -> void:
	var compulsory := book.trash + book.scrap >= book.capacity() or (book.total_left() == 0 and book.price() > 0)
	_end_ping()
	if not compulsory:
		delivery_requested = not delivery_requested
	if mode != "walk":
		open("walk")
	_guide()
	notify("Compass   ·   Warden" if guide_warden else "Compass off", 1.25)


func order_station() -> void:
	if mode != "walk":
		open("walk")
	station_order = true


func _sync_gear() -> void:
	lamp.visible = book.lantern and book.lantern_lit
	lantern_glow.visible = lamp.visible
	if is_instance_valid(carried):
		carried.visible = book.equipped == Ledger.HAND
	gear.set_accessories(book.lantern, book.lantern_lit, book.equipped == Ledger.SURVEY_BELL)
	gear.equip(book.levels[0], book.levels[1], broom_equipped)
	gear.fill_ratio(float(book.trash + book.scrap) / book.capacity())


func warden_plan() -> Vector2:
	return Vector2(warden.position.x, -warden.position.z)


func near_warden() -> bool:
	return dropoff


func _visible_from_here(spot: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(eyes.global_position, spot, 1, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _in_range() -> bool:
	return not warden.moving and plan().distance_to(warden_plan()) <= book.warden_radius() and _visible_from_here(warden.global_position)


# World interactions are independent of the equipped item. A deliberate aim
# at a find or door wins over the Warden's proximity-based trading radius.
func _focus_interaction() -> void:
	focus_kind = ""
	focus_index = storage.focus()
	if focus_index >= 0:
		focus_kind = "storage"
		return
	var best := .977
	for i in range(find_points.size()):
		if not find_models[i] or not find_models[i].visible:
			continue
		var delta := find_points[i] - eyes.global_position
		if Vector2(delta.x, delta.z).length_squared() > REACH * REACH:
			continue
		var aim := -eyes.global_basis.z.dot(delta.normalized())
		if aim > best and _visible_from_here(find_points[i]):
			focus_kind = "find"
			focus_index = i
			best = aim
	if focus_index >= 0:
		return
	focus_index = doors.focus()
	if focus_index >= 0:
		focus_kind = "door"
	elif near_warden():
		focus_kind = "warden"


func interact() -> void:
	match focus_kind:
		"storage":
			active_bin = focus_index
			storage.show_bin(active_bin)
			open("storage")
			play("creak", -8.0, 1.28)
		"door":
			doors.interact(focus_index)
		"warden":
			if book.price() > 0:
				sell()
			else:
				open("tools")
		"find":
			if not book.exposed(focus_index):
				notify("Clear the loose pieces around this find to recover it.", 2.2)
				return
			if book.claim_find(focus_index):
				find_models[focus_index].hide()
				selected = focus_index
				pickup = focus_index
				pickup_time = 5.5
				toast = ""
				marker.visible = false
				play("ignite")
				focus_index = -1
				focus_kind = ""


func key_hint() -> String:
	var next := book.keys_held.count(true)
	return Plan.CLUES[next] if next < Plan.ORDER.size() else ""


func bin_key() -> int:
	var door := Plan.key_in(active_bin)
	return door if door >= 0 and not book.keys_held[door] else -1


func take_key() -> void:
	var key := bin_key()
	if mode != "storage" or key < 0 or not book.claim_key(active_bin):
		return
	storage.refresh_contents()
	sales = "%s key added to the ring." % book.door_name(key)
	play("ignite", -5.0)
	hud.queue_redraw()


func take_stored(id: Vector2i) -> void:
	if mode != "storage" or active_bin < 0 or book.stored(id) != active_bin:
		return
	var hits: Array[Vector2i] = [id]
	if _gather(hits, false):
		storage.refresh_contents()
		sales = "Taken   ·   " + loose.label(id.x, id.y)
	else:
		sales = "Your hand is full." if book.capacity() == 1 else "Your bag is full."
	hud.queue_redraw()


func deposit(id: Vector2i) -> void:
	if mode != "storage" or not book.cargo.has(id):
		return
	if book.deposit(active_bin, id):
		if book.hand.x < 0:
			_clear_hand()
		size_pile(id.x)
		gear.fill_ratio(float(book.cargo.size()) / book.capacity())
		storage.refresh_contents()
		sales = "Stored   ·   " + loose.label(id.x, id.y)
		play("paper1")
	elif book.bins[active_bin].size() >= Plan.CAPACITY:
		sales = "All eight spaces are occupied."
	else:
		sales = "Deliver this piece to the Warden."
	hud.queue_redraw()


func spill_bin() -> void:
	if mode != "storage" or active_bin < 0:
		return
	var count := loose.tip_out(active_bin)
	if count > 0:
		storage.refresh_contents()
		play("tin2", -5.0)
	sales = "Tipped onto floor   ·   %d" % count if book.bins[active_bin].is_empty() else "Clear some floor space first."
	hud.queue_redraw()


func prompt() -> String:
	if not book.save_ok:
		return "Save unavailable   ·   Keep this session open"
	match focus_kind:
		"storage":
			return "Search   ·   " + storage.label(focus_index)
		"door":
			if doors.locked(focus_index):
				return "Locked   ·   " + book.door_name(focus_index)
			return "Close doors" if doors.is_open(focus_index) else "Open doors"
		"find":
			var verb := "Recover" if book.exposed(focus_index) else "Examine"
			return "%s   ·   %s" % [verb, book.finds[focus_index]["name"]]
		"warden":
			if book.price() > 0:
				return "Warden   ·   Sell load for %d gold" % book.price()
			return "Warden   ·   Equipment and upgrades"
	if warden.moving and guide_warden:
		return "Warden in transit   ·   %s" % book.rooms[book.station]["name"]
	if target >= 0 and target_slot >= 0:
		return loose.label(target, target_slot)
	if ping_time > 0.0:
		return "%s   ·   %.1f m" % [_ping_label(), guide_distance]
	return ""


# The reticle chooses a real object. A shallow downward assist keeps pieces
# within reach at the player's feet. Each ray must clear the architecture.
func _candidates(brushing: bool, many: bool) -> Array[Vector2i]:
	var p := plan()
	var forward := Vector2(-sin(player.rotation.y), cos(player.rotation.y))
	var reach := book.reach() if brushing else REACH
	var ranked: Array = []
	var result: Array[Vector2i] = []
	# Pieces may be many rooms away from the site where they started.
	for body in loose.motion.nearby(p, reach + .3):
		var i := body.id.x
		var j := body.id.y
		if book.masks[i] & (1 << j):
			continue
		var angle := 34.0
		if brushing:
			angle = 35.0 + 4.0 * book.levels[0]
			if book.levels[0] >= 4 and i % 6 in [1, 4]:
				angle += 28.0
		var limit := cos(deg_to_rad(angle))
		var spot := loose.spot(i, j)
		var offset := Vector2(spot.x, -spot.z) - p
		var d := offset.length()
		if d > reach:
			continue
		var facing := forward.dot(offset.normalized())
		if d > .62 and facing < limit:
			continue
		var aim := -eyes.global_basis.z.dot((spot - eyes.global_position).normalized())
		if aim < .12 and (eyes.rotation.x > .1 or d > .8):
			continue
		# Exact aim takes priority even when objects are close together.
		var score := 1.0 - aim + .00035 * d
		ranked.append([score, i, j, spot])
	ranked.sort_custom(func(a, b): return a[0] < b[0])
	for entry: Array in ranked:
		if _visible_from_here(entry[3]):
			result.append(Vector2i(entry[1], entry[2]))
			if not many or result.size() >= book.power():
				break
	return result


func _pick() -> int:
	if book.equipped == Ledger.SURVEY_BELL:
		target_slot = -1
		return -1
	var hits := _candidates(broom_equipped, false)
	target_slot = -1 if hits.is_empty() else hits[0].y
	return -1 if hits.is_empty() else hits[0].x


func _clear_hand() -> void:
	if is_instance_valid(flight_tween):
		flight_tween.kill()
	if is_instance_valid(carried):
		carried.queue_free()
	carried = null


func _lift(i: int, slot: int, brushing: bool, resumed: bool = false) -> void:
	var source := loose.piece(i, slot)
	source.hide()
	var prop := MeshInstance3D.new()
	prop.mesh = source.mesh
	prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eyes.add_child(prop)
	prop.global_transform = source.global_transform
	if active_bin >= 0:
		prop.global_position = storage.point(active_bin)
	var tween := prop.create_tween().set_parallel()
	var time := .22 if brushing else .28
	var in_hand := book.levels[1] == 0
	var destination := Vector3(.32, -.235, -.56) if in_hand else Vector3(-.28, -.39, -.43)
	var factor := .18 / maxf(.12, prop.get_aabb().size.length()) if in_hand else .025
	if resumed:
		prop.position = destination
		prop.scale = Vector3.ONE * factor
		prop.rotation = Vector3(.14, -.66, -.26)
	tween.tween_property(prop, "position", destination, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(prop, "scale", Vector3.ONE * factor, time)
	tween.tween_property(prop, "rotation", Vector3(.14, -.66, -.26), time)
	if in_hand:
		_clear_hand()
		carried = prop
		carried.visible = book.equipped == Ledger.HAND
		flight_tween = tween
	else:
		tween.chain().tween_callback(prop.queue_free)


func collect(index: int) -> int:
	if index < 0:
		return 0
	var hits := _candidates(false, false)
	if hits.is_empty() or hits[0].x != index:
		return 0
	return _gather(hits, false)


func sweep(push: bool = true) -> int:
	if not broom_equipped or book.levels[0] <= 0:
		return 0
	if not push and book.trash + book.scrap >= book.capacity():
		return 0
	wait = .69 - .049 * book.levels[0]
	gear.swing(wait, push)
	var hits := _candidates(true, true)
	if push:
		play("brush", -2, randf_range(.96, 1.04))
		var forward := Vector2(-sin(player.rotation.y), cos(player.rotation.y))
		return loose.motion.push(hits, forward, book.levels[0])
	return _gather(hits, true)


func _gather(hits: Array[Vector2i], brushing: bool) -> int:
	var had_offer := book.bell_unlocked()
	var count := 0
	for hit in hits:
		var i := hit.x
		if book.clean(i, hit.y) == 0:
			break
		loose.motion.remove(hit)
		count += 1
		if hit == ping_id:
			_end_ping()
		_lift(i, hit.y, brushing)
		size_pile(i)
		if book.left[i] == 0:
			var found := book.find_at(i)
			if found >= 0:
				notify("Uncovered   ·   " + str(book.finds[found]["name"]), 3.5)
				marker.position = find_points[found] + Vector3.UP * .38
				marker.visible = true
				marker_fade = .82
				play("ignite")
	if count == 0:
		return 0
	note_time = 0.0
	gear.fill_ratio(float(book.trash + book.scrap) / book.capacity())
	play("scrub%d" % randi_range(1, 3), -2, randf_range(.92, 1.09))
	if book.total_left() == 0:
		notify("100% reconsecrated   ·   Deliver the last load", 5)
		play("bell")
	elif not had_offer and book.bell_unlocked():
		notify("Survey Bell available at the Warden   ·   %d gold" % book.BELL_PRICE, 5)
		play("bell")
	elif count > 1:
		notify("%d pieces swept" % count, .65)
	if mode == "walk":
		target = _pick()
	return count


func sell() -> void:
	if book.price() == 0:
		notify("Nothing to deliver")
		return
	if warden.moving:
		notify("Trading resumes at %s" % book.rooms[book.station]["name"])
		return
	if not _in_range():
		_end_ping()
		delivery_requested = true
		notify("Follow the gold arrow to Warden")
		return
	var gain := book.sell()
	delivery_requested = false
	warden.paid()
	if is_instance_valid(carried):
		flight_tween.kill()
		carried.show()
		carried.reparent(self, true)
		var tween := carried.create_tween().set_parallel()
		tween.tween_property(carried, "global_position", warden.global_position, .29)
		tween.tween_property(carried, "scale", Vector3.ONE * .02, .29)
		tween.chain().tween_callback(carried.queue_free)
		carried = null
	gear.fill_ratio(0.0)
	notify("+%d gold" % gain)
	if book.levels[1] < 2 and book.gold >= book.cost(1):
		notify("+%d gold   ·   Bag upgrade available" % gain)
	play("sell")
	if book.completed:
		open("end")
		play("bell")

func trade(all: bool = false) -> void:
	var gain := book.sell_finds() if all else book.sell_find(selected)
	if gain > 0:
		sales = "Sold for %d gold" % gain
		play("sell")
	else:
		sales = "No finds available to sell"
	hud.queue_redraw()


func buy(i: int) -> void:
	if book.locked(i):
		sales = book.requirement(i)
	elif book.upgrade(i):
		if i == 0 and book.levels[0] == 1:
			book.equip(Ledger.BROOM)
		if i == 1:
			_clear_hand()
		_sync_gear()
		play("sell", -3, 1.18)
		sales = "%s upgraded" % book.tools[i]["name"]
	elif book.cost(i) < 0:
		sales = "Fully upgraded"
	else:
		sales = "Requires %d more gold" % (book.cost(i) - book.gold)
	hud.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and mode == "walk":
		open("pause")


func _mouse(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
			if event.pressed:
				held_button = event.button_index
				pressed_button = event.button_index
			elif held_button == event.button_index:
				held_button = MOUSE_BUTTON_NONE
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				cycle_tool(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				toggle_lantern()


func _use_tool() -> void:
	var button := pressed_button
	if button == MOUSE_BUTTON_NONE and broom_equipped:
		button = held_button
	if button == MOUSE_BUTTON_NONE:
		return
	# Queue the most recent stroke until the previous animation finishes.
	if broom_equipped and wait > 0.0:
		return
	var first := pressed_button != MOUSE_BUTTON_NONE
	pressed_button = MOUSE_BUTTON_NONE
	var primary := button == MOUSE_BUTTON_LEFT
	var full := book.trash + book.scrap >= book.capacity()
	match book.equipped:
		Ledger.HAND:
			if target < 0:
				return
			if primary:
				if full:
					notify("Load full", .85)
				else:
					collect(target)
			else:
				var forward := Vector2(-sin(player.rotation.y), cos(player.rotation.y))
				loose.motion.nudge(Vector2i(target, target_slot), forward)
		Ledger.BROOM:
			if not primary and full:
				if first:
					notify("Load full", .85)
				return
			sweep(primary)
		Ledger.SURVEY_BELL:
			if primary:
				ring_bell()
			else:
				silence_bell()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and mode == "walk" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-event.relative.x * .00225)
		eyes.rotation.x = clampf(eyes.rotation.x - event.relative.y * .00225, -1.53, 1.5)
	elif event is InputEventMouseButton and mode == "walk":
		_mouse(event)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			back()
			return
		if mode == "storage":
			if event.keycode == KEY_E:
				back()
			return
		if mode in ["front", "restart"]:
			return
		match event.keycode:
			KEY_E:
				if mode == "walk":
					tap = true
			KEY_TAB:
				if mode in ["walk", "pause", "kit"]:
					open("kit")
			KEY_N: open("notes")
			KEY_M: open("map")
			KEY_X:
				if mode in ["walk", "pause", "kit"]:
					toggle_guide()
		if mode == "finds":
			var delta := 0
			match event.keycode:
				KEY_LEFT: delta = -1
				KEY_RIGHT: delta = 1
				KEY_UP: delta = -5
				KEY_DOWN: delta = 5
				KEY_HOME: delta = -selected
				KEY_END: delta = book.finds.size() - selected - 1
			if delta != 0:
				sales = ""
				selected = clampi(selected + delta, 0, book.finds.size() - 1)


func _physics_process(delta: float) -> void:
	if mode != "walk":
		return
	var direction := Vector3(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), 0,
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	).normalized()
	var speed := 5.6 if Input.is_key_pressed(KEY_SHIFT) else 3.2
	var wish := player.transform.basis * direction * speed
	player.velocity.x = move_toward(player.velocity.x, wish.x, delta * 26)
	player.velocity.z = move_toward(player.velocity.z, wish.z, delta * 26)
	player.velocity.y = -1.0 if player.is_on_floor() else player.velocity.y - 18 * delta
	var old := plan()
	player.move_and_slide()
	if player.position.y < -3.0:
		player.position = START
		player.velocity = Vector3.ZERO
	var here := plan()
	doors.tick(delta)
	loose.motion.step(old, here, delta)
	_tick_ping(delta)
	var current := area_at(here)
	if current != area:
		area = current
		note_time = 6.0
		if area in [1, 6, 11] and randf() < .28:
			play("creak", -12)
	if player.is_on_floor():
		footfall += old.distance_to(here)
		if footfall >= (1.67 if speed > 4 else 1.41):
			footfall = 0.0
			stride = (stride + randi_range(1, 2)) % 3
			var shoe := "carpet" if area in [1, 2, 3, 4, 6, 7, 8] else "stone"
			play(("gravel" if here.y < 0 else shoe) + str(stride + 1), -7, randf_range(.94, 1.06))
	gear.stride(old.distance_to(here) / maxf(delta, .0001), delta)
	if station_order:
		if book.levels[3] < 2:
			notify("Station permit   ·   Requires Warden II")
		elif warden.moving:
			notify("Warden in transit")
		elif area == book.station:
			notify("Warden already stationed here")
		elif warden.dispatch(area):
			notify("Station assigned   ·   %s" % book.rooms[area]["name"])
		else:
			notify("Station unavailable")
	warden.tick(delta)
	dropoff = _in_range()
	target = _pick()
	_focus_interaction()
	wait = maxf(0, wait - delta)
	station_order = false
	if tap:
		_release_actions()
		interact()
		if mode != "walk":
			return
	else:
		_use_tool()
	loose.highlight(target, target_slot)

	_guide()
	var offset := guide - here
	guide_angle = wrapf(atan2(offset.x, offset.y) + player.rotation.y, -PI, PI)


func _process(delta: float) -> void:
	if mode == "walk":
		if lamp.visible:
			var t := Time.get_ticks_msec() * .001
			var flicker := 1.0 + .021 * sin(8.5 * t) + .014 * sin(17.4 * t + sin(3.5 * t))
			lamp.light_energy = 4.6 * flicker
			lantern_glow.light_energy = 1.15 * flicker
		note_time = maxf(0.0, note_time - delta)
		toast_time -= delta
		pickup_time -= delta
		if toast_time <= 0:
			toast = ""
		if pickup_time <= 0:
			pickup = -1
		if marker.visible:
			marker_fade = maxf(0.0, marker_fade - delta)
			marker.light_energy = 3.5 * marker_fade
			marker.visible = marker_fade > 0
		exterior = move_toward(exterior, smoothstep(-2.0, 2.0, player.position.z), delta * .68)
		sky_world.fog_density = lerpf(.0032, .0085, exterior)
		sky_world.ambient_light_energy = lerpf(.36, .53, exterior)
	if not voices.is_empty():
		ambience.volume_db = -80.0 if muted else linear_to_db(maxf(.0001, 1.0 - exterior)) - 2.0
		yard.volume_db = -80.0 if muted else linear_to_db(maxf(.0001, exterior)) - 2.0
	hud.queue_redraw()
