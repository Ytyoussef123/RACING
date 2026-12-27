class_name KickStance
extends RefCounted
## How the body stands to a ball it kicks or controls (look only): it turns toward where the ball goes,
## and the standing foot is set down beside the ball, still, while the other foot plays it.
## Numbers: data/config/animation.json (stance_*).

## Turned from where the player faces (radians around the vertical, + to his left).
var turn: float = 0.0
## How fast it turns, rad/s.
var _speed: float = 0.0
var _spot: Vector3 = Vector3.ZERO
var _set: bool = false


## Which foot kicks: the leg asked for (PlayerIntent.kick_foot), or his good one. For a ground pass along `way`,
## the other one when the good one could only do it with the outside of the foot.
static func foot(player: Player, action: String, way: Vector3) -> float:
	var good := -1.0 if player.preferred_foot == "left" else 1.0
	if action == WingCross.ACTION:
		return WingCross.foot(player.motion.facing, way)
	if action == Volley.ACTION:
		# The side the ball comes from; a leg asked for is already counted there (Volley.meeting).
		return player.volley_side
	if player.handling.kick_foot != 0.0 and action != "tackle_stand":
		return signf(player.handling.kick_foot)
	if action != "pass" or way == Vector3.ZERO:
		return good
	var facing := player.motion.facing
	var to_right := atan2(way.dot(Vector3(-facing.z, 0.0, facing.x)), way.dot(facing))
	var limit := deg_to_rad(_n("stance_other_foot_degrees", 35.0))
	return -good if to_right * good > limit and absf(to_right) < PI * 0.7 else good


func update(delta: float, a: PlayerAnimator, limbs: LimbPlacer, place: Vector3, facing: Vector3, velocity: Vector3) -> void:
	var kicking := not a.action.is_empty() and a.lead > 0.0 and (_list("stance_actions").has(a.action))
	var goal := 0.0
	var opening := a.next_way != Vector3.ZERO and (a.action.is_empty() or not kicking)
	if opening:
		# He knows where he will play it and is still running to the ball: he opens little by little.
		goal = _goal(a.next_way, facing, _n("stance_turn_max", 70.0)) * _n("stance_open_share", 0.55)
	elif kicking and a.kick_way != Vector3.ZERO and a.action_time < a.lead + float(HardShot.value(a.clip, "hard_turn_hold", _n("stance_turn_hold", 0.12))):
		# Running across the way of the ball he does not turn all the way: his leg comes round.
		var run := smoothstep(1.5, 3.5, Vector2(velocity.x, velocity.z).length())
		goal = _goal(a.kick_way, facing, _n("stance_turn_max", 70.0)) * lerpf(_n("stance_turn_share", 0.85), _n("stance_turn_share_run", 0.65), run)
		if a.action == HardShot.CURL:
			# A curled shot opens the whole body to the goal, the shoulders a little past it.
			goal = _goal(a.kick_way, facing, 180.0) * float(HardShot.value(a.clip, "hard_turn_share", 1.25))
			goal = clampf(goal, -deg_to_rad(float(HardShot.value(a.clip, "hard_turn_max", 95.0))), deg_to_rad(float(HardShot.value(a.clip, "hard_turn_max", 95.0))))
		elif a.action == WingCross.ACTION:
			goal = WingCross.turn(facing, a.kick_way, a.side)
		elif a.action == Volley.ACTION:
			# The recording turns his chest toward the ball that comes: the body itself faces the shot.
			goal = _goal(a.kick_way, facing, _n("stance_turn_max", 70.0)) * _n("volley_turn_share", 1.0)
	var left := maxf(0.03, a.lead - a.action_time) if goal != 0.0 and a.action_time < a.lead else 1.0 / _n("stance_turn_back", 7.0)
	var rate := _n("stance_open_rate", 6.0) if opening else 1.0 / left if goal == 0.0 else 2.0 / left
	_speed = move_toward(_speed, (goal - turn) * rate, _n("stance_turn_push", 40.0) * delta)
	turn += _speed * delta
	limbs.stand_weight = 0.0
	# The cross from the wing says it itself, by where its movement is (ModelBody.apply).
	limbs.stand_comes = HardShot.is_one(a.action) and HardShot.stepping(a.action_time, a.lead)
	_carry_hips(delta, a, limbs, place, facing)
	if not kicking or not a.ball_known or _list("stance_free_foot").has(a.action):
		_set = false
		return
	var hold := _n("stance_hold", 0.1)
	var after := a.action_time - a.lead
	if after > (hold + _n("stance_out", 0.12) if a.action != WingCross.ACTION else 0.6):
		_set = false
		return
	if after < (-0.008 if a.action == WingCross.ACTION else 0.0) or not _set:
		# Beside the ball where it will be at the contact, as far as his leg reaches from there.
		var way := a.kick_way if a.kick_way != Vector3.ZERO else facing
		var wait := maxf(0.0, -after)
		var body := place + velocity * wait
		var ball := a.ball_at + a.ball_speed * wait
		var beside := Vector3(way.z, 0.0, -way.x) * a.side
		var hard := HardShot.is_one(a.action)
		var spot := Vector3(ball.x, 0.0, ball.z) - way * (float(HardShot.value(a.clip, "hard_stand_behind", 0.3)) if hard else _n("stance_behind", 0.12)) \
			+ beside * (float(HardShot.value(a.clip, "hard_stand_beside", 0.22)) if hard else _n("stance_beside", 0.26))
		if a.action == WingCross.ACTION:
			spot = Vector3(ball.x, 0.0, ball.z) + WingCross.beside(facing, a.side)
		elif a.action == Volley.ACTION:
			spot = Vector3(ball.x, 0.0, ball.z) - way * _n("volley_stand_behind", 0.39) + beside * _n("volley_stand_beside", 0.32)
		var from := Vector3(spot.x - body.x, 0.0, spot.z - body.z)
		_spot = Vector3(body.x, 0.0, body.z) + from.limit_length(_n("stance_reach", 0.42))
		_set = true
	limbs.stand_goal = _spot
	var w := smoothstep(0.0, a.lead * _n("stance_down_share", 0.55), a.action_time) if after < 0.0 else 1.0 - smoothstep(hold, hold + _n("stance_out", 0.12), after)
	# He has run past it: the foot lifts.
	var far := Vector2(_spot.x - place.x, _spot.z - place.z).length()
	if HardShot.is_one(a.action):
		# His last step lands just before the ball, not at the start of the movement; he leaves it behind as he goes through.
		w = smoothstep(-float(HardShot.value(a.clip, "hard_stand_from", 0.17)), -float(HardShot.value(a.clip, "hard_stand_down", 0.07)), after) if after < 0.0 else 1.0 - smoothstep(0.03, float(HardShot.value(a.clip, "hard_stand_out", 0.16)), after)
	if a.action == WingCross.ACTION:
		w = WingCross.stand(after, Vector2(velocity.x, velocity.z).length())
	limbs.stand_weight = w * (1.0 - smoothstep(0.5, 0.7, far))


static func _goal(way: Vector3, facing: Vector3, degrees: float) -> float:
	var most := deg_to_rad(degrees)
	return clampf(wrapf(atan2(way.x, way.z) - atan2(facing.x, facing.z), -PI, PI), -most, most)


## A ground pass: his weight goes over the standing foot, then back over both feet.
func _carry_hips(delta: float, a: PlayerAnimator, limbs: LimbPlacer, place: Vector3, facing: Vector3) -> void:
	if (a.action == "pass" or a.action == "pass_long") and _set and a.action_time < a.lead + _n("stance_carry_seconds", 0.2):
		# The hips stay a little behind the standing foot, as a real player's do.
		var to := (Vector3(_spot.x - place.x, 0.0, _spot.z - place.z) - a.kick_way * _n("stance_pass_back", 0.15)) * _n("stance_carry_share", 0.85)
		var most := _n("stance_carry_max", 0.36)
		if a.action == "pass_long":
			var way := a.kick_way
			to = Vector3(_spot.x - place.x, 0.0, _spot.z - place.z) - way * _n("stance_long_back", 0.13) \
				+ Vector3(way.z, 0.0, -way.x) * a.side * _n("stance_long_away", 0.18)
			most = _n("stance_long_carry_max", 0.46)
		var there := to.limit_length(most) * smoothstep(0.0, a.lead * _n("stance_carry_until", 0.7), a.action_time)
		limbs.shift = limbs.shift.lerp(there, 1.0 - exp(-_n("stance_carry_rate", 30.0) * delta))
	elif HardShot.is_one(a.action) and a.kick_way != Vector3.ZERO:
		limbs.shift = Vector3(a.kick_way.z, 0.0, -a.kick_way.x) * a.side * HardShot.aside(a.clip, a.action_time, a.lead)
	elif a.action == WingCross.ACTION:
		limbs.shift = Vector3(facing.z, 0.0, -facing.x) * a.side * WingCross.aside(a.action_time, a.lead)
	else:
		limbs.shift = limbs.shift.lerp(Vector3.ZERO, 1.0 - exp(-_n("stance_carry_back", 3.5) * delta))


static func _list(key: String) -> Array:
	return Config.get_value("animation", key, [])


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
