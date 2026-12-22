extends RefCounted
## Burial galleries in world X/Z. Debris and navigation use a separate
## northing strip so that nothing can drift onto the graveyard overhead.
const OFFSET := preload("res://scripts/levels.gd").VAULT_OFFSET
const LONG_WALL := 30.3
const JOIN := 10.1
const NORTH := 45.0
const SOUTH := 62.5
const WINGS := ["Burial chapel", "Ossuary", "Cistern"]

# Both breaks in the old side walls remain open. The four banks leave a
# cross aisle in the ossuary. The two pump beds flank the sunken catch basin.
const DIVIDERS := [Rect2(-10.5,49.5,.4,9.5), Rect2(10.1,49.5,.4,9.5)]
const TOMBS := [Rect2(-26.4,49.5,3.7,3.1), Rect2(-17.7,49.5,3.7,3.1),
	Rect2(-26.4,55.5,3.7,3.1), Rect2(-17.7,55.5,3.7,3.1)]
const PUMPS := [Rect2(13.7,50.5,1.2,6.5), Rect2(25.5,50.5,1.2,6.5)]
const BASIN := Rect2(17.7,49.4,5.,8.7)
const BANKS := [Rect2(-6.9,49.5,3.65,9.), Rect2(3.25,49.5,3.65,9.)]
const TOMB := Rect2(-.83,52.45,1.66,3.1)
const WEST_TOMB := Rect2(-30.3,52.495,.8,2.49)

# Six deposits per wing, in the same (east, north) convention as the temple.
const SITES := [
	Vector2(-6.8,-47.1), Vector2(5.8,-47.2), Vector2(-8.5,-54.1),
	Vector2(8.5,-53.3), Vector2(-3.4,-60.6), Vector2(3.4,-60.6),
	Vector2(-15.9,-47.2), Vector2(-24.6,-47.3), Vector2(-28.3,-54.1),
	Vector2(-20.2,-54.0), Vector2(-12.2,-54.1), Vector2(-21.5,-60.6),
	Vector2(13.6,-47.1), Vector2(21.0,-47.1), Vector2(28.5,-50.9),
	Vector2(12.1,-54.5), Vector2(24.2,-55.4), Vector2(19.6,-60.4)
]


static func zone(p: Vector2) -> int:
	return 1 if p.x < -JOIN else (2 if p.x > JOIN else 0)


# The west wall used to be flat. Shift old drops clear of the new bed.
static func saved_point(p: Vector2) -> Vector2:
	if p.x >= -LONG_WALL+.56 and WEST_TOMB.grow(.46).has_point(Vector2(p.x,-p.y-OFFSET)):
		return p + Vector2.RIGHT*.8
	return p


static func clear(p: Vector2) -> bool:
	var at := Vector2(p.x, -p.y - OFFSET)
	var x := absf(at.x)
	# Only the two original stairs run beyond the north wall.
	if at.y < NORTH + .42:
		return at.y >= 36.66 and x > 7.48 and x < 9.52
	if at.y > SOUTH - .42 or x > LONG_WALL - .56:
		return false
	for wall: Rect2 in DIVIDERS:
		if wall.grow(.56).has_point(at):
			return false
	match zone(p):
		1:
			if WEST_TOMB.grow(.46).has_point(at):
				return false
			for bank: Rect2 in TOMBS:
				if bank.grow(.56).has_point(at):
					return false
		2:
			for bed: Rect2 in PUMPS:
				if bed.grow(.57).has_point(at):
					return false
			if BASIN.grow(.46).has_point(at):
				return false
		_:
			for bank: Rect2 in BANKS:
				if bank.grow(.58).has_point(at):
					return false
			if TOMB.grow(.44).has_point(at):
				return false
	return true
