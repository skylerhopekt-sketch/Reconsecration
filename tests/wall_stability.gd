extends SceneTree
## Use --fixed-fps 120 for the motion test. With a Forward+ display,
## -- --pixels also measures frame-to-frame variation on the actual walls.
const Scene := preload("res://temple.tscn")
const Levels := preload("res://scripts/levels.gd")
# Sample after the game applies its render pose, including on frames
# that have just advanced the physics simulation.
class Probe extends Node:
	signal sampled
	func _process(_delta: float) -> void:
		sampled.emit()

var probe := Probe.new()
var game
var errors := 0
var path := "user://wall-stability-%d.json" % Time.get_ticks_usec()


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		if errors < 8:
			push_error(label)


func face(index: int) -> void:
	var wash = game.washing
	var at: Vector3 = wash.approach(index)
	game.level = Levels.layer(Levels.plan(at))
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	for i in 12:
		await physics_frame
	var delta: Vector3 = wash.point(index) - game.eyes.global_position
	game.player.rotation.y = atan2(-delta.x,-delta.z)
	game.eyes.rotation.x = atan2(delta.y, Vector2(delta.x,delta.z).length())
	for i in 4:
		await physics_frame


func walk() -> void:
	# The interpolation measurement needs a straight, level stretch of
	# nave, clear of the slope outside the new office.
	game.player.position = Vector3(0, .03, -2)
	game.player.rotation = Vector3.ZERO
	game.player.velocity = Vector3.ZERO
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	for i in 14:
		await physics_frame
	await probe.sampled
	var start: Vector3 = game.eyes.global_position
	var previous := start
	var moving := 0
	var longest := 0.0
	for i in 120:
		await probe.sampled
		var current: Vector3 = game.eyes.global_position
		var step := current.distance_to(previous)
		moving += int(step > .0001)
		longest = maxf(longest,step)
		previous = current
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	print("Walk at 120 fps | moving frames ",moving," | max step ",longest," | distance ",previous.distance_to(start))
	check(moving >= 119 and longest < .028 and absf(previous.distance_to(start)-3.2) < .04, "Smooth translation between physics ticks")


func steady() -> void:
	await walk()
	var count := 0
	for clean in [false,true]:
		game.book.restore.washed.fill(clean)
		game.washing.refresh()
		for i in game.washing.EXTRA_START:
			if game.washing.MARKS[i][2] == Vector3.UP:
				continue
			await face(i)
			var initial: Transform3D = game.eyes.global_transform
			for frame in 36:
				await probe.sampled
				check(game.eyes.global_transform.is_equal_approx(initial),"Idle camera at wall %d" % i)
			count += 1
	check(count == 100, "Every wall before and after cleaning")
	game.restart()
	check(game.eyes.position == game._eye_mount, "Reset discards movement history")
	print("Idle views | ",count," wall states")


func pixel_sample() -> float:
	# Keep the wall centre in frame and omit the HUD, lamp and handheld gear.
	for i in 10:
		await RenderingServer.frame_post_draw
	var previous := PackedByteArray()
	var total := 0
	for i in 7:
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		var patch := frame.get_region(Rect2i(frame.get_size()/2-Vector2i(96,64),Vector2i(192,128)))
		patch.convert(Image.FORMAT_RGB8)
		var pixels := patch.get_data()
		if not previous.is_empty():
			for k in pixels.size():
				total += absi(pixels[k] - previous[k])
		previous = pixels
	return total / (6.0 * previous.size())


func compare_pixels() -> void:
	var method := RenderingServer.get_current_rendering_method()
	check(method == "forward_plus", "Use the desktop Forward+ renderer")
	print("Wall renderer | ",method," | ",RenderingServer.get_video_adapter_name())
	for i in [2,18]:
		await face(i)
		for clean in [false,true]:
			game.book.restore.washed[i] = clean
			game.washing.refresh()
			# Only the test process ever re-enables the old sampling mode.
			root.use_taa = true
			var temporal := await pixel_sample()
			root.use_taa = false
			var fixed := await pixel_sample()
			print("Wall pixels | ",i," clean=",clean," mean absolute channel change (0-255) | temporal=",temporal," fixed=",fixed)
			check(fixed < .5, "Stationary wall should be stable across rendered frames")


	# Watch the contact lines on both sides of the entrance, a shelf end
	# and the new lift sill. Let the camera settle after each move.
	for sample in [
		["Porch",0,Vector3(1.1,.03,5.4),Vector3(2.42,2.21,.68)],
		["Inner jamb",0,Vector3(-.35,.03,-3.45),Vector3(-2.1,1.47,0)],
		["West portal",0,Vector3(-5.1,.03,-1.56),Vector3(-7.8,2.03,-2.98)],
		["Shelf end",1,Vector3(-18.5,5.63,-16.4),Vector3(-21.5,7.16,-17.2)],
		["Lift sill",1,Vector3(-10.03,5.63,-1.8),Vector3(-12.77,5.61,-1.94)]
	]:
		game.level = sample[1]
		game.player.position = sample[2]
		game.player.velocity = Vector3.ZERO
		var offset: Vector3 = sample[3] - game.player.position - game._eye_mount
		game.player.rotation.y = atan2(-offset.x,-offset.z)
		game.eyes.rotation.x = atan2(offset.y, Vector2(offset.x,offset.z).length())
		var delta := await pixel_sample()
		print("Architecture pixels | ",sample[0]," | mean channel change=",delta)
		check(delta < .5, "%s should stay stable" % sample[0])


func run() -> void:
	check(not root.use_taa and root.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA, "Fixed sampling with FXAA")
	game = Scene.instantiate()
	game.save_path = path
	root.add_child(game)
	game.add_child(probe)
	game.open("walk")
	game.hud.hide()
	if "--pixels" in OS.get_cmdline_user_args():
		await compare_pixels()
	else:
		await steady()
	game.queue_free()
	await process_frame
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if errors == 0:
		print("PASS | steady wall views")
	quit(1 if errors else 0)
