class_name FirstTouch
extends RefCounted
## A player gets ready for a ball rolling to him: a little before it reaches his foot he starts the
## movement (the control, or the kick already asked), so the foot is there when the ball comes.
## Also says whether such a ball is still on its way to the foot, so it is stopped or kicked there and
## not a meter away. Numbers: data/config/player.json (first_touch_*).

## Kick count of the last ball he got ready for (one movement per kick).
var _ready_for: int = -1
## That movement was a kick, not a control.
var _kicking: bool = false


func reset() -> void:
	_ready_for = -1


## Every frame, before he takes the ball. `kick`: the movement of the kick that waits for the ball,
## "" when none (he controls it); `way`: where that kick goes.
func watch(player: Player, ctx: MatchContext, kick: String, way: Vector3) -> void:
	var possession := ctx.possession
	if possession.holder != null or possession.last_kicker == player:
		return
	# Once per kick; a kick asked late still replaces the control.
	if _ready_for == possession.kick_count and (_kicking or kick.is_empty()):
		return
	if player.stun_timer > 0.0 or player.ghost_timer > 0.0 or not possession.last_kick_kind in ["pass", "clear"] or KeeperHands.may_handle(player, ctx):
		return
	if ctx.ball.position.y > _n("control_max_ball_height", 0.6):
		return
	var left := seconds_to_foot(player, ctx)
	var lead := _n("first_touch_lead", 0.22) if kick.is_empty() else _n("first_touch_kick_lead", 0.16)
	if left < 0.0 or left > lead:
		return
	_ready_for = possession.kick_count
	_kicking = not kick.is_empty()
	if not kick.is_empty():
		player.animate_kick(kick, 0.0, maxf(0.02, left), way)
		return
	player.animate("receive", foot(player, ctx, left), 0.0, maxf(0.02, left), movement())


## He has just taken a pass he could not get ready for (it came down from the air).
func surprised(player: Player, ctx: MatchContext) -> void:
	if _ready_for != ctx.possession.kick_count:
		_ready_for = ctx.possession.kick_count
		if ctx.ball.position.y - ctx.ball.radius > _n("air_carry_from", 0.35):
			# Still in the air: the raised foot, which comes down with it.
			player.animate("receive_air", foot(player, ctx, 0.0), 0.0, 0.05)
		else:
			player.animate("receive", foot(player, ctx, 0.0), 0.0, 0.05, movement())


## Look only: the recorded movement (body.json model_clips) of a control on the ground, the same for
## every player, standing or running, wherever the ball comes from.
static func movement() -> String:
	return str(Config.get_value("player", "first_touch_clip", "receive_front"))


## Seconds until the ball is at his foot, or -1 when it is slow or passes too far from him.
static func seconds_to_foot(player: Player, ctx: MatchContext) -> float:
	var to := Steering.flat(ctx.ball.position - player.position)
	var speed := Steering.flat(ctx.ball.velocity - player.motion.velocity)
	var fast := speed.length()
	if fast < _n("first_touch_min_speed", 4.0) or to.dot(speed) >= 0.0:
		return -1.0
	var nearest := -to.dot(speed) / (fast * fast)
	var miss := (to + speed * nearest).length()
	if miss > _n("control_radius", 0.9):
		return -1.0
	var contact := _n("first_touch_distance", 0.62)
	return maxf(0.0, nearest - sqrt(maxf(0.0, contact * contact - miss * miss)) / fast)


## True while a fast ball has not reached his foot yet.
static func on_its_way(player: Player, ctx: MatchContext) -> bool:
	return ctx.ball.position.y <= _n("control_max_ball_height", 0.6) \
		and seconds_to_foot(player, ctx) > 1.0 / 120.0


## The foot on the ball's side when it comes; in front of him, the one in its stride, or his good one.
static func foot(player: Player, ctx: MatchContext, left: float) -> float:
	var at := Steering.flat(ctx.ball.position - player.position + (ctx.ball.velocity - player.motion.velocity) * left)
	var facing := player.motion.facing
	var side := at.dot(Vector3(-facing.z, 0.0, facing.x))
	if absf(side) > _n("first_touch_side", 0.15):
		return signf(side)
	return -1.0 if player.preferred_foot == "left" else 1.0


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
