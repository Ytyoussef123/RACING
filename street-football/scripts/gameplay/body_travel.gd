class_name BodyTravel
extends RefCounted
## How he leans into a turn, and the way he goes against the way he faces (PlayerAnimator).

var _cfg: Dictionary = Config.get_section("animation")
var _prev_forward: float = 0.0
## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _back_from: float = float(Config.get_value("moves", "back_from", -0.4))


func _update_leans(a: PlayerAnimator, delta: float, speed: float, forward: float, turn_rate: float) -> void:
	if delta <= 0.0:
		return
	var now := (forward - _prev_forward) / delta
	_prev_forward = forward
	a.accel = lerpf(a.accel, now, 1.0 - exp(-_accel_smoothing * delta))
	# Centripetal lean: tan(angle) = speed * turn rate / g, toned down.
	var lean := rad_to_deg(atan(speed * turn_rate / 9.81)) * _turn_lean_factor
	var max_lean := _turn_lean_max_degrees
	lean = clampf(lean, -max_lean, max_lean)
	a.turn_lean = lerpf(a.turn_lean, lean, 1.0 - exp(-_turn_lean_smoothing * delta))


## Direction of travel against the facing, measured from the running direction (forward, or
## backward when back-pedalling), limited to a quarter turn.
func _update_travel(a: PlayerAnimator, delta: float, speed: float, forward: float, sideways: float) -> void:
	var angle := 0.0
	if speed > 0.3 and a.action != "roulette" and not TrickMove.is_one(a.action) and not a.action.begins_with("celebrate"):
		var backward := Going.is_backward(forward, speed, _back_from)
		angle = atan2(-sideways, -forward) if backward else atan2(sideways, forward)
		angle = clampf(angle, -PI * 0.5, PI * 0.5)
	a.travel = lerpf(a.travel, angle, 1.0 - exp(-_travel_smoothing * delta))


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _accel_smoothing: float = _n("accel_smoothing", 8.0)
var _travel_smoothing: float = _n("travel_smoothing", 12.0)
var _turn_lean_factor: float = _n("turn_lean_factor", 0.5)
var _turn_lean_max_degrees: float = _n("turn_lean_max_degrees", 18.0)
var _turn_lean_smoothing: float = _n("turn_lean_smoothing", 8.0)
