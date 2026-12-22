extends Node3D
## Reconsecration
## Layout and navigation use the plan's coordinates, in metres, with north at +Y.
## Convert into Godot's Y-up coordinates only at the boundary of the 3D world.

const Levels := preload("res://scripts/levels.gd")
const CryptPlan := preload("res://scripts/crypt_plan.gd")
const Upper := preload("res://scripts/upper.gd")
const Roof := preload("res://scripts/roof.gd")
const Ledger = preload("res://scripts/ledger.gd")
const Plan := preload("res://scripts/storage_plan.gd")
const REACH := 2.5
const STEP := 0.25
const GROUND_REGION := Rect2i(-136, -188, 285, 325)
const Courtyard := preload("res://scripts/courtyard.gd")
const START := Courtyard.SPAWN
const LAYOUT := "res://assets/layout.json"
const NO_PING := Vector2i(-1, -1)
const WASH_MARK := -3
const REPAIR_MARK := -4
const PING_SECONDS := 12.0
const RING_INTERVAL := 6.0

@onready var player: CharacterBody3D = $Player
@onready var eyes: Camera3D = $Player/Eyes
@onready var _eye_mount: Vector3 = eyes.position
@onready var _last_feet: Vector3 = player.position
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
var nudge_requested := false
var held_button := MOUSE_BUTTON_NONE
var deposit_requested := false
var tap := false
var jump_requested := false
var focus_kind := ""
var focus_index := -1
var station_order := false
var guide_warden := false
var delivery_requested := false
var target_slot := -1
var broom_equipped: bool:
	get:
		return book != null and book.equipped == Ledger.BROOM
var papers := preload("res://scripts/papers.gd").new()
var document_id := ""
var discovery_id := ""
const RECIPE_PRAYERS := {"oil":"oil_blessing", "water":"water_blessing", "fu":"fu_prayer"}
var recipe_item := ""
var _returned_load := false
var focus_paper := ""
var robots := preload("res://scripts/robots.gd").new()
var next_robot := 0
var roll := MeshInstance3D.new()
var storage := preload("res://scripts/storage.gd").new()
var active_bin := -1
var doors := preload("res://scripts/doors.gd").new()
var lantern_glow := OmniLight3D.new()
var gear := preload("res://scripts/gear.gd").new()
var loose := preload("res://scripts/loose.gd").new()
var courtyard := Courtyard.new()
var olive := preload("res://scripts/olive.gd").new()
var devotionals := preload("res://scripts/devotional_finds.gd").new()
var spirits := preload("res://scripts/spirits.gd").new()
var _sleep_fade := ColorRect.new()
var _day_lights: Dictionary[Light3D, float] = {}
var orchard := preload("res://scripts/orchard.gd").new()
var basket: Array[int] = [0,0,0,0]
var workbench := preload("res://scripts/workbench.gd").new()
var upper := Upper.new()
var effigies := preload("res://scripts/effigies.gd").new()
var cellar := preload("res://scripts/cellar.gd").new()
var catacombs := preload("res://scripts/catacombs.gd").new()
var naddaha := preload("res://scripts/naddaha.gd").new()
var coyote := preload("res://scripts/coyote.gd").new()
const FONT_RIM := Vector3(14,1.34,-27.38)
var bells := preload("res://scripts/bells.gd").new()
var firepit := preload("res://scripts/firepit.gd").new()
var sanshi := preload("res://scripts/sanshi.gd").new()
var white_candles := preload("res://scripts/white_candles.gd").new()
var lazarus := preload("res://scripts/lazarus.gd").new()
var candle_id := Vector2i(-1,-1)
var death_token := preload("res://scripts/death_token.gd").new()
const BELL_EYE := -2
const LAZARUS_BLOOD := -3
var washing := preload("res://scripts/washing.gd").new()
var repairs := preload("res://scripts/repairs.gd").new()
var scrub_id := -1
var scrub_fraction := 0.0
var suds := 3
var lift := preload("res://scripts/lift.gd").new()
var warden := preload("res://scripts/flight.gd").new()
var carried: MeshInstance3D
var _walk_speed := 0.
var dropoff := false
var last_end := Vector2i.ZERO
var marker: OmniLight3D
var marker_fade := 0.0


func plan() -> Vector2:
	if catacombs.inside() or cellar.inside():
		return Levels.plan(player.position)
	return Vector2(player.position.x + level * Levels.STRIDE, -player.position.z)


func cell(p: Vector2) -> Vector2i:
	return Vector2i((p / STEP).round())


func world(p: Array) -> Vector3:
	return Vector3(float(p[0]), float(p[2]), -float(p[1]))


func area_at(p: Vector2) -> int:
	if Levels.cellar(p):
		return Levels.CELLAR_ROOM + int(-p.y-Levels.VAULT_OFFSET >= 5.)
	if Levels.below(p):
		return Levels.CRYPT_ROOM + CryptPlan.zone(p)
	match Levels.layer(p):
		1: return 16 if p.y < 13.0 else 17
		2: return 18
	if p.x < -8.0 and p.x > -13.2 and p.y >= 0.0 and p.y <= 3.6:
		return 0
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
	# The upper floors start solid. Only actual floor slabs open cells.
	grid.region = GROUND_REGION.expand(Vector2i(ceil(170.0 / STEP), -ceil((Levels.VAULT_OFFSET + CryptPlan.SOUTH + 1) / STEP)))
	grid.cell_size = Vector2.ONE * STEP
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	grid.fill_solid_region(Rect2i(GROUND_REGION.end.x, grid.region.position.y,
		grid.region.end.x - GROUND_REGION.end.x, grid.region.size.y), true)
	# Keep the vaults disconnected from the overlying graveyard.
	grid.fill_solid_region(Rect2i(grid.region.position, Vector2i(grid.region.size.x,
		GROUND_REGION.position.y - grid.region.position.y)), true)
	var edge := ceili(CryptPlan.LONG_WALL / STEP)
	for y in range(grid.region.position.y, floori((-Levels.VAULT_OFFSET - 36) / STEP)):
		for x in range(-edge, edge + 1):
			var pos := Vector2i(x,y)
			if CryptPlan.clear(Vector2(pos) * STEP):
				grid.set_point_solid(pos, false)
	var solids := Node3D.new()
	solids.name = "Boundaries"
	add_child(solids)
	preload("res://scripts/camp.gd").fit_pew(layout["boxes"])
	var masonry := preload("res://scripts/nave_masonry.gd").new()
	add_child(masonry)
	masonry.fit($Architecture)
	# Cut the west nave wall for the freight passage, preserving its lintel.
	var boxes: Array = layout.boxes
	Courtyard.expand_bounds(boxes)
	for i in boxes.size():
		if is_equal_approx(boxes[i][0][0],-8.155) and is_equal_approx(boxes[i][0][1],7.975):
			boxes[i] = [[-8.155,.32,7.55],[.4,.64,15.1]]
			boxes.append([[-8.155,9.455,7.55],[.4,12.99,15.1]])
			boxes.append([[-8.155,1.8,9.25],[.4,2.32,11.7]])
			break
	for y in [.19,3.41]:
		grid.fill_solid_region(Rect2i(cell(Vector2(-13,y-.52)),Vector2i(21,5)), true)
	for pair: Array in boxes:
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


func container_point(bin: int) -> Vector3:
	return robots.point(bin - Ledger.ROBOT_BIN) if bin >= Ledger.ROBOT_BIN else storage.point(bin)


func ping_point() -> Vector3:
	if ping_id.x == WASH_MARK:
		return washing.point(ping_id.y)
	if ping_id.x == REPAIR_MARK:
		return repairs.point(ping_id.y)
	if ping_id == NO_PING:
		return Vector3.ZERO
	var bin := book.stored(ping_id)
	if bin >= 0:
		return container_point(bin)
	return loose.spot(ping_id.x, ping_id.y)


func _ping_label() -> String:
	if ping_id.x == WASH_MARK:
		return washing.label(ping_id.y)
	if ping_id.x == REPAIR_MARK:
		return repairs.label(ping_id.y)
	var bin := book.stored(ping_id)
	if bin >= Ledger.ROBOT_BIN:
		return "Salvage robot %d" % (bin - Ledger.ROBOT_BIN + 1)
	if bin < 0 and Levels.below(Levels.plan(loose.spot(ping_id.x,ping_id.y))):
		return "Catacombs   ·   " + loose.label(ping_id.x, ping_id.y)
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
	if ping_id.x < 0:
		var done: bool = book.restore.washed[ping_id.y] if ping_id.x == WASH_MARK else book.restore.fixed[ping_id.y]
		if done or ping_time <= 0:
			_end_ping()
		return
	if ping_time <= 0.0 or book.masks[ping_id.x] & (1 << ping_id.y):
		_end_ping()
		return
	var t := fmod((PING_SECONDS - ping_time) / 1.35, 1.0)
	var destination := Levels.plan(ping_point())
	if book.stored(ping_id) >= 0 or Levels.layer(destination) != level or Levels.below(destination) != catacombs.inside() or Levels.cellar(destination) != cellar.inside():
		pulse.hide() # The sight marker tracks the handle, even as the drawer slides.
		return
	pulse.position = loose.piece(ping_id.x, ping_id.y).position + Vector3.UP * .027
	pulse.scale = Vector3.ONE * (.92 + .86 * t)
	pulse_material.albedo_color.a = (.93 - .72 * t) * minf(1.0, ping_time * 2)
	pulse.show()


func buy_roll() -> void:
	if not targeting_warden():
		sales = "Visit the Warden for bag rolls"
	elif book.buy_roll():
		book.equip(Ledger.ROLL)
		_sync_gear()
		play("paper1")
		sales = "Bag roll equipped   ·   %d bags" % book.bags_left
	else:
		sales = "Requires Bag I and %d gold" % Ledger.ROLL_PRICE
	hud.queue_redraw()


func buy_robot() -> void:
	if not targeting_warden():
		sales = "Visit the Warden for a robot"
	elif book.buy_robot():
		robots.deploy(book.robots - 1)
		sales = "Robot dispatched   ·   Call it from Inventory"
		play("ignite")
	else:
		sales = "Robot available at 25%" if not book.robot_unlocked() else "Robot unavailable"
	hud.queue_redraw()


func upgrade_robot(index: int) -> void:
	if mode != "fleet" or not targeting_warden() or not book.upgrade_robot(index):
		return
	play("tin2", -4, 1.16)
	sales = "%s %s fitted to every robot" % [["Bin","Drive","Suction"][index],["","I","II"][book.robot_levels[index]]]
	hud.queue_redraw()


func call_robot() -> void:
	if catacombs.inside():
		return
	if not book.robots:
		return
	next_robot %= book.robots
	if robots.held >= 0 or not robots.deploy(next_robot):
		return
	open("walk")
	notify("Robot %d assigned here" % (next_robot + 1))
	next_robot = (next_robot + 1) % book.robots


func buy_kit() -> void:
	if not targeting_warden():
		sales = "Aim at the Warden to trade"
	elif book.take_kit():
		workbench.refresh()
		_sync_gear()
		sales = "Wash kit equipped   ·   Hold left to scrub, right to lather"
		play("ignite")
	else:
		sales = "Wash kit owned" if book.restore.kit else "Requires %d gold" % book.KIT_PRICE
	hud.queue_redraw()


func buy_hold() -> void:
	var price := book.voyage.cost()
	if not targeting_warden():
		sales = "Visit the Warden for cargo upgrades"
	elif price < 0:
		sales = "Cargo hold complete"
	elif book.gold < price:
		sales = "Requires %d more gold" % (price - book.gold)
	else:
		book.gold -= price
		book.voyage.rank += 1
		book.save_game()
		sales = "Cargo hold   ·   %d slots" % book.voyage.capacity()
		play("ignite")
	hud.queue_redraw()


func buy_supply(id: String) -> void:
	if mode != "pouch" or not targeting_warden():
		return
	if book.buy_supply(id):
		sales = "%s   ·   %d in pouch" % [book.rites.SUPPLIES[id].name, book.rites.count(id)]
		play("sell")
	else:
		sales = "Check your gold and pouch space"
	hud.queue_redraw()


func buy_cotton() -> void:
	if mode != "pouch" or not targeting_warden():
		return
	if book.buy_cotton():
		play("sell")
		sales = "Cotton balls purchased   ·   Open the field kit with I"
	hud.queue_redraw()


func prepare(action: String) -> void:
	if mode != "field_kit" or book.nile.hauling:
		return
	var changed := false
	match action:
		"anoint": changed = book.anoint_cotton()
		"ears": changed = book.toggle_ears()
	if changed:
		play("paper1",-5,.8)
		hud.queue_redraw()


func buy_oil() -> void:
	if targeting_warden() and book.buy_oil():
		sales = "Holy oil   ·   %s remaining" % book.hours.reserve()
		play("sell")
	hud.queue_redraw()


func buy_lantern() -> void:
	if book.lantern:
		sales = "Lantern owned"
	elif not targeting_warden():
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
	elif book.finished_work():
		sales = "The temple is clean"
	elif not targeting_warden():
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
		id = _nearest_work(plan())
	if id == NO_PING:
		if not catacombs.unlocked() and book.left.slice(Levels.CRYPT_PILE,Levels.CELLAR_ROOM*6).max() > 0:
			notify("Recover the Grave Robber’s Key to enter the mausoleums")
			return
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
	var room := area_at(Levels.plan(p))
	notify("%s   ·   %s" % [_ping_label(), book.rooms[room]["name"]], 2.4)


func _guide() -> void:
	var p := plan()
	var full := book.trash + book.scrap >= book.capacity()
	guide_warden = delivery_requested or (ping_time <= 0.0 and (full or (book.price() > 0 and book.total_left() == 0)))
	var goal := -1
	var destination := p
	if book.voyage.away():
		guide_warden = false
	if guide_warden:
		goal = -2
		destination = warden_plan()
	elif ping_time > 0.0:
		goal = ping_id.x
		var spot := ping_point()
		destination = Levels.plan(spot)
	if goal == -1:
		guide = p
		guide_distance = 0.0
		path.clear()
		last_goal = -1
		return
	if cellar.inside() and not Levels.cellar(destination):
		destination = cellar.EXIT_PLAN
	elif catacombs.inside() != Levels.below(destination):
		var gate_x := -8.5 if (p.x + destination.x) <= 0 else 8.5
		destination = Vector2(gate_x, -37.42 - Levels.VAULT_OFFSET if catacombs.inside() else -35.45)
	elif Levels.cellar(destination) and not cellar.inside():
		destination = cellar.HATCH_PLAN
	if Levels.layer(destination) != level:
		destination = Levels.STOPS[level]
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


var moon := DirectionalLight3D.new()
var _sky_colors: ProceduralSkyMaterial
var _daylight := 0.0
var _last_sky := -1


func register_day_light(source: Light3D) -> void:
	_day_lights[source] = source.light_energy
	source.light_energy *= lerpf(.006,1.0,_daylight)


func _sunlight() -> void:
	var t := book.hours.time
	# The long axis of the nave catches the last light of the day.
	var phase := (t - 6.0) * TAU / 24.0
	var elevation := sin(phase)
	_daylight = smoothstep(-.24, .42, elevation)
	catacombs.set_daylight(_daylight)
	var ember := 1.0 - smoothstep(.0, .32, absf(elevation))
	moon.rotation_degrees = Vector3(-21.0 - 42.0 * _daylight, 34.0 - 74.0 * cos(phase), 0)
	moon.light_color = Color("adc8ff").lerp(Color("fff0d3"), _daylight).lerp(Color("ffac78"), ember)
	moon.light_energy = lerpf(.008,1.92,_daylight)
	for source in _day_lights:
		source.light_energy = _day_lights[source] * lerpf(.006,1.0,_daylight)
	_ambient()
	sky_world.fog_light_color = Color("7489ab").lerp(Color("c1cace"), _daylight).lerp(Color("dc9272"), ember)
	sky_world.fog_light_energy = lerpf(.014,.82,_daylight)
	_sky_colors.sky_top_color = Color("030713").lerp(Color("5179a0"), _daylight)
	_sky_colors.sky_horizon_color = Color("101728").lerp(Color("d9e2e7"), _daylight).lerp(Color("f89965"), ember)
	_sky_colors.ground_horizon_color = _sky_colors.sky_horizon_color.darkened(.12)
	_last_sky = floori(t * 60.0)


func _ambient() -> void:
	var restored := float(book.restore.washed.count(true) + book.restore.fixed.count(true)) / (washing.COUNT + repairs.COUNT)
	sky_world.fog_density = lerpf(.0032,.0085,exterior) * (1.0 - .34*restored)
	sky_world.ambient_light_color = Color("8095b0").lerp(Color("e2e7f3"),_daylight).lerp(Color("fce4bc"),restored)
	sky_world.ambient_light_energy = lerpf(.009,lerpf(.64,.81,exterior)+.21*restored,_daylight)
	sky_world.ambient_light_sky_contribution = .12 * _daylight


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
	_sky_colors = colors
	moon.name = "December"
	moon.rotation_degrees = Vector3(-31.0, 34.0, 0.0)
	moon.light_color = Color("adc8ff")
	moon.light_energy = .74
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 69.0
	add_child(moon)
	# Scale the authored sky fill on every deck. Preserve local task lights,
	# the Warden's visor, the porch beacon and the lantern in the player's hand.
	for source: Light3D in find_children("*","Light3D",true,false):
		if source != moon and not (player.is_ancestor_of(source) or courtyard.is_ancestor_of(source)
				or warden.is_ancestor_of(source) or robots.is_ancestor_of(source) or lift.is_ancestor_of(source)
				or loose.is_ancestor_of(source)):
			register_day_light(source)
	for light: Array in layout["lights"]:
		if light[0] == "Candles" or str(light[0]).begins_with("Taper "):
			continue # Lit candles carry their own light.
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
		register_day_light(practical)
	for source in [[-3, 6, 6.5], [3, 22, 7.2], [0, 28, 5], [-25, 20, 3], [25, 15, 3]]:
		var glow := OmniLight3D.new()
		glow.position = world(source)
		glow.light_color = Color("98baff")
		glow.omni_range = 11.0
		glow.light_energy = 2.6
		add_child(glow)
		register_day_light(glow)
	_sunlight()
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
	if book and mode != "front":
		book.save_game()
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
var level := 0
var area := 0
var target := -1
var guide_angle := 0.0
var toast := ""
var toast_time := 0.0
var pickup := -1
var pickup_time := 0.0
var selected := 0
var muted := false
var sales := ""


func _append_storey(sites: Array, floor_id: int) -> void:
	for site: Vector2 in sites:
		layout.piles.append([site.x + Levels.STRIDE * floor_id, site.y, .019])


func _ready() -> void:
	book = Ledger.new(save_path)
	book.load_game()
	# The player starts on the trailer deck, even when a trip was interrupted.
	# Return the load to the winch so the carrier can operate doors again.
	if book.nile.hauling:
		_returned_load = book.drop_bag()
	layout = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	preload("res://scripts/bell_extension.gd").fit($Architecture,layout)
	_append_storey(Upper.SITES, 1)
	_append_storey(Roof.SITES, 2)
	for site: Vector2 in CryptPlan.SITES:
		layout.piles.append([site.x,site.y - Levels.VAULT_OFFSET,.019])
	for site: Vector2 in cellar.SITES:
		layout.piles.append([site.x,-site.y-Levels.VAULT_OFFSET,.019])
	for i in range(Levels.GROUND_ROOMS, book.rooms.size()):
		layout.order.append(book.rooms[i].id)
	if layout["piles"].size() != book.left.size():
		push_error("The temple plan and ledger have different pile counts.")
		return
	_geometry()
	add_child(courtyard)
	courtyard.setup(self)
	add_child(olive)
	olive.setup(self)
	add_child(devotionals)
	devotionals.setup(self)
	_spawn()
	for storey in [upper, Roof.new()]:
		add_child(storey)
		storey.setup(self)
	add_child(lift)
	lift.setup(self)
	var tower := preload("res://scripts/service_tower.gd").new()
	add_child(tower)
	tower.setup(self)
	add_child(orchard)
	orchard.setup(self)
	add_child(workbench)
	workbench.setup(self)
	add_child(papers)
	papers.setup(self)
	add_child(doors)
	doors.setup(self)
	add_child(storage)
	storage.setup(self)
	add_child(firepit)
	firepit.setup(self)
	add_child(sanshi)
	sanshi.setup(self)
	add_child(cellar)
	cellar.setup(self)
	add_child(loose)
	loose.setup(self)
	add_child(white_candles)
	white_candles.setup(self)
	add_child(lazarus)
	lazarus.setup(self)
	repairs.prepare(get_node("Architecture"))
	for site in [washing, repairs]:
		add_child(site)
		site.setup(self)
		site.refresh()
	add_child(bells)
	bells.setup(self)
	add_child(death_token)
	death_token.setup(self)
	workbench.refresh()
	_make_pulse()
	eyes.add_child(gear)
	add_child(warden)
	warden.setup(self)
	add_child(robots)
	robots.setup(self)
	roll.mesh = preload("res://scripts/bag_models.gd").roll()
	roll.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eyes.add_child(roll)
	roll.position = Vector3(.30, -.377, -.54)
	roll.rotation = Vector3(-.32, -.15, .26)
	lantern_glow.name = "LanternGlow"
	lantern_glow.light_color = Color("ffbf75")
	lantern_glow.light_energy = 1.15
	lantern_glow.omni_range = 4.8
	lantern_glow.light_size = .19
	lantern_glow.position = Vector3(-.27, -.33, -.19)
	eyes.add_child(lantern_glow)
	gear.bind(self)
	_sync_gear()
	if book.hand.x >= 0:
		_lift(book.hand.x, book.hand.y, false, true)
	_lighting()
	add_child(effigies)
	effigies.setup(self)
	add_child(catacombs)
	catacombs.setup(self)
	add_child(spirits)
	spirits.setup(self)
	add_child(naddaha)
	naddaha.setup(self)
	add_child(coyote)
	coyote.setup(self)
	_sleep_fade.color = Color("05080c")
	_sleep_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sleep_fade.modulate.a = 0.0
	$Canvas.add_child(_sleep_fade)
	_sleep_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_audio()
	hud.game = self
	eyes.rotation.x = -.085
	open("walk")
	_guide()
	open("front")


func notify(message: String, seconds: float = 2.6) -> void:
	toast = message
	toast_time = seconds


func take_lift(destination: int) -> void:
	if mode != "lift" or destination == level or destination < 0 or destination >= Levels.HEIGHTS.size():
		return
	history.clear()
	_show("ride")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	loose.highlight(-1)
	focus_kind = ""
	target = -1
	target_slot = -1
	guide_warden = false
	pulse.hide()
	lift.start(destination)


func open(page: String) -> void:
	if mode == "coyote" or page == "coyote":
		return
	if book.nile.hauling and page in ["kit","lift","tools","fleet","orders","storage","bench","pouch","field_kit","shrine"]:
		notify("Hands full   ·   Q to return the bag to the winch")
		return
	if page == "shrine" and (mode != "walk" or courtyard.focus() != "shrine"):
		return
	if page == "recipes" and (mode != "bench" or not workbench.under_reticle()):
		return
	if page == "bless" and (mode != "recipes" or recipe_item.is_empty() or not workbench.under_reticle()):
		return
	if page == "bench" and not workbench.under_reticle():
		return
	if mode == "ride" or (page == "lift" and not lift.under_reticle()):
		return
	if page == "fleet" and book.robots == 0:
		return
	if page in ["tools", "orders", "fleet"]:
		if robots.held >= 0:
			notify("Set down the robot first")
			return
		if not targeting_warden():
			return
		focus_kind = "warden"
	if page == "orders":
		if not book.restore.unlocked:
			return
		if page != mode:
			basket.fill(0)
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
	if page != "bless":
		recipe_item = ""
	if page != "documents":
		discovery_id = ""
	if page == "documents" and not book.archive.has(document_id):
		var filed := book.archive.collected()
		if not filed.is_empty():
			read_document(filed.back().id)
	if mode == "storage" and page != "storage":
		storage.shut()
		active_bin = -1
	if page != "walk":
		loose.motion.flush()
	if mode == "front" and page == "walk" and _returned_load:
		notify("The bag is back at the winch in the drained cistern.",6.)
		_returned_load = false
	elif mode == "front" and page == "walk" and book.hours.time < Ledger.SUNRISE and not book.lantern:
		notify("Turn right to the bed   ·   E to sleep until dawn",6.5)
	mode = page
	_release_actions()
	station_order = false
	player.velocity.x = 0.0
	player.velocity.z = 0.0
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
	if mode in ["ride","coyote"]:
		return
	if mode == "walk":
		open("pause")
	elif history.is_empty():
		open("walk")
	else:
		_show(history.pop_back())


func quit_game() -> void:
	get_tree().quit()


func _spawn() -> void:
	player.position = START
	player.rotation = Vector3(0,Courtyard.YAW,0)
	player.velocity = Vector3.ZERO
	_last_feet = START
	eyes.position = _eye_mount
	eyes.rotation.x = -.085
	area = area_at(plan())


func drown() -> void:
	_wake_after_death("You drowned in the cistern. You wake in the trailer, coughing up water.")


func die_at_bell() -> void:
	bells.silence_great_bell()
	death_token.reset()
	_wake_after_death("The bell tolled for you. You died in the Bell Chamber and woke in the trailer.")


func _wake_after_death(message: String) -> void:
	sanshi.reset()
	_release_actions()
	if robots.held >= 0:
		robots.reset()
	if book.nile.hauling:
		book.drop_bag()
	_end_ping()
	catacombs.reset()
	cellar.reset()
	spirits.reset()
	naddaha.reset()
	level = 0
	_spawn()
	player.reset_physics_interpolation()
	loose.highlight(-1,-1)
	target = -1
	focus_kind = ""
	last_goal = -1
	_sleep_fade.modulate.a = 1.0
	create_tween().tween_property(_sleep_fade,"modulate:a",0.0,1.8).set_ease(Tween.EASE_IN)
	notify(message,6.0)


func restart() -> void:
	catacombs.reset()
	cellar.reset()
	book.reset()
	naddaha.reset()
	coyote.reset()
	bells.silence_great_bell()
	death_token.reset()
	sanshi.reset()
	white_candles.reset()
	firepit.reset()
	_sunlight()
	basket.fill(0)
	orchard.refresh()
	olive.refresh()
	devotionals.refresh()
	spirits.reset()
	washing.refresh()
	repairs.refresh()
	workbench.refresh()
	suds = 3
	document_id = ""
	_returned_load = false
	focus_paper = ""
	papers.reset()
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
	robots.reset()
	next_robot = 0
	dropoff = false
	last_goal = -1
	for i in range(points.size()):
		size_pile(i, false)
	level = 0
	_spawn()
	target = -1
	pickup = -1
	selected = 0
	toast = ""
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
	_stop_scrubbing()
	pressed_button = MOUSE_BUTTON_NONE
	nudge_requested = false
	held_button = MOUSE_BUTTON_NONE
	deposit_requested = false
	tap = false
	jump_requested = false


func equip(index: int) -> void:
	if robots.held >= 0 and index != Ledger.HAND:
		notify("Set down the robot first")
		return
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
	var row := book.tool_order.find(book.equipped)
	# Never re-equip the current item when the wheel has no alternative.
	# A skipped item is still usable through its inventory card.
	for _step in range(book.tool_order.size() - 1):
		row = posmod(row + direction, book.tool_order.size())
		var choice := book.tool_order[row]
		if book.tool_in_wheel(choice) and book.can_equip(choice):
			equip(choice)
			return


func _sleep() -> void:
	var elapsed := book.sleep()
	if elapsed <= 0.0:
		notify("Return after 18:00 to sleep until morning")
		return
	tick_voyage(elapsed)
	warden.reset()
	orchard.refresh()
	olive.refresh()
	spirits.reset()
	_spawn()
	_sync_gear()
	_sunlight()
	_sleep_fade.modulate.a = 1.0
	create_tween().tween_property(_sleep_fade,"modulate:a",0.0,1.4).set_ease(Tween.EASE_IN)
	play("bell",-9,.85)
	notify("07:00   ·   Morning in the courtyard",4.0)


func recipe_prayer() -> String:
	if recipe_item == "fu_charm":
		return RECIPE_PRAYERS.fu
	if recipe_item == "bowl":
		return RECIPE_PRAYERS.water
	if recipe_item.begins_with("supply:olive_oil:"):
		return RECIPE_PRAYERS.oil
	return ""


func consecrate(id: String, prayers: Array) -> bool:
	if mode == "bless":
		if id != recipe_item or id.is_empty() or not workbench.under_reticle():
			return false
		var required := recipe_prayer()
		if required.is_empty() or not prayers.has(required):
			return false
	elif mode != "shrine":
		return false
	if not book.consecrate(id,prayers):
		return false
	play("bell",-7,1.3)
	return true


func toggle_ward() -> void:
	if mode not in ["walk","pouch"]:
		return
	if mode == "pouch":
		open("walk")
	if not book.lantern:
		notify("Buy a lantern from the Warden first")
	elif not book.toggle_ward():
		notify("Consecrate olive oil at the trailer shrine first")
	else:
		_sync_gear()
		spirits.tick(0,_daylight)
		play("ignite" if book.ward_lit else "creak",-7,1.20)
		notify("Consecrated oil   ·   Spirits cannot enter the light" if book.ward_lit else "Lantern extinguished")


func toggle_lantern() -> void:
	if book.toggle_lantern():
		_sync_gear()
		play("ignite" if book.lantern_lit else "creak", -8, 1.12)
		if mode != "walk":
			open("walk")
	elif book.lantern:
		notify("Out of lamp oil   ·   Buy a flask from the Warden", 2.5)
	else:
		notify("Lantern available from the Warden   ·   %d gold" % book.LANTERN_PRICE, 1.25)


func toggle_guide() -> void:
	if book.voyage.away():
		notify(book.voyage.status())
		return
	var compulsory := book.trash + book.scrap >= book.capacity() or (book.total_left() == 0 and book.price() > 0)
	_end_ping()
	if not compulsory:
		delivery_requested = not delivery_requested
	if mode != "walk":
		open("walk")
	_guide()
	notify("Compass   ·   Warden" if guide_warden else "Compass off", 1.25)


func order_station() -> void:
	if catacombs.inside() or cellar.inside():
		return
	if mode != "walk":
		open("walk")
	station_order = true


func _sync_gear() -> void:
	workbench.equip(book.equipped == Ledger.WASH)
	roll.visible = book.equipped == Ledger.ROLL
	lamp.visible = book.lantern and (book.lantern_lit or book.ward_lit)
	_flame(1.0)
	lantern_glow.visible = lamp.visible
	if is_instance_valid(carried):
		carried.visible = book.equipped == Ledger.HAND
	gear.set_accessories(book.lantern, lamp.visible, book.equipped == Ledger.SURVEY_BELL)
	gear.equip(book.levels[0], book.levels[1], broom_equipped)
	gear.fill_ratio(float(book.trash + book.scrap) / book.capacity())


func _flame(flicker: float) -> void:
	var energy := flicker * (.5 if book.ward_lit else 1.0)
	lamp.light_energy = 4.6 * energy
	lantern_glow.light_energy = 1.15 * energy


func warden_plan() -> Vector2:
	return Vector2(warden.position.x, -warden.position.z)


func near_warden() -> bool:
	return dropoff and not book.voyage.away()


func _visible_from_here(spot: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(eyes.global_position, spot, 1, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _in_range() -> bool:
	return not book.voyage.away() and not warden.moving and plan().distance_to(warden_plan()) <= book.warden_radius() and _visible_from_here(warden.global_position)


func targeting_warden() -> bool:
	return _in_range() and warden.under_reticle()


# World interactions are independent of the equipped item.
# The washing set carries its own water and soap. One dip lasts three stains.
func _stop_scrubbing() -> void:
	if scrub_id == BELL_EYE:
		death_token.eye.set_wash(float(book.restore.bell_clean))
	elif scrub_id == LAZARUS_BLOOD:
		lazarus.altar.set_wash(float(book.lazarus.released))
	elif scrub_id >= 0 and not book.restore.washed[scrub_id]:
		washing.scrub(scrub_id, 0.0)
	scrub_id = -1
	scrub_fraction = 0.0


func _wash_step(delta: float) -> void:
	var active := false
	var eye := focus_kind == "bell" and focus_index == 0 and death_token.can_wash()
	var tomb := focus_kind == "lazarus" and not book.lazarus.released
	var site := LAZARUS_BLOOD if tomb else BELL_EYE if eye else focus_index
	if book.equipped == Ledger.WASH:
		if pressed_button == MOUSE_BUTTON_RIGHT:
			suds = 3
			play("brush", -3, .78)
			notify("Sponge soaped", .9)
		elif (focus_kind == "wash" or eye or tomb) and (pressed_button == MOUSE_BUTTON_LEFT or held_button == MOUSE_BUTTON_LEFT):
			if tomb and not book.lazarus.ready():
				lazarus.strike()
				return
			if suds > 0:
				active = true
			elif pressed_button == MOUSE_BUTTON_LEFT:
				notify("Dip the sponge in the bucket")
	if scrub_id != -1 and (not active or scrub_id != site):
		_stop_scrubbing()
	workbench.animate(delta, active)
	if not active:
		return
	scrub_id = site
	var duration := death_token.WASH_TIME if eye else 2.4 if scrub_id == 0 else 1.45
	if tomb:
		duration = 1.6
	var previous := scrub_fraction
	scrub_fraction = minf(1.0, previous + delta / duration)
	if previous == 0 or floori(previous * 5) != floori(scrub_fraction * 5):
		play("scrub%d" % randi_range(1,3), -4, randf_range(.83,1.08))
	if tomb:
		lazarus.altar.set_wash(scrub_fraction)
		if scrub_fraction >= 1. and book.wash_lazarus():
			suds -= 1
			lazarus.lay_to_rest()
		return
	if eye:
		death_token.eye.set_wash(scrub_fraction)
		if scrub_fraction >= 1. and book.wash_bell():
			suds -= 1
			death_token.reset()
			bells.silence_great_bell()
			_restored("The blood washes away. The curse is broken.")
			_stop_scrubbing()
		return
	washing.scrub(scrub_id, scrub_fraction)
	if scrub_fraction >= 1.0 and book.wash(scrub_id):
		suds -= 1
		washing.refresh()
		_restored("Washed   ·   " + washing.label(scrub_id))
		_stop_scrubbing()


func _completion() -> String:
	if not book.completed:
		return "Restoration complete   ·   Deliver the remaining salvage"
	if not book.restore.bell_clean:
		return "Restoration complete   ·   Blood still stains the great bell"
	if not book.nile.released:
		return "Restoration complete   ·   The cistern binding remains"
	if not book.tree_free(0) or not book.tree_free(1):
		return "Restoration complete   ·   The roots still bear a curse"
	if not book.sanshi.complete():
		return "Restoration complete   ·   %d Sanshi still bound" % book.sanshi.cleared.count(false)
	if not book.lazarus.released:
		return "Restoration complete   ·   The western Ossuary still keeps vigil"
	return "Temple reconsecrated   ·   100%"


func _restored(message: String) -> void:
	_end_ping()
	focus_kind = ""
	focus_index = -1
	play("ignite", -6, 1.18)
	if book.finished_work():
		notify(_completion(), 6)
		play("bell")
	else:
		notify(message + "   ·   " + book.progress_text(), 2.2)


func begin_recipe(kind: String) -> void:
	if mode != "recipes" or not workbench.under_reticle() or (kind != "fu" and not book.informed(kind)):
		return
	recipe_item = ""
	if not book.rites.known.has(RECIPE_PRAYERS.get(kind, "")):
		return
	match kind:
		"fu":
			if book.begin_fu():
				recipe_item = "fu_charm"
		"oil":
			for slot in range(1,book.rites.count("olive_oil")+1):
				var id := "supply:olive_oil:%d" % slot
				if not book.rites.marks.has(id):
					recipe_item = id
					break
		"water":
			# Mixing is saved independently. Returning here after cancellation
			# reuses the same bowl without spending a second set of ingredients.
			if not book.nile.mixed and not book.mix_bowl():
				return
			if not book.rites.marks.has("bowl"):
				recipe_item = "bowl"
	if recipe_item:
		play("tin1",-7,.82)
		open("bless")


func bench_action(action: String, i: int = -1) -> void:
	if mode != "bench":
		return
	if action == "unlock_bench":
		if book.unlock_bench():
			sales = "Workbench unlocked   ·   Reclaim materials here"
			play("ignite")
			hud.queue_redraw()
		return
	if not book.restore.unlocked:
		return
	match action:
		"take_kit":
			if not book.restore.kit:
				return
			workbench.refresh()
			equip(Ledger.WASH)
			notify("Wash kit equipped   ·   Hold left to scrub, right to lather", 3.0)
			return
		"reclaim":
			var count := book.reclaimable(i)
			if not book.reclaim(i):
				return
			loose.reset()
			if book.hand.x < 0:
				_clear_hand()
			_sync_gear()
			sales = "Reclaimed %d   ·   %s" % [count, book.restore.MATERIALS[i]]
		"craft":
			if not book.craft(i):
				return
			sales = "Crafted   ·   " + book.restore.PARTS[i] + "   ·   Aim at the damage and press E"
		_:
			return
	play("tin1", -6, .78)
	hud.queue_redraw()


func adjust_order(index: int, change: int) -> void:
	if mode != "orders" or index < 0 or index >= basket.size() or not book.restore.unlocked:
		return
	var other := 0
	for i in basket.size():
		if i != index:
			other += basket[i]
	var limit := mini(book.ORDER_LIMIT - other,book.restore.needed(index))
	basket[index] = clampi(basket[index] + change,0,limit)
	sales = ""
	hud.queue_redraw()


func place_order() -> void:
	if mode != "orders" or not targeting_warden():
		return
	if not book.order_materials(basket.duplicate()):
		sales = "Review quantities and available gold"
		return
	basket.fill(0)
	dropoff = false
	guide_warden = false
	delivery_requested = false
	focus_kind = ""
	open("walk")
	notify("Warden dispatched   ·   Delivery to the bench in 1 minute", 4)
	play("door", -5, .75)


func _work_focus() -> bool:
	if level == 0:
		focus_index = orchard.focus()
		if focus_index >= 0:
			focus_kind = "lemon"
			return true
	if level == 0 and workbench.under_reticle():
		focus_kind = "bench"
		return true
	if book.equipped == Ledger.WASH or target < 0:
		focus_index = washing.focus()
		if focus_index >= 0:
			focus_kind = "wash"
			return true
	focus_index = repairs.focus()
	if focus_index >= 0:
		focus_kind = "repair"
		return true
	if book.equipped == Ledger.WASH:
		focus_index = washing.wall_focus()
		if focus_index >= 0:
			focus_kind = "wash"
			return true
	return false


# The bell can also lead to unfinished surfaces once loose items are scarce.
func _nearest_work(p: Vector2) -> Vector2i:
	var best := INF
	var answer := NO_PING
	for site in [washing, repairs]:
		var done: Array = book.restore.washed if site == washing else book.restore.fixed
		for i in done.size():
			if done[i]:
				continue
			var at := Levels.plan(site.point(i))
			var door := Plan.door_for_room(area_at(at))
			if door >= 0 and doors.locked(door):
				continue
			var distance := at.distance_squared_to(p)
			if distance < best:
				best = distance
				answer = Vector2i(WASH_MARK if site == washing else REPAIR_MARK,i)
	return answer


func _at_font() -> bool:
	var offset := FONT_RIM - eyes.global_position
	return level == 0 and offset.length() < 2.95 and -eyes.global_basis.z.dot(offset.normalized()) > .922 and _visible_from_here(FONT_RIM)


func _focus_interaction() -> void:
	focus_index = -1
	focus_paper = ""
	focus_kind = ""
	if naddaha.compelled():
		return
	if naddaha.hauling():
		focus_kind = naddaha.focus()
		return
	focus_paper = papers.focus()
	if not focus_paper.is_empty():
		focus_kind = "document"
		return
	if level == 0 and not catacombs.inside():
		focus_kind = cellar.focus()
		if focus_kind:
			return
		if cellar.inside():
			focus_index = robots.focus()
			if focus_index >= 0:
				focus_kind = "robot"
			return
	if level == 0 and firepit.focus():
		focus_kind = "firepit"
		return
	focus_kind = sanshi.focus()
	if focus_kind:
		return
	if level == 0:
		candle_id = white_candles.focus()
		if candle_id.x >= 0 and (book.white_candles > 0 or not _at_font()):
			focus_kind = "taper"
			return
	if _at_font():
		focus_kind = "font"
		return
	focus_kind = courtyard.focus()
	if focus_kind:
		return
	focus_index = olive.focus()
	if focus_index >= 0:
		focus_kind = "olive"
		return
	focus_index = devotionals.focus()
	if focus_index >= 0:
		focus_kind = "devotional"
		return
	if catacombs.inside():
		focus_kind = naddaha.focus()
		if focus_kind:
			return
		focus_kind = lazarus.focus()
		if focus_kind:
			return
		focus_index = robots.focus()
		if focus_index >= 0:
			focus_kind = "robot"
			return
		focus_index = catacombs.focus()
		focus_kind = "catacombs" if focus_index >= 0 else ""
		return
	focus_index = robots.focus()
	if focus_index >= 0:
		focus_kind = "robot"
		return
	if lift.under_reticle():
		focus_kind = "lift"
		return
	focus_index = catacombs.focus()
	if focus_index >= 0:
		focus_kind = "catacombs"
		return
	focus_index = bells.focus()
	if focus_index >= 0:
		focus_kind = "bell"
		return
	if level > 0:
		focus_index = doors.focus()
		if focus_index >= 0:
			focus_kind = "door"
			return
		_work_focus()
		return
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
	elif near_warden() and warden.under_reticle():
		focus_kind = "warden"
	else:
		_work_focus()


func _harvest() -> void:
	if olive.focus() != focus_index:
		return
	if book.pick_olive(focus_index):
		olive.refresh()
		gear.action("take")
		play("paper1",-6,1.2)
		notify("Olive picked   ·   %d in pouch" % book.rites.count("olive"),1.4)
	elif book.rites.olive_time[focus_index] <= 0.0:
		notify("Pouch full")


func interact() -> void:
	if robots.held >= 0 and focus_kind not in ["door","lift","catacombs","hatch","ladder"]:
		notify("Set down the robot first")
		return
	if focus_kind in ["door","catacombs","lift","storage","bench","bell","warden","document","bed","press","shrine"]:
		gear.action("turn" if focus_kind in ["door","catacombs"] else "open")
	match focus_kind:
		"hatch","ladder","tree","jar":
			gear.action("turn")
			cellar.interact(focus_kind)
		"firepit":
			firepit.interact()
		"sanshi","paper","ink":
			sanshi.interact(focus_kind)
		"vigil","lazarus":
			lazarus.interact(focus_kind)
		"taper":
			if candle_id == white_candles.focus() and white_candles.place(candle_id):
				gear.action("set")
				play("ignite",-7,1.21)
				notify("White candle lit   ·   %d of %d" % [book.lit_candles(),book.candle_limit()])
				focus_kind = ""
		"font":
			if _at_font() and book.fill_bowl():
				play("paper1",-6,.72)
				notify("Bowl filled   ·   Water added to shrine offerings")
		"pour","drain","haul","lay","funeral":
			naddaha.interact(focus_kind)
			papers.refresh()
		"bed":
			if courtyard.focus() == "bed":
				_sleep()
		"shrine":
			open("shrine")
		"press":
			if courtyard.focus() != "press":
				return
			if book.press_oil():
				play("creak",-3,.79)
				notify("Olive oil pressed   ·   Offer it at the shrine")
			else:
				notify("Gather three olives from the east courtyard" if book.rites.count("olive") < 3 else "Pouch full")
		"olive":
			_harvest()
		"devotional":
			devotionals.take(focus_index)
			focus_kind = ""
		"catacombs":
			catacombs.interact(focus_index)
		"bell":
			bells.ring(focus_index)
		"bench":
			open("bench")
		"wash":
			if book.restore.kit:
				equip(Ledger.WASH)
			else:
				notify("Buy the wash kit from the Warden   ·   60 gold")
		"repair":
			if book.repair(focus_index):
				gear.action("strike")
				repairs.refresh()
				play("tin2", -3, .79)
				_restored("Restored   ·   " + repairs.label(focus_index))
			else:
				notify("Craft %s at the east courtyard workbench" % book.restore.PARTS[book.restore.Plan.PART_IDS[focus_index]].to_lower())
		"lift":
			open("lift")
		"document":
			if book.archive.discover(focus_paper):
				papers.take(focus_paper)
				discovery_id = focus_paper
				read_document(focus_paper)
				papers.refresh()
				open("documents")
				play("paper1")
				focus_kind = ""
				focus_paper = ""
		"robot":
			if robots.pick_up(focus_index):
				gear.action("lift")
				_release_actions()
				target = -1
				focus_kind = ""
		"storage":
			active_bin = focus_index
			storage.show_bin(active_bin)
			open("storage")
			play("creak", -8.0, 1.28)
		"door":
			doors.interact(focus_index)
		"warden":
			open("tools")
		"find":
			if book.claim_find(focus_index):
				gear.action("take")
				find_models[focus_index].hide()
				selected = focus_index
				pickup = focus_index
				pickup_time = 5.5
				toast = ""
				marker.visible = false
				play("ignite")
				focus_index = -1
				focus_kind = ""


func read_document(id: String) -> void:
	if not book.archive.has(id):
		return
	document_id = id
	book.read_page(id)
	hud.queue_redraw()


func key_hint() -> String:
	var next := book.keys_held.count(true)
	return Plan.CLUES[next] if next < Plan.ORDER.size() else ""


func bin_key(bin: int = active_bin) -> int:
	var door := Plan.key_in(bin)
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


func _unload_robot() -> void:
	var items: Array[Vector2i] = []
	items.assign(book.bins[Ledger.ROBOT_BIN + focus_index])
	if items.is_empty():
		notify("Robot bin empty")
	elif _gather(items, false) == 0:
		notify("Load full")


func prompt() -> String:
	if robots.held >= 0 and focus_kind not in ["door","lift","catacombs","hatch","ladder"]:
		return "LMB   ·   Set down robot" if robots.can_place() else "Robot in hand   ·   Aim at clear floor"
	if not book.save_ok:
		return "Save unavailable   ·   Keep this session open"
	match focus_kind:
		"hatch","ladder","tree","jar":
			return cellar.label(focus_kind)
		"firepit":
			return firepit.label()
		"sanshi","paper","ink":
			return sanshi.label(focus_kind)
		"vigil","lazarus":
			return lazarus.label(focus_kind)
		"taper":
			return "E   ·   Place white candle   ·   %d left" % book.white_candles if book.white_candles else "Empty wick stand   ·   White candles at the Warden"
		"font":
			if not book.informed("water"):
				return "Baptismal font   ·   Find the water recipe in the Archive"
			return "E   ·   Fill a bowl with water" if book.nile.stage == 0 else "Baptismal font"
		"pour","drain","haul","lay","funeral":
			return naddaha.label(focus_kind)
		"bed":
			return "E   ·   Sleep until 07:00" if book.hours.time < Ledger.SUNRISE or book.hours.time >= Ledger.DUSK else "Bed   ·   Rest after 18:00"
		"shrine":
			return "E   ·   Shrine of Jesus Christ   ·   Consecrate"
		"press":
			return "E   ·   Press olive oil   ·   %d / %d olives" % [book.rites.count("olive"),book.rites.OLIVES_PER_FLASK]
		"devotional":
			return "E   ·   " + devotionals.label(focus_index)
		"olive":
			var minutes := ceili(book.rites.olive_time[focus_index] * 1440.0 / Ledger.Hours.CYCLE)
			return "Olive   ·   Ripe in %dh %02dm" % [minutes/60, minutes%60] if minutes > 0 else "E   ·   Pick olive"
		"catacombs":
			return catacombs.label(focus_index)
		"bell":
			if focus_index == 0 and not book.restore.bell_clean:
				if death_token.watching():
					return ""
				if book.equipped == Ledger.WASH:
					return "Hold left   ·   Wash the blood from the bell" if suds > 0 else "Right click   ·   Lather the sponge"
				return "E   ·   Ring the great bell   ·   " + ("Equip the wash kit" if book.restore.kit else "Wash kit at the Warden")
			return "Ring   ·   " + bells.label(focus_index)
		"lemon":
			var remaining := ceili(book.fruit_time[focus_index])
			if remaining > 0:
				return "Ripening   ·   %dm %02ds" % [floori(remaining / 60.0), remaining % 60]
			return "Lemon   ·   %d gold" % book.LEMON_PRICE if book.equipped == Ledger.HAND else "Lemon   ·   Pick by hand"
		"bench":
			return "E   ·   Workbench   ·   Recipes and restoration"
		"wash":
			if book.equipped != Ledger.WASH:
				return washing.label(focus_index) + ("   ·   Equip wash kit" if book.restore.kit else "   ·   Wash kit at the Warden")
			if suds == 0:
				return "Dip sponge   ·   Right click"
			return "Scrub   ·   " + washing.label(focus_index)
		"repair":
			var part: int = book.restore.Plan.PART_IDS[focus_index]
			return repairs.label(focus_index) + ("   ·   Install " if book.restore.parts[part] else "   ·   Needs ") + book.restore.PARTS[part].to_lower()
		"lift":
			return "Freight lift   ·   " + Levels.NAMES[level]
		"document":
			var paper: Dictionary = book.archive.find(focus_paper)
			return "E   ·   Read   ·   " + str(paper.get("short_title",paper.title))
		"robot":
			if book.equipped == Ledger.HAND and book.hand.x >= 0:
				return "RMB   ·   Bag the held item first"
			var load_count: int = book.bins[Ledger.ROBOT_BIN + focus_index].size()
			var state := robots.activity(focus_index)
			if load_count == 0:
				return "Empty   ·   E to move robot   ·   " + state
			return "E to move   ·   Shift + RMB to unload   ·   %d / %d   ·   %s" % [load_count, book.robot_capacity(), state]
		"storage":
			var empty := book.bins[focus_index].is_empty() and bin_key(focus_index) < 0
			return ("Empty   ·   " if empty else "Search   ·   ") + storage.label(focus_index)
		"door":
			if doors.locked(focus_index):
				return "Locked   ·   " + book.door_name(focus_index)
			return "Close doors" if doors.is_open(focus_index) else "Open doors"
		"find":
			return "Recover   ·   " + str(book.finds[focus_index]["name"])
		"warden":
			if book.price() > 0:
				return "Warden   ·   Deposit %d for %d gold" % [mini(book.cargo.size(),book.voyage.space()),book.price(book.voyage.space())]
			return "Warden   ·   Equipment and upgrades"
	if book.equipped == Ledger.HAND and book.hand.x >= 0:
		return "LMB   Throw     ·     RMB   Bag     ·     " + book.title(book.hand)
	if warden.moving and guide_warden:
		return "Warden in transit   ·   %s" % book.rooms[book.station]["name"]
	if target >= 0 and target_slot >= 0:
		var id := Vector2i(target, target_slot)
		var stock := book.salvage_label(id)
		var details := "   ·   " + stock if not stock.is_empty() else ""
		return "%s%s   ·   %d gold" % [loose.label(target, target_slot), details, book.value(id)]
	if book.equipped == Ledger.HAND and book.hand.x < 0 and not book.cargo.is_empty() and ping_time <= 0.:
		return "RMB   ·   Retrieve " + book.title(book.cargo.back())
	if ping_time > 0.0:
		var destination := Levels.layer(Levels.plan(ping_point()))
		if destination != level:
			return "Lift to %s   ·   %.1f m" % [Levels.NAMES[destination], guide_distance]
		return "%s   ·   %.1f m" % [_ping_label(), guide_distance]
	return ""


# The reticle chooses a real object. A shallow downward assist keeps pieces
# within reach at the player's feet. Each ray must clear the architecture.
func _candidates(brushing: bool, many: bool) -> Array[Vector2i]:
	var p := plan()
	var forward := Vector2(-sin(player.rotation.y), cos(player.rotation.y))
	var reach := book.reach() if brushing else REACH + (.5 if book.blessed("lord") else 0.0)
	var ranked: Array = []
	var result: Array[Vector2i] = []
	# Pieces may be many rooms away from the site where they started.
	for body in loose.motion.nearby(p, reach + .3):
		var i := body.id.x
		var j := body.id.y
		if i != Ledger.FRUIT and book.masks[i] & (1 << j):
			continue
		var angle := 34.0
		if brushing:
			angle = 35.0 + 4.0 * book.levels[0]
			if book.levels[0] >= 4 and i % 6 in [1, 4]:
				angle += 28.0
		var limit := cos(deg_to_rad(angle))
		var spot := loose.spot(i, j)
		var offset := Levels.plan(spot) - p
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
		if _piece_visible(Vector2i(entry[1], entry[2]), entry[3]):
			result.append(Vector2i(entry[1], entry[2]))
			if not many or result.size() >= book.power():
				break
	return result


func _piece_visible(id: Vector2i, spot: Vector3) -> bool:
	if _visible_from_here(spot):
		return true
	# Some desk and hamper colliders include the trim above the top.
	# Only allow the final few inches inside a furnishing in this room.
	if not loose.is_decor(id) or book.poses.has(id) or area_at(plan()) != area_at(Levels.plan(spot)):
		return false
	var origin := eyes.global_position
	return _visible_from_here(spot.move_toward(origin,.46))


func _pick() -> int:
	if robots.held >= 0:
		target_slot = -1
		return -1
	if book.equipped in [Ledger.SURVEY_BELL, Ledger.WASH]:
		target_slot = -1
		return -1
	var hits := _candidates(broom_equipped, false)
	target_slot = -1 if hits.is_empty() else hits[0].y
	return -1 if hits.is_empty() else hits[0].x


func _clear_hand() -> void:
	gear.arms.pickup.stop(gear.arms)
	if is_instance_valid(carried):
		carried.queue_free()
	carried = null


func _throw_hand() -> void:
	var id := book.hand
	if not loose.motion.launch(id):
		notify("Step onto clear ground", .9)
		return
	gear.action("throw")
	_clear_hand()
	if id.x != Ledger.FRUIT:
		size_pile(id.x)
	gear.fill_ratio(float(book.cargo.size()) / book.capacity())
	play("brush", -11, 1.42)
	toast = ""
	delivery_requested = false


func _lift(i: int, slot: int, brushing: bool, resumed: bool = false, from_tree: bool = false) -> void:
	var branch := i == Ledger.FRUIT and (resumed or from_tree)
	var source := orchard.fruit(0 if resumed else slot) if branch else loose.piece(i, slot)
	if not branch:
		source.hide()
		if i == Ledger.FRUIT:
			loose.fallen.erase(Vector2i(i,slot))
			source.queue_free()
	var prop := MeshInstance3D.new()
	prop.mesh = source.mesh
	prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eyes.add_child(prop)
	prop.global_transform = source.global_transform
	if active_bin >= 0:
		prop.global_position = storage.point(active_bin)
	elif focus_kind == "robot" and not resumed:
		prop.global_position = robots.point(focus_index)
	var in_hand := book.hand == Vector2i(i,slot) or (from_tree and book.hand == Vector2i(i,book.harvested-1))
	if in_hand:
		_clear_hand()
		carried = prop
		carried.visible = book.equipped == Ledger.HAND
	if in_hand or (not brushing and book.equipped == Ledger.HAND):
		gear.arms.lift(prop,in_hand,i == Ledger.FRUIT,slot if from_tree else -1,resumed)
	else:
		# Keep gathered pieces in the path of the bristles until the pull.
		prop.top_level = true
		var tween := prop.create_tween()
		if brushing:
			tween.tween_interval(.31*gear._seconds)
		tween.tween_callback(func(): prop.top_level = false)
		var time := minf(.19,.59*gear._seconds) if brushing else .26
		tween.tween_property(prop,"position",Vector3(.48,-.36,-.19),time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(prop,"scale",Vector3.ONE*.025,time)
		tween.tween_callback(prop.queue_free)


func collect(index: int) -> int:
	if index < 0:
		return 0
	var hits := _candidates(false, false)
	if hits.is_empty() or hits[0].x != index:
		return 0
	return _gather(hits, false, true)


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


func _gather(hits: Array[Vector2i], brushing: bool, by_hand := false) -> int:
	var had_offer := book.bell_unlocked()
	var count := 0
	for hit in hits:
		var i := hit.x
		if book.clean(i, hit.y, by_hand) == 0:
			break
		loose.motion.remove(hit)
		count += 1
		if hit == ping_id:
			_end_ping()
		_lift(i, hit.y, brushing)
		if i == Ledger.FRUIT:
			continue
		size_pile(i)
		if book.left[i] == 0:
			var found := book.find_at(i)
			if found >= 0 and not book.discovered(found):
				notify("Nearby   ·   " + str(book.finds[found]["name"]), 3.5)
				marker.position = find_points[found] + Vector3.UP * .38
				marker.visible = true
				marker_fade = .82
				play("ignite")
	if count == 0:
		return 0
	gear.fill_ratio(float(book.trash + book.scrap) / book.capacity())
	play("scrub%d" % randi_range(1, 3), -2, randf_range(.92, 1.09))
	if book.finished_work():
		notify(_completion(), 5)
		play("bell")
	elif book.total_left() == 0:
		notify("All debris gathered   ·   Finish washing and repairs", 4)
	elif not had_offer and book.bell_unlocked():
		notify("Survey Bell available at the Warden   ·   %d gold" % book.BELL_PRICE, 5)
		play("bell")
	elif count > 1:
		notify("%d pieces swept" % count, .65)
	if mode == "walk":
		target = _pick()
	return count


func sell() -> void:
	if book.voyage.away():
		notify(book.voyage.status())
		return
	if book.price() == 0:
		notify("Nothing to deliver")
		return
	if warden.moving:
		notify("Trading resumes at %s" % book.rooms[book.station]["name"])
		return
	if not targeting_warden():
		_end_ping()
		delivery_requested = true
		notify("Follow the gold arrow to Warden")
		return
	var count := mini(book.voyage.space(), book.cargo.size())
	gear.action("give")
	var finished := book.completed
	var gain := book.sell(count)
	book.voyage.accept(count)
	book.save_game()
	for i in range(points.size()):
		size_pile(i,false)
	delivery_requested = false
	warden.paid()
	if is_instance_valid(carried) and book.hand.x < 0:
		carried.material_override = null
		carried.show()
		carried.reparent(self, true)
		var tween := carried.create_tween().set_parallel()
		tween.tween_property(carried, "global_position", warden.global_position, .29)
		tween.tween_property(carried, "scale", Vector3.ONE * .02, .29)
		tween.chain().tween_callback(carried.queue_free)
		carried = null
	gear.fill_ratio(float(book.cargo.size()) / book.capacity())
	notify("+%d gold" % gain)
	if book.levels[1] < 2 and book.gold >= book.cost(1):
		notify("+%d gold   ·   Bag upgrade available" % gain)
	play("sell")
	if book.voyage.away():
		_depart(gain)
	if not finished and book.completed:
		notify(_completion(),6.0)


func _depart(gain: int) -> void:
	dropoff = false
	guide_warden = false
	delivery_requested = false
	notify("+%d gold   ·   Hold full   ·   Warden due back in 1 minute" % gain, 4)
	play("door", -5.0, .75)


func tick_voyage(delta: float) -> void:
	if not book.voyage.away():
		return
	var prior := ceili(book.voyage.seconds / 10.0)
	if book.voyage.tick(delta):
		var delivered := book.receive_order()
		book.save_game()
		sales = "Materials delivered to the workbench" if delivered else "The Warden has returned"
		notify(sales)
		play("bell")
	elif prior != ceili(book.voyage.seconds / 10.0):
		book.save_game()


func trade(all: bool = false) -> void:
	if book.voyage.away():
		sales = book.voyage.status()
		return
	var gain := 0
	var slots := 0
	for index in range(book.finds.size()):
		if (all or selected == index) and slots < book.voyage.space():
			var amount := book.sell_find(index)
			if amount:
				gain += amount
				slots += 1
	if gain > 0:
		gear.action("give")
		book.voyage.accept(slots)
		book.save_game()
		sales = "Sold for %d gold" % gain
		if book.voyage.away():
			_depart(gain)
		play("sell")
	else:
		sales = "No finds available to sell"
	hud.queue_redraw()


func buy(i: int) -> void:
	if book.voyage.away():
		sales = book.voyage.status()
		return
	if not targeting_warden():
		sales = "Aim at the Warden to trade"
		return
	if book.locked(i):
		sales = book.requirement(i)
	elif book.upgrade(i):
		if i == 0 and book.levels[0] == 1:
			book.equip(Ledger.BROOM)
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
				# Only a new click on the Warden can sell cargo. A held or
				# buffered broom stroke must never turn into a deposit.
				deposit_requested = robots.held < 0 and event.button_index == MOUSE_BUTTON_LEFT and focus_kind == "warden"
				if deposit_requested:
					held_button = MOUSE_BUTTON_NONE
					pressed_button = MOUSE_BUTTON_NONE
					return
				held_button = event.button_index
				pressed_button = event.button_index
				nudge_requested = event.button_index == MOUSE_BUTTON_RIGHT and event.shift_pressed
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
	if robots.held >= 0:
		_release_actions()
		if button == MOUSE_BUTTON_LEFT and robots.place():
			gear.action("set")
		return
	if button == MOUSE_BUTTON_RIGHT and book.equipped == Ledger.HAND and book.hand.x >= 0:
		_release_actions()
		if book.stow_hand():
			if is_instance_valid(carried):
				gear.arms.pickup.stow(gear.arms,carried)
				carried = null
			play("paper2",-6,1.08)
			notify("Bagged   ·   %d / %d" % [book.cargo.size(),book.capacity()],1.15)
		return
	if button == MOUSE_BUTTON_RIGHT and book.equipped == Ledger.HAND and not nudge_requested and book.retrieve_last():
		_release_actions()
		_lift(book.hand.x,book.hand.y,false,true)
		play("paper1",-6,1.06)
		toast = ""
		return
	if button == MOUSE_BUTTON_RIGHT and focus_kind == "robot":
		_release_actions()
		_unload_robot()
		return
	# The reticle is on the Warden. Suppress leftover strokes aimed at the floor.
	if button == MOUSE_BUTTON_LEFT and focus_kind == "warden":
		pressed_button = MOUSE_BUTTON_NONE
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
			if primary and book.hand.x >= 0:
				_throw_hand()
				return
			if focus_kind == "olive" and primary:
				_harvest()
				return
			if focus_kind == "lemon" and primary:
				if full:
					notify("Load full", .85)
				elif book.pick_lemon(focus_index,true):
					_lift(Ledger.FRUIT, focus_index, false, false, true)
					orchard.refresh()
					gear.fill_ratio(float(book.cargo.size()) / book.capacity())
					play("paper1", -6, 1.15)
					notify("Lemon picked   ·   %d gold" % book.LEMON_PRICE, 1.2)
				return
			if target < 0:
				return
			if primary:
				if full:
					notify("Load full", .85)
				else:
					collect(target)
			else:
				var forward := Vector2(-sin(player.rotation.y), cos(player.rotation.y))
				gear.action("push")
				loose.motion.nudge(Vector2i(target, target_slot), forward)
		Ledger.BROOM:
			if not primary and full:
				if first:
					notify("Load full", .85)
				return
			sweep(primary)
		Ledger.ROLL:
			if target < 0 or target_slot < 0:
				notify("Aim at a clump of loose debris")
				return
			var id := Vector2i(target, target_slot)
			if primary:
				var count := loose.wrap_clump(id)
				if count > 0:
					gear.action("pack")
					if book.stored(ping_id) >= Ledger.SACK_BIN:
						ping_id = id
					_sync_gear()
					play("paper2")
					notify("Tied %d pieces   ·   %d bags left" % [count,book.bags_left])
				else:
					notify("Gather two or more loose pieces together")
			elif loose.untie(id):
				gear.action("open")
				play("paper1")
				notify("Sack opened")
			else:
				notify("Aim at a tied sack with space around it")
		Ledger.SURVEY_BELL:
			if primary:
				ring_bell()
			else:
				silence_bell()


func _input(event: InputEvent) -> void:
	if mode == "walk" and (death_token.striking() or sanshi.striking() or lazarus.busy()):
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			back()
		return
	if mode == "coyote":
		coyote.handle(event)
		return
	if mode == "ride":
		return
	if event is InputEventMouseMotion and mode == "walk" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-event.relative.x * .00225)
		eyes.rotation.x = clampf(eyes.rotation.x - event.relative.y * .00225, -1.53, 1.5)
	elif event is InputEventMouseButton and mode == "walk":
		if not naddaha.compelled() and (not book.nile.hauling or event.button_index == MOUSE_BUTTON_MIDDLE):
			_mouse(event)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			back()
			return
		if mode == "walk" and naddaha.compelled() and event.keycode != KEY_I:
			return
		if event.keycode == KEY_I and mode in ["walk","pouch","shrine","field_kit"]:
			open("field_kit")
			return
		if mode == "documents":
			if event.keycode in [KEY_E,KEY_J]:
				back()
			return
		if mode in ["storage", "bench", "shrine", "field_kit", "recipes", "bless", "offering", "offerings", "firepit"]:
			if event.keycode == KEY_E:
				back()
			return
		if mode in ["front", "restart"]:
			return
		match event.keycode:
			KEY_Q:
				if mode == "walk" and book.drop_bag():
					naddaha.reset()
					notify("The bag is back at the winch.")
			KEY_SPACE:
				if mode == "walk":
					jump_requested = true
			KEY_E:
				if mode == "walk":
					tap = true
			KEY_TAB:
				if mode in ["walk", "pause", "kit"]:
					open("kit")
			KEY_G: toggle_ward()
			KEY_P: open("prayers")
			KEY_N: open("notes")
			KEY_J: open("documents")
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
	# Aim and collisions always use the current simulation position.
	eyes.position = _eye_mount
	_last_feet = player.position
	# A round trip continues while the player reads, inventories or shops.
	# Tick flight and doors together so the drone can clear each threshold.
	if mode != "front" and book.voyage.away():
		tick_voyage(delta)
		if mode != "walk":
			doors.tick(delta)
			warden.tick(delta)
	if mode in ["walk", "ride"]:
		var ward := book.ward_lit
		var ripe_olives := book.rites.olive_time.count(0.0)
		if book.tick_hours(delta):
			_sync_gear()
			notify("Consecrated oil spent   ·   The ward has faded" if ward else "The lantern has burned through its lamp oil", 3.0)
		if book.rites.olive_time.count(0.0) != ripe_olives:
			olive.refresh()
		if floori(book.hours.time * 60.0) != _last_sky:
			_sunlight()
	if mode == "ride":
		if lift.step(delta):
			_show("walk")
			area = area_at(plan())
			last_goal = -1
			_guide()
		return
	if mode != "walk":
		return
	if lazarus.busy():
		lazarus.tick(delta)
		return
	if sanshi.striking():
		sanshi.tick(delta)
		return
	if death_token.striking():
		death_token.tick(delta)
		return
	if book.fruit_time.max() > 0.0:
		var ripe := book.fruit_time.count(0.0)
		book.tick_fruit(delta)
		if book.fruit_time.count(0.0) != ripe:
			orchard.refresh()
	var direction := Vector3(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), 0,
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	).normalized()
	var speed := 5.6 if Input.is_key_pressed(KEY_SHIFT) else 3.2
	var wish := player.transform.basis * direction * speed
	wish = naddaha.guide(wish,delta)
	if naddaha.compelled() or naddaha.hauling():
		jump_requested = false
	player.velocity.x = move_toward(player.velocity.x, wish.x, delta * 26)
	player.velocity.z = move_toward(player.velocity.z, wish.z, delta * 26)
	var landing := player.velocity.y < -3.0
	if player.is_on_floor():
		player.velocity.y = 4.95 if jump_requested else -1.0
	else:
		player.velocity.y -= 18.0 * delta
	jump_requested = false
	var old := plan()
	player.move_and_slide()
	if catacombs.tick(delta) or naddaha.tick(delta):
		return
	if catacombs.inside():
		lazarus.tick(delta)
	if death_token.tick(delta) or sanshi.tick(delta) or coyote.tick(delta):
		return
	if not catacombs.inside() and not cellar.inside() and player.position.y < Levels.HEIGHTS[level] - 2.0:
		player.position = START if level == 0 else Levels.point(Levels.STOPS[level], .03)
		_last_feet = player.position
		player.velocity = Vector3.ZERO
	var here := plan()
	doors.tick(delta)
	loose.motion.step(old if player.is_on_floor() else here, here, delta)
	robots.tick(delta)
	if spirits.tick(delta,_daylight):
		return
	_tick_ping(delta)
	var current := area_at(here)
	if current != area:
		area = current
		if area in [1, 6, 11] and randf() < .28:
			play("creak", -12)
	if player.is_on_floor():
		footfall += old.distance_to(here)
		if landing or footfall >= (1.67 if speed > 4 else 1.41):
			footfall = 0.0
			stride = (stride + randi_range(1, 2)) % 3
			var shoe := "carpet" if area in [1, 2, 3, 4, 6, 7, 8] else "stone"
			play(("gravel" if level == 0 and here.y < 0 and not catacombs.inside() else shoe) + str(stride + 1), -7, randf_range(.94, 1.06))
	_walk_speed = old.distance_to(here) / maxf(delta, .0001) if player.is_on_floor() else 0.0
	if station_order:
		if book.levels[3] < 2:
			notify("Station permit   ·   Requires Warden II")
		elif warden.moving:
			notify("Warden in transit")
		elif level != 0 or cellar.inside() or catacombs.inside():
			notify("The Warden takes ground floor posts only")
		elif area == book.station:
			notify("Warden already stationed here")
		elif warden.dispatch(area):
			notify("Station assigned   ·   %s" % book.rooms[area]["name"])
		else:
			notify("Station unavailable")
	warden.tick(delta)
	dropoff = _in_range()
	target = -1 if naddaha.hauling() or naddaha.compelled() else _pick()
	_focus_interaction()
	wait = maxf(0, wait - delta)
	station_order = false
	if tap:
		_release_actions()
		interact()
		if mode != "walk":
			return
	elif deposit_requested:
		deposit_requested = false
		if focus_kind == "warden":
			sell()
	elif not naddaha.hauling() and not naddaha.compelled():
		_wash_step(delta)
		_use_tool()
	loose.highlight(-1 if focus_kind == "warden" else target, target_slot)

	_guide()
	var offset := guide - here
	guide_angle = wrapf(atan2(offset.x, offset.y) + player.rotation.y, -PI, PI)


func _process(delta: float) -> void:
	# Interpolate translation between fixed ticks, keeping mouse look immediate.
	# Snap to the mount at rest, on a teleport or while a menu is open.
	var back := _last_feet - player.position
	if mode in ["walk", "ride"] and not back.is_zero_approx() and back.length_squared() < .09:
		eyes.position = _eye_mount + player.basis.inverse() * back * (1.0 - Engine.get_physics_interpolation_fraction())
	else:
		eyes.position = _eye_mount
	if mode == "walk":
		naddaha.apply_camera()
		gear.stride(_walk_speed, delta)
		if lamp.visible:
			var t := Time.get_ticks_msec() * .001
			var flicker := 1.0 + .021 * sin(8.5 * t) + .014 * sin(17.4 * t + sin(3.5 * t))
			_flame(flicker)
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
		exterior = move_toward(exterior, 0.0 if catacombs.inside() or cellar.inside() else (1.0 if level == 2 else smoothstep(-2.0, 2.0, player.position.z)), delta * .68)
		_ambient()
	if not voices.is_empty():
		ambience.volume_db = -80.0 if muted else linear_to_db(maxf(.0001, 1.0 - exterior)) - 2.0
		yard.volume_db = -80.0 if muted else linear_to_db(maxf(.0001, exterior)) - 2.0
	hud.queue_redraw()
