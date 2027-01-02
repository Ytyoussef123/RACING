class_name StanceCarry
extends RefCounted
## His weight goes over the standing foot and back over both feet (KickStance).

## animation.json, asked for many times a picture.
static var _numbers: Dictionary = {}
## His way over the ground at the last picture, and in which movement (PlayerAnimator.started).
var _own_before: Vector3 = Vector3.ZERO
var _own_started: int = -1


## A ground pass: his weight goes over the standing foot, then back over both feet.
func _carry_hips(k: KickStance, delta: float, a: PlayerAnimator, limbs: LimbPlacer, place: Vector3, facing: Vector3, velocity: Vector3) -> void:
	var action := a.action
	# Played first time there is no time to be beside the ball: his hips go there as a body can, and on after it, his leg reaches for it.
	k.soon = 1.0 - smoothstep(_stance_soon_from, _stance_soon_to, a.lead) if a.first_time and action in ["pass", "pass_long"] and a.lead > 0.0 else 0.0
	limbs.shift_seconds = _stance_soon_seconds * k.soon
	var own := a.clip == SidePass.CLIP and action == "pass" and a.lead > 0.0
	if own or k.ready > 0.0 and action.is_empty() and a.held_way != Vector3.ZERO:
		_carry_own(k, delta, a, limbs, place, velocity, own)
	elif (action == "pass" or action == "pass_long") and k._set and a.action_time < a.lead + _stance_carry_seconds:
		# The hips stay a little behind the standing foot, as a real player's do.
		var to := (Vector3(k._spot.x - place.x, 0.0, k._spot.z - place.z) - a.plays.body(a.kick_way) * _stance_pass_back) * _stance_carry_share
		var most := _stance_carry_max
		if action == "pass_long":
			var way := a.kick_way
			to = Vector3(k._spot.x - place.x, 0.0, k._spot.z - place.z) - way * _stance_long_back \
				+ Vector3(way.z, 0.0, -way.x) * a.side * _stance_long_away
			most = _stance_long_carry_max
		var there := to.limit_length(most) * smoothstep(0.0, maxf(a.lead * _stance_carry_until, _stance_soon_seconds * k.soon), a.action_time)
		limbs.shift = limbs.shift.lerp(there, 1.0 - exp(-_stance_carry_rate * delta))
	elif k.ready > 0.0 and k._set:
		# Half of his weight is there already.
		limbs.shift = Vector3(k._spot.x - place.x, 0.0, k._spot.z - place.z).limit_length(_stance_carry_max) * _ready_weight * smoothstep(0.0, 1.0, k.ready)
	elif HardShot.is_one(action) and a.kick_way != Vector3.ZERO:
		limbs.shift = Vector3(a.kick_way.z, 0.0, -a.kick_way.x) * a.side * HardShot.aside(a.clip, a.action_time, a.lead) \
			+ HardShot.held_back(a.clip, a.action_time - a.lead, velocity)
		if ChipPass.is_one(action):
			limbs.shift -= velocity.normalized() * k._short * ChipPass.waits(a.action_time, a.lead)
			limbs.shift += ChipPass.over_foot(a.clip, a.action_time - a.lead, facing, a.kick_way, a.side)
	elif action == WingCross.ACTION:
		limbs.shift = Vector3(facing.z, 0.0, -facing.x) * a.side * WingCross.aside(a.action_time, a.lead)
	else:
		limbs.shift = limbs.shift.lerp(Vector3.ZERO, 1.0 - exp(-_stance_carry_back * delta))


## One of the user's own passes: his hips go over the ground as in his file, set on the ball he plays. Walking on, he goes on from there.
func _carry_own(k: KickStance, delta: float, a: PlayerAnimator, limbs: LimbPlacer, place: Vector3, velocity: Vector3, kicks: bool) -> void:
	var way := a.kick_way if kicks else a.held_way
	var across := a.across if kicks else a.held_across
	var side := a.side if kicks else a.windup_side
	var since := SidePass.at(a.action_time, a.lead) if kicks else -SidePass._n("waits", 0.142)
	var left := maxf(0.0, a.lead - a.action_time) if kicks else 0.0
	var goes_to := k.from if left > 0.0 and k.from != Vector3.INF else _flat(place + velocity * left)
	var there := k.ground.shift(goes_to, _flat(velocity), since, way, across, side, k.size) * (k.ready if not kicks else 1.0)
	var goes := SidePassGround.moves(k.ground.pace(_flat(velocity).length()))
	var quick := goes if kicks and a.lead < SidePass._n("soon", 0.2) else 0.0
	if left > 0.0 and quick <= 0.0:
		# With time until the ball, he gets there as he goes, not at once to wait for it.
		var early := minf(SidePass._n("there_before", 0.1), a.lead * SidePass._n("there_before_share", 0.25))
		var comes := smoothstep(0.0, maxf(0.02, a.lead - early), a.action_time)
		there *= lerpf(1.0, comes, goes)
	# Without, he is asked there at once and joining the movements brings him, by one way until the ball, as his standing foot.
	# Nor faster than a body goes: played first time, he is beside the ball a little after it has left.
	limbs.shift_seconds = maxf(SidePass._n("there_share", 0.9) * a.lead, SidePass._n("soon_seconds", 0.3) if a.first_time else 0.0) * quick if left > 0.0 else 0.0
	# What he goes on under a body that stays is taken off at once, or he would tip that much.
	if kicks and _own_started == a.started:
		limbs.shift += (there - _own_before) * goes
	_own_before = there
	_own_started = a.started if kicks else -1
	limbs.shift = limbs.shift.lerp(there, maxf(quick, 1.0 - exp(-SidePass._n("carry_rate", 30.0) * delta)))


static func _flat(at: Vector3) -> Vector3:
	return Vector3(at.x, 0.0, at.z)


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _ready_weight: float = _n("ready_weight", 0.45)
var _stance_carry_back: float = _n("stance_carry_back", 3.5)
var _stance_carry_max: float = _n("stance_carry_max", 0.36)
var _stance_carry_rate: float = _n("stance_carry_rate", 30.0)
var _stance_carry_seconds: float = _n("stance_carry_seconds", 0.2)
var _stance_carry_share: float = _n("stance_carry_share", 0.85)
var _stance_carry_until: float = _n("stance_carry_until", 0.7)
var _stance_long_away: float = _n("stance_long_away", 0.18)
var _stance_long_back: float = _n("stance_long_back", 0.13)
var _stance_long_carry_max: float = _n("stance_long_carry_max", 0.46)
var _stance_soon_from: float = _n("stance_soon_from", 0.15)
var _stance_soon_seconds: float = _n("stance_soon_seconds", 0.3)
var _stance_soon_to: float = _n("stance_soon_to", 0.3)
var _stance_pass_back: float = _n("stance_pass_back", 0.15)
