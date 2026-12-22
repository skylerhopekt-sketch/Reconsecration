extends RefCounted
## First-person reach. The world item keeps its bearing until the palm
## arrives, then the wrist carries both the fingers and their contents.

const CONTACT := .245
const RELEASE := .355
const END := .67
const STOW := .84
# Palm up, little finger below the index, forearm approaching from the right.
const CUP_ROLL := -1.38
var held := preload("res://scripts/held_item.gd").new()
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
	if held.upright:
		return Basis.from_euler(Vector3(-.16,.43,.24))
	return Basis(Vector3.UP,.81)*Basis(Vector3.RIGHT,.78)*Basis(Vector3.BACK,CUP_ROLL)


func begin(arms, prop: MeshInstance3D, keep: bool, fruit: bool, branch: int, resumed: bool, kind: String) -> void:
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
	if fruit:
		held.upright = false
		held.cup = 1.
		held.grasp = 0.
		# Grip the rind rather than the bounding box of the leaf and stem.
		var rotation := Basis.from_euler(Vector3(.04,-.68,-.17))
		var local := _palm().inverse()*rotation*Basis.from_scale(Vector3(.525,.445,.525))
		_relative = Transform3D(local,Vector3.ZERO)
	else:
		_relative = held.fit(prop.mesh,kind)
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
	if held.upright:
		return Basis.from_euler(Vector3(-.11,.36+.04*arms._sway,.21+.03*arms._bob))
	return Basis.from_euler(Vector3(.61,.70+.04*arms._sway,-1.30+.03*arms._bob))


func _hold(arms, prop: MeshInstance3D) -> void:
	held.mount(prop,_fruit,arms._gear._material)
	prop.global_transform = arms._right.global_transform*_relative


func carry(arms, prop: MeshInstance3D, reach := 0., lower := 0.) -> void:
	var grip := _rest(arms) + Vector3(-.09,.055,-.12)*reach - Vector3.UP*lower
	var pose := _rest_basis(arms).rotated(Vector3.BACK,.24*reach)
	arms._pose(false,grip,pose,held.grasp,held.cup)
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
		var centre := source*_relative.affine_inverse().origin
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
		arms._pose(false,grip,basis,_initial_grasp*(1.-open)+held.grasp*close,_initial_cup*(1.-open)+held.cup*close)
		if close > 0.:
			held.mount(_prop,_fruit,arms._gear._material)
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
	arms._pose(false,grip,basis,held.grasp*cup+.31*(1.-cup),held.cup*cup)
	_hold(arms,_prop)
	if t >= (END if _keep else STOW):
		stop(arms)
