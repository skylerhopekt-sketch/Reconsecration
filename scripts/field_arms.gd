extends Node3D
## First-person arms. A shared glove mesh closes around each tool's actual
## handle. The bracer and rolled sleeve follow the moving wrist to the elbow.
const WRIST := Vector3(.037, -.003, .072)
const HIDE := Color("45291f")
const TWILL := Color("292d31")
const BRASS := Color("b78343")
const LEATHER := Color("241f1e")
const SKIN := Color("ae735c")
const DURATIONS := {
	"take": .39, "give": .49, "throw": .42, "push": .31, "pack": .52, "open": .41,
	"turn": .48, "strike": .43, "lift": .5, "set": .46
}

const FREE_ANGLE := Vector3(.15,-.47,.69)
var pickup := preload("res://scripts/hand_pickup.gd").new()
var _game
var _gear
var _left := MeshInstance3D.new()
var _right := MeshInstance3D.new()
var _left_arm := MeshInstance3D.new()
var _right_arm := MeshInstance3D.new()
var _action := ""
var _elapsed := 0.
var _lamp_touch := .44
var _switch := .32
var _selection := -1
var _scale := 1.
var _width := 1.
var _height := 1.
var _sway := 0.
var _bob := 0.


func bind(game, gear) -> void:
	_game = game
	_gear = gear
	name = "FieldArms"
	_right.name = "RightGlove"
	_left.name = "LeftGlove"
	_right_arm.name = "RightSleeve"
	_left_arm.name = "LeftSleeve"
	_right.mesh = _glove()
	_left.mesh = _right.mesh
	_right_arm.mesh = _sleeve()
	_left_arm.mesh = _right_arm.mesh
	for part: MeshInstance3D in [_left,_right,_left_arm,_right_arm]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.ignore_occlusion_culling = true
		part.material_override = gear._material
		add_child(part)


func lift(prop: MeshInstance3D, keep: bool, fruit: bool, branch: int, resumed: bool, kind := "") -> void:
	_action = ""
	pickup.begin(self,prop,keep,fruit,branch,resumed,kind)


func action(kind: String) -> void:
	if kind == "light":
		_lamp_touch = 0.
	elif DURATIONS.has(kind):
		pickup.stop(self)
		_action = kind
		_elapsed = 0.


func _glove() -> ArrayMesh:
	# The shaft and the fruit both sit at the grip origin. The heel of
	# the glove stays anchored to the wrist while the palm opens for fruit.
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var base := _fingers(0)
	var shapes := []
	for key: String in ["Grasp","Cup"]:
		mesh.add_blend_shape(key)
		var shape := _fingers(shapes.size()+1)
		for i in shape.size():
			if i not in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT]:
				shape[i] = null
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,shapes)
	return mesh


# A continuous, tapered surface down each digit keeps the joints closed
# during a blend. Cross sections are in millimetres, paired with sleeve
# or finger widths. All three shapes use the same ring and seam layout.
func _loft(rows: Array, bands: Dictionary, sides: int, nail_side := -1) -> PackedVector3Array:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var centers := PackedVector3Array()
	var end := rows.size()-1
	for row: Array in rows:
		centers.append(Vector3(row[0],row[1],row[2])*.001)
	for k in rows.size():
		var axis := centers[maxi(0,k-1)].direction_to(centers[mini(k+1,end)])
		var across := axis.cross(Vector3.UP).normalized()
		var side := axis.cross(across)
		for i in sides:
			var angle := TAU*i/sides
			var offset: Vector3 = across*rows[k][3]*cos(angle) + side*rows[k][4]*sin(angle)
			vertices.append(centers[k]+offset*.001)
	for k in rows.size():
		for i in sides:
			var ring := vertices[k*sides+(i+1)%sides]-vertices[k*sides+(i+sides-1)%sides]
			var along := vertices[mini(k+1,end)*sides+i]-vertices[maxi(0,k-1)*sides+i]
			normals.append(ring.cross(along).normalized())
	var band: Array = bands[0]
	var v := 0.
	for k in end:
		band = bands.get(k,band)
		_gear._finish(band[0],band[1])
		var v1 := v + centers[k].distance_to(centers[k+1])*3.8
		for i in sides:
			var j := (i+1)%sides
			var a := k*sides+i
			var b := k*sides+j
			var u := float(i)/sides
			var u1 := float(i+1)/sides
			var nail := k >= end-3 and k < end-1 and (i == nail_side or j == nail_side)
			if nail:
				_gear._finish(Color("cf917a"),0)
			_gear._point(vertices[a],normals[a],Vector2(u,v))
			_gear._point(vertices[b+sides],normals[b+sides],Vector2(u1,v1))
			_gear._point(vertices[b],normals[b],Vector2(u1,v))
			_gear._point(vertices[a],normals[a],Vector2(u,v))
			_gear._point(vertices[a+sides],normals[a+sides],Vector2(u,v1))
			_gear._point(vertices[b+sides],normals[b+sides],Vector2(u1,v1))
			if nail:
				_gear._finish(band[0],band[1])
		v = v1
	return vertices


func _fingers(posture: int) -> Array:
	_gear._start_mesh(1888)
	var cup := 1. if posture == 2 else 0.
	var tilt := 1. if posture == 1 else 0.
	# Broaden toward the knuckles. The thumb side sits above the pinky.
	var palm := _loft([[37,-3,89,23,26],[37,-3,75,29,35],[37,-2,62,29,38],
		[37+8*cup,-7*tilt,45,24,42],[37+22*cup,-14*tilt,23,21,46],
		[36+28*cup,-20*tilt,5,19,46],[35+26*cup,-24*tilt,-7,16,43],
		[34+25*cup,-26*tilt,-13,10,35],[34+25*cup,-27*tilt,-15,1,2]],
		{0:[LEATHER,2],2:[HIDE.darkened(.12),2],4:[LEATHER,2]},20)
	for i in 4:
		_seam(palm,i)
		_digit(posture,i)
	# The padded web from index knuckle to thumb wraps the near side.
	_loft([[34+27*cup,10,4,14,11],[32+26*cup,14,15+5*cup,17.5,16],
		[27+24*cup,18,24+8*cup,18.4,18],[21+19*cup,21,30+14*cup,18.4,18],
		[10+18*cup,24,34+18*cup,17,15],[5+12*cup,25,35+17*cup,10,10]],
		{0:[LEATHER,2]},12)
	# At rest the thumb follows the side of the palm. Its two exposed
	# phalanges bend back toward the index, leaving the web relaxed.
	# Keep the separate grips for the tool shaft and the back of the lemon.
	var thumb: Array = [
		[Vector3(24,23,45),Vector3(9,31,27),Vector3(2,37,3),Vector3(6,35,-17)],
		[Vector3(21,20,42),Vector3(-10,24,30),Vector3(-32,22,11),Vector3(-43,-3,-9)],
		[Vector3(28,24,54),Vector3(-5,30,49),Vector3(-33,26,37),Vector3(-49,18,11)]
	][posture]
	_phalanges(thumb,1.24,true)
	return _gear._surface.commit_to_arrays()


# Drape the leather reinforcements over the actual back of the glove.
# Use fractional indices into its 20-point rings to follow each knuckle.
func _seam(palm: PackedVector3Array, finger: int) -> void:
	var prev := PackedVector3Array()
	for k in range(2,7):
		var row := PackedVector3Array()
		var s := (finger-1.5)*lerpf(.75,1.65,(k-2)*.25)
		for j in range(-2,3):
			var t := 20.+s+j*.17
			var a := k*20+floori(t)%20
			var b := k*20+(floori(t)+1)%20
			var lift := -.0006 if absi(j)==2 or k==2 or k==6 else .0024-.0007*absf(j)
			row.append(palm[a].lerp(palm[b],t-floorf(t))+Vector3.RIGHT*lift)
		if k>2:
			for j in 4:
				_gear._finish(HIDE if j in [1,2] else LEATHER,2)
				_gear._face(prev[j],prev[j+1],row[j+1],row[j])
		prev = row


func _digit(posture: int, i: int) -> void:
	var y := 33.-22.*i
	var length: float = [1.,1.075,1.,.84][i]
	var size: float = [1.,1.03,.98,.86][i]
	var root := Vector3(36.,y,[-2.,-5.,-2.,3.][i])
	var bones: Array = [root]
	match posture:
		0:
			# The little finger flexes earlier than the index finger.
			var bend := .08+.085*i
			var spread := (1.5-i)*.09
			for segment: float in [34.,23.,19.]:
				var p: Vector3 = bones.back()
				bones.append(p+Vector3(-sin(bend),spread,-cos(bend))*length*segment)
				bend += .28+.05*i
		1:
			# Wrap the shaft obliquely. Each row follows the root knuckle,
			# two joints and the fingertip. The index reaches up the shaft,
			# the little finger tucks close and the tips turn back in.
			bones = [
				[Vector3(34,13,-12),Vector3(4,5,-32),Vector3(-21,2,-20),Vector3(-28,6,9)],
				[Vector3(37,-10,-10),Vector3(5,-19,-33),Vector3(-22,-21,-19),Vector3(-28,-16,11)],
				[Vector3(35,-30,-1),Vector3(13,-40,-30),Vector3(-15,-42,-25),Vector3(-29,-37,3)],
				[Vector3(32,-49,11),Vector3(22,-57,-22),Vector3(-2,-61,-28),Vector3(-25,-56,-10)]
			][i]
		2:
			# Thumb and pads meet opposite sides of a 43 mm radius lemon.
			# Follow its curvature on all three axes as the fingers close.
			bones[0] += Vector3.RIGHT*23.
			var arc := 79.*length/sqrt(54.*54.-y*y)
			var drift: float = [4.,-2.,-3.,-4.][i]
			for t: float in [.39,.73,1.]:
				var h := y+drift*t
				var radius: float = 55.-3.65*t + [0.,.6,0.,-1.6][i]
				var r := sqrt(radius*radius-h*h)
				bones.append(Vector3(r*cos(arc*t),h,-r*sin(arc*t)))
	_phalanges(bones,size)


func _phalanges(bones: Array, scale_factor: float, thumb := false) -> void:
	# Start inside the palm to round off the knuckle and thumb mound.
	var start: Vector3 = bones[0].lerp(WRIST*1000.,.28)
	var rows := [[start.x,start.y,start.z,14*scale_factor,13*scale_factor]]
	# Soft joints, a bound glove edge and rounded pads at the tips.
	for stop: Vector3 in [Vector3(0,14,12.3),Vector3(.33,12.7,11),
			Vector3(.62,11.5,10.4),Vector3(.69,12.1,10.9),Vector3(.77,11.9,10.6),
			Vector3(.80,10.,9.4),Vector3(1.,10.5,9.8),Vector3(1.28,9.4,9.1),
			Vector3(1.8,8.8,8.5),Vector3(2.,9.,8.7),Vector3(2.32,8.3,8.1),
			Vector3(2.63,8.3,8.0),Vector3(2.83,6.8,7.),Vector3(2.96,4.,4.8),
			Vector3(3.,.1,.1)]:
		var k := mini(floori(stop.x),2)
		var pos: Vector3 = bones[k].lerp(bones[k+1],stop.x-k)
		rows.append([pos.x,pos.y,pos.z,stop.y*scale_factor,stop.z*scale_factor])
	_loft(rows,{0:[LEATHER,2],2:[HIDE.darkened(.25),2],3:[HIDE,2],
		4:[Color("714838"),2],5:[LEATHER,2],6:[SKIN,0],
		7:[SKIN.darkened(.065),0],8:[SKIN,0],10:[SKIN.darkened(.055),0],
		11:[SKIN,0]},12,6 if thumb else 0)


func _sleeve() -> ArrayMesh:
	_gear._start_mesh(1889)
	# The fingerless gloves, double leather cuff and brass clasp follow
	# the field vestments in the Exorcist portrait.
	_loft([[0,0,6,35,33],[0,0,61,39,38],[0,0,79,40,39],
		[1,-1,106,44,41],[2,-1,144,50,46],[3,0,189,56,49]],
		{0:[SKIN,0],2:[SKIN.darkened(.07),0],3:[SKIN,0]},20)
	for j in 2:
		var start := Vector3.BACK*(j*.036)
		var r := .041+j*.003
		_gear._finish(HIDE,2)
		_gear._tube(start,start+Vector3.BACK*.035,r,r+.003,20)
		for end: float in [.004,.031]:
			_gear._finish(Color("886044"),2)
			var point := start+Vector3.BACK*end
			_gear._tube(point,point+Vector3.BACK*.0012,r+end*.1+.00055,r+end*.1+.00055,20,false)
	_gear._finish(LEATHER,2)
	_gear._block(Vector3(0,.044,.036),Vector3(.04,.008,.073),.004)
	_gear._finish(BRASS,3)
	_gear._block(Vector3(0,.049,.033),Vector3(.005,.003,.042),.001)
	_gear._block(Vector3(0,.0491,.024),Vector3(.025,.003,.005),.001)
	for z in [.009,.065]:
		for x in [-.013,.013]:
			var pin := Vector3(x,.045,z)
			_gear._tube(pin,pin+Vector3.UP*.005,.0027,.0024,8)
	# Taper the forearm into the gathered fabric. The folds turn as they
	# rise so the cuff has a distinct rolled edge from every viewing angle.
	_loft([[2,0,155,49,45],[2,0,158,55,52],[2,0,166,59,56],
		[2,1,177,60,57],[1,1,183,58,56],[1,2,187,63,61],
		[0,2,197,66,64],[-1,0,215,65,61],[-2,0,222,68,64],
		[-2,0,241,71,69],[0,-1,250,66,64],[0,-1,257,72,71],
		[1,-1,274,75,73],[1,-1,290,70,68],[0,0,299,75,71],
		[0,0,378,80,78],[0,0,430,84,81],[0,0,1080,89,91]],
		{0:[TWILL.darkened(.34),2],1:[TWILL.lightened(.05),2],3:[TWILL,2],
		4:[TWILL.darkened(.25),2],5:[TWILL.lightened(.04),2],7:[TWILL,2],
		9:[TWILL.darkened(.28),2],11:[TWILL,2],13:[Color("1c1e24"),2]},20)
	return _gear._surface.commit()


func _pose(left: bool, grip: Vector3, basis: Basis, curl: float, cup: float = 0., elbow_offset: Vector3 = Vector3.ZERO) -> void:
	var hand := _left if left else _right
	var arm := _left_arm if left else _right_arm
	var side := -1. if left else 1.
	hand.transform = Transform3D(basis*Basis.from_scale(Vector3(side,1,1)*_scale),grip)
	hand.set_blend_shape_value(0,clampf(curl,0.,1.-cup))
	hand.set_blend_shape_value(1,cup)
	var wrist := hand.transform*WRIST
	var elbow := Vector3(side*.456*_width,-.37*_height,.05)+elbow_offset
	var axis := wrist.direction_to(elbow)
	# Rotate the bracer with the back of the hand as the palm turns up.
	var dorsal := (basis.x*side).slide(axis)
	if dorsal.length_squared() < .01:
		dorsal = Vector3.UP
	var right := dorsal.cross(axis).normalized()
	var up := axis.cross(right)
	var length := maxf(_scale,wrist.distance_to(elbow))
	arm.transform = Transform3D(Basis(right*_scale,up*_scale,axis*length),wrist)


func animate(delta: float, width: float, field: float, sway: float, bob: float) -> void:
	if not _game:
		return
	_elapsed += delta
	_lamp_touch += delta
	_switch += delta
	if _elapsed >= float(DURATIONS.get(_action,0.)):
		_action = ""
	if _selection != _game.book.equipped:
		_switch = 0. if _selection >= 0 else .32
		_selection = _game.book.equipped
	_width = width
	_height = field
	_scale = minf(width,field)
	_sway = sway
	_bob = bob
	var lift := sin(PI*minf(_lamp_touch/.44,1.))
	if _gear._lantern.visible:
		var lamp: MeshInstance3D = _gear._lantern
		# Raise the handle before solving the wrist so the glove comes up with it.
		lamp.position.y -= .56 * field * (1. - smoothstep(0., .25, _lamp_touch))
		lamp.position += Vector3(.046*lift,.04*lift,0)*_scale
		lamp.rotation.z -= .19*lift
		_pose(true,lamp.transform*Vector3(.021,.186,0),lamp.basis.orthonormalized()*Basis(Vector3.BACK,-PI*.5),1.)
	else:
		var free := Vector3((-.353-.014*sway)*width,(-.288+.009*bob)*field,-.419)
		_pose(true,free,Basis.from_euler(Vector3(.13,.41,-.85)),.31)
	var phase := 1. if _action.is_empty() else _elapsed/float(DURATIONS[_action])
	var reach := smoothstep(0.,.39,phase)-smoothstep(.48,1.,phase)
	var lower := (1.-smoothstep(0.,.32,_switch))*.139
	if pickup.active():
		if _selection == _game.book.HAND and _game.robots.held < 0:
			pickup.advance(self,delta)
			return
		pickup.stop(self)
	if _game.robots.held >= 0:
		_robot(1.-smoothstep(.06,.5,_elapsed) if _action=="lift" else 0.)
	elif _action in ["open","turn","give","strike","set","take"]:
		# Briefly lower the selected instrument to free the right hand.
		_stow(reach)
		_bare(reach,phase,lower)
	elif _gear._tool.visible:
		_broom(lower)
	elif _gear._bell.visible:
		var bell: MeshInstance3D = _gear._bell
		bell.position.y -= lower*field
		_pose(false,bell.transform*(Vector3.UP*.018),bell.basis.orthonormalized(),1.)
	elif _game.roll.visible:
		var roll: MeshInstance3D = _game.roll
		roll.scale = Vector3.ONE*_scale
		roll.rotation = Vector3(-.32-reach*.54,-.15+reach*.4,.26-reach*.5)
		roll.position = Vector3((.309-.124*reach)*width,(-.33+.085*reach-lower+.006*bob)*field,-.54-.121*reach)
		_pose(false,roll.transform*Vector3(.036,.094,.019),roll.basis.orthonormalized(),.72)
	elif _game.workbench._held.visible:
		var sponge: MeshInstance3D = _game.workbench._sponge
		_pose(false,sponge.transform*Vector3(.025,.026,.048),Basis.from_euler(Vector3(.22,-.18,1.18)),.56)
	else:
		_bare(reach,phase,lower)


func _stow(reach: float) -> void:
	var tuck := Vector3(.095,-.31,0)*reach*_scale
	for part: MeshInstance3D in [_gear._bell,_gear._tool]:
		if part.visible:
			part.position += tuck
	if _game.roll.visible:
		_game.roll.position = Vector3(.309,-.33,-.54)+tuck


func _relaxed() -> Vector3:
	return Vector3(.344+.013*_sway,-.259+.012*_bob,-.421)


func free_position() -> Vector3:
	return _relaxed()*Vector3(_width,_height,1.)


func _bare(reach: float, phase: float, lower: float) -> void:
	if is_instance_valid(_game.carried) and _game.carried.visible:
		pickup.carry(self,_game.carried,reach,lower)
		return
	var grip := _relaxed()-Vector3.UP*lower
	var pose := FREE_ANGLE
	var curl := .31
	match _action:
		"take","lift":
			grip += Vector3(-.233,.137,-.27)*reach
			pose.z += reach*1.07
			curl = smoothstep(.27,.56,phase)*.75
		"push":
			grip += Vector3(-.238,.162,-.292)*reach
			pose.z += .8*reach
			curl -= .3*reach
		"throw":
			var flick := smoothstep(0.,.08,_elapsed)
			var follow := flick-smoothstep(.21,1.,phase)
			grip += Vector3(.006,-.007,-.099)*(1.-flick)+Vector3(-.257,.206,-.299)*follow
			pose.x -= .58*follow
			pose.z += follow-1.8*(1.-flick)
			curl = .5*(1.-flick)+.31*smoothstep(.61,1.,phase)
		"open","turn":
			grip += Vector3(-.216,.146,-.248)*reach
			pose.z += (1.33 if _action=="turn" else .55)*reach
			curl += reach*.59
		"strike":
			grip += Vector3(-.211,.081,-.265)*reach
			grip.y += .205*sin(minf(phase/.41,1.)*PI)
			curl = .96
		"give","set":
			grip += Vector3(-.189,.109 if _action=="give" else -.125,-.258)*reach
			pose.z -= 1.68*reach
			curl = .55-.52*reach
	grip *= Vector3(_width,_height,1.)
	_pose(false,grip,Basis.from_euler(pose),curl)


func _broom(lower: float) -> void:
	# Overhand grip. Keep the back of the hand above the pole, with the
	# fingers curling underneath and the heel turned toward the player.
	var tool: MeshInstance3D = _gear._tool
	tool.position.y -= lower*_height
	var thumb: Vector3 = _gear.SHAFT.normalized()
	var wrist := Vector3(.97,.25,0).slide(thumb).normalized()
	var hand := tool.basis.orthonormalized()*Basis(thumb.cross(wrist),thumb,wrist)
	var grip: Vector3 = tool.transform*_gear.broom_grip()
	# Let the elbow open on extension and tuck in as the rake comes home.
	var reach := smoothstep(.45,.71,-grip.z)
	var elbow := Vector3(.06+.058*reach,.03+.03*reach,-.103-.103*reach)
	_pose(false,grip,hand,1.,0.,elbow*_scale)


func _robot(reach: float) -> void:
	var unit: MeshInstance3D = _game.robots.carried
	unit.scale = Vector3.ONE*.62*_scale
	unit.rotation = Vector3(.27,.15*_sway,-.08)
	unit.position = Vector3((.265+.006*_sway)*_width,(-.273-.153*reach+.008*_bob)*_height,-.55-.13*reach)
	_pose(false,unit.transform*Vector3(.144,.002,.064),Basis.from_euler(Vector3(-.26,-.39,-1.25)),.43)
