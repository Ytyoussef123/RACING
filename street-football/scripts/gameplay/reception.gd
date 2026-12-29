class_name Reception
extends RefCounted
## Where a player's body faces while he receives a pass and just after. He turns early, opens his body
## halfway between the ball and where he wants to go next, stays like that while the ball comes, then
## turns once, with the ball, toward where he takes it. Without this he faced the ball, his run, the ball
## again and his run again within a second. He still runs where he wants: only the facing changes.
## A directed first touch opens more, a defender hardly and he turns slowly (FirstControl).
## Numbers: data/config/player.json (reception_*).

var _facing_ball: bool = false
## Seconds since he took the ball (large: not a pass he has just received).
var _since: float = 99.0
var _expecting: bool = false
var _look: Vector3 = Vector3.ZERO


func reset() -> void:
	_facing_ball = false
	_expecting = false
	_since = 99.0
	_look = Vector3.ZERO


## A pass is on its way to him.
func expecting() -> bool:
	return _expecting


## Every step, once the intent is known (after DribbleAssist) and before he moves.
func guide(player: Player, ctx: MatchContext, delta: float) -> void:
	player.motion.turn_factor = 1.0
	# Going under a ball in the air he adjusts his steps quicker than he bends an ordinary run.
	var under := ctx.possession.holder == null and ctx.possession.pass_target == player and ctx.ball.position.y > _n("reception_air_height", 0.5)
	player.motion.bend_factor = _n("reception_air_bend", 1.45) if under else 1.0
	if player.is_keeper or player.stun_timer > 0.0 or player.roulette.active:
		reset()
		return
	if player.handling.chest.guide(player, ctx, delta):
		# On his chest: the movement turns him to the ball and back.
		_expecting = ctx.possession.holder == null
		_facing_ball = false
		_look = player.intent.face
		_since = 99.0
		return
	var possession := ctx.possession
	if possession.holder == player:
		if _expecting:
			_since = 0.0
		_expecting = false
		_facing_ball = false
		_since += delta
		_with_ball(player, ctx, delta)
		return
	_since = 99.0
	_expecting = possession.holder == null and (possession.pass_target == player and possession.last_kick_kind == "pass" or _shoots_it(player, ctx))
	if _expecting:
		_before(player, ctx, delta)
	else:
		_facing_ball = false
		_look = Vector3.ZERO


## A shot waits for a ball in the air that comes to him, whoever it was for (Volley): he does not show it his back.
func _shoots_it(player: Player, ctx: MatchContext) -> bool:
	if ctx.possession.last_kicker == player or not Volley.plays(ctx.possession.last_kick_kind) or player.handling.waiting_kick_way(player, ctx) == Vector3.ZERO:
		return false
	var to_him := Steering.flat(player.position - ctx.ball.position)
	return ctx.ball.position.y > _n("reception_air_height", 0.5) and Steering.flat(ctx.ball.velocity).dot(to_him) > 0.0 \
		and to_him.length() < _n("reception_air_distance", 8.0)


## The ball is on its way: near the place where he takes it, he shows it his open side.
func _before(player: Player, ctx: MatchContext, delta: float) -> void:
	var to_ball := Steering.flat(ctx.ball.position - player.position)
	var fast := Steering.flat(ctx.ball.velocity).length()
	var left := to_ball.length() / maxf(1.0, fast)
	var run := Steering.flat(player.motion.velocity)
	# Running onto it in his stride he only turns his head (HeadLook); early, he still runs to it.
	var in_stride := player.intent.face == Vector3.ZERO and player.intent.move.length() > 0.9 \
		and run.length() > _n("reception_run_speed", 3.6)
	if not _facing_ball and (in_stride or left > _n("reception_ready_seconds", 0.8)):
		_look = Vector3.ZERO
		# Running onto it he bends his run: his body does not swing round at once.
		player.motion.turn_factor = _n("reception_run_turn", 0.6)
		return
	_facing_ball = true
	if to_ball.length() < 0.3:
		_apply(player, _look, delta)
		return
	var ball_way := to_ball.normalized()
	var next := _next_way(player)
	var opens := FirstControl.opens(FirstControl.of(player))
	var open := ball_way.signed_angle_to(next, Vector3.UP) * opens[0]
	var most := deg_to_rad(opens[1])
	_apply(player, ball_way.rotated(Vector3.UP, clampf(open, -most, most)), delta)


## He has it: one turn, toward where he takes it (or where he is about to kick it).
func _with_ball(player: Player, ctx: MatchContext, delta: float) -> void:
	var kind := FirstControl.of(player)
	if _since > FirstControl.turn_seconds(kind):
		_look = Vector3.ZERO
		return
	var wanted := player.handling.waiting_kick_way(player, ctx)
	if wanted == Vector3.ZERO:
		wanted = player.intent.dribble_dir if player.intent.dribble_dir != Vector3.ZERO else player.intent.move
		if player.intent.trap:
			wanted = Vector3.ZERO
	wanted = Steering.flat(wanted)
	if wanted.length() < 0.2:
		_apply(player, player.motion.facing if _look == Vector3.ZERO else _look, delta)
		return
	_apply(player, wanted.normalized(), delta)
	player.motion.turn_factor = FirstControl.turn(kind)
	if player.handling.waiting_kick_way(player, ctx) == Vector3.ZERO:
		FirstControl.paces(kind, player, ctx.ball, _since)


func _apply(player: Player, way: Vector3, delta: float) -> void:
	if way == Vector3.ZERO:
		return
	if _look == Vector3.ZERO:
		_look = player.motion.facing
	# What he wants may change for a moment: his body follows it with a little delay.
	var angle := _look.signed_angle_to(way, Vector3.UP)
	_look = _look.rotated(Vector3.UP, angle * (1.0 - exp(-_n("reception_look_rate", 9.0) * delta))).normalized()
	player.intent.face = _look
	player.motion.turn_factor = _n("reception_turn_factor", 0.85)


## Where he goes after the pass: his stick, or the opponents' goal.
func _next_way(player: Player) -> Vector3:
	var stick := Steering.flat(player.intent.aim)
	return stick.normalized() if stick.length() > 0.3 else Vector3(player.team.attack_sign, 0.0, 0.0)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
