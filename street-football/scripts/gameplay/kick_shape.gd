class_name KickShape
extends RefCounted
## Gives a kick its size (look only): the recorded kicks are entered a tenth of a second before the ball,
## too late to see the leg go back. On top of the recording, the leg swings back then through, the arms
## open for balance (the one opposite the leg high, the other behind) and the chest leans back.
## The ball still leaves at the same moment. Numbers: data/config/animation.json -> kick_shapes, per movement:
## back, knee (degrees the thigh goes back and the knee folds before the ball), high (degrees the thigh goes
## further up after it, below 0: less than recorded), out, out_other (degrees that leg and the
## other one stay out to their own side then, so that they do not cross; out_stand: the same standing), hold (seconds it stays up), arms (0..1), lean (degrees the chest goes back; lean_run: the same running), opens_run (0..1: running, his upper back is straightened and his head comes up, Posture.opens), fold ([degrees the
## chest opens as the leg goes back, degrees it folds over the hips after the ball, seconds when most, seconds when he is up again]),
## bend (degrees the knee gives after the ball). pass_expert: the ground passes of an expert (PassStep), high and bend whole for a ball of
## soft_from m/s and nothing left of them from soft_to: his leg goes as far through as the ball needs.

## What is shown now: how open the arms are (0..1).
var arms: float = 0.0
## The leg is on its way to the ball or going up after it.
var swinging: bool = false
var _side: float = 1.0
var _across: float = 0.0


func update(delta: float, a: PlayerAnimator, limbs: LimbPlacer) -> void:
	var shape: Dictionary = {}
	var soft := 1.0
	if a.lead > 0.0 and not a.action.is_empty():
		var shapes: Dictionary = Config.get_value("animation", "kick_shapes", {})
		shape = shapes.get(a.clip, {})
		if a.long_swing:
			shape = shapes.get("long_expert", shape)
		if a.clip == SidePass.CLIP and a.pace < INF:
			shape = shapes.get("pass_expert", shape)
		if shape.has("soft_from") and a.plays.pace < INF:
			soft = 1.0 - smoothstep(float(shape["soft_from"]), float(shape["soft_to"]), a.plays.pace)
	limbs.swing_thigh = 0.0
	limbs.swing_knee = 0.0
	limbs.swing_out = [0.0, 0.0]
	limbs.lean_back = 0.0
	limbs.fold = 0.0
	if limbs.posture != null:
		limbs.posture.opens = 0.0
	var goal := 0.0
	swinging = false
	if not shape.is_empty():
		var after := a.action_time - a.lead
		swinging = after < _kick_shape_rise
		# No two passes look the same (PassWays.style).
		var style := a.plays.style * 2.0 - 1.0 if a.action in ["pass", "pass_long"] else 0.0
		var hold := float(shape.get("hold", 0.15)) + _varies_hold * maxf(0.0, style)
		var share := clampf(a.action_time / a.lead, 0.0, 1.0)
		# Back, then through the ball: nothing is left of it at the contact.
		var back := pow(sin(PI * clampf(share / _kick_shape_back_until, 0.0, 1.0)), 1.5) if after < 0.0 else 0.0
		# With no time to bring the leg far back, he strikes from nearer.
		back *= clampf(a.lead / _kick_shape_full_lead, _kick_shape_least, 1.0)
		var up := smoothstep(0.0, _kick_shape_rise, after) * (1.0 - smoothstep(hold, hold + _kick_shape_fall, after))
		limbs.swing_thigh = deg_to_rad(float(shape.get("back", 0.0)) * back - (float(shape.get("high", 0.0)) + _varies_high * style) * up * soft)
		# The leg is straight only for a moment: past the ball its knee gives, as he slows it down.
		var gives := smoothstep(0.03, _kick_shape_gives, after) * (1.0 - smoothstep(hold, hold + _kick_shape_fall, after))
		limbs.swing_knee = deg_to_rad(float(shape.get("knee", 0.0)) * back + float(shape.get("bend", 0.0)) * gives * soft)
		if shape.has("out"):
			var kicks := 0 if a.side < 0.0 else 1
			var out := float(shape["out"])
			limbs.swing_out[kicks] = deg_to_rad(lerpf(float(shape.get("out_stand", out)), out, a.move)) * up
			limbs.swing_out[1 - kicks] = deg_to_rad(float(shape.get("out_other", 0.0))) * up
		var lean := smoothstep(0.0, 1.0, share) * (1.0 - smoothstep(hold, hold + _kick_shape_fall, after))
		limbs.lean_back = deg_to_rad(lerpf(float(shape.get("lean", 0.0)), float(shape.get("lean_run", shape.get("lean", 0.0))), a.move)) * lean
		if limbs.posture != null:
			limbs.posture.opens = float(shape.get("opens_run", 0.0)) * a.move * lean
		if shape.has("fold"):
			# The belly closes as the leg goes through, the chest comes over it, then he stands up again.
			var fold: Array = shape["fold"]
			var opens := smoothstep(0.0, 0.7, share) * (1.0 - smoothstep(-0.05, 0.04, after))
			var closes := smoothstep(-0.03, float(fold[2]), after) * (1.0 - smoothstep(float(fold[2]) + 0.04, float(fold[3]), after))
			limbs.fold = deg_to_rad(float(fold[1]) * closes - float(fold[0]) * opens)
		goal = (float(shape.get("arms", 0.0)) + _varies_arms * (style * 0.5 + 0.5) * absf(signf(style))) * (1.0 - smoothstep(hold, hold + _kick_shape_arms_out, after))
		_side = a.side
		_across = smoothstep(0.0, 0.2, after)
	var rate := _kick_shape_arms_rate if goal > arms else _kick_shape_arms_back
	arms = move_toward(arms, goal, delta * rate)
	if arms <= 0.0:
		return
	# The arm opposite the leg goes out in front, then comes across; the other one stays behind.
	a.pose.blend_arm(-_side, lerpf(_kick_arm_front, _kick_arm_front_after, _across), _kick_arm_front_out, lerpf(_kick_arm_elbow, _kick_arm_elbow_after, _across), 1.0)
	a.pose.blend_arm(_side, -lerpf(_kick_arm_rear, _kick_arm_rear_after, _across), _kick_arm_rear_out, _kick_arm_elbow, 1.0)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _varies_high: float = PassWays.varies("high")
var _varies_arms: float = PassWays.varies("arms")
var _varies_hold: float = PassWays.varies("hold")
var _kick_arm_elbow: float = _n("kick_arm_elbow", 22.0)
var _kick_arm_elbow_after: float = _n("kick_arm_elbow_after", 55.0)
var _kick_arm_front: float = _n("kick_arm_front", 25.0)
var _kick_arm_front_after: float = _n("kick_arm_front_after", 50.0)
var _kick_arm_front_out: float = _n("kick_arm_front_out", 80.0)
var _kick_arm_rear: float = _n("kick_arm_rear", 25.0)
var _kick_arm_rear_after: float = _n("kick_arm_rear_after", 45.0)
var _kick_arm_rear_out: float = _n("kick_arm_rear_out", 58.0)
var _kick_shape_arms_back: float = _n("kick_shape_arms_back", 4.0)
var _kick_shape_arms_out: float = _n("kick_shape_arms_out", 0.3)
var _kick_shape_arms_rate: float = _n("kick_shape_arms_rate", 12.0)
var _kick_shape_back_until: float = _n("kick_shape_back_until", 0.8)
var _kick_shape_fall: float = _n("kick_shape_fall", 0.2)
var _kick_shape_full_lead: float = _n("kick_shape_full_lead", 0.2)
var _kick_shape_gives: float = _n("kick_shape_gives", 0.15)
var _kick_shape_least: float = _n("kick_shape_least", 0.35)
var _kick_shape_rise: float = _n("kick_shape_rise", 0.12)
