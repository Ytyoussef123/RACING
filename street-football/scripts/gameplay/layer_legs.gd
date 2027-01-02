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
	var passage := stride.passage
	# A keeper stands ready, swaying a little.
	if keeper and run < 0.99 and clips.has("keeper_ready"):
		var sway := 0.5 - 0.5 * cos(b._clock * TAU / _model_ready_period)
		mixer._mix(b, "keeper_ready", sway * float((b.recordings._setups["keeper_ready"] as Dictionary).get("seconds", 0.3)), 1.0, false)
	elif not keeper and run < 0.99 and clips.has(b._idle):
		mixer._mix(b, b._idle, fposmod(b._clock, (clips[b._idle] as Animation).length), _model_idle_weight, false)
	_strides(b)
	if b.guard > 0.01 and clips.has("guard"):
		# The recording steps one way only: his arms and chest are the guard's, his legs go where he goes. Else, going back,
		# he left both feet in front of him and sat behind them.
		mixer._mix(b, "guard", stride._guard_phase * (clips["guard"] as Animation).length, b.guard, b.guard_side > 0.0, 1.0 - run)
	if passage.playing():
		mixer._mix(b, passage.clip, passage.at, passage.weight, passage.mirror)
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
		gaits.mix(b, b.stride._phase + (_model_side_other_phase if mirror else 0.0), clampf(share / maxf(0.01, 1.0 - after), 0.0, 1.0), mirror)


func _n(key: String, fallback: float) -> float:
	return float(ModelBody._cfg(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _model_idle_weight: float = _n("model_idle_weight", 0.6)
var _model_ready_period: float = _n("model_ready_period", 2.4)
var _model_side_other_phase: float = _n("model_side_other_phase", 0.0)
