extends RefCounted
## A written charm is always at the shrine, in the pouch or inside an offering.
## Ordinary fruit can be offered repeatedly, even before finding the recipe.

const SHRINES := 3
var cleared: Array[bool] = [false, false, false]
var paper := 0
var ink := 0
var pending := false
var charms := 0
var olives := 0
var lemons := 0
var _written := 0


func complete() -> bool:
	return cleared.count(true) == SHRINES


func remaining(kind: String) -> int:
	# Each draft commits one pair for good. Older saves can have extra
	# supplies in the pouch, which remain usable until the final seal.
	if kind not in ["paper","ink"]:
		return 0
	return maxi(0, SHRINES - _written - (paper if kind == "paper" else ink))


func gather(kind: String) -> bool:
	if remaining(kind) == 0:
		return false
	if kind == "paper":
		paper += 1
	else:
		ink += 1
	return true


func begin() -> bool:
	if pending:
		return true
	if _written >= SHRINES or paper == 0 or ink == 0:
		return false
	paper -= 1
	ink -= 1
	_written += 1
	pending = true
	return true


func seal() -> bool:
	if not pending:
		return false
	pending = false
	charms += 1
	return true


func snapshot() -> Dictionary:
	return {"cleared":cleared, "paper":paper, "ink":ink, "pending":pending, "charms":charms,
		"written":_written, "olives":olives, "lemons":lemons}


func read(data: Variant) -> bool:
	if not data is Dictionary or not data.get("pending") is bool:
		return false
	if not data.get("cleared") is Array or data.cleared.size() != SHRINES:
		return false
	for flag in data.cleared:
		if not flag is bool:
			return false
	for key in ["paper", "ink", "charms", "written", "olives", "lemons"]:
		var value: Variant = data.get(key)
		var limit := 2147483647 if key in ["olives", "lemons"] else SHRINES
		if not (value is float or value is int) or value < 0 or value > limit or value != floorf(value):
			return false
	cleared.assign(data.cleared)
	pending = data.pending
	paper = int(data.paper)
	ink = int(data.ink)
	charms = int(data.charms)
	_written = int(data.written)
	olives = int(data.olives)
	lemons = int(data.lemons)
	var used := cleared.count(true)
	return used <= olives + lemons and _written == used + charms + int(pending)


func valid_history(journal: Dictionary) -> bool:
	if not journal.get("read") is Array or not journal.get("collected") is Array:
		return false
	if paper + ink + _written > 0 and not journal.collected.has("fu_recipe"):
		return false
	if _written > 0 and not journal.read.has("fu_prayer"):
		return false
	return not cleared.has(true) or journal.read.has("sanshi")
