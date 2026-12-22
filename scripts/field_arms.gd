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


func action(kind: String) -> void:
	if kind == "light":
		_lamp_touch = 0.
	elif DURATIONS.has(kind):
		_action = kind
		_elapsed = 0.


func _glove() -> ArrayMesh:
	# Only the finger joints change pose. Both shapes have matching vertex
	# order and share all of the leather, cloth and metal texture coordinates.
	var mesh := ArrayMesh.new()
	mesh.add_blend_shape("Grasp")
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var open := _fingers(false)
	var closed := _fingers(true)
	for i in closed.size():
		if i not in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT]:
			closed[i] = null
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,open,[closed])
	return mesh


func _fingers(closed: bool) -> Array:
	_gear._start_mesh(1888)
	_gear._finish(LEATHER,2)
	_gear._block(Vector3(.035,0,.023),Vector3(.048,.092,.085),.018)
	_gear._tube(WRIST,Vector3(.033,0,.025),.037,.039,16)
	_gear._finish(TWILL.lightened(.042),2)
	_gear._block(Vector3(.056,0,.024),Vector3(.016,.073,.069),.007)
	for i in 4:
		var y := .033-i*.022
		var length: float = [1.,1.07,.99,.83][i]
		var digit := Vector3(.036,y,-.012)
		var middle := digit+Vector3(-.013,0,-.026)*length
		var last := middle+Vector3(-.012,(1.5-i)*.003,-.024)*length
		var tip := last+Vector3(-.014,0,-.018)*length
		if closed:
			middle = digit+Vector3(-.018,0,-.018)*length
			last = middle+Vector3(-.033,0,.003)*length
			tip = last+Vector3(-.011,0,.025)*length
		_gear._finish(LEATHER,2)
		_gear._tube(digit+Vector3.BACK*.012,middle,.014,.011,12)
		_gear._finish(HIDE.darkened(.28),2)
		_gear._block(digit+Vector3.RIGHT*.017,Vector3(.022,.019,.032),.008)
		_gear._tube(middle.lerp(digit,.17),middle.lerp(last,.17),.0118,.011,10)
		_gear._finish(SKIN,0)
		_gear._tube(middle.lerp(last,.09),last,.0105,.009,12)
		_gear._tube(last.lerp(middle,.16),tip,.0095,.007,12)
		_gear._tube(tip,tip+last.direction_to(tip)*.004,.007,.0042,12)
	var knuckle := Vector3(-.017,.049,.033)
	var thumb := Vector3(-.042,.049,.007)
	if closed:
		knuckle = Vector3(-.011,.039,.024)
		thumb = Vector3(-.033,.023,-.005)
	_gear._finish(HIDE,2)
	_gear._tube(Vector3(.031,.023,.048),knuckle,.023,.014,14)
	_gear._finish(SKIN,0)
	_gear._tube(knuckle.lerp(Vector3(.031,.023,.048),.14),thumb,.013,.0105,14)
	_gear._tube(thumb,thumb+knuckle.direction_to(thumb)*.005,.0105,.004,12)
	return _gear._surface.commit_to_arrays()


func _sleeve() -> ArrayMesh:
	_gear._start_mesh(1889)
	# The fingerless gloves, double leather cuff and brass clasp follow
	# the field vestments in the Exorcist portrait.
	_gear._finish(SKIN,0)
	_gear._tube(Vector3.BACK*.006,Vector3.BACK*.237,.035,.062,18)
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
	# Rolled cuffs and the heavy under-sleeve disappear below the frame.
	for i in 5:
		_gear._finish(TWILL.lightened(.013*(i%3)),2)
		var hem := Vector3.BACK*(.155+i*.024)
		_gear._tube(hem,hem+Vector3.BACK*.008,.055+i*.004,.062+i*.004,16)
		_gear._tube(hem+Vector3.BACK*.008,hem+Vector3.BACK*.029,.062+i*.004,.059+i*.004,16)
	_gear._finish(Color("1c1e24"),2)
	_gear._tube(Vector3.BACK*.263,Vector3.BACK*.422,.074,.084,18)
	_gear._finish(TWILL,2)
	_gear._tube(Vector3.BACK*.298,Vector3.BACK*.346,.078,.081,18)
	_gear._finish(Color("1c1e24"),2)
	_gear._tube(Vector3.BACK*.411,Vector3.BACK*1.08,.084,.093,18)
	return _gear._surface.commit()


func _pose(left: bool, grip: Vector3, basis: Basis, curl: float) -> void:
	var hand := _left if left else _right
	var arm := _left_arm if left else _right_arm
	var side := -1. if left else 1.
	hand.transform = Transform3D(basis*Basis.from_scale(Vector3(side,1,1)*_scale),grip)
	hand.set_blend_shape_value(0,clampf(curl,0.,1.))
	var wrist := hand.transform*WRIST
	var elbow := Vector3(side*.456*_width,-.37*_height,.05)
	var axis := wrist.direction_to(elbow)
	var right := Vector3.UP.cross(axis).normalized()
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
		lamp.position += Vector3(.046*lift,.04*lift,0)*_scale
		lamp.rotation.z -= .19*lift
		_pose(true,lamp.transform*(Vector3.UP*.186),lamp.basis.orthonormalized()*Basis(Vector3.BACK,-PI*.5),1.)
	else:
		var free := Vector3((-.353-.014*sway)*width,(-.288+.009*bob)*field,-.419)
		_pose(true,free,Basis.from_euler(Vector3(.1,.49,-.69)),.31)
	var phase := 1. if _action.is_empty() else _elapsed/float(DURATIONS[_action])
	var reach := smoothstep(0.,.39,phase)-smoothstep(.48,1.,phase)
	var lower := (1.-smoothstep(0.,.32,_switch))*.139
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
		_pose(false,bell.position,bell.basis.orthonormalized(),1.)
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


func _bare(reach: float, phase: float, lower: float) -> void:
	var grip := Vector3(.344+.013*_sway,-.259+.012*_bob-lower,-.421)
	var pose := Vector3(.15,-.47,.69)
	var curl := .31
	var carrying: bool = is_instance_valid(_game.carried) and _game.carried.visible
	if carrying:
		var prop: MeshInstance3D = _game.carried
		grip = Vector3(.35,-.266,-.52)
		pose = Vector3(-.27,-.21,-1.11)
		curl = .5
		if not _game.flight_tween.is_running():
			var center := Vector3(.32*_width,-.221*_height,-.555)
			prop.position = center-prop.basis*prop.get_aabb().get_center()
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
	# Aim the shaft through the moving grip. Slide the hand along the ash
	# handle during the long push, while the head drives the contact sweep.
	var tool: MeshInstance3D = _gear._tool
	var stroke := sin(PI*_gear._cycle)
	tool.position.y -= lower*_height
	var target := Vector3((.447-.165*stroke+.009*_sway)*_width,
		(-.181-.057*stroke+.009*_bob-lower)*_height,-.51-.138*stroke)
	var start := tool.transform*Vector3(0,.014,.017)
	var current: Vector3 = (tool.basis*_gear.SHAFT).normalized()
	var axis := start.direction_to(target)
	tool.basis = Basis(Quaternion(current,axis))*tool.basis
	start = tool.transform*Vector3(0,.014,.017)
	var grip := start+axis*minf(1.43,start.distance_to(target))
	var toward := Vector3(.94,-.38,.28).slide(axis).normalized()
	_pose(false,grip,Basis(axis.cross(toward),axis,toward),1.)


func _robot(reach: float) -> void:
	var unit: MeshInstance3D = _game.robots.carried
	unit.scale = Vector3.ONE*.62*_scale
	unit.rotation = Vector3(.27,.15*_sway,-.08)
	unit.position = Vector3((.265+.006*_sway)*_width,(-.273-.153*reach+.008*_bob)*_height,-.55-.13*reach)
	_pose(false,unit.transform*Vector3(.144,.002,.064),Basis.from_euler(Vector3(-.26,-.39,-1.25)),.43)
