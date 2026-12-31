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
var _bounced: bool = false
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
## Bending his run: how fast the way he wants turns (radians per second), and that way at the last picture.
var _curve: float = 0.0
var _dir_was: Vector3 = Vector3.ZERO
## Seconds since the last flick of the stick.
var _steady: float = 0.0
## Turning on the spot (SpotTurn): how the ball comes round with him.
var _round: BallRound = BallRound.new()
## Turning at a jog or faster: where he plays it (TouchPlan), the seconds until he meets it there, and the way he went then.
var _plan: TouchPlan = TouchPlan.new()
var _meets_in: float = 0.0
var _meets_dir: Vector3 = Vector3.ZERO


func reset() -> void:
	_touch_timer = 0.0
	_windup = 0.0
	_long_touch = false
	sprint_touch = false
	_fresh = false
	_arriving = 0.0
	_dying = 0.0
	_heavy = 0.0
	_bounced = false
	_directed = false
	_cushion = 0.0
	_turning = false
	_stopping = false
	_slows = _cfg("dribble_ball_friction", 3.0)
	_curve = 0.0
	_dir_was = Vector3.ZERO
	_steady = 0.0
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
		if FirstTouch.on_its_way(player, ctx) or _comes_nearer(player, ball, to_ball, delta):
			_just_taken = false
			ball.controlled = false
			_out_of_his_legs(player, ball, to_ball, delta)
			return true
		_arriving = 0.0
	if _just_taken:
		_just_taken = false
		if not kick_waiting and dist <= _cfg("dribble_first_touch_reach", 1.2):
			_dies_at_his_foot(player, ball, to_ball, delta)
			return true
	if _heavy > 0.0:
		_heavy_touch(player, ctx, delta)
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
			_dies_at_his_foot(player, ball, to_ball, delta)
		else:
			_stop(player, ctx, to_ball, delta)
		return true
	_stopping = false
	_dying = 0.0
	ball.controlled = false
	var dir := move.normalized()
	_follow_curve(dir, delta)
	_slow_ball(ball, delta, _slows + _check_friction(player, ball, to_ball, dir, mode, kick_waiting or charging))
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
		_was_rolling = _was_rolling and (to_ball.dot(closing_in) < 0.0 or DribblePace.in_reach(to_ball, player.motion.facing, _low(player))) \
			or closing_in.length() > _cfg("first_touch_min_speed", 4.0) and to_ball.dot(closing_in) < 0.0
		if not kick_waiting and _was_rolling and dist <= _cfg("dribble_first_touch_reach", 1.2):
			_turn_touch(player, ctx, to_ball, move, mode)
			return true
	if _windup > 0.0:
		_comes_to_the_ball(delta)
		if mode != Mode.KNOCK_ON and not _turning and _bend(player, dir) > _cfg("dribble_touch_redirect_degrees", 35.0):
			# He turned while the foot was on its way: the same touch turns the ball with him.
			_turning = true
		if _windup <= 0.0 and not DribblePace.in_reach(to_ball / _cfg("dribble_touch_margin", 1.04), player.motion.facing, _low(player)) \
				and to_ball.dot(ball_vel - Steering.flat(player.motion.velocity)) < 0.0:
			# Still on his way to it: the foot plays it a moment later, when it gets there.
			_windup = 0.001
			player.touch_waits(delta)
		# The foot reaches the ball now (unless a kick takes over or the ball got away).
		if _windup <= 0.0 and _turning:
			_turning = false
			if not kick_waiting and DribblePace.in_reach(to_ball / _cfg("dribble_turn_reach_margin", 1.15), player.motion.facing, _low(player)):
				_turn_touch(player, ctx, to_ball, move, mode)
		elif _windup <= 0.0 and not kick_waiting and dist <= touch_reach * _cfg("dribble_windup_reach_margin", 1.3):
			_touch(player, ctx, to_ball, dir, player_along, mode, charging)
		return true
	var redirect := cos(deg_to_rad(_cfg("dribble_touch_redirect_degrees", 35.0)))
	var off_course := ball_vel.length() > 0.5 and ball_vel.normalized().dot(dir) < redirect
	var behind := to_ball.dot(dir) < 0.15
	# Bending his run, the ball slips out to one side: the foot of that side takes it back while it is still near.
	var beside := mode in [Mode.RUN, Mode.CALM] and absf(_curve) > deg_to_rad(_cfg("dribble_curve_from_degrees", 40.0)) and (to_ball - dir * to_ball.dot(dir)).length() > _cfg("dribble_curve_beside", 0.3)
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
		var wait := _soon_in_reach(player, to_ball, ball_vel)
		if wait > 0.0:
			# He sends it on at the speed he will have: what his foot does to the ball is the rest.
			var push := (dir * maxf(1.5, player.motion.goal_speed()) - ball_vel).normalized()
			player.animate_touch(_foot_to_push(player, to_ball, push), wait, true, push)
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
	player.animate_touch(foot_for(player, to_ball), lead)
	if lead <= 0.0:
		_touch(player, ctx, to_ball, dir, player_along, mode, charging)
	else:
		_windup = lead
	return true


## It still comes nearer, and no foot can be on it yet: it is behind him or wide of him, or his foot, taken by surprise, needs one
## or two steps of the game more. It is played when the foot is there, at the latest as it passes him.
func _comes_nearer(player: Player, ball: BallPhysics, to_ball: Vector3, delta: float) -> bool:
	var closing := Steering.flat(ball.velocity - player.motion.velocity)
	if -to_ball.dot(closing) <= closing.length_squared() * delta:
		return false
	if not DribblePace.in_reach(to_ball / _cfg("dribble_turn_reach_margin", 1.15), player.motion.facing, _low(player)):
		return true
	var foot := minf(player.foot_from_ball(1.0), player.foot_from_ball(-1.0))
	return foot != INF and foot > _cfg("first_touch_foot_near", 0.3) and (to_ball + closing * delta).length() >= _cfg("first_touch_nearest", 0.42)


## The foot gives way with the ball, which loses its speed against it and stays in front of him.
func _dies_at_his_foot(player: Player, ball: BallPhysics, to_ball: Vector3, delta: float) -> void:
	_hold_at_feet(player, ball, 1.0 - exp(-_cfg("first_touch_die_rate", 40.0) * delta))
	_out_of_his_legs(player, ball, to_ball, delta)


## A very hard ball goes 40 cm in a step of the game: his foot stops it `first_touch_nearest` from his middle, not in his legs.
func _out_of_his_legs(player: Player, ball: BallPhysics, to_ball: Vector3, delta: float) -> void:
	var dist := to_ball.length()
	if dist < 0.01:
		return
	var out := to_ball / dist
	var comes := -Steering.flat(ball.velocity - player.motion.velocity).dot(out)
	var stopped := comes - maxf(0.0, dist - _cfg("first_touch_nearest", 0.42)) / maxf(delta, 0.001)
	if stopped > 0.0:
		ball.velocity.x += out.x * stopped
		ball.velocity.z += out.z * stopped


## The ball does not die at a heavy foot: it rolls off it a little, and he has to go after it.
func _heavy_touch(player: Player, ctx: MatchContext, delta: float) -> void:
	var ball := ctx.ball
	ball.controlled = false
	if not _bounced:
		_bounced = true
		var next := player.intent.aim if Steering.flat(player.intent.aim).length() > 0.3 else player.intent.move
		var off := FirstControl.bounce(Steering.flat(ball.velocity), next)
		ball.velocity.x = off.x + player.motion.velocity.x * 0.5
		ball.velocity.z = off.z + player.motion.velocity.z * 0.5
		ctx.possession.touched(player)
	_slow_ball(ball, delta, _cfg("heavy_bounce_friction", 3.0))
	_heavy -= delta
	if _heavy <= 0.0:
		_fresh = false
		_dying = 0.0


## How fast he bends his run. A flick of the stick is a new way, not a bend: he has to bend for a moment before it counts.
func _follow_curve(dir: Vector3, delta: float) -> void:
	var turned := _dir_was.signed_angle_to(dir, Vector3.UP) if _dir_was != Vector3.ZERO else 0.0
	_dir_was = dir
	_steady = _steady + delta if absf(turned) < deg_to_rad(_cfg("dribble_curve_flick_speed", 260.0)) * delta else 0.0
	var share := smoothstep(0.1, _cfg("dribble_curve_steady", 0.3), _steady)
	_curve = lerpf(_curve, turned / maxf(delta, 0.001) * share, 1.0 - exp(-_cfg("dribble_curve_rate", 12.0) * delta)) if _steady > 0.0 else 0.0


## `dir` as it will be a moment later when he bends his run: the ball is pushed into the bend, not straight out of it.
## Sprinting he plays it far ahead and runs onto it.
func _into_curve(dir: Vector3, mode: Mode) -> Vector3:
	if mode == Mode.SPRINT or mode == Mode.KNOCK_ON:
		return dir
	var most := deg_to_rad(_cfg("dribble_curve_most_degrees", 25.0))
	return dir.rotated(Vector3.UP, clampf(_curve * _cfg("dribble_curve_seconds", 0.18), -most, most))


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


## True when `player` (an opponent of the dribbler) is closer to a ball knocked ahead of him, once
## the dribbler has had it for steal_wait seconds (AiTuning of the player's side).
static func can_steal(player: Player, ctx: MatchContext) -> bool:
	var holder := ctx.possession.holder
	# Caught in a dive, the ball is far from his feet: it is his all the same.
	if holder == null or holder.team == player.team or holder.ball_in_hands:
		return false
	if player.team.tuning != null and holder.handling.time_on_ball < player.team.tuning.steal_wait:
		return false
	# Leaning on him, he has to win the duel first: the carrier must stagger.
	if player.footing.just_leaned() and holder.footing.just_leaned() and holder.footing.stagger_left <= 0.0:
		return false
	var holder_dist := holder.flat_distance_to(ctx.ball.position)
	var exposed := holder.stat("dribble_exposed_distance", _cfg("dribble_exposed_distance", 0.8))
	return holder_dist > exposed and player.flat_distance_to(ctx.ball.position) < holder_dist


## A touch ahead: the ball runs off a gap ahead of him at its farthest (DribblePace.gap; in a sprint _sprint_gap; a held kick
## keeps it run_on_gap away), whatever he does meanwhile: gathering speed, running steadily or slowing down.
## The computer's player who prepares a shot keeps a small extra speed (dribble_touch_extra_min).
func _touch(player: Player, ctx: MatchContext, to_ball: Vector3, dir: Vector3, player_along: float,
		mode: Mode, charging: bool) -> void:
	var ball := ctx.ball
	dir = _into_curve(dir, mode)
	var ahead := to_ball.dot(dir)
	var closer := player.stat("dribble_touch_extra_mult", 1.0)
	var easing := RunOn.easing(player)
	var farthest := DribblePace.gap(mode, closer)
	_slows = DribblePace.of(mode, "slows")
	if mode == Mode.KNOCK_ON:
		farthest = DribblePace.of(mode, "gap")
	elif charging and player.selected:
		# A kick is held: he runs on with the ball near his foot, ready for the moment the finger lifts.
		farthest = _cfg("run_on_gap", 0.6) * closer
	elif easing > 0.0:
		# Out of his sprint he slows almost as much as the ball: a smaller push goes as far.
		farthest = _cfg("dribble_sprint_gap_short", 0.7) * closer
	elif mode == Mode.RUN:
		# A run at a walking pace (the computer's players, slowly on their way): the short touches of a walk.
		var pace := clampf(inverse_lerp(player.motion.walk_speed(true), player.motion.top_speed(false, true), maxf(player_along, player.motion.goal_speed())), 0.0, 1.0)
		farthest = lerpf(DribblePace.gap(Mode.WALK, closer), farthest, pace)
	elif mode == Mode.SPRINT:
		farthest = minf(_sprint_gap(player, dir, player_along) * closer, DribblePace.of(Mode.KNOCK_ON, "gap"))
	var goes := player.motion.goal_speed()
	var gathers := _cfg("touch_gathers", 8.0)
	if goes < player_along:
		gathers = easing if easing > 0.0 else _cfg("deceleration", 11.0) * _cfg("touch_brakes_share", 0.8)
	var speed := player_along + _cfg("dribble_touch_extra_min", 1.2) * closer if charging and not player.selected \
		else DribblePace.push(farthest, ahead, player_along, goes, gathers, _slows)
	# Push along the wanted direction, steering the ball back onto the line in front of him.
	var lateral := to_ball - dir * to_ball.dot(dir)
	var v := dir * speed - lateral * _cfg("dribble_touch_centering", 2.5)
	ball.velocity.x = v.x
	ball.velocity.z = v.z
	_touch_timer = _cfg("dribble_touch_interval", 0.2)
	_long_touch = mode == Mode.KNOCK_ON
	sprint_touch = mode == Mode.SPRINT or mode == Mode.KNOCK_ON
	ctx.possession.touched(player)


## The foot that is on its way: there on a whole step of the game, not one later by a rounding.
func _comes_to_the_ball(delta: float) -> void:
	_windup -= delta
	if _windup < 0.002:
		_windup = minf(_windup, 0.0)


## Seconds until a foot can be on the ball for a turn, as they both go now (dribble_turn_windup at least: the foot has to get
## there; -1: not within dribble_turn_foresees). The foot sets off at once, so that it comes in a stride, not in a jump.
func _soon_in_reach(player: Player, to_ball: Vector3, ball_vel: Vector3) -> float:
	var closing := ball_vel - Steering.flat(player.motion.velocity)
	var slowing := ball_vel.normalized() * (_slows + float(Config.get_value("ball", "rolling_friction", 1.6)) + float(Config.get_value("ball", "rolling_drag", 0.25)) * ball_vel.length())
	var wait := _cfg("dribble_turn_windup", 0.1)
	# Both feet far behind the ball in his stride: nobody throws a leg there at once.
	var foot := minf(player.foot_from_ball(1.0), player.foot_from_ball(-1.0))
	if foot != INF:
		wait = clampf(foot / _cfg("dribble_turn_foot_speed", 6.5), wait, _cfg("dribble_turn_windup_most", 0.18))
	while wait <= _cfg("dribble_turn_foresees", 0.25) + 0.001:
		if DribblePace.in_reach(to_ball + closing * wait - slowing * wait * wait * 0.5, player.motion.facing, _low(player)):
			return wait
		wait += 1.0 / 60.0
	return -1.0


## He lets go of the joystick: a foot meets the ball and it rolls dead where he will stand, in front of him. Out of reach it
## rolls on and he goes to it (DribbleAssist). At rest near his feet it stays where it is; from under him he rolls it out.
func _stop(player: Player, ctx: MatchContext, to_ball: Vector3, delta: float) -> void:
	var ball := ctx.ball
	var speed := Steering.flat(player.motion.velocity)
	var ball_vel := Steering.flat(ball.velocity)
	var dist := to_ball.length()
	if not _stopping and ball_vel.length() < _cfg("stop_still_speed", 0.45) and dist < _cfg("stop_near", 0.75) and dist > _cfg("stop_too_near", 0.32):
		# It lies there: nothing moves it any more.
		ball.controlled = true
		_long_touch = false
		sprint_touch = false
		ball.velocity.x *= exp(-_cfg("stop_still_rate", 14.0) * delta)
		ball.velocity.z *= exp(-_cfg("stop_still_rate", 14.0) * delta)
		return
	ball.controlled = false
	_touch_timer = maxf(0.0, _touch_timer - delta)
	_slow_ball(ball, delta, _slows + (_cfg("dribble_check_friction", 4.0) if sprint_touch else 0.0))
	if not _stopping:
		# He has just played it dead: it rolls out.
		if _touch_timer > 0.0:
			return
		var wait := _cfg("dribble_touch_windup", 0.1)
		if DribblePace.in_reach(to_ball + (ball_vel - speed) * wait, player.motion.facing, _low(player)):
			# Too slow to get where he will stand, his toes send it on; too fast, his sole or the inside of his foot holds it back.
			var change := _dies_in_front(player, to_ball) - ball_vel
			var push := change.normalized() if change.length() > 0.5 else Vector3.ZERO
			player.animate_touch(foot_for(player, to_ball), wait, true, push)
			_windup = wait
			_stopping = true
		return
	_comes_to_the_ball(delta)
	if _windup > 0.0:
		return
	_stopping = false
	if dist > _cfg("dribble_first_touch_reach", 1.2):
		return
	_slows = _cfg("dribble_stop_friction", 8.0)
	var goes := _dies_in_front(player, to_ball)
	ball.velocity.x = goes.x
	ball.velocity.z = goes.z
	_touch_timer = _cfg("stop_rolls_out", 0.5)
	_long_touch = false
	sprint_touch = false
	ctx.possession.touched(player)


## How fast a ball `to_ball` from him must roll to die where he will stand, in front of him.
func _dies_in_front(player: Player, to_ball: Vector3) -> Vector3:
	var speed := Steering.flat(player.motion.velocity)
	var there := speed * speed.length() * 0.5 / maxf(1.0, _cfg("deceleration", 11.0)) + player.motion.facing * _cfg("dribble_distance", 0.48)
	var travel := there - to_ball
	if travel.dot(speed) <= 0.0 and speed.length() >= 0.5:
		return Vector3.ZERO
	return travel.normalized() * minf(DribblePace.dies_at(travel.length(), _cfg("dribble_stop_friction", 8.0)), _cfg("stop_fastest", 5.0))


## Out of a sprint he goes down on his legs to play a ball farther away.
func _low(player: Player) -> bool:
	return sprint_touch and Steering.flat(player.motion.velocity).length() > _cfg("reach_low_speed", 3.6)


## How far ahead a sprint touch sends the ball: dribble_sprint_gap at full sprint straight ahead,
## down to dribble_sprint_gap_short at run speed or when he bends his run by dribble_sprint_bend_degrees.
static func _sprint_gap(player: Player, dir: Vector3, player_along: float) -> float:
	var run := player.motion.top_speed(false, true)
	var sprint := player.motion.top_speed(true, true)
	var pace := clampf((player_along - run) / maxf(0.1, sprint - run), 0.0, 1.0)
	var straight := 1.0 - clampf(_bend(player, dir) / _cfg("dribble_sprint_bend_degrees", 25.0), 0.0, 1.0)
	return lerpf(_cfg("dribble_sprint_gap_short", 0.7), DribblePace.of(Mode.SPRINT, "gap"), pace * straight)


## Degrees between the way he runs and `dir` (0 when he hardly moves).
static func _bend(player: Player, dir: Vector3) -> float:
	var speed := Steering.flat(player.motion.velocity)
	return rad_to_deg(speed.angle_to(dir)) if speed.length() > 0.1 else 0.0


## Extra slowing (m/s2) of a ball pushed far ahead in a sprint when he no longer runs after it: he
## slows down, turns away or wants to kick. The ball waits for his foot instead of running off.
func _check_friction(player: Player, ball: BallPhysics, to_ball: Vector3, dir: Vector3, mode: Mode, wants_kick: bool) -> float:
	if not sprint_touch or to_ball.length() <= _cfg("dribble_check_distance", 0.75):
		return 0.0
	var way := Steering.flat(ball.velocity)
	var turning := way.dot(dir) < way.length() * cos(deg_to_rad(_cfg("dribble_sprint_bend_degrees", 25.0)))
	# From the press on, before the finger lifts: the ball is already coming back when the leg swings.
	var pressed := player.intent.pass_held or player.intent.through_held or player.intent.shoot_held
	if turning and not wants_kick:
		# He brakes at once and slides on to it: it must not run away from his foot meanwhile.
		return _cfg("dribble_turn_check_friction", 20.0)
	return _cfg("dribble_check_friction", 9.0) if wants_kick or pressed or turning or not mode in [Mode.SPRINT, Mode.KNOCK_ON] else 0.0


## Turning with the ball: the touch sends it where he meets it again a moment later on his new way (TouchPlan), so it turns
## with him instead of being left at his side.
func _turn_touch(player: Player, ctx: MatchContext, to_ball: Vector3, move: Vector3, mode: Mode) -> void:
	var ball := ctx.ball
	var ahead := DribblePace.of(mode, "reach")
	var meets := DribblePace.of(mode, "meets")
	if _directed:
		ahead = _cfg("directed_touch_ahead", 0.6)
		meets = _cfg("directed_touch_meets", 0.5)
	_directed = false
	_slows = _cfg("dribble_ball_friction", 3.0)
	_plan.make(player, to_ball, _into_curve(move.normalized(), mode) * move.length(), mode, ahead, meets, _slows)
	ball.velocity.x = _plan.velocity.x
	ball.velocity.z = _plan.velocity.z
	_meets_in = _plan.seconds
	_meets_dir = move.normalized()
	_touch_timer = _cfg("dribble_touch_interval", 0.2)
	_long_touch = mode == Mode.KNOCK_ON
	sprint_touch = false
	ctx.possession.touched(player)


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


## The foot that pushes it that way with its inside: the right one to his left, the left one to his right.
static func _foot_to_push(player: Player, to_ball: Vector3, push: Vector3) -> float:
	var facing := player.motion.facing
	var aside := push.dot(Vector3(-facing.z, 0.0, facing.x))
	return foot_for(player, to_ball) if absf(aside) < 0.5 else -signf(aside)


## Foot for a touch: +1 right / -1 left, the one on the ball's side, else the preferred foot.
static func foot_for(player: Player, to_ball: Vector3) -> float:
	var facing := player.motion.facing
	var side := to_ball.dot(Vector3(-facing.z, 0.0, facing.x))
	if absf(side) > _cfg("dribble_foot_side_offset", 0.12):
		return signf(side)
	return -1.0 if player.preferred_foot == "left" else 1.0


## Ball stopped under the sole: it follows the feet closely.
## `grip`: how much of its speed changes now (1: all).
func _hold_at_feet(player: Player, ball: BallPhysics, grip: float = 1.0) -> void:
	ball.controlled = true
	_long_touch = false
	sprint_touch = false
	var target := player.position + player.motion.facing * (_cfg("air_carry_distance", 0.6) if _cushion > 0.0 and _release > 0.0 else _cfg("dribble_distance", 0.55))
	var to_target := Vector3(target.x - ball.position.x, 0.0, target.z - ball.position.z)
	var v := player.motion.velocity + to_target * _cfg("dribble_stiffness", 14.0)
	ball.velocity.x = lerpf(ball.velocity.x, v.x, grip)
	ball.velocity.z = lerpf(ball.velocity.z, v.z, grip)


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
