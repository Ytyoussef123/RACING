class_name CodedPose
extends RefCounted
## The pose worked out by formulas (PlayerAnimator, RigPose): the strides, the breath, the leg that touches the ball, an arm against an opponent,
## the arms after a goal. The recorded body (ModelBody) takes its arms and how he leans from it. Numbers: data/config/animation.json.

var _cfg: Dictionary = Config.get_section("animation")
var _phase: float = 0.0
## 1 when walking, 0 when running (from the speed).
var _walk: float = 0.0
## 1 arms straight up, 0 wide open.
var _raised: float = 0.0


## Body against body: the arm on the opponent's side comes up, elbow bent, between the two of them.
func _brace(a: PlayerAnimator, delta: float, facing: Vector3) -> void:
	var free := a.action.is_empty() or a.action in ["receive", "pass"]
	if a.rival != Vector3.ZERO and free:
		var right := a.rival.z * facing.x - a.rival.x * facing.z
		if a.brace < 0.1 or absf(right) > 0.45:
			var wanted_side := 1.0 if right >= 0.0 else -1.0
			# The other arm only comes up once this one is down.
			if wanted_side == a.brace_side or a.brace < 0.1:
				a.brace_side = wanted_side
	a.brace = move_toward(a.brace, 1.0 if a.rival != Vector3.ZERO and free else 0.0, delta * _brace_rate)
	if a.brace <= 0.0:
		return
	a.pose.blend_arm(a.brace_side, _brace_arm_forward, _brace_arm_out, _brace_elbow, 1.0)


## After a goal: both arms wide open on the run, moving with his strides, or up and shaking.
func _open_arms(a: PlayerAnimator, delta: float) -> void:
	a.cheer = move_toward(a.cheer, 1.0 if a.gesture in ["open", "up"] and a.action.is_empty() else 0.0, delta * _cheer_arms_rate)
	if a.cheer <= 0.0:
		_raised = 1.0 if a.gesture == "up" else 0.0
		return
	if not a.gesture.is_empty():
		_raised = move_toward(_raised, 1.0 if a.gesture == "up" else 0.0, delta * _cheer_arms_rate)
	var up := smoothstep(0.0, 1.0, _raised)
	for arm: float in [-1.0, 1.0]:
		# Up, the two arms do not shake together.
		var shake := sin(a._clock * TAU * _cheer_up_rate + arm * 0.5)
		var out := lerpf(_cheer_arm_out + _cheer_arm_sway * sin(_phase) * arm, _cheer_up_out + _cheer_up_shake * shake, up)
		a.pose.blend_arm(arm, lerpf(_cheer_arm_forward, _cheer_up_forward, up), out,
			lerpf(_cheer_elbow, _cheer_up_elbow - _cheer_up_shake * shake, up), smoothstep(0.0, 1.0, a.cheer))


## The running cycle advances with the distance covered (longer strides when faster), backward
## when back-pedalling. During a dribble touch it is steered so the touching leg swings forward
## exactly when the foot meets the ball.
func _advance_phase(a: PlayerAnimator, delta: float, speed: float, forward: float) -> void:
	var cycle := _gait_cycle_min + _gait_cycle_per_speed * speed
	var direction := -1.0 if Going.is_backward(forward, speed, a._goes._back_from) else 1.0
	var rate := speed / maxf(0.1, cycle) * TAU * direction
	if a.touch_time >= 0.0 and a.touch_time < a.touch_lead:
		var left := a.touch_lead - a.touch_time
		# Left leg forward at phase PI/2, right leg at -PI/2.
		var wanted := PI * 0.5 * (-a.touch_side)
		var error := wrapf(wanted - (_phase + rate * left), -PI, PI)
		var limit := deg_to_rad(_touch_phase_steer_max_degrees)
		rate += clampf(error, -limit, limit) / maxf(0.02, left)
	_phase = fposmod(_phase + rate * delta, TAU)


func _running_pose(a: PlayerAnimator, sprint: float) -> void:
	var m := a.move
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
	var hips_turn := a.travel * _travel_hips_share * m
	var leg_angle := a.travel * m - hips_turn
	for leg in [-1.0, 1.0]:
		# Left leg (-1) follows the phase, the right leg is half a cycle later.
		var phase: float = _phase if leg < 0.0 else _phase + PI
		var fold := pow(maxf(0.0, cos(phase + knee_offset)), 2.0)
		var swing: float = hip * sin(phase) + bias
		a.pose.blend_leg(leg, swing * cos(leg_angle), knee_stance + knee_swing * fold, leg * swing * sin(leg_angle), 1.0)
		# Each arm swings with the opposite leg; the elbow bends more when it comes forward.
		var arm_swing := -sin(phase)
		a.pose.blend_arm(leg, arm * arm_swing + arm_bias, arm_out, elbow_run + elbow_swing * maxf(0.0, arm_swing), 1.0)
	var twist := deg_to_rad(_torso_twist_degrees) * s * m * (1.0 - w * 0.5)
	var hips_twist := deg_to_rad(_hips_twist_degrees) * s * m * (1.0 - w * 0.5)
	# The chest keeps facing ahead while the hips turn toward the way he goes.
	a.pose.v[RigPose.HIPS_Y] = -hips_twist - hips_turn
	a.pose.v[RigPose.SPINE_Y] = twist + hips_twist + hips_turn
	# Running: highest in flight. Walking: highest in mid-step, lowest with both feet down.
	var run_bob := _run_bob * (0.4 + 0.6 * sprint) * s * s - _run_crouch * sprint
	var walk_bob := _walk_bob * (1.0 - s * s)
	a.pose.v[RigPose.ROOT_Y] = lerpf(run_bob, walk_bob, w) * m
	var accel_lean := clampf(a.accel * _accel_lean_per_ms2, -_brake_lean_max_degrees,
		_accel_lean_max_degrees)
	# The 3D body leans over its planted feet instead (LimbPlacer).
	a.pose.v[RigPose.ROOT_X] = deg_to_rad(accel_lean) * m * (1.0 if a.model == null else 0.0)
	a.pose.v[RigPose.SPINE_X] = deg_to_rad(lerpf(_run_lean_degrees * sprint, _walk_lean_degrees, w)) * m
	a.pose.v[RigPose.ROOT_Z] = -deg_to_rad(a.turn_lean) * (1.0 if a.model == null else 0.0)


## Standing: feet apart, knees a little bent, arms hanging, breathing and a slow weight shift.
## Keepers stand ready (crouched, arms forward). Faded out as the player starts running.
func _idle_pose(a: PlayerAnimator) -> void:
	var w := 1.0 - a.move
	if w <= 0.001:
		return
	var stance := _idle_stance_degrees
	var knee := _idle_knee_degrees
	var thigh := 0.0
	var lean := 0.0
	var arm_forward := 0.0
	var arm_out := _arm_out_degrees
	var elbow := _elbow_idle
	if a.keeper:
		knee = _keeper_ready_knee
		thigh = _keeper_ready_thigh
		lean = _keeper_ready_lean
		arm_forward = _keeper_ready_arm_forward
		arm_out = _keeper_ready_arm_out
		elbow = _keeper_ready_elbow
	for limb: float in [-1.0, 1.0]:
		a.pose.blend_leg(limb, thigh, knee, stance, w)
		a.pose.blend_arm(limb, arm_forward, arm_out, elbow, w)
	var breath := sin(a._clock * TAU * _idle_breath_hz)
	var sway := sin(a._clock * TAU * _idle_sway_hz)
	a.pose.blend(RigPose.SPINE_X, deg_to_rad(lean + _idle_breath_degrees * breath), w)
	a.pose.blend(RigPose.HIPS_Z, deg_to_rad(_idle_sway_degrees) * sway, w)
	# Bent knees lower the hips so the feet stay on the ground.
	a.pose.blend(RigPose.ROOT_Y, -PlayerRig.leg_drop(thigh, knee), w)


## The touching leg goes from its running position to the ball (reached at the contact time),
## follows through a little, then hands back to the running cycle.
func _touch_layer(a: PlayerAnimator, delta: float) -> void:
	if a.touch_time < 0.0:
		return
	a.touch_time += delta
	var lead := a.touch_lead
	var follow := _touch_follow_seconds
	var total := lead + follow
	if a.touch_time >= total:
		a.touch_time = -1.0
		return
	var w: float
	if a.touch_time < lead:
		w = smoothstep(0.0, lead, a.touch_time)
	else:
		w = 1.0 - smoothstep(lead + follow * 0.3, total, a.touch_time)
	var through := smoothstep(lead, lead + follow * 0.4, a.touch_time)
	# Walking touches are small pushes with the inside of the foot.
	var reach_thigh := lerpf(_touch_thigh_degrees, _touch_walk_thigh_degrees, _walk)
	var thigh := reach_thigh + _touch_follow_degrees * through * (1.0 - _walk * 0.5)
	a.pose.blend_leg(a.touch_side, thigh, _touch_knee_degrees, 0.0, w)


## The keeper's arms around the ball in his hands.
func _holds_it(a: PlayerAnimator) -> void:
	for arm: float in [-1.0, 1.0]:
		a.pose.blend_arm(arm, _hold_arm_forward, _hold_arm_out, _hold_elbow, 1.0)


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _accel_lean_max_degrees: float = _n("accel_lean_max_degrees", 12.0)
var _accel_lean_per_ms2: float = _n("accel_lean_per_ms2", 0.8)
var _arm_forward_bias: float = _n("arm_forward_bias", 6.0)
var _arm_out_degrees: float = _n("arm_out_degrees", 7.0)
var _arm_swing_jog: float = _n("arm_swing_jog", 20.0)
var _arm_swing_sprint: float = _n("arm_swing_sprint", 50.0)
var _brace_arm_forward: float = _n("brace_arm_forward", 38.0)
var _brace_arm_out: float = _n("brace_arm_out", 42.0)
var _brace_elbow: float = _n("brace_elbow", 95.0)
var _brace_rate: float = _n("brace_rate", 5.0)
var _brake_lean_max_degrees: float = _n("brake_lean_max_degrees", 9.0)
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
var _elbow_idle: float = _n("elbow_idle", 14.0)
var _elbow_run: float = _n("elbow_run", 88.0)
var _elbow_swing: float = _n("elbow_swing", 18.0)
var _gait_cycle_min: float = _n("gait_cycle_min", 1.2)
var _gait_cycle_per_speed: float = _n("gait_cycle_per_speed", 0.3)
var _hip_forward_bias: float = _n("hip_forward_bias", 6.0)
var _hip_swing_jog: float = _n("hip_swing_jog", 24.0)
var _hip_swing_sprint: float = _n("hip_swing_sprint", 46.0)
var _hips_twist_degrees: float = _n("hips_twist_degrees", 7.0)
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
var _run_bob: float = _n("run_bob", 0.045)
var _run_crouch: float = _n("run_crouch", 0.035)
var _run_lean_degrees: float = _n("run_lean_degrees", 10.0)
var _torso_twist_degrees: float = _n("torso_twist_degrees", 8.0)
var _touch_follow_degrees: float = _n("touch_follow_degrees", 10.0)
var _touch_follow_seconds: float = _n("touch_follow_seconds", 0.16)
var _touch_knee_degrees: float = _n("touch_knee_degrees", 14.0)
var _touch_phase_steer_max_degrees: float = _n("touch_phase_steer_max_degrees", 110.0)
var _touch_thigh_degrees: float = _n("touch_thigh_degrees", 40.0)
var _touch_walk_thigh_degrees: float = _n("touch_walk_thigh_degrees", 24.0)
var _travel_hips_share: float = _n("travel_hips_share", 0.5)
var _walk_arm_degrees: float = _n("walk_arm_degrees", 14.0)
var _walk_bob: float = _n("walk_bob", 0.025)
var _walk_elbow: float = _n("walk_elbow", 16.0)
var _walk_hip_degrees: float = _n("walk_hip_degrees", 20.0)
var _walk_knee_stance: float = _n("walk_knee_stance", 4.0)
var _walk_knee_swing: float = _n("walk_knee_swing", 50.0)
var _walk_lean_degrees: float = _n("walk_lean_degrees", 3.0)
var _hold_arm_forward: float = _n("hold_arm_forward", 55.0)
var _hold_arm_out: float = _n("hold_arm_out", 14.0)
var _hold_elbow: float = _n("hold_elbow", 70.0)
