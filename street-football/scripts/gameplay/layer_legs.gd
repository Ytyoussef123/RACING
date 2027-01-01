class_name LayerLegs
extends RefCounted
## Layer 1, the legs that move: standing, walking, running, backward, side steps, the guard and the stop (Stride), from the recordings of
## body.json.


## Standing, walking, running, side steps and stopping: the recorded cycles over the coded pose.
func _moving_pose(b: ModelBody, keeper: bool) -> void:
	# A keeper stands ready, swaying a little.
	if keeper and b.stride._run < 0.99 and b.recordings._clips.has("keeper_ready"):
		var sway := 0.5 - 0.5 * cos(b._clock * TAU / float(ModelBody._cfg("model_ready_period", 2.4)))
		b.mixer._mix(b, "keeper_ready", sway * float((b.recordings._setups["keeper_ready"] as Dictionary).get("seconds", 0.3)), 1.0, false)
	elif not keeper and b.stride._run < 0.99 and b.recordings._clips.has(b._idle):
		b.mixer._mix(b, b._idle, fposmod(b._clock, (b.recordings._clips[b._idle] as Animation).length), float(ModelBody._cfg("model_idle_weight", 0.6)), false)
	if b.stride._run > 0.01:
		var back_part := smoothstep(0.0, 1.0, b.stride._backward) if b.recordings._clips.has("jog_backward") else 0.0
		if b.stride._side_steps < 0.99 and b.recordings._clips.has(b.stride._gait_a):
			if back_part < 1.0:
				b.mixer._mix(b, b.stride._gait_a, b.stride._phase * (b.recordings._clips[b.stride._gait_a] as Animation).length, b.stride._run, false)
				if b.recordings._clips.has(b.stride._gait_b) and b.stride._gait_t > 0.01:
					b.mixer._mix(b, b.stride._gait_b, b.stride._phase * (b.recordings._clips[b.stride._gait_b] as Animation).length, b.stride._run * b.stride._gait_t, false)
			if back_part > 0.0:
				# The same foot is in front in both.
				var at := fposmod(b.stride._phase + float(ModelBody._cfg("model_backward_phase", 0.55)), 1.0)
				b.mixer._mix(b, "jog_backward", at * (b.recordings._clips["jog_backward"] as Animation).length, b.stride._run * back_part, false)
	if b.stride._side_steps > 0.01 and b.recordings._clips.has("side_step"):
		var at := b.stride._phase * (b.recordings._clips["side_step"] as Animation).length
		var other := 0.5 - 0.5 * b.stride._side_way
		if other < 0.99:
			b.mixer._mix(b, "side_step", at, b.stride._side_run * b.stride._side_steps, false)
		if other > 0.01:
			b.mixer._mix(b, "side_step", at, b.stride._side_run * b.stride._side_steps * smoothstep(0.0, 1.0, other), true)
	if b.guard > 0.01 and b.recordings._clips.has("guard"):
		# The recording steps one way only: his arms and chest are the guard's, his legs go where he goes. Else, going back,
		# he left both feet in front of him and sat behind them.
		b.mixer._mix(b, "guard", b.stride._guard_phase * (b.recordings._clips["guard"] as Animation).length, b.guard, b.guard_side > 0.0, 1.0 - b.stride._run)
	if b.stride._stop_time >= 0.0:
		var setup: Dictionary = b.recordings._setups[b.stride._stop_clip]
		var t := b.stride._stop_time / maxf(0.01, float(setup.get("seconds", 1.0)))
		var before := b._hips_at.y
		b.mixer._mix(b, b.stride._stop_clip, float(setup.get("start", 0.0)) + b.stride._stop_time * float(setup.get("rate", 1.0)),
			RigPose.envelope(t, float(setup.get("in", 0.12)), float(setup.get("out", 0.55)))
				# Off backward again before he has stopped: else both feet stayed in front of him.
				* (1.0 - smoothstep(0.05, 0.6, b.stride._backward) * smoothstep(0.0, 0.6, b.stride._run)), b.stride._stop_mirror)
		if setup.has("low"):
			# Recorded sitting back on his legs: he brakes a little taller.
			b.limbs.rise = maxf(b.limbs.rise, maxf(0.0, before - b._hips_at.y) * (1.0 - float(setup["low"])))
