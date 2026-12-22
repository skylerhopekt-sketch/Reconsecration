extends SceneTree
## Exercise the player's real reticle and sponge on every headstone and sink.
const Scene := preload("res://temple.tscn")
const Levels := preload("res://scripts/levels.gd")
var game
var failures := 0
var path := "user://extra-wash-%d.json" % Time.get_ticks_usec()


func _initialize() -> void:
	Engine.physics_ticks_per_second = 120
	Engine.time_scale = 6.
	Engine.max_physics_steps_per_frame = 32
	run.call_deferred()


func check(value: bool, message: String) -> void:
	if not value:
		push_error(message)
		failures += 1


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func stand(at: Vector3, point: Vector3) -> void:
	game.level = Levels.layer(Levels.plan(at))
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	await ticks(4)
	var d: Vector3 = point - game.eyes.global_position
	game.player.rotation.y = atan2(-d.x,-d.z)
	game.eyes.rotation.x = atan2(d.y, Vector2(d.x,d.z).length())
	await ticks(2)


func mouse(button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	root.push_input(event, true)


func surfaces() -> void:
	var wash = game.washing
	var extra = wash._extra
	var book = game.book
	for site in game.points.size():
		if book.gold >= book.KIT_PRICE:
			break
		if book.clean(site) > 0:
			book.sell()
	game.loose.reset()
	check(book.take_kit(), "Buy a wash kit with salvage proceeds")
	game.equip(book.WASH)
	var start: Vector2i = game._nearest_cell(Levels.plan(game.START))
	check(extra.MARKS.size() == 87 and extra._hulls.size() == 87, "Every plot and basin has its own location")
	check(extra._materials.size() == 13, "All dirt, stone and ceramic finishes present")
	var finish: Shader = extra._materials.values()[0].shader
	check(not finish.get_shader_uniform_list().is_empty(), "Parse surface shader")
	for i in extra.MARKS.size():
		var index: int = wash.EXTRA_START + i
		var label: String = wash.label(index)
		var at: Vector3 = wash.approach(index)
		var cell: Vector2i = game._nearest_cell(Levels.plan(at))
		check(not game.grid.get_id_path(start, cell).is_empty(), "Route to " + label)
		var ping: Vector2i = game._nearest_cell(Levels.plan(wash.point(index)))
		check(not game.grid.get_id_path(start, ping).is_empty(), "Survey path to " + label)
		await stand(at, wash.point(index))
		check(game.focus_kind == "wash" and game.focus_index == index, "Aim at " + label)
		if game.suds == 0:
			mouse(MOUSE_BUTTON_RIGHT, true)
			mouse(MOUSE_BUTTON_RIGHT, false)
			await ticks(2)
		if i in [0, 84]:
			mouse(MOUSE_BUTTON_LEFT, true)
			await ticks(10)
			check(extra._clean[i] > 0. and extra._clean[i] < 1., "Scrub in progress on " + label)
			mouse(MOUSE_BUTTON_LEFT, false)
			await ticks(2)
			check(extra._clean[i] == 0. and not book.restore.washed[index], "Interrupted wash on " + label)
		var work: int = book.work_done()
		mouse(MOUSE_BUTTON_LEFT, true)
		await ticks(32)
		mouse(MOUSE_BUTTON_LEFT, false)
		await ticks(2)
		check(book.restore.washed[index] and extra.focus() == -1, "Complete " + label)
		check(book.work_done() == work + book.restore.wash_points(index), "Credit just " + label)
		for mat: ShaderMaterial in extra._materials.values():
			var states: PackedFloat32Array = mat.get_shader_parameter("clean")
			check(states[i] == 1. and states.count(1.) == i + 1, "Isolated finish on " + label)
	var loaded = game.Ledger.new(path)
	check(loaded.load_game() and loaded.restore.washed == book.restore.washed, "All 87 sites survive reload")
	game.restart()
	check(extra._clean.count(0.) == 87, "Restart resets every grave and sink")


func run() -> void:
	game = Scene.instantiate()
	game.save_path = path
	root.add_child(game)
	# Begin the long cemetery circuit at dawn.
	game.book.hours.time = 7.0
	game._sunlight()
	game.open("walk")
	await surfaces()
	# Isolate the two manual clappers from the periodic peal. The physical
	# scrub and the cursed peal are exercised together in death_token.gd.
	var book = game.book
	check(book.claim_find(0) and book.sell_find(0) == 45,"Sell the portrait")
	book.pyre.trees[1] = 3
	book.pyre.inherited[1] = true
	game.orchard.refresh()
	check(book.pick_lemon(0) and book.sell() == 15,"Fund the kit")
	check(book.take_kit() and book.wash_bell(),"Lift the curse before timing manual strokes")
	game.death_token.reset()
	await bells()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Checked 84 graves, 3 sinks and 2 bells, failures ", failures)
	quit(1 if failures else 0)


func strike() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_E
	for down in [true, false]:
		event.pressed = down
		root.push_input(event, true)
	await ticks(3)


func bells() -> void:
	var peal = game.bells
	var work: int = game.book.work_done()
	for i in 2:
		var name: String = peal.label(i)
		var arm: Node3D = peal._arms[i]
		var voice: AudioStreamPlayer3D = peal._voices[i]
		var wav := voice.stream as AudioStreamWAV
		var pcm := wav.data
		check(wav.get_length() >= 4. and pcm.decode_s16(1400) != 0, "Synthesized tone for " + name)
		check(arm.get_child_count() == 1 + i, "Original clapper on " + name)
		if i == 0:
			var tongue: Mesh = arm.get_child(0).mesh
			check(tongue.get_surface_count() == 2, "Iron shaft and rusted tip")
			var chamber: Mesh = game.get_node("Architecture/Bell chamber - the great bell").mesh
			check(chamber.surface_find_by_name("rag") >= 0, "Haul rope remains in chamber")
		await stand(peal.APPROACHES[i], peal.POINTS[i])
		check(game.focus_kind == "bell" and game.focus_index == i, "Aim at " + name)
		await strike()
		check(arm.rotation.length() > .04, "E swings " + name)
		await ticks(5)
		check(voice.playing, "Strike sounds on " + name)
		game.muted = true
		await ticks(2)
		check(not voice.playing, "Mute " + name)
		await ticks(82)
		check(arm.rotation.is_zero_approx(), "Clapper settles on " + name)
		await strike()
		await ticks(5)
		check(not voice.playing, "Silent strike on " + name)
		game.muted = false
		game.player.rotation.y += PI
		await ticks(2)
		check(peal.focus() < 0, "Face away from " + name)
	check(game.book.work_done() == work, "Ringing preserves work credit")
