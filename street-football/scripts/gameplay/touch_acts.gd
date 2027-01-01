class_name TouchActs
extends RefCounted
## A foot on the ball between two kicks: a touch, or the sole on top of it (PlayerAnimator).

var _cfg: Dictionary = Config.get_section("animation")


## `turning`: the ball is sent another way, with that foot whatever the stride. `push`: the way the foot pushes it (flat, one
## long; ZERO: straight on): his toes, the inside of his foot or his sole plays it (ModelDriver).
## Dribble touch with the right (+1) or left (-1) foot, reaching the ball in `lead` seconds.
func play_touch(a: PlayerAnimator, foot: float, seconds: float, turning: bool = false, push: Vector3 = Vector3.ZERO) -> void:
	a.touch_time = 0.0
	a.touch_push = push
	a.touch_lead = maxf(0.0, seconds)
	a.joins(a.touch_lead)
	a.touch_side = 1.0 if foot >= 0.0 else -1.0
	# Running, the foot that is swinging forward anyway takes the ball.
	if a.model != null and a.move > 0.5 and not turning:
		a.touch_side = a.model.stride.touch_foot(a.model, a.touch_lead, not a.action.is_empty())
	if a.action == "cut" and a.action_time < a.action_duration * _cut_plant_until:
		# The other foot stands and pushes.
		a.touch_side = a.side
	elif a.model != null:
		a.touch_side = a.model.stride.nearer_foot(a.model, a.touch_side, a.ball_at, a.touch_lead)
	if a.model != null and a.move > 0.5 and a.action.is_empty():
		a.model.stride.meet_ball(a.touch_lead, a.touch_side)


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
var _cut_plant_until: float = _n("cut_plant_until", 0.5)
var _sole_out_seconds: float = _n("sole_out_seconds", 0.12)
