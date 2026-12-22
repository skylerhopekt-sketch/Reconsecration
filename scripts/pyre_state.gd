extends RefCounted
## The workbench and oil pouch share these receipts. A lit pit has consumed
## one flask even while the player is still looking for St. Michael’s prayer.

enum Stage { EMPTY, LAID, LIT, CONSECRATED }
const CURSED := ["Candle", "Stubs"]
const LUMBER := 0

var stage: int = Stage.EMPTY
var informed := false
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
			if book.restore.stock[LUMBER] < 1:
				return false
			book.rites.consume("stock:%d:" % LUMBER, book.restore.stock[LUMBER], 1)
			book.restore.stock[LUMBER] -= 1
		Stage.LAID:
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
	if stage > Stage.EMPTY and not informed:
		return false
	if active and not journal.read.has("michael"):
		return false
	return active or data.burned.is_empty()
