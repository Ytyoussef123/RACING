class_name HeadLook
extends RefCounted
## Where a player looks (look only), every frame, and how his head gets there:
##  - without the ball he follows it, and now and then checks a teammate or an opponent over his shoulder;
##  - with the ball he runs with his eyes up the court, looks down when his foot touches it, and looks
##    for a teammate now and then;
##  - before a kick he looks where it goes, then at the ball until the foot meets it, then follows it;
##  - defending face to face, and in goal, he does not take his eyes off the ball.
## The head turns like a weight on a spring: it starts and stops softly. LimbPlacer puts the turn on the
## head, the neck and a little on the chest. Numbers: data/config/animation.json (look_*).

## Radians from straight ahead: + to his left, + down.
var yaw: float = 0.0
var pitch: float = 0.0
## How much the head is held on what he looks at (0: as recorded, 1: fully).
var hold: float = 0.0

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
	var eyes := place + Vector3.UP * _n("look_eye_height", 1.65)
	var target := _target(delta, a, place, way)
	var to := way.orthonormalized().inverse() * (target - eyes)
	var side := atan2(to.x, to.z)
	# Watching a celebration, the head turns less and slower: the body does the rest.
	var limit := deg_to_rad(_n("look_calm_yaw_max", 40.0) if a.calm else _n("look_yaw_max", 72.0))
	# Right behind him, he does not try to see it.
	var seen := 1.0 - smoothstep(_n("look_calm_from", 1.2), _n("look_calm_to", 2.0), absf(side)) if a.calm \
		else 1.0 - smoothstep(_n("look_behind_from", 2.3), _n("look_behind_to", 2.9), absf(side))
	var goal_yaw := clampf(side, -limit, limit) * seen
	var share := lerpf(_n("look_pitch_share", 0.6), _n("look_pitch_share_down", 0.85), _down)
	var goal_pitch := clampf(atan2(-to.y, Vector2(to.x, to.z).length()) * share, deg_to_rad(_n("look_pitch_min", -22.0)), deg_to_rad(_n("look_pitch_max", 32.0)))
	if free_head or not a.ball_known:
		goal_yaw = 0.0
		goal_pitch = 0.0
	hold = move_toward(hold, 0.0 if free_head or not a.ball_known else 1.0, delta * _n("look_hold_rate", 5.0))
	if delta <= 0.0:
		return
	# A spring without bounce, in small steps so that a slow picture does not shake it.
	var rate := _n("look_calm_rate", 6.0) if a.calm else _n("look_rate", 13.0)
	var steps := ceili(delta / 0.02)
	for i in range(steps):
		var dt := delta / steps
		_yaw_speed += (rate * rate * (goal_yaw - yaw) - 2.0 * rate * _yaw_speed) * dt
		_pitch_speed += (rate * rate * (goal_pitch - pitch) - 2.0 * rate * _pitch_speed) * dt
		yaw += _yaw_speed * dt
		pitch += _pitch_speed * dt


func _target(delta: float, a: PlayerAnimator, place: Vector3, way: Basis) -> Vector3:
	var ahead := Vector3(way.z.x, 0.0, way.z.z).normalized()
	var far := _n("look_far", 9.0)
	var head := Vector3.UP * _n("look_far_height", 1.3)
	var down := 0.0
	var target := a.ball_at
	if a.striking():
		# Where it goes at the start of the swing, then the ball until the contact.
		_stop_glance()
		if a.kick_way != Vector3.ZERO and a.action_time < a.lead * _n("look_aim_until", 0.35):
			target = place + a.kick_way * far + head
		else:
			down = 1.0
	elif not a.action.is_empty() or a.keeper or a.guarding or a.holding:
		_stop_glance()
	elif a.windup_amount > 0.0 and not (a.has_ball and a.move > 0.5):
		_stop_glance()
		if a.windup_amount < _n("look_windup_until", 0.55):
			target = place + ahead * far + head
	else:
		var mate := _glancing(delta, a, place, ahead)
		if mate != null:
			target = mate.global_position + head
		elif a.has_ball:
			# Eyes up, down for each touch.
			var touching := a.touch_time >= 0.0 and a.touch_time < a.touch_lead + _n("look_touch_after", 0.05)
			down = _n("look_touch_down", 0.75) if touching else _n("look_carry_down", 0.3)
			target = (place + ahead * far + head).lerp(a.ball_at, down)
	_down = move_toward(_down, down, delta * _n("look_down_rate", 6.0))
	return target


## The player he looks at now for a moment, or null.
func _glancing(delta: float, a: PlayerAnimator, place: Vector3, ahead: Vector3) -> Player:
	if _glance > 0.0:
		_glance -= delta
		return _at_whom if is_instance_valid(_at_whom) else null
	var near := a.ball_at.distance_to(place)
	# The ball is coming to him or right there: he does not look away.
	var coming := not a.has_ball and (near < _n("look_glance_min_ball", 4.0) or a.ball_speed.dot(place - a.ball_at) > near * _n("look_glance_ball_speed", 5.0))
	if _wait < 0.0:
		_wait = _pause(a)
	_wait -= delta
	if _wait > 0.0 or coming:
		return null
	_wait = -1.0
	_at_whom = _someone(a, place, ahead)
	_glance = _n("look_glance_seconds", 0.5) if _at_whom != null else 0.0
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
	if a.team == null:
		return null
	var list: Array = a.team.players.duplicate()
	if not a.has_ball and a.team.opponent != null and _count % 2 == 0:
		list = a.team.opponent.players
	var to_ball := Vector3(a.ball_at.x - place.x, 0.0, a.ball_at.z - place.z).normalized()
	var best: Player = null
	var best_score := INF
	for other: Player in list:
		var to := Vector3(other.global_position.x - place.x, 0.0, other.global_position.z - place.z)
		var far := to.length()
		if far < 1.0 or far > _n("look_glance_far", 16.0) or absf(ahead.angle_to(to)) > deg_to_rad(_n("look_glance_angle", 105.0)):
			continue
		var score := far * 0.1 + (absf(ahead.angle_to(to)) if a.has_ball else -to_ball.angle_to(to))
		if score < best_score:
			best_score = score
			best = other
	return best


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
