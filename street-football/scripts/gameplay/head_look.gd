class_name HeadLook
extends RefCounted
## Where a player looks (look only), every frame, and how his head gets there:
##  - without the ball he follows it, and now and then checks a teammate or an opponent over his shoulder;
##  - with the ball he runs with his eyes up the court, looks down when his foot touches it, and looks
##    for a teammate now and then;
##  - before a kick he looks where it goes, takes a quick look at the ball until the foot meets it, then looks
##    where he sent it; on the wing he watches the ones he can cross to before that (WingLook);
##  - defending face to face, in goal, and while his own pass travels, he does not take his eyes off the ball.
## The head turns like a weight on a spring: it starts and stops softly, never faster than a person's, and
## stays on what he looks at while his body turns under it. LimbPlacer puts the turn on the
## head, the neck and a little on the chest. Numbers: data/config/animation.json (look_*).

## Radians from straight ahead: + to his left, + down.
var yaw: float = 0.0
var pitch: float = 0.0
## How much the head is held on what he looks at (0: as recorded, 1: fully).
var hold: float = 0.0

var _wing: WingLook = WingLook.new()
## Where the face points in the world (radians around the vertical), and how fast it turns.
var _facing: float = 0.0
var _body: float = INF
var _yaw_speed: float = 0.0
var _pitch_speed: float = 0.0
## Seconds to the next glance, and left in this one; who is looked at.
var _wait: float = -1.0
var _glance: float = 0.0
var _at_whom: Player = null
var _count: int = 0
## 1 eyes on the ball at his feet, 0 up the court.
var _down: float = 0.0


## `place`, `way`: where the body is and how it is turned.
func update(delta: float, a: PlayerAnimator, place: Vector3, way: Basis, free_head: bool) -> void:
	var eyes := place + Vector3.UP * _look_eye_height
	var target := _target(delta, a, place, way)
	var to := way.orthonormalized().inverse() * (target - eyes)
	var side := atan2(to.x, to.z)
	# Watching a celebration, the head turns less and slower: the body does the rest.
	var limit := deg_to_rad(_look_calm_yaw_max if a.calm else _look_yaw_max)
	# Right behind him, he does not try to see it.
	var seen := 1.0 - smoothstep(_look_calm_from, _look_calm_to, absf(side)) if a.calm \
		else 1.0 - smoothstep(_look_behind_from, _look_behind_to, absf(side))
	var goal_yaw := clampf(side, -limit, limit) * seen
	var share := lerpf(_look_pitch_share, _look_pitch_share_down, _down)
	var goal_pitch := clampf(atan2(-to.y, Vector2(to.x, to.z).length()) * share, deg_to_rad(_look_pitch_min), deg_to_rad(lerpf(_look_pitch_max, _look_pitch_down_max, _down)))
	if free_head or not a.ball_known:
		goal_yaw = 0.0
		goal_pitch = 0.0
	hold = move_toward(hold, 0.0 if free_head or not a.ball_known else 1.0, delta * _look_hold_rate)
	if delta <= 0.0:
		return
	var body := atan2(way.z.x, way.z.z)
	if _body == INF or absf(wrapf(body - _body, -PI, PI)) > 1.0:
		# Put facing another way at once.
		_facing = body + yaw
	_body = body
	# A spring without bounce, in small steps so that a slow picture does not shake it.
	# The look at the ball before it is struck is quick: there is hardly a tenth of a second for it.
	var rate := _look_calm_rate if a.calm else lerpf(_look_rate, _look_strike_rate, _down if a.striking() or a.action.begins_with("receive") else 0.0)
	var fastest := deg_to_rad(_look_fastest_degrees)
	var steps := ceili(delta / 0.02)
	yaw = wrapf(_facing - body, -PI, PI)
	for i in range(steps):
		var dt := delta / steps
		_yaw_speed = clampf(_yaw_speed + (rate * rate * (goal_yaw - yaw) - 2.0 * rate * _yaw_speed) * dt, -fastest, fastest)
		_pitch_speed = clampf(_pitch_speed + (rate * rate * (goal_pitch - pitch) - 2.0 * rate * _pitch_speed) * dt, -fastest, fastest)
		yaw += _yaw_speed * dt
		pitch += _pitch_speed * dt
	# His neck goes no further: the body takes the head along, little by little near the end.
	var most := deg_to_rad(_look_yaw_most)
	var soft := deg_to_rad(20.0)
	if absf(yaw) > most - soft:
		yaw = signf(yaw) * (most - soft * exp(-(absf(yaw) - most + soft) / soft))
	_facing = body + yaw


func _target(delta: float, a: PlayerAnimator, place: Vector3, way: Basis) -> Vector3:
	var ahead := Vector3(way.z.x, 0.0, way.z.z).normalized()
	var far := _look_far
	var head := Vector3.UP * _look_far_height
	var down := 0.0
	var target := a.ball_at
	var across := _wing.target(delta, a, place)
	if a.striking():
		# Where it goes at the start of the swing, then the ball until the contact.
		_stop_glance()
		if a.kick_way != Vector3.ZERO and a.action_time < a.lead - _look_ball_seconds:
			target = place + a.kick_way * far + head
		else:
			down = 1.0
	elif _sent(a):
		_stop_glance()
		target = place + a.kick_way * far + head
	elif (a.action == "cut" or a.pivot > 0.15 and a.action.is_empty()) and a.has_ball and a.wanted.length() > 0.3:
		# Turning with the ball, his eyes go first where he wants to go; a look down at each touch.
		_stop_glance()
		down = _look_touch_down if _touching(a) else _look_carry_down
		target = (place + a.wanted.normalized() * far + head).lerp(a.ball_at, down)
	elif not a.action.is_empty() or a.keeper or a.guarding or a.holding or a.watches:
		_stop_glance()
		if a.action.begins_with("receive"):
			# He watches the ball right onto his foot.
			down = 1.0 - smoothstep(_look_receive_near, _look_receive_far, Vector2(a.ball_at.x - place.x, a.ball_at.z - place.z).length())
	elif a.windup_amount > 0.0 and not (a.has_ball and a.move > 0.5):
		_stop_glance()
		if a.windup_amount < _look_windup_until:
			target = place + ahead * far + head
	elif across != Vector3.INF:
		# He watches the ones in front of the goal, and each touch for a moment.
		_stop_glance()
		down = _look_wing_touch_down if _touching(a) else 0.0
		target = across.lerp(a.ball_at, down)
	else:
		var mate := _glancing(delta, a, place, ahead)
		if is_instance_valid(mate):
			target = mate.global_position + head
		elif a.has_ball:
			# Eyes up, down for each touch.
			down = _look_touch_down if _touching(a) else _look_carry_down
			target = (place + ahead * far + head).lerp(a.ball_at, down)
	_down = move_toward(_down, down, delta * (_look_strike_down_rate if a.striking() else _look_down_rate))
	return target


func _touching(a: PlayerAnimator) -> bool:
	return a.touch_time >= 0.0 and a.touch_time < a.touch_lead + _look_touch_after


## He has just sent a pass or a cross: his eyes go back to where he sent it.
func _sent(a: PlayerAnimator) -> bool:
	return a.action in ["pass", "pass_long", "cross_wing", ChipPass.WING, ChipPass.AHEAD] and a.kick_way != Vector3.ZERO \
		and a.action_time < a.lead + _look_sent_seconds


## The player he looks at now for a moment, or null.
func _glancing(delta: float, a: PlayerAnimator, place: Vector3, ahead: Vector3) -> Player:
	if _glance > 0.0:
		_glance -= delta
		return _at_whom if is_instance_valid(_at_whom) else null
	var near := a.ball_at.distance_to(place)
	# The ball is coming to him or right there: he does not look away.
	var coming := not a.has_ball and (near < _look_glance_min_ball or a.ball_speed.dot(place - a.ball_at) > near * _look_glance_ball_speed)
	if _wait < 0.0:
		_wait = _pause(a)
	_wait -= delta
	if _wait > 0.0 or coming:
		return null
	_wait = -1.0
	_at_whom = _someone(a, place, ahead)
	_glance = _look_glance_seconds if is_instance_valid(_at_whom) else 0.0
	return _at_whom


func _stop_glance() -> void:
	_glance = 0.0


## Seconds between two glances: never regular, no random numbers (the match must stay the same).
func _pause(a: PlayerAnimator) -> float:
	_count += 1
	var part := fposmod(sin(float(_count) * 12.9898 + a.beat) * 43758.5453, 1.0)
	var span: Array = Config.get_value("animation", "look_pause_with_ball" if a.has_ball else "look_pause", [1.6, 4.0])
	return lerpf(float(span[0]), float(span[1]), part)


## With the ball: a teammate in front of him. Without: anyone he does not see while watching the ball.
func _someone(a: PlayerAnimator, place: Vector3, ahead: Vector3) -> Player:
	if not is_instance_valid(a.team):
		return null
	var list: Array = a.team.players.duplicate()
	if not a.has_ball and is_instance_valid(a.team.opponent) and _count & 1 == 0:
		list = a.team.opponent.players
	var to_ball := Vector3(a.ball_at.x - place.x, 0.0, a.ball_at.z - place.z).normalized()
	var best: Player = null
	var best_score := INF
	for other: Player in list:
		var to := Vector3(other.global_position.x - place.x, 0.0, other.global_position.z - place.z)
		var far := to.length()
		if far < 1.0 or far > _look_glance_far or absf(ahead.angle_to(to)) > deg_to_rad(_look_glance_angle):
			continue
		var score := far * 0.1 + (absf(ahead.angle_to(to)) if a.has_ball else -to_ball.angle_to(to))
		if score < best_score:
			best_score = score
			best = other
	return best


## animation.json, asked for many times a picture.
static var _numbers: Dictionary = {}


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _look_ball_seconds: float = _n("look_ball_seconds", 0.2)
var _look_behind_from: float = _n("look_behind_from", 2.3)
var _look_behind_to: float = _n("look_behind_to", 2.9)
var _look_calm_from: float = _n("look_calm_from", 1.2)
var _look_calm_rate: float = _n("look_calm_rate", 6.0)
var _look_calm_to: float = _n("look_calm_to", 2.0)
var _look_calm_yaw_max: float = _n("look_calm_yaw_max", 40.0)
var _look_carry_down: float = _n("look_carry_down", 0.3)
var _look_down_rate: float = _n("look_down_rate", 6.0)
var _look_eye_height: float = _n("look_eye_height", 1.65)
var _look_far: float = _n("look_far", 9.0)
var _look_far_height: float = _n("look_far_height", 1.3)
var _look_fastest_degrees: float = _n("look_fastest_degrees", 420.0)
var _look_glance_angle: float = _n("look_glance_angle", 105.0)
var _look_glance_ball_speed: float = _n("look_glance_ball_speed", 5.0)
var _look_glance_far: float = _n("look_glance_far", 16.0)
var _look_glance_min_ball: float = _n("look_glance_min_ball", 4.0)
var _look_glance_seconds: float = _n("look_glance_seconds", 0.5)
var _look_hold_rate: float = _n("look_hold_rate", 5.0)
var _look_pitch_down_max: float = _n("look_pitch_down_max", 44.0)
var _look_pitch_max: float = _n("look_pitch_max", 32.0)
var _look_pitch_min: float = _n("look_pitch_min", -22.0)
var _look_pitch_share: float = _n("look_pitch_share", 0.6)
var _look_pitch_share_down: float = _n("look_pitch_share_down", 0.85)
var _look_rate: float = _n("look_rate", 11.0)
var _look_receive_far: float = _n("look_receive_far", 2.6)
var _look_receive_near: float = _n("look_receive_near", 1.0)
var _look_sent_seconds: float = _n("look_sent_seconds", 0.8)
var _look_strike_down_rate: float = _n("look_strike_down_rate", 16.0)
var _look_strike_rate: float = _n("look_strike_rate", 19.0)
var _look_touch_after: float = _n("look_touch_after", 0.05)
var _look_touch_down: float = _n("look_touch_down", 0.75)
var _look_windup_until: float = _n("look_windup_until", 0.55)
var _look_wing_touch_down: float = _n("look_wing_touch_down", 0.6)
var _look_yaw_max: float = _n("look_yaw_max", 72.0)
var _look_yaw_most: float = _n("look_yaw_most", 88.0)
