class_name Volley
extends RefCounted
## The volley of the user's video (2026-12-27): a shot asked while the ball is in the air on its way to him (a cross)
## is hit first time, before it bounces near him, with the foot on the side it comes from, swung across the body
## toward the goal. The movement starts so that the foot meets the ball where the recording meets it; in the last
## part the ball's flight is bent a little (volley_fix m/s each second, volley_fix_seconds) so that the foot really meets it.
## When the ball will not come within reach at a height he can hit, nothing changes (the shot is taken as before).
## Numbers: data/config/player.json (volley_*), animation.json (volley_seconds), body.json (model_clips "volley").

const ACTION := "volley"
const STEP := 1.0 / 60.0

## Kick count of the ball the volley is for (-1: none), seconds until the foot meets it, the foot (+1 right).
var _for: int = -1
var _left: float = -1.0
var side: float = 1.0


func reset() -> void:
	_for = -1
	_left = -1.0


## The volley for this ball has started and its foot has not met the ball yet.
func active(ctx: MatchContext) -> bool:
	return _for == ctx.possession.kick_count and _left >= 0.0


## The foot meets the ball now: the shot leaves.
func due(ctx: MatchContext) -> bool:
	return active(ctx) and _left <= STEP * 0.5


## Every frame while a shot waits and the ball is loose: starts the volley at the right moment, then keeps the
## ball on its way to the foot. `way`: where the shot goes (flat).
func watch(player: Player, ctx: MatchContext, way: Vector3, delta: float) -> void:
	var possession := ctx.possession
	if possession.holder != null or possession.last_kicker == player or player.stun_timer > 0.0 or way == Vector3.ZERO \
			or KeeperHands.may_handle(player, ctx) or player.is_keeper:
		# Somebody has the ball, or he was hit: the volley is over.
		reset()
		return
	if _for == possession.kick_count:
		if _left >= 0.0:
			_left -= delta
			_steer_ball(player, ctx, way, delta)
		return
	if not plays(possession.last_kick_kind):
		return
	var meet := meeting(player, ctx, way)
	if meet.is_empty() or float(meet["t"]) > _n("volley_lead", 0.3):
		return
	_for = possession.kick_count
	_left = float(meet["t"])
	side = float(meet["side"])
	player.volley_side = side
	player.acts.animate_kick(ACTION, 0.0, maxf(STEP, _left), way)


## The balls that can be volleyed: a pass or a clearance in the air (a cross is a lofted pass).
static func plays(last_kick_kind: String) -> bool:
	return last_kick_kind in ["pass", "clear"]


## When and with which foot his foot can meet the ball: {"t": seconds, "side": +1 right / -1 left, "miss": meters
## from the place of the recording's foot}, or {} when it does not come within volley_reach at a height he can hit.
static func meeting(player: Player, ctx: MatchContext, way: Vector3) -> Dictionary:
	var ball := ctx.ball
	var gravity := float(Config.get_value("ball", "gravity", 9.81))
	var low := _n("volley_min_height", 0.18)
	var high := _n("volley_max_height", 0.75)
	var from := Steering.flat(-ball.velocity)
	if from.length() < 1.0 or ball.position.y < low and ball.velocity.y <= 0.0:
		return {}
	# The ball comes from his right (seen along the shot): his right foot, as in the video.
	var right := Vector3(-way.z, 0.0, way.x)
	var foot_side := 1.0 if from.dot(right) >= 0.0 else -1.0
	# A leg asked for the kick (PlayerIntent.kick_foot): the volley only with that leg. The leg of a curled shot
	# (ShotTypes.curl_foot) is for a ball on the ground: in the air, the side the ball comes from decides.
	var asked := player.handling.kick_foot if player.handling.curl_side == 0.0 else 0.0
	if asked != 0.0 and signf(asked) != foot_side:
		return {}
	var best := {}
	var t := 0.0
	while t <= _n("volley_look_ahead", 0.6):
		var y := ball.position.y + ball.velocity.y * t - 0.5 * gravity * t * t
		if y < ball.radius:
			break
		if y >= low and y <= high:
			var at := Vector3(ball.position.x + ball.velocity.x * t, 0.0, ball.position.z + ball.velocity.z * t)
			var miss := at.distance_to(contact_point(player.position + Steering.flat(player.motion.velocity) * t, way, foot_side))
			# Near the height of the recording's foot is better: the leg is brought less far from it.
			var off := miss + absf(y - _n("volley_contact_height", 0.33)) * _n("volley_height_weight", 0.5)
			if miss <= _n("volley_reach", 0.5) and (best.is_empty() or off < float(best["off"])):
				best = {"t": t, "side": foot_side, "miss": miss, "off": off}
		t += STEP
	return best


## Where the recorded foot meets the ball (flat), for a player at `place` shooting along `way`.
static func contact_point(place: Vector3, way: Vector3, foot_side: float) -> Vector3:
	var at: Array = Config.get_value("player", "volley_contact", [0.4, 0.58])
	var right := Vector3(-way.z, 0.0, way.x)
	return place + right * float(at[0]) * foot_side + way * float(at[1])


## On the way, his last steps lengthen or shorten a little (volley_move_fix m/s each second) and, in the last part,
## the ball's flat speed bends a little (volley_fix), so that it is at the foot's place when the foot comes.
func _steer_ball(player: Player, ctx: MatchContext, way: Vector3, delta: float) -> void:
	if _left <= STEP:
		return
	var ball := ctx.ball
	var meets := Vector3(ball.position.x + ball.velocity.x * _left, 0.0, ball.position.z + ball.velocity.z * _left)
	var him := Steering.flat(player.motion.velocity)
	var off := meets - contact_point(player.position + him * _left, way, side)
	var step := (off / _left).limit_length(_n("volley_move_fix", 10.0) * delta)
	player.motion.velocity.x += step.x
	player.motion.velocity.z += step.z
	if _left > _n("volley_fix_seconds", 0.25):
		return
	var goal := contact_point(player.position + Steering.flat(player.motion.velocity) * _left, way, side)
	var wanted := (goal - Steering.flat(ball.position)) / _left
	var now := Steering.flat(ball.velocity)
	var change := (wanted - now).limit_length(_n("volley_fix", 6.0) * delta)
	ball.velocity.x = now.x + change.x
	ball.velocity.z = now.z + change.z


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
