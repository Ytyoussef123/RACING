class_name Dribbling
extends RefCounted
## Dribbling with touches, like a real player: he plays the ball with a foot, it runs ahead of him, he catches up with it and
## plays it again (DribblePace: how far, by speed). Nothing moves it between two touches but the ground: it never goes along
## with him. A ball ahead of its dribbler can be stolen by an opponent who gets to it first.
## Each touch is done by a foot (Player.animate_touch): the foot starts its swing dribble_touch_windup before the ball is in
## reach and the touch lands when it gets there. Turning, stopping or taking a ball beside him it is the same: when it is out of
## his leg's reach he goes to it first (DribbleAssist).
## Five modes, from the dribbler's intent (Mode): walk (soft joystick), calm (the person's joystick fully pushed: the ball near
## his foot), run (the computer's players; the person's while a kick is held), sprint (SPRINT: longer touches straight ahead,
## short ones while he speeds up, turns or slows down), knock-on (joystick pulled hard twice: the ball is pushed far ahead and he
## runs after it, again and again).
## Numbers: data/config/player.json (touch_modes, dribble_*, reach_*).

enum Mode { WALK, RUN, SPRINT, KNOCK_ON, CALM }

var _touch_timer: float = 0.0
## Seconds until a started touch lands (the foot is on its way to the ball); 0 = none.
var _windup: float = 0.0
## The last touch was a knock-on push: the ball stays his (sprint leash) until his next touch, even
## if the knock-on mode ends while he chases it.
var _long_touch: bool = false
## The last touch was a sprint touch: the ball is checked if he slows down, turns or kicks (_check_friction).
var sprint_touch: bool = false
## The ball was just won (pass received, loose ball, steal): the first touch takes it with him.
var _fresh: bool = false
## Seconds a fast ball he has just taken may still roll to his foot; then seconds it takes to die there.
var _arriving: float = 0.0
var _dying: float = 0.0
var _was_rolling: bool = false
## He takes it in this step of the game: his legs still go to meet it, what the stick asks counts from the next step on.
var _just_taken: bool = false
## A heavy first touch (FirstControl): seconds the ball rolls off his foot before he plays it again.
var _heavy: float = 0.0
## A directed one: the first touch takes it further into his way.
var _directed: bool = false
## Seconds left to bring a ball taken in the air down to the ground.
var _cushion: float = 0.0
## Height at which the foot lets it drop (0: down to the ground).
var _release: float = 0.0
## He has the ball at his feet (look only, set by BallHandling).
var active: bool = false
## The touch on its way turns the ball instead of pushing it ahead.
var _turning: bool = false
## The touch on its way stops it: the joystick is let go.
var _stopping: bool = false
## What his last touch takes off the ball's roll besides the ground (m/s2).
var _slows: float = 3.0
## Turning on the spot (SpotTurn): how the ball comes round with him.
var _round: BallRound = BallRound.new()
## Turning at a jog or faster: where he plays it (TouchPlan), the seconds until he meets it there, and the way he went then.
var _plan: TouchPlan = TouchPlan.new()
var _meets_in: float = 0.0
var _meets_dir: Vector3 = Vector3.ZERO

## Its parts: the ball that comes fast, the one touch, bending his run, stopping, which foot.
var _arrives: DribbleArrival = DribbleArrival.new()
var _plays: DribbleTouch = DribbleTouch.new()
var _bends: DribbleCurve = DribbleCurve.new()
var _stops: DribbleStop = DribbleStop.new()
var _feet: DribbleFeet = DribbleFeet.new()
var _aim: TouchAim = TouchAim.new()
var _pokes: ToePoke = ToePoke.new()
var shield: BallShield = BallShield.new()


func reset() -> void:
	_touch_timer = 0.0
	_windup = 0.0
	_long_touch = false
	sprint_touch = false
	_fresh = false
	_arriving = 0.0
	_dying = 0.0
	_heavy = 0.0
	_arrives._bounced = false
	_directed = false
	_cushion = 0.0
	_turning = false
	_stopping = false
	_pokes.stop()
	_slows = _cfg("dribble_ball_friction", 3.0)
	_bends._curve = 0.0
	_bends._dir_was = Vector3.ZERO
	_bends._steady = 0.0
	_meets_in = 0.0
	_round.stop()
	active = false


## He has just taken the ball: his first touch, if he is on the move, sends it ahead of him even
## when he took it beside or a little behind him (he would otherwise run past it).
## `rolling`: a fast ball (FirstTouch.fast): it is played when it gets to his foot, or now when it is already there.
## `height`: how high it is above the ground (it is brought down softly). `kind`: how he takes a pass (FirstControl).
func on_take(rolling: bool = false, height: float = 0.0, kind: FirstControl.Kind = FirstControl.Kind.USUAL) -> void:
	reset()
	_release = 0.0
	if height > _cfg("air_carry_from", 0.35):
		_cushion = _cfg("air_carry_seconds", 0.3)
		_release = _cfg("air_carry_release", 0.3)
	elif height > 0.12:
		_cushion = minf(2.0 * height / _cfg("air_cushion_speed", 2.4), _cfg("air_cushion_max", 0.32))
	_fresh = true
	_was_rolling = rolling
	_just_taken = rolling
	_directed = rolling and kind == FirstControl.Kind.DIRECTED
	if rolling:
		_heavy = _cfg("heavy_bounce_seconds", 0.3) if kind == FirstControl.Kind.HEAVY else 0.0
		_arriving = _cfg("first_touch_max_wait", 0.15)
		_dying = _cfg("first_touch_die_seconds", 0.2)


## Runs every frame for the player who has the ball. Returns false when the ball got too far.
func update(player: Player, ctx: MatchContext, delta: float, kick_waiting: bool, charging: bool) -> bool:
	var ball := ctx.ball
	var to_ball := Steering.flat(ball.position - player.position)
	var dist := to_ball.length()
	var mode := mode_of(player, charging)
	var fast := mode == Mode.SPRINT or mode == Mode.KNOCK_ON or _long_touch
	if _cushion > 0.0:
		# Slower and slower on its way down: it does not bounce.
		ball.velocity.y = -2.0 * maxf(0.0, ball.position.y - maxf(ball.radius, _release)) / maxf(_cushion, delta * 2.0)
		_cushion -= delta
	if dist > (_cfg("dribble_leash_sprint", 3.6) if fast else _cfg("dribble_leash", 2.4)):
		return false
	if _arriving > 0.0:
		_arriving -= delta
		if FirstTouch.on_its_way(player, ctx) or _arrives._comes_nearer(self, player, ball, to_ball, delta):
			_just_taken = false
			ball.controlled = false
			_arrives._out_of_his_legs(player, ball, to_ball, delta)
			return true
		_arriving = 0.0
	if _just_taken:
		_just_taken = false
		if not kick_waiting and dist <= _cfg("dribble_first_touch_reach", 1.2):
			_arrives._dies_at_his_foot(self, player, ball, to_ball, delta)
			return true
	if _heavy > 0.0:
		_arrives._heavy_touch(self, player, ctx, delta)
		return true
	var touch_reach := DribblePace.of(mode, "reach")
	# Where he wants to take the ball (DribbleAssist may be walking him to it first).
	var wanted := player.intent.dribble_dir if player.intent.dribble_dir != Vector3.ZERO else player.intent.move
	var move := Steering.flat(wanted)
	if player.intent.trap or move.length() < 0.2:
		if not _stopping:
			_windup = 0.0
		_turning = false
		_meets_in = 0.0
		_round.stop()
		if _dying > 0.0 and dist <= _cfg("dribble_first_touch_reach", 1.2):
			# The foot goes back with the ball, which dies against it.
			_dying -= delta
			_arrives._dies_at_his_foot(self, player, ball, to_ball, delta)
		else:
			_stops._stop(self, player, ctx, to_ball, delta)
		return true
	_stopping = false
	_stops.goes_again(self, player)
	_dying = 0.0
	ball.controlled = false
	var dir := move.normalized()
	_bends._follow_curve(dir, delta)
	_slow_ball(ball, delta, _slows + _plays._check_friction(self, player, ball, to_ball, dir, mode, kick_waiting or charging))
	_touch_timer = maxf(0.0, _touch_timer - delta)
	_meets_in = maxf(0.0, _meets_in - delta)
	if _meets_dir.dot(dir) < cos(deg_to_rad(_cfg("plan_other_way_degrees", 25.0))) or kick_waiting:
		_meets_in = 0.0
	if _round.active():
		if _round.goes_on(player, ball, dir, kick_waiting):
			if _round.step(player, ball, delta, dir, player.stat("dribble_touch_extra_mult", 1.0)):
				_long_touch = false
				sprint_touch = false
				ctx.possession.touched(player)
			_windup = 0.0
			_touch_timer = 0.0
			return true
		_round.stop()
	var ball_vel := Steering.flat(ball.velocity)
	var player_along := maxf(0.0, Steering.flat(player.motion.velocity).dot(dir))
	if _fresh:
		_fresh = false
		# Running off from him it is played now, too, when a foot is there: at the next touch it would be gone.
		var closing_in := ball_vel - Steering.flat(player.motion.velocity)
		_was_rolling = _was_rolling and (to_ball.dot(closing_in) < 0.0 or DribblePace.in_reach(to_ball, player.motion.facing, _feet._low(self, player))) \
			or closing_in.length() > _cfg("first_touch_min_speed", 4.0) and to_ball.dot(closing_in) < 0.0
		if not kick_waiting and _was_rolling and dist <= _cfg("dribble_first_touch_reach", 1.2):
			_plays._turn_touch(self, player, ctx, to_ball, move, mode)
			return true
	if _pokes.left > 0.0:
		if kick_waiting:
			_pokes.stop()
		elif _pokes.goes_on(delta, ball):
			_plays._poked(self, player, ctx)
		return true
	if _windup > 0.0:
		_comes_to_the_ball(delta)
		if mode != Mode.KNOCK_ON and not _turning and DribbleFeet._bend(player, dir) > _cfg("dribble_touch_redirect_degrees", 35.0):
			# He turned while the foot was on its way: the same touch turns the ball with him.
			_turning = true
		_aim.goes_on(self, player, ball, move, mode, _windup, _turning)
		if _windup <= 0.0 and not DribblePace.in_reach(to_ball / _cfg("dribble_touch_margin", 1.04), player.motion.facing, _feet._low(self, player)) \
				and to_ball.dot(ball_vel - Steering.flat(player.motion.velocity)) < 0.0:
			# Still on his way to it: the foot plays it a moment later, when it gets there.
			_windup = 0.001
			player.touch_waits(delta)
		# The foot reaches the ball now (unless a kick takes over or the ball got away).
		if _windup <= 0.0 and _turning:
			_turning = false
			if not kick_waiting and DribblePace.in_reach(to_ball / _cfg("dribble_turn_reach_margin", 1.15), player.motion.facing, _feet._low(self, player)):
				_plays._turn_touch(self, player, ctx, to_ball, move, mode)
		elif _windup <= 0.0 and not kick_waiting and dist <= touch_reach * _cfg("dribble_windup_reach_margin", 1.3):
			_plays._touch(self, player, ctx, to_ball, dir, player_along, mode, charging)
		return true
	var redirect := cos(deg_to_rad(_cfg("dribble_touch_redirect_degrees", 35.0)))
	var off_course := ball_vel.length() > 0.5 and ball_vel.normalized().dot(dir) < redirect
	var behind := to_ball.dot(dir) < 0.15
	# Bending his run, the ball slips out to one side: the foot of that side takes it back while it is still near.
	var beside := mode in [Mode.RUN, Mode.CALM] and absf(_bends._curve) > deg_to_rad(_cfg("dribble_curve_from_degrees", 40.0)) and (to_ball - dir * to_ball.dot(dir)).length() > _cfg("dribble_curve_beside", 0.3)
	if not kick_waiting and _touch_timer <= 0.0 and _pokes.starts(player, ctx, to_ball, dir, next_touch(player, ball), _slows + 1.6):
		return true
	if _meets_in > _cfg("dribble_turn_windup", 0.1):
		# Played where he will be in a moment: he goes there.
		return true
	# A change of direction does not wait as long as the next push.
	if kick_waiting or _touch_timer > (_cfg("dribble_touch_interval", 0.2) * 0.5 if off_course or beside else 0.0):
		return true
	if off_course or behind or beside:
		# Turning with the ball: with the foot on its side, toward where he goes, as soon as that foot can be there.
		if not kick_waiting and _round.starts(player, to_ball, ball_vel, dir):
			return true
		var wait := _feet._soon_in_reach(self, player, to_ball, ball_vel)
		if wait > 0.0:
			var push := _aim.begins(self, player, ctx, move, mode, wait, true)
			player.animate_touch(DribbleFeet._foot_to_push(player, to_ball, push), wait, true, push)
			_windup = wait
			_turning = true
		return true
	# It rolls away to one side (after a turn): a small touch brings it back in front of him at once,
	# rather than a detour to fetch it later.
	var drift := to_ball + ball_vel * _cfg("dribble_drift_seconds", 0.45)
	drift -= dir * drift.dot(dir)
	var astray := drift.length() > _cfg("dribble_drift_max", 0.4) and dist <= touch_reach * _cfg("dribble_windup_reach_margin", 1.3)
	if ball_vel.dot(dir) > player_along + 0.3 and not astray:
		return true
	# Running onto the ball: the swing starts when the ball will be in reach at the end of it.
	var lead := _cfg("dribble_touch_windup", 0.1)
	var closing := maxf(0.0, player_along - ball_vel.dot(dir))
	if dist - closing * lead > touch_reach and not astray:
		return true
	player.animate_touch(DribbleFeet.foot_for(player, to_ball), lead, false, _aim.begins(self, player, ctx, move, mode, lead, false))
	if lead <= 0.0:
		_plays._touch(self, player, ctx, to_ball, dir, player_along, mode, charging)
	else:
		_windup = lead
	return true


## The dribbling mode from the dribbler's intent. Charging a shot never knocks the ball far.
static func mode_of(player: Player, charging: bool = false) -> Mode:
	var intent := player.intent
	if intent.knock_on and not charging:
		return Mode.KNOCK_ON
	if intent.sprint or intent.knock_on:
		return Mode.SPRINT
	if intent.walk:
		return Mode.WALK
	return Mode.CALM if intent.calm else Mode.RUN


## The foot that is on its way: there on a whole step of the game, not one later by a rounding.
func _comes_to_the_ball(delta: float) -> void:
	_windup -= delta
	if _windup < 0.002:
		_windup = minf(_windup, 0.0)


## The ball rolls to where he will be in a moment, and he still goes there: he keeps to his way (DribbleAssist).
func meeting() -> bool:
	return _meets_in > 0.0


## Seconds until a foot plays it again (-1: not soon): his stride brings the foot there in time (ModelDriver).
func next_touch(player: Player, ball: BallPhysics) -> float:
	if _windup > 0.0:
		return _windup
	if _meets_in > 0.0:
		return _meets_in
	if not active or _stopping or _round.active():
		return -1.0
	var ball_vel := Steering.flat(ball.velocity)
	var gap := Steering.flat(ball.position - player.position).length() - DribblePace.of(mode_of(player, false), "reach")
	return DribblePace.catches(gap, ball_vel.length(), Steering.flat(player.motion.velocity).length(), _slows)


## Extra slowing of a dribbled ball on the ground (soft touches keep it close).
static func _slow_ball(ball: BallPhysics, delta: float, deceleration: float) -> void:
	if ball.position.y > ball.radius + 0.02:
		return
	var speed := Vector2(ball.velocity.x, ball.velocity.z).length()
	if speed < 0.0001:
		return
	var ratio := maxf(0.0, speed - deceleration * delta) / speed
	ball.velocity.x *= ratio
	ball.velocity.z *= ratio


static func _cfg(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
