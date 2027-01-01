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
## Where the ball was at the contact of the touch or kick in progress.
var _contact_at: Vector3 = Vector3.ZERO
var _ball_rolls: Vector3 = Vector3.ZERO
## Highest recent speed, to see when he brakes.
var _peak_speed: float = 0.0
## Where the ball he controls comes from (flat).
var _from: Vector3 = Vector3.ZERO
var _stance: KickStance = KickStance.new()
var _cut: CutStance = CutStance.new()
var _balance: BallStance = BallStance.new()
## How he leaned at the last picture (to his side, forward).
var _leaned: Vector2 = Vector2.ZERO
## He still straightens from a pass played first time (_straightens).
var _straightening: bool = false
var _head: HeadLook = HeadLook.new()
var _arms: CheerArms = CheerArms.new()
var _shape: KickShape = KickShape.new()
var _slide: SlideTackle = SlideTackle.new()
var _ready: PassReady = PassReady.new()
## The way the body is shown (radians): see _steady.
var _shown_way: float = 0.0
var _steady_off: float = 0.0
## The side of the opponent he leans on (to his right, ahead).
var _press: Vector2 = Vector2.ZERO
## When the next touch was expected at the last picture (s, -1: not known), and how much sooner they come.
var _expected: float = -1.0
var _early: float = 0.0
## Seconds between the last two touches, since the last one, and how far it was at the last picture.
var _every: float = 0.4
var _since: float = 0.0
var _touched: float = INF
## The way he faces, without turns of a full circle, and what his body still has to turn (_follow_way).
var _way: float = INF
var _behind: float = 0.0
var _turns: PoseCarryPlace = PoseCarryPlace.new()
## Seconds left of the way out of a warm-up movement (WarmUp).
var _warmed: float = 0.0
## How much he limps (0..1).
var _limp: float = 0.0
## Seconds left low on his legs after his last side step, and to which side.
var _low: float = 0.0
var _low_side: float = 1.0
## The movement shown at the last picture (its clip).
var _was: String = ""
## How far his body is turned from the ball he goes to (_chase_turn).
var _chase: float = 0.0
## Room his hips make for the ball he holds (_make_room), and the clock of his weight on one leg then the other.
## Where he holds the ball in his hands.
var _held_at: Vector3 = Vector3.UP
## How low he is on his legs in his guard, going back (0..1).
var _guard_low: float = 0.0
## How much of the recording's legs he keeps with a ball on his chest (0: his stride's).
var _chest_legs: float = 1.0
## How much the foot of a slide goes to the ball.
var _slide_weight: float = 0.0
var _last_step: float = 0.0
var _room: Vector3 = Vector3.ZERO
## How much he turns on the spot (SpotTurn), softly.
var _pivot: float = 0.0
## How much lower he is for a ball that is far from him (m).
var _stoops: float = 0.0
## The foot that played the ball at the last picture, and how much.
var _foot_was: float = 0.0
var _weight_was: float = 0.0
var _rests: float = 0.0
static var _men: int = 0


func _init(model: ModelBody, animator: PlayerAnimator) -> void:
	_model = model
	_a = animator
	# Two men who stand side by side do not move together.
	_men += 1
	_rests = fposmod(_men * 0.37, 1.0)
	_turns.slow = _way_slow
	_turns.reach = _way_far
	_turns.fastest = _way_fastest


## The 3D body: which cycle it plays, its leans, and where its feet, hands and head go.
func update(delta: float, speed: float, forward: float, sideways: float, facing: Vector3, velocity: Vector3) -> void:
	var limbs := _model.limbs
	_ready.update(delta, _a, _model.place())
	_stance.ready = _ready.amount
	_stance.size = _model.size_for(SidePass.CLIP)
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
		limbs.shift = _model.hips_beside(_a.clip, _a.action_time, _a.side < 0.0) \
			* RigPose.envelope(maxf(0.1, _a.action_time / _a.action_duration), 0.1, float(_model.setup_of(_a.clip).get("out", 0.92)))
	var behind := _follow_way(delta, facing)
	behind += _slide.turn(delta, _a, atan2(facing.x, facing.z) + behind)
	_model.turn(_stance.turn + _steady(delta, facing) + _cut.back.turn + behind + _chase_turn(delta, facing))
	# His legs go where he runs, from the way his body is shown.
	_behind = lerpf(_behind, behind, 1.0 - exp(-_travel_smoothing * delta))
	if _model.dress != null:
		_model.dress.blow(delta, velocity, _model.way())
	var side_steps := 0.0
	# Low side steps are for a defender or a keeper; somebody who places himself for a ball walks there, looking at it.
	var least := _side_step_min_speed if _a.guarding or _a.keeper else _side_step_free_speed
	if not _a.guarding and not _a.keeper and _low <= 0.0 and _a.accel < -_side_step_brakes:
		# He brakes and would be out of them at once: he does not go down for two steps.
		least += _side_step_brakes_room
	if _a.strafing and speed > least and speed < _side_step_max_speed \
			and absf(sideways) > absf(forward) * _side_step_ratio:
		side_steps = signf(sideways)
	side_steps = _keep_low(delta, side_steps, speed, sideways)
	var backward := forward < _backpedal_threshold * speed
	_model.steer = _steer(delta, speed)
	if limbs.support.air > 0.0 and speed > _meet_stride_speed:
		# His stride may wait for the ball only while a foot carries him: in the air nobody waits.
		_model.steer = maxf(_model.steer, 0.0)
	if speed > _meet_stride_speed and not backward and side_steps == 0.0:
		if _a.action.is_empty() and _was in (_cfg.get("meet_stride_after", []) as Array):
			_model.meet_stride(velocity.normalized(), delta)
		_model.watch_stride(velocity.normalized())
	_was = _a.action
	_model.advance(delta, speed, backward, _a.move, side_steps)
	_watch_for_stop(delta, speed)
	limbs.lean_forward = deg_to_rad(clampf(_a.accel * _accel_lean_per_ms2, -_brake_lean_max_degrees,
		_accel_lean_max_degrees))
	limbs.lean_side = deg_to_rad(_a.turn_lean) - deg_to_rad(_duel_lean()) * _a.side
	if _a.action in ["pass", "pass_long", "cross_wing", "volley", "roulette", "tackle_stand", "tackled", "receive_air", "receive_chest"] or _a.action.begins_with("celebrate") or TrickMove.is_one(_a.action):
		# These movements hold the body as they should.
		var own := RigPose.envelope(clampf(_a.action_time / _a.action_duration, 0.0, 1.0), 0.12, 0.6)
		limbs.lean_forward *= 1.0 - own
		limbs.lean_side *= 1.0 - own
	if (HardShot.is_one(_a.action) or SlideTackle.playing(_a) or _a.clip == SidePass.CLIP and _a.action == "pass") and _model.keeps(_a.clip, "own_arms"):
		# From its first picture on, not by the weight the movement before had (a control on the run): one picture later his hips would jump.
		var holds := _model.action_weight if _model.started == _a.started else 1.0
		limbs.lean_forward *= 1.0 - holds
		limbs.lean_side *= 1.0 - holds
	limbs.lean_forward = lerpf(limbs.lean_forward, deg_to_rad(_cut.lean_forward), _cut.amount)
	limbs.lean_side = lerpf(limbs.lean_side, deg_to_rad(_cut.lean_side), _cut.amount)
	if GetUp.playing(_a):
		# None of his run's from the first picture on: he has turned at once, they would lean him another way for one picture.
		limbs.lean_forward = 0.0
		limbs.lean_side = 0.0
	_limp = move_toward(_limp, 1.0 if _a.hurt else 0.0, delta * 2.0)
	if _limp > 0.0:
		# Over the bad leg (the right one) he drops to its side, quickly; on the good one he takes his time.
		var step := maxf(0.0, _model.over_right_leg())
		limbs.lean_side += deg_to_rad(_limp_lean_degrees) * step * _limp * _a.move
		limbs.lean_forward += deg_to_rad(_limp_forward_degrees) * (0.4 + 0.6 * step) * _limp * _a.move
	if _a.brace > 0.0:
		# He leans on the other one, a little lower on his legs (lean_side: + to his left).
		var to := _a.rival if _a.rival != Vector3.ZERO else facing
		var on_side := to.z * facing.x - to.x * facing.z
		_press = _press.lerp(Vector2(on_side, to.dot(facing)), 1.0 - exp(-8.0 * delta))
		limbs.lean_side -= deg_to_rad(lerpf(_brace_lean_degrees, _duel_lean_degrees, _a.duel)) * _press.x * _a.brace
		limbs.lean_forward += deg_to_rad(_brace_lean_degrees) * 0.25 * maxf(0.0, _press.y) * _a.brace
	_model.brace = smoothstep(0.0, 1.0, _a.brace) * _brace_arm_weight
	_model.brace_side = _a.brace_side
	_model.cheer = smoothstep(0.0, 1.0, _a.cheer) * _cheer_arm_weight
	_model.guard = move_toward(_model.guard, 1.0 if _a.guarding and _a.action.is_empty() else 0.0, delta * _guard_rate)
	_model.sliding = _a.action.begins_with("tackle") and _a.action != "tackle_stand"
	_last_step = delta
	_model.hands_under = _under_guard if _model.guard > 0.3 or side_steps != 0.0 and not _a.keeper and _a.action.is_empty() else -1.0
	if HardShot.is_one(_a.action) and _a.action_time > _a.lead and not _model.keeps(_a.clip, "own_arms"):
		_model.hands_under = _under_shot
	if absf(sideways) > 0.3 and _model.guard < 0.05:
		_model.guard_side = signf(sideways)
	# Turning on the spot his hips do not run ahead of him: his shoulders do.
	_pivot = lerpf(_pivot, _a.pivot if _a.action.is_empty() else 0.0, 1.0 - exp(-_pivot_rate * delta))
	limbs.shoulders_ahead = move_toward(limbs.shoulders_ahead, clampf(_a.pivot_left * _pivot_shoulders_share, -_pivot_shoulders_most, _pivot_shoulders_most) \
		* (_a.pivot if _a.action.is_empty() else 0.0), _pivot_shoulders_rate * delta)
	limbs.pivots = _pivot
	limbs.crouch = maxf(limbs.crouch, _pivot_crouch * _pivot)
	limbs.travel = move_toward(limbs.travel, 0.0 if side_steps != 0.0 or TurnBack.playing(_a) or GetUp.playing(_a) else (_a.travel + _stance.turn * _legs_run() + _behind) * _a.move * (1.0 - _pivot), delta * _travel_turn_rate)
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
		var still := _a.action.is_empty() and _a.move < 0.2 and not _a.keeper and _model.guard < 0.05 and _ready.amount <= 0.0 and _low <= 0.0
		# Getting ready for a pass, his knees bend at once.
		var rate := _posture_down_rate if _ready.amount > 0.0 or _a.action in ["pass", "pass_long"] else _posture_tall_rate
		limbs.posture.tall = move_toward(limbs.posture.tall, 1.0 if still else 0.0, delta * rate)
	var loose: Array = _cfg.get("plant_free_actions", [])
	var part: Array = (_cfg.get("plant_free_parts", {}) as Dictionary).get(_a.action, [])
	var steps_free := part.size() == 2 and _a.action_time > float(part[0]) and _a.action_time < float(part[1])
	limbs.plant = move_toward(limbs.plant, 0.0 if steps_free or loose.has(_a.action) and not (SlideTackle.playing(_a) and _slide.stands() or GetUp.playing(_a) and GetUp.stands(_a)) else 1.0, delta * _plant_weight_rate)
	_reach_for_ball()
	_goes_down_for_it(delta, limbs)
	_model.ball_drawn = _a.ball_at + Vector3.UP * (_model.ball_round - _ball_radius) if _a.ball_known and not _a.holding and not _a.calm else Vector3.INF
	_keeps_the_foot(delta)
	if _a.touch_time >= 0.0 and (_a.action.is_empty() or _a.action == "cut"):
		# His foot goes to the ball in a turn: his body stays over it. Leaning away from it on one leg he sat in the air.
		var share := lerpf(1.0, _reach_lean_share, limbs.foot_weight)
		limbs.lean_side *= share
		limbs.lean_forward = maxf(limbs.lean_forward, limbs.lean_forward * share)
	_make_room(delta)
	_shape.update(delta, _a, limbs)
	_model.open = _shape.arms
	_balance.first_time = _stance.soon
	_balance.update(delta, _a, _model, velocity)
	_straightens(delta, limbs)
	_model.kicking = _a.side if _shape.swinging or _a.striking() else 0.0
	_model.has_struck = _model.kicking != 0.0 and _a.action_time > _a.lead
	_arms.update(delta, _a, limbs, _model.place(), _model.way())
	_balance.hand_on(_a, _model, limbs)
	# With a ball on his chest his head does what it does in the recording.
	_head.update(delta, _a, _model.place(), _model.way(), loose.has(_a.action) or _a.action == ChestTouch.ACTION or _model.keeps(_a.clip, "own_head") or warms and not _a.calm)
	limbs.look_yaw = _head.yaw
	limbs.look_pitch = _head.pitch
	limbs.look_hold = _head.hold
	limbs.neck_most = deg_to_rad(_look_neck_most) if _a.calm else 0.0
	_model.started = _a.started
	_model.started_lead = _a.started_lead
	# Controlling the ball on the run, his legs keep running and only the foot goes to it.
	_model.action_weight = 1.0 if not _a.action in ["receive", "receive_air"] else lerpf(1.0, _receive_run_weight, smoothstep(1.2, 3.5, speed))
	if _a.action == WingCross.ACTION:
		_model.action_weight = WingCross.weight(_a.action_time - _a.lead, speed)
	elif _a.action in ["pass", "pass_long", "kick", "kick_power", "kick_hard", "kick_curl", "kick_placed", "kick_long", "chip", "volley", ChipPass.WING, ChipPass.AHEAD] or _a.clip == "receive_front":
		# Standing, the leg goes on after the ball to the end; running, his legs run again sooner.
		_model.action_weight = 1.0 - smoothstep(1.2, 3.5, speed) * smoothstep(_run_again("kick_run_through", 0.16), _run_again("kick_run_out", 0.4), _a.action_time - _a.lead)
		if _stance.in_stride:
			# In his stride: that foot plays the ball and comes down in front of him, his legs never stopped.
			_model.action_weight = 1.0 - smoothstep(_stride_through, _stride_out, _a.action_time - _a.lead)
		if _a.clip == SidePass.CLIP:
			var pace := _stance.ground.pace(speed)
			var legs := SidePass.weight(_a.action_time - _a.lead, pace, _stance.ground.leaves, true)
			_model.action_weight = SidePass.weight(_a.action_time - _a.lead, pace, _stance.ground.leaves, false)
			_model.stand_leaves = _stance.ground.leaves
			_model.legs_weight = legs / maxf(0.01, _model.action_weight)
		if HardShot.is_one(_a.action):
			_model.action_weight = HardShot.weight(_a.clip, _a.action_time - _a.lead, speed)
		if _a.clip == "receive_front":
			# Taken on the run (every player now, 0.9.19): his legs keep part of their stride until the ball.
			_model.action_weight = minf(_model.action_weight, lerpf(1.0, _receive_front_run_weight, smoothstep(1.2, 3.5, speed)))
	_model.own_legs = 1.0
	if _a.action == ChestTouch.ACTION:
		_model.own_legs = _chest_legs
		# Running on with the ball he leaves the movement sooner.
		_model.action_weight = 1.0 - (1.0 - _chest_legs) * smoothstep(_chest_run_through, _chest_run_out, _a.action_time - _a.lead)
	_model.stride_leg = move_toward(_model.stride_leg, 1.0 if _stance.in_stride else 0.0, delta * _stride_leg_rate) if not _stance.in_stride else 1.0
	_model.ready = smoothstep(0.0, 1.0, _ready.amount)
	_model.ready_far = smoothstep(0.0, 1.0, _ready.far)
	_model.ready_at = _ready.clock(_model.length_of(PassReady.CLIP))
	_model.apply(delta, _a.pose, "" if _a.action.is_empty() else _a.clip, _a.action_time, _a.action_duration, _a.side if not _a.action.is_empty() else _a.windup_side,
		_a.keeper, _a.windup, _a.windup_amount, _a.lead)


func can_stand(way: Vector3, degrees: float, foot: float, seconds: float, place: Vector3, velocity: Vector3, met: Vector3) -> bool:
	_stance.size = _model.size_for(SidePass.CLIP)
	var body := place + velocity * seconds
	return _stance.can_stand(_a.ball_at + _a.ball_speed * seconds if met == Vector3.INF else body + met, body, velocity, way, degrees, foot, seconds, met != Vector3.INF)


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


## Changing sides, a man stays low on his legs: the side steps go on through the moment when he stands still
## (side_step_hold_seconds), he does not stand up between the two.
func _keep_low(delta: float, side_steps: float, speed: float, sideways: float) -> float:
	if side_steps != 0.0:
		_low = _side_step_hold_seconds
		_low_side = side_steps
		return side_steps
	_low = maxf(0.0, _low - delta) if _a.strafing and _a.action.is_empty() and speed < _side_step_free_speed else 0.0
	if _low <= 0.0:
		return 0.0
	if absf(sideways) > 0.3:
		_low_side = signf(sideways)
	return _low_side


## How much his legs keep going the way he runs while his body turns to the ball's way: less in a curled shot, whose
## leg swings toward the goal (hard_travel_share).
func _legs_run() -> float:
	if _a.action != HardShot.CURL or _a.lead <= 0.0:
		return 1.0
	return lerpf(1.0, float(HardShot.value(_a.clip, "hard_travel_share", 0.3)), 1.0 - smoothstep(0.12, 0.4, _a.action_time - _a.lead))


## Waiting for a ball he hesitates by a few degrees, several times a second: the body does not show it.
## It stays within steady_degrees of where he faces, and comes back to it slowly.
func _steady(delta: float, facing: Vector3) -> float:
	var way := atan2(facing.x, facing.z)
	var most := deg_to_rad(_steady_degrees)
	if not _a.awaiting:
		# What is left of it goes away.
		most = minf(most, absf(_steady_off) * exp(-_steady_out_rate * delta))
	var off := clampf(wrapf(_shown_way - way, -PI, PI), -most, most) * exp(-_steady_rate * delta)
	_shown_way = way + off
	_steady_off = off
	return off


## A ball that has gone to one side: the game turns him to it for a few steps, then back. His body does not swing there
## and back: it stays between the ball and where he takes it (chase_share of the way), his feet go to it.
func _chase_turn(delta: float, facing: Vector3) -> float:
	var goal := 0.0
	if _a.carries != Vector3.ZERO and _a.action.is_empty():
		var most := deg_to_rad(_chase_turn_max)
		goal = clampf(wrapf(atan2(_a.carries.x, _a.carries.z) - atan2(facing.x, facing.z), -PI, PI), -most, most) * _chase_share
	_chase += clampf(goal - _chase, -_chase_rate * delta, _chase_rate * delta)
	return _chase


## The game turns him at once, or begins to turn him at full speed (a tackle that missed, a step-over): a body has
## weight, it follows within way_seconds. What is still to turn (radians), nothing in an ordinary turn.
func _follow_way(delta: float, facing: Vector3) -> float:
	var now := atan2(facing.x, facing.z)
	_way = now if _way == INF else _way + wrapf(now - _way, -PI, PI)
	if delta <= 0.0:
		return _turns.glide.value().y
	var seconds := _way_seconds
	if _a.lead > 0.0 and _a.action_time < _a.lead:
		# He faces the ball when he plays it.
		seconds = clampf((_a.lead - _a.action_time) * 0.8, 0.05, seconds)
	# What KickStance has already taken away is not followed as well, or his body would swing the other way and back.
	var at := Vector3(0.0, _way - _stance.kept, 0.0)
	return _turns.follow(delta, at, _turns.jumps(delta, at, _way_jump) and not _a.action.begins_with("celebrate") and not GetUp.playing(_a), seconds, INF).y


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
	return clampf(_model.stride_error(left) / left, -most, most)


## Shoulder duel: he leans into the opponent; the one who is pushed is thrown to the other side.
func _duel_lean() -> float:
	if _a.action != "shoulder" and _a.action != "stumble":
		return 0.0
	var t := clampf(_a.action_time / _a.action_duration, 0.0, 1.0)
	return _n(_a.action + "_lean_degrees", 0.0) * RigPose.envelope(t, 0.2, 0.45)


## The leading foot of a slide goes to the ball when it is near, and on through the place where it took it.
func _slide_to_ball(limbs: LimbPlacer) -> void:
	limbs.foot_side = _a.side
	var wanted := 1.0 if _a.poke_left > 0.0 else 0.0
	if _slide.aims(_a):
		var away := Vector3(_a.ball_at.x - _model.place().x, 0.0, _a.ball_at.z - _model.place().z)
		_contact_at = _a.ball_at
		wanted = (1.0 - smoothstep(_slide_foot_near, _slide_foot_far, away.length())) * smoothstep(0.0, 0.18, _a.action_time)
		if SlideTackle.playing(_a):
			wanted = _slide.foot_goes(_a, away, wanted)
	limbs.foot_follows = not _slide.aims(_a)
	# It goes there and comes back as a leg does, not at once.
	_slide_weight = move_toward(_slide_weight, wanted, _last_step * (_slide.foot_rate(_a) if wanted > _slide_weight else _slide_foot_out_rate))
	limbs.foot_weight = smoothstep(0.0, 1.0, _slide_weight)
	limbs.foot_goal = _contact_at


## The foot meets the ball at the contact of a touch or a kick, and stays with it just before; a
## standing tackle pokes at it; the keeper's hands go to it when he dives or catches.
func _reach_for_ball() -> void:
	var limbs := _model.limbs
	limbs.foot_weight = 0.0
	limbs.hands_weight = 0.0
	limbs.foot_on_top = false
	limbs.foot_stretches = 0.0
	limbs.foot_rolls = false
	limbs.foot_low = _a.action == "cut" or _a.action.is_empty() and _pivot > 0.05
	limbs.foot_follows = false
	limbs.foot_lands = false
	limbs.foot_rises = false
	limbs.knee_ahead = float(HardShot.value(_a.clip, "hard_knee_ahead", 0.6)) if HardShot.is_one(_a.action) else 0.0
	limbs.foot_open = 0.0
	if _a.action == HardShot.CURL and _a.lead > 0.0:
		# Turned out as the leg comes through, back after it has gone round the ball.
		var past := _a.action_time - _a.lead
		limbs.foot_open = deg_to_rad(float(HardShot.value(_a.clip, "hard_foot_open", 35.0))) \
			* (smoothstep(-0.12, -0.02, past) if past < 0.0 else 1.0 - smoothstep(0.1, 0.35, past))
	limbs.foot_under = _a.action == "receive_air"
	limbs.foot_inside = _a.kick_way if _a.action in ["pass", "pass_long", "cross_wing", "tackle_stand"] else Vector3.ZERO
	limbs.foot_heel = _a.kick_way if _a.clip == SidePass.CLIP and _a.action == "pass" and BackHeel.behind(_a.across) else Vector3.ZERO
	if _a.action == "receive":
		# The inside of the foot faces the ball that comes; it keeps that when the ball is dead.
		if _a.action_time <= _a.lead and _a.ball_speed.length() > 1.0:
			_from = -_a.ball_speed.normalized()
		limbs.foot_inside = _from
	if not _a.ball_known or _a.throwing():
		return
	var contact := -1.0
	var time := 0.0
	if _a.touch_time >= 0.0:
		contact = _a.touch_lead
		time = _a.touch_time
		limbs.foot_side = _a.touch_side
		if _pivot > 0.2 and _a.action.is_empty() and _a.wanted.length() > 0.3:
			# Turning on the spot: the inside of the foot plays it across him.
			limbs.foot_inside = _a.wanted.normalized()
		elif _a.touch_push != Vector3.ZERO:
			_plays_it_with(limbs)
	# He pushes the ball on before the end of his control or kick: that touch has the foot.
	var touch_again := contact >= 0.0 and _a.lead > 0.0 and _a.action_time - _a.touch_time > _a.lead + _reach_touch_again
	if touch_again:
		limbs.foot_under = false
		limbs.foot_inside = Vector3.ZERO
		limbs.foot_heel = Vector3.ZERO
	if not _a.action.is_empty() and _a.action != ChestTouch.ACTION and not touch_again and (_a.lead > 0.0 or _a.action == "tackle_stand"):
		contact = _a.lead if _a.lead > 0.0 else _a.action_duration * 0.4
		time = _a.action_time
		limbs.foot_side = _a.side
	if contact >= 0.0:
		# Controlling it, the foot stays on the ball while it dies.
		var with_ball := 0.0 if touch_again else _receive_hold_seconds if _a.action == "receive" else _receive_air_hold_seconds if _a.action == "receive_air" else 0.0
		if _a.action == WingCross.ACTION and not touch_again and time > contact - 0.008:
			# The ball has just left: his foot goes through the place where it was.
			if time <= contact + 0.008:
				_contact_at += Vector3(_ball_rolls.x, 0.0, _ball_rolls.z) / 60.0
		elif time <= contact + with_ball:
			_contact_at = _a.ball_at
			_ball_rolls = _a.ball_speed
			if not touch_again and HardShot.is_one(_a.action) and time < contact and contact < float(HardShot.value(_a.clip, "hard_lead_min", 0.2)):
				# First time: the ball that comes to him is met where it will be.
				_contact_at += _a.ball_speed * (contact - time)
			if not touch_again and _a.action in ["receive", "receive_air", "volley"] and time < contact:
				# It waits where the ball comes, not running after it.
				_contact_at += _a.ball_speed * (contact - time)
				if _a.action in ["receive_air", "volley"]:
					_contact_at.y += _a.ball_rise * (contact - time) - 0.5 * float(Config.get_value("ball", "gravity", 9.81)) * pow(contact - time, 2.0)
		var out := _reach_out_seconds
		var w := smoothstep(0.0, 1.0, time / contact) if time < contact else 1.0 - smoothstep(0.0, out, time - contact - with_ball)
		var ground := Vector3(_contact_at.x, 0.0, _contact_at.z).distance_to(Vector3(_model.place().x, 0.0, _model.place().z))
		limbs.foot_goal = _contact_at
		if (_a.action.is_empty() or touch_again) and _a.move > 0.5:
			# Pushing it on as he runs: his stride brings the foot, only what is missing is added at the end, then it goes on and lands.
			limbs.foot_follows = time > contact
			limbs.foot_lands = time > contact
			if time < contact:
				w = pow(clampf(1.0 - (contact - time) / _touch_reach_seconds, 0.0, 1.0), 2.0)
		if _a.touch_time >= 0.0 and _a.action == "cut" and time < contact:
			# In a cut it leaves the ground as late as it can: until then it carries him.
			w = smoothstep(0.0, 1.0, 1.0 - (contact - time) / minf(contact, _touch_cut_seconds))
		if not touch_again and time < contact and _a.action == "receive":
			# He waits on both feet: the foot goes out to the ball when it comes, it is not held out for it.
			w = smoothstep(_receive_reach_from, 1.0, time / contact)
		if not touch_again and time < contact and _a.action in SHOTS:
			# The leg swings back first: the foot goes to the ball in the last part.
			var late := float(HardShot.value(_a.clip, "hard_reach_from", 0.65)) if HardShot.is_one(_a.action) else _reach_kick_from
			if HardShot.is_one(_a.action):
				# First time, his foot still needs a moment to come to the ball.
				late = clampf(1.0 - float(HardShot.value(_a.clip, "hard_reach_seconds", 0.085)) / contact, 0.0, late)
			w = pow(clampf((time / contact - late) / (1.0 - late), 0.0, 1.0), 2.0)
		if not touch_again and (_a.action == "pass" or _a.action == "pass_long"):
			# The foot swings back first, comes faster and faster, and goes on a little after the ball.
			var through := maxf(0.0, time - contact)
			var long := _a.action == "pass_long"
			var from := _reach_long_from if long else _reach_inside_from
			var last := clampf((time / contact - from) / (1.0 - from), 0.0, 1.0)
			limbs.foot_follows = through > 0.0
			w = last * last if through <= 0.0 else 1.0 - smoothstep(0.0, _reach_inside_out, through)
			if _a.clip == SidePass.CLIP:
				# The movement brings the foot to the ball: only what is missing is added at the end, and it goes on through it.
				w = pow(clampf(1.0 - (contact - time) / _side("reach_seconds", 0.08), 0.0, 1.0), 2.0) if through <= 0.0 else 1.0 - smoothstep(0.0, _side("reach_out", 0.16), through)
			var reach := _reach_long_through if long else _reach_inside_through
			limbs.foot_goal += _a.kick_way * reach * (1.0 - exp(-through * _strike_speed() / reach))
			if long:
				limbs.foot_goal.y += _reach_long_lift * smoothstep(0.0, 0.1, through)
		if not touch_again and _a.action in SHOTS and time > contact:
			# The leg goes on through the ball, it does not stop where the ball was.
			limbs.foot_follows = true
			# After a chip on the run it goes down, he lands on it.
			limbs.foot_rises = not ChipPass.is_one(_a.action)
			limbs.foot_lands = ChipPass.is_one(_a.action)
			w = 1.0 - smoothstep(0.0, float(HardShot.value(_a.clip, "hard_reach_out", _reach_kick_out)), time - contact)
		if not touch_again and ChipPass.is_one(_a.action):
			# His toes come under the back of the ball, not into it.
			limbs.foot_goal -= _a.kick_way * float(HardShot.value(_a.clip, "chip_toes_behind", 0.0)) \
				+ Vector3.UP * float(HardShot.value(_a.clip, "chip_toes_under", 0.0))
		if not touch_again and _a.action == Volley.ACTION:
			# The recording brings the foot across to the ball: only what is missing is added at the end, and it goes on through.
			limbs.foot_follows = time > contact
			w = pow(clampf(1.0 - (contact - time) / _volley_reach_seconds, 0.0, 1.0), 2.0) if time < contact else 1.0 - smoothstep(0.0, _volley_reach_out, time - contact)
		if not touch_again and _a.action == WingCross.ACTION:
			# The movement brings the foot to the ball by itself: only what is missing is added at the end, and it goes on through it.
			limbs.foot_follows = time > contact
			w = pow(clampf(1.0 - (contact - time) / _wing_reach_seconds, 0.0, 1.0), 2.0) if time < contact else 1.0 - smoothstep(0.0, _wing_reach_out, time - contact)
		if not touch_again and time < contact and _a.kick_way != Vector3.ZERO:
			# It meets the ball at full speed: just before, it is still behind it, it does not wait there.
			limbs.foot_goal -= _a.kick_way * minf((contact - time) * _strike_speed(), _reach_strike_most)
		if _a.action.is_empty() or touch_again:
			w *= _model.touch_share
		limbs.foot_weight = w * (1.0 - smoothstep(_reach_foot_near, _reach_foot_far, ground))
	if (_a.sliding or _slide_weight > 0.0) and (_a.action == "tackle_run" or _a.action == "tackle"):
		_slide_to_ball(limbs)
	else:
		_slide_weight = 0.0
	if _a.action == "roulette":
		_soles_on_ball(limbs)
	elif TrickMove.is_one(_a.action):
		_trick_on_ball(limbs)
	_sole_rolls(limbs)
	if _a.keeper and (_cfg.get("reach_hands_actions", []) as Array).has(_a.action):
		var t := _a.action_time / _a.action_duration
		var near := 1.0 - smoothstep(_reach_hands_near, _reach_hands_far, _a.ball_at.distance_to(_model.place() + Vector3.UP))
		limbs.hands_goal = _a.ball_at
		limbs.hands_weight = near * RigPose.envelope(clampf(t, 0.0, 1.0), 0.15, 0.8)
		# Putting the ball down: his hands do not leave it before it is on the ground.
		if _a.action == "place" and _a.holding:
			limbs.hands_weight = 1.0
		elif _a.holding:
			# Once he has it, his hands stay on it until he throws it: it does not float in front of him.
			limbs.hands_weight = maxf(limbs.hands_weight, near * smoothstep(0.0, 0.15, t))
	elif _a.holding:
		limbs.hands_goal = _a.ball_at
		limbs.hands_weight = 1.0
		if _a.action == KeeperHands.DROP_KICK:
			# He lets the ball fall in front of his foot: his hands stay on it until it falls.
			var opens := _a.lead - BallInHand.falls(_held_at)
			limbs.hands_weight = 1.0 - smoothstep(opens, opens + _keeper_opens_seconds, _a.action_time)
		else:
			_held_at = _a.ball_at


## A touch that sends the ball another way: pushed to the side the inside (or the outside) of the foot is square behind it, the
## farther the ball the nearer to his toes; pushed back or stopped, his sole comes on top of it.
func _plays_it_with(limbs: LimbPlacer) -> void:
	var ahead := _model.way().z
	var turn := Vector3(ahead.x, 0.0, ahead.z).angle_to(_a.touch_push)
	if turn > _touch_sole_from:
		limbs.foot_on_top = true
	elif turn > _touch_inside_from:
		limbs.foot_inside = _a.touch_push
		limbs.foot_stretches = smoothstep(_touch_inside_near, _touch_inside_far, Vector2(_a.ball_at.x - _model.place().x, _a.ball_at.z - _model.place().z).length())


## A ball farther than his leg reaches from up there: his hips go down as his foot goes out to it, and come up again after.
func _goes_down_for_it(delta: float, limbs: LimbPlacer) -> void:
	var wanted := 0.0
	var plays := _a.touch_time >= 0.0 and _a.touch_time < _a.touch_lead + 0.03 or _a.sole_time >= 0.0 and _a.sole_time < _a.sole_lead + 0.1
	if plays and _a.ball_known and _a.action.is_empty():
		var size := _model.shape.size
		var out := Vector2(_a.ball_at.x - _model.place().x, _a.ball_at.z - _model.place().z).length() - _touch_shoe * size
		if out > 0.0:
			wanted = clampf(_touch_hips * size - sqrt(maxf(0.0, pow(_touch_leg * size, 2.0) - out * out)), 0.0, _touch_down_most)
	_stoops = lerpf(_stoops, wanted, 1.0 - exp(-(_touch_down_rate if wanted > _stoops else _touch_up_rate) * delta))
	limbs.crouch = maxf(limbs.crouch, _stoops)


## A pass played first time: what he leaned into his run goes as fast as a body straightens. Gone at once, his hips jumped aside.
func _straightens(delta: float, limbs: LimbPlacer) -> void:
	var asked := Vector2(limbs.lean_side, limbs.lean_forward)
	# He runs off out of it before he has straightened: on at the same pace until he leans as his run asks.
	_straightening = _stance.soon > 0.0 or _straightening and _a.action.is_empty()
	if _straightening:
		var most := deg_to_rad(lerpf(900.0, _stance_soon_straightens, _stance.soon) if _stance.soon > 0.0 else _stance_soon_leans) * delta
		limbs.lean_side = clampf(limbs.lean_side, _leaned.x - most, _leaned.x + most)
		limbs.lean_forward = clampf(limbs.lean_forward, _leaned.y - most, _leaned.y + most)
	_leaned = Vector2(limbs.lean_side, limbs.lean_forward)
	if _stance.soon <= 0.0 and _leaned.is_equal_approx(asked):
		_straightening = false


## Bent over the ball in his hands, his hips go back so that it stays in front of his chest.
func _make_room(delta: float) -> void:
	var limbs := _model.limbs
	var wanted := Vector3.ZERO
	if _a.holding and not _a.throwing():
		wanted = (_room + _model.ball_inside(_a.ball_at)).limit_length(_ball_room_most)
		if _model.ball_inside(_a.ball_at) == Vector3.ZERO:
			wanted *= 0.9
	_room = _room.lerp(wanted, 1.0 - exp(-_ball_room_rate * delta))
	# In his guard he goes back on bent legs (his side steps are low by themselves).
	_guard_low = move_toward(_guard_low, _model.guard * _a.move if _low <= 0.0 else 0.0, delta * _guard_rate)
	limbs.make_room = _room + _rest_on_a_leg(delta, limbs) + Vector3.DOWN * _guard_low * _guard_low_number


## Standing and waiting, his weight goes from one leg to the other, slowly, and stays there a while: the hips go over
## that foot and his shoulders come back over the middle. Nobody stands like a post.
func _rest_on_a_leg(delta: float, limbs: LimbPlacer) -> Vector3:
	var amount := smoothstep(0.0, 1.0, limbs.posture.tall) if limbs.posture != null else 0.0
	if amount <= 0.0:
		return Vector3.ZERO
	_rests = fposmod(_rests + delta / _rest_seconds, 1.0)
	var over := tanh(_rest_stays * sin(_rests * TAU)) * amount
	limbs.lean_side -= deg_to_rad(_rest_lean_degrees) * over
	return _model.way().x.normalized() * over * _rest_hips + Vector3.DOWN * absf(over) * _rest_down


## How fast the foot goes through the ball in this kick (m/s).
func _strike_speed() -> float:
	if HardShot.is_one(_a.action):
		return float(HardShot.value(_a.clip, "hard_strike_speed", 0.0))
	if _a.clip == SidePass.CLIP:
		return _side("strike_speed", 9.0)
	return float((_cfg.get("reach_strike_speeds", {}) as Dictionary).get(_a.action, 0.0))


## Turning, a touch that comes before the last one is over: the foot that is on its way goes on from there, it does not fall back.
func _keeps_the_foot(delta: float) -> void:
	var limbs := _model.limbs
	if limbs.foot_low and limbs.foot_side == _foot_was:
		limbs.foot_weight = maxf(limbs.foot_weight, _weight_was - delta / _touch_lets_go)
	_foot_was = limbs.foot_side
	_weight_was = limbs.foot_weight


## Turning right round on the spot: his sole comes onto the ball, rolls it back past his other foot (BallRound) and lets it go.
func _sole_rolls(limbs: LimbPlacer) -> void:
	if _a.sole_time < 0.0 or not _a.action.is_empty():
		return
	var ends := _a.sole_lead + _a.sole_seconds * _sole_until
	limbs.foot_weight = smoothstep(0.0, _a.sole_lead, _a.sole_time) if _a.sole_time < ends \
		else 1.0 - smoothstep(0.0, _sole_out_seconds, _a.sole_time - ends)
	limbs.foot_side = _a.sole_side
	limbs.foot_on_top = true
	limbs.foot_rolls = true
	limbs.foot_inside = Vector3.ZERO
	if _a.sole_time < ends:
		limbs.foot_goal = _a.ball_at
	else:
		limbs.foot_follows = true
		limbs.foot_lands = true


## A roulette: one sole after the other holds and drags the ball; the touch that follows starts before its end.
func _soles_on_ball(limbs: LimbPlacer) -> void:
	if _a.touch_time < 0.0 or _a.action_time < _a.touch_time:
		limbs.foot_weight = 0.0
	var blend := _reach_sole_blend
	for touch: Array in _cfg.get("reach_soles", []):
		var at := _a.action_time - _a.lead
		var w := smoothstep(float(touch[0]) - blend, float(touch[0]), at) \
			* (1.0 - smoothstep(float(touch[1]), float(touch[1]) + blend, at))
		if w > limbs.foot_weight:
			limbs.foot_weight = w
			limbs.foot_side = _a.side * float(touch[2])
			limbs.foot_goal = _a.ball_at
			limbs.foot_on_top = float(touch[0]) > 0.1


## A trick (TrickMove): the movement brings the foot to the ball, only what is missing is added while it plays it.
func _trick_on_ball(limbs: LimbPlacer) -> void:
	limbs.foot_weight = 0.0
	_model.passes_low = false
	for swing: Array in TrickMove.setup_of(_a.action).get("swings", []):
		if _a.action_time >= float(swing[0]) and _a.action_time < float(swing[1]):
			# That foot goes round the ball or to it, low over the ground: it does not stand there.
			limbs.foot_side = _a.side * float(swing[2])
			_model.passes_low = true
	for touch: Array in TrickMove.setup_of(_a.action).get("feet", []):
		var blend := float(touch[4]) if touch.size() > 4 else _reach_sole_blend
		var w := smoothstep(float(touch[0]) - blend, float(touch[0]), _a.action_time) \
			* (1.0 - smoothstep(float(touch[1]), float(touch[1]) + blend, _a.action_time))
		if w <= limbs.foot_weight:
			continue
		limbs.foot_weight = w
		limbs.foot_side = _a.side * float(touch[2])
		limbs.foot_goal = _a.ball_at
		limbs.foot_rolls = touch[3] == "sole"
		limbs.foot_on_top = limbs.foot_rolls
		# The inside or the outside of the foot, square behind the ball for the way it sends it (touch[5]: to the side of the trick or away from it).
		limbs.foot_inside = _a.kick_way.normalized() * float(touch[5]) if touch[3] == "side" else Vector3.ZERO
		limbs.foot_heel = _a.kick_way if touch[3] == "heel" else Vector3.ZERO


## Braking from a run: the recorded stop, dropped as soon as he goes again.
func _watch_for_stop(delta: float, speed: float) -> void:
	_peak_speed = maxf(speed, _peak_speed - _stop_peak_fall * delta)
	if _a.accel < -_stop_min_braking and _peak_speed > _stop_min_speed and speed < _peak_speed * 0.55 \
			and _a.action.is_empty() and absf(_a.travel) < 0.6:
		if not _model.stopping():
			_change_gait()
		_model.stop(false)
		_peak_speed = speed
	elif _a.accel < -_stop_min_braking and speed > _stop_run_speed and _a.wanted.length() < 0.2 \
			and _a.action.is_empty() and _a.touch_time < 0.0 and absf(_a.travel) < 0.6 and not _a.keeper and not _model.stopping():
		# Nothing asks him to go on: the foot that lands now already brakes him.
		_change_gait()
		_model.stop(true)
		_peak_speed = 0.0
	elif _a.accel > 2.0 and speed > _stop_cancel_speed or not _a.action.is_empty():
		if _model.stopping() and _a.action.is_empty():
			_change_gait()
		_model.cancel_stop()


## The cycle he runs with changes: from the pose he is in, unless a touch or a movement does it already.
func _change_gait() -> void:
	if _a.action.is_empty() and _a.touch_time < 0.0:
		_a.joins(-_carry_gait_seconds)


## Seconds after the ball when his legs start to run again, and when they run: a full kick has its own.
static func _side(key: String, fallback: float) -> float:
	return SidePass._n(key, fallback)


func _run_again(key: String, fallback: float) -> float:
	var shape: Dictionary = (_cfg.get("kick_shapes", {}) as Dictionary).get(_a.clip, {})
	return float(shape.get(key, _n(key, fallback)))


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _accel_lean_max_degrees: float = _n("accel_lean_max_degrees", 12.0)
var _accel_lean_per_ms2: float = _n("accel_lean_per_ms2", 0.8)
var _apart_wide_seconds: float = _n("apart_wide_seconds", 0.5)
var _backpedal_threshold: float = _n("backpedal_threshold", -0.4)
var _ball_room_most: float = _n("ball_room_most", 0.2)
var _ball_room_rate: float = _n("ball_room_rate", 20.0)
var _brace_arm_weight: float = _n("brace_arm_weight", 0.8)
var _brace_lean_degrees: float = _n("brace_lean_degrees", 7.0)
var _brake_lean_max_degrees: float = _n("brake_lean_max_degrees", 9.0)
var _carry_gait_seconds: float = _n("carry_gait_seconds", 0.22)
var _chase_rate: float = _n("chase_rate", 7.0)
var _chase_share: float = _n("chase_share", 0.65)
var _chase_turn_max: float = _n("chase_turn_max", 70.0)
var _cheer_arm_weight: float = _n("cheer_arm_weight", 0.9)
var _chest_feet_near: float = _n("chest_feet_near", 0.5)
var _chest_run_out: float = _n("chest_run_out", 0.6)
var _chest_run_through: float = _n("chest_run_through", 0.3)
var _duel_lean_degrees: float = _n("duel_lean_degrees", 14.0)
var _guard_low_number: float = _n("guard_low", 0.1)
var _guard_rate: float = _n("guard_rate", 5.0)
var _keeper_opens_seconds: float = _n("keeper_opens_seconds", 0.12)
var _limp_forward_degrees: float = _n("limp_forward_degrees", 5.0)
var _limp_lean_degrees: float = _n("limp_lean_degrees", 7.0)
var _look_neck_most: float = _n("look_neck_most", 55.0)
var _meet_stride_speed: float = _n("meet_stride_speed", 1.2)
var _plant_weight_rate: float = _n("plant_weight_rate", 8.0)
var _posture_down_rate: float = _n("posture_down_rate", 9.0)
var _posture_tall_rate: float = _n("posture_tall_rate", 3.0)
var _reach_foot_far: float = _n("reach_foot_far", 1.15)
var _reach_foot_near: float = _n("reach_foot_near", 0.8)
var _reach_hands_far: float = _n("reach_hands_far", 2.4)
var _reach_hands_near: float = _n("reach_hands_near", 1.5)
var _reach_inside_from: float = _n("reach_inside_from", 0.5)
var _reach_inside_out: float = _n("reach_inside_out", 0.2)
var _reach_inside_through: float = _n("reach_inside_through", 0.25)
var _reach_kick_from: float = _n("reach_kick_from", 0.5)
var _reach_kick_out: float = _n("reach_kick_out", 0.2)
var _reach_lean_share: float = _n("reach_lean_share", 0.25)
var _reach_long_from: float = _n("reach_long_from", 0.68)
var _reach_long_lift: float = _n("reach_long_lift", 0.14)
var _reach_long_through: float = _n("reach_long_through", 0.42)
var _reach_out_seconds: float = _n("reach_out_seconds", 0.1)
var _reach_sole_blend: float = _n("reach_sole_blend", 0.08)
var _reach_strike_most: float = _n("reach_strike_most", 0.6)
var _reach_touch_again: float = _n("reach_touch_again", 0.1)
var _receive_air_hold_seconds: float = _n("receive_air_hold_seconds", 0.3)
var _receive_front_run_weight: float = _n("receive_front_run_weight", 0.6)
var _receive_hold_seconds: float = _n("receive_hold_seconds", 0.18)
var _receive_reach_from: float = _n("receive_reach_from", 0.4)
var _receive_run_weight: float = _n("receive_run_weight", 0.3)
var _rest_down: float = _n("rest_down", 0.007)
var _rest_hips: float = _n("rest_hips", 0.04)
var _rest_lean_degrees: float = _n("rest_lean_degrees", 1.6)
var _rest_seconds: float = _n("rest_seconds", 6.5)
var _rest_stays: float = _n("rest_stays", 1.8)
var _side_step_brakes: float = _n("side_step_brakes", 2.0)
var _side_step_brakes_room: float = _n("side_step_brakes_room", 0.6)
var _side_step_free_speed: float = _n("side_step_free_speed", 2.0)
var _side_step_hold_seconds: float = _n("side_step_hold_seconds", 0.4)
var _side_step_max_speed: float = _n("side_step_max_speed", 3.6)
var _side_step_min_speed: float = _n("side_step_min_speed", 0.4)
var _side_step_ratio: float = _n("side_step_ratio", 1.3)
var _slide_foot_far: float = _n("slide_foot_far", 1.7)
var _slide_foot_near: float = _n("slide_foot_near", 0.95)
var _slide_foot_out_rate: float = _n("slide_foot_out_rate", 3.5)
var _steady_degrees: float = _n("steady_degrees", 7.0)
var _steady_out_rate: float = _n("steady_out_rate", 10.0)
var _steady_rate: float = _n("steady_rate", 3.0)
var _stop_cancel_speed: float = _n("stop_cancel_speed", 1.2)
var _stop_min_braking: float = _n("stop_min_braking", 6.0)
var _stop_min_speed: float = _n("stop_min_speed", 2.6)
var _stop_peak_fall: float = _n("stop_peak_fall", 8.0)
var _stop_run_speed: float = _n("stop_run_speed", 3.2)
var _stride_leg_rate: float = _n("stride_leg_rate", 12.0)
var _stride_out: float = _n("stride_out", 0.16)
var _stride_through: float = _n("stride_through", 0.02)
var _support_air_cut: float = _n("support_air_cut", 0.07)
var _support_air_seconds: float = _n("support_air_seconds", 0.16)
var _ball_radius: float = float(Config.get_value("ball", "radius", 0.11))
var _touch_down_most: float = _n("touch_down_most", 0.16)
var _touch_down_rate: float = _n("touch_down_rate", 22.0)
var _touch_hips: float = _n("touch_hips", 0.78)
var _touch_leg: float = _n("touch_leg", 0.82)
var _touch_shoe: float = _n("touch_shoe", 0.33)
var _touch_up_rate: float = _n("touch_up_rate", 8.0)
var _touch_inside_far: float = _n("touch_inside_far", 0.75)
var _touch_inside_from: float = deg_to_rad(_n("touch_inside_from", 45.0))
var _touch_inside_near: float = _n("touch_inside_near", 0.45)
var _touch_sole_from: float = deg_to_rad(_n("touch_sole_from", 125.0))
var _touch_lets_go: float = _n("touch_lets_go", 0.12)
var _stance_soon_leans: float = _n("stance_soon_leans", 90.0)
var _stance_soon_straightens: float = _n("stance_soon_straightens", 40.0)
var _pivot_crouch: float = _n("pivot_crouch", 0.04)
var _pivot_rate: float = _n("pivot_rate", 18.0)
var _pivot_shoulders_most: float = deg_to_rad(_n("pivot_shoulders_most", 24.0))
var _pivot_shoulders_rate: float = _n("pivot_shoulders_rate", 4.0)
var _pivot_shoulders_share: float = _n("pivot_shoulders_share", 0.5)
var _sole_out_seconds: float = _n("sole_out_seconds", 0.12)
var _sole_until: float = _n("sole_until", 0.75)
var _touch_reach_seconds: float = _n("touch_reach_seconds", 0.16)
var _touch_cut_seconds: float = _n("touch_cut_seconds", 0.14)
var _touch_steer_min_speed: float = _n("touch_steer_min_speed", 0.8)
var _touch_stride_catch: float = _n("touch_stride_catch", 0.9)
var _touch_stride_steer: float = _n("touch_stride_steer", 0.25)
var _touch_stride_steer_walk: float = _n("touch_stride_steer_walk", 0.5)
var _travel_smoothing: float = _n("travel_smoothing", 12.0)
var _travel_turn_rate: float = _n("travel_turn_rate", 9.0)
var _under_guard: float = _n("under_guard", 0.18)
var _under_shot: float = _n("under_shot", 0.1)
var _volley_reach_out: float = _n("volley_reach_out", 0.2)
var _volley_reach_seconds: float = _n("volley_reach_seconds", 0.12)
var _warm_feet_near: float = _n("warm_feet_near", 0.9)
var _warm_feet_wait: float = _n("warm_feet_wait", 0.3)
var _way_far: float = _n("way_far", 0.35)
var _way_fastest: float = _n("way_fastest", 12.0)
var _way_jump: float = _n("way_jump", 5.0)
var _way_seconds: float = _n("way_seconds", 0.18)
var _way_slow: float = _n("way_slow", 60.0)
var _wing_reach_out: float = _n("wing_reach_out", 0.2)
var _wing_reach_seconds: float = _n("wing_reach_seconds", 0.1)
