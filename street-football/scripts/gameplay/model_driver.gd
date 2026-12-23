class_name ModelDriver
extends RefCounted
## Tells the 3D body (ModelBody, LimbPlacer) what the player is doing, every frame (look only): which
## cycle to play, when he brakes, how he leans, and where his feet, hands and head go for the ball.
## Reads PlayerAnimator, which keeps the state. Numbers: data/config/animation.json.

var _model: ModelBody
var _a: PlayerAnimator
var _cfg: Dictionary
## Where the ball was at the contact of the touch or kick in progress.
var _contact_at: Vector3 = Vector3.ZERO
## Highest recent speed, to see when he brakes.
var _peak_speed: float = 0.0
var _stance: KickStance = KickStance.new()


func _init(model: ModelBody, animator: PlayerAnimator) -> void:
	_model = model
	_a = animator
	_cfg = Config.get_section("animation")


## The 3D body: which cycle it plays, its leans, and where its feet, hands and head go.
func update(delta: float, speed: float, forward: float, sideways: float, facing: Vector3, velocity: Vector3) -> void:
	var limbs := _model.limbs
	_stance.update(delta, _a, limbs, _model.place(), facing, velocity)
	_model.turn(_stance.turn)
	var side_steps := 0.0
	if _a.strafing and speed > _n("side_step_min_speed", 0.4) and speed < _n("side_step_max_speed", 3.6) \
			and absf(sideways) > absf(forward) * _n("side_step_ratio", 1.3):
		side_steps = signf(sideways)
	var backward := forward < _n("backpedal_threshold", -0.4) * speed
	_model.advance(delta, speed, backward, _a.move, side_steps)
	_watch_for_stop(delta, speed)
	limbs.lean_forward = deg_to_rad(clampf(_a.accel * _n("accel_lean_per_ms2", 0.8), -_n("brake_lean_max_degrees", 9.0),
		_n("accel_lean_max_degrees", 12.0)))
	limbs.lean_side = deg_to_rad(_a.turn_lean) - deg_to_rad(_duel_lean()) * _a.side
	_model.guard = move_toward(_model.guard, 1.0 if _a.guarding and _a.action.is_empty() else 0.0, delta * _n("guard_rate", 5.0))
	if absf(sideways) > 0.3 and _model.guard < 0.05:
		_model.guard_side = signf(sideways)
	limbs.travel = move_toward(limbs.travel, 0.0 if side_steps != 0.0 else (_a.travel + _stance.turn) * _a.move, delta * _n("travel_turn_rate", 9.0))
	limbs.standing = 1.0 - _a.move
	var loose: Array = _cfg.get("plant_free_actions", [])
	limbs.plant = move_toward(limbs.plant, 0.0 if loose.has(_a.action) else 1.0, delta * _n("plant_weight_rate", 8.0))
	_reach_for_ball()
	limbs.look_at = _a.ball_at
	limbs.look_weight = 1.0 if _a.ball_known and not _a.holding and not loose.has(_a.action) else 0.0
	# Controlling the ball on the run, his legs keep running and only the foot goes to it.
	_model.action_weight = 1.0 if _a.action != "receive" else lerpf(1.0, _n("receive_run_weight", 0.3), smoothstep(1.2, 3.5, speed))
	_model.apply(delta, _a.pose, _a.action, _a.action_time, _a.action_duration, _a.side if not _a.action.is_empty() else _a.windup_side,
		_a.keeper, _a.windup, _a.windup_amount, _a.lead)


## Shoulder duel: he leans into the opponent; the one who is pushed is thrown to the other side.
func _duel_lean() -> float:
	if _a.action != "shoulder" and _a.action != "stumble":
		return 0.0
	var t := clampf(_a.action_time / _a.action_duration, 0.0, 1.0)
	return _n(_a.action + "_lean_degrees", 0.0) * RigPose.envelope(t, 0.2, 0.45)


## The foot meets the ball at the contact of a touch or a kick, and stays with it just before; a
## standing tackle pokes at it; the keeper's hands go to it when he dives or catches.
func _reach_for_ball() -> void:
	var limbs := _model.limbs
	limbs.foot_weight = 0.0
	limbs.hands_weight = 0.0
	if not _a.ball_known:
		return
	var contact := -1.0
	var time := 0.0
	if _a.touch_time >= 0.0:
		contact = _a.touch_lead
		time = _a.touch_time
		limbs.foot_side = _a.touch_side
	if not _a.action.is_empty() and (_a.lead > 0.0 or _a.action == "tackle_stand"):
		contact = _a.lead if _a.lead > 0.0 else _a.action_duration * 0.4
		time = _a.action_time
		limbs.foot_side = _a.side
	if contact >= 0.0:
		# Controlling it, the foot stays on the ball while it dies.
		var with_ball := _n("receive_hold_seconds", 0.18) if _a.action == "receive" else 0.0
		if time <= contact + with_ball:
			_contact_at = _a.ball_at
			if _a.action == "receive" and time < contact:
				# It waits where the ball comes, not running after it.
				_contact_at += _a.ball_speed * (contact - time)
		var out := _n("reach_out_seconds", 0.1)
		var w := smoothstep(0.0, 1.0, time / contact) if time < contact else 1.0 - smoothstep(0.0, out, time - contact - with_ball)
		var ground := Vector3(_contact_at.x, 0.0, _contact_at.z).distance_to(Vector3(_model.place().x, 0.0, _model.place().z))
		limbs.foot_goal = _contact_at
		limbs.foot_weight = w * (1.0 - smoothstep(_n("reach_foot_near", 0.8), _n("reach_foot_far", 1.15), ground))
	if _a.keeper and (_cfg.get("reach_hands_actions", []) as Array).has(_a.action):
		var t := _a.action_time / _a.action_duration
		var near := 1.0 - smoothstep(_n("reach_hands_near", 1.5), _n("reach_hands_far", 2.4), _a.ball_at.distance_to(_model.place() + Vector3.UP))
		limbs.hands_goal = _a.ball_at
		limbs.hands_weight = near * RigPose.envelope(clampf(t, 0.0, 1.0), 0.15, 0.8)
	elif _a.holding:
		limbs.hands_goal = _a.ball_at
		limbs.hands_weight = 1.0


## Braking from a run: the recorded stop, dropped as soon as he goes again.
func _watch_for_stop(delta: float, speed: float) -> void:
	_peak_speed = maxf(speed, _peak_speed - _n("stop_peak_fall", 8.0) * delta)
	if _a.accel < -_n("stop_min_braking", 6.0) and _peak_speed > _n("stop_min_speed", 2.6) and speed < _peak_speed * 0.55 \
			and _a.action.is_empty() and absf(_a.travel) < 0.6:
		_model.stop()
		_peak_speed = speed
	elif _a.accel > 2.0 and speed > _n("stop_cancel_speed", 1.2) or not _a.action.is_empty():
		_model.cancel_stop()


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))
