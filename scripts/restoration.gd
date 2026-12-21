extends RefCounted
## The workbench accounts for reclaimed and purchased materials. Every unit
## ends up in stock, in a spare part or in the building.

const MATERIALS := ["Lumber", "Stone", "Glass", "Metal"]
const PARTS := ["Window", "Floor tile", "Woodwork"]
const RECIPES := [[0, 0, 2, 1], [0, 2, 0, 1], [2, 0, 0, 1]]
const PRICE := 45
const ORDER_LIMIT := 12
const KIT_PRICE := 60
const BENCH_PRICE := 120
const PER_PART := 4
const REPAIRS := 12
# The ten side rooms each divide their original wash credit between
# a floor and a wall. Existing milestones stay at the same point totals.
const SIDE_FLOOR := 4
const SIDE_WALL := 24
const SIDE_ROOMS := 10
const GRIME := SIDE_WALL + SIDE_ROOMS
const WASH_POINTS := 8
const REPAIR_POINTS := 16
const TOTAL := (GRIME - SIDE_ROOMS) * WASH_POINTS + REPAIRS * REPAIR_POINTS

var kit := false
var unlocked := false
var stock: Array[int] = [0, 0, 0, 0]
var parts: Array[int] = [0, 0, 0]
var reclaimed: Array[int] = [0, 0, 0, 0]
var bought: Array[int] = [0, 0, 0, 0]
var pending: Array[int] = [0, 0, 0, 0]
var washed: Array[bool] = []
var fixed: Array[bool] = []


func _init() -> void:
	washed.resize(GRIME)
	fixed.resize(REPAIRS)


func wash_points(index: int) -> int:
	if index >= SIDE_WALL or (index >= SIDE_FLOOR and index < SIDE_FLOOR + SIDE_ROOMS):
		return WASH_POINTS >> 1
	return WASH_POINTS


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
	for i in range(part * PER_PART, (part + 1) * PER_PART):
		if fixed[i]:
			count += 1
	return count


func needed(material: int) -> int:
	if material < 0 or material >= MATERIALS.size():
		return 0
	var missing := -stock[material] - pending[material]
	for part in PARTS.size():
		missing += (PER_PART - _made(part)) * RECIPES[part][material]
	return maxi(missing, 0)


func can_craft(part: int) -> bool:
	if not unlocked or part < 0 or part >= PARTS.size() or _made(part) >= PER_PART:
		return false
	for material in MATERIALS.size():
		if stock[material] < RECIPES[part][material]:
			return false
	return true


func snapshot() -> Dictionary:
	return {
		"kit": kit, "unlocked": unlocked, "washed": washed, "fixed": fixed, "parts": parts,
		"stock": stock, "reclaimed": reclaimed, "bought": bought, "pending": pending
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
	unlocked = data.unlocked
	var marks: Variant = data.get("washed")
	if marks is Array and marks.size() == SIDE_WALL:
		marks = marks + marks.slice(SIDE_FLOOR, SIDE_FLOOR + SIDE_ROOMS)
	if not _flags(marks, washed) or not _flags(data.get("fixed"), fixed):
		return false
	if not kit and washed.has(true):
		return false
	var max_salvage: int = collected.max()
	if not _counts(data.get("parts"), parts, PER_PART) or not _counts(data.get("stock"), stock, max_salvage + REPAIRS):
		return false
	if not _counts(data.get("reclaimed"), reclaimed, max_salvage) or not _counts(data.get("bought"), bought, REPAIRS):
		return false
	if not _counts(data.get("pending"), pending, ORDER_LIMIT):
		return false
	var in_transit := 0
	for material in MATERIALS.size():
		in_transit += pending[material]
		if pending[material] > bought[material] or in_transit > ORDER_LIMIT:
			return false
		var consumed := 0
		var required := 0
		for part in PARTS.size():
			var made := _made(part)
			if made > PER_PART:
				return false
			consumed += made * RECIPES[part][material]
			required += PER_PART * RECIPES[part][material]
		var supplied := bought[material]
		if not unlocked and (reclaimed[material] > 0 or supplied > 0):
			return false
		if reclaimed[material] > collected[material] or supplied > required:
			return false
		if stock[material] + consumed + pending[material] != reclaimed[material] + supplied:
			return false
	return true
