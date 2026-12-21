extends RefCounted
## Stable compartment numbers, separate from the names and models that
## decorate them. Each key is in a room reachable before its lock.
const BINS := 36
const CAPACITY := 8
const ORDER := [2, 0, 1, 3, 6, 4, 5, 7]
const DESTINATIONS := [3, 4, 2, 5, 10, 8, 7, 9]
const FIRST := [0, 3, 6, 9, 12, 15, 16, 19, 22, 25, 26, 29, 30, 31, 32, 33, BINS]
# Council, archive, vestry, laundry, drawing room, baptistry, music, bell.
const KEYS := [1, 8, 9, 13, 15, 21, 27, 22]
const CLUES := [
	"Try the oak dresser beside the last pew before the West Gallery.",
	"The council kept its records under the meeting papers.",
	"The archivist left the next key among the files.",
	"Look where the vestments were folded away.",
	"The laundry chest still smells of lye.",
	"Someone hid a key under the drawing room linens.",
	"Look for dry storage by the baptismal font.",
	"The last key lies among the old sheet music."
]
# Preserve the distinctive debris scenes around all 25 rare finds.
const FIND_SITES := [0, 4, 8, 13, 17, 19, 22, 27, 30, 34, 39, 43, 46, 48, 52, 56, 64, 66, 70, 74, 80, 85, 88, 92, 95]


static func first(area: int) -> int:
	return FIRST[area]


static func count(area: int) -> int:
	return FIRST[area + 1] - FIRST[area]


static func room(bin: int) -> int:
	for i in range(16):
		if bin >= FIRST[i] and bin < FIRST[i + 1]:
			return i
	return -1


static func room_for_door(door: int) -> int:
	return DESTINATIONS[door] if door >= 0 and door < 8 else -1


static func door_for_room(area: int) -> int:
	return DESTINATIONS.find(area)


static func key_in(bin: int) -> int:
	var index := KEYS.find(bin)
	return ORDER[index] if index >= 0 else -1


static func seed(bin: int, rooms: Array) -> Array[Vector2i]:
	# Move a portion of each area's existing stock into its furniture.
	# High slots leave the hand-placed anchor of each floor group in place.
	var area := room(bin)
	var result: Array[Vector2i] = []
	if area < 0 or bin in [5, 17, 26, 34]:
		return result
	var offset := bin - first(area)
	var limit := 4 + ((bin * 5 + 3) % 4)
	var number := 0
	for slot in range(int(rooms[area]["units"]) - 1, 1, -1):
		for local: int in [2, 5, 1, 3, 0, 4]:
			var pile := area * 6 + local
			if pile in FIND_SITES:
				continue
			if number % count(area) == offset:
				result.append(Vector2i(pile, slot))
				if result.size() >= limit:
					return result
			number += 1
	return result
