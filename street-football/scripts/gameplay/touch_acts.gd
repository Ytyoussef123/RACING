class_name TouchActs
extends RefCounted
## A foot on the ball between two kicks: a touch, or the sole on top of it (PlayerAnimator).

var _cfg: Dictionary = Config.get_section("animation")
var choice: TouchChoice = TouchChoice.new()
## The part of the shoe that plays it now, and how far his leg turns out for it (radians).
var part: String = TouchChoice.TOES
var opens: float = 0.0
## The foot and the part are given, not chosen.
var _sure: bool = false
## His better foot (+1 right, -1 left), and the nearest defender as he plays the ball (from him, flat; ZERO: nobody near).
var good_foot: float = 1.0
var presses: Vector3 = Vector3.ZERO
## His sole rests on the ball until something else begins; where it is beside the top of the ball (flat).
var sole_stays: bool = false
var sole_on: bool = false
var sole_at: Vector3 = Vector3.ZERO


## Dribble touch with the right (+1) or left (-1) foot, reaching the ball in `lead` seconds. `push`: the way it pushes it (flat, one long;
## ZERO: straight on). A man with a body takes the foot and the part of the shoe that suit it (TouchChoice); `only`: with this part, whatever foot.
func play_touch(a: PlayerAnimator, foot: float, seconds: float, _turning: bool = false, push: Vector3 = Vector3.ZERO, only: String = "") -> void:
	a.touch_time = 0.0
	a.touch_push = push
	a.touch_lead = maxf(0.0, seconds)
	a.joins(a.touch_lead)
	a.touch_side = 1.0 if foot >= 0.0 else -1.0
	part = TouchChoice.TOES
	choice.only = only
	_sure = false
	if a.model == null:
		return
	_choose(a, 0.0)
	if a.move > 0.5 and a.action.is_empty():
		a.model.stride.meet_ball(a.touch_lead, a.touch_side)


## A small tap with the inside of that foot, whatever else would suit (FootTaps).
func play_tap(a: PlayerAnimator, foot: float, seconds: float, push: Vector3) -> void:
	a.touch_time = 0.0
	a.touch_push = push
	a.touch_lead = seconds
	a.touch_side = foot
	a.joins(seconds)
	part = TouchChoice.INSIDE
	opens = 0.0
	_sure = true
	if a.model != null:
		a.model.stride.goes_to_ball(0.0, true)


## The touch on its way pushes the ball another way than he thought.
func aims(a: PlayerAnimator, push: Vector3) -> void:
	if a.touch_time >= 0.0:
		a.touch_push = push
		again(a)


## Something has changed while the foot is on its way (he steers elsewhere, a cut takes one leg to stand on): is it still the right one?
func again(a: PlayerAnimator) -> void:
	if a.model != null and not _sure and a.touch_time >= 0.0 and a.touch_time < a.touch_lead:
		_choose(a, smoothstep(0.0, a.touch_lead, a.touch_time))


## The foot and the part of the shoe that suit the ball, the way it goes and the step he is in. `gone`: how much of its way the foot has gone
## already (0..1): then the other one has to be a good deal better.
func _choose(a: PlayerAnimator, gone: float) -> void:
	var model := a.model
	var limbs := model.limbs
	var place := model.place()
	var left := a.touch_lead - a.touch_time
	var facing := Vector3(model.way().z.x, 0.0, model.way().z.z).normalized()
	if a.touch_push == Vector3.ZERO:
		a.touch_push = a.moves.normalized() if a.moves.length() > 0.5 else facing
	# Where everything is when the foot gets there; he goes on as he goes now.
	var ball := a.ball_at + (a.ball_speed - a.moves) * left - place
	var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var carries: Array[float] = [0.0, 0.0]
	for i in range(2):
		var by := limbs.foot_speed[i] * left * _touch_goes_on
		feet[i] = Vector3(limbs.foot_at[i].x - place.x + by.x, 0.0, limbs.foot_at[i].z - place.z + by.z)
		carries[i] = model.stride.carries(i, left) if a.move > 0.5 else limbs.support.weight[i]
	if a.action == "cut" and a.action_time < a.action_duration * _cut_plant_until:
		# The other foot stands and pushes.
		carries[0 if a.side > 0.0 else 1] = 99.0
	choice.takes_turns = presses != Vector3.ZERO and presses.length() < TouchChoice.number("turns_near") and a.moves.length() < TouchChoice.number("turns_below")
	choice.open_field = presses == Vector3.ZERO and a.moves.length() > TouchChoice.number("laces_from")
	choice.choose(Vector3(ball.x, 0.0, ball.z), a.touch_push, facing, feet, carries, left, good_foot, gone, presses)
	a.touch_side = choice.foot
	part = choice.part
	model.stride.goes_to_ball(choice.short, gone == 0.0)
	var right := Vector3(-facing.z, 0.0, facing.x)
	opens = TouchChoice.opens(choice.part, rad_to_deg(atan2(a.touch_push.dot(right), a.touch_push.dot(facing))) * choice.foot)


## The sole of that foot (0: the one he does not stand on) goes on top of the ball in `seconds` and rolls it for `rolls` seconds, `way` (flat).
## The ball turns under it as it rolls over the ground: the foot goes along twice as fast as the ball, from its near side to its far side.
## `stays`: then it rests on the ball.
func play_sole(a: PlayerAnimator, foot: float, seconds: float, rolls: float, way: Vector3, stays: bool) -> void:
	# It rests there already: from there it goes on.
	sole_on = a.sole_time > a.sole_lead and (foot == 0.0 or signf(foot) == a.sole_side)
	a.sole_time = 0.0
	a.sole_lead = maxf(0.02, seconds)
	a.sole_seconds = rolls
	a.touch_time = -1.0
	sole_stays = stays
	if sole_on:
		return
	a.sole_side = _free_foot(a) if foot == 0.0 else signf(foot)
	sole_at = -way.normalized() * _sole_slips
	a.joins(a.sole_lead)


## It has rolled the ball, or something else begins: it goes back to his stride.
func sole_goes_on(a: PlayerAnimator, delta: float) -> void:
	if a.sole_time < 0.0:
		return
	a.sole_time += delta
	if a.sole_time > a.sole_lead:
		sole_at = (sole_at + a.ball_speed * delta).limit_length(_sole_slips)
	if sole_stays:
		var place := a.model.place() if a.model != null else a.ball_at
		if a.touch_time < 0.0 and a.action.is_empty() and a.windup.is_empty() and a.has_ball and Vector2(a.ball_at.x - place.x, a.ball_at.z - place.z).length() < _sole_far and a.wanted.length() < 0.2:
			a.sole_seconds = maxf(a.sole_seconds, a.sole_time - a.sole_lead + 0.1)
			return
		sole_stays = false
		a.sole_seconds = a.sole_time - a.sole_lead
	if a.sole_time > a.sole_lead + a.sole_seconds + _sole_out_seconds or not a.action.is_empty() or a.touch_time >= 0.0 and a.sole_time > a.sole_lead + a.sole_seconds:
		a.sole_time = -1.0


## The foot that carries him least now; standing on both, his better one.
func _free_foot(a: PlayerAnimator) -> float:
	if a.model == null or a.move <= 0.5:
		return good_foot
	var carries: Array[float] = [a.model.stride.carries(0, a.sole_lead), a.model.stride.carries(1, a.sole_lead)]
	return good_foot if absf(carries[0] - carries[1]) < 0.3 else 1.0 if carries[1] < carries[0] else -1.0


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _touch_goes_on: float = _n("touch_goes_on", 0.6)
var _cut_plant_until: float = _n("cut_plant_until", 0.5)
var _sole_out_seconds: float = _n("sole_out_seconds", 0.12)
var _sole_far: float = _n("sole_far", 0.8)
var _sole_slips: float = _n("sole_slips", 0.07)
