class_name KickStance
extends RefCounted
## How the body stands to a ball it kicks or controls (look only): it turns toward where the ball goes,
## and the standing foot is set down beside the ball, still, while the other foot plays it.
## Numbers: data/config/animation.json (stance_*).

## Turned from where the player faces (radians around the vertical, + to his left).
var turn: float = 0.0
## The way he faced at the last picture (radians).
var _faced: float = INF
var _spot: Vector3 = Vector3.ZERO
var _set: bool = false
## Getting ready for a pass, standing (PassReady): how much; the standing foot is already beside the ball then.
var ready: float = 0.0
var _early: float = 0.0
## A pass taken in his stride: the other foot carries him now, or has just left the ground, and could not be beside the
## ball in time without a hop: it goes on running. For which movement (PlayerAnimator.started) that was decided.
var in_stride: bool = false
## Where that foot is as he plays it then (_in_his_step).
var _strides: Vector3 = Vector3.INF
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
## Where he will be then (flat, PassStep), for his hips (StanceCarry); INF: as he goes now.
var from: Vector3 = Vector3.INF
## How far the player has been turned under one of the user's own passes while his body kept its way (radians, all passes together):
## his body has not to follow that (ModelDriver).
var kept: float = 0.0
## Where both feet were at the last picture, and how fast they went.
var _feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _feet_speed: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _turns: StanceTurn = StanceTurn.new()
var _carries: StanceCarry = StanceCarry.new()
var _stands: StanceSpot = StanceSpot.new()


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
		return player.acts.stride_leg(action, good)
	if action != "pass" or way == Vector3.ZERO:
		return good
	var facing := player.motion.facing
	var to_right := atan2(way.dot(Vector3(-facing.z, 0.0, facing.x)), way.dot(facing))
	var limit := deg_to_rad(_n("stance_other_foot_degrees", 35.0))
	return PassWays.far_foot(facing, way, player.acts.near_leg, -good if to_right * good > limit and absf(to_right) < PI * 0.7 else good)


func update(delta: float, a: PlayerAnimator, limbs: LimbPlacer, place: Vector3, facing: Vector3, velocity: Vector3) -> void:
	var kicking := not a.action.is_empty() and a.lead > 0.0 and (_list("stance_actions").has(a.action))
	var own := a.clip == SidePass.CLIP and a.action == "pass" and a.lead > 0.0
	var own_ready := not own and a.held_way != Vector3.ZERO and ready > 0.0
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
	_turns._turn_to(self, delta, a, facing, velocity, now, kicking, own, own_ready)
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
		var known := own and a.meets != Vector3.INF and wait > 0.0
		var meets := _flat(a.meets if known else a.ball_at + a.ball_speed * wait)
		# An opponent has just knocked the ball away: he swings where it was, his body does not leap after it.
		var goes_on := own and a.action_time > delta * 1.5 and _meets != Vector3.INF
		var knocked := goes_on and meets.distance_to(_meets) > _stance_knocked
		from = _flat(a.meets_from) if known and (not goes_on or from == Vector3.INF) else from.move_toward(_flat(a.meets_from), _stance_follows * delta) if known else Vector3.INF
		if not knocked:
			if known and goes_on:
				# Touched a little, the ball or he: he goes there as fast as a body can, not in one picture.
				meets = _meets.move_toward(meets, _stance_follows * delta)
			_meets = meets if own else Vector3.INF
			ground.plan(meets, from if known else _flat(place + velocity * wait), _flat(velocity), a.kick_way if own else a.held_way,
				a.across if own else a.held_across, a.side if own else a.windup_side, size)
	_carries._carry_hips(self, delta, a, limbs, place, facing, velocity)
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
		_stands._choose_spot(self, a, place, facing, velocity, after, own)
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
			_strides = _in_his_step(limbs.foot_at[foot], _feet_speed[foot], limbs.foot_down[foot], place + velocity * a.lead, a.ball_at + a.ball_speed * a.lead, a.lead)
	if in_stride:
		if _strides == Vector3.INF:
			limbs.stand_weight = 0.0
			return
		_spot = _strides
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


## He passes in his stride: the other foot is not brought beside the ball, but it is down as he plays it, where his stride takes it. Carrying him
## now, it stays; on its way, it lands. `body`, `ball`: where they will be then. INF: it is too far behind by then, it goes on.
func _in_his_step(at: Vector3, goes: Vector3, down: bool, body: Vector3, ball: Vector3, seconds: float) -> Vector3:
	var there := _flat(at) if down else _flat(at + goes * seconds)
	var from := there - _flat(body)
	if down and (from.length() > _stance_stride_reach or there.distance_to(_flat(ball)) > _stance_stride_ball):
		return Vector3.INF
	return _flat(body) + from.limit_length(_stance_stride_reach)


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


var _hard_stand_lift: float = _n("hard_stand_lift", 0.35)
var _ready_step_lift: float = _n("ready_step_lift", 0.4)
var _stance_down_share: float = _n("stance_down_share", 0.55)
var _stance_follows: float = _n("stance_follows", 4.0)
var _stance_foot_change: float = _n("stance_foot_change", 9.0)
var _stance_foot_keeps: float = _n("stance_foot_keeps", 0.2)
var _stance_hold: float = _n("stance_hold", 0.1)
var _stance_knocked: float = _n("stance_knocked", 0.3)
var _stance_out: float = _n("stance_out", 0.12)
var _stance_stride_reach: float = _n("stance_stride_reach", 0.4)
var _stance_stride_ball: float = _n("stance_stride_ball", 0.95)
