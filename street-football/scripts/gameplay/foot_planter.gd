class_name FootPlanter
extends RefCounted
## Keeps one foot still on the ground while the body moves over it (look only).
## The movements come from recordings played on the spot: the game moves the player. When the recorded
## foot comes down it slows and stops where it lands; when it lifts, it goes back to the recorded
## place during its swing, starting from the speed it has (Glide): nothing jumps at the landing nor
## at the lift. Standing, a foot left too far from the body makes a small step.
## Lengths in meters. Numbers: data/config/animation.json (plant_*).

## Moved from the recorded place by this much, in the world (y: on the ground or going there, its sole
## is lower or higher than the recorded one).
var offset: Vector3 = Vector3.ZERO
## Turned from the recorded direction by this much (radians around the vertical).
var twist: float = 0.0
## Height added while it steps.
var lift: float = 0.0
var planted: bool = false
## A step in progress: seconds left (0: none).
var step_left: float = 0.0
## Below 1: a foot steps sooner and quicker to its recorded place, the movement needs him to stand as recorded.
var near: float = 1.0
## He turns on the spot (0..1): he may come round further over a foot before it steps.
var pivots: float = 0.0
## Standing, a foot leaves with the recording too, not when it is high (WarmUp).
var leaves: bool = false

var _spot: Vector3 = Vector3.ZERO
var _yaw: float = 0.0
var _step_far: float = 0.0
var _step_long: float = 0.2
## How far from the recorded place it was put on the ground (m), and how far turned.
var _held_at: float = 0.0
var _held_twist: float = 0.0
## The landing, and the way back to the recorded place.
var _land: Glide = Glide.new()
var _back: Glide = Glide.new()
var _twist_from: float = 0.0
var _clear: float = 0.0
## The recorded place at the last picture, how fast it went, and how fast the foot shown goes.
var _was: Vector3 = Vector3.INF
var _speed: Vector3 = Vector3.ZERO
var _raw_speed: Vector3 = Vector3.ZERO
var _shown: Vector3 = Vector3.INF
var _shown_speed: Vector3 = Vector3.ZERO


func reset() -> void:
	offset = Vector3.ZERO
	twist = 0.0
	lift = 0.0
	planted = false
	step_left = 0.0
	_back.stop()
	_land.stop()
	_was = Vector3.INF
	_shown = Vector3.INF


## `at`: the recorded place of the foot in the world now. `height`: how high its sole is above the
## ground. `yaw`: where the body looks. `standing`: 1 standing still, 0 running. `other_steps`: the
## other foot is in the air for a step. `free`: it swings low, it does not land. `carry`: he needs this
## foot on the ground (FootSupport), 0 to 1, moved by `under` (m) to be under him.
func update(delta: float, at: Vector3, height: float, yaw: float, standing: float, other_steps: bool, free: bool = false, carry: float = 0.0, under: Vector3 = Vector3.ZERO) -> void:
	# On the ground y is how high the sole is.
	var there := Vector3(at.x, height, at.z)
	var dt := maxf(0.0001, delta)
	var now := Vector3.ZERO if _was == Vector3.INF else ((there - _was) / dt).limit_length(_plant_speed_most)
	# On a slow phone the movements are read every other picture: the speed between two is the mean.
	_speed = now if FrameRate.full_motion else (now + _raw_speed) * 0.5
	_raw_speed = now
	_was = there
	if step_left > 0.0:
		_step(delta)
	else:
		_stand_or_swing(delta, there, yaw, standing, other_steps, free, carry)
	# Never under the ground, and over it as long as it goes fast: a sole does not scrape.
	var shown := there + offset
	if carry > 0.0 and not planted:
		shown += under * carry
		shown.y = lerpf(maxf(0.0, shown.y), 0.0, carry)
		offset.x = shown.x - there.x
		offset.z = shown.z - there.z
	var goes := 0.0 if _shown == Vector3.INF else Vector2(shown.x - _shown.x, shown.z - _shown.z).length() / dt
	var clear := smoothstep(_plant_clear_from, _plant_clear_to, goes) * _plant_clear_height * (1.0 - carry)
	_clear = lerpf(_clear, clear, 1.0 - exp(-_plant_clear_rate * dt))
	# Added little by little: a foot that is high already keeps its way.
	var high := maxf(0.0, shown.y)
	shown.y = maxf(high, high + _clear * (1.0 - smoothstep(0.0, _plant_clear_height * 2.0, high)))
	offset.y = shown.y - height
	_shown_speed = Vector3.ZERO if _shown == Vector3.INF else ((shown - _shown) / dt).limit_length(_plant_speed_most)
	_shown = shown


## Another movement starts, PoseCarry joins it: a foot that stands stays where it is if the new movement
## wants it near there; if not it is the new movement's at once.
func rejoin(at: Vector3, height: float, standing: float) -> void:
	var there := Vector3(at.x, height, at.z)
	if planted and step_left <= 0.0 and height < _plant_height \
			and Vector2(_spot.x - at.x, _spot.z - at.z).length() < lerpf(_plant_keep_run, _plant_drift_stand, standing):
		_was = there
		return
	reset()


func _stand_or_swing(delta: float, there: Vector3, yaw: float, standing: float, other_steps: bool, free: bool, carry: float) -> void:
	var height := there.y
	var over := Vector2(_speed.x, _speed.z).length()
	var down := height < (_plant_release_height if planted else _plant_height)
	# On its way up already: it leaves with the recording, not when it is high.
	if _speed.y > _plant_rising and height > _plant_rising_height and standing < 0.5 \
			or leaves and (_speed.y > _warm_foot_rises and height > _warm_foot_height \
			or over > _warm_foot_goes * (1.0 if planted else 0.7)):
		down = false
	# Low over the ground but still swinging forward: it lands when it has come back under the body.
	if free or over > _plant_land_speed and (not planted or height > 0.02):
		down = false
	# It carries him: on the ground whatever the recording does.
	if carry >= 1.0:
		down = true
	if not down:
		if planted:
			planted = false
			_leave(_plant_swing_seconds)
	elif not planted:
		planted = true
		_held_at = 0.0
		_held_twist = 0.0
		# It does not stop at once: it lands a little further on its way.
		var here := there + _back.step(delta)
		if carry >= 1.0 and _shown != Vector3.INF:
			here = _shown + _shown_speed * delta
		var further := (Vector3(_shown_speed.x, 0.0, _shown_speed.z) * _plant_land_share).limit_length(_plant_land_far)
		_spot = Vector3(here.x, 0.0, here.z) + further
		_yaw = yaw + twist
		_land.start(here - _spot, _shown_speed, _plant_land_seconds, _plant_slow, _plant_far)
		_back.stop()
	if planted:
		offset = _spot + _land.step(delta) - there
		twist = wrapf(_yaw - yaw, -PI, PI)
		var far := lerpf(_plant_drift_run, _plant_drift_stand, standing) * near
		var turned := deg_to_rad(lerpf(lerpf(_plant_twist_run, _plant_twist_stand, standing), _plant_twist_pivot, pivots))
		var gone := maxf(0.0, Vector2(offset.x, offset.z).length() - _held_at)
		if gone > _plant_drift_lost:
			# Out of his leg's reach: it leaves the ground from where it stands. Brought nearer at once, it jumped along the ground.
			_start_step()
		elif (gone > far or absf(wrapf(twist - _held_twist, -PI, PI)) > turned) and (not other_steps or standing < 0.5):
			_start_step()
		return
	offset = _back.step(delta)
	twist = _twist_from * _back.left() if _back.playing() else 0.0


## Something else put the foot on the ground (KickStance, CutStance), `moved` from the recorded place
## `at` and turned by `turned` from the recorded direction: it stays there when let go, until the body leaves it behind: at once if
## it is far from the recorded place already, or only as far again (`there`: it came down there and carries him).
func hold(at: Vector3, moved: Vector3, yaw: float, turned: float = 0.0, there: bool = false) -> void:
	_held_at = Vector2(moved.x, moved.z).length() if there else 0.0
	_held_twist = turned if there else 0.0
	_spot = Vector3(at.x + moved.x, 0.0, at.z + moved.z)
	offset = _spot - (_was if _was != Vector3.INF else _spot)
	_shown = _spot
	_shown_speed = Vector3.ZERO
	_yaw = yaw + turned
	twist = wrapf(turned, -PI, PI)
	lift = 0.0
	step_left = 0.0
	planted = true
	_land.stop()
	_back.stop()


## The body has gone too far: the foot leaves the ground.
func let_go() -> void:
	if step_left <= 0.0:
		_start_step()


## Back to the recorded place in `seconds`, from the speed the foot has beside it.
func _leave(seconds: float) -> void:
	_twist_from = twist
	_back.start(offset, _shown_speed - _speed, seconds, _plant_slow, _plant_far)


func _start_step() -> void:
	planted = false
	_step_long = _plant_step_seconds * maxf(near, _plant_step_quick)
	step_left = _step_long
	_step_far = Vector2(offset.x, offset.z).length()
	_leave(step_left)


func _step(delta: float) -> void:
	step_left = maxf(0.0, step_left - delta)
	var t := 1.0 - step_left / _step_long
	offset = _back.step(delta)
	twist = _twist_from * _back.left() if _back.playing() else 0.0
	# Off the ground and down again without a knock.
	lift = pow(sin(t * PI), 1.5) * minf(_plant_step_lift, 0.04 + _step_far * 0.3)
	if step_left <= 0.0:
		lift = 0.0


## animation.json, asked for many times a picture.
static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _plant_clear_from: float = _n("plant_clear_from", 1.0)
var _plant_clear_height: float = _n("plant_clear_height", 0.045)
var _plant_clear_rate: float = _n("plant_clear_rate", 40.0)
var _plant_clear_to: float = _n("plant_clear_to", 5.0)
var _plant_drift_lost: float = _n("plant_drift_lost", 0.8)
var _plant_drift_run: float = _n("plant_drift_run", 0.42)
var _plant_drift_stand: float = _n("plant_drift_stand", 0.14)
var _plant_far: float = _n("plant_far", 0.08)
var _plant_height: float = _n("plant_height", 0.05)
var _plant_keep_run: float = _n("plant_keep_run", 0.3)
var _plant_land_far: float = _n("plant_land_far", 0.08)
var _plant_land_seconds: float = _n("plant_land_seconds", 0.09)
var _plant_land_share: float = _n("plant_land_share", 0.02)
var _plant_land_speed: float = _n("plant_land_speed", 3.5)
var _plant_release_height: float = _n("plant_release_height", 0.075)
var _plant_rising: float = _n("plant_rising", 0.5)
var _plant_rising_height: float = _n("plant_rising_height", 0.03)
var _plant_slow: float = _n("plant_slow", 180.0)
var _plant_speed_most: float = _n("plant_speed_most", 14.0)
var _plant_step_lift: float = _n("plant_step_lift", 0.07)
var _plant_step_quick: float = _n("plant_step_quick", 0.7)
var _plant_step_seconds: float = _n("plant_step_seconds", 0.2)
var _plant_swing_seconds: float = _n("plant_swing_seconds", 0.2)
var _plant_twist_run: float = _n("plant_twist_run", 70.0)
var _plant_twist_pivot: float = _n("plant_twist_pivot", 52.0)
var _plant_twist_stand: float = _n("plant_twist_stand", 32.0)
var _warm_foot_goes: float = _n("warm_foot_goes", 0.35)
var _warm_foot_height: float = _n("warm_foot_height", 0.012)
var _warm_foot_rises: float = _n("warm_foot_rises", 0.1)
