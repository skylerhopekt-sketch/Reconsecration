extends RefCounted
## The entire cleanup economy. Room indexes are zero-based, with six piles each.
## One temple-wide meter combines debris, grime and repairs.

const CryptPlan := preload("res://scripts/crypt_plan.gd")
const Levels := preload("res://scripts/levels.gd")
const CONFIG_PATH := "res://assets/temple.json"
const FINDS_PATH := "res://assets/finds.json"
const Plan := preload("res://scripts/storage_plan.gd")
const Catalog := preload("res://scripts/salvage.gd")
const Hours := preload("res://scripts/hours.gd")
const Consecration := preload("res://scripts/consecration.gd")
const Binding := preload("res://scripts/binding.gd")
const Sanshi := preload("res://scripts/sanshi_state.gd")
const Pyre := preload("res://scripts/pyre_state.gd")
const Lazarus := preload("res://scripts/lazarus_state.gd")
const SUNRISE := 7.0
const DUSK := 18.0
const COURTYARD := 11
const Voyage := preload("res://scripts/voyage.gd")
const Archive := preload("res://scripts/archive.gd")
const Restoration := preload("res://scripts/restoration.gd")
const DEFAULT_SAVE := "user://reconsecration-v8.json"
const PILES := 6
const PRE_CELLAR_PILES := 22 * PILES
const VERSION := 8
const BELL_PRICE := 240
const LANTERN_PRICE := 15
const WHITE_CANDLE_PRICE := 1
const WHITE_CANDLE_LIMIT := 41
const KIT_PRICE := Restoration.KIT_PRICE
const BENCH_PRICE := Restoration.BENCH_PRICE
const ORDER_LIMIT := Restoration.ORDER_LIMIT
const FRUIT := 10000
const LEMON_PRICE := 15
const GROW_TIME := 120.0
const FRUIT_COUNT := 4
const HAND := 0
const BROOM := 1
const SURVEY_BELL := 2
const ROLL := 3
const WASH := 4
const DEFAULT_TOOL_ORDER: Array[int] = [HAND, BROOM, SURVEY_BELL, ROLL, WASH]
const ROLL_SIZE := 12
const ROLL_PRICE := 12
const ROBOT_COSTS := [420, 680]
const MAX_ROBOTS := 2
const ROBOT_BIN := Plan.BINS
# The Warden refits the entire fleet, including later purchases.
# The rows correspond to bin, drive and suction.
const ROBOT_UPGRADE_COSTS := [[180,360], [220,460], [260,540]]
const ROBOT_CAPACITIES := [6,8,10]
const ROBOT_SPEEDS := [.75,1.,1.25]
const ROBOT_INTERVALS := [8.,6.,4.5]
const SACK_BIN := ROBOT_BIN + MAX_ROBOTS
const SACK_CAPACITY := 6
const MAX_SACKS := 96
const BIN_COUNT := SACK_BIN + MAX_SACKS
# Allow a position and yaw for the entire stock, including JSON overhead.
const MAX_SAVE_BYTES := 384 * 1024

var rooms: Array = []
var tools: Array = []
var finds: Array[Dictionary] = []
var sold: Array[bool] = []
var gold: int = 0
var hours := Hours.new()
var rites := Consecration.new()
var lazarus := Lazarus.new()
var nile: Binding:
	get:
		return rites.nile
var sanshi: Sanshi:
	get:
		return rites.sanshi
var pyre: Pyre:
	get:
		return rites.pyre
var ward_lit: bool:
	get:
		return rites.ward_lit
var voyage := Voyage.new()
var archive := Archive.new()
var restore: Restoration
var keys_held: Array[bool] = []
var opened: Array[bool] = []
var entrances: Array[bool] = [false, false]
var bins: Array[Array] = []
var robots := 0
var robot_levels: Array[int] = [0,0,0]
# A unit can leave its assigned floor for a delivery. Only manual placement
# changes this post, which stays in plan coordinates across trips and saves.
var robot_posts: Array[Vector2] = []
var rolls_bought := 0
var bags_left := 0
var sack_heads: Dictionary[Vector2i, int] = {}
var cargo: Array[Vector2i] = []
var fruit_time: Array[float] = [0.0, 0.0, 0.0, 0.0]
var harvested := 0
var _fruit_elapsed := 0.0
# One owned piece may be in the hand. Its slot stays reserved until the
# piece is bagged, sold, offered, reclaimed, put down or thrown.
const EMPTY_HAND := Vector2i(-1,-1)
var hand := EMPTY_HAND
var trash: int = 0
var scrap: int = 0
var levels: Array[int] = [0, 0, 0, 0]
var station: int = COURTYARD
var bell: bool = false
var lantern: bool = false
var lantern_lit: bool = false
var white_candles := 0
var relit: Array[Vector2i] = []
var equipped: int = HAND
var tool_order: Array[int] = []
var _wheel_skipped := 0
var left: Array[int] = []
var masks: Array[int] = []
# Original pile and slot stay fixed even when a piece crosses into another room.
var poses: Dictionary[Vector2i, Vector3] = {}
var completed: bool = false
var save_ok: bool = true
var _path: String
var _stored: Dictionary[Vector2i, int] = {}
var _most_picked := 0
var _legacy_unlocks := 0
var _sorting_gold := 0
var _supply: Array[int] = []
var _total := 0
var _claimed: Array[bool] = []
var _find_by_pile: Dictionary = {}
var _find_by_id: Dictionary = {}


func _init(save_path: String = DEFAULT_SAVE) -> void:
	_path = save_path
	var config: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if typeof(config) != TYPE_DICTIONARY:
		push_error("Cannot read %s" % CONFIG_PATH)
		return
	rooms = config["rooms"]
	tools = config["tools"]
	if not _read_finds():
		push_error("Invalid finds catalogue at %s" % FINDS_PATH)
	_start()


func _read_finds() -> bool:
	var items: Variant = JSON.parse_string(FileAccess.get_file_as_string(FINDS_PATH))
	if typeof(items) != TYPE_ARRAY:
		return false
	var catalogue: Array[Dictionary] = []
	var by_pile: Dictionary = {}
	var by_id: Dictionary = {}
	for item: Variant in items:
		if typeof(item) != TYPE_DICTIONARY:
			return false
		for field in ["id", "name", "note"]:
			if typeof(item.get(field)) != TYPE_STRING or str(item[field]).strip_edges().is_empty():
				return false
		if not _within(item.get("pile"), rooms.size() * PILES - 1):
			return false
		if not _within(item.get("gold"), 1000000) or int(item["gold"]) == 0:
			return false
		var key: String = str(item["id"])
		var pile: int = int(item["pile"])
		if by_pile.has(pile) or by_id.has(key):
			return false
		by_pile[pile] = catalogue.size()
		by_id[key] = catalogue.size()
		item["gold"] = int(item["gold"])
		item["pile"] = pile
		catalogue.append(item)
	finds = catalogue
	_find_by_pile = by_pile
	_find_by_id = by_id
	return true


func _start() -> void:
	gold = 0
	voyage.reset()
	hours = Hours.new()
	rites = Consecration.new()
	lazarus = Lazarus.new()
	archive.reset()
	restore = Restoration.new(rites.pyre)
	trash = 0
	scrap = 0
	_most_picked = 0
	_legacy_unlocks = 0
	_sorting_gold = 0
	_supply.clear()
	_total = 0
	fruit_time.fill(0.0)
	harvested = 0
	_fruit_elapsed = 0.0
	keys_held.resize(Plan.ORDER.size())
	keys_held.fill(false)
	opened.resize(Plan.ORDER.size())
	opened.fill(false)
	entrances.fill(false)
	bins.clear()
	robots = 0
	robot_levels.fill(0)
	robot_posts.resize(MAX_ROBOTS)
	robot_posts.fill(Vector2.INF)
	rolls_bought = 0
	bags_left = 0
	sack_heads.clear()
	_stored.clear()
	cargo.clear()
	hand = EMPTY_HAND
	for bin in range(Plan.BINS):
		var pieces := Plan.seed(bin, rooms)
		bins.append(pieces)
		for id: Vector2i in pieces:
			_stored[id] = bin
	for bin in range(Plan.BINS, BIN_COUNT):
		var empty: Array[Vector2i] = []
		bins.append(empty)
	levels.fill(0)
	station = COURTYARD
	bell = false
	lantern = false
	lantern_lit = false
	white_candles = 0
	relit.clear()
	equipped = HAND
	tool_order.assign(DEFAULT_TOOL_ORDER)
	_wheel_skipped = 0
	_claimed.resize(finds.size())
	_claimed.fill(false)
	sold.resize(finds.size())
	sold.fill(false)
	left.clear()
	masks.clear()
	poses.clear()
	for i in range(rooms.size() * PILES):
		var base := int(rooms[floori(i / float(PILES))]["units"])
		var count := Catalog.units(i, base)
		_supply.append(count)
		_total += count
		left.append(count)
		masks.append(0)
	completed = false


func _refresh() -> void:
	var points := work_done()
	_most_picked = maxi(_most_picked, points)
	completed = points == total_work() and cargo.all(func(id: Vector2i) -> bool: return id.x == FRUIT)


func reset() -> void:
	_start()
	save_game()


func remaining(room: int) -> int:
	if room < 0 or room >= rooms.size():
		return 0
	var count: int = 0
	for i in range(room * PILES, (room + 1) * PILES):
		count += left[i]
	return count - _packed_count(room)


func total_left() -> int:
	var count: int = 0
	for n: int in left:
		count += n
	return count - _packed_count()


# A tied sack uses one slot. Its followers stay in their original piles until
# sale so returning the sack to storage can restore the exact same pieces.
func _packed_count(room: int = -1) -> int:
	if sack_heads.is_empty():
		return 0
	var count := 0
	for head in cargo:
		if sack_heads.has(head):
			for id: Vector2i in bins[sack_heads[head]]:
				if room < 0 or floori(id.x / float(PILES)) == room:
					count += 1
	return count


func total_pieces() -> int:
	return _total


func units(i: int) -> int:
	return _supply[i] if i >= 0 and i < _supply.size() else 0


func kind(id: Vector2i) -> String:
	if id.x == FRUIT and id.y >= 0:
		return "Lemon"
	if sack_heads.has(id):
		return "Sack"
	return Catalog.kind(id) if id.y >= 0 and id.y < units(id.x) else ""


func title(id: Vector2i) -> String:
	if id.x == FRUIT and id.y >= 0:
		return "Lemon"
	if sack_heads.has(id):
		return "Tied sack ×%d" % (bins[sack_heads[id]].size() + 1)
	return Catalog.title(id) if id.y >= 0 and id.y < units(id.x) else ""


func value(id: Vector2i) -> int:
	if id.x == FRUIT and id.y >= 0:
		return LEMON_PRICE
	if id.y < 0 or id.y >= units(id.x):
		return 0
	var amount := Catalog.value(id) + bonus()
	if sack_heads.has(id):
		for follower: Vector2i in bins[sack_heads[id]]:
			amount += Catalog.value(follower) + bonus()
	return amount


func total_work() -> int:
	return total_pieces() + Restoration.TOTAL


func work_done() -> int:
	return total_pieces() - total_left() + restore.points()


func finished_work() -> bool:
	return work_done() == total_work()


func knots_untied() -> bool:
	return (completed and nile.released and restore.bell_clean and sanshi.complete()
			and tree_free(Pyre.OLIVE) and tree_free(Pyre.LEMON) and lazarus.released)


func progress() -> float:
	return float(work_done()) / total_work()


func progress_text() -> String:
	return "%.2f%%" % (floori(progress() * 10000.0) / 100.0)


func bell_unlocked() -> bool:
	return bell or _legacy_unlocks >= 2 or progress() >= 0.5


func can_spend(amount: int) -> bool:
	return amount >= 0 and gold >= amount


func buy_bell() -> bool:
	if voyage.away() or bell or not can_spend(BELL_PRICE) or not bell_unlocked():
		return false
	gold -= BELL_PRICE
	bell = true
	save_game()
	return true


func buy_lantern() -> bool:
	if voyage.away() or lantern or not can_spend(LANTERN_PRICE):
		return false
	gold -= LANTERN_PRICE
	lantern = true
	hours.oil = Hours.FLASK
	lantern_lit = true
	save_game()
	return true


func buy_oil() -> bool:
	if voyage.away() or not lantern or hours.oil > Hours.FLASK or not can_spend(Hours.PRICE):
		return false
	gold -= Hours.PRICE
	hours.bought += 1
	hours.oil += Hours.FLASK
	save_game()
	return true


func knows_lazarus() -> bool:
	return archive.has_read(Lazarus.PAGE)


func candle_limit() -> int:
	return WHITE_CANDLE_LIMIT + (lazarus.tapers.size() if knows_lazarus() else 0)


func lit_candles() -> int:
	return relit.size() + lazarus.lit()


func can_buy_white_candle() -> bool:
	return not voyage.away() and white_candles + lit_candles() < candle_limit() and can_spend(WHITE_CANDLE_PRICE)


func buy_white_candle() -> bool:
	if not can_buy_white_candle():
		return false
	gold -= WHITE_CANDLE_PRICE
	white_candles += 1
	save_game()
	return true


# The socket belongs to the original decor, even if the old candle is now
# in a drawer, in a sack or lying elsewhere on the floor.
func _candle_removed(id: Vector2i, bits: Array[int], storage: Dictionary, moved: Dictionary) -> bool:
	if not Catalog.decor.has(id) or Catalog.kind(id) != "Candle":
		return false
	return (bits[id.x] & (1 << id.y)) != 0 or storage.has(id) or moved.has(id)


func candle_vacant(id: Vector2i) -> bool:
	return not relit.has(id) and _candle_removed(id, masks, _stored, poses)


func place_white_candle(id: Vector2i) -> bool:
	if white_candles < 1 or not candle_vacant(id):
		return false
	white_candles -= 1
	relit.append(id)
	save_game()
	return true


func _advance_taper(i: int, expected: int) -> bool:
	if not knows_lazarus() or i < 0 or i >= lazarus.tapers.size() or lazarus.tapers[i] != expected:
		return false
	if expected == Lazarus.Stage.BURNED:
		if white_candles < 1:
			return false
		white_candles -= 1
	lazarus.tapers[i] += 1
	save_game()
	return true


func take_taper(i: int) -> bool:
	return _advance_taper(i, Lazarus.Stage.BLACK)


func burn_taper(i: int) -> bool:
	return pyre.active and _advance_taper(i, Lazarus.Stage.CARRIED)


func replace_taper(i: int) -> bool:
	return _advance_taper(i, Lazarus.Stage.BURNED)


func pray_lazarus() -> bool:
	if not knows_lazarus() or not rites.known.has("lord") or lazarus.prayed:
		return false
	lazarus.prayed = true
	save_game()
	return true


func wash_lazarus() -> bool:
	if equipped != WASH or not restore.kit or not knows_lazarus() or not lazarus.ready() or lazarus.released:
		return false
	lazarus.released = true
	save_game()
	return true


func learn_prayer(id: String) -> bool:
	if not Consecration.PRAYERS.has(id) or rites.known.has(id):
		return false
	var page: String = Consecration.PRAYERS[id].get("document", "")
	if not page.is_empty() and not archive.has_read(page):
		return false
	if page.begins_with("nile_") and not informed("cotton"):
		return false
	rites.known.append(id)
	save_game()
	return true


func read_page(id: String) -> void:
	if not archive.has(id):
		return
	var changed := archive.mark_read(id)
	if id == "firepit":
		pyre.informed = true
	for prayer: String in Consecration.PRAYERS:
		if Consecration.PRAYERS[prayer].get("document", "") == id and learn_prayer(prayer):
			return # The prayer and read status were saved together.
	if changed:
		save_game()


func shrine_items() -> Array[Dictionary]:
	return rites.items(self)


func consecrate(id: String, prayers: Array) -> bool:
	if not rites.apply_to(self, id, prayers):
		return false
	save_game()
	return true


func blessed(prayer: String) -> bool:
	return rites.active.has(prayer)


func tend_pyre() -> bool:
	if not pyre.advance(self):
		return false
	save_game()
	return true


# Before either tree bears fruit, a player can exhaust every sale. The
# Warden's reserve goes straight to the pit, outside the workshop and pouch.
func _missing_firewood() -> bool:
	return (pyre.stage == Pyre.Stage.EMPTY and not pyre.donated_wood
			and restore.stock[Pyre.LUMBER] == 0 and restore.pending[Pyre.LUMBER] == 0
			and not can_reclaim(Pyre.LUMBER))


func _missing_fire_oil() -> bool:
	return (not pyre.lit and not pyre.donated_oil and rites.count("olive_oil") == 0
			and rites.count("olive") < Consecration.OLIVES_PER_FLASK)


func needs_bundle() -> bool:
	if voyage.away() or pyre.lit or not archive.has("firepit") or archive.unread("firepit"):
		return false
	var cost := 0
	if _missing_firewood():
		if not restore.unlocked:
			cost += BENCH_PRICE
		if reclaimable(Pyre.LUMBER) == 0:
			cost += supply_price()
	if _missing_fire_oil():
		cost += int(Consecration.SUPPLIES.olive_oil.price)
	return cost > gold


func emergency_bundle() -> bool:
	if not needs_bundle():
		return false
	if _missing_firewood():
		pyre.donated_wood = true
	if _missing_fire_oil():
		pyre.donated_oil = true
	save_game()
	return true


func tree_free(i: int) -> bool:
	return i >= 0 and i < pyre.trees.size() and pyre.trees[i] == Pyre.RootStage.BLESSED


func _advance_tree(i: int, expected: int) -> bool:
	if i < 0 or i >= pyre.trees.size() or pyre.trees[i] != expected:
		return false
	if not archive.has("witch_jars") or archive.unread("witch_jars"):
		return false
	pyre.trees[i] += 1
	save_game()
	return true


func take_jar(i: int) -> bool:
	return _advance_tree(i, Pyre.RootStage.BURIED)


func burn_jar(i: int) -> bool:
	return pyre.active and _advance_tree(i, Pyre.RootStage.CARRIED)


func bless_tree(i: int) -> bool:
	return pyre.active and rites.known.has("michael") and _advance_tree(i, Pyre.RootStage.BURNED)


func cursed(id: Vector2i) -> bool:
	return kind(id) in Pyre.CURSED and stored(id) < SACK_BIN and not pyre.burned.has(id)


func burn_curse(id: Vector2i) -> bool:
	if not pyre.active or not cargo.has(id) or not cursed(id):
		return false
	_release_slot(id)
	cargo.erase(id)
	pyre.burned.append(id)
	_refresh()
	save_game()
	return true


func gather_fu(kind: String) -> bool:
	if not archive.has_read("fu_recipe") or not sanshi.gather(kind):
		return false
	save_game()
	return true


func begin_fu() -> bool:
	if not archive.has_read("fu_recipe") or not rites.known.has("fu_prayer"):
		return false
	if not sanshi.begin():
		return false
	save_game()
	return true


func offering() -> String:
	var olives := rites.count("olive")
	if olives > rites.marked("olive"):
		return "olive"
	for id in cargo:
		if id.x == FRUIT:
			return "lemon"
	return "olive" if olives > 0 else ""


func offer_sanshi(index: int, charmed: bool) -> bool:
	if index < 0 or index >= sanshi.cleared.size() or sanshi.cleared[index]:
		return false
	if charmed and (sanshi.charms < 1 or not archive.has_read("sanshi")):
		return false
	match offering():
		"olive":
			rites.consume("supply:olive:", rites.count("olive"), 1)
			sanshi.olives += 1
		"lemon":
			for slot in cargo.size():
				if cargo[slot].x == FRUIT:
					_release_slot(cargo[slot])
					cargo.remove_at(slot)
					sanshi.lemons += 1
					break
		_:
			return false
	if charmed:
		sanshi.charms -= 1
		sanshi.cleared[index] = true
	save_game()
	return true


func accept_covenant() -> bool:
	if nile.covenant:
		return false
	nile.covenant = true
	save_game()
	return true


func informed(action: String) -> bool:
	return nile.covenant and archive.has_read(nile.PAGES.cotton) and archive.has_read(nile.entry(action))


func buy_cotton() -> bool:
	if voyage.away() or nile.cotton or not informed("buy") or not can_spend(Binding.COTTON_PRICE):
		return false
	gold -= Binding.COTTON_PRICE
	nile.cotton = true
	save_game()
	return true


func anoint_cotton() -> bool:
	if not informed("anoint") or not nile.cotton or nile.anointed or rites.ward_flasks() == 0:
		return false
	rites.consume("supply:olive_oil:", rites.count("olive_oil"), 1, true)
	nile.anointed = true
	save_game()
	return true


func toggle_ears() -> bool:
	if not informed("equip") or not nile.anointed or nile.hauling:
		return false
	nile.ears = not nile.ears
	save_game()
	return true


func _set_stage(stage: int) -> bool:
	nile.stage = stage
	save_game()
	return true


func fill_bowl() -> bool:
	if not informed("fill") or nile.stage != Binding.Stage.EMPTY:
		return false
	return _set_stage(Binding.Stage.WATER)


func mix_bowl() -> bool:
	if not informed("mix") or not nile.water or not rites.marks.has("water"):
		return false
	# Validate the whole recipe before any of the three offerings leave the pouch.
	if rites.marked("rock_salt") == 0 or rites.marked("sidr") == 0:
		return false
	for kind in ["rock_salt", "sidr"]:
		rites.consume("supply:%s:" % kind, rites.count(kind), 1, true)
	rites.marks.erase("water")
	return _set_stage(Binding.Stage.MIXED)


func pour_bowl() -> bool:
	if not informed("pour") or not nile.ears or not nile.mixed or not rites.marks.has("bowl"):
		return false
	rites.marks.erase("bowl")
	return _set_stage(Binding.Stage.PURE)


func drain_cistern() -> bool:
	if not informed("drain") or not nile.ears or nile.stage != Binding.Stage.PURE:
		return false
	return _set_stage(Binding.Stage.DRAINED)


func haul_bag() -> bool:
	if not informed("haul") or not nile.ears or nile.stage != Binding.Stage.DRAINED:
		return false
	return _set_stage(Binding.Stage.HAULING)


func drop_bag() -> bool:
	if not nile.hauling:
		return false
	return _set_stage(Binding.Stage.DRAINED)


func place_bag() -> bool:
	if not informed("haul") or not nile.hauling:
		return false
	return _set_stage(Binding.Stage.BIER)


func funeral_rites() -> bool:
	if not informed("funeral") or nile.stage != Binding.Stage.BIER:
		return false
	return _set_stage(Binding.Stage.RELEASED)


func collect_supply(id: String, site: String) -> bool:
	if id not in ["rock_salt", "sidr"] or site.is_empty() or rites.collected.has(site):
		return false
	if rites.count(id) >= Consecration.MAX_STOCK:
		return false
	rites.collected[site] = id
	save_game()
	return true


func buy_supply(id: String) -> bool:
	if voyage.away() or not Consecration.SUPPLIES.has(id):
		return false
	var amount: int = Consecration.SUPPLIES[id].price
	if amount <= 0 or not can_spend(amount) or rites.count(id) >= Consecration.MAX_STOCK:
		return false
	gold -= amount
	rites.bought[id] = int(rites.bought.get(id, 0)) + 1
	save_game()
	return true


func pick_olive(index: int) -> bool:
	if not tree_free(Pyre.OLIVE) or index < 0 or index >= rites.olive_time.size() or rites.olive_time[index] > 0.0:
		return false
	if rites.count("olive") >= Consecration.MAX_STOCK:
		return false
	rites.harvested += 1
	rites.olive_time[index] = Hours.CYCLE
	save_game()
	return true


func press_oil() -> bool:
	var olives := rites.count("olive")
	if olives < Consecration.OLIVES_PER_FLASK or rites.count("olive_oil") >= Consecration.MAX_STOCK:
		return false
	rites.consume("supply:olive:", olives, Consecration.OLIVES_PER_FLASK)
	rites.pressed += 1
	save_game()
	return true


func sleep() -> float:
	if hours.time >= SUNRISE and hours.time < DUSK:
		return 0.0
	var elapsed := fposmod(SUNRISE - hours.time, 24.0) * Hours.CYCLE / 24.0
	lantern_lit = false
	rites.ward_lit = false
	hours.time = SUNRISE
	rites.advance(elapsed)
	tick_fruit(elapsed)
	save_game()
	return elapsed


func tick_hours(delta: float) -> bool:
	if delta <= 0.0 or not is_finite(delta):
		return false
	var protected_flame := ward_lit
	rites.advance(delta)
	var persist := hours.advance(delta, lantern_lit, 0.75 if blessed("light") else 1.0)
	var dry := (lantern_lit and hours.oil <= 0.0) or (protected_flame and not ward_lit)
	if dry:
		lantern_lit = false
	if persist or dry:
		save_game()
	return dry


func toggle_ward() -> bool:
	if not lantern:
		return false
	if ward_lit:
		rites.ward_lit = false
	elif not rites.light_ward():
		return false
	lantern_lit = false
	save_game()
	return true


func toggle_lantern() -> bool:
	if ward_lit:
		return toggle_ward()
	if not lantern or hours.oil <= 0.0:
		return false
	lantern_lit = not lantern_lit
	save_game()
	return true


func robot_cost() -> int:
	return ROBOT_COSTS[robots] if robots < MAX_ROBOTS else -1


func robot_unlocked() -> bool:
	return _legacy_unlocks >= 1 or _most_picked * 4 >= total_work()


func buy_robot() -> bool:
	var amount := robot_cost()
	if voyage.away() or not can_spend(amount) or not robot_unlocked():
		return false
	gold -= amount
	robots += 1
	save_game()
	return true


func robot_capacity() -> int:
	return ROBOT_CAPACITIES[robot_levels[0]]


func robot_speed() -> float:
	return ROBOT_SPEEDS[robot_levels[1]]


func robot_interval() -> float:
	return ROBOT_INTERVALS[robot_levels[2]]


func robot_upgrade_cost(index: int) -> int:
	if robots == 0 or index < 0 or index >= robot_levels.size():
		return -1
	var costs: Array = ROBOT_UPGRADE_COSTS[index]
	var rank := robot_levels[index]
	return costs[rank] if rank < costs.size() else -1


func upgrade_robot(index: int) -> bool:
	var amount := robot_upgrade_cost(index)
	if voyage.away() or not can_spend(amount):
		return false
	gold -= amount
	robot_levels[index] += 1
	save_game()
	return true


func buy_roll() -> bool:
	if voyage.away() or levels[1] == 0 or not can_spend(ROLL_PRICE):
		return false
	gold -= ROLL_PRICE
	rolls_bought += 1
	bags_left += ROLL_SIZE
	save_game()
	return true


func use_bag() -> bool:
	if bags_left <= 0:
		return false
	bags_left -= 1
	if bags_left == 0 and equipped == ROLL:
		equipped = HAND
	save_game()
	return true


func _available(index: int, owns_broom: bool, owns_bell: bool, bags: int, owns_kit: bool) -> bool:
	return (index == HAND or (index == BROOM and owns_broom) or (index == SURVEY_BELL and owns_bell)
			or (index == ROLL and bags > 0) or (index == WASH and owns_kit))


func can_equip(index: int) -> bool:
	return _available(index, levels[0] > 0, bell, bags_left, restore.kit)


# Store tool IDs independently of the equipped item. A spent roll keeps
# its place for the next purchase, and the left hand carries the lantern.
func tool_in_wheel(index: int) -> bool:
	return index in DEFAULT_TOOL_ORDER and (_wheel_skipped & (1 << index)) == 0


func toggle_wheel_tool(index: int) -> bool:
	if index not in DEFAULT_TOOL_ORDER:
		return false
	_wheel_skipped ^= 1 << index
	save_game()
	return true


func move_tool(index: int, direction: int, owned_only := false) -> bool:
	var from := tool_order.find(index)
	var to := from + direction
	if from < 0 or direction not in [-1, 1] or to < 0 or to >= tool_order.size():
		return false
	if owned_only:
		if not can_equip(index):
			return false
		while to >= 0 and to < tool_order.size() and not can_equip(tool_order[to]):
			to += direction
		if to < 0 or to >= tool_order.size():
			return false
	tool_order.remove_at(from)
	tool_order.insert(to,index)
	save_game()
	return true


func reset_tool_order() -> void:
	tool_order.assign(DEFAULT_TOOL_ORDER)
	save_game()


func _read_tool_order(value: Variant) -> void:
	# Preferences can be reset independently of the campaign.
	tool_order.assign(DEFAULT_TOOL_ORDER)
	if not value is Array or value.size() != DEFAULT_TOOL_ORDER.size():
		return
	var order: Array[int] = []
	for id in value:
		if not _within(id, WASH) or order.has(int(id)):
			return
		order.append(int(id))
	tool_order = order


func equip(index: int) -> bool:
	if index == equipped or not can_equip(index):
		return false
	equipped = index
	save_game()
	return true


func take_kit() -> bool:
	if voyage.away() or restore.kit or gold < KIT_PRICE:
		return false
	gold -= KIT_PRICE
	restore.kit = true
	return equip(WASH)


func unlock_bench() -> bool:
	if restore.unlocked or gold < BENCH_PRICE:
		return false
	gold -= BENCH_PRICE
	restore.unlocked = true
	save_game()
	return true


func wash_bell() -> bool:
	if equipped != WASH or not restore.kit or restore.bell_clean:
		return false
	restore.bell_clean = true
	save_game()
	return true


func wash(index: int) -> bool:
	if equipped != WASH or not restore.kit or index < 0 or index >= restore.washed.size() or restore.washed[index]:
		return false
	restore.washed[index] = true
	_refresh()
	save_game()
	return true


func _bundle(head: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = [head]
	if sack_heads.has(head):
		result.append_array(bins[sack_heads[head]])
	return result


func materials_in(head: Vector2i) -> Array[int]:
	var counts: Array[int] = [0, 0, 0, 0]
	if head.x != FRUIT:
		for id in _bundle(head):
			var m: int = Catalog.RECLAIM.get(Catalog.kind(id), -1)
			if m >= 0:
				counts[m] += 1
	return counts


func salvage_label(head: Vector2i) -> String:
	var counts := materials_in(head)
	var labels := PackedStringArray()
	for m in counts.size():
		if counts[m] > 0:
			var name: String = Restoration.MATERIALS[m]
			labels.append("%d %s" % [counts[m], name] if sack_heads.has(head) else name)
	return " · ".join(labels)


func reclaimable(material: int) -> int:
	if material < 0 or material >= Restoration.MATERIALS.size():
		return 0
	var count := 0
	for head in cargo:
		count += materials_in(head)[material]
	return count


func can_reclaim(material: int) -> bool:
	return restore.unlocked and reclaimable(material) > 0


# When the first item is reclaimed, the next survivor represents the sack.
# Only this head and fully reclaimed pieces carry collection bits.
func _sort_slot(slot: int, material: int) -> void:
	var head := cargo[slot]
	if head.x == FRUIT:
		return
	var bin: int = sack_heads.get(head, -1)
	var keep: Array[Vector2i] = []
	for id in _bundle(head):
		var type := Catalog.kind(id)
		if Catalog.RECLAIM.get(type, -1) != material:
			keep.append(id)
			continue
		if id != head:
			_remove_stored(bin, id)
			masks[id.x] |= 1 << id.y
			left[id.x] -= 1
		restore.receipts[type] = restore.receipts.get(type, 0) + 1
		restore.stock[material] += 1
		restore.reclaimed[material] += 1
	sack_heads.erase(head)
	if keep.is_empty():
		cargo.remove_at(slot)
		_release_slot(head)
		return
	var first := keep[0]
	if first != head:
		_remove_stored(bin, first)
		masks[first.x] |= 1 << first.y
		left[first.x] -= 1
		_release_slot(head)
		cargo[slot] = first
		if _is_scrap(first.x):
			scrap += 1
		else:
			trash += 1
	if keep.size() > 1:
		sack_heads[first] = bin


func reclaim(material: int) -> bool:
	if not can_reclaim(material):
		return false
	for slot in range(cargo.size() - 1, -1, -1):
		_sort_slot(slot, material)
	_refresh()
	save_game()
	return true


func supply_price() -> int:
	return Restoration.PRICE


func order_materials(amounts: Array) -> bool:
	if not restore.unlocked or voyage.away() or restore.pending.max() > 0 or amounts.size() != Restoration.MATERIALS.size():
		return false
	var count := 0
	for i in amounts.size():
		if not _within(amounts[i], restore.needed(i)):
			return false
		count += int(amounts[i])
	var cost_gold := count * supply_price()
	if count < 1 or count > ORDER_LIMIT or not can_spend(cost_gold) or not voyage.procure():
		return false
	gold -= cost_gold
	for i in amounts.size():
		restore.pending[i] = int(amounts[i])
		restore.bought[i] += int(amounts[i])
	save_game()
	return true


# Called when the Warden returns, before saving the new voyage state.
func receive_order() -> bool:
	if voyage.away() or restore.pending.max() == 0:
		return false
	for i in restore.pending.size():
		restore.stock[i] += restore.pending[i]
	restore.pending.fill(0)
	return true


func craft(part: int) -> bool:
	if not restore.can_craft(part):
		return false
	for material in Restoration.MATERIALS.size():
		rites.consume("stock:%d:" % material, restore.stock[material], Restoration.RECIPES[part][material])
		restore.stock[material] -= Restoration.RECIPES[part][material]
	restore.parts[part] += 1
	save_game()
	return true


func repair(index: int) -> bool:
	if not restore.unlocked or index < 0 or index >= restore.fixed.size() or restore.fixed[index]:
		return false
	var part: int = Restoration.Plan.PART_IDS[index]
	if restore.parts[part] == 0:
		return false
	rites.consume("part:%d:" % part, restore.parts[part], 1)
	restore.parts[part] -= 1
	restore.fixed[index] = true
	_refresh()
	save_game()
	return true


func power() -> int:
	return int(tools[0]["values"][levels[0]]) + int(blessed("labor"))


func reach() -> float:
	return float(tools[0]["reach"][levels[0]]) + (0.5 if blessed("lord") else 0.0)


func capacity() -> int:
	return int(tools[1]["values"][levels[1]])


func warden_radius() -> float:
	return float(tools[3]["values"][levels[3]]) + (0.75 if blessed("peace") else 0.0)


func assign_station(index: int) -> bool:
	if levels[3] < 2 or index < 0 or index >= Levels.GROUND_ROOMS or index == station:
		return false
	var door := Plan.door_for_room(index)
	if door >= 0 and not keys_held[door]:
		return false
	station = index
	save_game()
	return true


func bonus() -> int:
	return int(tools[2]["values"][levels[2]])


func requirement(index: int) -> String:
	if index == 0 and levels[1] < 2:
		return "Requires 10-slot bag"
	if index == 2 and levels[0] < 1:
		return "Requires broom I"
	if index == 3 and levels[0] < 2:
		return "Requires broom II"
	return ""


func locked(index: int) -> bool:
	return index < 0 or index >= tools.size() or not requirement(index).is_empty()


func cost(index: int) -> int:
	if index < 0 or index >= tools.size():
		return -1
	var costs: Array = tools[index]["cost"]
	if levels[index] >= costs.size():
		return -1
	return int(costs[levels[index]])


func upgrade(index: int) -> bool:
	var amount: int = cost(index)
	if voyage.away() or locked(index) or not can_spend(amount):
		return false
	gold -= amount
	levels[index] += 1
	save_game()
	return true


func _is_scrap(index: int) -> bool:
	return index != FRUIT and (index % PILES == 1 or index % PILES == 4)


func _release_slot(id: Vector2i) -> void:
	if hand == id:
		hand = EMPTY_HAND
	if _is_scrap(id.x):
		scrap -= 1
	else:
		trash -= 1


func door_name(door_id: int) -> String:
	if door_id < 0 or door_id >= keys_held.size():
		return ""
	return str(rooms[Plan.room_for_door(door_id)]["name"])


func claim_key(bin: int) -> bool:
	if bin < 0 or bin >= Plan.BINS:
		return false
	var door := Plan.key_in(bin)
	var next := keys_held.count(true)
	if door < 0 or next >= Plan.ORDER.size() or door != Plan.ORDER[next] or keys_held[door]:
		return false
	keys_held[door] = true
	save_game()
	return true


func set_door(door_id: int, open: bool) -> bool:
	if door_id < 0 or door_id >= opened.size() or not keys_held[door_id] or opened[door_id] == open:
		return false
	opened[door_id] = open
	save_game()
	return true


func stored(id: Vector2i) -> int:
	return _stored.get(id, -1)


func _loose(id: Vector2i) -> bool:
	return (id.y >= 0 and id.y < units(id.x) and not (masks[id.x] & (1 << id.y))
			and stored(id) < 0 and not sack_heads.has(id))


func _store(bin: int, id: Vector2i) -> void:
	bins[bin].append(id)
	_stored[id] = bin
	poses.erase(id)


func _remove_stored(bin: int, id: Vector2i) -> void:
	bins[bin].erase(id)
	_stored.erase(id)


func sell_robot(index: int) -> int:
	if index < 0 or index >= robots or voyage.away():
		return 0
	var bin := ROBOT_BIN + index
	var count := mini(voyage.space(), bins[bin].size())
	if count <= 0:
		return 0
	var gain := 0
	for id: Vector2i in bins[bin].slice(0, count):
		gain += value(id)
		_remove_stored(bin, id)
		masks[id.x] |= 1 << id.y
		left[id.x] -= 1
	gold += gain
	_sorting_gold += count * bonus()
	voyage.accept(count)
	_refresh()
	save_game()
	return gain


func vacuum(index: int, id: Vector2i) -> bool:
	if index < 0 or index >= robots or bins[ROBOT_BIN + index].size() >= robot_capacity() or not _loose(id):
		return false
	_store(ROBOT_BIN + index, id)
	save_game()
	return true


func wrap(ids: Array[Vector2i], pose: Vector3) -> bool:
	if bags_left <= 0 or ids.size() < 2 or ids.size() > SACK_CAPACITY or not _valid_pose(pose):
		return false
	var seen := {}
	for id in ids:
		if seen.has(id) or not _loose(id):
			return false
		seen[id] = true
	var bin := SACK_BIN
	while bin < BIN_COUNT and not bins[bin].is_empty():
		bin += 1
	if bin == BIN_COUNT:
		return false
	var head := ids[0]
	sack_heads[head] = bin
	if not poses.has(head):
		poses[head] = pose
	for i in range(1, ids.size()):
		_store(bin, ids[i])
	return use_bag()


func unwrap(id: Vector2i, positions: Array[Vector3]) -> bool:
	if not sack_heads.has(id) or stored(id) >= 0 or cargo.has(id):
		return false
	var bin := sack_heads[id]
	if positions.size() != bins[bin].size():
		return false
	for pose in positions:
		if not _valid_pose(pose):
			return false
	for i in range(positions.size()):
		var follower: Vector2i = bins[bin][i]
		_stored.erase(follower)
		poses[follower] = positions[i]
	bins[bin].clear()
	sack_heads.erase(id)
	save_game()
	return true


func _bin_limit(bin: int, owned: int, capacity_per_bot: int) -> int:
	if bin < ROBOT_BIN:
		return Plan.CAPACITY
	if bin < SACK_BIN:
		return capacity_per_bot if bin - ROBOT_BIN < owned else 0
	return SACK_CAPACITY - 1


func deposit(bin: int, id: Vector2i) -> bool:
	if id.x == FRUIT:
		return false
	if bin < 0 or bin >= SACK_BIN or bins[bin].size() >= _bin_limit(bin, robots, robot_capacity()) or not cargo.has(id):
		return false
	if bin >= ROBOT_BIN and sack_heads.has(id):
		return false
	cargo.erase(id)
	_store(bin, id)
	masks[id.x] &= ~(1 << id.y)
	left[id.x] += 1
	_release_slot(id)
	_refresh()
	save_game()
	return true


func _valid_pose(pose: Vector3) -> bool:
	if not pose.is_finite():
		return false
	var p := Vector2(pose.x, pose.y)
	if Levels.cellar(p):
		return Levels.cellar_clear(p)
	if Levels.below(p):
		return CryptPlan.clear(p)
	match Levels.layer(p):
		1: return p.x >= 52 and p.x <= 71.5 and p.y >= -7.5 and p.y <= 26
		2: return p.x >= 147.0 and p.x <= 168 and p.y >= -7.5 and p.y <= 30.5
		_:
			return (absf(p.x) <= 34.0 and p.y >= -47.0 and p.y <= 34.0) or (
				p.x > 34.0 and p.x <= 36.9 and p.y >= 3.5 and p.y <= 12.5)


func spill(bin: int, id: Vector2i, pose: Vector3) -> bool:
	if bin < 0 or bin >= SACK_BIN or stored(id) != bin or not _valid_pose(pose):
		return false
	_remove_stored(bin, id)
	poses[id] = pose
	save_game()
	return true


# Release one held item at a recoverable floor point before starting its
# flight. Reloading mid-throw leaves one copy there and an empty hand.
func throw_hand(id: Vector2i, pose: Vector3) -> bool:
	if id.x < 0 or hand != id or equipped != HAND or not _valid_pose(pose):
		return false
	cargo.erase(id)
	_release_slot(id)
	if id.x != FRUIT:
		masks[id.x] &= ~(1 << id.y)
		left[id.x] += 1
	poses[id] = pose
	_refresh()
	save_game()
	return true


func stow_hand() -> bool:
	if hand.x < 0 or equipped != HAND:
		return false
	# A tool may have gathered other pieces while this one was held.
	cargo.erase(hand)
	cargo.append(hand)
	hand = EMPTY_HAND
	save_game()
	return true


func retrieve_last() -> bool:
	if hand.x >= 0 or equipped != HAND or cargo.is_empty():
		return false
	hand = cargo.back()
	save_game()
	return true


func _receive(id: Vector2i, by_hand: bool) -> void:
	cargo.append(id)
	if by_hand or levels[1] == 0:
		hand = id


func clean(index: int, slot: int = -1, by_hand := false) -> int:
	if by_hand and hand.x >= 0:
		return 0
	if index == FRUIT:
		var lemon := Vector2i(index,slot)
		if cargo.size() >= capacity() or not poses.erase(lemon):
			return 0
		_receive(lemon,by_hand)
		trash += 1
		save_game()
		return 1
	if index < 0 or index >= left.size():
		return 0
	# Resolve exactly one independently targeted piece, including broom strokes.
	if left[index] <= 0 or trash + scrap >= capacity():
		return 0
	var count := units(index)
	if slot == -1:
		slot = 0
		while slot < count and ((masks[index] & (1 << slot)) != 0 or stored(Vector2i(index, slot)) >= SACK_BIN):
			slot += 1
	if slot < 0 or slot >= count or (masks[index] & (1 << slot)) != 0:
		return 0
	var id := Vector2i(index, slot)
	var bin := stored(id)
	if bin >= SACK_BIN:
		return 0
	if bin >= 0:
		_remove_stored(bin, id)
	_receive(id,by_hand)
	masks[index] |= 1 << slot
	poses.erase(id)
	left[index] -= 1
	if _is_scrap(index):
		scrap += 1
	else:
		trash += 1
	_refresh()
	save_game()
	return 1


# Harvest IDs stay with the fruit after a throw. Branches regrow independently.
func pick_lemon(index: int, by_hand := false) -> bool:
	if not tree_free(Pyre.LEMON) or (by_hand and hand.x >= 0):
		return false
	if index < 0 or index >= fruit_time.size() or fruit_time[index] > 0.0 or cargo.size() >= capacity():
		return false
	_receive(Vector2i(FRUIT, harvested),by_hand)
	harvested += 1
	trash += 1
	fruit_time[index] = GROW_TIME
	save_game()
	return true


func tick_fruit(delta: float) -> void:
	if not tree_free(Pyre.LEMON) or delta <= 0.0 or not is_finite(delta):
		return
	var growing := false
	var ripened := false
	for i in fruit_time.size():
		if fruit_time[i] > 0.0:
			growing = true
			fruit_time[i] -= delta
			if fruit_time[i] <= 0.000001:
				fruit_time[i] = 0.0
				ripened = true
	if not growing:
		return
	_fruit_elapsed += delta
	if _fruit_elapsed >= 10.0 or ripened:
		_fruit_elapsed = 0.0
		save_game()


func _sale_slots(limit: int) -> int:
	return cargo.size() if limit == -1 else clampi(limit, 0, cargo.size())


func price(limit: int = -1) -> int:
	var amount := 0
	for i in range(_sale_slots(limit)):
		amount += value(cargo[i])
	return amount


func sell(limit: int = -1) -> int:
	var slots := _sale_slots(limit)
	if voyage.away() or slots == 0:
		return 0
	var gain := price(slots)
	var pieces := slots
	for i in range(slots):
		var head := cargo[i]
		_release_slot(head)
		if head.x == FRUIT:
			pieces -= 1
			continue
		if not sack_heads.has(head):
			continue
		var bin := sack_heads[head]
		pieces += bins[bin].size()
		for id: Vector2i in bins[bin]:
			_stored.erase(id)
			masks[id.x] |= 1 << id.y
			left[id.x] -= 1
		bins[bin].clear()
		sack_heads.erase(head)
	cargo = cargo.slice(slots)
	gold += gain
	_sorting_gold += pieces * bonus()
	_refresh()
	save_game()
	return gain


# A pile identifies the find's location. Clearing it only adds a journal hint.
func find_at(pile: int) -> int:
	return int(_find_by_pile.get(pile, -1))


func exposed(index: int) -> bool:
	return index >= 0 and index < finds.size() and left[int(finds[index]["pile"])] == 0


func claim_find(index: int) -> bool:
	if index < 0 or index >= finds.size() or _claimed[index]:
		return false
	_claimed[index] = true
	save_game()
	return true


func discovered(index: int) -> bool:
	return index >= 0 and index < finds.size() and _claimed[index]


func found_count() -> int:
	return _claimed.count(true)


func finds_value() -> int:
	var value: int = 0
	for i in range(finds.size()):
		if discovered(i) and not sold[i]:
			value += int(finds[i]["gold"])
	return value


func sale_total() -> int:
	var value: int = 0
	for i in range(finds.size()):
		if sold[i]:
			value += int(finds[i]["gold"])
	return value


func sell_find(index: int) -> int:
	if voyage.away() or not discovered(index) or sold[index]:
		return 0
	var gain: int = int(finds[index]["gold"])
	sold[index] = true
	gold += gain
	save_game()
	return gain


func sell_finds() -> int:
	if voyage.away():
		return 0
	var gain: int = 0
	for i in range(finds.size()):
		if discovered(i) and not sold[i]:
			gain += int(finds[i]["gold"])
			sold[i] = true
	if gain > 0:
		gold += gain
		save_game()
	return gain


func _piece_rows(pieces: Array) -> Array:
	var rows: Array = []
	for id: Vector2i in pieces:
		rows.append([id.x, id.y])
	return rows


func save_game() -> bool:
	rites.sync(self)
	# IDs preserve journal entries and receipts when the catalogue is reordered.
	var claimed_ids: Array[String] = []
	var sold_ids: Array[String] = []
	for i in range(finds.size()):
		if _claimed[i]:
			claimed_ids.append(str(finds[i]["id"]))
		if sold[i]:
			sold_ids.append(str(finds[i]["id"]))
	var moved: Array = []
	var fallen: Array = []
	for key: Vector2i in poses:
		var pose: Vector3 = poses[key]
		if pose.is_finite():
			if key.x == FRUIT:
				fallen.append([key.y, pose.x, pose.y, pose.z])
			else:
				moved.append([key.x, key.y, pose.x, pose.y, pose.z])
	var containers: Array = []
	for bin: Array in bins:
		containers.append(_piece_rows(bin))
	var sacks: Array = []
	for head in sack_heads:
		sacks.append([head.x, head.y, sack_heads[head]])
	var posts: Array = []
	for post in robot_posts:
		posts.append([post.x, post.y] if post.is_finite() else null)
	var state: Dictionary = {
		"version": VERSION, "gold": gold, "trash": trash, "scrap": scrap, "station": station,
		"sorting_gold": _sorting_gold,
		"voyage": voyage.snapshot(), "hours": hours.snapshot(),
		"rites": rites.snapshot(),
		"pyre": pyre.snapshot(_piece_rows(pyre.burned)),
		"lazarus": lazarus.snapshot(),
		"legacy_unlocks": _legacy_unlocks,
		"archive": archive.snapshot(),
		"restore": restore.snapshot(),
		"fruit_time": fruit_time, "harvested": harvested, "fallen": fallen,
		"robots": robots, "robot_levels": robot_levels, "robot_posts": posts,
		"rolls_bought": rolls_bought, "bags_left": bags_left, "sack_heads": sacks,
		"poses": moved, "bell": bell,
		"white_candles": white_candles, "relit": _piece_rows(relit),
		"lantern": lantern, "lantern_lit": lantern_lit, "equipped": equipped,
		"tool_order": tool_order, "wheel_skipped": _wheel_skipped,
		"claimed_find_ids": claimed_ids,
		"levels": levels, "left": left, "masks": masks, "most_picked": _most_picked,
		"sold_find_ids": sold_ids, "keys_held": keys_held, "opened": opened,
		"entrances": entrances,
		"bins": containers, "cargo": _piece_rows(cargo), "held_slot": cargo.find(hand)+1
	}
	# Keep the previous save intact if opening or writing the new file fails.
	var pending: String = _path + ".tmp"
	save_ok = false
	if not _path.begins_with("user://"):
		return false
	var file: FileAccess = FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(state))
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(pending))
		return false
	var result: Error = DirAccess.rename_absolute(
		ProjectSettings.globalize_path(pending), ProjectSettings.globalize_path(_path)
	)
	save_ok = result == OK
	if save_ok:
		_fruit_elapsed = 0.0
	return save_ok


func _number(value: Variant) -> bool:
	return value is int or value is float


# JSON numbers may arrive as floats. Reject fractions before converting.
func _within(value: Variant, limit: int) -> bool:
	if not _number(value):
		return false
	var number: float = float(value)
	return number >= 0.0 and number <= limit and number == floorf(number)


func load_game() -> bool:
	if not _path.begins_with("user://") or not FileAccess.file_exists(_path):
		return false
	var file := FileAccess.open(_path, FileAccess.READ)
	if file == null:
		return false
	var size := file.get_length()
	if size < 2 or size > MAX_SAVE_BYTES:
		file.close()
		return false
	var data: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not data is Dictionary or not _restore(data):
		return false
	# Preserve the previous playable ledger before adding purchases or rooms.
	if _path == DEFAULT_SAVE and (not data.has("rites") or not data.rites.has("nile") or data.left.size() < left.size()):
		var suffix := ".pre-courtyard" if not data.has("rites") else ".pre-cistern" if not data.rites.has("nile") else ".pre-cellar"
		var backup := _path + suffix
		if not FileAccess.file_exists(backup):
			var err := DirAccess.copy_absolute(ProjectSettings.globalize_path(_path),ProjectSettings.globalize_path(backup))
			if err != OK:
				push_warning("Could not back up the previous save: " + error_string(err))
	return true


func _spent(ranks: Array[int], owns_bell: bool, owns_lantern: bool, bots: int,
		refits: Array[int], rolls: int) -> int:
	var total: int = BELL_PRICE if owns_bell else 0
	if owns_lantern:
		total += LANTERN_PRICE
	total += rolls * ROLL_PRICE
	for i in range(bots):
		total += ROBOT_COSTS[i]
	for i in range(refits.size()):
		for rank in range(refits[i]):
			total += ROBOT_UPGRADE_COSTS[i][rank]
	for i in range(ranks.size()):
		for rank in range(ranks[i]):
			total += int(tools[i]["cost"][rank])
	return total


func total_earned() -> int:
	return gold + (white_candles+lit_candles()) * WHITE_CANDLE_PRICE + hours.bought * Hours.PRICE + voyage.spent() + restore.spent() + rites.spent() + _spent(levels, bell, lantern, robots, robot_levels, rolls_bought)


func _read_find_ids(ids: Variant, flags: Array[bool]) -> bool:
	if not ids is Array or ids.size() > finds.size():
		return false
	flags.resize(finds.size())
	flags.fill(false)
	for key: Variant in ids:
		if typeof(key) != TYPE_STRING or not _find_by_id.has(key):
			return false
		var index: int = int(_find_by_id[key])
		if flags[index]:
			return false
		flags[index] = true
	return true


# Keep the normal spawn for an unset or unusable post. A sold key still
# grants access to the burial galleries through its journal entry.
func _restore_robot_posts(rows: Variant) -> void:
	robot_posts.fill(Vector2.INF)
	if not rows is Array or rows.size() != MAX_ROBOTS:
		return
	for i in robots:
		var row: Variant = rows[i]
		if not row is Array or row.size() != 2 or not _number(row[0]) or not _number(row[1]):
			continue
		var post := CryptPlan.saved_point(Vector2(row[0], row[1]))
		if not _valid_pose(Vector3(post.x, post.y, 0.0)):
			continue
		if Levels.below(post) and not discovered(_find_by_id.get("key", -1)):
			continue
		robot_posts[i] = post


# A bad position falls back to the authored spawn. Collection masks always win.
func _read_poses(rows: Variant, bits: Array[int], storage: Dictionary) -> Dictionary[Vector2i, Vector3]:
	var moved: Dictionary[Vector2i, Vector3] = {}
	if not rows is Array:
		return moved
	for row: Variant in rows:
		if not row is Array or row.size() != 5 or not _within(row[0], bits.size() - 1):
			continue
		var pile := int(row[0])
		if not _within(row[1], units(pile) - 1) or bits[pile] & (1 << int(row[1])):
			continue
		if not _number(row[2]) or not _number(row[3]) or not _number(row[4]):
			continue
		var point := CryptPlan.saved_point(Vector2(row[2],row[3]))
		var pose := Vector3(point.x,point.y,row[4])
		var id := Vector2i(pile, int(row[1]))
		if _valid_pose(pose) and not storage.has(id) and not moved.has(id):
			moved[id] = pose
	return moved


func _read_candles(rows: Variant, bits: Array[int], storage: Dictionary, moved: Dictionary,
		result: Array[Vector2i]) -> bool:
	if not rows is Array or rows.size() > WHITE_CANDLE_LIMIT:
		return false
	for row: Variant in rows:
		if not row is Array or row.size() != 2 or not _within(row[0], bits.size() - 1):
			return false
		if not _within(row[1], units(int(row[0])) - 1):
			return false
		var id := Vector2i(int(row[0]), int(row[1]))
		if result.has(id) or not _candle_removed(id, bits, storage, moved):
			return false
		result.append(id)
	return true


# Each ID may occur once across cargo and all bins. The collected mask
# distinguishes unpaid cargo from pieces that still count toward cleanup.
func _read_pieces(rows: Variant, limit: int, collected: bool, bits: Array[int],
		seen: Dictionary, result: Array[Vector2i], fruit_limit: int = 0) -> bool:
	if not rows is Array or rows.size() > limit:
		return false
	for row: Variant in rows:
		if not row is Array or row.size() != 2:
			return false
		if collected and _number(row[0]) and row[0] == FRUIT:
			if not _within(row[1], fruit_limit - 1):
				return false
			var lemon := Vector2i(FRUIT, int(row[1]))
			if seen.has(lemon):
				return false
			seen[lemon] = true
			result.append(lemon)
			continue
		if not _within(row[0], bits.size() - 1):
			return false
		var pile := int(row[0])
		if not _within(row[1], units(pile) - 1):
			return false
		var id := Vector2i(pile, int(row[1]))
		if seen.has(id) or ((bits[pile] & (1 << id.y)) != 0) != collected:
			return false
		seen[id] = true
		result.append(id)
	return true


func _read_doors(state: Dictionary, keys: Array[bool], doors: Array[bool]) -> bool:
	var held: Variant = state.get("keys_held")
	var open: Variant = state.get("opened")
	if not held is Array or not open is Array or held.size() != Plan.ORDER.size() or open.size() != held.size():
		return false
	var missing := false
	for door: int in Plan.ORDER:
		if not held[door] is bool or not open[door] is bool:
			return false
		if not held[door]:
			missing = true
		if missing and (held[door] or open[door]):
			return false
	keys.assign(held)
	doors.assign(open)
	return true


func _restore(state: Dictionary) -> bool:
	if not _within(state.get("version"), VERSION) or int(state["version"]) != VERSION:
		return false
	var purchases: Variant = state.get("levels")
	if not purchases is Array or purchases.size() != tools.size():
		return false
	var new_levels: Array[int] = []
	for i in range(tools.size()):
		if not _within(purchases[i], tools[i]["cost"].size()):
			return false
		new_levels.append(int(purchases[i]))
	if new_levels[0] > 0 and new_levels[1] < 2:
		return false
	if new_levels[2] > 0 and new_levels[0] < 1:
		return false
	if new_levels[3] > 0 and new_levels[0] < 2:
		return false
	if not _within(state.get("station"), Levels.GROUND_ROOMS - 1):
		return false
	var new_station := int(state["station"])
	# Version 8 used the nave as its starting post. Leave player orders intact.
	if not state.has("rites") and new_station == 0:
		new_station = COURTYARD
	if new_station != COURTYARD and new_levels[3] < 2:
		return false

	var new_keys: Array[bool] = []
	var new_opened: Array[bool] = []
	if not _read_doors(state, new_keys, new_opened):
		return false
	var entry_flags: Variant = state.get("entrances", [false, false])
	if not entry_flags is Array or entry_flags.size() != 2 or not entry_flags[0] is bool or not entry_flags[1] is bool:
		return false
	var station_door := Plan.door_for_room(new_station)
	if station_door >= 0 and not new_keys[station_door]:
		return false

	var piles: Variant = state.get("left")
	var bits: Variant = state.get("masks")
	if not piles is Array or not bits is Array or bits.size() != piles.size():
		return false
	# The basement and cave append twelve piles. Keep the original row bounds
	# while checking cargo, storage, poses and all existing piece receipts.
	var expanding: bool = piles.size() == PRE_CELLAR_PILES and _supply.size() == PRE_CELLAR_PILES + 2 * PILES
	if not expanding and piles.size() != _supply.size():
		return false
	var new_left: Array[int] = []
	var new_masks: Array[int] = []
	var collected := 0
	var sold_base := 0
	var available := {}
	var materials: Array[int] = [0, 0, 0, 0]
	for i in range(piles.size()):
		var stock := units(i)
		if not _within(piles[i], stock) or not _within(bits[i], (1 << stock) - 1):
			return false
		var n := int(piles[i])
		var mask := int(bits[i])
		var count := 0
		for slot in range(stock):
			if mask & (1 << slot):
				var type_name := Catalog.kind(Vector2i(i, slot))
				sold_base += Catalog.PRICES[type_name]
				var material: int = Catalog.RECLAIM.get(type_name, -1)
				if material >= 0:
					materials[material] += 1
					available[type_name] = available.get(type_name, 0) + 1
				count += 1
		if count != stock - n:
			return false
		new_masks.append(mask)
		new_left.append(n)
		collected += count

	var limit := int(tools[1]["values"][new_levels[1]])
	if not _within(state.get("harvested"), 2147483647):
		return false
	var picks := int(state["harvested"])
	var timers: Variant = state.get("fruit_time")
	if not timers is Array or timers.size() != FRUIT_COUNT:
		return false
	var new_timers: Array[float] = []
	for timer: Variant in timers:
		if not _number(timer) or not is_finite(float(timer)) or timer < 0 or timer > GROW_TIME:
			return false
		new_timers.append(float(timer))
	if FRUIT_COUNT - new_timers.count(0.0) > picks:
		return false
	var seen := {}
	var new_cargo: Array[Vector2i] = []
	if not _read_pieces(state.get("cargo"), limit, true, new_masks, seen, new_cargo, picks):
		return false
	# Legacy saves stored a held piece implicitly before the first bag.
	var held_slot: Variant = state.get("held_slot",new_cargo.size() if new_levels[1] == 0 else 0)
	if not _within(held_slot,new_cargo.size()):
		return false
	var held_scrap := 0
	# Thrown fruit may be collected out of harvest order. Each harvest
	# is carried, resting on a floor, sold or offered at a shrine.
	var fallen: Variant = state.get("fallen", [])
	if not fallen is Array:
		return false
	var drops: Dictionary[Vector2i, Vector3] = {}
	for row in fallen:
		if not row is Array or row.size() != 4 or not _within(row[0], picks - 1):
			return false
		var fruit := Vector2i(FRUIT, int(row[0]))
		if seen.has(fruit) or drops.has(fruit) or not _number(row[1]) or not _number(row[2]) or not _number(row[3]):
			return false
		var point := CryptPlan.saved_point(Vector2(row[1],row[2]))
		var place := Vector3(point.x,point.y,row[3])
		if not _valid_pose(place):
			return false
		drops[fruit] = place
	var sold_fruit := picks - drops.size()
	var held_debris := 0
	for i in range(new_cargo.size() - 1, -1, -1):
		var id := new_cargo[i]
		if id.x == FRUIT:
			sold_fruit -= 1
			continue
		held_debris += 1
		sold_base -= Catalog.value(id)
		var material: int = Catalog.RECLAIM.get(Catalog.kind(id), -1)
		if material >= 0:
			materials[material] -= 1
			available[Catalog.kind(id)] -= 1
		if _is_scrap(id.x):
			held_scrap += 1
	var held_trash := new_cargo.size() - held_scrap
	if not _within(state.get("trash"), held_trash) or int(state["trash"]) != held_trash:
		return false
	if not _within(state.get("scrap"), held_scrap) or int(state["scrap"]) != held_scrap:
		return false
	var containers: Variant = state.get("bins")
	if not _within(state.get("robots"), MAX_ROBOTS) or not _within(state.get("rolls_bought"), 100000):
		return false
	var new_robots := int(state["robots"])
	var refits: Variant = state.get("robot_levels")
	if not refits is Array or refits.size() != ROBOT_UPGRADE_COSTS.size():
		return false
	var new_refits: Array[int] = []
	for i in range(refits.size()):
		var limit_rank: int = ROBOT_UPGRADE_COSTS[i].size() if new_robots > 0 else 0
		if not _within(refits[i], limit_rank):
			return false
		new_refits.append(int(refits[i]))
	var bin_capacity: int = ROBOT_CAPACITIES[new_refits[0]]
	var new_rolls := int(state["rolls_bought"])
	if (new_rolls > 0 and new_levels[1] == 0) or not _within(state.get("bags_left"), new_rolls * ROLL_SIZE):
		return false
	var new_bags := int(state["bags_left"])
	var used_bags := new_rolls * ROLL_SIZE - new_bags
	if not containers is Array or containers.size() != BIN_COUNT:
		return false
	var new_bins: Array[Array] = []
	var new_stored: Dictionary[Vector2i, int] = {}
	for bin in range(BIN_COUNT):
		var contents: Array[Vector2i] = []
		if not _read_pieces(containers[bin], _bin_limit(bin, new_robots, bin_capacity), false, new_masks, seen, contents):
			return false
		new_bins.append(contents)
		for id in contents:
			new_stored[id] = bin

	var sacks: Variant = state.get("sack_heads")
	if not sacks is Array or sacks.size() > mini(MAX_SACKS, used_bags):
		return false
	var new_heads: Dictionary[Vector2i, int] = {}
	var assigned := {}
	var packed_count := 0
	for row: Variant in sacks:
		if not row is Array or row.size() != 3 or not _within(row[0], new_masks.size() - 1):
			return false
		if not _within(row[1], units(int(row[0])) - 1) or not _within(row[2], BIN_COUNT - 1):
			return false
		var head := Vector2i(int(row[0]), int(row[1]))
		var bin := int(row[2])
		if bin < SACK_BIN or assigned.has(bin) or new_bins[bin].is_empty() or new_heads.has(head):
			return false
		if new_stored.get(head, -1) >= ROBOT_BIN:
			return false
		if new_masks[head.x] & (1 << head.y):
			if not new_cargo.has(head):
				return false
			packed_count += new_bins[bin].size()
		new_heads[head] = bin
		assigned[bin] = true
	for bin in range(SACK_BIN, BIN_COUNT):
		if not new_bins[bin].is_empty() and not assigned.has(bin):
			return false

	# Burned pieces retain their cleanup bits. Exclude each one from both
	# the Warden's receipts and the material pool before checking the balance.
	var journal: Variant = state.get("archive", {"collected": [], "read": []})
	var new_rites := Consecration.new()
	var fire: Variant = state.get("pyre", {"stage":0, "burned":[]})
	if not new_rites.pyre.read(fire, journal):
		return false
	if new_rites.pyre.lit and not state.has("rites"):
		return false
	if not _read_pieces(fire.burned, collected, true, new_masks, seen, new_rites.pyre.burned):
		return false
	for id in new_rites.pyre.burned:
		var type_name := Catalog.kind(id)
		if type_name not in Pyre.CURSED:
			return false
		sold_base -= Catalog.value(id)
		var material: int = Catalog.RECLAIM.get(type_name, -1)
		if material >= 0:
			materials[material] -= 1
			available[type_name] -= 1
	var workshop := Restoration.new(new_rites.pyre)
	if not workshop.read(state.get("restore"), materials):
		return false
	var sold_count := collected - held_debris - new_rites.pyre.burned.size()
	# Bottles and panes yield equal glass but have different sale prices.
	var receipts: Variant = state.restore.get("receipts")
	if not receipts is Dictionary:
		return false
	var totals := [0, 0, 0, 0]
	for type in receipts:
		if not available.has(type) or not _within(receipts[type], available[type]):
			return false
		var quantity := int(receipts[type])
		workshop.receipts[type] = quantity
		totals[Catalog.RECLAIM[type]] += quantity
		sold_count -= quantity
		sold_base -= quantity * Catalog.PRICES[type]
	if totals != workshop.reclaimed:
		return false

	# Depositing a carried item can lower the meter after an unlock. Washing
	# and repairs are permanent, so only the cargo portion can fluctuate.
	var extra := mini(limit, mini(MAX_SACKS, used_bags)) * (SACK_CAPACITY - 1)
	var permanent := workshop.points()
	var old_total := total_work()
	for pile in range(PRE_CELLAR_PILES, _supply.size()):
		old_total -= units(pile)
	var prior_pieces := old_total - Restoration.TOTAL if expanding else total_pieces()
	var most_possible := permanent + mini(prior_pieces, collected - held_debris + limit + extra)
	if not _within(state.get("most_picked"), most_possible) or int(state["most_picked"]) < permanent + collected + packed_count:
		return false
	var peak := int(state["most_picked"])
	# Retain thresholds already earned under the old denominator. The new
	# floors contribute real work, never synthetic points toward a purchase.
	var earned := int(peak * 4 >= old_total) + int(peak * 2 >= old_total)
	if not _within(state.get("legacy_unlocks", 0), earned):
		return false
	var new_unlocks := earned if expanding else int(state.get("legacy_unlocks", 0))
	if new_robots > 0 and new_unlocks < 1 and peak * 4 < total_work():
		return false
	for field in ["bell", "lantern", "lantern_lit"]:
		if typeof(state.get(field)) != TYPE_BOOL:
			return false
	var new_bell: bool = state["bell"]
	var new_lantern: bool = state["lantern"]
	var new_lantern_lit: bool = state["lantern_lit"]
	if new_bell and new_unlocks < 2 and peak * 2 < total_work():
		return false
	if new_lantern_lit and not new_lantern:
		return false
	if not _within(state.get("equipped"), WASH):
		return false
	var new_equipped := int(state["equipped"])
	if not _available(new_equipped, new_levels[0] > 0, new_bell, new_bags, workshop.kit):
		return false

	var new_claimed: Array[bool] = []
	var new_sold: Array[bool] = []
	if not _read_find_ids(state.get("claimed_find_ids"), new_claimed):
		return false
	if not _read_find_ids(state.get("sold_find_ids"), new_sold):
		return false
	var find_gold := 0
	for i in range(finds.size()):
		if new_sold[i]:
			if not new_claimed[i]:
				return false
			find_gold += int(finds[i]["gold"])

	var transit := Voyage.new()
	if not transit.restore(state.get("voyage")):
		return false
	if transit.ordering != (workshop.pending.max() > 0):
		return false
	var dial := Hours.new()
	if not dial.read(state.get("hours"), new_lantern, new_lantern_lit):
		return false
	if state.has("rites") and not new_rites.read(state.rites, new_lantern, new_lantern_lit):
		return false
	if not new_rites.pyre.read_trees(fire, journal, new_rites.harvested, picks, new_rites.sanshi.cleared.has(true)):
		return false
	var new_poses := _read_poses(state.get("poses"), new_masks, new_stored)
	var new_relit: Array[Vector2i] = []
	if not _read_candles(state.get("relit", []), new_masks, new_stored, new_poses, new_relit):
		return false
	# The Council Room letter adds four Ossuary sockets to the original 41.
	# Earlier saves have only the original stock and no Ossuary receipts.
	var new_lazarus := Lazarus.new()
	var informed_of_rite: bool = journal.read.has(Lazarus.PAGE)
	if state.has("lazarus") and not new_lazarus.read(state.lazarus, informed_of_rite, new_rites.pyre.active, workshop.kit):
		return false
	var wick_count := WHITE_CANDLE_LIMIT + (new_lazarus.tapers.size() if informed_of_rite else 0)
	var placed := new_relit.size() + new_lazarus.lit()
	if not _within(state.get("white_candles", 0), wick_count - placed):
		return false
	var new_candles := int(state.get("white_candles", 0))
	sold_fruit -= new_rites.sanshi.lemons
	if sold_fruit < 0:
		return false
	var spent := dial.bought * Hours.PRICE + transit.spent() + workshop.spent() + new_rites.spent() + _spent(new_levels, new_bell, new_lantern, new_robots, new_refits, new_rolls)
	spent += (new_candles + placed) * WHITE_CANDLE_PRICE
	# Sorting bonuses were earned at the rank held on each sale.
	var max_bonus := sold_count * int(tools[2]["values"][new_levels[2]])
	if not _within(state.get("sorting_gold"), max_bonus):
		return false
	var balance := sold_base + int(state["sorting_gold"]) + find_gold + sold_fruit * LEMON_PRICE - spent
	if not _within(state.get("gold"), balance) or int(state["gold"]) != balance:
		return false
	# Previous preview saves used the dossier to authorize anointing.
	# Keep an already prepared pair and grant its corresponding recipe.
	if journal is Dictionary and journal.get("collected") is Array and new_rites.nile.anointed:
		if not state.rites.nile.has("recipes") and not journal.collected.has("nile_oil"):
			journal = journal.duplicate(true)
			journal.collected.append("nile_oil")
			if not journal.read.has("nile_oil"):
				journal.read.append("nile_oil")
	if not new_rites.nile.valid_history(journal) or not new_rites.sanshi.valid_history(journal):
		return false
	# Earlier saves may have the recipe or rite without a prayer-book entry.
	# Preserve learned order and append only prayers whose papers were found.
	for prayer: String in Consecration.PRAYERS:
		var page: String = Consecration.PRAYERS[prayer].get("document", "")
		if page.is_empty():
			continue
		var learned: bool = journal.read.has(page)
		if new_rites.known.has(prayer):
			if not learned:
				return false
		elif learned:
			new_rites.known.append(prayer)
	if not archive.restore(journal):
		return false

	# Commit only after validating the entire snapshot.
	if expanding:
		for pile in range(PRE_CELLAR_PILES, _supply.size()):
			new_left.append(units(pile))
			new_masks.append(0)
	hours = dial
	voyage = transit
	restore = workshop
	harvested = picks
	fruit_time = new_timers
	_fruit_elapsed = 0.0
	keys_held = new_keys
	opened = new_opened
	entrances.assign(entry_flags)
	bins = new_bins
	robots = new_robots
	robot_levels = new_refits
	rolls_bought = new_rolls
	bags_left = new_bags
	sack_heads = new_heads
	_stored = new_stored
	cargo = new_cargo
	hand = cargo[int(held_slot)-1] if held_slot else EMPTY_HAND
	_most_picked = peak
	_legacy_unlocks = new_unlocks
	_sorting_gold = int(state["sorting_gold"])
	levels = new_levels
	station = new_station
	bell = new_bell
	lantern = new_lantern
	lantern_lit = new_lantern_lit
	white_candles = new_candles
	relit = new_relit
	lazarus = new_lazarus
	equipped = new_equipped
	_read_tool_order(state.get("tool_order"))
	var skipped: Variant = state.get("wheel_skipped", 0)
	_wheel_skipped = int(skipped) if _within(skipped, (1 << DEFAULT_TOOL_ORDER.size()) - 1) else 0
	_claimed = new_claimed
	_restore_robot_posts(state.get("robot_posts"))
	sold = new_sold
	left = new_left
	masks = new_masks
	poses = new_poses
	poses.merge(drops)
	gold = int(state["gold"])
	trash = held_trash
	scrap = held_scrap
	rites = new_rites
	rites.sync(self)
	_refresh()
	save_ok = true
	return true
