extends SceneTree
## Drive the real HUD and controller in a disposable game.

const Scene := preload("res://temple.tscn")
const Ledger := preload("res://scripts/ledger.gd")
var slot := "user://shrine-menu-%d.json" % Time.get_ticks_usec()
var failures := 0
var game


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1


func settle() -> void:
	for i in 3:
		await physics_frame
	await process_frame
	await process_frame


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	for down in [true,false]:
		event.pressed = down
		root.push_input(event,true)
	await settle()


func control(action: String, index := -1) -> Rect2:
	for hit in game.hud.hits:
		if hit.action == action and hit.index == index:
			return hit.box
	return Rect2()


func click(action: String, index := -1) -> void:
	var rect := control(action,index)
	check(rect.has_area(),"Missing control %s / %d" % [action,index])
	if not rect.has_area():
		return
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = rect.get_center()
	event.pressed = true
	game.hud._input(event)
	await settle()


func _journal() -> void:
	game.open("finds")
	await settle()
	await click("prayers")
	check(game.mode == "prayers" and control("rite_read",0).has_area(),"Prayer book opens from the journal")
	check(not control("rite_read",1).has_area(),"Undiscovered prayers remain hidden")
	game.open("walk")
	await settle()


func _first_rite() -> void:
	game.player.position = Vector3(-21.3,.87,9)
	await settle()
	var aim: Vector3 = game.courtyard.SHRINE - game.eyes.global_position
	game.player.rotation.y = atan2(-aim.x,-aim.z)
	game.eyes.rotation.x = atan2(aim.y,Vector2(aim.x,aim.z).length())
	await settle()
	check(game.focus_kind == "shrine","Aiming at the cross finds the shrine")
	await key(KEY_E)
	check(game.mode == "shrine" and control("rite_prayer",0).has_area(),"E opens the shrine")
	if game.mode != "shrine":
		return
	var menu = game.hud.shrine_menu
	check(not control("rite_prayer",1).has_area(),"Only the Lord's Prayer is offered initially")
	check(control("rite_item",0).position.y == control("rite_prayer",0).position.y,"Object and prayer rows align")
	check(not control("rite_confirm").has_area(),"Choose a prayer before confirming")
	await key(KEY_ENTER)
	check(game.book.rites.marks.is_empty(),"An empty selection cannot be sealed")
	await click("rite_prayer",0)
	check(control("rite_confirm").has_area() and game.book.rites.marks.is_empty(),"One prayer enables confirmation")
	await click("rite_prayer",0)
	check(not control("rite_confirm").has_area(),"Unchecking a prayer cancels the change")
	await click("rite_prayer",0)
	await key(KEY_ESCAPE)
	await key(KEY_E)
	check(menu.chosen.is_empty() and game.book.rites.marks.is_empty(),"Leaving the shrine discards the draft")
	await click("rite_prayer",0)
	await click("rite_confirm")
	check(game.book.rites.marks.get("gloves",[]) == ["lord"],"Seal the work gloves")
	check(not control("rite_confirm").has_area(),"Prevent duplicate confirmation")
	await key(KEY_ESCAPE)


func _oil() -> void:
	check(game.book.learn_prayer("light"),"Learn a second prayer")
	game.open("prayers")
	await settle()
	await click("rite_read",1)
	var menu = game.hud.shrine_menu
	check(menu.prayer == 1,"The new prayer has its own page")
	await key(KEY_LEFT)
	check(menu.prayer == 0,"Keyboard turns the journal page")
	await key(KEY_ESCAPE)
	game.book.pyre.trees[0] = 3
	game.book.pyre.inherited[0] = true
	game.olive.refresh()
	for i in 3:
		check(game.book.pick_olive(i),"Harvest an olive")
	check(game.book.press_oil(),"Press one flask for the rite")
	await key(KEY_E)
	check(control("rite_prayer",1).has_area(),"The shrine offers the new prayer")
	await key(KEY_SPACE)
	await key(KEY_RIGHT)
	await key(KEY_SPACE)
	await key(KEY_DOWN)
	check(menu.chosen == ["lord"] and not control("rite_confirm").has_area(),"Changing objects restores the existing marks")
	await key(KEY_UP)
	await key(KEY_LEFT)
	await key(KEY_SPACE)
	await key(KEY_RIGHT)
	await key(KEY_SPACE)
	await key(KEY_ENTER)
	check(game.book.rites.ward_flasks() == 1,"The lamp can use the consecrated flask")
	var restored := Ledger.new(slot)
	check(restored.load_game(),"Reload the shrine save")
	check(restored.rites.known == ["lord","light"],"Learned prayers survive reload")
	check(restored.rites.marks.get("supply:olive_oil:1",[]) == ["lord","light"],"Both prayers remain on the flask")
	check(restored.blessed("light") and restored.blessed("lord"),"Both effects are active")


func _run() -> void:
	game = Scene.instantiate()
	game.save_path = slot
	root.add_child(game)
	game.open("walk")
	await settle()
	check(game.book.rites.known == ["lord"],"Start with the Lord's Prayer")
	await _journal()
	await _first_rite()
	if failures == 0:
		await _oil()
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	if failures == 0:
		print("PASS | shrine | journal, cancel, single confirmation, two prayers, mouse, keyboard and save")
	quit(1 if failures else 0)
