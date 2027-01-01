class_name BodyLean
extends RefCounted
## How he leans (ModelDriver): with his speed and his turns, into an opponent, on the bad leg, over one leg as he waits.

var _cfg: Dictionary = Config.get_section("animation")
## How he leaned at the last picture (to his side, forward).
var _leaned: Vector2 = Vector2.ZERO
## He still straightens from a pass played first time (_straightens).
var _straightening: bool = false
## The side of the opponent he leans on (to his right, ahead).
var _press: Vector2 = Vector2.ZERO
## How much he limps (0..1).
var _limp: float = 0.0
var _rests: float = 0.0
## How he leans at last (to his side, forward), how fast that changes, and for which movement (PlayerAnimator.started).
var _at: Vector2 = Vector2.ZERO
var _goes: Vector2 = Vector2.ZERO
var _for: int = -1


## With his speed, into his turn, and for what he does.
func _lean(d: ModelDriver, delta: float, limbs: LimbPlacer, facing: Vector3) -> void:
	limbs.lean_forward = deg_to_rad(clampf(d._a.accel * _accel_lean_per_ms2, -_brake_lean_max_degrees,
		_accel_lean_max_degrees))
	limbs.lean_side = deg_to_rad(d._a.turn_lean) - deg_to_rad(_duel_lean(d)) * d._a.side
	if d._a.action in ["pass", "pass_long", "cross_wing", "volley", "roulette", "tackle_stand", "tackled", "receive_air", "receive_chest"] or d._a.action.begins_with("celebrate") or TrickMove.is_one(d._a.action):
		# These movements hold the body as they should.
		var own := RigPose.envelope(clampf(d._a.action_time / d._a.action_duration, 0.0, 1.0), 0.12, 0.6)
		limbs.lean_forward *= 1.0 - own
		limbs.lean_side *= 1.0 - own
	if (HardShot.is_one(d._a.action) or SlideTackle.playing(d._a) or d._a.clip == SidePass.CLIP and d._a.action == "pass") and d._model.recordings.keeps(d._a.clip, "own_arms"):
		# From its first picture on, not by the weight the movement before had (a control on the run): one picture later his hips would jump.
		var holds := d._model.action_weight if d._model.started == d._a.started else 1.0
		limbs.lean_forward *= 1.0 - holds
		limbs.lean_side *= 1.0 - holds
	limbs.lean_forward = lerpf(limbs.lean_forward, deg_to_rad(d._cut.lean_forward), d._cut.amount)
	limbs.lean_side = lerpf(limbs.lean_side, deg_to_rad(d._cut.lean_side), d._cut.amount)
	if GetUp.playing(d._a):
		# None of his run's from the first picture on: he has turned at once, they would lean him another way for one picture.
		limbs.lean_forward = 0.0
		limbs.lean_side = 0.0
	_limp = move_toward(_limp, 1.0 if d._a.hurt else 0.0, delta * 2.0)
	if _limp > 0.0:
		# Over the bad leg (the right one) he drops to its side, quickly; on the good one he takes his time.
		var step := maxf(0.0, d._model.stride.over_right_leg())
		limbs.lean_side += deg_to_rad(_limp_lean_degrees) * step * _limp * d._a.move
		limbs.lean_forward += deg_to_rad(_limp_forward_degrees) * (0.4 + 0.6 * step) * _limp * d._a.move
	if d._a.brace > 0.0:
		# He leans on the other one, a little lower on his legs (lean_side: + to his left).
		var to := d._a.rival if d._a.rival != Vector3.ZERO else facing
		var on_side := to.z * facing.x - to.x * facing.z
		_press = _press.lerp(Vector2(on_side, to.dot(facing)), 1.0 - exp(-8.0 * delta))
		limbs.lean_side -= deg_to_rad(lerpf(_brace_lean_degrees, _duel_lean_degrees, d._a.duel)) * _press.x * d._a.brace
		limbs.lean_forward += deg_to_rad(_brace_lean_degrees) * 0.25 * maxf(0.0, _press.y) * d._a.brace


## Shoulder duel: he leans into the opponent; the one who is pushed is thrown to the other side.
func _duel_lean(d: ModelDriver) -> float:
	if d._a.action != "shoulder" and d._a.action != "stumble":
		return 0.0
	var t := clampf(d._a.action_time / d._a.action_duration, 0.0, 1.0)
	return _n(d._a.action + "_lean_degrees", 0.0) * RigPose.envelope(t, 0.2, 0.45)


## A pass played first time: what he leaned into his run goes as fast as a body straightens. Gone at once, his hips jumped aside.
func _straightens(d: ModelDriver, delta: float, limbs: LimbPlacer) -> void:
	var asked := Vector2(limbs.lean_side, limbs.lean_forward)
	# He runs off out of it before he has straightened: on at the same pace until he leans as his run asks.
	_straightening = d._stance.soon > 0.0 or _straightening and d._a.action.is_empty()
	if _straightening:
		var most := deg_to_rad(lerpf(900.0, _stance_soon_straightens, d._stance.soon) if d._stance.soon > 0.0 else _stance_soon_leans) * delta
		limbs.lean_side = clampf(limbs.lean_side, _leaned.x - most, _leaned.x + most)
		limbs.lean_forward = clampf(limbs.lean_forward, _leaned.y - most, _leaned.y + most)
	_leaned = Vector2(limbs.lean_side, limbs.lean_forward)
	if d._stance.soon <= 0.0 and _leaned.is_equal_approx(asked):
		_straightening = false


## Last: he leans like something with weight. Each reason to lean (a turn, a cut, a brake) comes and goes by itself, and where one took over from
## the other his lean turned back in one picture (3.6 m/s at his hips). Not in a movement, which is joined to what he did by PoseCarry.
func _with_weight(d: ModelDriver, delta: float, limbs: LimbPlacer) -> void:
	var asked := Vector2(limbs.lean_side, limbs.lean_forward)
	if not d._a.action.is_empty() or d._a.started != _for or delta <= 0.0:
		_for = d._a.started
		_goes = ((asked - _at) / delta).limit_length(_lean_goes_most) if delta > 0.0 else Vector2.ZERO
		_at = asked
		return
	var gap := _at - asked
	var goes := _goes + _lean_rate * gap
	var fades := exp(-_lean_rate * delta)
	_at = asked + (gap + goes * delta) * fades
	_goes = (_goes - _lean_rate * goes * delta) * fades
	limbs.lean_side = _at.x
	limbs.lean_forward = _at.y


## Standing and waiting, his weight goes from one leg to the other, slowly, and stays there a while: the hips go over
## that foot and his shoulders come back over the middle. Nobody stands like a post.
func _rest_on_a_leg(d: ModelDriver, delta: float, limbs: LimbPlacer) -> Vector3:
	var amount := smoothstep(0.0, 1.0, limbs.posture.tall) if limbs.posture != null else 0.0
	if amount <= 0.0:
		return Vector3.ZERO
	_rests = fposmod(_rests + delta / _rest_seconds, 1.0)
	var over := tanh(_rest_stays * sin(_rests * TAU)) * amount
	limbs.lean_side -= deg_to_rad(_rest_lean_degrees) * over
	return d._model.way().x.normalized() * over * _rest_hips + Vector3.DOWN * absf(over) * _rest_down


func _n(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _accel_lean_max_degrees: float = _n("accel_lean_max_degrees", 12.0)
var _accel_lean_per_ms2: float = _n("accel_lean_per_ms2", 0.8)
var _brace_lean_degrees: float = _n("brace_lean_degrees", 7.0)
var _brake_lean_max_degrees: float = _n("brake_lean_max_degrees", 9.0)
var _duel_lean_degrees: float = _n("duel_lean_degrees", 14.0)
var _lean_goes_most: float = _n("lean_goes_most", 3.0)
var _lean_rate: float = _n("lean_rate", 26.0)
var _limp_forward_degrees: float = _n("limp_forward_degrees", 5.0)
var _limp_lean_degrees: float = _n("limp_lean_degrees", 7.0)
var _rest_down: float = _n("rest_down", 0.007)
var _rest_hips: float = _n("rest_hips", 0.04)
var _rest_lean_degrees: float = _n("rest_lean_degrees", 1.6)
var _rest_seconds: float = _n("rest_seconds", 6.5)
var _rest_stays: float = _n("rest_stays", 1.8)
var _stance_soon_leans: float = _n("stance_soon_leans", 90.0)
var _stance_soon_straightens: float = _n("stance_soon_straightens", 40.0)
