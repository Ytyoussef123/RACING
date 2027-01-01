class_name KickStance
extends RefCounted
## How the body stands to a ball it kicks or controls (look only): it turns toward where the ball goes,
## and the standing foot is set down beside the ball, still, while the other foot plays it.
## Numbers: data/config/animation.json (stance_*).

## Turned from where the player faces (radians around the vertical, + to his left).
var turn: float = 0.0
## The way he faced at the last picture (radians).
var _faced: float = INF
## How fast it turns, rad/s.
var _speed: float = 0.0
var _spot: Vector3 = Vector3.ZERO
var _set: bool = false
## Getting ready for a pass, standing (PassReady): how much; the standing foot is already beside the ball then.
var ready: float = 0.0
var _early: float = 0.0
## A pass taken in his stride: the other foot carries him now, or has just left the ground, and could not be beside the
## ball in time without a hop: it goes on running. For which movement (PlayerAnimator.started) that was decided.
var in_stride: bool = false
## The ball of his chip is this much too near for his foot (m): his body stays that much behind (ChipPass).
var _short: float = 0.0
var _decided: int = -1
## 0..1: he plays this pass first time, the ball there nearly at once: no time to be beside it.
var soon: float = 0.0
## One of the user's own passes (SidePass): his size beside the skeleton of the movements, where he stands for it.
var size: float = 1.0
var ground: SidePassGround = SidePassGround.new()
## Where he meets the ball of his own pass on its way (world, flat; INF: none).
var _meets: Vector3 = Vector3.INF
## How far the player has been turned under one of the user's own passes while his body kept its way (radians, all passes together):
## his body has not to follow that (ModelDriver).
var kept: float = 0.0
## His way over the ground at the last picture, and in which movement (PlayerAnimator.started).
var _own_before: Vector3 = Vector3.ZERO
var _own_started: int = -1
## Where both feet were at the last picture, and how fast they went.
var _feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _feet_speed: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


## Which foot kicks: the leg asked for (PlayerIntent.kick_foot), the outside one for a cross from a wing, or his good one. For a ground pass along `way`,
## the other one when the good one could only do it with the outside of the foot.
static func foot(player: Player, action: String, way: Vector3) -> float:
	var good := -1.0 if player.preferred_foot == "left" else 1.0
	if action == WingCross.ACTION:
		return WingCross.foot(player.motion.facing, way)
	if action == ChipPass.WING:
		return ChipPass.foot(player.motion.facing, way)
	if action == Volley.ACTION:
		# The side the ball comes from; a leg asked for is already counted there (Volley.meeting).
		return player.volley_side
	if player.handling.kick_foot != 0.0 and action != "tackle_stand":
		return signf(player.handling.kick_foot)
	if action in ["pass_long", ChipPass.AHEAD] and CrossKick.wing_foot(player, way) != 0.0:
		return CrossKick.wing_foot(player, way)
	if action == ChipPass.AHEAD:
		return player.stride_leg(action, good)
	if action != "pass" or way == Vector3.ZERO:
		return good
	var facing := player.motion.facing
	var to_right := atan2(way.dot(Vector3(-facing.z, 0.0, facing.x)), way.dot(facing))
	var limit := deg_to_rad(_n("stance_other_foot_degrees", 35.0))
	return -good if to_right * good > limit and absf(to_right) < PI * 0.7 else good


func update(delta: float, a: PlayerAnimator, limbs: LimbPlacer, place: Vector3, facing: Vector3, velocity: Vector3) -> void:
	var kicking := not a.action.is_empty() and a.lead > 0.0 and (_list("stance_actions").has(a.action))
	var own := a.clip == SidePass.CLIP and a.action == "pass" and a.lead > 0.0
	var own_ready := not own and a.held_way != Vector3.ZERO and ready > 0.0
	var goal := 0.0
	var now := atan2(facing.x, facing.z)
	if a.action == Volley.ACTION and _faced != INF:
		# The game turns him to the ball he has just struck: his body is already on its way there, that is not added to it.
		turn = wrapf(turn - wrapf(now - _faced, -PI, PI), -TAU, TAU)
	if own and _faced != INF and a.action_time < a.lead + SidePass._n("turn_hold", 0.35):
		# He keeps facing the way he plays it, whatever way the stick turns him meanwhile.
		turn = wrapf(turn - wrapf(now - _faced, -PI, PI), -PI, PI)
		kept += wrapf(now - _faced, -PI, PI)
	_faced = now
	for i in range(2):
		_feet_speed[i] = ((limbs.foot_at[i] - _feet[i]) / maxf(delta, 0.001)).limit_length(14.0)
		_feet[i] = limbs.foot_at[i]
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
		goal = _goal(a.kick_way, facing, _stance_turn_max) * lerpf(_stance_turn_share, _stance_turn_share_run, run)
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
	var push := _volley_turn_push if a.action == Volley.ACTION and after_ball(a) else _stance_turn_push
	var wanted := (goal - turn) * rate
	if after_ball(a):
		wanted = clampf(wanted, -sqrt(2.0 * push * absf(goal - turn)), sqrt(2.0 * push * absf(goal - turn)))
		push *= _stance_turn_brake if absf(_speed) > absf(wanted) or _speed * wanted < 0.0 else 1.0
	_speed = move_toward(_speed, wanted, push * delta)
	turn += _speed * delta
	if not a.action in ["pass", "pass_long"]:
		in_stride = false
	limbs.stand_weight = 0.0
	limbs.stand_steps = false
	limbs.stand_lift = float(_step(a.action).get("lift", _hard_stand_lift if HardShot.is_one(a.action) else 1.0))
	limbs.stand_turn = SidePass.stand_turn(a.across, a.side) if own else SidePass.stand_turn(a.held_across, a.windup_side) if own_ready else 0.0
	if a.action in ["pass", "pass_long"] or ready > 0.0:
		limbs.stand_lift = lerpf(limbs.stand_lift, _ready_step_lift, 1.0 - a.move)
	# The cross from the wing says it itself, by where its movement is (ModelBody.apply).
	limbs.stand_comes = HardShot.is_one(a.action) and HardShot.stepping(a.action_time, a.lead)
	limbs.stand_jumps = HardShot.is_one(a.action) and HardShot.jumping(a.clip, a.action_time - a.lead)
	if own:
		ground.sprints = a.meets != Vector3.INF
		ground.hips_ahead = SidePass._n("expert_hips_ahead", 0.07) if ground.sprints and not BackHeel.behind(a.across) else 0.0
		ground.hips_up = SidePass._n("expert_hips_up", 0.0) if ground.hips_ahead > 0.0 else 0.0
	if own and a.action_time < a.lead or own_ready:
		var wait := maxf(0.0, a.lead - a.action_time) if own else 0.0
		var meets := _flat(a.ball_at + a.ball_speed * wait if not own or a.meets == Vector3.INF or wait <= 0.0 else place + velocity * wait + a.meets)
		# An opponent has just knocked the ball away: he swings where it was, his body does not leap after it.
		var knocked := own and a.action_time > delta * 1.5 and _meets != Vector3.INF and meets.distance_to(_meets) > _stance_knocked
		if not knocked:
			_meets = meets if own else Vector3.INF
			ground.plan(meets, _flat(place + velocity * wait), _flat(velocity), a.kick_way if own else a.held_way,
				a.across if own else a.held_across, a.side if own else a.windup_side, size)
	_carry_hips(delta, a, limbs, place, facing, velocity)
	if ready > 0.0 and not kicking and a.ball_known:
		if own_ready:
			_spot = ground.stand(a.held_way, a.held_across, a.windup_side, size)
			_set = true
		elif not _set:
			_spot = _beside(place, a.ball_at, a.next_way if a.next_way != Vector3.ZERO else facing, a.windup_side)
			_set = true
		limbs.foot_side = a.windup_side
		limbs.stand_goal = _spot
		limbs.stand_weight = smoothstep(0.0, 1.0, ready)
		_early = ready
		return
	if not a.action in ["pass", "pass_long"]:
		_early = 0.0
	if not kicking or not a.ball_known or _list("stance_free_foot").has(a.action):
		_set = false
		_short = 0.0 if a.action.is_empty() else _short
		return
	var hold := _stance_hold
	if own:
		hold = ground.leaves
	var after := a.action_time - a.lead
	if after > (hold + _stance_out if a.action != WingCross.ACTION else 0.6):
		_set = false
		return
	if (after < (-0.008 if a.action == WingCross.ACTION else 0.0) and _early < 1.0) or not _set:
		# Beside the ball where it will be at the contact, as far as his leg reaches from there.
		var way := a.kick_way if a.kick_way != Vector3.ZERO else facing
		var wait := maxf(0.0, -after)
		var body := place + velocity * wait
		var ball := a.ball_at + a.ball_speed * wait
		var turned := Basis.IDENTITY
		if ChipPass.is_one(a.action):
			# He slows down from his sprint while he takes that step.
			var runs := Vector3(velocity.x, 0.0, velocity.z) + velocity.normalized() * clampf(a.accel, -_chip_slows_most, 0.0) * 0.5 * wait
			var gap := Vector3(a.ball_at.x - place.x, 0.0, a.ball_at.z - place.z)
			var then := HardShot.ball_then(a.clip, gap, Vector3(a.ball_speed.x, 0.0, a.ball_speed.z), runs, wait)
			body = place + runs * wait
			ball = body + then
			_short = ChipPass.short(a.clip, then, velocity)
			body -= velocity.normalized() * _short
			# From his body it stands where it does in his file, turned with him: a ball sent further across does not pull it into the other leg's way.
			var extra := ChipPass.turn(a.clip, facing, way, a.side) * _chip_stand_turns
			way = way.rotated(Vector3.UP, -extra)
			turned = Basis(Vector3.UP, extra)
		var beside := Vector3(way.z, 0.0, -way.x) * a.side
		var hard := HardShot.is_one(a.action)
		var spot := Vector3(ball.x, 0.0, ball.z) - way * (float(HardShot.value(a.clip, "hard_stand_behind", 0.3)) if hard else _stance_behind) \
			+ beside * (float(HardShot.value(a.clip, "hard_stand_beside", 0.22)) if hard else _stance_beside)
		if a.action == WingCross.ACTION:
			spot = Vector3(ball.x, 0.0, ball.z) + WingCross.beside(facing, a.side)
			body = place + velocity * maxf(0.0, wait - _wing_down_before)
		var step := _step(a.action)
		if not step.is_empty():
			# That foot is down before he strikes: as far as his leg reaches then, not at the ball.
			spot = Vector3(ball.x, 0.0, ball.z) - way * float(step["behind"]) + beside * float(step["beside"])
			body = place + velocity * maxf(0.0, wait - float(step["down_before"]))
		var from := Vector3(spot.x - body.x, 0.0, spot.z - body.z)
		_spot = Vector3(body.x, 0.0, body.z) + turned * from.limit_length(float(step.get("reach", _stance_reach)))
		if own:
			# Standing, for a ball behind him, not farther than his leg reaches; going, all of him goes there (SidePassGround).
			var there := ground.stand(way, a.across, a.side, size)
			var near := _flat(body) + (there - _flat(body)).limit_length(_stance_reach)
			_spot = near.lerp(there, SidePassGround.moves(_flat(velocity).length()))
		_set = true
	if _decided != a.started:
		_decided = a.started
		var foot := 0 if a.side > 0.0 else 1
		var to := _spot - limbs.foot_at[foot]
		var needs := Vector2(to.x, to.z) / a.lead
		# How much faster than it already goes it would have to go.
		var change := needs.distance_to(Vector2(_feet_speed[foot].x, _feet_speed[foot].z))
		in_stride = a.action == "pass" and not own and a.move > 0.5 and _early <= 0.0 \
			and (needs.length() * a.lead > _stance_foot_keeps if limbs.foot_down[foot] else change > _stance_foot_change)
	if in_stride:
		limbs.stand_weight = 0.0
		return
	limbs.stand_goal = _spot
	var w := smoothstep(0.0, 1.0, minf(1.0, _early + a.action_time / (a.lead * _stance_down_share))) if after < 0.0 else 1.0 - smoothstep(hold, hold + _stance_out, after)
	# He has run past it: the foot lifts.
	var far := Vector2(_spot.x - place.x, _spot.z - place.z).length()
	if HardShot.is_one(a.action):
		# His last step lands just before the ball, not at the start of the movement; he leaves it behind as he goes through.
		w = smoothstep(-float(HardShot.value(a.clip, "hard_stand_from", 0.17)), -float(HardShot.value(a.clip, "hard_stand_down", 0.07)), after) if after < 0.0 else 1.0 - smoothstep(0.03, float(HardShot.value(a.clip, "hard_stand_out", 0.16)), after)
	if a.action == WingCross.ACTION:
		w = WingCross.stand(after, Vector2(velocity.x, velocity.z).length())
	if own:
		# Walking or running it is asked there at once: joining the movements brings it, by one way and not by two that meet late.
		limbs.stand_steps = after < 0.0 and SidePassGround.moves(_flat(velocity).length()) > 0.0
		limbs.stand_seconds = maxf(0.0, -after)
		limbs.stand_weight = 1.0 if limbs.stand_steps else w
		return
	limbs.stand_weight = w * (1.0 - smoothstep(0.5, 0.7, far))


## Whether one of the user's own passes can be played upright: his body over the standing foot (SidePassGround), and that foot there in
## time. `ball` and `body`: where they will be at the strike, `seconds` from now. `sprints`: SidePassGround.sprints.
func can_stand(ball: Vector3, body: Vector3, speed: Vector3, way: Vector3, across: float, side: float, seconds: float, sprints: bool) -> bool:
	var pace := _flat(speed).length()
	if SidePassGround.moves(pace) <= 0.0:
		return true
	var there := SidePassGround.new()
	there.sprints = sprints
	there.plan(_flat(ball), _flat(body), _flat(speed), way, across, side, size)
	var foot := 0 if side > 0.0 else 1
	# How fast that foot would have to go, and how much faster than it goes now: in the wrong part of his stride it is not there.
	var step := _flat(there.stand(way, across, side, size) - _feet[foot]) / maxf(0.01, seconds)
	return there.fits and step.length() <= there.steps_most(pace) and step.distance_to(_flat(_feet_speed[foot])) <= SidePass._n("foot_change", 9.0)


## How fast the foot that kicks would have to go, beside his body, to be behind him in time for one of those passes (m/s).
func swings_back(side: float, seconds: float, place: Vector3, facing: Vector3) -> float:
	var there := _flat(_feet[1 if side > 0.0 else 0] - place) + facing * SidePass._n("swings_from", 0.42)
	return maxf(0.0, there.dot(facing)) / maxf(0.03, seconds - SidePass._n("whip", 0.1))


## How far that foot is from the middle of the ball now, over the ground (m).
func foot_from(side: float, ball: Vector3, facing: Vector3) -> float:
	var foot := _flat(_feet[1 if side > 0.0 else 0])
	return Geometry3D.get_closest_point_to_segment(_flat(ball), foot - facing * 0.14, foot + facing * 0.14).distance_to(_flat(ball))


## Where the standing foot goes for a pass along `way`: beside the ball, as far as his leg reaches from `body`.
static func _beside(body: Vector3, ball: Vector3, way: Vector3, side: float) -> Vector3:
	var spot := Vector3(ball.x, 0.0, ball.z) - way * _n("stance_behind", 0.12) + Vector3(way.z, 0.0, -way.x) * side * _n("stance_beside", 0.26)
	var from := Vector3(spot.x - body.x, 0.0, spot.z - body.z)
	return Vector3(body.x, 0.0, body.z) + from.limit_length(_n("stance_reach", 0.42))


## The last step before some kicks (stance_steps): where that foot lands from the ball, and how long before the strike.
static func _step(action: String) -> Dictionary:
	return (Config.get_value("animation", "stance_steps", {}) as Dictionary).get(action, {})


## The ball of his kick has left.
static func after_ball(a: PlayerAnimator) -> bool:
	return a.action.is_empty() or a.lead > 0.0 and a.action_time >= a.lead


static func _goal(way: Vector3, facing: Vector3, degrees: float) -> float:
	var most := deg_to_rad(degrees)
	return clampf(wrapf(atan2(way.x, way.z) - atan2(facing.x, facing.z), -PI, PI), -most, most)


## A ground pass: his weight goes over the standing foot, then back over both feet.
func _carry_hips(delta: float, a: PlayerAnimator, limbs: LimbPlacer, place: Vector3, facing: Vector3, velocity: Vector3) -> void:
	# Played first time there is no time to be beside the ball: his hips go there as a body can, and on after it, his leg reaches for it.
	soon = 1.0 - smoothstep(_stance_soon_from, _stance_soon_to, a.lead) if a.first_time and a.action in ["pass", "pass_long"] and a.lead > 0.0 else 0.0
	limbs.shift_seconds = _stance_soon_seconds * soon
	var own := a.clip == SidePass.CLIP and a.action == "pass" and a.lead > 0.0
	if own or ready > 0.0 and a.action.is_empty() and a.held_way != Vector3.ZERO:
		_carry_own(delta, a, limbs, place, velocity, own)
	elif (a.action == "pass" or a.action == "pass_long") and _set and a.action_time < a.lead + _stance_carry_seconds:
		# The hips stay a little behind the standing foot, as a real player's do.
		var to := (Vector3(_spot.x - place.x, 0.0, _spot.z - place.z) - a.kick_way * _stance_pass_back) * _stance_carry_share
		var most := _stance_carry_max
		if a.action == "pass_long":
			var way := a.kick_way
			to = Vector3(_spot.x - place.x, 0.0, _spot.z - place.z) - way * _stance_long_back \
				+ Vector3(way.z, 0.0, -way.x) * a.side * _stance_long_away
			most = _stance_long_carry_max
		var there := to.limit_length(most) * smoothstep(0.0, maxf(a.lead * _stance_carry_until, _stance_soon_seconds * soon), a.action_time)
		limbs.shift = limbs.shift.lerp(there, 1.0 - exp(-_stance_carry_rate * delta))
	elif ready > 0.0 and _set:
		# Half of his weight is there already.
		limbs.shift = Vector3(_spot.x - place.x, 0.0, _spot.z - place.z).limit_length(_stance_carry_max) * _ready_weight * smoothstep(0.0, 1.0, ready)
	elif HardShot.is_one(a.action) and a.kick_way != Vector3.ZERO:
		limbs.shift = Vector3(a.kick_way.z, 0.0, -a.kick_way.x) * a.side * HardShot.aside(a.clip, a.action_time, a.lead) \
			+ HardShot.held_back(a.clip, a.action_time - a.lead, velocity)
		if ChipPass.is_one(a.action):
			limbs.shift -= velocity.normalized() * _short * ChipPass.waits(a.action_time, a.lead)
			limbs.shift += ChipPass.over_foot(a.clip, a.action_time - a.lead, facing, a.kick_way, a.side)
	elif a.action == WingCross.ACTION:
		limbs.shift = Vector3(facing.z, 0.0, -facing.x) * a.side * WingCross.aside(a.action_time, a.lead)
	else:
		limbs.shift = limbs.shift.lerp(Vector3.ZERO, 1.0 - exp(-_stance_carry_back * delta))


## One of the user's own passes: his hips go over the ground as in his file, set on the ball he plays. Walking on, he goes on from there.
func _carry_own(delta: float, a: PlayerAnimator, limbs: LimbPlacer, place: Vector3, velocity: Vector3, kicks: bool) -> void:
	var way := a.kick_way if kicks else a.held_way
	var across := a.across if kicks else a.held_across
	var side := a.side if kicks else a.windup_side
	var since := SidePass.at(a.action_time, a.lead) if kicks else -SidePass._n("waits", 0.142)
	var left := maxf(0.0, a.lead - a.action_time) if kicks else 0.0
	var there := ground.shift(_flat(place), _flat(velocity), since, left, way, across, side, size) * (ready if not kicks else 1.0)
	var goes := SidePassGround.moves(ground.pace(_flat(velocity).length()))
	var quick := goes if kicks and a.lead < SidePass._n("soon", 0.2) else 0.0
	if left > 0.0 and quick <= 0.0:
		# With time until the ball, he gets there as he goes, not at once to wait for it.
		var early := minf(SidePass._n("there_before", 0.1), a.lead * SidePass._n("there_before_share", 0.25))
		var comes := smoothstep(0.0, maxf(0.02, a.lead - early), a.action_time)
		there *= lerpf(1.0, comes, goes)
	# Without, he is asked there at once and joining the movements brings him, by one way until the ball, as his standing foot.
	# Nor faster than a body goes: played first time, he is beside the ball a little after it has left.
	limbs.shift_seconds = maxf(SidePass._n("there_share", 0.9) * a.lead, SidePass._n("soon_seconds", 0.3) if a.first_time else 0.0) * quick if left > 0.0 else 0.0
	# What he goes on under a body that stays is taken off at once, or he would tip that much.
	if kicks and _own_started == a.started:
		limbs.shift += (there - _own_before) * goes
	_own_before = there
	_own_started = a.started if kicks else -1
	limbs.shift = limbs.shift.lerp(there, maxf(quick, 1.0 - exp(-SidePass._n("carry_rate", 30.0) * delta)))


static func _flat(at: Vector3) -> Vector3:
	return Vector3(at.x, 0.0, at.z)


static func _list(key: String) -> Array:
	return Config.get_value("animation", key, [])


## animation.json, asked for many times a picture.
static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _chip_slows_most: float = _n("chip_slows_most", 8.0)
var _chip_stand_turns: float = _n("chip_stand_turns", 1.0)
var _hard_stand_lift: float = _n("hard_stand_lift", 0.35)
var _ready_step_lift: float = _n("ready_step_lift", 0.4)
var _ready_weight: float = _n("ready_weight", 0.45)
var _stance_behind: float = _n("stance_behind", 0.12)
var _stance_beside: float = _n("stance_beside", 0.26)
var _stance_carry_back: float = _n("stance_carry_back", 3.5)
var _stance_carry_max: float = _n("stance_carry_max", 0.36)
var _stance_carry_rate: float = _n("stance_carry_rate", 30.0)
var _stance_carry_seconds: float = _n("stance_carry_seconds", 0.2)
var _stance_carry_share: float = _n("stance_carry_share", 0.85)
var _stance_carry_until: float = _n("stance_carry_until", 0.7)
var _stance_down_share: float = _n("stance_down_share", 0.55)
var _stance_foot_change: float = _n("stance_foot_change", 9.0)
var _stance_foot_keeps: float = _n("stance_foot_keeps", 0.2)
var _stance_hold: float = _n("stance_hold", 0.1)
var _stance_knocked: float = _n("stance_knocked", 0.3)
var _stance_long_away: float = _n("stance_long_away", 0.18)
var _stance_long_back: float = _n("stance_long_back", 0.13)
var _stance_long_carry_max: float = _n("stance_long_carry_max", 0.46)
var _stance_open_rate: float = _n("stance_open_rate", 6.0)
var _stance_open_share: float = _n("stance_open_share", 0.55)
var _stance_out: float = _n("stance_out", 0.12)
var _stance_soon_from: float = _n("stance_soon_from", 0.15)
var _stance_soon_seconds: float = _n("stance_soon_seconds", 0.3)
var _stance_soon_to: float = _n("stance_soon_to", 0.3)
var _stance_pass_back: float = _n("stance_pass_back", 0.15)
var _stance_reach: float = _n("stance_reach", 0.42)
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
var _wing_down_before: float = _n("wing_down_before", 0.06)
