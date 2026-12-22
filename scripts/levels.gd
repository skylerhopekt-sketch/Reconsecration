extends RefCounted
## Each storey occupies a separate strip of the shared navigation grid.
## Physics and rendering use the stacked world. Save data uses plan coordinates.

const Courtyard := preload("res://scripts/courtyard.gd")
const STRIDE := 80.0
const HEIGHTS := [0.0, 5.6, 15.6]
const SHAFT := Vector2(-14.5, 1.8)
const LANDING := Vector2(-11.7, 1.8)
const STOPS := [LANDING, LANDING + Vector2(STRIDE,0), LANDING + Vector2(STRIDE*2,0)]
const VAULT_OFFSET := 80.0
const CRYPT_FLOOR := -13.0
const CELLAR_BOUNDS := Rect2(2,-102,21,32)
const CELLAR_ROOM := 22
const CRYPT_ROOM := 19
const CRYPT_PILE := CRYPT_ROOM * 6
const NAMES := ["Ground floor", "Second floor", "Nave roof"]
const GROUND_ROOMS := 16


static func layer(p: Vector2) -> int:
	return clampi(roundi(p.x / STRIDE), 0, 2)


static func below(p: Vector2) -> bool:
	return p.y <= -110.


static func cellar(p: Vector2) -> bool:
	return p.y > -110. and p.y < -60.


static func cellar_clear(p: Vector2) -> bool:
	var at := Vector2(p.x,-p.y-VAULT_OFFSET)
	if not CELLAR_BOUNDS.grow(-.7).has_point(p):
		return false
	if absf(at.y-5.) < .67 and absf(at.x-12.5) > 1.47:
		return false
	return at.distance_to(Vector2(19,9)) > 1.10 and at.distance_to(Vector2(5.65,18.9)) > 1.10


static func surface(p: Vector2) -> float:
	if cellar(p):
		return -8.
	if below(p):
		var z := -p.y - VAULT_OFFSET
		var stair := clampf(floorf((45.0 - z) / .3), 0, 20) if absf(p.x) < 10.0 else 0.0
		return CRYPT_FLOOR + .15 * stair
	return Courtyard.deck(p) if layer(p) == 0 else HEIGHTS[layer(p)]


static func point(p: Vector2, height: float = 0.0) -> Vector3:
	if below(p) or cellar(p):
		return Vector3(p.x, surface(p) + height, -p.y - VAULT_OFFSET)
	var floor_id := layer(p)
	return Vector3(p.x - STRIDE * floor_id, surface(p) + height, -p.y)


static func plan(v: Vector3) -> Vector2:
	if v.y < -5.0:
		return Vector2(v.x, -v.z - VAULT_OFFSET)
	var floor_id := 2 if v.y >= 14.0 else (1 if v.y >= 5.0 else 0)
	return Vector2(v.x + STRIDE * floor_id, -v.z)
