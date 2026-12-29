class_name PassWatch
extends RefCounted
## He has passed or crossed and the ball is on its way: he slows down out of his kick, then walks or jogs, turned to
## where he sent it, until somebody has the ball. Then he is free to run where he likes (AfterPass).
## He goes toward his next place, but gently: a jog when it is ahead of him, a walk across, a few steps back when he has
## to drop off. Going away from the ball he never turns his back on it, he waits for it to arrive.
## Numbers: data/config/ai.json (watch_pass_*).

var active: bool = false
## How hard he slows down now (m/s2, RunOn).
var slowing: float = 5.0
## Seconds left in which he comes round to where he goes, once the ball has arrived (leave).
var leaving: float = 0.0

## The kick he watches, whether it was meant for a teammate, and the way the ball left.
var _kick: int = -1
var _for_mate: bool = false
var _way: Vector3 = Vector3.RIGHT
var _time: float = 0.0
## The way he is turned (radians) and how fast it changes; the side he turns on when the ball is right behind him.
var _yaw: float = 0.0
var _spin: float = 0.0
var _side: float = 0.0
## Where he goes, how fast (m/s), and whether he steps back.
var _heading: Vector3 = Vector3.ZERO
var _pace: float = 0.0
var _backward: bool = false


## `player` has just passed the ball (Kicks.kick).
func begin(player: Player, ctx: MatchContext) -> void:
	active = true
	leaving = 0.0
	slowing = _n("watch_pass_slows", 5.0)
	_kick = ctx.possession.kick_count
	_for_mate = ctx.possession.pass_target != null
	_time = 0.0
	var way := Steering.flat(ctx.ball.velocity)
	_way = way.normalized() if way.length() > 0.5 else player.motion.facing
	_yaw = atan2(player.motion.facing.x, player.motion.facing.z)
	_spin = 0.0
	_side = 0.0
	var run := Steering.flat(player.motion.velocity)
	_pace = run.length()
	_heading = run / _pace if _pace > 0.3 else Vector3.ZERO
	_backward = false


func stop() -> void:
	active = false
	leaving = 0.0


## A teammate has the ball: he comes round to where he goes now and runs.
func leave() -> void:
	active = false
	leaving = _n("watch_pass_leaves", 0.8)


## Is the ball still on its way? Not any more when somebody has it or has played it, or when a pass to a teammate is no
## longer his (an opponent has touched it): then everybody reacts at once.
func goes_on(player: Player, ctx: MatchContext) -> bool:
	var possession := ctx.possession
	if not active or possession.holder != null or possession.kick_count != _kick or possession.last_kicker != player:
		return false
	if _for_mate:
		return possession.pass_target != null and _time < _n("watch_pass_most_seconds", 4.0)
	# Played into the open: he watches it for a moment, unless he is the one to go after it.
	return player.team.brain.chaser != player and _time < _n("after_pass_settle_seconds", 0.25) + _n("after_pass_jog_seconds", 1.2)


## `intent`: what his job asks. It becomes what a man does who watches his pass.
func adjust(player: Player, intent: PlayerIntent, delta: float, ctx: MatchContext) -> void:
	_time += delta
	var run := Steering.flat(player.motion.velocity)
	var speed := run.length()
	var look := _look(player, ctx)
	_go(player, intent.move, look, run, delta)
	_turn(look, run, speed, delta)
	intent.sprint = false
	intent.walk = false
	intent.move = _heading * clampf(_pace / maxf(0.1, player.motion.top_speed(false)), 0.0, 1.0)
	intent.face = Vector3(sin(_yaw), 0.0, cos(_yaw))


## The ball has arrived. A man who runs off the other way comes round first, with small steps, and pushes off as his body
## points there: his legs do not run backward and then forward.
func come_round(intent: PlayerIntent, delta: float) -> void:
	leaving -= delta
	if intent.face.length() > 0.1 or intent.move.length() < 0.1:
		leaving = 0.0
		return
	var gap := wrapf(atan2(intent.move.x, intent.move.z) - _yaw, -PI, PI)
	if absf(gap) < deg_to_rad(4.0):
		leaving = 0.0
		return
	_swing(gap, deg_to_rad(_n("watch_pass_leave_turns", 420.0)), delta)
	intent.face = Vector3(sin(_yaw), 0.0, cos(_yaw))
	intent.move *= lerpf(1.0, _n("watch_pass_leave_pace", 0.3), smoothstep(deg_to_rad(35.0), deg_to_rad(100.0), absf(gap)))


## Toward the ball, and a little ahead of it while it is still near him (radians).
func _look(player: Player, ctx: MatchContext) -> float:
	var to := Steering.flat(ctx.ball.position - player.position)
	to += _way * maxf(0.0, _n("watch_pass_look_ahead", 4.0) - to.length())
	return atan2(to.x, to.z)


## Where he goes and how fast.
func _go(player: Player, wanted: Vector3, look: float, run: Vector3, delta: float) -> void:
	var speed := run.length()
	var goal := 0.0
	var to := _heading
	if wanted.length() > 0.05:
		to = Steering.flat(wanted).normalized()
		var off := absf(wrapf(atan2(to.x, to.z) - look, -PI, PI))
		var line := deg_to_rad(_n("watch_pass_back_degrees", 105.0))
		_backward = off > (line - 0.2 if _backward else line + 0.2)
		if not _backward:
			goal = lerpf(_n("watch_pass_jog", 2.6), _n("watch_pass_walk", 1.7), smoothstep(deg_to_rad(40.0), line, off))
		elif to.x * player.team.attack_sign < 0.0:
			goal = _n("watch_pass_back", 1.4)
		# He would run up the court with his back to the ball: he waits for it.
	if _time < _n("after_pass_settle_seconds", 0.25):
		# The steps that carry him out of the kick.
		goal = 0.0
		to = _heading
	elif _heading != Vector3.ZERO and speed > 0.7 and _heading.dot(to) < cos(deg_to_rad(_n("watch_pass_stop_degrees", 80.0))):
		# The other way: he stops first.
		goal = 0.0
		to = _heading
	# The ball went back behind him: he does not run on with his back to it.
	var behind := absf(wrapf(atan2(_heading.x, _heading.z) - look, -PI, PI))
	slowing = lerpf(_n("watch_pass_slows", 5.0), _n("watch_pass_slows_behind", 8.0), smoothstep(deg_to_rad(80.0), deg_to_rad(130.0), behind))
	_pace = move_toward(_pace, goal, (slowing if _pace > goal else _n("watch_pass_gathers", 3.0)) * delta)
	if _heading == Vector3.ZERO or speed < 0.7:
		_heading = to
	elif to != Vector3.ZERO:
		var most := deg_to_rad(_n("watch_pass_bends", 140.0)) * delta
		_heading = _heading.rotated(Vector3.UP, clampf(_heading.signed_angle_to(to, Vector3.UP), -most, most)).normalized()


## He turns to the ball as he slows down: running, his body cannot go one way and look the other.
func _turn(look: float, run: Vector3, speed: float, delta: float) -> void:
	var to := look
	if speed > 0.3:
		var goes := atan2(run.x, run.z)
		var off := wrapf(goes - look, -PI, PI)
		if _backward and speed < _n("watch_pass_back", 1.4) + 0.5:
			# Stepping back he opens his hips a little to the side he goes to.
			to = look - signf(off) * clampf(PI - absf(off) - deg_to_rad(_n("watch_pass_steps", 45.0)), 0.0, deg_to_rad(35.0))
		else:
			# Half turned to where he goes, so that he walks instead of stepping sideways.
			to = look + signf(off) * clampf(absf(off) - deg_to_rad(_n("watch_pass_steps", 45.0)), 0.0, deg_to_rad(_n("watch_pass_open", 50.0)))
			var free := _open_at(speed)
			var away := wrapf(to - goes, -PI, PI)
			if absf(away) > 2.4 and _side != 0.0:
				away = absf(away) * _side
			else:
				_side = signf(away)
			if absf(away) > free:
				to = goes + signf(away) * free
	var gap := wrapf(to - _yaw, -PI, PI)
	_swing(gap if _time > _n("watch_pass_turn_after", 0.12) else 0.0, deg_to_rad(_n("watch_pass_turns", 260.0)), delta)


## His body turns by `gap` (radians), beginning and ending softly.
func _swing(gap: float, fastest: float, delta: float) -> void:
	_spin = move_toward(_spin, clampf(gap * 7.0, -fastest, fastest), deg_to_rad(_n("watch_pass_turn_push", 1500.0)) * fastest / deg_to_rad(260.0) * delta)
	_yaw = wrapf(_yaw + _spin * delta, -PI, PI)


## How far from the way he goes his body can be turned at this speed (radians).
func _open_at(speed: float) -> float:
	var table: Array = Config.get_value("ai", "watch_pass_opens", [[1.2, 180.0], [2.6, 70.0], [4.0, 40.0], [6.5, 20.0]])
	var before: Array = table[0]
	for row: Array in table:
		if speed <= float(row[0]):
			var share := inverse_lerp(float(before[0]), float(row[0]), speed) if row != before else 1.0
			return deg_to_rad(lerpf(float(before[1]), float(row[1]), clampf(share, 0.0, 1.0)))
		before = row
	return deg_to_rad(float(before[1]))


static func _n(key: String, fallback: float) -> float:
	return Steering.num(key, fallback)
