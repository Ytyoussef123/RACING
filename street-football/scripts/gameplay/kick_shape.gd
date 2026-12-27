class_name KickShape
extends RefCounted
## Gives a kick its size (look only): the recorded kicks are entered a tenth of a second before the ball,
## too late to see the leg go back. On top of the recording, the leg swings back then through, the arms
## open for balance (the one opposite the leg high, the other behind) and the chest leans back.
## The ball still leaves at the same moment. Numbers: data/config/animation.json -> kick_shapes, per movement:
## back, knee (degrees the thigh goes back and the knee folds before the ball), high (degrees the thigh goes
## further up after it, below 0: less than recorded), out, out_other (degrees that leg and the
## other one stay out to their own side then, so that they do not cross; out_stand: the same standing), hold (seconds it stays up), arms (0..1), lean (degrees the chest goes back), fold ([degrees the
## chest opens as the leg goes back, degrees it folds over the hips after the ball, seconds when most, seconds when he is up again]),
## bend (degrees the knee gives after the ball).

## What is shown now: how open the arms are (0..1).
var arms: float = 0.0
## The leg is on its way to the ball or going up after it.
var swinging: bool = false
var _side: float = 1.0
var _across: float = 0.0


func update(delta: float, a: PlayerAnimator, limbs: LimbPlacer) -> void:
	var shape: Dictionary = {}
	if a.lead > 0.0 and not a.action.is_empty():
		shape = (Config.get_value("animation", "kick_shapes", {}) as Dictionary).get(a.clip, {})
	limbs.swing_thigh = 0.0
	limbs.swing_knee = 0.0
	limbs.swing_out = [0.0, 0.0]
	limbs.lean_back = 0.0
	limbs.fold = 0.0
	var goal := 0.0
	swinging = false
	if not shape.is_empty():
		var after := a.action_time - a.lead
		swinging = after < _n("kick_shape_rise", 0.12)
		var hold := float(shape.get("hold", 0.15))
		var share := clampf(a.action_time / a.lead, 0.0, 1.0)
		# Back, then through the ball: nothing is left of it at the contact.
		var back := pow(sin(PI * clampf(share / _n("kick_shape_back_until", 0.8), 0.0, 1.0)), 1.5) if after < 0.0 else 0.0
		# With no time to bring the leg far back, he strikes from nearer.
		back *= clampf(a.lead / _n("kick_shape_full_lead", 0.2), _n("kick_shape_least", 0.35), 1.0)
		var up := smoothstep(0.0, _n("kick_shape_rise", 0.12), after) * (1.0 - smoothstep(hold, hold + _n("kick_shape_fall", 0.2), after))
		limbs.swing_thigh = deg_to_rad(float(shape.get("back", 0.0)) * back - float(shape.get("high", 0.0)) * up)
		# The leg is straight only for a moment: past the ball its knee gives, as he slows it down.
		var gives := smoothstep(0.03, _n("kick_shape_gives", 0.15), after) * (1.0 - smoothstep(hold, hold + _n("kick_shape_fall", 0.2), after))
		limbs.swing_knee = deg_to_rad(float(shape.get("knee", 0.0)) * back + float(shape.get("bend", 0.0)) * gives)
		if shape.has("out"):
			var kicks := 0 if a.side < 0.0 else 1
			var out := float(shape["out"])
			limbs.swing_out[kicks] = deg_to_rad(lerpf(float(shape.get("out_stand", out)), out, a.move)) * up
			limbs.swing_out[1 - kicks] = deg_to_rad(float(shape.get("out_other", 0.0))) * up
		var lean := smoothstep(0.0, 1.0, share) * (1.0 - smoothstep(hold, hold + _n("kick_shape_fall", 0.2), after))
		limbs.lean_back = deg_to_rad(float(shape.get("lean", 0.0))) * lean
		if shape.has("fold"):
			# The belly closes as the leg goes through, the chest comes over it, then he stands up again.
			var fold: Array = shape["fold"]
			var opens := smoothstep(0.0, 0.7, share) * (1.0 - smoothstep(-0.05, 0.04, after))
			var closes := smoothstep(-0.03, float(fold[2]), after) * (1.0 - smoothstep(float(fold[2]) + 0.04, float(fold[3]), after))
			limbs.fold = deg_to_rad(float(fold[1]) * closes - float(fold[0]) * opens)
		goal = float(shape.get("arms", 0.0)) * (1.0 - smoothstep(hold, hold + _n("kick_shape_arms_out", 0.3), after))
		_side = a.side
		_across = smoothstep(0.0, 0.2, after)
	var rate := _n("kick_shape_arms_rate", 12.0) if goal > arms else _n("kick_shape_arms_back", 4.0)
	arms = move_toward(arms, goal, delta * rate)
	if arms <= 0.0:
		return
	# The arm opposite the leg goes out in front, then comes across; the other one stays behind.
	a.pose.blend_arm(-_side, lerpf(_n("kick_arm_front", 25.0), _n("kick_arm_front_after", 50.0), _across), _n("kick_arm_front_out", 80.0), lerpf(_n("kick_arm_elbow", 22.0), _n("kick_arm_elbow_after", 55.0), _across), 1.0)
	a.pose.blend_arm(_side, -lerpf(_n("kick_arm_rear", 25.0), _n("kick_arm_rear_after", 45.0), _across), _n("kick_arm_rear_out", 58.0), _n("kick_arm_elbow", 22.0), 1.0)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
