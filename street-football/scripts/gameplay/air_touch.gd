class_name AirTouch
extends RefCounted
## Getting ready for a ball that comes down to him: the foot goes up before it arrives (action
## "receive_air"), meets it at the height of his knee and comes down with it (Dribbling). With room
## he waits for the ball to come down to that foot; with an opponent close he takes it as before.
## Whether the touch is clean is decided by AirControl. Numbers: data/config/player.json (air_touch_*).

const STEP := 1.0 / 60.0

## Kick count of the ball he raised his foot for.
var _ready_for: int = -1


func reset() -> void:
	_ready_for = -1


## He raised his foot for this ball.
func ready(ctx: MatchContext) -> bool:
	return _ready_for == ctx.possession.kick_count


## Every frame while the ball is loose and no kick waits for it.
func watch(player: Player, ctx: MatchContext) -> void:
	var possession := ctx.possession
	if ready(ctx) or possession.holder != null or possession.last_kicker == player or player.stun_timer > 0.0 \
			or player.ghost_timer > 0.0 or not possession.last_kick_kind in ["pass", "clear"] or KeeperHands.may_handle(player, ctx):
		return
	var left := seconds_to_foot(player, ctx)
	if left < 0.0:
		return
	_ready_for = possession.kick_count
	player.animate("receive_air", FirstTouch.foot(player, ctx, left), 0.0, maxf(0.03, left))


## The ball is in reach but not at his raised foot yet, and nobody is there to take it from him.
func waits(player: Player, ctx: MatchContext) -> bool:
	if not ready(ctx) or seconds_to_foot(player, ctx) < STEP:
		return false
	for team: Team in ctx.teams:
		if team == player.team:
			continue
		for opponent in team.players:
			if opponent.flat_distance_to(ctx.ball.position) < _n("air_touch_room", 1.6):
				return false
	return true


## Seconds until the falling ball is at the height and the distance of his foot, or -1 when that is
## later than air_touch_lead or it does not come to him.
static func seconds_to_foot(player: Player, ctx: MatchContext) -> float:
	var ball := ctx.ball
	var low := player.stat("control_max_ball_height", _n("control_max_ball_height", 0.6))
	if ball.position.y <= low or ball.velocity.y > -_n("air_control_min_drop_speed", 0.5):
		return -1.0
	var gravity := float(Config.get_value("ball", "gravity", 9.81))
	var to := Steering.flat(ball.position - player.position)
	var speed := Steering.flat(ball.velocity - player.motion.velocity)
	var t := 0.0
	while t <= _n("air_touch_lead", 0.34):
		var height := ball.position.y + ball.velocity.y * t - 0.5 * gravity * t * t
		var away := (to + speed * t).length()
		if height <= low:
			return t if away <= _n("control_radius", 0.9) and t > 0.0 else -1.0
		if height <= _n("air_touch_height", 1.0) and away <= _n("air_touch_distance", 0.7):
			return t
		t += STEP
	return -1.0


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
