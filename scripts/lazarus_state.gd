extends RefCounted
## Each inner taper stays tied to one Ossuary socket through the whole rite.
## The four outward-facing tapers remain part of the tombs.

const PAGE := "lazarus"
enum Stage { BLACK, CARRIED, BURNED, WHITE }

var tapers: Array[int] = [Stage.BLACK, Stage.BLACK, Stage.BLACK, Stage.BLACK]
var prayed := false
var released := false


func lit() -> int:
	return tapers.count(Stage.WHITE)


func ready() -> bool:
	return prayed and lit() == tapers.size()


func snapshot() -> Dictionary:
	return {"tapers":tapers, "prayed":prayed, "released":released}


# The ledger reads into a fresh instance and validates the white wax against
# the Warden's receipts alongside all the other candle sockets.
func read(data: Variant, informed: bool, blessed_fire: bool, kit: bool) -> bool:
	if not data is Dictionary or not data.get("tapers") is Array or data.tapers.size() != tapers.size():
		return false
	if not data.get("prayed") is bool or not data.get("released") is bool:
		return false
	for i in tapers.size():
		var step: Variant = data.tapers[i]
		if not (step is int or step is float) or step < Stage.BLACK or step > Stage.WHITE or step != floorf(step):
			return false
		if (step > Stage.BLACK and not informed) or (step >= Stage.BURNED and not blessed_fire):
			return false
		tapers[i] = int(step)
	prayed = data.prayed
	released = data.released
	return (not prayed or informed) and (not released or (ready() and kit))
