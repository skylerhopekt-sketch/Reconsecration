extends Node3D
## The great bell's omen belongs to its unbidden peal. Its ordinary clapper,
## the roof bell and the survey bell never start a watch.
enum Phase { IDLE, QUIET, WARNING, WATCH, STRIKE }
const CHAMBER := Rect2(18.90,3.50,18.,9.)
const ARCH := Vector3(34.80,4.90,-8.)
const FIRST_PAUSE := .95
const WARNING := 1.25
const TOLL := 3.55
const LUNGE := 1.65
const WASH_TIME := 1.65

var eye := preload("res://scripts/bell_eye.gd").new()
var apparition := preload("res://scripts/bell_apparition.gd").new()
var phase := Phase.IDLE
var elapsed := 0.
var _game
var _quiet := FIRST_PAUSE
var _anchor := Vector3.ZERO
var _glow := OmniLight3D.new()
var _attack_origin := Vector3.ZERO
var _target := Vector3.ZERO
var _facing := Vector2.ZERO
var _ward_limit := 1.
var _impact := false


func setup(game) -> void:
	_game = game
	name = "DeathToken"
	add_child(eye)
	var center: Vector3 = game.bells.POINTS[0]
	eye.setup(Vector3(center.x,0.,center.z))
	add_child(apparition)
	apparition.setup()
	add_child(_glow)
	_glow.position = eye.position+Vector3(-1.12,3.,0.)
	_glow.light_color = Color("fd3925")
	_glow.omni_range = 6.8
	_glow.light_size = .28
	_glow.shadow_enabled = false
	reset()


func reset() -> void:
	phase = Phase.IDLE
	elapsed = 0.
	_quiet = FIRST_PAUSE
	apparition.hide()
	_glow.hide()
	eye.set_open(0.)
	eye.set_wash(float(_game.book.restore.bell_clean))


func watching() -> bool:
	return phase == Phase.WATCH


func striking() -> bool:
	return phase == Phase.STRIKE


func can_wash() -> bool:
	return phase in [Phase.QUIET, Phase.WARNING] and not _game.book.restore.bell_clean


func _light(amount: float) -> void:
	eye.set_open(amount)
	_glow.visible = amount > .001
	_glow.light_energy = amount*(2.35+.21*sin(elapsed*8.))


func _inside(at: Vector3) -> bool:
	return _game.level == 0 and at.y > -1. and at.y < 4. and CHAMBER.has_point(Vector2(at.x,-at.z))


# Called after move_and_slide. Test displacement from a fixed point so that
# creeping counts. Head rotation, idle sway and tiny floor corrections do not.
func tick(delta: float) -> bool:
	if _game.mode != "walk":
		return false
	if striking():
		_lunge(delta)
		return true
	var feet: Vector3 = _game.player.position
	if _game.book.restore.bell_clean or not _inside(feet):
		if phase != Phase.IDLE:
			reset()
		return false
	if phase == Phase.IDLE:
		phase = Phase.QUIET
	elapsed += delta
	match phase:
		Phase.QUIET:
			if elapsed >= _quiet:
				phase = Phase.WARNING
				elapsed = 0.
				_game.play("creak",-7,.64)
		Phase.WARNING:
			_light(.78*smoothstep(.1,WARNING,elapsed))
			var windup: float = _game.bells.WINDUP[0]
			if elapsed-delta < WARNING-windup and elapsed >= WARNING-windup:
				_game.bells.automatic_strike()
			if elapsed >= WARNING:
				phase = Phase.WATCH
				_anchor = feet
				elapsed = 0.
				_light(1.)
		Phase.WATCH:
			var moved := feet-_anchor
			if Vector2(moved.x,moved.z).length() > .018 or absf(moved.y) > .045:
				_begin_strike()
				return true
			if elapsed >= TOLL:
				phase = Phase.QUIET
				elapsed = 0.
				_quiet = randf_range(3.5,5.15)
				_light(0.)
			else:
				_light(1.-.8*smoothstep(TOLL-.21,TOLL,elapsed))
	return false


func _begin_strike() -> void:
	phase = Phase.STRIKE
	elapsed = 0.
	_impact = false
	_game._release_actions()
	_game.player.velocity = Vector3.ZERO
	_game._walk_speed = 0.
	_game.focus_kind = ""
	_game.toast = ""
	_game.loose.highlight(-1,-1)
	_light(1.)
	_game.play("creak",-2,.42)
	_attack_origin = ARCH
	_target = _game.eyes.global_position
	_facing = Vector2(_game.player.rotation.y,_game.eyes.rotation.x)
	_lunge(0.)


func _lunge(delta: float) -> void:
	elapsed += delta
	var view := _attack_origin-_target
	var face := smoothstep(0.,.31,elapsed)
	_game.player.rotation.y = lerp_angle(_facing.x,atan2(-view.x,-view.z),face)
	_game.eyes.rotation.x = lerpf(_facing.y,atan2(view.y,Vector2(view.x,view.z).length()),face)
	var progress := smoothstep(.14,LUNGE-.24,elapsed)
	var travel := progress*progress
	var end := _target+view.normalized()*.53
	# The body cannot pass through consecrated light. The token is carried
	# by the sound, just as the voice at the cistern crosses the ward.
	_ward_limit = 1.
	if _game.book.ward_lit:
		for step in 65:
			if _game.spirits.protects(_attack_origin.lerp(end,step/64.),1.1):
				_ward_limit = (step-1)/64.
				break
	apparition.visible = _ward_limit >= 0.
	apparition.position = _attack_origin.lerp(end,clampf(travel,0.,maxf(0.,_ward_limit)))
	apparition.look_at(_target,Vector3.UP,true)
	apparition.scale = Vector3.ONE*lerpf(.38,1.,smoothstep(0.,.36,elapsed))
	apparition.pose(progress,elapsed)
	if elapsed >= LUNGE-.32 and not _impact:
		_impact = true
		_game.play("stone1",1.,.48)
	if elapsed >= LUNGE:
		_game.die_at_bell()


func draw_attack(hud) -> void:
	var size: Vector2 = hud.size
	var impact := smoothstep(LUNGE-.33,LUNGE-.19,elapsed)
	var dark := smoothstep(LUNGE-.19,LUNGE-.02,elapsed)
	hud.draw_rect(Rect2(Vector2.ZERO,size),Color(.32,.012,.005,impact*.61))
	hud.draw_rect(Rect2(Vector2.ZERO,size),Color(.015,.018,.024,dark))


# In daylight, while muted, and on the walk back with the bell behind
# the player, opening and closing are still legible at the top of the HUD.
func draw_signal(hud) -> void:
	var warning := phase == Phase.WARNING
	var safe := phase == Phase.QUIET and _quiet != FIRST_PAUSE and elapsed < 1.18
	if not watching() and not warning and not safe:
		return
	var mid: float = hud.size.x*.5
	var color: Color = hud.VERDIGRIS if safe else hud.BRIGHT if warning else Color("ff9479")
	var words := "The eye closes" if safe else "The bell stirs" if warning else "The bell tolls"
	var at := Vector2(mid,59.)
	hud.draw_rect(Rect2(mid-151.,26.,302.,64.),Color("080b0ee8"))
	for side in [-1.,1.]:
		hud._rule(mid+side*90.-60.,26.,120.,Color(color,.67))
	var lid := PackedVector2Array()
	for half: float in [-1.,1.]:
		lid.clear()
		for i in 25:
			var x := i/12.-1.
			lid.append(Vector2(mid-98.+24.*x,59.+half*12.*eye.openness*(1.-x*x)))
		hud.draw_polyline(lid,color,2.2,true)
	if eye.openness > .19:
		hud.draw_circle(at-Vector2(98,0),7.*eye.openness,color,true,-1.,true)
		hud.draw_circle(at-Vector2(98,0),3.*eye.openness,hud.INK)
	hud._center(words,mid+24,66.,192.,23,color,hud.serif)
	var remaining := 1.-elapsed/(WARNING if warning else TOLL if watching() else 1.18)
	hud.draw_rect(Rect2(mid-151.,88.,302.*maxf(0.,remaining),2.),color)
