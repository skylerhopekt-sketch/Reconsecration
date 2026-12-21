extends RefCounted
## Each storey occupies a separate strip of the shared navigation grid.
## Physics and rendering use the stacked world. Save data uses plan coordinates.

const STRIDE := 80.0
const HEIGHTS := [0.0, 5.6, 15.6]
const STOPS := [Vector2(-7.5, -9), Vector2(70, -6.35), Vector2(150, -6.35)]
const NAMES := ["Ground floor", "Second floor", "Nave roof"]
const GROUND_ROOMS := 16


static func layer(p: Vector2) -> int:
	return clampi(roundi(p.x / STRIDE), 0, 2)


static func surface(p: Vector2) -> float:
	return HEIGHTS[layer(p)]


static func point(p: Vector2, height: float = 0.0) -> Vector3:
	var floor_id := layer(p)
	return Vector3(p.x - STRIDE * floor_id, HEIGHTS[floor_id] + height, -p.y)


static func plan(v: Vector3) -> Vector2:
	var floor_id := 2 if v.y >= 14.0 else (1 if v.y >= 5.0 else 0)
	return Vector2(v.x + STRIDE * floor_id, -v.z)
