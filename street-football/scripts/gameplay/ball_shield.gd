class_name BallShield
extends RefCounted
## He stands with the ball and a man comes up to him: he turns side on, puts his body between that man and the ball, rolls it to his far foot under
## his sole, and waits there as long as the stick is free. The man goes round him: he turns with him. When he sets off into that man, he goes
## round him on the side where the ball is. Leaning on each other is HoldOff, his arm and his knees BallStance.
## DribbleAssist asks before he moves, DribbleStop when he stands. Numbers: data/config/player.json (shield_*).

## The man he keeps from the ball (null: nobody), and how near he is (0..1).
var man: Player = null
var near: float = 0.0
## Which way he stands, side on: +1 his right shoulder to the man, -1 his left.
var _shoulder: float = 0.0
## The ball on its way to the far foot: seconds since he began, how long it takes, and how far it goes (flat).
var _time: float = 0.0
var _takes: float = 0.0
var _way: Vector3 = Vector3.ZERO
var _wait: float = 0.0


func stop() -> void:
	man = null
	near = 0.0
	_shoulder = 0.0
	_takes = 0.0


## Before he moves: where he looks while he stands, and round the man when he goes into him.
func adjust(player: Player, ctx: MatchContext, stands: bool) -> void:
	var was := man
	_find(player)
	# Sliding, falling or getting up he protects nothing.
	if man == null or player.is_keeper or not BodyDuel._on_his_legs(player):
		if was != null:
			player.intent.face = Vector3.ZERO
		stop()
		return
	var from_him := Steering.flat(player.position - man.position).normalized()
	if not stands:
		if was != null and _shoulder != 0.0:
			player.intent.face = Vector3.ZERO
		_shoulder = 0.0
		_takes = 0.0
		_round_him(player, ctx, -from_him)
		return
	var facing := player.motion.facing
	var most := deg_to_rad(_n("shield_side_on", 65.0))
	if _shoulder == 0.0:
		# The way he has to turn least for.
		_shoulder = 1.0 if facing.angle_to(from_him.rotated(Vector3.UP, most)) <= facing.angle_to(from_him.rotated(Vector3.UP, -most)) else -1.0
	var look := from_him.rotated(Vector3.UP, most * _shoulder)
	# He stays as he is while the man only shifts a little.
	if facing.angle_to(look) > deg_to_rad(_n("shield_turns_from", 20.0)) or player.intent.face != Vector3.ZERO:
		player.intent.face = look


## While he stands, each step of the game. True: the ball is on its way under his sole.
func goes_on(player: Player, ctx: MatchContext, to_ball: Vector3, delta: float) -> bool:
	if man == null or _shoulder == 0.0:
		_takes = 0.0
		return false
	var ball := ctx.ball
	if _takes <= 0.0:
		var from_him := Steering.flat(player.position - man.position).normalized()
		var look := from_him.rotated(Vector3.UP, deg_to_rad(_n("shield_side_on", 65.0)) * _shoulder)
		# Still on that man's side it comes past in front of him first, not through his legs.
		var goal := from_him * _n("shield_far", 0.42) + look * _n("shield_ahead", 0.14) if to_ball.dot(from_him) > -0.1 else look * _n("shield_past", 0.4)
		var goes := goal - to_ball
		var short := goes.length()
		if short < _n("shield_moves_from", 0.2) or to_ball.length() > _n("shield_ball", 0.75) or Steering.flat(ball.velocity).length() > _n("shield_slow", 0.6) \
				or ball.position.y > ball.radius + 0.05:
			return false
		# No farther at once than his leg takes it.
		_way = goes.limit_length(_n("shield_step", 0.45))
		_time = 0.0
		_takes = _n("shield_seconds", 0.3) * maxf(1.0, _way.length() / 0.3)
		_wait = _n("shield_sole", 0.12) if not player.acts.sole_rests() else 0.02
		var right := Vector3(-player.motion.facing.z, 0.0, player.motion.facing.x)
		player.animate_sole(1.0 if (to_ball + _way).dot(right) >= 0.0 else -1.0, _wait, _takes, _way, true)
	_time += delta
	var s := clampf((_time - _wait) / _takes, 0.0, 1.0)
	ball.controlled = false
	var speed := _way / _takes * 6.0 * s * (1.0 - s)
	ball.velocity.x = speed.x
	ball.velocity.z = speed.z
	if s >= 1.0:
		_takes = 0.0
		ctx.possession.touched(player)
	return true


## The side he turns to when both are as short: the one where the man is not (+1 left, -1 right; `good`: nobody there).
func turns_to(player: Player, good: float) -> float:
	if man == null or near < 0.3:
		return good
	var right := Vector3(-player.motion.facing.z, 0.0, player.motion.facing.x)
	var aside := Steering.flat(man.position - player.position).dot(right)
	return good if absf(aside) < 0.12 else signf(aside)


func _find(player: Player) -> void:
	var far := _n("shield_from", 1.6) + (_n("shield_keeps", 0.4) if man != null else 0.0)
	man = null
	for other: Player in player.team.opponent.players if player.team != null and player.team.opponent != null else []:
		var gap := other.flat_distance_to(player.position)
		if gap < far and other.down_time <= 0.0 and other.slide_time <= 0.0:
			far = gap
			man = other
	near = 1.0 - smoothstep(_n("shield_close", 0.9), _n("shield_from", 1.6), far) if man != null else 0.0


## His way goes through the man he leans on: he goes round him, on the side where the ball is.
func _round_him(player: Player, ctx: MatchContext, to_him: Vector3) -> void:
	var move := Steering.flat(player.intent.move)
	if near < 1.0 or move.length() < 0.2 or Steering.flat(player.motion.velocity).length() > _n("shield_round_slow", 3.0):
		return
	var least := deg_to_rad(_n("shield_round", 50.0))
	var angle := to_him.signed_angle_to(move.normalized(), Vector3.UP)
	if absf(angle) >= least:
		return
	var ball_side := signf(to_him.signed_angle_to(Steering.flat(ctx.ball.position - player.position).normalized(), Vector3.UP))
	var side := signf(angle) if absf(angle) > 0.2 else ball_side if ball_side != 0.0 else 1.0
	player.intent.move = to_him.rotated(Vector3.UP, side * least) * move.length()


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
