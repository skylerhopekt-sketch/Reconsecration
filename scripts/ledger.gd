extends RefCounted
## The entire cleanup economy. Room indexes are zero-based, with six piles each.
## Every area tracks cleanup independently. The vigil ends on the final sale.

const CONFIG_PATH := "res://assets/vigil.json"
const FINDS_PATH := "res://assets/finds.json"
const Plan := preload("res://scripts/storage_plan.gd")
const Catalog := preload("res://scripts/salvage.gd")
const Voyage := preload("res://scripts/voyage.gd")
const Archive := preload("res://scripts/archive.gd")
const DEFAULT_SAVE := "user://reconsecration-v5.json"
const PILES := 6
const VERSION := 5
const BELL_PRICE := 240
const LANTERN_PRICE := 15
const HAND := 0
const BROOM := 1
const SURVEY_BELL := 2
const ROLL := 3
const ROLL_SIZE := 12
const ROLL_PRICE := 12
const ROBOT_COSTS := [420, 680]
const MAX_ROBOTS := 2
const ROBOT_BIN := Plan.BINS
const ROBOT_CAPACITY := 6
const SACK_BIN := ROBOT_BIN + MAX_ROBOTS
const SACK_CAPACITY := 6
const MAX_SACKS := 96
const BIN_COUNT := SACK_BIN + MAX_SACKS
# Allow a position and yaw for the entire stock, including JSON overhead.
const MAX_SAVE_BYTES := 192 * 1024

var rooms: Array = []
var tools: Array = []
var finds: Array[Dictionary] = []
var sold: Array[bool] = []
var ending: String = ""
var gold: int = 0
var voyage := Voyage.new()
var archive := Archive.new()
var keys_held: Array[bool] = []
var opened: Array[bool] = []
var bins: Array[Array] = []
var robots := 0
var rolls_bought := 0
var bags_left := 0
var sack_heads: Dictionary[Vector2i, int] = {}
var cargo: Array[Vector2i] = []
var hand: Vector2i:
	get:
		return cargo[0] if levels[1] == 0 and not cargo.is_empty() else Vector2i(-1, -1)
var trash: int = 0
var scrap: int = 0
var levels: Array[int] = [0, 0, 0, 0]
var station: int = 0
var bell: bool = false
var lantern: bool = false
var lantern_lit: bool = false
var equipped: int = HAND
var left: Array[int] = []
var masks: Array[int] = []
# Original pile and slot stay fixed even when a piece crosses into another room.
var poses: Dictionary[Vector2i, Vector3] = {}
var completed: bool = false
var save_ok: bool = true
var _path: String
var _stored: Dictionary[Vector2i, int] = {}
var _most_picked := 0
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
	ending = str(config["ending"])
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
	archive.reset()
	trash = 0
	scrap = 0
	_most_picked = 0
	_sorting_gold = 0
	_supply.clear()
	_total = 0
	keys_held.resize(Plan.ORDER.size())
	keys_held.fill(false)
	opened.resize(Plan.ORDER.size())
	opened.fill(false)
	bins.clear()
	robots = 0
	rolls_bought = 0
	bags_left = 0
	sack_heads.clear()
	_stored.clear()
	cargo.clear()
	for bin in range(Plan.BINS):
		var pieces := Plan.seed(bin, rooms)
		bins.append(pieces)
		for id: Vector2i in pieces:
			_stored[id] = bin
	for bin in range(Plan.BINS, BIN_COUNT):
		var empty: Array[Vector2i] = []
		bins.append(empty)
	levels.fill(0)
	station = 0
	bell = false
	lantern = false
	lantern_lit = false
	equipped = HAND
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
	var remaining_pieces := total_left()
	_most_picked = maxi(_most_picked, total_pieces() - remaining_pieces)
	completed = remaining_pieces == 0 and cargo.is_empty()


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
	if sack_heads.has(id):
		return "Sack"
	return Catalog.kind(id) if id.y >= 0 and id.y < units(id.x) else ""


func title(id: Vector2i) -> String:
	if sack_heads.has(id):
		return "Tied sack ×%d" % (bins[sack_heads[id]].size() + 1)
	return Catalog.title(id) if id.y >= 0 and id.y < units(id.x) else ""


func value(id: Vector2i) -> int:
	if id.y < 0 or id.y >= units(id.x):
		return 0
	var amount := Catalog.value(id) + bonus()
	if sack_heads.has(id):
		for follower: Vector2i in bins[sack_heads[id]]:
			amount += Catalog.value(follower) + bonus()
	return amount


# Cleanup counts pickups immediately. The final handover still ends the vigil.
func progress() -> float:
	var total := total_pieces()
	return float(total - total_left()) / total if total > 0 else 0.0


func progress_text() -> String:
	return "%.2f%%" % (floori(progress() * 10000.0) / 100.0)


func bell_unlocked() -> bool:
	return bell or progress() >= 0.5


func buy_bell() -> bool:
	if voyage.away() or bell or gold < BELL_PRICE or not bell_unlocked():
		return false
	gold -= BELL_PRICE
	bell = true
	save_game()
	return true


func buy_lantern() -> bool:
	if voyage.away() or lantern or gold < LANTERN_PRICE:
		return false
	gold -= LANTERN_PRICE
	lantern = true
	lantern_lit = true
	save_game()
	return true


func toggle_lantern() -> bool:
	if not lantern:
		return false
	lantern_lit = not lantern_lit
	save_game()
	return true


func robot_cost() -> int:
	return ROBOT_COSTS[robots] if robots < MAX_ROBOTS else -1


func robot_unlocked() -> bool:
	return _most_picked * 4 >= total_pieces()


func buy_robot() -> bool:
	var amount := robot_cost()
	if voyage.away() or amount < 0 or gold < amount or not robot_unlocked():
		return false
	gold -= amount
	robots += 1
	save_game()
	return true


func buy_roll() -> bool:
	if voyage.away() or levels[1] == 0 or gold < ROLL_PRICE:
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


func _available(index: int, owns_broom: bool, owns_bell: bool, bags: int) -> bool:
	return (index == HAND or (index == BROOM and owns_broom) or (index == SURVEY_BELL and owns_bell)
			or (index == ROLL and bags > 0))


func can_equip(index: int) -> bool:
	return _available(index, levels[0] > 0, bell, bags_left)


func equip(index: int) -> bool:
	if index == equipped or not can_equip(index):
		return false
	equipped = index
	save_game()
	return true


func power() -> int:
	return int(tools[0]["values"][levels[0]])


func reach() -> float:
	return float(tools[0]["reach"][levels[0]])


func capacity() -> int:
	return int(tools[1]["values"][levels[1]])


func warden_radius() -> float:
	return float(tools[3]["values"][levels[3]])


func assign_station(index: int) -> bool:
	if levels[3] < 2 or index < 0 or index >= rooms.size() or index == station:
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
	if voyage.away() or amount < 0 or locked(index) or gold < amount:
		return false
	gold -= amount
	levels[index] += 1
	save_game()
	return true


func _is_scrap(index: int) -> bool:
	return index % PILES == 1 or index % PILES == 4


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


func vacuum(index: int, id: Vector2i) -> bool:
	if index < 0 or index >= robots or bins[ROBOT_BIN + index].size() >= ROBOT_CAPACITY or not _loose(id):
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


func _bin_limit(bin: int, owned: int) -> int:
	if bin < ROBOT_BIN:
		return Plan.CAPACITY
	if bin < SACK_BIN:
		return ROBOT_CAPACITY if bin - ROBOT_BIN < owned else 0
	return SACK_CAPACITY - 1


func deposit(bin: int, id: Vector2i) -> bool:
	if bin < 0 or bin >= SACK_BIN or bins[bin].size() >= _bin_limit(bin, robots) or not cargo.has(id):
		return false
	if bin >= ROBOT_BIN and sack_heads.has(id):
		return false
	# An exposed find must stay visible and eligible for its single claim.
	if exposed(find_at(id.x)):
		return false
	cargo.erase(id)
	_store(bin, id)
	masks[id.x] &= ~(1 << id.y)
	left[id.x] += 1
	if _is_scrap(id.x):
		scrap -= 1
	else:
		trash -= 1
	_refresh()
	save_game()
	return true


func _valid_pose(pose: Vector3) -> bool:
	return pose.is_finite() and absf(pose.x) <= 34.0 and pose.y >= -47.0 and pose.y <= 34.0


func spill(bin: int, id: Vector2i, pose: Vector3) -> bool:
	if bin < 0 or bin >= SACK_BIN or stored(id) != bin or not _valid_pose(pose):
		return false
	_remove_stored(bin, id)
	poses[id] = pose
	save_game()
	return true


func clean(index: int, slot: int = -1) -> int:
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
	cargo.append(id)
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
		if _is_scrap(head.x):
			scrap -= 1
		else:
			trash -= 1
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


# Clearing a pile reveals a find. Picking it up records a separate journal entry.
func find_at(pile: int) -> int:
	return int(_find_by_pile.get(pile, -1))


func exposed(index: int) -> bool:
	return index >= 0 and index < finds.size() and left[int(finds[index]["pile"])] == 0


func claim_find(index: int) -> bool:
	if not exposed(index) or _claimed[index]:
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
	# IDs preserve journal entries and receipts when the catalogue is reordered.
	var claimed_ids: Array[String] = []
	var sold_ids: Array[String] = []
	for i in range(finds.size()):
		if _claimed[i]:
			claimed_ids.append(str(finds[i]["id"]))
		if sold[i]:
			sold_ids.append(str(finds[i]["id"]))
	var moved: Array = []
	for key: Vector2i in poses:
		var pose: Vector3 = poses[key]
		if pose.is_finite():
			moved.append([key.x, key.y, pose.x, pose.y, pose.z])
	var containers: Array = []
	for bin: Array in bins:
		containers.append(_piece_rows(bin))
	var sacks: Array = []
	for head in sack_heads:
		sacks.append([head.x, head.y, sack_heads[head]])
	var state: Dictionary = {
		"version": VERSION, "gold": gold, "trash": trash, "scrap": scrap, "station": station,
		"sorting_gold": _sorting_gold,
		"voyage": voyage.snapshot(),
		"archive": archive.snapshot(),
		"robots": robots, "rolls_bought": rolls_bought, "bags_left": bags_left, "sack_heads": sacks,
		"poses": moved, "bell": bell,
		"lantern": lantern, "lantern_lit": lantern_lit, "equipped": equipped,
		"claimed_find_ids": claimed_ids,
		"levels": levels, "left": left, "masks": masks, "most_picked": _most_picked,
		"sold_find_ids": sold_ids, "keys_held": keys_held, "opened": opened,
		"bins": containers, "cargo": _piece_rows(cargo)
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
	return data is Dictionary and _restore(data)


func _spent(ranks: Array[int], owns_bell: bool, owns_lantern: bool, bots: int, rolls: int) -> int:
	var total: int = BELL_PRICE if owns_bell else 0
	if owns_lantern:
		total += LANTERN_PRICE
	total += rolls * ROLL_PRICE
	for i in range(bots):
		total += ROBOT_COSTS[i]
	for i in range(ranks.size()):
		for rank in range(ranks[i]):
			total += int(tools[i]["cost"][rank])
	return total


func total_earned() -> int:
	return gold + voyage.spent() + _spent(levels, bell, lantern, robots, rolls_bought)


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


# A bad position falls back to the authored spawn. Collection masks always win.
func _restore_poses(rows: Variant) -> void:
	poses.clear()
	if not rows is Array:
		return
	for row: Variant in rows:
		if not row is Array or row.size() != 5 or not _within(row[0], masks.size() - 1):
			continue
		var pile := int(row[0])
		if not _within(row[1], units(pile) - 1) or masks[pile] & (1 << int(row[1])):
			continue
		if not _number(row[2]) or not _number(row[3]) or not _number(row[4]):
			continue
		var pose := Vector3(row[2], row[3], row[4])
		var id := Vector2i(pile, int(row[1]))
		if _valid_pose(pose) and stored(id) < 0 and not poses.has(id):
			poses[id] = pose


# Each ID may occur once across cargo and all bins. The collected mask
# distinguishes unpaid cargo from pieces that still count toward cleanup.
func _read_pieces(rows: Variant, limit: int, collected: bool, bits: Array[int],
		seen: Dictionary, result: Array[Vector2i]) -> bool:
	if not rows is Array or rows.size() > limit:
		return false
	for row: Variant in rows:
		if not row is Array or row.size() != 2 or not _within(row[0], bits.size() - 1):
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
	if not _within(state.get("station"), rooms.size() - 1):
		return false
	var new_station := int(state["station"])
	if new_station != 0 and new_levels[3] < 2:
		return false

	var new_keys: Array[bool] = []
	var new_opened: Array[bool] = []
	if not _read_doors(state, new_keys, new_opened):
		return false
	var station_door := Plan.door_for_room(new_station)
	if station_door >= 0 and not new_keys[station_door]:
		return false

	var piles: Variant = state.get("left")
	var bits: Variant = state.get("masks")
	if not piles is Array or piles.size() != rooms.size() * PILES or not bits is Array or bits.size() != piles.size():
		return false
	var new_left: Array[int] = []
	var new_masks: Array[int] = []
	var collected := 0
	var sold_base := 0
	for i in range(piles.size()):
		var stock := units(i)
		if not _within(piles[i], stock) or not _within(bits[i], (1 << stock) - 1):
			return false
		var n := int(piles[i])
		var mask := int(bits[i])
		var count := 0
		for slot in range(stock):
			if mask & (1 << slot):
				sold_base += Catalog.value(Vector2i(i, slot))
				count += 1
		if count != stock - n:
			return false
		new_masks.append(mask)
		new_left.append(n)
		collected += count

	var limit := int(tools[1]["values"][new_levels[1]])
	var seen := {}
	var new_cargo: Array[Vector2i] = []
	if not _read_pieces(state.get("cargo"), limit, true, new_masks, seen, new_cargo):
		return false
	var held_scrap := 0
	for id in new_cargo:
		sold_base -= Catalog.value(id)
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
		if not _read_pieces(containers[bin], _bin_limit(bin, new_robots), false, new_masks, seen, contents):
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

	# Putting a carried item back can lower progress after buying the Bell.
	# Sold pieces never return and bag capacity only grows.
	var extra := mini(limit, mini(MAX_SACKS, used_bags)) * (SACK_CAPACITY - 1)
	var most_possible := mini(total_pieces(), collected - new_cargo.size() + limit + extra)
	if not _within(state.get("most_picked"), most_possible) or int(state["most_picked"]) < collected + packed_count:
		return false
	var peak := int(state["most_picked"])
	if new_robots > 0 and peak * 4 < total_pieces():
		return false
	for field in ["bell", "lantern", "lantern_lit"]:
		if typeof(state.get(field)) != TYPE_BOOL:
			return false
	var new_bell: bool = state["bell"]
	var new_lantern: bool = state["lantern"]
	var new_lantern_lit: bool = state["lantern_lit"]
	if new_bell and peak * 2 < total_pieces():
		return false
	if new_lantern_lit and not new_lantern:
		return false
	if not _within(state.get("equipped"), ROLL):
		return false
	var new_equipped := int(state["equipped"])
	if not _available(new_equipped, new_levels[0] > 0, new_bell, new_bags):
		return false

	var new_claimed: Array[bool] = []
	var new_sold: Array[bool] = []
	if not _read_find_ids(state.get("claimed_find_ids"), new_claimed):
		return false
	if not _read_find_ids(state.get("sold_find_ids"), new_sold):
		return false
	var find_gold := 0
	for i in range(finds.size()):
		if new_claimed[i] and new_left[int(finds[i]["pile"])] != 0:
			return false
		if new_sold[i]:
			if not new_claimed[i]:
				return false
			find_gold += int(finds[i]["gold"])

	var transit := Voyage.new()
	if not transit.restore(state.get("voyage")):
		return false
	var spent := transit.spent() + _spent(new_levels, new_bell, new_lantern, new_robots, new_rolls)
	# Sorting bonuses were earned at the rank held on each sale.
	var max_bonus := (collected - new_cargo.size()) * int(tools[2]["values"][new_levels[2]])
	if not _within(state.get("sorting_gold"), max_bonus):
		return false
	var balance := sold_base + int(state["sorting_gold"]) + find_gold - spent
	if not _within(state.get("gold"), balance) or int(state["gold"]) != balance:
		return false
	if not archive.restore(state.get("archive", {"collected": [], "read": []})):
		return false

	# Commit only after validating the entire snapshot.
	voyage = transit
	keys_held = new_keys
	opened = new_opened
	bins = new_bins
	robots = new_robots
	rolls_bought = new_rolls
	bags_left = new_bags
	sack_heads = new_heads
	_stored = new_stored
	cargo = new_cargo
	_most_picked = peak
	_sorting_gold = int(state["sorting_gold"])
	levels = new_levels
	station = new_station
	bell = new_bell
	lantern = new_lantern
	lantern_lit = new_lantern_lit
	equipped = new_equipped
	_claimed = new_claimed
	sold = new_sold
	left = new_left
	masks = new_masks
	_restore_poses(state.get("poses"))
	gold = int(state["gold"])
	trash = held_trash
	scrap = held_scrap
	_refresh()
	save_ok = true
	return true
