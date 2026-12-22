extends RefCounted
## The workbench accounts for reclaimed and purchased materials. Every unit
## ends up in stock, in a spare part, in the building or in the firepit.

const MATERIALS := ["Lumber", "Stone", "Glass", "Metal"]
const Pyre := preload("res://scripts/pyre_state.gd")
const PARTS := ["Window", "Floor tile", "Woodwork"]
const RECIPES := [[0, 0, 2, 1], [0, 2, 0, 1], [2, 0, 0, 1]]
const PRICE := 45
const ORDER_LIMIT := 12
const KIT_PRICE := 60
const BENCH_PRICE := 120
const Plan := preload("res://scripts/repair_plan.gd")
const REPAIRS := len(Plan.PART_IDS)
const SIDE_WALL := 24
const GRIME := preload("res://scripts/washing.gd").COUNT
const WASH_POINTS := 4
const REPAIR_POINTS := 16
const TOTAL := GRIME * WASH_POINTS + REPAIRS * REPAIR_POINTS

var kit := false
# The eye is a curse, kept apart from the original restoration score.
var bell_clean := false
var unlocked := false
var pyre: Pyre
var stock: Array[int] = [0, 0, 0, 0]
var parts: Array[int] = [0, 0, 0]
var receipts: Dictionary[String, int] = {}
var reclaimed: Array[int] = [0, 0, 0, 0]
var bought: Array[int] = [0, 0, 0, 0]
var pending: Array[int] = [0, 0, 0, 0]
var washed: Array[bool] = []
var fixed: Array[bool] = []


func _init(firepit: Pyre = null) -> void:
	pyre = firepit if firepit != null else Pyre.new()
	washed.resize(GRIME)
	fixed.resize(REPAIRS)


func wash_points(_index: int) -> int:
	return WASH_POINTS


func required(part: int) -> int:
	return Plan.COUNTS[part]


func points() -> int:
	var tally := fixed.count(true) * REPAIR_POINTS
	for i in washed.size():
		if washed[i]:
			tally += wash_points(i)
	return tally


func spent() -> int:
	var cost := (KIT_PRICE if kit else 0) + (BENCH_PRICE if unlocked else 0)
	for units in bought:
		cost += units * PRICE
	return cost


func _made(part: int) -> int:
	var count := parts[part]
	for i in REPAIRS:
		if fixed[i] and Plan.PART_IDS[i] == part:
			count += 1
	return count


func needed(material: int) -> int:
	if material < 0 or material >= MATERIALS.size():
		return 0
	var missing := -stock[material] - pending[material]
	if material == Pyre.LUMBER and pyre.informed and not pyre.donated_wood and pyre.stage == Pyre.Stage.EMPTY:
		missing += 1
	for part in PARTS.size():
		missing += (required(part) - _made(part)) * RECIPES[part][material]
	return maxi(missing, 0)


func can_craft(part: int) -> bool:
	if not unlocked or part < 0 or part >= PARTS.size() or _made(part) >= required(part):
		return false
	for material in MATERIALS.size():
		if stock[material] < RECIPES[part][material]:
			return false
	return true


func snapshot() -> Dictionary:
	return {
		"kit": kit, "bell_clean": bell_clean, "unlocked": unlocked, "washed": washed, "fixed": fixed, "parts": parts,
		"receipts": receipts, "stock": stock, "reclaimed": reclaimed, "bought": bought, "pending": pending
	}


func _flags(values: Variant, result: Array[bool]) -> bool:
	if not values is Array or values.size() != result.size():
		return false
	for i in result.size():
		if not values[i] is bool:
			return false
		result[i] = values[i]
	return true


func _counts(values: Variant, result: Array[int], maximum: int) -> bool:
	if not values is Array or values.size() != result.size():
		return false
	for i in result.size():
		var n: Variant = values[i]
		if not (n is int or n is float) or n < 0 or n > maximum or float(n) != floorf(float(n)):
			return false
		result[i] = int(n)
	return true


# Called on a fresh instance. The ledger commits it after checking all receipts.
func read(data: Variant, collected: Array[int]) -> bool:
	if not data is Dictionary or not data.get("kit") is bool or not data.get("unlocked") is bool:
		return false
	kit = data.kit
	if not data.get("bell_clean",false) is bool:
		return false
	bell_clean = data.get("bell_clean",false)
	if bell_clean and not kit:
		return false
	unlocked = data.unlocked
	var marks: Variant = data.get("washed")
	if not _flags(marks, washed) or not _flags(data.get("fixed"), fixed):
		return false
	if not kit and washed.has(true):
		return false
	var max_salvage: int = collected.max()
	if not _counts(data.get("parts"), parts, REPAIRS) or not _counts(data.get("stock"), stock, max_salvage + 2 * REPAIRS):
		return false
	if not _counts(data.get("reclaimed"), reclaimed, max_salvage) or not _counts(data.get("bought"), bought, 2 * REPAIRS):
		return false
	if not _counts(data.get("pending"), pending, ORDER_LIMIT):
		return false
	var in_transit := 0
	for material in MATERIALS.size():
		in_transit += pending[material]
		if pending[material] > bought[material] or in_transit > ORDER_LIMIT:
			return false
		var provision := material == Pyre.LUMBER and pyre.informed and not pyre.donated_wood
		var consumed := int(provision and pyre.stage > Pyre.Stage.EMPTY)
		var demand := int(provision)
		for part in PARTS.size():
			var made := _made(part)
			if made > required(part):
				return false
			consumed += made * RECIPES[part][material]
			demand += required(part) * RECIPES[part][material]
		var supplied := bought[material]
		if not unlocked and (reclaimed[material] > 0 or supplied > 0):
			return false
		if reclaimed[material] > collected[material] or supplied > demand:
			return false
		if stock[material] + consumed + pending[material] != reclaimed[material] + supplied:
			return false
	return true
