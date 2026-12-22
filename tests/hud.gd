extends SceneTree
## Run from the imported Godot project with godot --headless --script res://tests/hud.gd.
## The test uses the real ledger and prevents writes to player saves.

const Plan := preload("res://scripts/storage_plan.gd")
const Levels := preload("res://scripts/levels.gd")
const Upper := preload("res://scripts/upper.gd")
const Roof := preload("res://scripts/roof.gd")

class TestFurniture:
	func label(_bin: int) -> String:
		return "Oak drawer"

class TestRobots:
	var held := -1
	func status() -> String:
		return "1 unit   ·   0/6"

	func point(index: int) -> Vector3:
		return Vector3(index,.12,-3)

class TestLedger:
	extends "res://scripts/ledger.gd"

	func save_game() -> bool:
		return true

var hud
var book := TestLedger.new()
var mode := "walk"
var active_bin: int = Plan.KEYS[0]
var robots := TestRobots.new()
var robot_called := false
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
var grid := AStarGrid2D.new()
var level := 0
var target := -1
var target_slot := 0
var toast := "The last pile"
var selected := 0
var document_id := ""
var muted := false
var sales := ""
var basket: Array[int] = [0,0,0,0]
var player := CharacterBody3D.new()
var eyes := Camera3D.new()


func _initialize() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/layout.json"))
	for p: Array in layout.piles:
		points.append(Vector2(p[0],p[1]))
	grid.region = Rect2i(-136,-188,817,325)
	grid.cell_size = Vector2(.25,.25)
	grid.update()
	grid.fill_solid_region(grid.region,true)
	for i in [1,2]:
		var bounds := Rect2(Levels.STOPS[i],Vector2.ZERO)
		for p: Vector2 in (Upper.SITES if i == 1 else Roof.SITES):
			points.append(p+Vector2(Levels.STRIDE*i,0))
			bounds = bounds.expand(points.back())
		bounds = bounds.grow(2)
		grid.fill_solid_region(Rect2i(bounds.position*4,bounds.size*4),false)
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
	return Levels.plan(player.position)


func take_lift(destination: int) -> void:
	assert(mode == "lift" and destination != level)
	level = destination
	player.position = Levels.point(Levels.STOPS[level])
	area = [11,16,18][level]
	mode = "ride"


func ping_point() -> Vector3:
	assert(book.bell and ping_time > 0.0, "Only an active bell may reveal loose salvage")
	ping_requests += 1
	return player.global_position + Vector3(0,0,-8)


func buy_bell() -> void:
	assert(near_warden() and book.buy_bell())


func buy_hold() -> void:
	var amount := book.voyage.cost()
	assert(near_warden() and not book.voyage.away() and amount >= 0 and book.gold >= amount)
	book.gold -= amount
	book.voyage.rank += 1


func buy_roll() -> void:
	assert(near_warden() and book.buy_roll())


func buy_robot() -> void:
	assert(near_warden() and book.buy_robot())


func call_robot() -> void:
	robot_called = true
	mode = "walk"


func buy_lantern() -> void:
	assert(near_warden() and book.buy_lantern())


func buy_kit() -> void:
	assert(near_warden() and book.take_kit())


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


func read_document(id: String) -> void:
	assert(book.archive.has(id))
	document_id = id
	book.archive.mark_read(id)


func open(page: String) -> void:
	mode = page


func back() -> void:
	mode = "walk"


func trade(all: bool) -> void:
	assert(all)
	var expected := book.finds_value()
	var gain := book.sell_finds()
	assert(gain == expected)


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
	options.sort()
	return options


func _check_shop(branches: Array, offers: Array, orders := false) -> void:
	var stock: Dictionary = hud._shop_stock()
	assert(stock.branches == branches and stock.offers == offers and stock.orders == orders,
			"Unexpected Warden stock at %d work points: %s" % [book.work_done(), stock])
	# The ledger unlocks a card independently of the current gold balance.
	# Compare the entire set of live buttons to catch leftover or duplicate hits.
	var expected: Array[String] = ["pouch"]
	var prices := {
		"hold":book.voyage.cost(), "roll":book.ROLL_PRICE, "robot":book.robot_cost(),
		"lantern":-1 if book.lantern else book.LANTERN_PRICE,
		"kit":-1 if book.restore.kit else book.KIT_PRICE, "bell":-1 if book.bell else book.BELL_PRICE,
	}
	if orders:
		expected.append("orders")
	if book.robots:
		expected.append("fleet")
	if "lantern" in offers and book.lantern and book.hours.oil <= book.Hours.FLASK and book.can_spend(book.Hours.PRICE):
		expected.append("buy_oil")
	for index in branches:
		if book.can_spend(book.cost(index)):
			expected.append("buy%d" % index)
	for item in offers + ["hold"]:
		if book.can_spend(prices[item]):
			expected.append("buy_" + item)
	var actual: Array[String] = []
	var boxes: Array[Rect2] = []
	for hit in hud.hits:
		if hit.action == "back":
			continue
		var box: Rect2 = hit.box
		assert(box.has_area() and Rect2(Vector2.ZERO,hud.size).encloses(box), "Offscreen shop control")
		for other in boxes:
			assert(not other.intersects(box), "Overlapping shop controls")
		boxes.append(box)
		actual.append("buy%d" % hit.index if hit.action == "buy" else hit.action)
	expected.sort()
	actual.sort()
	assert(actual == expected, "Expected Warden actions %s, found %s" % [expected,actual])


func _earn_to(work: int) -> void:
	for pile in book.left.size():
		while book.left[pile] > 0 and book.work_done() < work:
			assert(book.clean(pile) == 1, "Unable to fund Warden purchases")
			if book.cargo.size() == book.capacity() or book.work_done() == work:
				assert(book.sell() > 0)
		if book.work_done() == work:
			return
	assert(false, "Could not reach %d work points" % work)


func _progressive_shop() -> void:
	player.position = Vector3(drone.x,0,-drone.y)
	focus_kind = "warden"
	var initial := ["lantern","kit"]
	var with_roll := initial + ["roll"]
	var with_robot := with_roll + ["robot"]
	var all_offers := with_robot + ["bell"]
	var all_branches := [1,0,2,3]
	await _show_page("tools")
	_check_shop([1],initial)
	# Each lemon buys one rank and leaves too little for the new card.
	book.pyre.trees[1] = 3
	book.pyre.inherited[1] = true
	assert(book.pick_lemon(0) and book.sell() == 15)
	await _show_page("tools")
	await _click("buy",1)
	assert(book.gold == 10)
	_check_shop([1],with_roll)
	assert(book.pick_lemon(1) and book.sell() == 15)
	await _show_page("tools")
	await _click("buy",1)
	assert(book.gold == 11)
	_check_shop([1,0],with_roll)
	assert(book.pick_lemon(2) and book.sell() == 15)
	await _show_page("tools")
	await _click("buy",0)
	assert(book.gold == 6)
	_check_shop([1,0,2],with_roll)

	# Plenty of money cannot bypass bag, broom, progress or bench gates.
	book.reset()
	_earn_to(100)
	await _show_page("tools")
	_check_shop([1],initial)
	var balance := book.gold
	assert(balance >= book.robot_cost())
	for i in [0,2,3]:
		hud._action("buy",i)
	for action in ["buy_roll","buy_robot","buy_bell","orders"]:
		hud._action(action)
	assert(book.gold == balance and mode == "tools" and book.levels == [0,0,0,0])
	await _click("buy",1)
	_check_shop([1],with_roll)
	await _click("buy",1)
	_check_shop([1,0],with_roll)
	await _click("buy",0)
	_check_shop([1,0,2],with_roll)
	await _click("buy",0)
	_check_shop(all_branches,with_roll)
	assert(book.unlock_bench())
	await _show_page("tools")
	_check_shop(all_branches,with_roll,true)
	await _click("orders")
	assert(mode == "orders")

	var quarter := ceili(book.total_work() / 4.0)
	var half := ceili(book.total_work() / 2.0)
	_earn_to(quarter - 1)
	await _show_page("tools")
	_check_shop(all_branches,with_roll,true)
	_earn_to(quarter)
	await _show_page("tools")
	_check_shop(all_branches,with_robot,true)
	_earn_to(half - 1)
	await _show_page("tools")
	_check_shop(all_branches,with_robot,true)
	_earn_to(half)
	await _show_page("tools")
	_check_shop(all_branches,all_offers,true)
	for item in ["lantern","kit","robot","robot","bell"]:
		await _click("buy_" + item)
		_check_shop(all_branches,all_offers,true)
	# Redraw at the same location with a fresh ledger to catch stale targets.
	book.reset()
	await _show_page("tools")
	_check_shop([1],initial)
	player.position = Vector3(0,0,-2)
	focus_kind = ""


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
	await _show_page("kit")
	assert(hud._cargo_pages() == ceili(float(book.capacity())/hud.INVENTORY_PAGE))
	assert(not _clickable("deposit") and _clickable("cargo_page",1))
	await _click("cargo_page",1)
	assert(hud.cargo_page == 1)
	hud._action("cargo_page",500)
	await _show_page("kit")
	assert(hud.cargo_page == hud._cargo_pages()-1 and not _clickable("cargo_page",1))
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
	for tab in ["guide","notes","kit","walk","finds","map"]:
		assert(_clickable(tab), "Missing pause tab " + tab)
	assert(not _clickable("tools"))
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
	assert(not _clickable("tool_toggle",book.SURVEY_BELL))
	assert(hud._provisions(false).is_empty())
	for row in hud._provisions(true):
		assert(row[0] in ["olive_oil","rock_salt","sidr","Candle"])
	for item in ["guide","notes","finds","map"]:
		assert(_clickable(item))
	book.gold = book.LANTERN_PRICE
	assert(not near_warden() and not _clickable("tools"))
	player.position = Vector3(drone.x,0,-drone.y)
	await _show_page("kit")
	assert(near_warden() and not _clickable("tools"))
	hud._action("tools")
	assert(mode == "kit")
	await _show_page("tools")
	assert(not _clickable("buy_lantern") and _shop_choices().is_empty())
	hud._action("buy_lantern")
	assert(not book.lantern and book.gold == book.LANTERN_PRICE)
	focus_kind = "warden"
	await _show_page("pause")
	assert(_clickable("tools"))
	await _show_page("kit")
	book.gold -= 1
	await _click("tools")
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
	for kind in ["warden","find","door","storage","robot","lift",""]:
		focus_kind = kind
		await _show_page("walk")
		assert(hud.hits.is_empty())
	book.reset()
	player.position = Vector3(0,0,-2)
	guide_warden = false


func _inventory() -> void:
	player.position = Vector3(drone.x,0,-drone.y)
	focus_kind = "warden"
	book.gold = book.ROLL_PRICE + book.cost(1)
	await _show_page("tools")
	assert(not _clickable("buy_roll") and not _clickable("buy_robot"))
	await _click("buy",1)
	await _click("buy_roll")
	assert(book.bags_left == book.ROLL_SIZE and book.gold == 0)
	await _show_page("kit")
	await _click("equip",book.ROLL)
	assert(book.equipped == book.ROLL and mode == "walk")
	var ids: Array[Vector2i] = [Vector2i(2,0),Vector2i(3,0)]
	var worth := book.value(ids[0]) + book.value(ids[1])
	assert(book.wrap(ids,Vector3.ZERO))
	assert(book.clean(2,0) == 1 and book.price() == worth)
	await _show_page("kit")
	assert(hud._category(ids[0]) == (book.salvage_label(ids[0]) if book.salvage_label(ids[0]) else "Sealed sack"))
	await _show_page("storage")
	assert(_clickable("deposit",0))
	book.reset()
	player.position = Vector3(0,0,-2)


func _voyage() -> void:
	focus_kind = "warden"
	book.gold = book.voyage.cost()
	var next := book.voyage.next_capacity()
	await _show_page("tools")
	assert(not _clickable("buy_hold"))
	player.position = Vector3(drone.x,0,-drone.y)
	await _show_page("tools")
	await _click("buy_hold")
	assert(book.voyage.capacity() == next and book.gold == 0)
	book.gold = 5000
	selected = 0
	book.left[book.finds[0].pile] = 0
	assert(book.claim_find(0))
	await _show_page("finds")
	assert(_clickable("single") and _clickable("review"))
	await _click("review")
	book.voyage.accept(book.voyage.space())
	await _show_page("finds")
	assert(not _clickable("review") and not _clickable("single") and not _clickable("confirm"))
	hud._action("single")
	assert(not book.sold[0])
	await _show_page("tools")
	for hit in hud.hits:
		assert(not hit.action.begins_with("buy"))
	await _show_page("walk")
	await _show_page("map")
	assert(hud._station_label() == book.voyage.status())
	await _show_page("pause")
	assert(not _clickable("guide"))
	await _show_page("kit")
	assert(not _clickable("guide") and not _clickable("station"))
	book.voyage.tick(book.voyage.ROUND_TRIP)
	await _show_page("tools")
	assert(_clickable("buy_hold") and _clickable("buy_lantern"))
	await _show_page("finds")
	assert(_clickable("single") and _clickable("review"))
	book.reset()
	player.position = Vector3(0,0,-2)


func _documents() -> void:
	var source: Array[Dictionary] = book.archive.records.duplicate(true)
	var records: Array[Dictionary] = []
	for i in 9:
		records.append({"id":str(i),"kind":["document","flyer","letter","report"][i%4],
				"title":"Test %d" % i,"byline":"A","date":"2026",
				"body":"First\n\nSecond\n"+"word ".repeat(730)+"W".repeat(130)+" final"})
	assert(book.archive.load_records(records))
	await _show_page("notes")
	await _click("documents")
	assert(mode == "documents" and hud.reader.records.is_empty() and not _clickable("document"))
	await _click("finds")
	assert(mode == "finds")
	for i in 8:
		assert(book.archive.discover(str(i)))
	await _click("documents")
	assert(hud.reader.index_pages() == 2 and hud.reader.records.size() == 8)
	await _click("document",0)
	assert(document_id == "0" and book.archive.unread_count() == 7)
	assert(hud.reader.lines[0] == "First" and hud.reader.lines[1].is_empty() and hud.reader.lines[2] == "Second")
	assert(hud.reader.lines[-1].ends_with("final") and hud.reader.paper_pages() > 2)
	await _click("paper_page",1)
	assert(hud.reader.paper_page == 1)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_WHEEL_UP
	event.pressed = true
	event.position = hud.reader.paper_rect.get_center()
	hud._input(event)
	await _show_page("documents")
	assert(hud.reader.paper_page == 0)
	await _click("document",1)
	assert(document_id == "1" and book.archive.unread_count() == 6)
	await _click("index_page",1)
	assert(not _clickable("document",8))
	await _click("document",7)
	assert(document_id == "7" and hud.reader.index_page == 1)
	await _click("finds")
	await _show_page("kit")
	await _click("documents")
	assert(hud.reader.index_page == 1 and hud.reader.record_id == "7")
	await _click("back")
	document_id = ""
	book.reset()
	assert(book.archive.load_records(source))


func _survey() -> void:
	player.position = Vector3(drone.x,0,-drone.y)
	focus_kind = "warden"
	book.gold = book.BELL_PRICE
	assert(book.progress_text() == "0.00%")
	await _show_page("tools")
	assert(not _clickable("buy_bell"))
	var to_collect := ceili(book.total_work() * .5)
	for i in book.left.size():
		var count := mini(to_collect,book.left[i])
		book.left[i] -= count
		to_collect -= count
	book._refresh()
	assert(book.progress() >= 0.5 and book.robot_unlocked())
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
	for i in book.MAX_ROBOTS:
		book.gold = book.robot_cost()
		await _show_page("tools")
		await _click("buy_robot")
		assert(book.robots == i+1 and book.gold == 0)
	assert(not _clickable("buy_robot"))
	await _show_page("kit")
	await _click("call_robot")
	assert(robot_called)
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
	assert(picked == 1 and book.progress() == 1.0/book.total_work())
	target = 90
	await _show_page("walk")
	assert(not near_warden() and hud.beacon_visible)
	await _show_page("map")
	var sheet := Rect2(Vector2.ZERO, hud.MAP_SIZE* hud.zoom)
	var north: Vector2 = hud._map_point(sheet,drone)-hud._map_point(sheet,plan())
	assert(is_equal_approx(north.y,-guide_distance*30.0*hud.zoom))
	player.position = Vector3(drone.x+.25,0,-drone.y)
	focus_kind = "warden"
	await _show_page("map")
	await _show_page("walk")
	assert(near_warden())
	await _show_page("kit")
	var receipt := book.sell()
	assert(receipt == book.value(Vector2i(90,0)))
	target = -1
	guide_warden = false
	var budget := 0
	for tool in book.tools:
		for price in tool.cost:
			budget += int(price)
	book.gold = budget
	await _show_page("tools")
	assert(_shop_choices() == [1])
	await _click("buy",1)
	assert(book.capacity() == 5 and _shop_choices() == [1])
	await _click("buy",1)
	assert(book.capacity() == 10 and _shop_choices() == [0,1])
	assert(hud._tool_stats(1,2) == "10 slots" and _clickable("buy",0))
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
	assert(hud._tool_stats(3,2).ends_with(" m"))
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
	player.position = Vector3(drone.x,0,-drone.y)
	await _show_page("tools")
	for i in book.tools.size():
		while book.cost(i) >= 0:
			await _click("buy",i)
	assert(_shop_choices().is_empty())
	assert(book.total_earned() == budget)
	assert(book.clean(84,0) == 1)
	assert(hud._station_label().contains("East Graves"))
	book.reset()
	drone = Vector2(0,7.5)
	player.position = Vector3(0,0,-2)
	focus_kind = ""


func _landings() -> void:
	for destination in [1,2,0]:
		await _show_page("lift")
		assert(not _clickable("take_lift",level))
		assert(_clickable("back"))
		await _click("take_lift",destination)
		assert(mode == "ride" and hud.hits.is_empty())
		await _show_page("walk")
		await _show_page("map")
		assert(hud.map_floor == destination and hud.focused_area == -1)
		for i in Levels.STOPS.size():
			await _click("sheet",i)
			assert(hud.map_floor == i and hud.focused_area == -1)
			await _click("lift_pin")
			var view: Rect2 = hud._view()
			var extent: Vector2 = hud._size_on_paper()*hud.zoom
			var sheet := Rect2(view.get_center()+hud.pan-extent*.5,extent)
			assert(view.has_point(hud._map_point(sheet,Levels.STOPS[i])))
		await _click("area",Plan.DESTINATIONS[0])
		assert(hud.map_floor == 0)
	assert(hud.floor_art.size() == 2)
	player.position = Vector3(0,0,-2)
	area = 0


func _run() -> void:
	await process_frame
	assert(hud.serif != ThemeDB.fallback_font)
	assert(hud.SYMBOLS.get_size() == Vector2(1024,1792))
	var seen := {}
	for symbol in hud.MARKS:
		assert(not seen.has(symbol), "Duplicate symbol " + symbol)
		seen[symbol] = true
	assert(seen.size() == 112 and seen.has("survey") and seen.has("landmark"))
	assert(seen.has("push") and seen.has("key") and seen.has("storage"))
	for variant in book.Catalog.PRICES:
		assert(hud.portraits.cells.has(variant))
	for symbol in hud.AREAS + hud.GLYPHS.values():
		assert(seen.has(symbol), "Missing mark " + str(symbol))
	await _show_page("front")
	await _search_furniture()
	await _equipment()
	await _progressive_shop()
	await _practice()
	await _inventory()
	await _voyage()
	await _documents()
	await _survey()
	await _landings()
	for i in Levels.CRYPT_ROOM:
		area = i
		pickup = i
		await _show_page("walk")
	for screen in ["pause","map","tools","notes","help","bench","restart","finds"]:
		await _show_page(screen)
		assert(not hud.hits.is_empty())
	await _show_page("map")
	for i in Levels.CRYPT_ROOM:
		await _click("area",i)
		assert(hud.focused_area == i)
		var view: Rect2 = hud._view()
		assert(hud.map_floor == Levels.layer(points[i*6]))
		var extent: Vector2 = hud._size_on_paper()*hud.zoom
		var sheet := Rect2(view.get_center()+hud.pan-extent*.5,extent)
		for j in range(i*6,i*6+6):
			assert(view.has_point(hud._map_point(sheet,points[j])), "Missing site %d on plan" % j)
		assert(hud.marked_site == -1, "Area navigation must leave journal landmarks hidden")
	await _click("fit")
	assert(hud.focused_area == -1 and hud.pan == Vector2.ZERO)
	for action in ["larger","smaller","width","fit","actual","back"]:
		await _click(action)
	assert(mode == "walk")
	# Hidden finds give away neither their room nor a location pin.
	for i in book.finds.size():
		selected = i
		var pile := int(book.finds[i].pile)
		await _show_page("finds")
		assert(not _clickable("locate") and not _clickable("select",i))
		hud._action("locate",pile)
		assert(mode == "finds" and hud.marked_site == -1)
		book.left[pile] = 0
		await _show_page("finds")
		assert(_clickable("select",i))
		await _click("locate",pile)
		book.left[pile] = book.units(pile)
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
	var expected_gold := book.gold + book.finds_value()
	book.voyage.accept(book.voyage.space()-2)
	assert(hud._find_offer() == Vector2i(2,book.finds[0].gold+book.finds[1].gold))
	book.voyage.reset()
	book.completed = true
	for i in book.finds.size():
		selected = i
		await _show_page("finds")
	await _click("review")
	await _click("cancel")
	assert(book.gold == 260)
	await _click("review")
	await _click("confirm")
	assert(book.gold == expected_gold)
	await _show_page("bench")
	await _show_page("tools")
	await _show_page("pause")
	await _show_page("notes")
	await _click("note")
	await _click("note")
	for i in hud.STUDIES.size():
		await _click("page_note",i)
		assert(hud.note == i)
	assert(hud.images.size() == 33)
	for path in hud.images:
		assert(hud.images[path] != null, "Missing art " + path)
	print("HUD checks passed for 112 symbols, document reader, Warden trips, inventory, rolls, sacks, robots, storage, keys, paged cargo, pause tabs, equipment, lantern, Survey Bell, revealed finds, Warden stations, aimed upgrades, three lift stops, 19 areas, 25 journal landmarks, sales and field notes.")
	quit()
