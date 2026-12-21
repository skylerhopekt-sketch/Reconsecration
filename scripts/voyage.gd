extends RefCounted
## The Warden weighs consignments by cargo space. A tied sack uses one bay.
const CAPACITIES := [60, 100, 160, 240, 360]
const COSTS := [95, 225, 420, 750]
const ROUND_TRIP := 180.0

var rank := 0
var load_count := 0
var seconds := 0.0
var ordering := false


func reset() -> void:
	rank = 0
	load_count = 0
	seconds = 0.0
	ordering = false


func capacity() -> int:
	return CAPACITIES[rank]


func next_capacity() -> int:
	return CAPACITIES[mini(rank + 1, COSTS.size())]


func cost() -> int:
	return COSTS[rank] if rank < COSTS.size() else -1


func spent() -> int:
	var amount := 0
	for i in rank:
		amount += COSTS[i]
	return amount


func away() -> bool:
	return seconds > 0.0


func space() -> int:
	return capacity() - load_count


func accept(count: int) -> void:
	if count <= 0 or count > space() or away():
		return
	load_count += count
	if space() == 0:
		seconds = ROUND_TRIP


func procure() -> bool:
	if away() or ordering or space() <= 0:
		return false
	ordering = true
	seconds = ROUND_TRIP
	return true


func tick(dt: float) -> bool:
	if not away() or not is_finite(dt):
		return false
	seconds = maxf(0.0, seconds - maxf(0.0, dt))
	if away():
		return false
	if not ordering:
		load_count = 0
	ordering = false
	return true


func status() -> String:
	if away():
		var t := ceili(seconds)
		var mission := "Collecting materials" if ordering else "At dump"
		return "%s   ·   %dm %02ds" % [mission, floori(t / 60.0), t % 60]
	return "Warden   ·   %d / %d" % [load_count, capacity()]


func snapshot() -> Dictionary:
	return {"rank": rank, "load": load_count, "seconds": seconds, "ordering": ordering}


func restore(data: Variant) -> bool:
	if not data is Dictionary or not data.get("ordering") is bool:
		return false
	for key in ["rank", "load", "seconds"]:
		var n: Variant = data.get(key)
		if not (n is int or n is float) or not is_finite(float(n)) or n < 0:
			return false
		if key != "seconds" and float(n) != floorf(float(n)):
			return false
	if data.rank > COSTS.size() or data.seconds > ROUND_TRIP:
		return false
	var limit: int = CAPACITIES[int(data.rank)]
	if data.load > limit or (data.ordering and data.load == limit):
		return false
	if (data.ordering or data.load == limit) != (data.seconds > 0):
		return false
	rank = int(data.rank)
	load_count = int(data.load)
	seconds = float(data.seconds)
	ordering = data.ordering
	return true
