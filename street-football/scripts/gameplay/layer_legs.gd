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
	_strides(b)
	if b.guard > 0.01 and b.recordings._clips.has("guard"):
		# The recording steps one way only: his arms and chest are the guard's, his legs go where he goes. Else, going back,
		# he left both feet in front of him and sat behind them.
		b.mixer._mix(b, "guard", b.stride._guard_phase * (b.recordings._clips["guard"] as Animation).length, b.guard, b.guard_side > 0.0, 1.0 - b.stride._run)
	if b.stride.passage.playing():
		b.mixer._mix(b, b.stride.passage.clip, b.stride.passage.at, b.stride.passage.weight, b.stride.passage.mirror)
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


## Ahead, backward and to the side: each takes its share of how much he moves, the rest stays as he stands. Written one over the other with
## that whole weight, a man who set off backward took half a step forward first.
func _strides(b: ModelBody) -> void:
	var s := b.stride
	var aside := s._side_run * s._side_steps
	var back := s._run * (1.0 - s._side_steps) * smoothstep(0.0, 1.0, s._backward)
	var ahead := s._run * (1.0 - s._side_steps) - back
	var right := 0.5 + 0.5 * s._side_way
	_over(b, s._ahead, ahead, back + aside)
	_over(b, s._back, back, aside)
	_over(b, s._aside, aside * right, aside * (1.0 - right))
	_over(b, s._aside, aside * (1.0 - right), 0.0, true)


## Shows one of them so that `share` of it is left once what comes after it has taken `after`.
func _over(b: ModelBody, gaits: GaitSet, share: float, after: float, mirror: bool = false) -> void:
	if share > 0.005:
		gaits.mix(b, b.stride._phase + (_side_other if mirror else 0.0), clampf(share / maxf(0.01, 1.0 - after), 0.0, 1.0), mirror)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _side_other: float = float(ModelBody._cfg("model_side_other_phase", 0.0))
