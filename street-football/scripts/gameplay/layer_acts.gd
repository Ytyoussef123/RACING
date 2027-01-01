class_name LayerActs
extends RefCounted
## Layer 2, the legs that act: the wind-up of a kick, the wait before a pass, and the recording of what he does (PlayerAnimator.action) over
## his b.stride.

var _landed_for: int = -1
var _hard: HardShot = HardShot.new()
var _wing: WingCross = WingCross.new()


## The kick he charges: its backswing, before its contact. Then how much his stride leans by itself.
func _wind_up(b: ModelBody, action: String, windup: String, windup_amount: float, side: float, keeper: bool) -> void:
	var wind_key := windup + "_keeper" if keeper and b.recordings._clips.has(windup + "_keeper") else windup
	if action.is_empty() and windup_amount > 0.01 and b.recordings._clips.has(wind_key):
		var wind_setup: Dictionary = b.recordings._setups[wind_key]
		var wind_at := maxf(0.0, float(wind_setup.get("start", 0.0)) - float(wind_setup.get("wind", 0.15)))
		b.mixer._mix(b, wind_key, wind_at, smoothstep(0.0, float(ModelBody._cfg("model_windup_full", 0.35)), windup_amount) \
			* float(ModelBody._cfg("model_windup_weight", 0.85)), side < 0.0)
	# His stride leans as people do (human_gaits.py), ahead only, and not as he defends: in his guard he bowed 30 cm to the front.
	b._own_lean = 0.0 if keeper else b.stride._run * (1.0 - smoothstep(0.0, 1.0, maxf(b.stride._side_steps, b.stride._backward))) * (1.0 - b.guard)
	if b.stride._stop_time >= 0.0 and b.stride._stop_clip == "stop_run":
		var stop_setup: Dictionary = b.recordings._setups[b.stride._stop_clip]
		var stopped := b.stride._stop_time / float(stop_setup.get("seconds", 1.0))
		b._own_lean = maxf(b._own_lean, RigPose.envelope(stopped, float(stop_setup.get("in", 0.12)), float(stop_setup.get("out", 0.55))))


## Standing with the ball, ready to pass (PassReady).
func _wait_for_pass(b: ModelBody, side: float) -> void:
	if b.ready <= 0.0 or not b.recordings._clips.has(PassReady.CLIP):
		return
	var before := b._locals.duplicate()
	var before_y := b._hips_at.y
	if b.ready_side:
		b.mixer._mix_side(b, SidePass.READY, b.ready_at, b.ready_across, 1.0, side < 0.0)
	else:
		b.mixer._mix(b, PassReady.CLIP, b.ready_at, 1.0, side < 0.0)
	if b.ready_far > 0.0:
		b.mixer._mix(b, PassReady.LONG, b.ready_at, b.ready_far, side < 0.0)
	for bone in b._blender.active:
		b._locals[bone] = (before[bone] as Quaternion).slerp(b._locals[bone], b.ready)
	b._hips_at.y = lerpf(before_y, b._hips_at.y, b.ready)
	b._own_lean = maxf(b._own_lean, b.ready)


## The recording of what he does.
func _act(b: ModelBody, action: String, time: float, duration: float, side: float, keeper: bool, lead: float) -> void:
	b.limbs.kick_swings = b.passes_low and TrickMove.is_one(action)
	b._most = b._spine_most
	b._side_pass = b.ready > 0.0 and b.ready_side
	b._falls = action.begins_with("fall")
	b._gets_up = 0
	# The action's recorded movement.
	var key := action + "_keeper" if keeper and b.recordings._clips.has(action + "_keeper") else action
	if b.recordings._clips.has(key):
		var setup: Dictionary = b.recordings._setups[key]
		var t := clampf(time / maxf(0.01, duration), 0.0, 1.0)
		# It counts fully from its first picture: PoseCarry joins it to the pose he was in. Coming in by
		# itself as well, it would start with no gap to join, then jump within two pictures.
		var enters := float(setup.get("in", ModelBody._anim_cfg("clip_blend_in", 0.08)))
		var w := RigPose.envelope(maxf(t, enters), enters, float(setup.get("out", ModelBody._anim_cfg("clip_blend_out", 0.6))))
		w *= float(setup.get("weight", 1.0)) * b.action_weight
		var from_key := (time - lead) * float(setup.get("rate", 1.0))
		# A soft kick: the leg does not follow through as far as the recorded one ("follow", seconds).
		var follow := float(setup.get("follow", 0.0))
		if follow > 0.0 and from_key > 0.0:
			from_key = follow * (1.0 - exp(-from_key / follow))
		var at := float(setup.get("start", 0.0)) + from_key
		if setup.has("clock"):
			at = PoseMix._clock_at(setup["clock"], time)
			if setup.has("hands"):
				b._gets_up = 2 if at >= float(setup["hands"]) else 1
		if HardShot.is_one(action):
			_hard.clip = action
			at = maxf(0.0, float(setup.get("start", 0.0)) + _hard.at(b.started, time, lead, b.stride._phase, side, b.stride._run))
			var step := _hard.landing(time, lead, side, b.stride._phase_rate)
			if step >= 0.0:
				b.stride._phase = step
		if action == WingCross.ACTION:
			var from_ball := _wing.at(b.started, time, lead, b.stride._phase, side, b.stride._run)
			at = maxf(0.0, float(setup.get("start", 0.0)) + from_ball)
			b.limbs.stand_comes = WingCross.stepping(from_ball)
			b.limbs.kick_swings = WingCross.swings(from_ball)
			var step := _wing.landing(time, lead, side, b.stride._phase_rate)
			if step >= 0.0:
				b.stride._phase = step
		if lead > 0.0 and b.stride._run > 0.5 and b.stride_leg <= 0.0 and _landed_for != b.started and time - lead >= 0.0 and (key in ModelBody.KICKS_ON or key == SidePass.CLIP):
			# The foot that stood is the one that leaves the ground when his legs run again: his stride, still hidden by
			# the kick, goes there now.
			_landed_for = b.started
			b.stride._phase = fposmod(float(ModelBody._anim_cfg("kick_stride_phase", 0.5)) + (0.0 if side >= 0.0 else 0.5) \
				- b.stride._phase_rate * ((b.stand_leaves + SidePass._n("stride_after", 0.06) if key == SidePass.CLIP else float(ModelBody._anim_cfg("kick_stride_at", 0.16))) - time + lead), 1.0)
		b._side_pass = b._side_pass or key == SidePass.CLIP and time < lead
		if key == SidePass.CLIP:
			at = float(setup["start"]) + SidePass.at(time, lead)
		if b.clip_at >= 0.0:
			at = b.clip_at
		b._own_lean = lerpf(b._own_lean, 1.0 if bool(setup.get("own_lean", false)) else 0.0, w)
		if setup.get("own_waist", false):
			# His hips go further through the ball than his chest, and further forward: that is where this movement has
			# its strength. Held back, they take his back with them: he leans to the front.
			b._most = b._most.lerp(Vector4.ONE * PI, w)
			b.limbs.look_neck = 1.0 - w
		var hips_before := b._hips_at.y
		var runs := b._locals.duplicate() if b.stride_leg > 0.0 else []
		if key == SidePass.CLIP:
			b.mixer._mix_side(b, key, at, b.across, w, side < 0.0, b.legs_weight)
		else:
			b.mixer._mix(b, key, at, w, side < 0.0, b.own_legs, b.own_legs < 1.0)
		if b.stride_leg > 0.0:
			for part: String in ["UpLeg", "Leg", "Foot", "ToeBase"]:
				var bone := int(b._bones[("Left" if side > 0.0 else "Right") + part])
				b._locals[bone] = b._locals[bone].slerp(runs[bone], b.stride_leg)
			b._hips_at.y = lerpf(b._hips_at.y, hips_before, b.stride_leg * 0.5)
		if HardShot.is_one(action):
			# His hips rise and fall less than in the recording: he goes on running.
			b._hips_at.y = lerpf(hips_before, b._hips_at.y, float(HardShot.value(action, "hard_hips_share", 0.6)))
		elif setup.has("hips_up") and b._hips_at.y > hips_before:
			# The recording leaps after the ball: he goes up less, he is about to run on.
			b._hips_at.y = lerpf(hips_before, b._hips_at.y, float(setup["hips_up"]))
		if setup.has("low"):
			# Recorded lower on his legs than a player who runs on.
			b.limbs.rise = maxf(0.0, hips_before - b._hips_at.y) * (1.0 - float(setup["low"]))
		if bool(setup.get("coded_arm", false)):
			# The arm on the side of the opponent stays tucked, as PlayerActions poses it.
			for part: String in ["Arm", "ForeArm"]:
				var bone := int(b._bones[("Left" if side < 0.0 else "Right") + part])
				b._locals[bone] = b._locals[bone].slerp(b._coded[bone], w)
