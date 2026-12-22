extends SceneTree
## Photometry check on the same patch of paving at midday and at midnight.
## Sample the world only. The HUD, gloves and transient effects skew the mean.
const Scene := preload("res://temple.tscn")
var game
var slot := "user://court-views-%s.json" % Time.get_ticks_usec()


func _initialize() -> void:
	run.call_deferred()


func luminance() -> float:
	for i in 4:
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var area := Rect2i(frame.get_size()/4,frame.get_size()/2)
	var sum := 0.0
	for x in range(area.position.x,area.end.x):
		for y in range(area.position.y,area.end.y):
			sum += frame.get_pixel(x,y).get_luminance()
	return sum/area.get_area()


# Measure the real Forward+ shot and the paper overlay at the same resolution.
# Keep the frame in memory. Only colour statistics leave this test.
func mean_colour(frame: Image, rect: Rect2) -> Color:
	var area := Rect2i(rect.position*Vector2(frame.get_size()),rect.size*Vector2(frame.get_size()))
	var sum := Color(0,0,0,0)
	for x in range(area.position.x,area.end.x):
		for y in range(area.position.y,area.end.y):
			sum += frame.get_pixel(x,y)
	return sum/float(area.get_area())


func capture() -> Image:
	for i in 2:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func sample(rect: Rect2) -> float:
	await RenderingServer.frame_post_draw
	var frame := await capture()
	return mean_colour(frame,rect).get_luminance()


func courtyard_fence() -> bool:
	# Look through the north rails in daylight, with the stone walls behind
	# them. Cover both wings and the join beside the west service tower.
	var verge := game.courtyard.get_node_or_null("NorthVerge") as MeshInstance3D
	if not verge or not verge.is_visible_in_tree():
		return false
	var cover := (verge.global_transform * verge.get_aabb()).grow(.01)
	var ok := true
	for place: Vector3 in [Vector3(-17.5,.03,2.25), Vector3(-11.6,.03,2.8),
			Vector3(14.,.03,2.25), Vector3(18.25,.03,2.8), Vector3(15.6,.03,5.65)]:
		game.player.position = place
		game.player.velocity = Vector3.ZERO
		game.player.rotation = Vector3.ZERO
		game.eyes.rotation = Vector3.ZERO
		if place.z < 2.5:
			# Aim between the bars at the exposed gap below the wings.
			var moss := Vector3(place.x,-.06,-3.)
			game.eyes.look_at(moss)
			ok = ok and cover.has_point(moss) and cover.has_point(Vector3(place.x,-.06,0.))
		if place.z > 5.:
			# Both belfry windows and the eaves viewed through the rail at 07:34.
			game.book.hours.time = 7. + 34./60.
			game._sunlight()
			game.eyes.look_at(Vector3(26.5,4.45,-3.3))
		game.player.reset_physics_interpolation()
		await physics_frame
		var frame := await capture()
		# Leave the skyline and the paving out of the sample. The iron and
		# stone should have contrast without patches of saturated purple.
		var size := frame.get_size()
		var patch := Rect2i(size.x/8, size.y/3, size.x*3/4, size.y*2/5)
		if place.z > 5.:
			patch = Rect2i(size.x/4,size.y/4,size.x*5/8,size.y/3)
		var purple := 0
		var dim := 1.
		var bright := 0.
		for row in range(patch.position.y,patch.end.y):
			for col in range(patch.position.x,patch.end.x):
				var c := frame.get_pixel(col,row)
				var light := c.get_luminance()
				dim = minf(dim,light)
				bright = maxf(bright,light)
				if c.b > .44 and c.b > c.g+.18 and c.r > c.g+.12 and c.b > c.r-.1:
					purple += 1
		print("Court fence | x %.2f | purple pixels %d / %d | contrast %.3f" % [place.x,purple,patch.get_area(),bright-dim])
		ok = ok and bright-dim > .08 and purple < patch.get_area()*.001
	return ok


func altar() -> bool:
	game.toggle_ward()
	game.hud.show()
	game.player.position = Vector3(0,.035,-25.33)
	game.player.rotation.y = 0.
	game.eyes.rotation.x = 0.
	for i in 5:
		await physics_frame
	if game.mode != "coyote":
		push_error("Missing sanctuary shot")
		return false
	var scene = game.coyote
	scene.line = 3
	scene._process(2.)
	var face := await sample(Rect2(.419,.207,.162,.248))
	var letterbox := await sample(Rect2(.15,.008,.7,.025))
	scene.line = scene.lines.size()
	scene._age = 0.
	scene._process(1.2)
	scene._process(1.6)
	for i in 4:
		await physics_frame
	if game.focus_paper != "nile_cotton":
		push_error("Missing altar pickup")
		return false
	game.interact()
	var sheet := await sample(Rect2(.36,.39,.28,.40))
	var room := await sample(Rect2(.77,.39,.17,.40))
	print("Sanctuary luminance | Coyote %.4f | top bar %.4f | document %.4f | background %.4f" % [face,letterbox,sheet,room])
	return face > letterbox+.10 and sheet > .62 and sheet > room+.22


func bell_chamber() -> bool:
	# Keep a fixed view of the actual casting at midnight. Change only the
	# shader and actor between shots so a lamp cannot stand in for the eye.
	game.open("walk")
	game.hud.hide()
	game.player.position = Vector3(32,.03,-8)
	game.player.rotation.y = -PI*.5
	game.eyes.rotation.x = .4
	for i in 3:
		await physics_frame
	game.set_physics_process(false)
	game.set_process(false)
	game.lamp.hide()
	game.lantern_glow.hide()
	var camera: Camera3D = game.eyes
	camera.fov = 45.
	camera.look_at(Vector3(35.18,3.,-8))
	var token = game.death_token
	token.show()
	token.eye.set_wash(0.)
	token.eye.set_open(0.)
	token.apparition.hide()
	var closed := await capture()
	token.eye.set_open(1.)
	var opened := await capture()
	# The centre of the open eye is a dark pupil. Measure the white beside it.
	var patch := Rect2(.548,.461,.024,.062)
	var gain := mean_colour(opened,patch).get_luminance()-mean_colour(closed,patch).get_luminance()
	var lid := mean_colour(closed,Rect2(.445,.504,.11,.042))
	var blood := lid.r-maxf(lid.g,lid.b)
	token.eye.set_wash(1.)
	var figure = token.apparition
	figure.global_position = camera.global_position-camera.global_basis.z*.74
	figure.look_at(camera.global_position,Vector3.UP,true)
	figure.scale = Vector3.ONE
	figure.pose(1.,0.)
	figure.show()
	var strike := await capture()
	var gaze := mean_colour(strike,Rect2(.455,.425,.09,.12))
	var ember := gaze.r-maxf(gaze.g,gaze.b)
	var bone := mean_colour(strike,Rect2(.44,.315,.12,.065)).get_luminance()
	print("Bell Chamber | blood %.4f | opening gain %.4f | ember %.4f | brow %.4f" % [blood,gain,ember,bone])
	return blood > .025 and gain > .10 and ember > .065 and bone > .07


func vessel() -> bool:
	# A fixed view should show both the fruit and the spectral mouth. Compare
	# the same pixels after the ritual, keeping the camera and clock still.
	game.death_token.hide()
	game.level = 0
	var actor = game.sanshi
	var altar: Node3D = actor.altars[0]
	game.player.position = altar.position+altar.basis.z*2.94
	game.player.rotation = Vector3.ZERO
	var camera: Camera3D = game.eyes
	camera.fov = 51.
	camera.look_at(altar.to_global(Vector3(0,1.21,.34)))
	game.player.reset_physics_interpolation()
	actor.tick(0.)
	var fruit := mean_colour(await capture(),Rect2(.405,.605,.19,.135))
	# The viewport's logical window is larger than the test render target.
	# Centre the lens on the mouth and compare normalized image coordinates.
	camera.look_at(actor.worms[0].global_position)
	var first := await capture()
	var mouth := Vector2(.5,.5)
	actor.worms[0].hide()
	var empty := await capture()
	var contrast := 0.
	for i in 11:
		for j in 11:
			var region := Rect2(mouth+Vector2((i-5)*.006,(j-5)*.01),Vector2(.006,.01))
			contrast += absf(mean_colour(first,region).get_luminance()-mean_colour(empty,region).get_luminance())
	contrast /= 121.
	print("Vessels | offerings %.4f | worm contrast %.4f" % [fruit.get_luminance(),contrast])
	return fruit.get_luminance() > .03 and contrast > .018


func roots() -> bool:
	# At night the jars should still be identifiable in the cave lamps.
	game.book.archive.discover("witch_jars")
	game.book.read_page("witch_jars")
	game.cellar._cross(true)
	game._sleep_fade.hide()
	var camera: Camera3D = game.eyes
	var hall = game.cellar._hall
	var ok := true
	for i in 2:
		var at: Vector3 = game.cellar.Cavern.JARS[i]
		var direction := Vector3.LEFT if i == 0 else Vector3.FORWARD
		game.player.position = Vector3(at.x,-7.97,at.z)+direction*1.42
		camera.look_at(at)
		game.player.reset_physics_interpolation()
		var before := await capture()
		hall._jars[i].hide()
		var after := await capture()
		var contrast := 0.
		for x in 10:
			for y in 10:
				var patch := Rect2(.45+.01*x,.40+.02*y,.01,.02)
				var diff := mean_colour(before,patch)-mean_colour(after,patch)
				contrast += maxf(absf(diff.r),maxf(absf(diff.g),absf(diff.b)))/100.
		hall._jars[i].show()
		var brightness := mean_colour(before,Rect2(.45,.4,.1,.2)).get_luminance()
		print("Root jar %d | colour change %.4f | luminance %.4f" % [i,contrast,brightness])
		ok = ok and contrast > .015 and brightness > .02
	return ok


func ossuary() -> bool:
	# Keep the midnight lighting and frame both eyes through a narrow lens.
	# Count only red pixels that turn pale in the same place after relighting.
	game.cellar.reset()
	game.book.archive.discover("lazarus")
	game.book.read_page("lazarus")
	game.catacombs._gate = 0
	game.catacombs._cross()
	game.catacombs._gate = -1
	game.player.position = Vector3(-20.2, -13., 55.63)
	game.player.rotation = Vector3.ZERO
	var vigil = game.lazarus
	vigil.tick(.01)
	if game.book.ward_lit or not vigil.actor.is_visible_in_tree():
		return false
	var camera: Camera3D = game.eyes
	camera.fov = 16.
	var face: Node3D = vigil.actor._face
	camera.look_at(face.to_global(Vector3(0,0,.112)))
	game.player.reset_physics_interpolation()
	vigil.actor.reset_physics_interpolation()
	await RenderingServer.frame_post_draw
	var bound := await capture()
	game.book.lazarus.tapers.fill(game.book.Lazarus.Stage.WHITE)
	vigil.tick(0.)
	await RenderingServer.frame_post_draw
	var freed := await capture()
	game.book.lazarus.tapers.fill(game.book.Lazarus.Stage.BLACK)
	var width := bound.get_width()
	var height := bound.get_height()
	var ok := true
	for side: int in [-1, 1]:
		var changed := 0
		var peak := -1.
		var before := Color.BLACK
		var after := Color.BLACK
		for offset in range(int(width*.01), int(width*.065)):
			var x: int = width/2 + side*offset
			for y in range(int(height*.43), int(height*.58)):
				var a := bound.get_pixel(x, y)
				var b := freed.get_pixel(x, y)
				var score := a.r - maxf(a.g,a.b) + b.g - a.g
				if score > peak:
					peak = score
					before = a
					after = b
				if a.r > .5 and a.r > maxf(a.g, a.b)+.22 and b.g > a.g+.18 and b.r > .45:
					changed += 1
		print("Ossuary | eye %d | red to pale pixels %d | %s to %s" % [side, changed, before.to_html(false), after.to_html(false)])
		ok = ok and changed >= 6
	return ok and vigil.actor.is_visible_in_tree()


func distance_rgb(a: Color, b: Color) -> float:
	return maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b)))


func bottle_grip() -> bool:
	# Isolate the actual glove and pickup on an evenly lit backdrop. Each
	# mesh must obscure part of the other where their silhouettes overlap.
	game.catacombs.reset()
	game.book.hours.time = 12.
	game._sunlight()
	game.player.position = Vector3(-13.4,.03,12.5)
	var camera: Camera3D = game.eyes
	camera.rotation = Vector3.ZERO
	camera.fov = 73.
	camera.cull_mask = 1 << 17
	var studio := Environment.new()
	studio.background_mode = Environment.BG_COLOR
	studio.background_color = Color("27bdec")
	studio.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	studio.ambient_light_color = Color.WHITE
	studio.ambient_light_energy = .95
	camera.environment = studio
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	game.gear.show()
	for i in game.book.left.size():
		for j in game.book.units(i):
			if game.book.kind(Vector2i(i,j)) == "Bottle" and game.book.clean(i,j,true):
				game._lift(i,j,false,true)
				break
		if is_instance_valid(game.carried):
			break
	if not is_instance_valid(game.carried):
		return false
	game.gear.stride(0.,1.)
	var hand: MeshInstance3D = game.gear.arms._right
	var bottle: MeshInstance3D = game.carried
	hand.layers = camera.cull_mask
	bottle.layers = camera.cull_mask
	game.player.reset_physics_interpolation()
	var both := await capture()
	bottle.hide()
	var glove := await capture()
	hand.hide()
	bottle.show()
	var glass := await capture()
	var background := both.get_pixel(0,0)
	var fingers_front := 0
	var glass_front := 0
	for y in range(both.get_height()/3,both.get_height()):
		for x in range(both.get_width()/2,both.get_width()):
			var a := glove.get_pixel(x,y)
			var b := glass.get_pixel(x,y)
			if distance_rgb(a,background) < .12 or distance_rgb(b,background) < .12 or distance_rgb(a,b) < .08:
				continue
			var visible := both.get_pixel(x,y)
			if distance_rgb(visible,a) < .03:
				fingers_front += 1
			elif distance_rgb(visible,b) < .03:
				glass_front += 1
	print("Bottle grip | fingers over glass %d | glass over palm %d" % [fingers_front,glass_front])
	return mini(fingers_front,glass_front) >= 8


func hunter() -> bool:
	# A real rendered contact frame, including the full-screen impact pass.
	game.set_physics_process(false)
	game.spirits.show()
	game._sleep_fade.hide()
	var mask = game.spirits.mask
	mask.begin()
	mask.step(.21)
	var frame := await capture()
	var size := frame.get_size()
	var eyes := [0,0]
	var bone := 0
	for y in range(size.y/12, size.y*3/4):
		for x in range(size.x/5, size.x*4/5):
			var c := frame.get_pixel(x,y)
			if c.r > .42 and c.r - maxf(c.g,c.b) > .16:
				eyes[int(x > size.x/2)] += 1
			if c.get_luminance() > .38:
				bone += 1
	print("Hunter | red eyes %s | lit mask %d" % [eyes,bone])
	mask.close()
	game.scare.finish()
	return eyes.min() > 14 and bone > 1000 and game.eyes.current


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	game.hud.hide()
	game.gear.hide()
	game.spirits.hide()
	game.book.hours.time = 12
	game._sunlight()
	var fence := await courtyard_fence()
	if not fence:
		push_error("Check the temple walls and ironwork through the north courtyard fence")
	game.player.position = Vector3(-13.4,.03,12.5)
	game.player.rotation.y = -PI*.5
	game.eyes.rotation = Vector3(-.69,0.,0.)
	game.book.hours.time = 12
	game._sunlight()
	var noon := await luminance()
	game.book.hours.time = 0
	game._sunlight()
	var dark := await luminance()
	game.book.claim_find(0)
	game.book.sell_find(0)
	game.book.buy_lantern()
	game._sync_gear()
	var ordinary := await luminance()
	game.book.buy_supply("olive_oil")
	game.book.consecrate("supply:olive_oil:1",["lord"])
	game.toggle_ward()
	var protected := await luminance()
	var pass_test := dark < noon*.45 and protected > dark*1.4 and ordinary > protected
	print("Mean paving luminance | noon %.4f | dark %.4f | lamp %.4f | ward %.4f" % [noon,dark,ordinary,protected])
	var readable := await altar()
	if not readable:
		push_error("Sanctuary or page contrast")
	var visible_bell := await bell_chamber()
	if not visible_bell:
		push_error("Check the painted lids, opening eye and apparition in the Bell Chamber")
	var visible_shrine := await vessel()
	if not visible_shrine:
		push_error("Check the offerings and worm in the Nave")
	var visible_jars := await roots()
	if not visible_jars:
		push_error("Check both jars in the root cavern by lamplight")
	var visible_eyes := await ossuary()
	if not visible_eyes:
		push_error("Check both inner eye colours before and after the Ossuary vigil")
	var held := await bottle_grip()
	if not held:
		push_error("Check that the fingers wrap around the held bottle")
	var contact := await hunter()
	if not contact:
		push_error("Check the hunter's mask at contact")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not pass_test:
		push_error("Check illumination at night")
	quit(0 if contact and fence and pass_test and readable and visible_bell and visible_shrine and visible_jars and visible_eyes and held else 1)
