class_name ActClock
extends RefCounted
## The movement he plays goes on and ends; a fallen man who is hurt moves a little where he lies (PlayerAnimator).

var _cfg: Dictionary = Config.get_section("animation")


## The movement he plays goes on, and ends.
func _act_goes_on(a: PlayerAnimator, delta: float, speed: float) -> void:
	if a.hold_left > 0.0 and a.action_time >= _fall_hold_at:
		# In pain, he moves a little where he lies.
		a.hold_left -= delta
		a.action_time += sin(a.hold_left * _fall_hold_rate) * _fall_hold_sway * delta
	else:
		a.action_time += delta
	# Up from a dive and already running: the end of the movement is cut short.
	if a.action == "dive" and a.action_time > _dive_down_seconds and speed > _dive_cancel_speed \
			and a.action_time < a.action_duration * 0.88:
		a.action_time = a.action_duration * 0.88
		a.joins(-_carry_up_seconds)
	var t := clampf(a.action_time / a.action_duration, 0.0, 1.0)
	PlayerActions.apply(a.pose, a.action, t, a.side, a._reach, _cfg)
	if t >= 1.0:
		a.action = ""
		# The touch hidden by the movement shows now.
		if a.touch_time >= 0.0:
			a.joins(maxf(0.0, a.touch_lead - a.touch_time))


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _carry_up_seconds: float = _n("carry_up_seconds", 0.35)
var _dive_cancel_speed: float = _n("dive_cancel_speed", 1.3)
var _dive_down_seconds: float = _n("dive_down_seconds", 1.1)
var _fall_hold_at: float = _n("fall_hold_at", 1.0)
var _fall_hold_rate: float = _n("fall_hold_rate", 5.0)
var _fall_hold_sway: float = _n("fall_hold_sway", 0.5)
