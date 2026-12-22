extends RefCounted
## The dial advances with play. Oil is measured in seconds of flame.
const CYCLE := 960.0
const FLASK := 600.0
const PRICE := 5
var time := 4.5
var oil := 0.0
var bought := 0
var _unsaved := 0.0


func advance(delta: float, lit: bool, burn_rate := 1.0) -> bool:
	time = fposmod(time + 24.0 * delta / CYCLE, 24.0)
	if lit:
		oil = maxf(0.0, oil - delta * burn_rate)
	_unsaved += delta
	if _unsaved >= 15.0 or (lit and oil <= 0.0):
		_unsaved = 0.0
		return true
	return false


func clock() -> String:
	var minutes := floori(time * 60.0)
	return "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]


func reserve() -> String:
	var left := ceili(oil)
	return "%d:%02d" % [floori(left / 60.0), left % 60]


func snapshot() -> Dictionary:
	return {"time":time, "oil":oil, "bought":bought}


func read(data: Variant, owned: bool, lit: bool) -> bool:
	if not data is Dictionary:
		return false
	for field in ["time", "oil", "bought"]:
		var n: Variant = data.get(field)
		if not (n is float or n is int) or not is_finite(n) or n < 0:
			return false
	if data.time >= 24.0 or data.bought != floorf(data.bought) or data.bought > 100000000:
		return false
	time = data.time
	bought = int(data.bought)
	oil = data.oil
	if not owned:
		return bought == 0 and oil == 0.0 and not lit
	return oil <= (2.0 if bought > 0 else 1.0) * FLASK and (oil > 0.0 or not lit)
