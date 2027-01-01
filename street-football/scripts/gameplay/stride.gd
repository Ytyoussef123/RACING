class_name Stride
extends RefCounted
## The stride of a man (look only): where he is in it, which recorded gaits it mixes at his speed, backward, to the side, and the stop.
## Also which foot can play the ball when, and how his stride waits for it. ModelBody shows it (LayerLegs). Numbers: data/config/body.json.

## How much the foot goes to the ball for this touch (0: it could not be there in time).
var touch_share: float = 1.0
var _phase: float = 0.0
var _run: float = 0.0
## How fast he goes (m/s).
var _speed: float = 0.0
var _phase_rate: float = 0.0
var _base_rate: float = 0.0
## How long his strides are beside those of the recording's body (model_gaits): as his legs.
var _stride_size: float = 1.0
## How much he runs backward (0..1): his legs go from one way of running to the other.
var _backward: float = 0.0
var _gait_a: String = "jog"
var _gait_b: String = ""
var _gait_t: float = 0.0
var _stop_time: float = -1.0
var _stop_clip: String = "stop"
var _stop_mirror: bool = false
## 1 when he moves sideways without turning (side steps), and to which side (+1 right).
var _side_steps: float = 0.0
## 1: to one side, -1: to the other, between the two while he changes.
var _side_way: float = 1.0
## How much he was moving in his side steps: it stays while he changes sides.
var _side_run: float = 0.0
var _guard_phase: float = 0.0
## Running with the ball: the cycle goes this much faster (cycles per second), see ModelDriver.
var steer: float = 0.0
var _apart: float = INF


## He brakes to a stop: from a walk the recorded one, from a `run` the one that digs in with the foot that lands now.
func stop(b: ModelBody, run: bool) -> void:
	if stopping():
		return
	_stop_clip = "stop_run" if run and b.recordings._clips.has("stop_run") else "stop"
	if b.recordings._clips.has(_stop_clip):
		_stop_time = 0.0
		_stop_mirror = fposmod(_phase - _model_left_front_phase + 0.42, 1.0) > 0.5 if run else _phase < 0.5


func stopping() -> bool:
	return _stop_time >= 0.0


func cancel_stop() -> void:
	_stop_time = -1.0


## Which foot swings forward `seconds` from now at this speed (+1 right, -1 left): the one that
## can touch the ball in its stride.
func swinging_foot(seconds: float) -> float:
	var ahead := fposmod(_phase + _phase_rate * seconds - _model_left_front_phase + 0.25, 1.0)
	return -1.0 if ahead < 0.5 else 1.0


## The foot (+1 right, -1 left) that can best take the ball `seconds` from now: the one his stride brings in front,
## unless the other one is already far nearer. In a `movement` that is not his stride, the nearer one that is not standing.
func touch_foot(b: ModelBody, seconds: float, movement: bool) -> float:
	var usual := swinging_foot(seconds)
	var way := b._model.global_basis.z
	way = Vector3(way.x, 0.0, way.z).normalized()
	var ahead: Array[float] = [0.0, 0.0]
	for i in range(2):
		ahead[i] = (b.limbs.foot_at[i] - b._model.global_position).dot(way) - (_model_touch_standing if b.limbs.foot_down[i] else 0.0)
	var nearer := 1.0 if ahead[1] > ahead[0] else -1.0
	return nearer if movement or absf(ahead[1] - ahead[0]) > _model_touch_nearer else usual


## `foot`, or the other one when that one is too far behind to come to the ball `at` within `seconds` and the other is
## much nearer: nobody throws a leg from behind him in a tenth of a second.
func nearer_foot(b: ModelBody, foot: float, at: Vector3, seconds: float) -> float:
	var away: Array[float] = [0.0, 0.0]
	for i in range(2):
		# Where it will be: the foot that swings forward, not the one that goes back under him and would be thrown there and back.
		var there := b.limbs.foot_at[i] + b.limbs.foot_speed[i] * seconds * _model_touch_foresees
		away[i] = Vector2(there.x - at.x, there.z - at.z).length()
	var wanted := 1 if foot > 0.0 else 0
	var most := maxf(0.1, seconds) * _model_touch_foot_speed
	if away[wanted] > most and away[1 - wanted] < away[wanted] * _model_touch_other:
		foot = -foot
	# Neither can be there in time (the ball is left behind a turn): the leg goes on with its stride, it is not thrown at it.
	var short := away[1 if foot > 0.0 else 0] / most
	touch_share = 1.0 - smoothstep(_model_touch_far_from, _model_touch_far_to, short)
	return foot


## He is about to touch the ball: his stride goes to the moment when that foot (+1 right, -1 left) will be
## in front `seconds` from now. PoseCarry joins his legs to it; without it the foot leaves its stride for
## the ball and comes back to a stride where it is still behind.
func meet_ball(seconds: float, foot: float) -> void:
	var front := _model_left_front_phase + (0.5 if foot > 0.0 else 0.0) - _model_touch_before_front
	var error := fposmod(front - _phase - _base_rate * seconds + 0.5, 1.0) - 0.5
	if absf(error) < _model_touch_shift_most:
		# The stride can hurry or wait a little by itself (ModelDriver._steer).
		var own := _base_rate * seconds * 0.4
		_phase = fposmod(_phase + error - clampf(error, -own, own), 1.0)


## The hard shot that suits the stride he is in (HardShot).
func hard_shot(foot: float, first_time: bool, recent: Array[String]) -> String:
	return HardShot.choose(_phase, foot, _run, first_time, recent, _speed)


## Seconds before the ball that a hard shot (`which` movement) needs from the stride he is in.
func hard_step(which: String, foot: float) -> float:
	return HardShot.lead_for(which, _phase, foot, _run)


## The same for a cross from the wing (WingCross).
func wing_step(foot: float) -> float:
	return WingCross.lead_for(_phase, foot, _run)


## Where the stride is: 1 when his weight is on the right leg, -1 on the left one.
func over_right_leg() -> float:
	return cos((_phase - _model_left_front_phase + 0.25) * TAU) * -1.0


## A movement of his legs is over and he runs again: his stride goes on from where his feet are (the foot that is in
## front comes down, the other one leaves), not from where it would be without that movement. `way`: where he runs.
func meet_stride(b: ModelBody, way: Vector3, delta: float) -> void:
	var apart := (b.limbs.foot_at[0] - b.limbs.foot_at[1]).dot(way)
	var rate := (apart - _apart) / maxf(delta, 0.001) if _apart != INF else 0.0
	# Half a stride's length between his feet at most, there and back once per cycle.
	var most := maxf(absf(apart), _stride_apart_most)
	var turning := TAU * maxf(0.8, _base_rate)
	_phase = fposmod(_model_left_front_phase + atan2(-rate / (turning * most), apart / most) / TAU, 1.0)


## Remembers how far apart his feet are along `way` (meet_stride).
func watch_stride(b: ModelBody, way: Vector3) -> void:
	_apart = (b.limbs.foot_at[0] - b.limbs.foot_at[1]).dot(way)


## How far the cycle is, `seconds` from now, from the nearest moment a foot is in front (cycles, as a
## share of the stride's own speed: + = it must hurry).
func stride_error(seconds: float) -> float:
	var front := _model_left_front_phase - _model_touch_before_front
	var ahead := fposmod(_phase + _base_rate * seconds - front + 0.25, 0.5) - 0.25
	return -ahead / maxf(0.1, _base_rate)


## Advances the walking / running cycle: `speed` m/s over `delta` seconds, `backward` when
## back-pedalling. `moving` (0..1) is how much of the recorded cycle replaces the coded pose
## (0 standing). The cycle is the blend of the two recorded gaits around this speed (model_gaits:
## walk, jog, run, sprint), each loop covering its stride.
## `side_steps`: he moves sideways without turning, to his right (+1) or left (-1); 0: he does not.
func advance(b: ModelBody, delta: float, speed: float, backward: bool, moving: float, side_steps: float = 0.0) -> void:
	_backward = move_toward(_backward, 1.0 if backward else 0.0, delta / maxf(0.01, _model_backward_seconds))
	_run = moving
	_speed = speed
	b._clock += delta
	# Changing sides, he stays low on his legs: the steps to one side become the steps to the other.
	if side_steps != 0.0:
		_side_way = side_steps if _side_steps < 0.05 else move_toward(_side_way, side_steps, delta * _model_side_change_rate)
	_side_steps = move_toward(_side_steps, 1.0 if side_steps != 0.0 else 0.0, delta * _model_side_rate)
	# He stops: he gets up from the side steps with their own fade (not in one picture, his hips 26 cm higher).
	_side_run = maxf(_side_run, moving) if side_steps != 0.0 or _side_steps > 0.0 else moving
	if _stop_time >= 0.0:
		_stop_time += delta
		if _stop_time > float((b.recordings._setups[_stop_clip] as Dictionary).get("seconds", 1.0)):
			_stop_time = -1.0
	_guard_phase = fposmod(_guard_phase + speed * delta / maxf(0.1, _model_guard_stride), 1.0)
	var gaits: Array = ModelBody._cfg("model_gaits", [])
	var stride := _model_jog_stride
	_gait_a = "jog"
	_gait_b = ""
	_gait_t = 0.0
	if not gaits.is_empty():
		var first: Dictionary = gaits[0]
		_gait_a = str(first.get("clip", "jog"))
		stride = float(first.get("stride", stride))
		for i in range(1, gaits.size()):
			var low: Dictionary = gaits[i - 1]
			var high: Dictionary = gaits[i]
			if speed < float(low.get("speed", 0.0)):
				break
			_gait_a = str(low.get("clip", "jog"))
			_gait_b = str(high.get("clip", "jog"))
			_gait_t = clampf((speed - float(low.get("speed", 0.0))) / maxf(0.01, float(high.get("speed", 1.0)) - float(low.get("speed", 0.0))), 0.0, 1.0)
			stride = lerpf(float(low.get("stride", stride)), float(high.get("stride", stride)), _gait_t)
		stride *= _stride_size
	if backward:
		stride = _model_jog_stride
	if _side_steps > 0.5:
		stride = _model_side_stride
	_base_rate = speed / maxf(0.1, stride)
	_phase_rate = _base_rate
	if not backward and _side_steps < 0.5:
		_phase_rate *= 1.0 + steer
	_phase = fposmod(_phase + _phase_rate * delta, 1.0)


func _n(key: String, fallback: float) -> float:
	return float(ModelBody._cfg(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _model_backward_seconds: float = _n("model_backward_seconds", 0.25)
var _model_guard_stride: float = _n("model_guard_stride", 0.95)
var _model_jog_stride: float = _n("model_jog_stride", 2.1)
var _model_left_front_phase: float = _n("model_left_front_phase", 0.22)
var _model_side_change_rate: float = _n("model_side_change_rate", 6.0)
var _model_side_rate: float = _n("model_side_rate", 7.0)
var _model_side_stride: float = _n("model_side_stride", 1.4)
var _model_touch_before_front: float = _n("model_touch_before_front", 0.03)
var _model_touch_far_from: float = _n("model_touch_far_from", 0.8)
var _model_touch_far_to: float = _n("model_touch_far_to", 1.05)
var _model_touch_foot_speed: float = _n("model_touch_foot_speed", 8.0)
var _model_touch_foresees: float = _n("model_touch_foresees", 0.6)
var _model_touch_nearer: float = _n("model_touch_nearer", 0.4)
var _model_touch_other: float = _n("model_touch_other", 0.85)
var _model_touch_shift_most: float = _n("model_touch_shift_most", 0.36)
var _model_touch_standing: float = _n("model_touch_standing", 0.15)
var _stride_apart_most: float = _n("stride_apart_most", 0.55)
