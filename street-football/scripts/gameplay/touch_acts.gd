class_name TouchActs
extends RefCounted
## A foot on the ball between two kicks: a touch, or the sole on top of it (PlayerAnimator).

var _cfg: Dictionary = Config.get_section("animation")
var choice: TouchChoice = TouchChoice.new()
## The part of the shoe that plays it now, and how far his leg turns out for it (radians).
var part: String = TouchChoice.TOES
var opens: float = 0.0
## His better foot (+1 right, -1 left), and the nearest defender as he plays the ball (from him, flat; ZERO: nobody near).
var good_foot: float = 1.0
var presses: Vector3 = Vector3.ZERO


## Dribble touch with the right (+1) or left (-1) foot, reaching the ball in `lead` seconds. `push`: the way it pushes it (flat, one long;
## ZERO: straight on). A man with a body takes the foot and the part of the shoe that suit it (TouchChoice).
func play_touch(a: PlayerAnimator, foot: float, seconds: float, _turning: bool = false, push: Vector3 = Vector3.ZERO) -> void:
	a.touch_time = 0.0
	a.touch_push = push
	a.touch_lead = maxf(0.0, seconds)
	a.joins(a.touch_lead)
	a.touch_side = 1.0 if foot >= 0.0 else -1.0
	part = TouchChoice.TOES
	if a.model == null:
		return
	_choose(a, 0.0)
	if a.move > 0.5 and a.action.is_empty():
		a.model.stride.meet_ball(a.touch_lead, a.touch_side)


## The touch on its way pushes the ball another way than he thought.
func aims(a: PlayerAnimator, push: Vector3) -> void:
	if a.touch_time >= 0.0:
		a.touch_push = push
		again(a)


## Something has changed while the foot is on its way (he steers elsewhere, a cut takes one leg to stand on): is it still the right one?
func again(a: PlayerAnimator) -> void:
	if a.model != null and a.touch_time >= 0.0 and a.touch_time < a.touch_lead:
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
	choice.choose(Vector3(ball.x, 0.0, ball.z), a.touch_push, facing, feet, carries, left, good_foot, gone, presses)
	a.touch_side = choice.foot
	part = choice.part
	model.stride.goes_to_ball(choice.short, gone == 0.0)
	var right := Vector3(-facing.z, 0.0, facing.x)
	opens = TouchChoice.opens(choice.part, rad_to_deg(atan2(a.touch_push.dot(right), a.touch_push.dot(facing))) * choice.foot)


## The sole of that foot goes on top of the ball in `seconds` and rolls it for `rolls` seconds.
func play_sole(a: PlayerAnimator, foot: float, seconds: float, rolls: float) -> void:
	a.sole_time = 0.0
	a.sole_lead = maxf(0.02, seconds)
	a.sole_seconds = rolls
	a.sole_side = 1.0 if foot >= 0.0 else -1.0
	a.touch_time = -1.0
	a.joins(a.sole_lead)


## It has rolled the ball, or something else begins: it goes back to his stride.
func sole_goes_on(a: PlayerAnimator, delta: float) -> void:
	if a.sole_time < 0.0:
		return
	a.sole_time += delta
	if a.sole_time > a.sole_lead + a.sole_seconds + _sole_out_seconds or not a.action.is_empty() or a.touch_time >= 0.0 and a.sole_time > a.sole_lead + a.sole_seconds:
		a.sole_time = -1.0


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _touch_goes_on: float = _n("touch_goes_on", 0.6)
var _cut_plant_until: float = _n("cut_plant_until", 0.5)
var _sole_out_seconds: float = _n("sole_out_seconds", 0.12)
