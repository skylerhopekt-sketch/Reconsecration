extends SceneTree
## Run from the imported Godot project with godot --headless --script res://tests/hud.gd.
## The test uses the real ledger and prevents writes to player saves.

const Plan := preload("res://scripts/storage_plan.gd")

class TestFurniture:
	func label(_bin: int) -> String:
		return "Oak drawer"

class TestSalvage:
	var _offset := PackedInt32Array()
	var _types := PackedStringArray()
	var names := PackedStringArray()

	func setup(book) -> void:
		var items: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/items.json"))
		for count in book.left:
			_offset.append(_types.size())
			for slot in count:
				var item: Dictionary = items[_types.size() % items.size()]
				_types.append(item.node)
				names.append(item.name)

	func label(index: int, slot: int) -> String:
		return names[_offset[index]+slot]

class TestLedger:
	extends "res://scripts/ledger.gd"

	func save_game() -> bool:
		return true

var hud
var book := TestLedger.new()
var mode := "walk"
var active_bin: int = Plan.KEYS[0]
var loose := TestSalvage.new()
var storage := TestFurniture.new()
var doors := {"_doors": []}
var area := 0
var pickup := 0
var guide_distance := 4.2
var guide_angle := 1.1
var guide_warden := false
var broom_equipped: bool:
	get: return book.equipped == 1
var focus_kind := ""
var station_ordered := false
var ping_time := 0.0
var ping_wait := 0.0
var ping_requests := 0
var drone := Vector2(0, 7.5)
var warden := {"moving": false}
var points: Array[Vector2] = []
var target := -1
var note_time := 4.0
var toast := "The last pile"
var selected := 0
var muted := false
var sales := ""
var player := CharacterBody3D.new()
var eyes := Camera3D.new()


func _initialize() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/layout.json"))
	for p: Array in layout.piles:
		points.append(Vector2(p[0],p[1]))
	loose.setup(book)
	for area_index in Plan.DESTINATIONS:
		doors._doors.append({"center":points[area_index*6]})
	hud = preload("res://scripts/hud.gd").new()
	hud.size = Vector2(1440,810)
	hud.game = self
	root.add_child(hud)
	root.add_child(player)
	player.position = Vector3(0,0,-2)
	player.add_child(eyes)
	eyes.position.y = 1.61
	_run()


func bin_key() -> int:
	var key := Plan.key_in(active_bin)
	return key if key >= 0 and not book.keys_held[key] else -1


func key_hint() -> String:
	var next := book.keys_held.count(true)
	return Plan.CLUES[next] if next < Plan.CLUES.size() else ""


func take_key() -> void:
	assert(book.claim_key(active_bin))


func take_stored(id: Vector2i) -> void:
	assert(book.stored(id) == active_bin)
	assert(book.clean(id.x,id.y) == 1)


func spill_bin() -> void:
	for id: Vector2i in book.bins[active_bin].duplicate():
		assert(book.spill(active_bin,id,Vector3.ZERO))


func deposit(id: Vector2i) -> void:
	assert(book.deposit(active_bin,id))


func plan() -> Vector2:
	return Vector2(player.position.x,-player.position.z)


func ping_point() -> Vector3:
	assert(book.bell and ping_time > 0.0, "Only an active bell may reveal loose salvage")
	ping_requests += 1
	return player.global_position + Vector3(0,0,-8)


func buy_bell() -> void:
	assert(near_warden() and book.buy_bell())


func buy_lantern() -> void:
	assert(near_warden() and book.buy_lantern())


func toggle_lantern() -> void:
	assert(book.toggle_lantern())
	mode = "walk"


func equip(index: int) -> void:
	assert(book.can_equip(index))
	book.equip(index)
	mode = "walk"


func toggle_guide() -> void:
	guide_warden = not guide_warden
	mode = "walk"


func order_station() -> void:
	assert(book.levels[3] >= 2)
	station_ordered = true
	mode = "walk"


func warden_plan() -> Vector2:
	return drone


func near_warden() -> bool:
	return plan().distance_to(warden_plan()) <= book.warden_radius()


func buy(index: int) -> void:
	var success := book.upgrade(index)
	assert(success)


func open(page: String) -> void:
	mode = page


func back() -> void:
	mode = "walk"


func trade(all: bool) -> void:
	assert(all)
	var gain := book.sell_finds()
	assert(gain == 2500)


func prompt() -> String:
	return focus_kind.capitalize()


func _show_page(key: String) -> void:
	mode = key
	hud.queue_redraw()
	await process_frame
	await process_frame
	assert(hud.page == mode)


func _click(action: String, index: int = -1) -> void:
	for hit in hud.hits:
		if hit.action == action and (index == -1 or hit.index == index):
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = true
			event.position = hit.box.get_center()
			hud._input(event)
			await _show_page(mode)
			return
	assert(false, "Missing control " + action)


func _shop_choices() -> Array[int]:
	var options: Array[int] = []
	for hit in hud.hits:
		if hit.action == "buy":
			options.append(hit.index)
	return options


func _clickable(action: String, index: int = -1) -> bool:
	for hit in hud.hits:
		if hit.action == action and (index < 0 or index == hit.index):
			return true
	return false


func _search_furniture() -> void:
	await _show_page("storage")
	assert(_clickable("take_key") and _clickable("take_stored"))
	var first: Vector2i = book.bins[active_bin][0]
	await _click("take_stored",0)
	assert(book.cargo == [first] and not _clickable("take_stored"))
	await _click("take_key")
	assert(book.keys_held[2] and book.cargo == [first] and not _clickable("take_key"))
	await _click("deposit",0)
	assert(book.stored(first) == active_bin and book.cargo.is_empty())
	await _click("spill")
	assert(book.bins[active_bin].is_empty() and not _clickable("spill"))
	await _click("back")
	assert(mode == "walk")
	await _show_page("map")
	assert(hud._lock_glyph(2) == "key" and hud._lock_glyph(0) == "lock")
	assert(book.set_door(2,true))
	await _show_page("map")
	assert(hud._lock_glyph(2) == "unlocked")
	for i in range(1,Plan.KEYS.size()):
		assert(book.claim_key(Plan.KEYS[i]))
	await _show_page("map")
	assert(key_hint().is_empty())
	book.levels[1] = book.tools[1].cost.size()
	for pile in book.left.size():
		if book.find_at(pile) >= 0:
			continue
		for slot in book.left[pile]:
			if book.cargo.size() == book.capacity():
				break
			assert(book.clean(pile,slot) == 1)
		if book.cargo.size() == book.capacity():
			break
	await _show_page("storage")
	assert(book.cargo.size() == book.capacity() and hud._cargo_pages() > 1)
	await _click("cargo_page",1)
	assert(hud.cargo_page == 1 and _clickable("deposit",8))
	var scroll := InputEventMouseButton.new()
	scroll.pressed = true
	scroll.button_index = MOUSE_BUTTON_WHEEL_UP
	hud._input(scroll)
	await _show_page("storage")
	assert(hud.cargo_page == 0 and _clickable("deposit",0))
	scroll.button_index = MOUSE_BUTTON_WHEEL_DOWN
	hud._input(scroll)
	await _show_page("storage")
	assert(hud.cargo_page == 1)
	var piece := book.cargo[8]
	await _click("deposit",8)
	assert(book.stored(piece) == active_bin)
	for i in range(Plan.CAPACITY-1):
		await _click("deposit",8)
	assert(not _clickable("deposit") and book.bins[active_bin].size() == Plan.CAPACITY)
	await _click("spill")
	hud._action("cargo_page",500)
	await _show_page("storage")
	assert(_clickable("deposit",book.cargo.size()-1))
	await _click("back")
	book.reset()


func _equipment() -> void:
	await _show_page("pause")
	for tab in ["guide","notes","kit","tools","walk","finds","map"]:
		assert(_clickable(tab), "Missing pause tab " + tab)
	await _click("guide")
	assert(mode == "walk" and guide_warden)
	await _show_page("pause")
	assert(not _clickable("hide"))
	await _click("map")
	assert(mode == "map")
	await _show_page("pause")
	await _click("notes")
	assert(mode == "notes")
	await _show_page("pause")
	await _click("kit")
	assert(mode == "kit" and _clickable("equip",0))
	assert(not _clickable("equip",1) and not _clickable("equip",2))
	assert(not _clickable("lantern") and not _clickable("station"))
	for item in ["guide","notes","tools","finds","map"]:
		assert(_clickable(item))
	book.gold = book.LANTERN_PRICE
	await _click("tools")
	assert(not near_warden() and not _clickable("buy_lantern"))
	player.position = Vector3(drone.x,0,-drone.y)
	book.gold -= 1
	await _show_page("tools")
	assert(not _clickable("buy_lantern"))
	book.gold += 1
	await _show_page("tools")
	await _click("buy_lantern")
	assert(book.lantern and book.lantern_lit and book.gold == 0)
	assert(not _clickable("buy_lantern"))
	await _show_page("kit")
	await _click("lantern")
	assert(mode == "walk" and not book.lantern_lit and book.equipped == 0)
	await _show_page("kit")
	await _click("lantern")
	assert(book.lantern_lit)
	for kind in ["warden","find","door","storage",""]:
		focus_kind = kind
		await _show_page("walk")
		assert(hud.hits.is_empty())
	book.reset()
	player.position = Vector3(0,0,-2)
	guide_warden = false


func _survey() -> void:
	player.position = Vector3(drone.x,0,-drone.y)
	book.gold = book.BELL_PRICE
	assert(book.progress_text() == "0.00%")
	await _show_page("tools")
	assert(not _clickable("buy_bell"))
	var to_collect := floori(book.total_pieces() * .5)
	for i in book.left.size():
		var count := mini(to_collect,book.left[i])
		book.left[i] -= count
		to_collect -= count
	assert(book.progress_text() == "50.00%")
	player.position = Vector3(0,0,-2)
	await _show_page("tools")
	assert(not _clickable("buy_bell"))
	player.position = Vector3(drone.x,0,-drone.y)
	book.gold -= 1
	await _show_page("tools")
	assert(not _clickable("buy_bell"))
	book.gold += 1
	await _show_page("walk")
	await _show_page("tools")
	await _click("buy_bell")
	assert(book.bell and book.gold == 0 and not _clickable("buy_bell"))
	await _show_page("kit")
	await _click("equip",2)
	assert(book.equipped == 2)
	guide_distance = 8.0
	guide_warden = false
	target = 90
	ping_time = 12.0
	ping_wait = 6.0
	await _show_page("walk")
	assert(ping_requests > 0)
	ping_requests = 0
	await _show_page("map")
	assert(ping_requests > 0)
	ping_time = 0.0
	ping_requests = 0
	await _show_page("walk")
	await _show_page("map")
	assert(ping_requests == 0)
	ping_wait = 0.0
	guide_distance = 0.0
	target = -1
	book.reset()
	player.position = Vector3(0,0,-2)


func _practice() -> void:
	assert(book.capacity() == 1)
	guide_warden = true
	guide_distance = plan().distance_to(drone)
	await _show_page("walk")
	await physics_frame
	await physics_frame
	assert(not near_warden() and hud.beacon_visible)
	var picked := book.clean(90,0)
	assert(picked == 1 and book.progress() == 1.0/book.total_pieces())
	target = 90
	await _show_page("walk")
	assert(not near_warden() and hud.beacon_visible)
	await _show_page("map")
	var sheet := Rect2(Vector2.ZERO, hud.MAP_SIZE* hud.zoom)
	var north: Vector2 = hud._map_point(sheet,drone)-hud._map_point(sheet,plan())
	assert(is_equal_approx(north.y,-guide_distance*30.0*hud.zoom))
	player.position = Vector3(drone.x+.25,0,-drone.y)
	await _show_page("map")
	await _show_page("walk")
	assert(near_warden())
	var receipt := book.sell()
	assert(receipt == 1)
	target = -1
	guide_warden = false
	book.gold = 10000
	await _show_page("tools")
	assert(_shop_choices() == [1])
	await _click("buy",1)
	assert(book.capacity() == 5 and _shop_choices() == [1])
	await _click("buy",1)
	assert(book.capacity() == 10 and _shop_choices() == [0,1])
	assert(hud._tool_detail(0,0).contains("right click"))
	await _click("buy",0)
	assert(_shop_choices() == [0,1,2])
	await _click("buy",0)
	assert(_shop_choices() == [0,1,2,3])
	await _click("buy",2)
	await _click("buy",3)
	await _click("buy",3)
	assert(book.assign_station(14))
	warden.moving = true
	assert(hud._station_label().contains("→"))
	await _show_page("map")
	drone = points[84]
	warden.moving = false
	assert(not hud._station_label().contains("→"))
	assert(hud._tool_detail(3,2).contains("Station"))
	target = 90
	book.trash = book.capacity()
	await _show_page("walk")
	await _show_page("kit")
	await _click("station")
	assert(station_ordered)
	await _show_page("kit")
	await _click("equip",1)
	assert(mode == "walk" and broom_equipped)
	book.trash = 0
	target = -1
	await _show_page("kit")
	await _click("equip",0)
	assert(mode == "walk" and not broom_equipped)
	await _show_page("tools")
	for i in book.tools.size():
		while book.cost(i) >= 0:
			await _click("buy",i)
	assert(_shop_choices().is_empty())
	assert(book.total_earned() == 10000)
	assert(book.clean(84,0) == 1)
	assert(hud._station_label().contains("East Graves"))
	book.reset()
	drone = Vector2(0,7.5)
	player.position = Vector3(0,0,-2)


func _run() -> void:
	await process_frame
	assert(hud.serif != ThemeDB.fallback_font)
	assert(hud.SYMBOLS.get_size() == Vector2(1024,1408))
	var seen := {}
	for symbol in hud.MARKS:
		assert(not seen.has(symbol), "Duplicate symbol " + symbol)
		seen[symbol] = true
	assert(seen.size() == 88 and seen.has("survey") and seen.has("landmark"))
	assert(seen.has("push") and seen.has("key") and seen.has("storage"))
	for variant in loose._types:
		assert(seen.has(variant))
	for symbol in hud.AREAS + hud.GLYPHS.values():
		assert(seen.has(symbol), "Missing mark " + str(symbol))
	await _show_page("front")
	await _search_furniture()
	await _equipment()
	await _practice()
	await _survey()
	for i in book.rooms.size():
		area = i
		pickup = i
		await _show_page("walk")
	for screen in ["pause","map","tools","notes","help","end","restart","finds"]:
		await _show_page(screen)
		assert(not hud.hits.is_empty())
	await _show_page("map")
	for i in book.rooms.size():
		await _click("area",i)
		assert(hud.focused_area == i)
		var view: Rect2 = hud._view()
		var sheet := Rect2(view.get_center()+hud.pan-hud.MAP_SIZE*hud.zoom*.5,hud.MAP_SIZE*hud.zoom)
		for j in range(i*6,i*6+6):
			assert(view.has_point(hud._map_point(sheet,points[j])), "Missing site %d on plan" % j)
		assert(hud.marked_site == -1, "Area navigation must leave journal landmarks hidden")
	await _click("fit")
	assert(hud.focused_area == -1 and hud.pan == Vector2.ZERO)
	for action in ["larger","smaller","width","fit","actual","back"]:
		await _click(action)
	assert(mode == "walk")
	for i in book.finds.size():
		selected = i
		await _show_page("finds")
		await _click("locate",int(book.finds[i].pile))
		assert(mode == "map" and hud.marked_site == int(book.finds[i].pile))
		assert(hud.focused_area == floori(hud.marked_site/6.0))
		await _click("fit")
		assert(hud.marked_site == -1)
	book.left.fill(0)
	selected = 0
	await _show_page("finds")
	assert(book.exposed(0) and not book.discovered(0))
	assert(_clickable("locate") and not _clickable("single") and not _clickable("review"))
	await _click("locate",int(book.finds[0].pile))
	assert(mode == "map" and hud.marked_site == int(book.finds[0].pile))
	for i in book.finds.size():
		assert(book.claim_find(i))
	book.gold = 260
	book.completed = true
	for i in book.finds.size():
		selected = i
		await _show_page("finds")
	await _click("review")
	await _click("cancel")
	assert(book.gold == 260)
	await _click("review")
	await _click("confirm")
	assert(book.gold == 2760)
	await _show_page("end")
	await _show_page("tools")
	await _show_page("pause")
	await _show_page("notes")
	await _click("note")
	await _click("note")
	for i in hud.STUDIES.size():
		await _click("page_note",i)
		assert(hud.note == i)
	assert(hud.images.size() == 31)
	for path in hud.images:
		assert(hud.images[path] != null, "Missing art " + path)
	print("HUD checks passed for 88 symbols, storage, keys, paged cargo, pause tabs, equipment, lantern, Survey Bell, revealed finds, Warden stations, upgrades, 16 areas, 25 journal landmarks, sales and field notes.")
	quit()
