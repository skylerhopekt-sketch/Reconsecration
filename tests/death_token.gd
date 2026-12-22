extends "res://tests/catacombs.gd"
## Exercise the note, both sides of the threshold, the clapper, the killing
## stroke and an interrupted wash using the same controls as the player.
const Plan := preload("res://scripts/storage_plan.gd")


func aim(feet: Vector3, point: Vector3) -> void:
	game.player.position = feet
	game.player.velocity = Vector3.ZERO
	await ticks(5)
	var d: Vector3 = point-game.eyes.global_position
	game.player.rotation.y = atan2(-d.x,-d.z)
	game.eyes.rotation.x = atan2(d.y,Vector2(d.x,d.z).length())
	await ticks(3)


func mouse(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event,true)


func wait_watch() -> void:
	for i in 430:
		if game.death_token.watching():
			return
		await physics_frame
	check(false,"The eye failed to open")


func check_belfry_mesh() -> void:
	# Both nine-metre bays face the courtyard. Interleaved indices used to
	# join opposite bays and collapse the wall's texture into thin streaks.
	var draw: MeshInstance3D = game.get_node("Architecture/East Bell Chamber masonry")
	var mesh := draw.mesh as ArrayMesh
	var areas := Vector2.ZERO
	var stretched := 0
	var collapsed := 0
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var stone := mesh.surface_get_name(i) == "limestone"
		for j in range(0,ids.size(),3):
			var a := points[ids[j]]
			var b := points[ids[j+1]]
			var c := points[ids[j+2]]
			var lo := a.min(b).min(c)
			var hi := a.max(b).max(c)
			if hi.x - lo.x > 9.01:
				stretched += 1
			if not stone or absf(lo.z + 3.3) > .001 or absf(hi.z + 3.3) > .001:
				continue
			var bay := 0 if (a.x+b.x+c.x)/3. < 27.9 else 1
			areas[bay] += .5 * (b-a).cross(c-a).length()
			var origin := uv[ids[j]]
			if absf((uv[ids[j+1]]-origin).cross(uv[ids[j+2]]-origin)) < .00001:
				collapsed += 1
	check(stretched == 0,"Every masonry triangle stays within one belfry bay")
	check(areas.distance_to(Vector2(67.5,67.5)) < .05 and collapsed == 0,
			"Both courtyard walls have full limestone coverage and usable UVs")


func warning() -> void:
	var book = game.book
	for i in 7:
		check(book.claim_key(Plan.KEYS[i]) and book.set_door(Plan.ORDER[i],true),"Reach the Music Room")
	game.doors.reset()
	var page: MeshInstance3D = game.papers._pages.death_token
	await aim(Vector3(10.79,.03,-13.72),page.global_position)
	check(game.doors.locked(7) and game.focus_paper == "death_token","See the warning before the final key")
	await press(KEY_E)
	check(game.mode == "documents" and book.archive.has("death_token"),"Enter discovery reader")
	check(book.archive.find("death_token").body.ends_with("Be still when the bell rings."),"Preserve the warning")
	await press(KEY_ESCAPE)
	await press(KEY_J)
	check(game.document_id == "death_token","Read the token again")
	await press(KEY_ESCAPE)
	check(book.claim_key(22) and book.set_door(7,true),"Unlock Bell Chamber")
	game.doors.reset()


func crossing() -> void:
	var actor = game.death_token
	var bell = game.bells
	var center: Vector3 = bell.CENTER
	check(center.x > 35. and game.area_at(Vector2(35,8)) == 9,"Second bay belongs to the Bell Chamber")
	check(game.book._valid_pose(Vector3(36.,8.,0.)) and not game.book._valid_pose(Vector3(36.,17.,0.)),"Retain loose pieces only over the extended floor")
	await aim(Vector3(17.4,.03,-9.2),bell.POINTS[0])
	await ticks(150)
	check(actor.phase == actor.Phase.IDLE,"No omen in the Music Room")
	await aim(Vector3(21,.03,-8),bell.POINTS[0])
	await ticks(65)
	check(actor.phase == actor.Phase.WARNING and actor.eye.openness > 0.,"Give time to stop")
	await wait_watch()
	await ticks(5)
	check(actor.eye.openness > .95 and bell._voices[0].playing and bell._arms[0].rotation.length() > .04,"The clapper and painted lids move together")
	game.player.rotation.y += .6
	game.eyes.rotation.x -= .25
	await ticks(30)
	check(actor.watching() and not actor.apparition.visible,"Looking around keeps Fague still")
	game.open("pause")
	var before: float = actor.elapsed
	await ticks(34)
	check(actor.elapsed == before and bell._voices[0].stream_paused,"The sound and danger pause together")
	game.back()
	await ticks(190)
	check(actor.phase == actor.Phase.QUIET and actor.eye.openness == 0.,"Standing still survives the peal")
	game.muted = true
	await wait_watch()
	game.player.rotation.y += PI
	await press(KEY_SPACE,3)
	check(actor.striking() and actor.apparition.visible,"Jumping during a muted peal calls the apparition")
	check(actor.apparition.position.distance_to(actor.ARCH) < .5,"Emerge from the arch")
	await ticks(21)
	var lens := root.get_camera_3d()
	var mask: Vector3 = actor.apparition.global_position
	check(actor._impact and lens == actor._camera and game.scare.last == "bell" and not game.eyes.visible,
		"The apparition takes the frame")
	check(mask.distance_to(actor.ARCH) > 3. and lens.global_position.distance_to(mask) < .45
		and -lens.global_basis.z.dot(lens.global_position.direction_to(mask)) > .98,
		"Rush from the arch into view while the player faces the exit")
	await ticks(17)
	check(actor.striking() and actor.elapsed < actor.CLOSE and root.get_camera_3d() == lens,
		"The eye holds before the fade")
	await ticks(78)
	check(game.player.position.distance_to(game.START) < .5 and not actor.apparition.visible
		and game.eyes.current and game.eyes.visible and game.scare.last.is_empty(),"Die and restore the office view")
	check(game.book.archive.has("death_token") and game.book.keys_held.count(true) == 8,"Keep notes and keys after death")
	game.muted = false
	await aim(Vector3(24,.03,-8),bell.POINTS[0])
	await wait_watch()
	game.player.velocity.x = 3.2
	await ticks(3)
	check(actor.striking(),"A single step brings the apparition")
	await ticks(110)


func clean() -> void:
	var book = game.book
	var actor = game.death_token
	var bell = game.bells
	check(not book.wash_bell(),"The curse needs a wash kit")
	check(book.claim_find(0) and book.sell_find(0) == 45,"Sell the portrait")
	book.pyre.trees[1] = 3
	book.pyre.inherited[1] = true
	game.orchard.refresh()
	check(book.pick_lemon(0) and book.sell() == 15,"Pay for a real wash kit")
	check(book.take_kit(),"Take kit")
	game.equip(book.WASH)
	var legacy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(slot))
	legacy.restore.erase("bell_clean")
	check(book._restore(legacy) and not book.restore.bell_clean,"Pre-curse saves start with the painted eye")
	var invalid := legacy.duplicate(true)
	invalid.restore.bell_clean = 1.
	check(not book._restore(invalid),"Reject malformed curse state")
	await aim(bell.APPROACHES[0],bell.CENTER+Vector3(-.6,3,0))
	check(game.focus_kind == "bell" and game.focus_index == 0,"Reach the blood on the casting")
	var suds: int = game.suds
	mouse(true)
	await ticks(30)
	check(actor.eye.washed > .1 and actor.eye.washed < 1.,"Wipe the blood progressively")
	mouse(false)
	await ticks(3)
	check(actor.eye.washed == 0. and game.suds == suds,"A partial wash keeps the curse")
	await wait_watch()
	mouse(true)
	await ticks(110)
	mouse(false)
	check(not book.restore.bell_clean and game.suds == suds,"Wait for the lids to close")
	await ticks(114)
	mouse(true)
	await ticks(106)
	mouse(false)
	check(book.restore.bell_clean and not actor.eye.visible and game.suds == suds-1,"One wash removes the eye and its curse")
	# The engine advances physics at 8x, while audio mixes in real time.
	# Observe silence before making a manual sound, then time the clapper.
	for frame in 540:
		await physics_frame
		if actor.phase != actor.Phase.IDLE or bell._time[0] >= 0. or bell._voices[0].playing:
			check(false,"A clean bell must stay silent until touched")
			break
	await press(KEY_E,18)
	check(bell._voices[0].playing and not actor.eye.visible,"The clean bell still rings by hand")
	await ticks(270)
	check(actor.phase == actor.Phase.IDLE and bell._arms[0].rotation.is_zero_approx(),"The manual stroke settles without an omen")
	check(book.load_game() and book.restore.bell_clean and not book.wash_bell(),"The clean bell persists")
	# Retire the manual peal on the audio thread before freeing this scene.
	bell.silence_great_bell()
	await create_timer(.12,true,false,true).timeout


func reload_chapel() -> void:
	game.queue_free()
	await process_frame
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await ticks(4)
	var actor = game.death_token
	check(game.book.restore.bell_clean and not actor.eye.visible,"Rebuild the bell from the saved wash")
	check(game.book.archive.has("death_token") and not game.papers._pages.has("death_token"),"Only the journal keeps the warning")
	await aim(game.bells.APPROACHES[0],game.bells.POINTS[0])
	await ticks(227)
	check(actor.phase == actor.Phase.IDLE and not actor.apparition.visible,"A new scene keeps the curse broken")
	game.restart()
	check(not game.book.restore.bell_clean and actor.eye.visible,"Restart paints the eye again")


func run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await ticks(4)
	check_belfry_mesh()
	await warning()
	if not failures:
		await crossing()
	if not failures:
		await clean()
	if not failures:
		await reload_chapel()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if not failures:
		print("PASS | Death Token, safety window, arch attack, revival, wash, save and restart")
	quit(1 if failures else 0)
