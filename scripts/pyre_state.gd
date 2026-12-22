extends RefCounted
## The workbench and oil pouch share these receipts. A lit pit has consumed
## one flask even while the player is still looking for St. Michael’s prayer.

enum Stage { EMPTY, LAID, LIT, CONSECRATED }
enum RootStage { BURIED, CARRIED, BURNED, BLESSED }
const OLIVE := 0
const LEMON := 1
const CURSED := ["Candle", "Stubs"]
const LUMBER := 0

var stage: int = Stage.EMPTY
var informed := false
var donated_wood := false
var donated_oil := false
var trees: Array[int] = [RootStage.BURIED, RootStage.BURIED]
var inherited: Array[bool] = [false, false]
var burned: Array[Vector2i] = []
var lit: bool:
	get:
		return stage >= Stage.LIT
var active: bool:
	get:
		return stage == Stage.CONSECRATED


func advance(book) -> bool:
	if not book.archive.has("firepit") or book.archive.unread("firepit"):
		return false
	informed = true
	match stage:
		Stage.EMPTY:
			if not donated_wood:
				if book.restore.stock[LUMBER] < 1:
					return false
				book.rites.consume("stock:%d:" % LUMBER, book.restore.stock[LUMBER], 1)
				book.restore.stock[LUMBER] -= 1
		Stage.LAID:
			if not donated_oil:
				if book.rites.ward_flasks() < 1:
					return false
				book.rites.consume("supply:olive_oil:", book.rites.count("olive_oil"), 1, true)
		Stage.LIT:
			if not book.rites.known.has("michael"):
				return false
		_:
			return false
	stage += 1
	return true


func snapshot(pieces: Array) -> Dictionary:
	var data := {"stage":stage, "burned":pieces, "trees":trees,
			"donated_wood":donated_wood, "donated_oil":donated_oil}
	if inherited.has(true):
		data["inherited"] = inherited
	return data


# The ledger checks each burnt piece against collection masks, cargo and bins.
func read(data: Variant, journal: Variant) -> bool:
	if not data is Dictionary or not data.get("burned") is Array:
		return false
	if not journal is Dictionary or not journal.get("read") is Array:
		return false
	var step: Variant = data.get("stage")
	if not (step is int or step is float) or step < Stage.EMPTY or step > Stage.CONSECRATED or step != floorf(step):
		return false
	stage = int(step)
	informed = journal.read.has("firepit")
	if not data.get("donated_wood", false) is bool or not data.get("donated_oil", false) is bool:
		return false
	donated_wood = data.get("donated_wood", false)
	donated_oil = data.get("donated_oil", false)
	if (stage > Stage.EMPTY or donated_wood or donated_oil) and not informed:
		return false
	if active and not journal.read.has("michael"):
		return false
	return active or data.burned.is_empty()


# Run after the pouch and cargo have been validated. Older saves have no jars.
# Preserve an established harvest, or both orchards after an earlier exorcism.
func read_trees(data: Dictionary, journal: Dictionary, olives: int, lemons: int, cleared: bool) -> bool:
	var harvest := [olives, lemons]
	if not data.has("trees"):
		if data.has("inherited") or journal.read.has("witch_jars"):
			return false
		for i in trees.size():
			if cleared or harvest[i] > 0:
				trees[i] = RootStage.BLESSED
				inherited[i] = true
		return true
	var prior: Variant = data.get("inherited", [false, false])
	if not data.trees is Array or data.trees.size() != trees.size():
		return false
	if not prior is Array or prior.size() != trees.size():
		return false
	for i in trees.size():
		var step: Variant = data.trees[i]
		if not (step is int or step is float) or step < RootStage.BURIED or step > RootStage.BLESSED or step != floorf(step):
			return false
		if not prior[i] is bool or (harvest[i] > 0 and step != RootStage.BLESSED):
			return false
		if prior[i]:
			if step != RootStage.BLESSED or (harvest[i] == 0 and not cleared):
				return false
		elif step > RootStage.BURIED:
			if not journal.read.has("witch_jars") or (step >= RootStage.BURNED and not active):
				return false
		trees[i] = int(step)
		inherited[i] = prior[i]
	return true
