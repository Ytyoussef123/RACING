class_name ActWeight
extends RefCounted
## How much of the recording of what he does is played (ModelDriver): standing all of it, running his legs run again sooner.

var _cfg: Dictionary = Config.get_section("animation")


func _weigh_act(d: ModelDriver, speed: float) -> void:
	# Controlling the ball on the run, his legs keep running and only the foot goes to it.
	d._model.action_weight = 1.0 if not d._a.action in ["receive", "receive_air"] else lerpf(1.0, _receive_run_weight, smoothstep(1.2, 3.5, speed))
	if d._a.action == WingCross.ACTION:
		d._model.action_weight = WingCross.weight(d._a.action_time - d._a.lead, speed)
	elif d._a.action in ["pass", "pass_long", "kick", "kick_power", "kick_hard", "kick_curl", "kick_placed", "kick_long", "chip", "volley", ChipPass.WING, ChipPass.AHEAD] or d._a.clip == "receive_front":
		# Standing, the leg goes on after the ball to the end; running, his legs run again sooner.
		d._model.action_weight = 1.0 - smoothstep(1.2, 3.5, speed) * smoothstep(_run_again(d, "kick_run_through", 0.16), _run_again(d, "kick_run_out", 0.4), d._a.action_time - d._a.lead)
		if d._stance.in_stride:
			# In his stride: that foot plays the ball and comes down in front of him, his legs never stopped.
			d._model.action_weight = 1.0 - smoothstep(_stride_through, _stride_out, d._a.action_time - d._a.lead)
		if d._a.clip == SidePass.CLIP:
			var pace := d._stance.ground.pace(speed)
			var legs := SidePass.weight(d._a.action_time - d._a.lead, pace, d._stance.ground.leaves, true)
			d._model.action_weight = SidePass.weight(d._a.action_time - d._a.lead, pace, d._stance.ground.leaves, false)
			d._model.stand_leaves = d._stance.ground.leaves
			d._model.legs_weight = legs / maxf(0.01, d._model.action_weight)
		if HardShot.is_one(d._a.action):
			d._model.action_weight = HardShot.weight(d._a.clip, d._a.action_time - d._a.lead, speed)
		if d._a.clip == "receive_front":
			# Taken on the run (every player now, 0.9.19): his legs keep part of their stride until the ball.
			d._model.action_weight = minf(d._model.action_weight, lerpf(1.0, _receive_front_run_weight, smoothstep(1.2, 3.5, speed)))
	d._model.own_legs = 1.0
	if d._a.action == ChestTouch.ACTION:
		d._model.own_legs = d._chest_legs
		# Running on with the ball he leaves the movement sooner.
		d._model.action_weight = 1.0 - (1.0 - d._chest_legs) * smoothstep(_chest_run_through, _chest_run_out, d._a.action_time - d._a.lead)


func _run_again(d: ModelDriver, key: String, fallback: float) -> float:
	var shape: Dictionary = (_cfg.get("kick_shapes", {}) as Dictionary).get(d._a.clip, {})
	return float(shape.get(key, _n(key, fallback)))


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _chest_run_out: float = _n("chest_run_out", 0.6)
var _chest_run_through: float = _n("chest_run_through", 0.3)
var _receive_front_run_weight: float = _n("receive_front_run_weight", 0.6)
var _receive_run_weight: float = _n("receive_run_weight", 0.3)
var _stride_out: float = _n("stride_out", 0.16)
var _stride_through: float = _n("stride_through", 0.02)
