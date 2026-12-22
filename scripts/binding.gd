extends RefCounted
## The bowl, the cistern and the bier form a single chain. Equipment can be
## prepared independently, so neither branch can block discovery of the other.

const COTTON_PRICE := 2
enum Stage { EMPTY, WATER, MIXED, PURE, DRAINED, HAULING, BIER, RELEASED }
const PAGES := {
	"cotton": "nile_cotton", "oil": "nile_oil",
	"water": "nile_water", "funeral": "nile_funeral"
}

var covenant := false
var cotton := false
var anointed := false
var ears := false
var stage: int = Stage.EMPTY
var water: bool:
	get:
		return stage == Stage.WATER
var mixed: bool:
	get:
		return stage == Stage.MIXED
var purified: bool:
	get:
		return stage >= Stage.PURE
var drained: bool:
	get:
		return stage >= Stage.DRAINED
var hauling: bool:
	get:
		return stage == Stage.HAULING
var hauled: bool:
	get:
		return stage >= Stage.BIER
var released: bool:
	get:
		return stage == Stage.RELEASED


func entry(action: String) -> String:
	match action:
		"buy", "equip", "pour", "drain", "haul": return PAGES.cotton
		"anoint": return PAGES.oil
		"fill", "mix", "seal", "bowl": return PAGES.water
		_: return PAGES.get(action, "")


func snapshot() -> Dictionary:
	return {"recipes":true, "covenant":covenant, "cotton":cotton, "anointed":anointed, "ears":ears, "stage":stage}


# Called on a fresh instance. Validate before the ledger commits either the
# archive or inventory, including the receipts for spent oil, leaves and salt.
func read(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for flag in ["covenant", "cotton", "anointed", "ears"]:
		if not data.get(flag) is bool:
			return false
	var step: Variant = data.get("stage")
	if not (step is float or step is int) or step < Stage.EMPTY or step > Stage.RELEASED or step != floorf(step):
		return false
	stage = int(step)
	covenant = data.covenant
	cotton = data.cotton
	anointed = data.anointed
	ears = data.ears
	if anointed and not cotton or (ears or purified) and not anointed:
		return false
	return not hauling or ears


func valid_history(journal: Variant) -> bool:
	if not journal is Dictionary or not journal.get("collected") is Array:
		return false
	var pages: Array = journal.collected
	# The altar can wait for a returning player indefinitely after the pact.
	for page: String in PAGES.values():
		if pages.has(page) and (not covenant or not pages.has(PAGES.cotton)):
			return false
	if cotton and not pages.has(PAGES.cotton):
		return false
	if anointed and not pages.has(PAGES.oil):
		return false
	if stage >= Stage.WATER and not pages.has(PAGES.water):
		return false
	return not released or pages.has(PAGES.funeral)
