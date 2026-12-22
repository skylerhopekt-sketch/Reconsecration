extends RefCounted
## First-person reach. The world item keeps its bearing until the palm
## arrives, then the wrist carries both the fingers and their contents.

const CONTACT := .245
const RELEASE := .355
const END := .67
const STOW := .84
# Palm up, little finger below the index, forearm approaching from the right.
const CUP_ROLL := -1.38
var _prop: MeshInstance3D
var _start: Transform3D
var _initial_grasp := 0.
var _initial_cup := 0.
var _source: Transform3D
var _contact: Vector3
var _relative: Transform3D
var _time := 0.
var _fruit := false
var _branch := -1
var _keep := false
var _attached := false
var _stowing := false


func active() -> bool:
	return is_instance_valid(_prop)


func _palm() -> Basis:
	return Basis(Vector3.UP,.81)*Basis(Vector3.RIGHT,.78)*Basis(Vector3.BACK,CUP_ROLL)


func begin(arms, prop: MeshInstance3D, keep: bool, fruit: bool, branch: int, resumed: bool) -> void:
	stop(arms)
	_keep = keep
	_stowing = false
	_prop = prop
	_fruit = fruit
	_branch = branch
	_source = prop.global_transform
	_start = arms._right.transform.orthonormalized()
	_initial_grasp = arms._right.get_blend_shape_value(0)
	_initial_cup = arms._right.get_blend_shape_value(1)
	_time = END if resumed else 0.
	_attached = resumed
	_contact = Vector3(0,0,-.70)
	if branch >= 0:
		arms._game.orchard.plucking = branch
	# The stem and leaf skew the mesh bounds. Use the centre of the rind.
	var bounds := prop.get_aabb()
	var centre := Vector3.ZERO if fruit else bounds.get_center()
	var size := Vector3(.525,.445,.525) if fruit else Vector3.ONE*(.16/maxf(.12,bounds.size.length()))
	var rotation := Basis.from_euler(Vector3(.04,-.68,-.17)) if fruit else Basis.from_euler(Vector3(.14,-.66,-.26))
	var local := _palm().inverse()*rotation*Basis.from_scale(size)
	_relative = Transform3D(local,-(local*centre))
	if resumed:
		carry(arms,prop)


# RMB can arrive during the reach. Complete that reach into the bag or,
# if the player is already carrying, tuck from the current grip.
func stow(arms, prop: MeshInstance3D) -> void:
	if active() and _time < .43:
		_keep = false
		return
	_release(arms)
	_prop = prop
	_keep = false
	_stowing = true
	_attached = true
	_time = .43


func _release(arms) -> void:
	if _branch >= 0:
		arms._game.orchard.plucking = -1
		arms._game.orchard.refresh()
		_branch = -1


func stop(arms) -> void:
	_release(arms)
	if active() and not _keep:
		_prop.hide()
		_prop.queue_free()
	_prop = null


func _rest(arms) -> Vector3:
	return Vector3((.264+.009*arms._sway)*arms._width,(-.178+.009*arms._bob)*arms._height,-.493)


func _rest_basis(arms) -> Basis:
	return Basis.from_euler(Vector3(.61,.70+.04*arms._sway,-1.30+.03*arms._bob))


func _hold(arms, prop: MeshInstance3D) -> void:
	if _fruit:
		# Match the glove's depth range so the fingers behind the rind
		# actually disappear behind it in the first-person camera.
		prop.material_override = arms._gear._material
	prop.transform = arms._right.transform*_relative


func carry(arms, prop: MeshInstance3D) -> void:
	arms._pose(false,_rest(arms),_rest_basis(arms),0.,1.)
	_hold(arms,prop)


func advance(arms, delta: float) -> void:
	_time += delta*(1. if _fruit else 1.62)
	var t := _time
	var scale: float = arms._scale
	var palm := _palm()
	if not _attached:
		# Project the contact point onto the reach of the arm. Keep the
		# original screen position even for a lemon on a distant branch.
		var source: Transform3D = arms._game.eyes.global_transform.affine_inverse()*_source
		var centre := source.origin if _fruit else source*_prop.get_aabb().get_center()
		if centre.z < -.08:
			_contact = centre*(.70/-centre.z)
			_contact.x = clampf(_contact.x,-.34,.38)
			_contact.y = clampf(_contact.y,-.28,.30)
		var approach := smoothstep(0.,CONTACT,t)
		var open := smoothstep(0.,.135,t)
		var close := smoothstep(.142,CONTACT,t)
		var grip := _start.origin.lerp(_contact,approach)
		grip += Vector3(.025,-.074,.015)*sin(PI*approach)*scale
		var basis := _start.basis.slerp(palm,approach)
		arms._pose(false,grip,basis,_initial_grasp*(1.-open),_initial_cup*(1.-open)+close)
		if _fruit and close > 0.:
			_prop.material_override = arms._gear._material
		_prop.transform = source.interpolate_with(Transform3D(palm*scale,_contact)*_relative,close)
		_attached = t >= CONTACT
		if not _attached:
			return
	if t >= RELEASE:
		_release(arms)
	var twist := smoothstep(CONTACT,RELEASE,t)-smoothstep(RELEASE,.58,t)
	var draw := smoothstep(.30,END,t)
	var grip := _contact.lerp(_rest(arms),draw)
	grip += (Vector3(.011,-.027,.009)*twist+Vector3(.046,-.012,.039)*sin(PI*draw))*scale
	var basis := Basis(Vector3.UP,.265*twist)*palm.slerp(_rest_basis(arms),draw)
	var cup := 1.
	if _stowing:
		grip = _rest(arms)
		basis = _rest_basis(arms)
	if not _keep:
		var tuck := smoothstep(.43,.69,t)
		var return_time := smoothstep(.68,STOW,t)
		grip = grip.lerp(Vector3(.51*arms._width,-.32*arms._height,-.24),tuck)
		grip = grip.lerp(arms.free_position(),return_time)
		basis = basis.slerp(Basis.from_euler(arms.FREE_ANGLE),return_time)
		cup = 1.-smoothstep(.64,.74,t)
		_prop.visible = t < .68
	arms._pose(false,grip,basis,.31*(1.-cup),cup)
	_hold(arms,_prop)
	if t >= (END if _keep else STOW):
		stop(arms)
