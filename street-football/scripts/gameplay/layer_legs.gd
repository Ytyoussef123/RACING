class_name LayerLegs
extends RefCounted
## Layer 1, the legs that move: standing, walking, running, backward, side steps, the guard and the stop (Stride), from the recordings of
## body.json.


## Standing, walking, running, side steps and stopping: the recorded cycles over the coded pose.
func _moving_pose(b: ModelBody, keeper: bool) -> void:
	var stride := b.stride
	var clips := b.recordings._clips
	var run := stride._run
	var mixer := b.mixer
	# A keeper stands ready, swaying a little.
	if keeper and run < 0.99 and clips.has("keeper_ready"):
		var sway := 0.5 - 0.5 * cos(b._clock * TAU / _model_ready_period)
		mixer._mix(b, "keeper_ready", sway * float((b.recordings._setups["keeper_ready"] as Dictionary).get("seconds", 0.3)), 1.0, false)
	elif not keeper and run < 0.99 and clips.has(b._idle):
		mixer._mix(b, b._idle, fposmod(b._clock, (clips[b._idle] as Animation).length), _model_idle_weight, false)
	if run > 0.01:
		var back_part := smoothstep(0.0, 1.0, stride._backward) if clips.has("jog_backward") else 0.0
		if stride._side_steps < 0.99 and clips.has(stride._gait_a):
			if back_part < 1.0:
				mixer._mix(b, stride._gait_a, stride._phase * (clips[stride._gait_a] as Animation).length, run, false)
				if clips.has(stride._gait_b) and stride._gait_t > 0.01:
					mixer._mix(b, stride._gait_b, stride._phase * (clips[stride._gait_b] as Animation).length, run * stride._gait_t, false)
			if back_part > 0.0:
				# The same foot is in front in both.
				var at := fposmod(stride._phase + _model_backward_phase, 1.0)
				mixer._mix(b, "jog_backward", at * (clips["jog_backward"] as Animation).length, run * back_part, false)
	if stride._side_steps > 0.01 and clips.has("side_step"):
		var at := stride._phase * (clips["side_step"] as Animation).length
		var other := 0.5 - 0.5 * stride._side_way
		if other < 0.99:
			mixer._mix(b, "side_step", at, stride._side_run * stride._side_steps, false)
		if other > 0.01:
			mixer._mix(b, "side_step", at, stride._side_run * stride._side_steps * smoothstep(0.0, 1.0, other), true)
	if b.guard > 0.01 and clips.has("guard"):
		# The recording steps one way only: his arms and chest are the guard's, his legs go where he goes. Else, going back,
		# he left both feet in front of him and sat behind them.
		mixer._mix(b, "guard", stride._guard_phase * (clips["guard"] as Animation).length, b.guard, b.guard_side > 0.0, 1.0 - run)
	if stride._stop_time >= 0.0:
		var setup: Dictionary = b.recordings._setups[stride._stop_clip]
		var t := stride._stop_time / maxf(0.01, float(setup.get("seconds", 1.0)))
		var before := b._hips_at.y
		mixer._mix(b, stride._stop_clip, float(setup.get("start", 0.0)) + stride._stop_time * float(setup.get("rate", 1.0)),
			RigPose.envelope(t, float(setup.get("in", 0.12)), float(setup.get("out", 0.55)))
				# Off backward again before he has stopped: else both feet stayed in front of him.
				* (1.0 - smoothstep(0.05, 0.6, stride._backward) * smoothstep(0.0, 0.6, run)), stride._stop_mirror)
		if setup.has("low"):
			# Recorded sitting back on his legs: he brakes a little taller.
			b.limbs.rise = maxf(b.limbs.rise, maxf(0.0, before - b._hips_at.y) * (1.0 - float(setup["low"])))


func _n(key: String, fallback: float) -> float:
	return float(ModelBody._cfg(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _model_backward_phase: float = _n("model_backward_phase", 0.55)
var _model_idle_weight: float = _n("model_idle_weight", 0.6)
var _model_ready_period: float = _n("model_ready_period", 2.4)
