extends RefCounted
## The entire cleanup economy. Room indexes are zero-based, with six piles each.
## Every area tracks cleanup independently. The vigil ends on the final sale.

const CONFIG_PATH := "res://assets/vigil.json"
const FINDS_PATH := "res://assets/finds.json"
const DEFAULT_SAVE := "user://reconsecration-v3.json"
const PREVIOUS_SAVE := "user://reconsecration-v2.json"
const LEGACY_SAVE := "user://reconsecration-v1.json"
const LEGACY_ROOMS := [0, 1, 2, 7, 15]
const PILES := 6
const VERSION := 3
const BELL_PRICE := 240
const LANTERN_PRICE := 15
const HAND := 0
const BROOM := 1
const SURVEY_BELL := 2
# Allow a position and yaw for all 1,632 pieces, including JSON overhead.
const MAX_SAVE_BYTES := 192 * 1024
# Historical purchases keep their actual price, even after the shop changes.
const OLD_COSTS := [
	[16, 65, 175, 385, 515, 685, 860],
	[12, 49, 130, 270, 330, 440, 640],
	[25, 90, 240, 440, 500, 625, 810]
]
const OLD_CAPACITY := [10, 20, 35, 60, 100, 150, 220, 300]

var rooms: Array = []
var tools: Array = []
var finds: Array[Dictionary] = []
var sold: Array[bool] = []
var ending: String = ""
var gold: int = 0
var hand := Vector2i(-1, -1)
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
var _legacy_path: String
var _previous_path: String
var _old_levels: Array[int] = []
var _old_load: int = 0
var _legacy_progress: bool = false
var _claimed: Array[bool] = []
var _find_by_pile: Dictionary = {}
var _find_by_id: Dictionary = {}


func _init(save_path: String = DEFAULT_SAVE, legacy_path: String = "", previous_path: String = "") -> void:
	_path = save_path
	_legacy_path = legacy_path
	_previous_path = previous_path
	if save_path == DEFAULT_SAVE and legacy_path.is_empty() and previous_path.is_empty():
		_previous_path = PREVIOUS_SAVE
		_legacy_path = LEGACY_SAVE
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
	_legacy_progress = false
	_old_levels.clear()
	_old_load = 0
	gold = 0
	trash = 0
	scrap = 0
	hand = Vector2i(-1, -1)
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
	for room: Dictionary in rooms:
		for _pile in range(PILES):
			left.append(int(room["units"]))
			masks.append(0)
	completed = false


func _refresh() -> void:
	completed = total_left() == 0 and trash + scrap == 0


func reset() -> void:
	_start()
	save_game()


func remaining(room: int) -> int:
	if room < 0 or room >= rooms.size():
		return 0
	var count: int = 0
	for i in range(room * PILES, (room + 1) * PILES):
		count += left[i]
	return count


func total_left() -> int:
	var count: int = 0
	for n: int in left:
		count += n
	return count


func total_pieces() -> int:
	var count: int = 0
	for room: Dictionary in rooms:
		count += int(room["units"]) * PILES
	return count


# Cleanup counts pickups immediately. The final handover still ends the vigil.
func progress() -> float:
	var total := total_pieces()
	return float(total - total_left()) / total if total > 0 else 0.0


func progress_text() -> String:
	return "%.2f%%" % (floori(progress() * 10000.0) / 100.0)


func bell_unlocked() -> bool:
	return progress() >= 0.5


func buy_bell() -> bool:
	if bell or gold < BELL_PRICE or not bell_unlocked():
		return false
	gold -= BELL_PRICE
	bell = true
	save_game()
	return true


func buy_lantern() -> bool:
	if lantern or gold < LANTERN_PRICE:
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


func _available(index: int, owns_broom: bool, owns_bell: bool) -> bool:
	return index == HAND or (index == BROOM and owns_broom) or (index == SURVEY_BELL and owns_bell)


func can_equip(index: int) -> bool:
	return _available(index, levels[0] > 0, bell)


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
	# Carry a larger pre-migration load intact until its first handover.
	return maxi(_old_load, int(tools[1]["values"][levels[1]]))


func warden_radius() -> float:
	return float(tools[3]["values"][levels[3]])


func assign_station(index: int) -> bool:
	if levels[3] < 2 or index < 0 or index >= rooms.size() or index == station:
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
	if amount < 0 or locked(index) or gold < amount:
		return false
	gold -= amount
	levels[index] += 1
	if index == 1 and int(tools[1]["values"][levels[1]]) >= _old_load:
		_old_load = 0
	save_game()
	return true


func _is_scrap(index: int) -> bool:
	return index % PILES == 1 or index % PILES == 4


func clean(index: int, slot: int = -1) -> int:
	if index < 0 or index >= left.size():
		return 0
	# Resolve exactly one independently targeted piece, including broom strokes.
	if left[index] <= 0 or trash + scrap >= capacity():
		return 0
	var units: int = int(rooms[floori(index / float(PILES))]["units"])
	if slot == -1:
		slot = 0
		while slot < units and (masks[index] & (1 << slot)) != 0:
			slot += 1
	if slot < 0 or slot >= units or (masks[index] & (1 << slot)) != 0:
		return 0
	if levels[1] == 0:
		hand = Vector2i(index, slot)
	masks[index] |= 1 << slot
	poses.erase(Vector2i(index, slot))
	left[index] -= 1
	if _is_scrap(index):
		scrap += 1
	else:
		trash += 1
	_refresh()
	save_game()
	return 1


func price() -> int:
	return trash + 3 * scrap + (trash + scrap) * bonus()


func sell() -> int:
	var gain: int = price()
	if gain > 0:
		gold += gain
		hand = Vector2i(-1, -1)
		trash = 0
		scrap = 0
		_old_load = 0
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
	if not discovered(index) or sold[index]:
		return 0
	var gain: int = int(finds[index]["gold"])
	sold[index] = true
	gold += gain
	save_game()
	return gain


func sell_finds() -> int:
	var gain: int = 0
	for i in range(finds.size()):
		if discovered(i) and not sold[i]:
			gain += int(finds[i]["gold"])
			sold[i] = true
	if gain > 0:
		gold += gain
		save_game()
	return gain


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
	var state: Dictionary = {
		"version": VERSION, "gold": gold, "trash": trash, "scrap": scrap, "station": station,
		"poses": moved, "bell": bell,
		"lantern": lantern, "lantern_lit": lantern_lit, "equipped": equipped,
		"claimed_find_ids": claimed_ids,
		"levels": levels, "left": left, "masks": masks, "hand": [hand.x, hand.y], "legacy": _legacy_progress,
		"sold_find_ids": sold_ids, "old_levels": _old_levels, "old_load": _old_load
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
	if not _path.begins_with("user://"):
		return false
	# A reset writes a v3 file and takes precedence over both untouched originals.
	var expected: int = VERSION
	var source: String = _path
	if not FileAccess.file_exists(source):
		if _previous_path.begins_with("user://") and FileAccess.file_exists(_previous_path):
			source = _previous_path
			expected = 2
		else:
			source = _legacy_path
			expected = 1
	if not source.begins_with("user://") or not FileAccess.file_exists(source):
		return false
	var file: FileAccess = FileAccess.open(source, FileAccess.READ)
	if file == null:
		return false
	var size: int = file.get_length()
	if size < 2 or size > MAX_SAVE_BYTES:
		file.close()
		return false
	var data: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if not _restore(data, expected):
		return false
	if expected < VERSION:
		save_game()
	return true


func _expand_legacy(old_piles: Array) -> Array:
	var expanded: Array = []
	for room: Dictionary in rooms:
		for _slot in range(PILES):
			expanded.append(int(room["units"]))
	for original in range(LEGACY_ROOMS.size()):
		var start: int = int(LEGACY_ROOMS[original]) * PILES
		for slot in range(PILES):
			expanded[start + slot] = old_piles[original * PILES + slot]
	return expanded


func _starting_ranks(previous: Array[int]) -> Array[int]:
	# Original campaigns allowed buying tools in any order. Grant any missing
	# prerequisite alongside the purchased rank without charging it again.
	if previous.is_empty():
		return [0, 0, 0, 0]
	var broom: int = maxi(previous[0], 1 if previous[2] > 0 else 0)
	var bag: int = maxi(previous[1], 2 if broom > 0 else 0)
	return [broom, bag, previous[2], 0]


func _spent(ranks: Array[int], previous: Array[int], owns_bell: bool, owns_lantern: bool) -> int:
	var total: int = BELL_PRICE if owns_bell else 0
	if owns_lantern:
		total += LANTERN_PRICE
	var start: Array[int] = _starting_ranks(previous)
	for i in range(previous.size()):
		for rank in range(previous[i]):
			total += int(OLD_COSTS[i][rank])
	for i in range(ranks.size()):
		for rank in range(start[i], ranks[i]):
			total += int(tools[i]["cost"][rank])
	return total


func total_earned() -> int:
	return gold + _spent(levels, _old_levels, bell, lantern)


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
		var units := int(rooms[floori(pile / float(PILES))]["units"])
		if not _within(row[1], units - 1) or masks[pile] & (1 << int(row[1])):
			continue
		if not _number(row[2]) or not _number(row[3]) or not _number(row[4]):
			continue
		var pose := Vector3(row[2], row[3], row[4])
		if pose.is_finite() and absf(pose.x) <= 34.0 and pose.y >= -47.0 and pose.y <= 34.0:
			poses[Vector2i(pile, int(row[1]))] = pose


func _restore(state: Dictionary, expected: int) -> bool:
	var importing: bool = expected == 1
	if not _within(state.get("version"), VERSION) or int(state["version"]) != expected:
		return false
	if typeof(state.get("levels")) != TYPE_ARRAY or typeof(state.get("left")) != TYPE_ARRAY:
		return false
	var purchases: Array = state["levels"]
	var piles: Array = state["left"]
	var legacy: bool = importing
	if importing:
		if piles.size() != LEGACY_ROOMS.size() * PILES:
			return false
		piles = _expand_legacy(piles)
	else:
		if typeof(state.get("legacy", false)) != TYPE_BOOL:
			return false
		legacy = bool(state.get("legacy", false))
	if piles.size() != rooms.size() * PILES:
		return false
	if typeof(state.get("old_levels", [])) != TYPE_ARRAY:
		return false
	var old_ranks: Array = purchases if expected < VERSION else state.get("old_levels", [])
	if old_ranks.size() != OLD_COSTS.size() and (expected < VERSION or not old_ranks.is_empty()):
		return false
	var previous: Array[int] = []
	for i in range(old_ranks.size()):
		var highest: int = 4 if legacy and expected == 1 else OLD_COSTS[i].size()
		if not _within(old_ranks[i], highest):
			return false
		previous.append(int(old_ranks[i]))
	var new_levels: Array[int] = _starting_ranks(previous)
	var new_station: int = 0
	if expected == VERSION:
		if purchases.size() != tools.size():
			return false
		for i in range(tools.size()):
			var costs: Array = tools[i]["cost"]
			if not _within(purchases[i], costs.size()) or int(purchases[i]) < new_levels[i]:
				return false
			new_levels[i] = int(purchases[i])
		if new_levels[0] > 0 and new_levels[1] < 2:
			return false
		if new_levels[2] > 0 and new_levels[0] < 1:
			return false
		if new_levels[3] > 0 and new_levels[0] < 2:
			return false
		if not _within(state.get("station", 0), rooms.size() - 1):
			return false
		new_station = int(state.get("station", 0))
		if new_station != 0 and new_levels[3] < 2:
			return false

	var new_left: Array[int] = []
	var new_masks: Array[int] = []
	var has_masks: bool = state.has("masks") and expected == VERSION
	if has_masks and (typeof(state["masks"]) != TYPE_ARRAY or state["masks"].size() != piles.size()):
		return false
	var collected_trash: int = 0
	var collected_scrap: int = 0
	for room in range(rooms.size()):
		var units: int = int(rooms[room]["units"])
		for i in range(room * PILES, (room + 1) * PILES):
			if not _within(piles[i], units):
				return false
			var n: int = int(piles[i])
			# Piles from earlier saves record only counts. Give them a stable
			# prefix of cleared slots, then track every individual piece.
			var mask: int = (1 << (units - n)) - 1
			if has_masks:
				var raw_mask: Variant = state["masks"][i]
				if not _within(raw_mask, (1 << units) - 1):
					return false
				mask = int(raw_mask)
				var bits: int = mask
				var count: int = 0
				while bits != 0:
					bits &= bits - 1
					count += 1
				if count != units - n:
					return false
			new_masks.append(mask)
			new_left.append(n)
			if _is_scrap(i):
				collected_scrap += units - n
			else:
				collected_trash += units - n

	var new_bell: bool = false
	var new_lantern: bool = false
	var new_lantern_lit: bool = false
	var new_equipped := BROOM if new_levels[0] > 0 else HAND
	if expected == VERSION:
		for field in ["bell", "lantern", "lantern_lit"]:
			if typeof(state.get(field, false)) != TYPE_BOOL:
				return false
		new_bell = state.get("bell", false)
		if new_bell and (collected_trash + collected_scrap) * 2 < total_pieces():
			return false
		new_lantern = state.get("lantern", false)
		new_lantern_lit = state.get("lantern_lit", false)
		if new_lantern_lit and not new_lantern:
			return false
		if not _within(state.get("equipped", new_equipped), SURVEY_BELL):
			return false
		new_equipped = int(state.get("equipped", new_equipped))
		if not _available(new_equipped, new_levels[0] > 0, new_bell):
			return false
	var spent: int = _spent(new_levels, previous, new_bell, new_lantern)
	if not _within(state.get("trash"), collected_trash) or not _within(state.get("scrap"), collected_scrap):
		return false
	var held_trash: int = int(state["trash"])
	var held_scrap: int = int(state["scrap"])
	var held: int = held_trash + held_scrap
	var limit: int = int(tools[1]["values"][new_levels[1]])
	var original_limit: int = 0 if previous.is_empty() else int(OLD_CAPACITY[previous[1]])
	var imported_load: int = 0
	if expected < VERSION and held > original_limit:
		return false
	if held > limit:
		if held > original_limit:
			return false
		imported_load = held
	if expected == VERSION:
		if not _within(state.get("old_load", 0), original_limit) or int(state.get("old_load", 0)) != imported_load:
			return false
	# Earlier releases journaled every find automatically when its pile emptied.
	var auto_claim := expected < VERSION or not state.has("claimed_find_ids")
	var new_claimed: Array[bool] = []
	var new_sold: Array[bool] = []
	if not _read_find_ids(state.get("claimed_find_ids", []), new_claimed):
		return false
	if not _read_find_ids(state.get("sold_find_ids", []), new_sold):
		return false
	var find_gold: int = 0
	for i in range(finds.size()):
		var cleared := new_left[int(finds[i]["pile"])] == 0
		if auto_claim:
			new_claimed[i] = cleared
		if new_claimed[i] and not cleared:
			return false
		if new_sold[i]:
			if importing or not new_claimed[i]:
				return false
			find_gold += int(finds[i]["gold"])

	var sold_trash: int = collected_trash - held_trash
	var sold_scrap: int = collected_scrap - held_scrap
	var base_gold: int = sold_trash + sold_scrap * 3 + find_gold - spent
	var max_bonus: int = (sold_trash + sold_scrap) * int(tools[2]["values"][new_levels[2]])
	if not _within(state.get("gold"), base_gold + max_bonus) or int(state["gold"]) < base_gold:
		return false

	# Commit only after validating the entire snapshot.
	_legacy_progress = legacy
	_old_levels = previous
	_old_load = imported_load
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
	_restore_poses(state.get("poses") if expected == VERSION else null)
	gold = int(state["gold"])
	trash = held_trash
	scrap = held_scrap
	hand = Vector2i(-1, -1)
	var slot = state.get("hand")
	if levels[1] == 0 and trash + scrap == 1 and slot is Array and slot.size() == 2:
		if _within(slot[0], masks.size() - 1) and _within(slot[1], 30):
			var i := int(slot[0])
			var j := int(slot[1])
			if masks[i] & (1 << j) and _is_scrap(i) == (scrap == 1):
				hand = Vector2i(i, j)
	_refresh()
	save_ok = true
	return true
