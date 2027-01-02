class_name PassageChoice
extends RefCounted
## When a recorded way from one way of going to another begins (Passage, look only), without the ball: he sets off from standing into a run, or
## nothing asks him to go on and he stops. Part of Going; numbers: data/config/moves.json.

## How far he has gone since he stood (m).
var _from_stand: float = INF


## Before Going tells what he does. `_a`: what the game knows of him.
func update(g: Going, delta: float, speed: float) -> void:
	var a := g._a
	var way := g._model.stride.passage
	# A pass that is nearly there: his feet go to it, not their recorded way.
	var comes := a.awaiting and a.ball_known and a.ball_at.distance_to(g._model.place()) < a.ball_speed.length() * _ball_comes
	var free := a.action.is_empty() and not a.has_ball and a.touch_time < 0.0 and not a.keeper and not comes
	if speed >= _set_off_at and _from_stand == 0.0 and a.action.is_empty():
		# One foot stands and the other one goes: wherever his stride was when he stopped, he began with both feet in the air.
		if g.side != 0.0:
			g._model.stride._phase = _starts_aside
		elif g.backward:
			g._model.stride._phase = fposmod(_starts_back + (0.0 if g._model.stride.behind(g._model) > 0.0 else 0.5), 1.0)
	_from_stand = 0.0 if speed < _set_off_at else _from_stand + speed * delta
	if way.playing():
		if not free or (a.goes_for > _stop_goes_on if way.stopping() else a.goes_for < _set_off_over or g.side != 0.0 or g.backward):
			g._joins()
			way.forget()
		way.advance(g._model, delta, speed, _left(a, speed))
		if way.playing():
			return
	if free and not a.guarding and g.side == 0.0 and not g.backward:
		if _from_stand > 0.0 and _from_stand < _set_off_within and a.goes_for > _set_off_over and absf(a.pivot_left) < _set_off_turn:
			g._joins(_set_off_joins)
			way.begin(g._model, Passage.SET_OFF, a.pivot_left < 0.0 if absf(a.pivot_left) > _set_off_side else g._model.stride.behind(g._model) > 0.0, _from_stand)
			_from_stand = INF
		elif a.goes_for < 0.1 and speed > _stop_over and absf(a.travel) < _halt_aside and a.pivot < 0.1:
			g._joins()
			g._model.stride.cancel_stop()
			way.begin_stop(g._model, Passage.STOP, _left(a, speed), speed)


## How far he goes before he stands, braking as the game does (m).
static func _left(a: PlayerAnimator, speed: float) -> float:
	return speed * speed * 0.5 / maxf(1.0, a.brakes)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("moves", key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _ball_comes: float = _n("ball_comes", 1.0)
var _set_off_joins: float = _n("set_off_joins", 0.22)
var _set_off_at: float = _n("set_off_at", 0.15)
var _starts_aside: float = _n("starts_aside", 0.3)
var _starts_back: float = _n("starts_back", 0.25)
var _set_off_within: float = _n("set_off_within", 0.6)
var _set_off_over: float = _n("set_off_over", 2.6)
var _set_off_turn: float = _n("set_off_turn", 0.9)
var _set_off_side: float = _n("set_off_side", 0.3)
var _stop_over: float = _n("stop_passage_over", 3.0)
var _stop_goes_on: float = _n("stop_goes_on", 0.5)
var _halt_aside: float = _n("halt_aside", 1.0)
