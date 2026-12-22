extends RefCounted
## Ledger IDs by room, in west, east, north, south order. The passages
## open onto the nave and parlors at either end. Each shared partition
## has two finishes, one belonging to the occupants on each side.
enum { WEST, EAST, NORTH, SOUTH }
const FACES := {
	0: [2, 3, 34, 35],
	1: [-1, -1, 24, 36],
	2: [37, 25, 38, 39],
	3: [40, 26, 41, 42],
	4: [43, 27, 44, 45],
	5: [46, 28, 47, 48],
	6: [-1, -1, 49, 29],
	7: [50, 30, 51, 52],
	8: [53, 54, 55, 31],
	9: [56, 57, 32, 58],
	10: [59, 33, 60, 61],
	16: [62, 18, 63, 64],
	17: [65, 66, 67, 20],
}
const CHOIR_SCREEN := -14.
const SCREEN_WEST := 68
const SCREEN_EAST := 69


static func target(room: int, hit: Vector3, normal: Vector3) -> int:
	if room == 15:
		room = 0 # The chancel shares the nave walls.
	if not FACES.has(room):
		return -1
	var side: int
	if absf(normal.x) > .99:
		if room == 16 and absf(hit.x - CHOIR_SCREEN) < .25:
			return SCREEN_WEST if normal.x < 0 else SCREEN_EAST
		side = WEST if normal.x > 0 else EAST
	else:
		side = NORTH if normal.z > 0 else SOUTH
	return FACES[room][side]
