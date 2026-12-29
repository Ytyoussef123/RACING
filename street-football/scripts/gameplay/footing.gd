class_name Footing
extends RefCounted
## How steady one player is on his legs. Leaning on an opponent, shoulder charges and tackles wear it
## down (BodyDuel, ShoulderCharge, TackleRules), on his own it comes back. Low, he staggers and slows
## for a moment; at nothing he falls, and gets up by himself.
## Numbers: data/config/player.json (duel_*, footing_*).

## 1 steady .. 0 he falls.
var left: float = 1.0
## Shoulder to shoulder with an opponent now: 0..1, comes and goes smoothly (his lean shows it).
var lean: float = 0.0
## Seconds he still staggers (slower).
var stagger_left: float = 0.0
## Seconds until he falls, after a stagger or a kick with an opponent on him (< 0: he does not), and
## the opponent who won it (or null).
var fall_in: float = -1.0
var fall_by: Player = null
## Seconds during which nothing puts him down again.
var safe_left: float = 0.0
## Seconds since he last leaned on somebody.
var _free: float = 9.0
var _staggered: bool = false


func reset() -> void:
	left = 1.0
	lean = 0.0
	stagger_left = 0.0
	fall_in = -1.0
	fall_by = null
	safe_left = 0.0
	_free = 9.0
	_staggered = false


## Called every frame by BodyDuel, before the duels.
func rest(delta: float) -> void:
	_free += delta
	stagger_left = maxf(0.0, stagger_left - delta)
	safe_left = maxf(0.0, safe_left - delta)
	if _free > _n("footing_rest_wait", 0.4):
		left = minf(1.0, left + _n("footing_rest_rate", 0.5) * delta)
		_staggered = _staggered and left < _n("footing_stagger_at", 0.5)
	lean = move_toward(lean, 1.0 if _free < 0.1 else 0.0, _n("duel_lean_rate", 4.0) * delta)


## An opponent's shoulder is against his: `wear` is what it takes from him.
func press(wear: float) -> void:
	_free = 0.0
	left = maxf(0.0, left - wear)


## True once each time his footing gets low: he staggers.
func gives_way() -> bool:
	if _staggered or left >= _n("footing_stagger_at", 0.5):
		return false
	_staggered = true
	stagger_left = _n("footing_stagger_seconds", 0.45)
	return true


## A knock that takes `amount` from him, more when he runs fast (`speed`, m/s). True when he falls.
func knock(amount: float, speed: float) -> bool:
	left = maxf(0.0, left - amount * lerpf(_n("footing_knock_slow", 0.6), _n("footing_knock_fast", 1.5), pace(speed)))
	return left <= 0.0 and safe_left <= 0.0


## His top speed is multiplied by this.
func speed_mult() -> float:
	return lerpf(1.0, _n("duel_speed_mult", 0.95), lean) * (_n("footing_stagger_speed_mult", 0.72) if stagger_left > 0.0 else 1.0)


## True just after a duel (a slide out of it is not a tackle from behind).
func just_leaned() -> bool:
	return _free < _n("duel_just_seconds", 0.8)


## 0 at a jog or slower, 1 at a full sprint.
static func pace(speed: float) -> float:
	return smoothstep(_n("duel_min_speed", 2.5), _n("duel_full_speed", 6.5), speed)


static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("player")
	return float(_numbers.get(key, fallback))
