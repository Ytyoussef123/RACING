class_name StanceTurn
extends RefCounted
## How his body turns toward where the ball goes before he strikes it, and back after it (KickStance).

## animation.json, asked for many times a picture.
static var _numbers: Dictionary = {}
## How fast it turns, rad/s.
var _speed: float = 0.0


## His body turns toward where the ball goes: how far, and how fast.
func _turn_to(k: KickStance, delta: float, a: PlayerAnimator, facing: Vector3, velocity: Vector3, now: float, kicking: bool, own: bool, own_ready: bool) -> void:
	var goal := 0.0
	var opening := a.next_way != Vector3.ZERO and (a.action.is_empty() or not kicking)
	if own_ready:
		# Only what his leg will not do.
		goal = wrapf(SidePass.yaw(a.held_way, a.held_across, a.windup_side) - now, -PI, PI)
	elif own:
		if a.action_time < a.lead + SidePass._n("turn_hold", 0.35):
			goal = wrapf(SidePass.yaw(a.kick_way, a.across, a.side) - now, -PI, PI)
	elif opening:
		# He knows where he will play it and is still running to the ball: he opens little by little.
		goal = _goal(a.next_way, facing, _stance_turn_max) * _stance_open_share
	elif kicking and a.kick_way != Vector3.ZERO and a.action_time < a.lead + float(HardShot.value(a.clip, "hard_turn_hold", _stance_turn_hold)):
		# Running across the way of the ball he does not turn all the way: his leg comes round.
		var run := smoothstep(1.5, 3.5, Vector2(velocity.x, velocity.z).length())
		goal = _goal(a.plays.body(a.kick_way), facing, _stance_turn_max) * lerpf(_stance_turn_share, _stance_turn_share_run, run)
		if a.action == HardShot.CURL:
			# A curled shot opens the whole body to the goal, the shoulders a little past it.
			goal = _goal(a.kick_way, facing, 180.0) * float(HardShot.value(a.clip, "hard_turn_share", 1.25))
			goal = clampf(goal, -deg_to_rad(float(HardShot.value(a.clip, "hard_turn_max", 95.0))), deg_to_rad(float(HardShot.value(a.clip, "hard_turn_max", 95.0))))
		elif a.action == WingCross.ACTION:
			goal = WingCross.turn(facing, a.kick_way, a.side)
		elif ChipPass.is_one(a.action):
			goal = ChipPass.turn(a.clip, facing, a.kick_way, a.side)
		elif a.action == Volley.ACTION:
			# The recording turns his chest toward the ball that comes: the body itself faces the shot.
			# Shot nearly behind him, he comes round with the leg that strikes, not the other way.
			goal = _goal(a.kick_way, facing, 180.0)
			if absf(goal) > deg_to_rad(_volley_turn_free) and goal * a.side < 0.0:
				goal += TAU * a.side
			goal = clampf(goal, -deg_to_rad(_volley_turn_max), deg_to_rad(_volley_turn_max)) * _volley_turn_share
	var left := maxf(0.03, a.lead - a.action_time) if goal != 0.0 and a.action_time < a.lead else 1.0 / _stance_turn_back
	var rate := _stance_open_rate if opening else 1.0 / left if goal == 0.0 else 2.0 / left
	# He brakes his turn before he gets there: he does not swing past it and back.
	var push := _volley_turn_push if a.action == Volley.ACTION and KickStance.after_ball(a) else _stance_turn_push
	var wanted := (goal - k.turn) * rate
	if KickStance.after_ball(a):
		wanted = clampf(wanted, -sqrt(2.0 * push * absf(goal - k.turn)), sqrt(2.0 * push * absf(goal - k.turn)))
		push *= _stance_turn_brake if absf(_speed) > absf(wanted) or _speed * wanted < 0.0 else 1.0
	_speed = move_toward(_speed, wanted, push * delta)
	k.turn += _speed * delta


static func _goal(way: Vector3, facing: Vector3, degrees: float) -> float:
	var most := deg_to_rad(degrees)
	return clampf(wrapf(atan2(way.x, way.z) - atan2(facing.x, facing.z), -PI, PI), -most, most)


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _stance_open_rate: float = _n("stance_open_rate", 6.0)
var _stance_open_share: float = _n("stance_open_share", 0.55)
var _stance_turn_back: float = _n("stance_turn_back", 7.0)
var _stance_turn_brake: float = _n("stance_turn_brake", 2.5)
var _stance_turn_hold: float = _n("stance_turn_hold", 0.12)
var _stance_turn_max: float = _n("stance_turn_max", 70.0)
var _stance_turn_push: float = _n("stance_turn_push", 40.0)
var _stance_turn_share: float = _n("stance_turn_share", 0.85)
var _stance_turn_share_run: float = _n("stance_turn_share_run", 0.65)
var _volley_turn_free: float = _n("volley_turn_free", 110.0)
var _volley_turn_max: float = _n("volley_turn_max", 150.0)
var _volley_turn_push: float = _n("volley_turn_push", 26.0)
var _volley_turn_share: float = _n("volley_turn_share", 1.0)
