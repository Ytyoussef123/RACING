class_name PlayerAnimator
extends RefCounted
## Procedural animation of the jointed body (PlayerRig), look only. Every frame it builds a RigPose:
##  - walking (slow) blends into running (faster): smaller swings, nearly straight arms, upright,
##    the body highest in mid-step instead of in flight;
##  - running cycle from the distance covered: thighs and knees (the knee folds in the swing),
##    opposite arms with bent elbows, hips and shoulders twisting against each other, bob;
##  - idle stance when standing (keepers: ready stance), breathing and weight shift;
##  - whole-body lean with acceleration, and into turns;
##  - when the player moves at an angle to where he faces (turning, back-pedalling), the hips turn
##    toward the way he goes and the legs step that way, so the feet don't slide;
##  - dribble touch: the foot reaches the ball when the touch lands (Dribbling starts it a little
##    earlier), the running cycle is steered so that leg is the one swinging forward;
##  - short actions on top (PlayerActions): kick, tackle, shoulder, dive, skill, celebrate.
## Numbers: data/config/animation.json.

## Keepers stand in a ready stance.
var keeper: bool = false
## A keeper holding the ball in his hands: both arms in front.
var holding: bool = false

var _rig: PlayerRig
var pose: RigPose = RigPose.new()
var _cfg: Dictionary = Config.get_section("animation")
var _phase: float = 0.0
var move: float = 0.0
var accel: float = 0.0
var _prev_forward: float = 0.0
var turn_lean: float = 0.0
## Angle between where the player goes and where he faces (radians, + = to his right), smoothed.
var travel: float = 0.0
## 1 when walking, 0 when running (from the speed).
var _walk: float = 0.0
var _clock: float = 0.0
var action: String = ""
## A kick being charged ("pass" or "kick") and how far (0..1): the body winds up (ModelBody).
var windup: String = ""
var windup_amount: float = 0.0
var windup_side: float = 1.0
## PASS is held (PassReady), and the finger is slid up for a long ball.
var pass_held: bool = false
var pass_long: bool = false
## A skinned 3D body worn instead of the coded one (ModelBody), or null.
var model: ModelBody = null
var _driver: ModelDriver = null
var action_time: float = 0.0
## Changes each time a movement or a touch starts (PoseCarry), and seconds from there to the ball (0: none;
## below 0: how long to take to join it).
var started: int = 0
## The kick meets a ball that only comes now, not the one at his feet (Player.plays_first_time).
var first_time: bool = false
var started_lead: float = 0.0
var action_duration: float = 0.3
var side: float = 1.0
## He slides for the ball, and how long ago his foot took it (< 0: not yet).
var sliding: bool = false
var slide_took: float = -1.0
## The slide has won the ball, and his foot is on its way to it.
var slide_wins: bool = false
## He plays the ball with the foot of his slide, lying (SlideTackle.lies): how long that foot still goes to it (s).
var poke_left: float = 0.0
var _reach: float = 0.0
## Dribble touch: time since it started (< 0: none), time to the contact, foot (+1 right).
var touch_time: float = -1.0
var touch_push: Vector3 = Vector3.ZERO
var touch_lead: float = 0.1
var touch_side: float = 1.0
## A sole on the ball that rolls it round with him (BallRound): seconds since it started (< 0: none), when it is on the ball,
## how long it rolls it, and which foot (+1 right).
var sole_time: float = -1.0
var sole_lead: float = 0.1
var sole_seconds: float = 0.3
var sole_side: float = 1.0
## He turns on the spot with the ball (SpotTurn): how much (0..1), and what is left to turn (radians, + to his left).
var pivot: float = 0.0
var pivot_left: float = 0.0
## Seconds from the start of the action to its key moment (a kick's contact).
var lead: float = 0.0
## Where the ball is (world), set every frame by Player; ZERO weight when it is unknown.
var ball_at: Vector3 = Vector3.ZERO
var ball_known: bool = false
var ball_speed: Vector3 = Vector3.ZERO
## Seconds until his foot plays it again as he dribbles (-1: not soon).
var ball_meets: float = -1.0
## How fast it goes up (+) or falls (-).
var ball_rise: float = 0.0
## How he goes (m/s, world).
var moves: Vector3 = Vector3.ZERO
## The recorded movement the action plays: its own name, or a variant of it (CrossKick).
var clip: String = ""
## The long pass of an expert (LongPass): the leg goes further back and through, the arms open.
var long_swing: bool = false
## Where the kick in progress sends the ball (flat), ZERO when unknown.
var kick_way: Vector3 = Vector3.ZERO
## One of the user's own passes (SidePass): how far across his body it goes (degrees).
var across: float = 0.0
## How fast its ball leaves (m/s), for the leg that goes only as far through as that needs (KickShape); INF: as in the file.
var pace: float = INF
## Where the ball will be from him when his foot meets it (flat), when he has it roll there (PassStep); INF: as it rolls now.
var meets: Vector3 = Vector3.INF
## The same for the one he waits for while PASS is held: where it would go (ZERO: today's pass), and how far across.
var held_way: Vector3 = Vector3.ZERO
var held_across: float = 0.0
## Where the kick that waits for the ball will send it, ZERO when none.
var next_way: Vector3 = Vector3.ZERO
## Going to his ball for a step or two, where he takes it (flat, ZERO: he is not).
var carries: Vector3 = Vector3.ZERO
## The ball is at his feet; where he wants to run (flat).
var has_ball: bool = false
var wanted: Vector3 = Vector3.ZERO
## A pass is on its way to him.
var awaiting: bool = false
## He moves without turning, looking elsewhere (side steps).
var strafing: bool = false
## His own pass is on its way: he watches it (PassWatch).
var watches: bool = false
## MATCH-UP: he backs off in front of the carrier, low on his legs.
var guarding: bool = false
## His team (who he can look at), and a number that is his own, so that not all look around together.
var team: Team = null
var beat: float = 0.0
## Seconds he still stays as he is, on the ground (fall_hold_at).
var hold_left: float = 0.0
## Where the opponent whose body touches his is (ZERO: none), how much he braces against him, and on which side.
var rival: Vector3 = Vector3.ZERO
## That opponent, or null; 0..1: they do it at a walk or standing (HoldOff).
var rival_man: Player = null
var holds: float = 0.0
var brace: float = 0.0
var brace_side: float = 1.0
## Shoulder to shoulder on the run (0..1): he leans harder.
var duel: float = 0.0
## What his arms do after a goal (Player.gesture, CheerArms), and how much the coded arms are shown.
var gesture: String = ""
var gesture_at: Vector3 = Vector3.ZERO
var cheer: float = 0.0
## 1 arms straight up, 0 wide open.
var _raised: float = 0.0
## He looks at one thing without hurry (Player.watch).
var calm: bool = false
## The ball he takes on his chest (ChestTouch), set every frame by Player.
var chest: ChestTouch = null
## Hurt: he limps.
var hurt: bool = false


func _init(rig: PlayerRig) -> void:
	_rig = rig
	# Different breathing / sway timing per player (look only, no random numbers used).
	_clock = fposmod(float(get_instance_id()) * 0.618, 10.0)


## Short action: "kick", "tackle", "shoulder", "dive", "skill", "celebrate".
## side: +1 right / -1 left. reach: ball distance for a kick (the body lunges toward a far ball).
## lead: seconds until the key moment of the movement (the foot meets the ball).
## False: what he does now may not be stopped by it (ActTable), he goes on.
func play(new_action: String, new_side: float = 1.0, reach: float = 0.0, contact: float = 0.0, way: Vector3 = Vector3.ZERO) -> bool:
	if SlideTackle.lies(self, new_action):
		first_time = false
		poke_left = contact + SlideTackle.poke_keeps()
		return true
	if not ActTable.may(self, new_action):
		return false
	first_time = false
	poke_left = 0.0
	long_swing = false
	action = new_action
	clip = new_action
	# A movement that goes down on the legs needs longer to get there (animation.json <action>_join_seconds).
	joins(contact if contact > 0.0 else -_n(new_action + "_join_seconds", 0.0))
	kick_way = way
	lead = contact
	action_time = 0.0
	hold_left = 0.0
	side = 1.0 if new_side >= 0.0 else -1.0
	_reach = reach
	action_duration = maxf(0.05, _n(action + "_seconds", 0.3))
	return true


## The movement in progress ends here: he goes on from the pose he is in.
func end_action() -> void:
	if not action.is_empty():
		action = ""
		joins(-_end_action_seconds)


## Put in place for a restart: nothing of what he was doing is left.
func reset() -> void:
	action = ""
	clip = ""
	action_time = 0.0
	hold_left = 0.0
	lead = 0.0
	kick_way = Vector3.ZERO
	touch_time = -1.0
	sole_time = -1.0
	gesture = ""
	cheer = 0.0
	brace = 0.0
	move = 0.0
	accel = 0.0
	turn_lean = 0.0
	travel = 0.0
	_prev_forward = 0.0
	if model != null:
		model.reset()
	_driver = null


## Plays the action with another recorded movement, which has its own length.
func use_clip(which: String) -> void:
	if which != clip and poke_left <= 0.0:
		clip = which
		action_duration = maxf(0.05, _n(clip + "_seconds", action_duration))


## Another pose begins: the body goes to it from the one it is in (PoseCarry).
func joins(seconds: float) -> void:
	started += 1
	started_lead = seconds


## The keeper brings the ball back to throw it, or has just thrown it.
func throwing() -> bool:
	return action.begins_with("throw") and lead > 0.0


## From the moment the keeper begins to throw it or kick it out of his hands until just after.
func releasing() -> bool:
	return lead > 0.0 and (action.begins_with("throw") or action == KeeperHands.DROP_KICK) and kick_way != Vector3.ZERO and action_time < lead + 0.2


## What he does: the recording of his act, or how he goes (Going).
func doing() -> String:
	return clip if not action.is_empty() else _driver._going.now if _driver != null else "stand"


func playing(which: String) -> bool:
	return action == which


## True while a kick's movement has started and its foot has not met the ball yet.
func striking() -> bool:
	return not action.is_empty() and not action in ["receive", "receive_air", "receive_chest"] and lead > 0.0 and action_time < lead + 0.05


## He has just been given his body: the next picture is its first one.
func new_body() -> bool:
	return model != null and _driver == null


## Whether he can stand upright over the foot beside the ball for one of the user's own passes, `seconds` from now (KickStance.can_stand).
## `met`: where the ball is from him then (INF: as it rolls now).
func can_stand(way: Vector3, degrees: float, foot: float, seconds: float, place: Vector3, velocity: Vector3, met: Vector3 = Vector3.INF) -> bool:
	return _driver == null or _driver.can_stand(way, degrees, foot, seconds, place, velocity, met)


func swings_back(foot: float, seconds: float, place: Vector3, facing: Vector3) -> float:
	return 0.0 if _driver == null else _driver.swings_back(foot, seconds, place, facing)


func foot_from_ball(foot: float, facing: Vector3) -> float:
	return INF if _driver == null else _driver.foot_from_ball(foot, facing)


## `turning`: the ball is sent another way, with that foot whatever the stride. `push`: the way the foot pushes it (flat, one
## long; ZERO: straight on): his toes, the inside of his foot or his sole plays it (ModelDriver).
## Dribble touch with the right (+1) or left (-1) foot, reaching the ball in `lead` seconds.
func play_touch(foot: float, seconds: float, turning: bool = false, push: Vector3 = Vector3.ZERO) -> void:
	touch_time = 0.0
	touch_push = push
	touch_lead = maxf(0.0, seconds)
	joins(touch_lead)
	touch_side = 1.0 if foot >= 0.0 else -1.0
	# Running, the foot that is swinging forward anyway takes the ball.
	if model != null and move > 0.5 and not turning:
		touch_side = model.stride.touch_foot(model, touch_lead, not action.is_empty())
	if action == "cut" and action_time < action_duration * _cut_plant_until:
		# The other foot stands and pushes.
		touch_side = side
	elif model != null:
		touch_side = model.stride.nearer_foot(model, touch_side, ball_at, touch_lead)
	if model != null and move > 0.5 and action.is_empty():
		model.stride.meet_ball(touch_lead, touch_side)


## The sole of that foot goes on top of the ball in `seconds` and rolls it for `rolls` seconds.
func play_sole(foot: float, seconds: float, rolls: float) -> void:
	sole_time = 0.0
	sole_lead = maxf(0.02, seconds)
	sole_seconds = rolls
	sole_side = 1.0 if foot >= 0.0 else -1.0
	touch_time = -1.0
	joins(sole_lead)


func update(delta: float, velocity: Vector3, facing: Vector3, turn_rate: float, top_speed: float) -> void:
	_clock += delta
	moves = velocity
	var speed := Vector2(velocity.x, velocity.z).length()
	var forward := velocity.x * facing.x + velocity.z * facing.z
	var sideways := velocity.z * facing.x - velocity.x * facing.z
	var target_move := smoothstep(_move_blend_min_speed, _move_blend_full_speed, speed)
	move = move_toward(move, target_move, delta * _move_blend_rate)
	_advance_phase(delta, speed, forward)
	_update_leans(delta, speed, forward, turn_rate)
	_update_travel(delta, speed, forward, sideways)
	var sprint := clampf(speed / maxf(1.0, top_speed), 0.0, 1.0)
	_walk = 1.0 - smoothstep(_walk_gait_full_speed, _run_gait_speed, speed)
	pose.clear()
	_running_pose(sprint)
	_idle_pose()
	_touch_layer(delta)
	if sole_time >= 0.0:
		sole_time += delta
		if sole_time > sole_lead + sole_seconds + _sole_out_seconds or not action.is_empty() or touch_time >= 0.0 and sole_time > sole_lead + sole_seconds:
			sole_time = -1.0
	if not action.is_empty():
		if hold_left > 0.0 and action_time >= _fall_hold_at:
			# In pain, he moves a little where he lies.
			hold_left -= delta
			action_time += sin(hold_left * _fall_hold_rate) * _fall_hold_sway * delta
		else:
			action_time += delta
		# Up from a dive and already running: the end of the movement is cut short.
		if action == "dive" and action_time > _dive_down_seconds and speed > _dive_cancel_speed \
				and action_time < action_duration * 0.88:
			action_time = action_duration * 0.88
			joins(-_carry_up_seconds)
		var t := clampf(action_time / action_duration, 0.0, 1.0)
		PlayerActions.apply(pose, action, t, side, _reach, _cfg)
		if t >= 1.0:
			action = ""
			# The touch hidden by the movement shows now.
			if touch_time >= 0.0:
				joins(maxf(0.0, touch_lead - touch_time))
	_brace(delta, facing)
	_open_arms(delta)
	if holding:
		for arm: float in [-1.0, 1.0]:
			pose.blend_arm(arm, _hold_arm_forward, _hold_arm_out, _hold_elbow, 1.0)
	# The head stays level when the body leans.
	pose.v[RigPose.NECK_X] = -(pose.v[RigPose.ROOT_X] + pose.v[RigPose.SPINE_X]) * _head_stabilize
	if model == null:
		_rig.apply(pose)
	if model != null:
		if _driver == null:
			_driver = ModelDriver.new(model, self)
		_driver.update(delta, speed, forward, sideways, facing, velocity)


## Body against body: the arm on the opponent's side comes up, elbow bent, between the two of them.
func _brace(delta: float, facing: Vector3) -> void:
	var free := action.is_empty() or action in ["receive", "pass"]
	if rival != Vector3.ZERO and free:
		var right := rival.z * facing.x - rival.x * facing.z
		if brace < 0.1 or absf(right) > 0.45:
			var wanted_side := 1.0 if right >= 0.0 else -1.0
			# The other arm only comes up once this one is down.
			if wanted_side == brace_side or brace < 0.1:
				brace_side = wanted_side
	brace = move_toward(brace, 1.0 if rival != Vector3.ZERO and free else 0.0, delta * _brace_rate)
	if brace <= 0.0:
		return
	pose.blend_arm(brace_side, _brace_arm_forward, _brace_arm_out, _brace_elbow, 1.0)


## After a goal: both arms wide open on the run, moving with his strides, or up and shaking.
func _open_arms(delta: float) -> void:
	cheer = move_toward(cheer, 1.0 if gesture in ["open", "up"] and action.is_empty() else 0.0, delta * _cheer_arms_rate)
	if cheer <= 0.0:
		_raised = 1.0 if gesture == "up" else 0.0
		return
	if not gesture.is_empty():
		_raised = move_toward(_raised, 1.0 if gesture == "up" else 0.0, delta * _cheer_arms_rate)
	var up := smoothstep(0.0, 1.0, _raised)
	for arm: float in [-1.0, 1.0]:
		# Up, the two arms do not shake together.
		var shake := sin(_clock * TAU * _cheer_up_rate + arm * 0.5)
		var out := lerpf(_cheer_arm_out + _cheer_arm_sway * sin(_phase) * arm, _cheer_up_out + _cheer_up_shake * shake, up)
		pose.blend_arm(arm, lerpf(_cheer_arm_forward, _cheer_up_forward, up), out,
			lerpf(_cheer_elbow, _cheer_up_elbow - _cheer_up_shake * shake, up), smoothstep(0.0, 1.0, cheer))


## The running cycle advances with the distance covered (longer strides when faster), backward
## when back-pedalling. During a dribble touch it is steered so the touching leg swings forward
## exactly when the foot meets the ball.
func _advance_phase(delta: float, speed: float, forward: float) -> void:
	var cycle := _gait_cycle_min + _gait_cycle_per_speed * speed
	var direction := -1.0 if Going.is_backward(forward, speed, _back_from) else 1.0
	var rate := speed / maxf(0.1, cycle) * TAU * direction
	if touch_time >= 0.0 and touch_time < touch_lead:
		var left := touch_lead - touch_time
		# Left leg forward at phase PI/2, right leg at -PI/2.
		var wanted := PI * 0.5 * (-touch_side)
		var error := wrapf(wanted - (_phase + rate * left), -PI, PI)
		var limit := deg_to_rad(_touch_phase_steer_max_degrees)
		rate += clampf(error, -limit, limit) / maxf(0.02, left)
	_phase = fposmod(_phase + rate * delta, TAU)


func _update_leans(delta: float, speed: float, forward: float, turn_rate: float) -> void:
	if delta <= 0.0:
		return
	var now := (forward - _prev_forward) / delta
	_prev_forward = forward
	accel = lerpf(accel, now, 1.0 - exp(-_accel_smoothing * delta))
	# Centripetal lean: tan(angle) = speed * turn rate / g, toned down.
	var lean := rad_to_deg(atan(speed * turn_rate / 9.81)) * _turn_lean_factor
	var max_lean := _turn_lean_max_degrees
	lean = clampf(lean, -max_lean, max_lean)
	turn_lean = lerpf(turn_lean, lean, 1.0 - exp(-_turn_lean_smoothing * delta))


## Direction of travel against the facing, measured from the running direction (forward, or
## backward when back-pedalling), limited to a quarter turn.
func _update_travel(delta: float, speed: float, forward: float, sideways: float) -> void:
	var angle := 0.0
	if speed > 0.3 and action != "roulette" and not TrickMove.is_one(action) and not action.begins_with("celebrate"):
		var backward := Going.is_backward(forward, speed, _back_from)
		angle = atan2(-sideways, -forward) if backward else atan2(sideways, forward)
		angle = clampf(angle, -PI * 0.5, PI * 0.5)
	travel = lerpf(travel, angle, 1.0 - exp(-_travel_smoothing * delta))


func _running_pose(sprint: float) -> void:
	var m := move
	var w := _walk
	var s := sin(_phase)
	var hip := lerpf(lerpf(_hip_swing_jog, _hip_swing_sprint, sprint), _walk_hip_degrees, w) * m
	var bias := _hip_forward_bias * sprint * m * (1.0 - w)
	var knee_stance := lerpf(_knee_stance, _walk_knee_stance, w) * m
	var knee_swing := lerpf(lerpf(_knee_swing_jog, _knee_swing_sprint, sprint), _walk_knee_swing, w) * m
	var knee_offset := deg_to_rad(_knee_phase_offset_degrees)
	var arm := lerpf(lerpf(_arm_swing_jog, _arm_swing_sprint, sprint), _walk_arm_degrees, w) * m
	var arm_bias := _arm_forward_bias * m * (1.0 - w)
	var elbow_run := lerpf(_elbow_run, _walk_elbow, w) * m
	var elbow_swing := _elbow_swing * m * (1.0 - w * 0.6)
	var arm_out := _arm_out_degrees
	# Part of the travel angle turns the hips, the rest swings the legs sideways.
	var hips_turn := travel * _travel_hips_share * m
	var leg_angle := travel * m - hips_turn
	for leg in [-1.0, 1.0]:
		# Left leg (-1) follows the phase, the right leg is half a cycle later.
		var phase: float = _phase if leg < 0.0 else _phase + PI
		var fold := pow(maxf(0.0, cos(phase + knee_offset)), 2.0)
		var swing: float = hip * sin(phase) + bias
		pose.blend_leg(leg, swing * cos(leg_angle), knee_stance + knee_swing * fold, leg * swing * sin(leg_angle), 1.0)
		# Each arm swings with the opposite leg; the elbow bends more when it comes forward.
		var arm_swing := -sin(phase)
		pose.blend_arm(leg, arm * arm_swing + arm_bias, arm_out, elbow_run + elbow_swing * maxf(0.0, arm_swing), 1.0)
	var twist := deg_to_rad(_torso_twist_degrees) * s * m * (1.0 - w * 0.5)
	var hips_twist := deg_to_rad(_hips_twist_degrees) * s * m * (1.0 - w * 0.5)
	# The chest keeps facing ahead while the hips turn toward the way he goes.
	pose.v[RigPose.HIPS_Y] = -hips_twist - hips_turn
	pose.v[RigPose.SPINE_Y] = twist + hips_twist + hips_turn
	# Running: highest in flight. Walking: highest in mid-step, lowest with both feet down.
	var run_bob := _run_bob * (0.4 + 0.6 * sprint) * s * s - _run_crouch * sprint
	var walk_bob := _walk_bob * (1.0 - s * s)
	pose.v[RigPose.ROOT_Y] = lerpf(run_bob, walk_bob, w) * m
	var accel_lean := clampf(accel * _accel_lean_per_ms2, -_brake_lean_max_degrees,
		_accel_lean_max_degrees)
	# The 3D body leans over its planted feet instead (LimbPlacer).
	pose.v[RigPose.ROOT_X] = deg_to_rad(accel_lean) * m * (1.0 if model == null else 0.0)
	pose.v[RigPose.SPINE_X] = deg_to_rad(lerpf(_run_lean_degrees * sprint, _walk_lean_degrees, w)) * m
	pose.v[RigPose.ROOT_Z] = -deg_to_rad(turn_lean) * (1.0 if model == null else 0.0)


## Standing: feet apart, knees a little bent, arms hanging, breathing and a slow weight shift.
## Keepers stand ready (crouched, arms forward). Faded out as the player starts running.
func _idle_pose() -> void:
	var w := 1.0 - move
	if w <= 0.001:
		return
	var stance := _idle_stance_degrees
	var knee := _idle_knee_degrees
	var thigh := 0.0
	var lean := 0.0
	var arm_forward := 0.0
	var arm_out := _arm_out_degrees
	var elbow := _elbow_idle
	if keeper:
		knee = _keeper_ready_knee
		thigh = _keeper_ready_thigh
		lean = _keeper_ready_lean
		arm_forward = _keeper_ready_arm_forward
		arm_out = _keeper_ready_arm_out
		elbow = _keeper_ready_elbow
	for limb: float in [-1.0, 1.0]:
		pose.blend_leg(limb, thigh, knee, stance, w)
		pose.blend_arm(limb, arm_forward, arm_out, elbow, w)
	var breath := sin(_clock * TAU * _idle_breath_hz)
	var sway := sin(_clock * TAU * _idle_sway_hz)
	pose.blend(RigPose.SPINE_X, deg_to_rad(lean + _idle_breath_degrees * breath), w)
	pose.blend(RigPose.HIPS_Z, deg_to_rad(_idle_sway_degrees) * sway, w)
	# Bent knees lower the hips so the feet stay on the ground.
	pose.blend(RigPose.ROOT_Y, -PlayerRig.leg_drop(thigh, knee), w)


## The touching leg goes from its running position to the ball (reached at the contact time),
## follows through a little, then hands back to the running cycle.
func _touch_layer(delta: float) -> void:
	if touch_time < 0.0:
		return
	touch_time += delta
	var lead := touch_lead
	var follow := _touch_follow_seconds
	var total := lead + follow
	if touch_time >= total:
		touch_time = -1.0
		return
	var w: float
	if touch_time < lead:
		w = smoothstep(0.0, lead, touch_time)
	else:
		w = 1.0 - smoothstep(lead + follow * 0.3, total, touch_time)
	var through := smoothstep(lead, lead + follow * 0.4, touch_time)
	# Walking touches are small pushes with the inside of the foot.
	var reach_thigh := lerpf(_touch_thigh_degrees, _touch_walk_thigh_degrees, _walk)
	var thigh := reach_thigh + _touch_follow_degrees * through * (1.0 - _walk * 0.5)
	pose.blend_leg(touch_side, thigh, _touch_knee_degrees, 0.0, w)


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _back_from: float = float(Config.get_value("moves", "back_from", -0.4))
var _accel_lean_max_degrees: float = _n("accel_lean_max_degrees", 12.0)
var _accel_lean_per_ms2: float = _n("accel_lean_per_ms2", 0.8)
var _accel_smoothing: float = _n("accel_smoothing", 8.0)
var _arm_forward_bias: float = _n("arm_forward_bias", 6.0)
var _arm_out_degrees: float = _n("arm_out_degrees", 7.0)
var _arm_swing_jog: float = _n("arm_swing_jog", 20.0)
var _arm_swing_sprint: float = _n("arm_swing_sprint", 50.0)
var _brace_arm_forward: float = _n("brace_arm_forward", 38.0)
var _brace_arm_out: float = _n("brace_arm_out", 42.0)
var _brace_elbow: float = _n("brace_elbow", 95.0)
var _brace_rate: float = _n("brace_rate", 5.0)
var _brake_lean_max_degrees: float = _n("brake_lean_max_degrees", 9.0)
var _carry_up_seconds: float = _n("carry_up_seconds", 0.35)
var _cheer_arm_forward: float = _n("cheer_arm_forward", 8.0)
var _cheer_arm_out: float = _n("cheer_arm_out", 82.0)
var _cheer_arm_sway: float = _n("cheer_arm_sway", 7.0)
var _cheer_arms_rate: float = _n("cheer_arms_rate", 4.0)
var _cheer_elbow: float = _n("cheer_elbow", 14.0)
var _cheer_up_elbow: float = _n("cheer_up_elbow", 30.0)
var _cheer_up_forward: float = _n("cheer_up_forward", 16.0)
var _cheer_up_out: float = _n("cheer_up_out", 146.0)
var _cheer_up_rate: float = _n("cheer_up_rate", 1.7)
var _cheer_up_shake: float = _n("cheer_up_shake", 9.0)
var _cut_plant_until: float = _n("cut_plant_until", 0.5)
var _dive_cancel_speed: float = _n("dive_cancel_speed", 1.3)
var _dive_down_seconds: float = _n("dive_down_seconds", 1.1)
var _elbow_idle: float = _n("elbow_idle", 14.0)
var _elbow_run: float = _n("elbow_run", 88.0)
var _elbow_swing: float = _n("elbow_swing", 18.0)
var _end_action_seconds: float = _n("end_action_seconds", 0.4)
var _fall_hold_at: float = _n("fall_hold_at", 1.0)
var _fall_hold_rate: float = _n("fall_hold_rate", 5.0)
var _fall_hold_sway: float = _n("fall_hold_sway", 0.5)
var _gait_cycle_min: float = _n("gait_cycle_min", 1.2)
var _gait_cycle_per_speed: float = _n("gait_cycle_per_speed", 0.3)
var _head_stabilize: float = _n("head_stabilize", 0.7)
var _hip_forward_bias: float = _n("hip_forward_bias", 6.0)
var _hip_swing_jog: float = _n("hip_swing_jog", 24.0)
var _hip_swing_sprint: float = _n("hip_swing_sprint", 46.0)
var _hips_twist_degrees: float = _n("hips_twist_degrees", 7.0)
var _hold_arm_forward: float = _n("hold_arm_forward", 55.0)
var _hold_arm_out: float = _n("hold_arm_out", 14.0)
var _hold_elbow: float = _n("hold_elbow", 70.0)
var _idle_breath_degrees: float = _n("idle_breath_degrees", 1.2)
var _idle_breath_hz: float = _n("idle_breath_hz", 0.3)
var _idle_knee_degrees: float = _n("idle_knee_degrees", 9.0)
var _idle_stance_degrees: float = _n("idle_stance_degrees", 4.0)
var _idle_sway_degrees: float = _n("idle_sway_degrees", 1.5)
var _idle_sway_hz: float = _n("idle_sway_hz", 0.22)
var _keeper_ready_arm_forward: float = _n("keeper_ready_arm_forward", 30.0)
var _keeper_ready_arm_out: float = _n("keeper_ready_arm_out", 22.0)
var _keeper_ready_elbow: float = _n("keeper_ready_elbow", 50.0)
var _keeper_ready_knee: float = _n("keeper_ready_knee", 30.0)
var _keeper_ready_lean: float = _n("keeper_ready_lean", 12.0)
var _keeper_ready_thigh: float = _n("keeper_ready_thigh", 14.0)
var _knee_phase_offset_degrees: float = _n("knee_phase_offset_degrees", 23.0)
var _knee_stance: float = _n("knee_stance", 14.0)
var _knee_swing_jog: float = _n("knee_swing_jog", 60.0)
var _knee_swing_sprint: float = _n("knee_swing_sprint", 105.0)
var _move_blend_full_speed: float = _n("move_blend_full_speed", 1.1)
var _move_blend_min_speed: float = _n("move_blend_min_speed", 0.15)
var _move_blend_rate: float = _n("move_blend_rate", 6.0)
var _run_bob: float = _n("run_bob", 0.045)
var _run_crouch: float = _n("run_crouch", 0.035)
var _run_gait_speed: float = _n("run_gait_speed", 2.4)
var _sole_out_seconds: float = _n("sole_out_seconds", 0.12)
var _run_lean_degrees: float = _n("run_lean_degrees", 10.0)
var _torso_twist_degrees: float = _n("torso_twist_degrees", 8.0)
var _touch_follow_degrees: float = _n("touch_follow_degrees", 10.0)
var _touch_follow_seconds: float = _n("touch_follow_seconds", 0.16)
var _touch_knee_degrees: float = _n("touch_knee_degrees", 14.0)
var _touch_phase_steer_max_degrees: float = _n("touch_phase_steer_max_degrees", 110.0)
var _touch_thigh_degrees: float = _n("touch_thigh_degrees", 40.0)
var _touch_walk_thigh_degrees: float = _n("touch_walk_thigh_degrees", 24.0)
var _travel_hips_share: float = _n("travel_hips_share", 0.5)
var _travel_smoothing: float = _n("travel_smoothing", 12.0)
var _turn_lean_factor: float = _n("turn_lean_factor", 0.5)
var _turn_lean_max_degrees: float = _n("turn_lean_max_degrees", 18.0)
var _turn_lean_smoothing: float = _n("turn_lean_smoothing", 8.0)
var _walk_arm_degrees: float = _n("walk_arm_degrees", 14.0)
var _walk_bob: float = _n("walk_bob", 0.025)
var _walk_elbow: float = _n("walk_elbow", 16.0)
var _walk_gait_full_speed: float = _n("walk_gait_full_speed", 1.7)
var _walk_hip_degrees: float = _n("walk_hip_degrees", 20.0)
var _walk_knee_stance: float = _n("walk_knee_stance", 4.0)
var _walk_knee_swing: float = _n("walk_knee_swing", 50.0)
var _walk_lean_degrees: float = _n("walk_lean_degrees", 3.0)
