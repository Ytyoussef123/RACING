class_name ModelDriver
extends RefCounted
## Tells the 3D body (ModelBody, LimbPlacer) what the player is doing, every frame (look only): which
## cycle to play, when he brakes, how he leans, and where his feet, hands and head go for the ball.
## Reads PlayerAnimator, which keeps the state. Numbers: data/config/animation.json.

## The kicks whose leg goes on through the ball.
const SHOTS: Array[String] = ["kick", "kick_power", "kick_hard", "kick_curl", "kick_placed", "kick_long", "kick_keeper", "chip", ChipPass.WING, ChipPass.AHEAD]

var _model: ModelBody
var _a: PlayerAnimator
var _cfg: Dictionary = Config.get_section("animation")
## How he goes: stands, walks, runs, steps to the side, stops...
var _going: Going
## Where his feet and hands go for the ball, how he leans, which way his body is shown, how much of a recording is played.
var _reach: BallReach = BallReach.new()
var _holds: BallHold = BallHold.new()
var _leans: BodyLean = BodyLean.new()
var _turning: BodyWay = BodyWay.new()
var _weighs: ActWeight = ActWeight.new()
var _stance: KickStance = KickStance.new()
var _cut: CutStance = CutStance.new()
var _balance: BallStance = BallStance.new()
var _head: HeadLook = HeadLook.new()
var _arms: CheerArms = CheerArms.new()
var _shape: KickShape = KickShape.new()
var _slide: SlideTackle = SlideTackle.new()
var _ready: PassReady = PassReady.new()
## When the next touch was expected at the last picture (s, -1: not known), and how much sooner they come.
var _expected: float = -1.0
var _early: float = 0.0
## Seconds between the last two touches, since the last one, and how far it was at the last picture.
var _every: float = 0.4
var _since: float = 0.0
var _touched: float = INF
## Seconds left of the way out of a warm-up movement (WarmUp).
var _warmed: float = 0.0
## The movement shown at the last picture (its clip).
var _was: String = ""
## How low he is on his legs in his guard, going back (0..1).
var _guard_low: float = 0.0
## How much of the recording's legs he keeps with a ball on his chest (0: his stride's).
var _chest_legs: float = 1.0
## How much he turns on the spot (SpotTurn), softly.
var _pivot: float = 0.0
static var _men: int = 0


func _init(model: ModelBody, animator: PlayerAnimator) -> void:
	_model = model
	_a = animator
	_going = Going.new(model, animator)
	# Two men who stand side by side do not move together.
	_men += 1
	_leans._rests = fposmod(_men * 0.37, 1.0)
	_turning._turns.slow = _way_slow
	_turning._turns.reach = _way_far
	_turning._turns.fastest = _way_fastest


## The 3D body: which cycle it plays, its leans, and where its feet, hands and head go.
func update(delta: float, speed: float, forward: float, sideways: float, facing: Vector3, velocity: Vector3) -> void:
	var limbs := _model.limbs
	_ready.update(delta, _a, _model.place())
	_stance.ready = _ready.amount
	_stance.size = _model.recordings.size_for(_model, SidePass.CLIP)
	_model.across = _a.across
	_model.ready_side = _a.held_way != Vector3.ZERO
	_model.ready_across = _a.held_across
	_stance.update(delta, _a, limbs, _model.place(), facing, velocity)
	_cut.update(delta, _a, _model, facing, velocity)
	_on_his_chest(delta, limbs, facing)
	_slide.update(delta, _a, _model, velocity)
	GetUp.update(_a, _model, velocity)
	limbs.drops = not SlideTackle.playing(_a) and not GetUp.playing(_a)
	if SlideTackle.playing(_a):
		limbs.shift = _slide.shift()
	var warms := WarmUp.is_one(_a.action)
	_warmed = _apart_wide_seconds if warms else maxf(0.0, _warmed - delta)
	_model.hands_wide = _warmed > 0.0 and not warms
	if warms:
		# On the spot: his feet stay, his hips go over them as recorded.
		limbs.shift = _model.recordings.hips_beside(_model, _a.clip, _a.action_time, _a.side < 0.0) \
			* RigPose.envelope(maxf(0.1, _a.action_time / _a.action_duration), 0.1, float(_model.recordings.setup_of(_a.clip).get("out", 0.92)))
	var behind := _turning._follow_way(self, delta, facing)
	behind += _slide.turn(delta, _a, atan2(facing.x, facing.z) + behind)
	_model.turn(_stance.turn + _turning._steady(self, delta, facing) + _cut.back.turn + behind + _turning._chase_turn(self, delta, facing))
	# His legs go where he runs, from the way his body is shown.
	_turning._behind = lerpf(_turning._behind, behind, 1.0 - exp(-_travel_smoothing * delta))
	if _model.dress != null:
		_model.dress.blow(delta, velocity, _model.way())
	_going.choose(delta, speed, forward, sideways)
	var side_steps := _going.side
	var backward := _going.backward
	_model.stride.steer = _steer(delta, speed)
	if limbs.support.air > 0.0 and speed > _meet_stride_speed:
		# His stride may wait for the ball only while a foot carries him: in the air nobody waits.
		_model.stride.steer = maxf(_model.stride.steer, 0.0)
	if speed > _meet_stride_speed and not backward and side_steps == 0.0:
		if _a.action.is_empty() and _was in (_cfg.get("meet_stride_after", []) as Array):
			_model.stride.meet_stride(_model, velocity.normalized(), delta)
			_going._joins()
		_model.stride.watch_stride(_model, velocity.normalized())
	_was = _a.action
	_model.stride.tired = _a.tired
	_model.stride.advance(_model, delta, speed, backward, _a.move, side_steps)
	_going.finish(delta, speed)
	_leans._lean(self, delta, limbs, facing)
	_model.brace = smoothstep(0.0, 1.0, _a.brace) * _brace_arm_weight
	_model.brace_side = _a.brace_side
	_model.cheer = smoothstep(0.0, 1.0, _a.cheer) * _cheer_arm_weight
	_model.guard = move_toward(_model.guard, 1.0 if _a.guarding and _a.action.is_empty() else 0.0, delta * _guard_rate)
	_model.sliding = _a.action.begins_with("tackle") and _a.action != "tackle_stand"
	_reach._last_step = delta
	_model.hands_under = _under_guard if _model.guard > 0.3 or side_steps != 0.0 and not _a.keeper and _a.action.is_empty() else -1.0
	if HardShot.is_one(_a.action) and _a.action_time > _a.lead and not _model.recordings.keeps(_a.clip, "own_arms"):
		_model.hands_under = _under_shot
	if absf(sideways) > 0.3 and _model.guard < 0.05:
		_model.guard_side = signf(sideways)
	# Turning on the spot his hips do not run ahead of him: his shoulders do.
	_pivot = lerpf(_pivot, _a.pivot if _a.action.is_empty() else 0.0, 1.0 - exp(-_pivot_rate * delta))
	limbs.shoulders_ahead = move_toward(limbs.shoulders_ahead, clampf(_a.pivot_left * _pivot_shoulders_share, -_pivot_shoulders_most, _pivot_shoulders_most) \
		* (_a.pivot if _a.action.is_empty() else 0.0), _pivot_shoulders_rate * delta)
	limbs.pivots = _pivot
	limbs.crouch = maxf(limbs.crouch, maxf(_pivot_crouch * _pivot, _model.stride.passage.sits(-_a.accel / maxf(1.0, _a.brakes))))
	limbs.travel = move_toward(limbs.travel, 0.0 if side_steps != 0.0 or TurnBack.playing(_a) or GetUp.playing(_a) else (_a.travel + _stance.turn * _turning._legs_run(self) + _turning._behind) * _a.move * (1.0 - _pivot * (1.0 - _model.stride.passage.weight)), delta * _travel_turn_rate)
	if _a.action == WingCross.ACTION or _a.action == Volley.ACTION or ChipPass.is_one(_a.action):
		# His hips and chest are where the movement puts them.
		limbs.travel *= 1.0 - _model.action_weight * smoothstep(0.0, 0.08 if _a.action == WingCross.ACTION else maxf(0.08, _a.lead), _a.action_time)
	# A ball comes on his chest: his feet go where they are in the recording, with small steps; after it he goes on.
	var on_chest := _chest_legs * (1.0 - smoothstep(0.04, 0.12, _a.action_time - _a.lead)) if _a.action == ChestTouch.ACTION else 0.0
	limbs.standing = maxf(1.0 - _a.move, on_chest)
	limbs.feet_near = lerpf(1.0, _chest_feet_near, on_chest)
	limbs.hips_even = warms
	limbs.feet_leave = warms and _a.action_time > _warm_feet_wait
	if warms:
		limbs.feet_near = _warm_feet_near
	# Only with the ball or in a movement: a plain run lands by itself.
	limbs.supports = (_a.has_ball or not _a.action.is_empty()) and not (_cfg.get("support_free_actions", []) as Array).has(_a.action)
	limbs.strikes = _a.striking()
	_model.goes = Vector3(velocity.x, 0.0, velocity.z)
	_model.may_fly = (_cfg.get("down_free_actions", []) as Array).has(_a.action)
	limbs.air_most = _support_air_cut if _a.action == "cut" and _a.has_ball else _support_air_seconds
	if limbs.posture != null:
		limbs.posture.low = move_toward(limbs.posture.low, 1.0 if TurnBack.playing(_a) or _model.stride.passage.playing() else 0.0, delta * _posture_low_rate)
		var still := _a.action.is_empty() and _a.move < 0.2 and not _a.keeper and _model.guard < 0.05 and _ready.amount <= 0.0 and _going.low <= 0.0
		# Getting ready for a pass, his knees bend at once.
		var rate := _posture_down_rate if _ready.amount > 0.0 or _a.action in ["pass", "pass_long"] else _posture_tall_rate
		limbs.posture.tall = move_toward(limbs.posture.tall, 1.0 if still else 0.0, delta * rate)
	var loose: Array = _cfg.get("plant_free_actions", [])
	var part: Array = (_cfg.get("plant_free_parts", {}) as Dictionary).get(_a.action, [])
	var steps_free := part.size() == 2 and _a.action_time > float(part[0]) and _a.action_time < float(part[1])
	limbs.plant = move_toward(limbs.plant, 0.0 if steps_free or loose.has(_a.action) and not (SlideTackle.playing(_a) and _slide.stands() or GetUp.playing(_a) and GetUp.stands(_a)) else 1.0, delta * _plant_weight_rate)
	_reach._reach_for_ball(self)
	_holds._goes_down_for_it(self, delta, limbs)
	_model.ball_drawn = _a.ball_at + Vector3.UP * (_model.ball_round - _ball_radius) if _a.ball_known and not _a.holding and not _a.calm else Vector3.INF
	_reach._keeps_the_foot(self, delta)
	if _a.touch_time >= 0.0 and (_a.action.is_empty() or _a.action == "cut"):
		# His foot goes to the ball in a turn: his body stays over it. Leaning away from it on one leg he sat in the air.
		var share := lerpf(1.0, _reach_lean_share, limbs.foot_weight)
		limbs.lean_side *= share
		limbs.lean_forward = maxf(limbs.lean_forward, limbs.lean_forward * share)
	_holds._make_room(self, delta)
	_shape.update(delta, _a, limbs)
	_model.open = _shape.arms
	_balance.first_time = _stance.soon
	_balance.update(delta, _a, _model, velocity)
	_leans._straightens(self, delta, limbs)
	_leans._with_weight(self, delta, limbs)
	_model.kicking = _a.side if _shape.swinging or _a.striking() else 0.0
	_model.has_struck = _model.kicking != 0.0 and _a.action_time > _a.lead
	_arms.update(delta, _a, limbs, _model.place(), _model.way())
	_balance.hand_on(_a, _model, limbs)
	# With a ball on his chest his head does what it does in the recording.
	_head.update(delta, _a, _model.place(), _model.way(), loose.has(_a.action) or _a.action == ChestTouch.ACTION or _model.recordings.keeps(_a.clip, "own_head") or warms and not _a.calm)
	limbs.look_yaw = _head.yaw
	limbs.look_pitch = _head.pitch
	limbs.look_hold = _head.hold
	limbs.neck_most = deg_to_rad(_look_neck_most) if _a.calm else 0.0
	_model.started = _a.started
	_model.started_lead = _a.started_lead
	_weighs._weigh_act(self, speed)
	_model.stride_leg = move_toward(_model.stride_leg, 1.0 if _stance.in_stride else 0.0, delta * _stride_leg_rate) if not _stance.in_stride else 1.0
	_model.ready = smoothstep(0.0, 1.0, _ready.amount)
	_model.ready_far = smoothstep(0.0, 1.0, _ready.far)
	_model.ready_at = _ready.clock(_model.recordings.length_of(PassReady.CLIP))
	_model.apply(delta, _a.pose, "" if _a.action.is_empty() else _a.clip, _a.action_time, _a.action_duration, _a.side if not _a.action.is_empty() else _a.windup_side,
		_a.keeper, _a.windup, _a.windup_amount, _a.lead)


func can_stand(way: Vector3, degrees: float, foot: float, seconds: float, place: Vector3, velocity: Vector3, met: Vector3, from: Vector3) -> bool:
	_stance.size = _model.recordings.size_for(_model, SidePass.CLIP)
	var body := place + velocity * seconds if met == Vector3.INF else from
	return _stance.can_stand(_a.ball_at + _a.ball_speed * seconds if met == Vector3.INF else met, body, velocity, way, degrees, foot, seconds, met != Vector3.INF)


func swings_back(foot: float, seconds: float, place: Vector3, facing: Vector3) -> float:
	return _stance.swings_back(foot, seconds, place, facing)


func foot_from_ball(foot: float, facing: Vector3) -> float:
	return _stance.foot_from(foot, _a.ball_at, facing)


## A ball on his chest: his feet stay where they are in the recording, so his hips go back and to the side over them as they
## do there, and what the ball misses his chest by is made up by his body. Running, his legs run on.
func _on_his_chest(delta: float, limbs: LimbPlacer, facing: Vector3) -> void:
	if _a.action != ChestTouch.ACTION or _a.chest == null:
		_chest_legs = 1.0
		return
	var speed := Vector2(_a.moves.x, _a.moves.z).length()
	var wanted := ChestBall.legs_at(speed)
	var since := _a.action_time - _a.lead
	_chest_legs = wanted if _a.action_time <= delta * 1.5 else move_toward(_chest_legs, wanted, ChestBall.number("chest_legs_rate", 6.0) * delta)
	var tall := _model.tall()
	var goes := ChestBall.hips_way(since) * tall * _chest_legs
	var to_ball := _a.kick_way if _a.kick_way != Vector3.ZERO else facing
	var aside := Vector3(-to_ball.z, 0.0, to_ball.x) * _a.side
	var meets := smoothstep(0.0, _a.lead, _a.action_time) if since < 0.0 else 1.0 - smoothstep(0.08, 0.4, since)
	limbs.shift = to_ball * goes.x + aside * goes.y * maxf(0.0, _a.chest.turns) + _a.chest.off * meets


## Running with the ball, his stride is stretched or shortened a little so that a foot is swinging
## forward when he reaches the ball: how much faster (+) or slower (-) the cycle must go.
func _steer(delta: float, speed: float) -> float:
	if not _a.has_ball or speed < _touch_steer_min_speed or not _a.action.is_empty():
		_expected = -1.0
		return 0.0
	var touching := _a.touch_time >= 0.0
	_since += delta
	if touching and _a.touch_time < _touched:
		_every = clampf(_since, 0.2, 1.0)
		_since = _a.touch_time
	_touched = _a.touch_time if touching else INF
	if touching and _expected > 0.0:
		# The touch began sooner or later than expected: the next one is expected better.
		_early = clampf(lerpf(_early, _expected - _a.touch_lead, 0.8), -0.25, 0.25)
	_expected = -1.0
	var left := _a.touch_lead - _a.touch_time
	if not touching:
		left = _a.ball_meets
		if left > 0.0:
			_expected = left
			left = maxf(0.03, left - _early)
		else:
			# Walking, the ball is always near: he touches it at regular times.
			left = _every - _since + _a.touch_lead
	if left <= 0.02 or left > 1.0:
		return 0.0
	# The touch has begun: the foot that plays it is brought in front in time.
	var most := _touch_stride_catch if touching else lerpf(_touch_stride_steer_walk, _touch_stride_steer, smoothstep(1.8, 3.0, speed))
	return clampf(_model.stride.stride_error(left) / left, -most, most)


## Seconds after the ball when his legs start to run again, and when they run: a full kick has its own.
static func _side(key: String, fallback: float) -> float:
	return SidePass._n(key, fallback)


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


var _apart_wide_seconds: float = _n("apart_wide_seconds", 0.5)
var _brace_arm_weight: float = _n("brace_arm_weight", 0.8)
var _cheer_arm_weight: float = _n("cheer_arm_weight", 0.9)
var _chest_feet_near: float = _n("chest_feet_near", 0.5)
var _guard_rate: float = _n("guard_rate", 5.0)
var _look_neck_most: float = _n("look_neck_most", 55.0)
var _meet_stride_speed: float = _n("meet_stride_speed", 1.2)
var _plant_weight_rate: float = _n("plant_weight_rate", 8.0)
var _posture_down_rate: float = _n("posture_down_rate", 9.0)
var _posture_low_rate: float = _n("posture_low_rate", 5.0)
var _posture_tall_rate: float = _n("posture_tall_rate", 3.0)
var _reach_lean_share: float = _n("reach_lean_share", 0.25)
var _stride_leg_rate: float = _n("stride_leg_rate", 12.0)
var _support_air_cut: float = _n("support_air_cut", 0.07)
var _support_air_seconds: float = _n("support_air_seconds", 0.16)
var _ball_radius: float = float(Config.get_value("ball", "radius", 0.11))
var _pivot_crouch: float = _n("pivot_crouch", 0.04)
var _pivot_rate: float = _n("pivot_rate", 18.0)
var _pivot_shoulders_most: float = deg_to_rad(_n("pivot_shoulders_most", 24.0))
var _pivot_shoulders_rate: float = _n("pivot_shoulders_rate", 4.0)
var _pivot_shoulders_share: float = _n("pivot_shoulders_share", 0.5)
var _touch_steer_min_speed: float = _n("touch_steer_min_speed", 0.8)
var _touch_stride_catch: float = _n("touch_stride_catch", 0.9)
var _touch_stride_steer: float = _n("touch_stride_steer", 0.25)
var _touch_stride_steer_walk: float = _n("touch_stride_steer_walk", 0.5)
var _travel_smoothing: float = _n("travel_smoothing", 12.0)
var _travel_turn_rate: float = _n("travel_turn_rate", 9.0)
var _under_guard: float = _n("under_guard", 0.18)
var _under_shot: float = _n("under_shot", 0.1)
var _warm_feet_near: float = _n("warm_feet_near", 0.9)
var _warm_feet_wait: float = _n("warm_feet_wait", 0.3)
var _way_far: float = _n("way_far", 0.35)
var _way_fastest: float = _n("way_fastest", 12.0)
var _way_slow: float = _n("way_slow", 60.0)
