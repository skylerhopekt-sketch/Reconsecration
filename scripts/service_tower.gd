extends Node3D
## A load-bearing west stair tower adapted to take the iron cage. Coordinates
## are local to the shaft. All three portals face east, towards the nave.
const Levels := preload("res://scripts/levels.gd")
const Roof := preload("res://scripts/roof.gd")
const SPRING := 3.15
const HEAD := 20.63
const STONE := ["limestone", "limestone", "stone2", "stone3"]
# Use the roof's stone, metal and glass batching without building another deck.
var _work := Roof.new()


func setup(game) -> void:
	name = "WestServiceTower"
	position = game.lift.CENTER
	add_child(_work)
	_work.name = "Ashlar"
	_work._rng.seed = 1871
	_shell()
	_passage()
	_crown()
	_work._commit()


func _solid(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var part := CollisionShape3D.new()
	part.shape = BoxShape3D.new()
	part.shape.size = size
	body.position = at
	body.add_child(part)
	add_child(body)


func _stone(key: String, at: Vector3, size: Vector3) -> void:
	_work._box(key, at, size)
	_solid(at, size)


func _shell() -> void:
	# The rear face stops just short of the gallery gable. Leave the cage,
	# its travelling gate and all three landing thresholds free.
	_stone("stone2", Vector3(0,HEAD*.5,-1.615), Vector3(3.6,HEAD,.11))
	_stone("stone2", Vector3(0,HEAD*.5,1.68), Vector3(3.6,HEAD,.24))
	_stone("stone3", Vector3(-1.68,HEAD*.5,0), Vector3(.24,HEAD,3.12))
	for s: int in [-1,1]:
		_stone("stone3", Vector3(1.68,HEAD*.5,s*1.495), Vector3(.24,HEAD,.13))
	for deck in Levels.HEIGHTS.size():
		var bottom: float = Levels.HEIGHTS[deck] + SPRING
		# Seat the gallery and roof tiles above the lintel to keep their
		# finished faces clear of the stonework at both thresholds.
		var top: float = Levels.HEIGHTS[deck+1] - .012 if deck < 2 else HEAD
		_stone("stone2",Vector3(1.68,(top+bottom)*.5,0),Vector3(.24,top-bottom,2.86))
		_portal(Levels.HEIGHTS[deck])
	# The face visible from the courtyard is laid in alternating half courses.
	var row := HEAD / 48
	for j in 48:
		for i in range(-(j%2),4):
			var left := maxf(-1.8, -.9*2 + .9*i + .45*(j%2))
			var right := minf(1.8, -.9 + .9*i + .45*(j%2))
			_work._box(STONE[(j*3+i+1)%4],Vector3((left+right)*.5,(j+.5)*row,1.818),
					Vector3(right-left-.01,row-.009,.047))
	for s: int in [-1,1]:
		for k in [[0,5.56,.49],[5.56,10.82,.42],[10.82,15.55,.37],[15.55,HEAD,.32]]:
			var h: float = k[1] - k[0]
			var foot := Vector3(1.525*s, k[0], 1.94)
			_work._box("limestone",foot+Vector3.UP*h*.5,Vector3(k[2],h+.01,.28+.23*k[2]))
			_work._box("stone3",foot+Vector3.UP*(h-.23),Vector3(k[2]+.09,.17,.54))
		for h in [.97,6.27,11.42,16.03]:
			_lancet(Vector3(s*.55,h,1.852))
	for h in [.34,5.34,10.58,15.36,20.51]:
		# String courses wrap the buttresses without crossing the gates.
		_work._box("stone3", Vector3(-.05,h,1.917),Vector3(3.79,.21,.32))
		_work._box("limestone", Vector3(-.08,h+.12,1.937),Vector3(3.865,.084,.343))
		_work._box("stone3", Vector3(-1.86,h,.079),Vector3(.21,.211,3.485))
		if h > 1.0:
			_work._box("stone3", Vector3(1.857,h,.117),Vector3(.19,.201,3.49))


func _arc(base: Vector3, span: Vector3, radius: float, rise: float, trim: float, finish: String) -> void:
	# Each arch is a pair of circular arcs meeting at a point.
	var r := (radius*radius + rise*rise) / (2.0*radius)
	var sweep := acos(1.0-radius/r)
	for s: int in [-1,1]:
		var p := base + span * (s * radius)
		for i in range(1,11):
			var angle := sweep * i * .1
			var q := base + span * (s*(radius + r*(cos(angle)-1.0))) + Vector3.UP * (r*sin(angle))
			_work._beam(finish,p,q,trim+.003*(i%2)+.001*s)
			p = q


func _lancet(foot: Vector3) -> void:
	# Recessed iron louvres under stepped limestone hoods.
	const HEIGHT := 2.17
	var spring := foot + Vector3.UP*HEIGHT
	_work._box("black",foot+Vector3.UP*HEIGHT*.5,Vector3(.78,HEIGHT-.009,.079))
	for i in 16:
		var p := foot + Vector3(0,.087+i*.136,.064)
		var tilt := Basis(Vector3.RIGHT,.42)
		_work._queue("iron","block",Transform3D(tilt*Basis.from_scale(Vector3(.767,.047,.144)),p))
	for s: int in [-1,1]:
		_work._box("stone3",foot+Vector3(.431*s,HEIGHT*.5,.058),Vector3(.105,HEIGHT,.134))
		_work._box("limestone",foot+Vector3(.491*s,HEIGHT*.5,.048),Vector3(.043,HEIGHT+.009,.188))
	_arc(spring+Vector3.BACK*.058,Vector3.RIGHT,.431,.88,.105,"stone3")
	_arc(spring+Vector3.BACK*.093,Vector3.RIGHT,.491,.966,.043,"limestone")
	_work._box("stone2",foot+Vector3(0,-.04,.067),Vector3(1.073,.132,.257))
	_work._box("bronze",spring+Vector3(0,.295,.042),Vector3(.292,.292,.06),"block",PI*.25)
	_work._box("amber",spring+Vector3(0,.295,.079),Vector3(.161,.161,.03),"block",PI*.25)


func _portal(y: float) -> void:
	var base := Vector3(1.841,y,0)
	for s: int in [-1,1]:
		var foot := base + Vector3.BACK * (1.49*s)
		_work._box("limestone",foot+Vector3.UP*SPRING*.5,Vector3(.142,SPRING+.009,.155))
		_work._box("stone3",foot+Vector3(.072,1.56,.045*s),Vector3(.136,3.12,.108),"ring")
		for h in [.184,2.95,3.095]:
			_work._box("stone3",foot+Vector3(.03,h,0),Vector3(.279,.11,.241))
	var spring := base + Vector3.UP*SPRING
	_work._box("stone3",spring+Vector3(-.041,.085,0),Vector3(.273,.208,2.886))
	_work._box("brass",spring+Vector3(.1,.039,0),Vector3(.024,.025,2.788))
	_arc(spring,Vector3.BACK,1.49,1.585,.154,"limestone")
	_arc(spring+Vector3.RIGHT*.052,Vector3.BACK,1.374,1.467,.091,"stone3")
	# The brass chevrons repeat the motif on the working iron grilles.
	for s: int in [-1,1]:
		for dy in [-.14,.14]:
			_work._beam("bronze",spring+Vector3(.007,.517+dy,.444*s),spring+Vector3(.007,.82+dy,0),.071+.002*s)
	_work._box("stone3",spring+Vector3(.066,1.582,0),Vector3(.205,.273,.273))


func _passage() -> void:
	# The passage roof is also the bed of the open choir landing above.
	_stone("stone2",Vector3(4.02,5.222,0),Vector3(4.448,.154,3.55))
	for s: int in [-1,1]:
		_work._box("stone2",Vector3(4.02,2.58,s*1.635),Vector3(4.44,5.16,.299))
		_solid(Vector3(4.02,2.6,s*1.61),Vector3(4.44,5.2,.38))
		for course in [[.21,.4,.156],[.48,.093,.179],[2.97,.14,.15],[3.076,.06,.17],[4.925,.43,.182]]:
			_work._box("stone3",Vector3(4.02,course[0],1.525*s),Vector3(4.431,course[1],course[2]))
		var foot := Vector3(4.02,0,1.453*s)
		_work._box("limestone",foot+Vector3.UP*1.56,Vector3(.25,3.12,.171),"ring")
		for h in [.15,.34,2.95,3.09]:
			_work._box("stone3",foot+Vector3.UP*h,Vector3(.35,.136,.235))
		_sconce(foot+Vector3(0,2.036,-s*.212),s)
	_arc(Vector3(4.02,3.14,0),Vector3.BACK,1.451,1.779,.19,"stone3")
	_arc(Vector3(4.02,3.14,0),Vector3.BACK,1.337,1.652,.087,"limestone")
	# Slate margins and brass running strips surround the marble tiles.
	for i in 6:
		for j in [-2,-1,0,1,2]:
			var tile := "slate" if absi(j)==2 else ("stone3" if (i+j)%2 else "marble")
			_work._box(tile,Vector3(2.17+i*.74,-.038,j*.596),Vector3(.735,.083,.591))
	for s: int in [-1,1]:
		_work._box("brass",Vector3(4.02,.005,s*.894),Vector3(4.43,.005,.028))
		_work._box("brass",Vector3(4.02,.005,s*.975),Vector3(4.43,.005,.011))
	# The uppermost ranks of the court fence lie against this outer wall.
	for x in [2.28,4.07,5.86]:
		_work._box("limestone",Vector3(x,2.65,1.791),Vector3(.291,5.294,.136))
		_work._box("stone3",Vector3(x,5.017,1.827),Vector3(.398,.379,.191))
	_work._box("stone3",Vector3(4.02,5.199,1.821),Vector3(4.423,.189,.247))


func _sconce(p: Vector3, side: int) -> void:
	_work._box("iron",p+Vector3(0,-.275,side*.15),Vector3(.067,.069,.387))
	_work._box("amber",p,Vector3(.185,.441,.185))
	for s: int in [-1,1]:
		_work._box("bronze",p+Vector3.UP*(.253*s),Vector3(.277,.089,.277))
		for t: int in [-1,1]:
			_work._box("iron",p+Vector3(.095*s,0,.095*t),Vector3(.023,.433,.023))
	_work._box("bronze",p+Vector3.UP*.36,Vector3(.248,.146,.248),"spire")
	_work._glow(p+Vector3(0,.048,-side*.196),Color("ffb669"),1.31,3.65)


func _crown() -> void:
	_work._box("stone2",Vector3(0,HEAD,0),Vector3(3.84,.28,3.84))
	_work._box("slate",Vector3(0,HEAD+.17,0),Vector3(3.97,.115,3.97))
	var roof := CylinderMesh.new()
	roof.radial_segments = 4
	roof.rings = 0
	roof.height = 2.45
	roof.bottom_radius = 2.77
	roof.top_radius = .11
	var slope := MeshInstance3D.new()
	slope.mesh = roof
	slope.material_override = _work._finish("slate")
	slope.position = Vector3.UP*(HEAD+1.43)
	slope.rotation.y = PI*.25
	add_child(slope)
	for s: int in [-1,1]:
		for t: int in [-1,1]:
			_work._beam("bronze",Vector3(1.957*s,HEAD+.237,1.957*t),Vector3(.072*s,HEAD+2.678,.072*t),.047)
	_work._box("brass",Vector3.UP*(HEAD+3.02),Vector3(.071,.911,.071))
	_work._box("brass",Vector3.UP*(HEAD+3.192),Vector3(.486,.073,.073))
