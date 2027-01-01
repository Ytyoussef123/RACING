class_name Going
extends RefCounted
## How a man goes when he does nothing else (look only): he stands, walks, jogs, runs, sprints, goes backward, steps to the side, turns on
## the spot or stops. One table says when each begins and which may follow which: data/config/moves.json. ModelDriver asks it at each
## picture what his legs do; the test room shows `now`. An act (PlayerAnimator.action) goes over it: see ActTable.

const SPEEDS: Array[String] = ["stand", "walk", "jog", "run", "sprint"]

## What he does, what he did before, and since when (s).
var now: String = "stand"
var before: String = ""
var since: float = 0.0
## He steps to the side: to which one (+1 right, -1 left, 0: he does not), and the same while he stays low between two sides.
var side: float = 0.0
## Seconds left low on his legs after his last side step.
var low: float = 0.0
## He goes backward.
var backward: bool = false

var _model: ModelBody
var _a: PlayerAnimator
var _low_side: float = 1.0
## When a recorded start or stop begins.
var _passages: PassageChoice = PassageChoice.new()
## Highest recent speed, to see when he brakes.
var _peak: float = 0.0
var _limits: Array[float] = []
var _ways: Dictionary = Config.get_value("moves", "ways", {})


func _init(model: ModelBody, animator: PlayerAnimator) -> void:
	_model = model
	_a = animator
	for way in SPEEDS.slice(1):
		_limits.append(float((_ways.get(way, {}) as Dictionary).get("above", 0.0)))


## Before his stride goes on: side steps and backward, from how he goes and where he looks.
func choose(delta: float, speed: float, forward: float, sideways: float) -> void:
	# Low side steps are for a defender or a keeper; somebody who places himself for a ball walks there, looking at it.
	var least := _side_from if _a.guarding or _a.keeper else _side_free
	if not _a.guarding and not _a.keeper and low <= 0.0 and _a.accel < -_side_brakes:
		# He brakes and would be out of them at once: he does not go down for two steps.
		least += _side_brakes_room
	side = 0.0
	if _a.strafing and speed > least and speed < _side_most and absf(sideways) > absf(forward) * _side_ratio and may("side_step"):
		side = signf(sideways)
	_keep_low(delta, speed, sideways)
	backward = is_backward(forward, speed, _back_from)


## Changing sides, a man stays low on his legs: the side steps go on through the moment when he stands still (side_hold), he does not stand
## up between the two.
func _keep_low(delta: float, speed: float, sideways: float) -> void:
	if side != 0.0:
		low = _side_hold
		_low_side = side
		return
	low = maxf(0.0, low - delta) if _a.strafing and _a.action.is_empty() and speed < _side_free else 0.0
	if low <= 0.0:
		return
	if absf(sideways) > 0.3:
		_low_side = signf(sideways)
	side = _low_side


static func is_backward(forward: float, speed: float, from: float) -> bool:
	return forward < from * speed


## After his stride went on: braking from a run plays the recorded stop, dropped as soon as he goes again. Then `now` is told.
func finish(delta: float, speed: float) -> void:
	_peak = maxf(speed, _peak - _stop_forgets * delta)
	if _model.stride.passage.playing():
		# The recorded start or stop (PassageChoice) does it.
		_peak = 0.0
	elif _a.accel < -_stop_brakes and _peak > _stop_from and speed < _peak * _stop_share \
			and _a.action.is_empty() and absf(_a.travel) < _stop_aside and _a.goes_for < _stop_from and may("stop"):
		if not _model.stride.stopping():
			_joins()
		_model.stride.stop(_model, false)
		_peak = speed
	elif _a.accel < -_stop_brakes and speed > _stop_run_from and _a.wanted.length() < 0.2 and _a.action.is_empty() and _a.touch_time < 0.0 \
			and absf(_a.travel) < _stop_aside and not _a.keeper and not _model.stride.stopping() and may("stop_run"):
		# Nothing asks him to go on: the foot that lands now already brakes him.
		_joins()
		_model.stride.stop(_model, true)
		_peak = 0.0
	elif _a.accel > 2.0 and speed > _stop_over or not _a.action.is_empty():
		if _model.stride.stopping() and _a.action.is_empty():
			_joins()
		_model.stride.cancel_stop()
	_passages.update(self, delta, speed)
	_tell(delta, speed)


## The cycle he runs with changes: from the pose he is in, unless a touch or a movement does it already.
func _joins(seconds: float = _joins_seconds) -> void:
	if _a.action.is_empty() and _a.touch_time < 0.0:
		_a.joins(-seconds)


## The table lets `way` follow what he does now, and that has lasted long enough.
func may(way: String) -> bool:
	if way == now:
		return true
	var row: Dictionary = _ways.get(now, {})
	return (row.get("next", []) as Array).has(way) and since >= float(row.get("least", 0.0))


func _tell(delta: float, speed: float) -> void:
	since += delta
	var way := _seen(speed)
	if way != now:
		before = now
		now = way
		since = 0.0


## What is shown now.
func _seen(speed: float) -> String:
	if _model.stride._stop_time >= 0.0:
		return _model.stride._stop_clip
	if _a.pivot > _spot_from:
		return "turn_on_the_spot"
	if _model.stride._side_steps > 0.5:
		return "side_step"
	if _model.stride._backward > 0.5 and speed > 0.4:
		return "backward"
	var was := SPEEDS.find(now)
	var wanted := 0
	for k in range(_limits.size()):
		if speed > _limits[k]:
			wanted = k + 1
	if was >= 0 and absi(wanted - was) == 1:
		# At the limit itself he keeps what he does.
		var edge := _limits[maxi(wanted, was) - 1]
		if absf(speed - edge) < (_room if edge > 0.5 else _stand_room):
			return now
	return SPEEDS[wanted]


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("moves", key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _room: float = _n("room", 0.25)
var _stand_room: float = _n("stand_room", 0.1)
var _side_from: float = _n("side_from", 0.4)
var _side_free: float = _n("side_free", 2.0)
var _side_most: float = _n("side_most", 3.6)
var _side_ratio: float = _n("side_ratio", 1.3)
var _side_brakes: float = _n("side_brakes", 2.0)
var _side_brakes_room: float = _n("side_brakes_room", 0.6)
var _side_hold: float = _n("side_hold", 0.4)
var _stop_brakes: float = _n("stop_brakes", 6.0)
var _stop_from: float = _n("stop_from", 2.6)
var _stop_share: float = _n("stop_share", 0.55)
var _stop_forgets: float = _n("stop_forgets", 8.0)
var _stop_run_from: float = _n("stop_run_from", 3.2)
var _stop_over: float = _n("stop_over", 1.2)
var _stop_aside: float = _n("stop_aside", 0.6)
var _back_from: float = _n("back_from", -0.4)
var _spot_from: float = _n("spot_from", 0.4)
var _joins_seconds: float = float(Config.get_value("animation", "carry_gait_seconds", 0.22))
