extends RefCounted

# Keep IDs in the order of the sites in repairs.gd.
const PART_IDS := [
	0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2,
	0, 0, 0, 0, 0, 0, 0, 0, # Passage mirrors
	0, 0, 0, 0,             # Transoms and looking glasses
	0, 0, 0, 0, 0, 0,       # Boarded windows
	1, 1, 1, 1,             # Burial walks
	2, 2,                   # Archive and music room floors
]
const COUNTS := [22, 8, 6]
