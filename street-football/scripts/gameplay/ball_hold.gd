class_name BallHold
extends RefCounted
## Layer 4, the ball he holds or lies on: the sole on it in a trick, the keeper's hands and how he goes down for it, the room his body makes
## for it (ModelDriver asks, LimbPlacer places them). Numbers: data/config/animation.json.

var _cfg: Dictionary = Config.get_section("animation")
var _room: Vector3 = Vector3.ZERO
## How much lower he is for a ball that is far from him (m).
var _stoops: float = 0.0
var _stoops_goes: float = 0.0


## A ball farther than his leg reaches from up there: his hips go down as his foot goes out to it, and come up again after.
func _goes_down_for_it(d: ModelDriver, delta: float, limbs: LimbPlacer) -> void:
	var wanted := 0.0
	var plays := d._a.touch_time >= 0.0 and d._a.touch_time < d._a.touch_lead + 0.03 or d._a.sole_time >= 0.0 and d._a.sole_time < d._a.sole_lead + 0.1
	if plays and d._a.ball_known and d._a.action.is_empty():
		var size := d._model.shape.size
		var out := limbs.foot_out if limbs.foot_weight > 0.0 else 0.0
		if out > 0.0:
			wanted = clampf(_touch_hips * size - sqrt(maxf(0.0, pow(_touch_leg * size, 2.0) - out * out)), 0.0, _touch_down_most)
	# Like a weight on a spring: at once, his hips fell 5 cm in one picture.
	var rate := _touch_down_rate if wanted > _stoops else _touch_up_rate
	var gap := _stoops - wanted
	var goes := _stoops_goes + rate * gap
	_stoops = maxf(0.0, wanted + (gap + goes * delta) * exp(-rate * delta))
	_stoops_goes = (_stoops_goes - rate * goes * delta) * exp(-rate * delta)
	limbs.crouch = maxf(limbs.crouch, _stoops)


## Bent over the ball in his hands, his hips go back so that it stays in front of his chest.
func _make_room(d: ModelDriver, delta: float) -> void:
	var limbs := d._model.limbs
	var wanted := Vector3.ZERO
	if d._a.holding and not d._a.throwing():
		wanted = (_room + d._model.places.ball_inside(d._model, d._a.ball_at)).limit_length(_ball_room_most)
		if d._model.places.ball_inside(d._model, d._a.ball_at) == Vector3.ZERO:
			wanted *= 0.9
	_room = _room.lerp(wanted, 1.0 - exp(-_ball_room_rate * delta))
	# In his guard he goes back on bent legs (his side steps are low by themselves).
	d._guard_low = move_toward(d._guard_low, d._model.guard * d._a.move if d._going.low <= 0.0 else 0.0, delta * d._guard_rate)
	limbs.make_room = _room + d._leans._rest_on_a_leg(d, delta, limbs) + Vector3.DOWN * d._guard_low * _guard_low_number


## Turning right round on the spot: his sole comes onto the ball, rolls it back past his other foot (BallRound) and lets it go.
func _sole_rolls(d: ModelDriver, limbs: LimbPlacer) -> void:
	if d._a.sole_time < 0.0 or not d._a.action.is_empty():
		return
	var ends := INF if d._a._touches.sole_stays else d._a.sole_lead + d._a.sole_seconds * _sole_until
	limbs.foot_weight = (1.0 if d._a._touches.sole_on else smoothstep(0.0, d._a.sole_lead, d._a.sole_time)) if d._a.sole_time < ends \
		else 1.0 - smoothstep(0.0, _sole_out_seconds, d._a.sole_time - ends)
	limbs.foot_side = d._a.sole_side
	limbs.foot_on_top = true
	limbs.foot_rolls = true
	limbs.foot_inside = Vector3.ZERO
	if d._a.sole_time < ends:
		var aside := d._a._touches.sole_at
		var round := d._model.ball_round
		limbs.foot_goal = d._a.ball_at + aside + Vector3.DOWN * (round - sqrt(maxf(0.0, round * round - aside.length_squared())))
	else:
		limbs.foot_follows = true
		limbs.foot_lands = true


## A roulette: one sole after the other holds and drags the ball; the touch that follows starts before its end.
func _soles_on_ball(d: ModelDriver, limbs: LimbPlacer) -> void:
	if d._a.touch_time < 0.0 or d._a.action_time < d._a.touch_time:
		limbs.foot_weight = 0.0
	var blend := _reach_sole_blend
	for touch: Array in _cfg.get("reach_soles", []):
		var at := d._a.action_time - d._a.lead
		var w := smoothstep(float(touch[0]) - blend, float(touch[0]), at) \
			* (1.0 - smoothstep(float(touch[1]), float(touch[1]) + blend, at))
		if w > limbs.foot_weight:
			limbs.foot_weight = w
			limbs.foot_side = d._a.side * float(touch[2])
			limbs.foot_goal = d._a.ball_at
			limbs.foot_on_top = float(touch[0]) > 0.1


## A trick (TrickMove): the movement brings the foot to the ball, only what is missing is added while it plays it.
func _trick_on_ball(d: ModelDriver, limbs: LimbPlacer) -> void:
	limbs.foot_weight = 0.0
	d._model.passes_low = false
	for swing: Array in TrickMove.setup_of(d._a.action).get("swings", []):
		if d._a.action_time >= float(swing[0]) and d._a.action_time < float(swing[1]):
			# That foot goes round the ball or to it, low over the ground: it does not stand there.
			limbs.foot_side = d._a.side * float(swing[2])
			d._model.passes_low = true
	for touch: Array in TrickMove.setup_of(d._a.action).get("feet", []):
		var blend := float(touch[4]) if touch.size() > 4 else _reach_sole_blend
		var w := smoothstep(float(touch[0]) - blend, float(touch[0]), d._a.action_time) \
			* (1.0 - smoothstep(float(touch[1]), float(touch[1]) + blend, d._a.action_time))
		if w <= limbs.foot_weight:
			continue
		limbs.foot_weight = w
		limbs.foot_side = d._a.side * float(touch[2])
		limbs.foot_goal = d._a.ball_at
		limbs.foot_rolls = touch[3] == "sole"
		limbs.foot_on_top = limbs.foot_rolls
		# The inside or the outside of the foot, square behind the ball for the way it sends it (touch[5]: to the side of the trick or away from it).
		limbs.foot_inside = d._a.kick_way.normalized() * float(touch[5]) if touch[3] == "side" else Vector3.ZERO
		limbs.foot_heel = d._a.kick_way if touch[3] == "heel" else Vector3.ZERO


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _ball_room_most: float = _n("ball_room_most", 0.2)
var _ball_room_rate: float = _n("ball_room_rate", 20.0)
var _guard_low_number: float = _n("guard_low", 0.1)
var _reach_sole_blend: float = _n("reach_sole_blend", 0.08)
var _touch_down_most: float = _n("touch_down_most", 0.16)
var _touch_down_rate: float = _n("touch_down_rate", 22.0)
var _touch_hips: float = _n("touch_hips", 0.78)
var _touch_leg: float = _n("touch_leg", 0.82)
var _touch_up_rate: float = _n("touch_up_rate", 8.0)
var _sole_out_seconds: float = _n("sole_out_seconds", 0.12)
var _sole_until: float = _n("sole_until", 0.75)
