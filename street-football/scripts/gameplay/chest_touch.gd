class_name ChestTouch
extends RefCounted
## The user's control with the chest (his Mixamo "Receive", 2026-12-28): a ball in the air that comes from in front of
## him or from a side, a cross or a long lofted pass, is taken on the chest. He goes to meet it where it comes down to
## that height, turns to it, his chest goes back and down with it, it drops a little in front of him, between where it came
## from and where he goes next, and he turns there with it.
## The raised foot (AirTouch) and the ground controls stay for all the others: an opponent near the place, a short ball, one
## that falls straight down, one that comes from behind him, or a sprint.
## Whether the touch is clean is still decided by AirControl, with the same chance; with an opponent close to the ball he
## has it as early as before (BallHandling), and it flies on to his chest.
## Numbers: data/config/player.json (chest_*); the movement: body.json (model_clips "receive_chest").

const ACTION := "receive_chest"
const STEP := ChestBall.STEP

## COMES: he is getting ready and the ball flies to his chest; RIDES: it goes down with his chest; FALLS: it drops to the
## ground; TURNS: it is at his feet, his body still turns to where he goes.
enum Stage { NONE, COMES, RIDES, FALLS, TURNS }

var stage: Stage = Stage.NONE
## The ball comes from his right (+1) or his left (-1), for somebody who looks where he goes next.
var side: float = 1.0
## From him to where the ball comes from (flat).
var way: Vector3 = Vector3.RIGHT
## Where the ball meets his chest beside the place of the recording (flat, world): the picture brings his chest there.
var off: Vector3 = Vector3.ZERO
## How much of the turn of the recording he makes after it (-1..1, + away from the side the ball came from).
var turns: float = 0.0
## 1 standing or walking: the legs are the recording's; 0 on the run: his stride's.
var legs: float = 1.0

## The touch is a clean one (AirControl), decided once.
var clean: bool = true
## Kick count of the ball it is for.
var _for: int = -1
## Seconds until the ball meets his chest, then since it did.
var _left: float = 0.0
var _since: float = 0.0
## Where he looked when he began, and how much of the turn was over then.
var _faced: Vector3 = Vector3.RIGHT
var _begun: float = 0.0
## From him to where he must be when it comes.
var _need: Vector3 = Vector3.ZERO
## The turn after it (radians, from `way`), and the ball's way down.
var _after: float = 0.0
var _drop: Vector3 = Vector3.RIGHT


func reset() -> void:
	stage = Stage.NONE
	_for = -1
	off = Vector3.ZERO


## He is getting ready for this ball and it has not met his chest yet.
func comes(ctx: MatchContext) -> bool:
	return stage == Stage.COMES and _for == ctx.possession.kick_count


## It meets his chest now.
func due() -> bool:
	return _left <= STEP * 0.5


## The ball is his and still in the air: this movement moves it, not his feet.
func carries() -> bool:
	return stage == Stage.COMES or stage == Stage.RIDES or stage == Stage.FALLS


## A kick asked meanwhile waits until the ball will be as low as a foot plays it when his leg has swung.
func too_high(ball: BallPhysics) -> bool:
	if not carries():
		return false
	var lead := _n("chest_kick_lead", 0.2)
	var falls := ball.velocity.y * lead - 0.5 * float(Config.get_value("ball", "gravity", 9.81)) * lead * lead
	return stage != Stage.FALLS or ball.position.y + falls > _n("chest_kick_height", 0.2)


## Every step while the ball is loose and no kick waits for it. True when this ball will come on his chest: his foot does not
## go up for it (AirTouch).
func watch(player: Player, ctx: MatchContext, delta: float) -> bool:
	var possession := ctx.possession
	if stage == Stage.COMES:
		if possession.holder != null or not comes(ctx) or player.stun_timer > 0.0 or not _follow(player, ctx, delta):
			_give_up(player)
			return false
		return true
	if possession.holder != null or possession.last_kicker == player or player.stun_timer > 0.0 or player.ghost_timer > 0.0:
		return false
	var found := ChestBall.spot(player, ctx)
	if found.is_empty() or float(found["t"]) > _n("chest_claims", 0.6):
		return false
	var there := player.position + Steering.flat(player.motion.velocity) * float(found["t"])
	if (there - (found["at"] as Vector3)).length() > _n("chest_reach", 0.45):
		return false
	if float(found["t"]) <= _n("chest_lead", 0.37):
		_begin(player, ctx, found)
	return true


func _begin(player: Player, ctx: MatchContext, found: Dictionary) -> void:
	stage = Stage.COMES
	_for = ctx.possession.kick_count
	_left = float(found["t"])
	way = found["way"]
	legs = ChestBall.legs_at(_speed(player))
	off = Vector3.ZERO
	_since = 0.0
	_faced = player.motion.facing
	_begun = ChestBall.row("chest_turn", -_left, 1)
	var next := _next_way(player, ctx)
	var angle := way.signed_angle_to(next, Vector3.UP)
	if absf(angle) < deg_to_rad(15.0):
		# It comes from where he goes: the side he is turned away from it now.
		angle = way.signed_angle_to(_faced, Vector3.UP)
	side = 1.0 if angle >= 0.0 else -1.0
	turns = 0.0
	_need = (found["at"] as Vector3) - player.position
	player.animate(ACTION, side, 0.0, maxf(STEP, _left), "", way)


## The ball flies on: when and where it will be at the height of his chest. False when it will not any more.
func _follow(player: Player, ctx: MatchContext, delta: float) -> bool:
	var ball := ctx.ball
	_run_on(player, delta)
	var comes_at := ChestBall.flight(ball, ChestBall.height_for(player, 0.0, legs))
	if comes_at.is_empty():
		if _left > STEP * 1.5:
			return false
		_left = 0.0
		return true
	_left = float(comes_at["t"])
	var at: Vector3 = comes_at["at"]
	var meets := way * ChestBall.ahead(player, 0.0, legs)
	_need = at - meets - player.position
	if _left <= STEP * 0.5:
		return true
	# The last steps are a little longer or shorter, then the ball's way bends a little, as for a volley; what is left is for
	# his body to make up (ModelDriver).
	var him := Steering.flat(player.motion.velocity)
	var miss := at - (player.position + him * _left + meets)
	var step := (miss / _left).limit_length(_n("chest_move_fix", 6.0) * delta)
	player.motion.velocity += step
	if _left <= _n("chest_fix_seconds", 0.2):
		var bend := (-miss / _left).limit_length(_n("chest_fix", 3.0) * delta)
		ball.velocity += bend
	off = (miss - step * _left).limit_length(_n("chest_body_most", 0.12))
	return true


## It is on his chest: clean, it goes down with it.
func meets(player: Player, ctx: MatchContext) -> void:
	stage = Stage.RIDES
	_since = 0.0
	_after = _turn_after(player, ctx)
	turns = _after / deg_to_rad(_n("chest_turn_degrees", 92.0)) * side


## A heavy touch: it bounces off his chest, he goes on without it.
func loses(player: Player) -> void:
	stage = Stage.TURNS
	# It leaves from the middle of his body: it does not hit him again on its way out.
	player.ghost_timer = maxf(player.ghost_timer, _n("chest_loses_seconds", 0.25))
	_since = 0.0
	_after = 0.0


## How fast the ball goes off him then (m/s): it leaves from his chest and not from a foot in front of him, so faster than off
## a foot to be as far from him a moment later; on the run also ahead of his steps.
func bounce_speed(player: Player) -> float:
	return _n("chest_loses_speed", 4.7) + maxf(0.0, player.motion.velocity.dot(way)) * _n("chest_loses_run", 0.8)


## The ball is his: the movement brings it down. False when his feet have it (Dribbling).
func carry(player: Player, ctx: MatchContext, delta: float) -> bool:
	var ball := ctx.ball
	if stage == Stage.COMES:
		# His since it came in reach (an opponent was close): it still flies to his chest.
		ball.controlled = false
		if _follow(player, ctx, delta) and not due():
			return true
		meets(player, ctx)
	if stage == Stage.RIDES:
		if _since + delta <= _n("chest_ride_seconds", 0.085):
			_since += delta
			_push(ball, player.position + way * ChestBall.ahead(player, _since, legs) + off
				+ Vector3.UP * ChestBall.height_for(player, _since, legs), delta)
			return true
		_let_fall(player, ctx)
	if stage != Stage.FALLS:
		return false
	_since += delta
	if ball.velocity.y >= 0.0 or _since > 1.0:
		stage = Stage.TURNS
		# It has given most of its speed to his chest and hardly bounces.
		ball.velocity.y = minf(ball.velocity.y, _n("chest_bounce", 0.8))
		if player.intent.move.length() < 0.2:
			# He stays: it stays in front of him.
			ball.velocity.x *= _n("chest_stay", 0.3)
			ball.velocity.z *= _n("chest_stay", 0.3)
		return false
	_steer_fall(player, ball, delta)
	return true


## It leaves his chest, a little in front of him.
func _let_fall(player: Player, ctx: MatchContext) -> void:
	stage = Stage.FALLS
	ctx.ball.controlled = false
	var run := Steering.flat(player.motion.velocity)
	_drop = way.rotated(Vector3.UP, _after * _n("chest_drop_share", 0.5))
	if legs < 0.5 and run.length() > 1.0:
		# On the run it falls in front of his next steps.
		_drop = run.normalized()
	ctx.ball.velocity.y = -_n("chest_drop_speed", 1.9)


## Falling, it goes to the place in front of him where he will be when it is down.
func _steer_fall(player: Player, ball: BallPhysics, delta: float) -> void:
	var fall := maxf(0.0, ball.position.y - ball.radius)
	var gravity := float(Config.get_value("ball", "gravity", 9.81))
	var down := -ball.velocity.y
	var seconds := maxf(delta, (-down + sqrt(down * down + 2.0 * gravity * fall)) / gravity)
	var near := _n("chest_drop_stay", 0.58) if player.intent.move.length() < 0.2 else _n("chest_drop_ahead", 0.7)
	var far := lerpf(_n("chest_drop_run", 0.75), near, legs)
	var goal := player.position + Steering.flat(player.motion.velocity) * seconds + _drop * far
	var wanted := Steering.flat(goal - ball.position) / seconds
	var now := Steering.flat(ball.velocity)
	var change := wanted - now
	if _since > _n("chest_ride_seconds", 0.085) + STEP * 1.5:
		# On its way it only bends a little: nothing pulls a ball in the air.
		change = change.limit_length(_n("chest_drop_fix", 5.0) * delta)
	ball.velocity.x += change.x
	ball.velocity.z += change.z


## Moves the ball to `goal` in this step.
func _push(ball: BallPhysics, goal: Vector3, delta: float) -> void:
	var gravity := float(Config.get_value("ball", "gravity", 9.81))
	var drag := maxf(0.01, 1.0 - float(Config.get_value("ball", "air_drag", 0.12)) * delta)
	ball.controlled = true
	ball.velocity = (goal - ball.position) / (delta * drag) + Vector3.UP * gravity * delta


## His steps and where he faces, from the moment he gets ready until he has turned with the ball (Reception).
func guide(player: Player, ctx: MatchContext, delta: float) -> bool:
	if stage == Stage.NONE:
		return false
	if stage == Stage.COMES:
		if not comes(ctx):
			return false
		var share := (ChestBall.row("chest_turn", -_left + _n("chest_turn_early", 0.05), 1) - _begun) / maxf(0.05, 1.0 - _begun)
		var angle := _faced.signed_angle_to(way, Vector3.UP)
		player.intent.face = _faced.rotated(Vector3.UP, angle * clampf(share, 0.0, 1.0))
		player.motion.turn_factor = 1.0
		player.intent.sprint = false
		player.intent.move = (_need / maxf(_left, 0.08) / maxf(0.1, player.motion.top_speed(false))).limit_length(1.0)
		return true
	var possession := ctx.possession
	if possession.holder != player or _since > _n("chest_turn_seconds", 0.6):
		stage = Stage.NONE
		return false
	if stage == Stage.TURNS:
		_since += delta
	var wanted := _turn_after(player, ctx)
	_after = lerpf(_after, wanted, 1.0 - exp(-_n("chest_after_rate", 10.0) * delta))
	turns = _after / deg_to_rad(_n("chest_turn_degrees", 92.0)) * side
	var left := ChestBall.row("chest_turn", _since + _n("chest_turn_early", 0.05), 1)
	player.intent.face = way.rotated(Vector3.UP, _after * (1.0 - left))
	player.motion.turn_factor = 1.0
	var hold := _n("chest_hold_seconds", 0.25)
	if _since < hold and legs > 0.5:
		# His weight is on both legs, going down: he does not run yet.
		player.intent.move *= lerpf(_n("chest_hold_move", 0.2), 1.0, pow(_since / hold, 2.0))
		player.intent.sprint = false
	return true


## The turn from where the ball came from to where he goes with it (radians): his stick, or between the ball and the goal.
func _turn_after(player: Player, ctx: MatchContext) -> float:
	var intent := player.intent
	var next := Steering.flat(intent.dribble_dir if intent.dribble_dir != Vector3.ZERO else intent.move)
	var most := deg_to_rad(_n("chest_turn_degrees", 92.0))
	if ctx.possession.holder == player and next.length() > 0.2:
		return clampf(way.signed_angle_to(next, Vector3.UP), -most, most)
	var open := way.signed_angle_to(_next_way(player, ctx), Vector3.UP) * _n("reception_open_share", 0.4)
	var limit := deg_to_rad(_n("reception_open_degrees", 50.0))
	return clampf(open, -limit, limit)


## His legs go from the recording's to his stride's, or back, no faster than the picture shows it (ModelDriver).
func _run_on(player: Player, delta: float) -> void:
	legs = move_toward(legs, ChestBall.legs_at(_speed(player)), _n("chest_legs_rate", 6.0) * delta)


static func _speed(player: Player) -> float:
	return Steering.flat(player.motion.velocity).length()


## The ball will not come on his chest after all.
func _give_up(player: Player) -> void:
	stage = Stage.NONE
	off = Vector3.ZERO
	player.drop_action(ACTION)


## Where he goes after it: his stick (or the way his side attacks).
static func _next_way(player: Player, _ctx: MatchContext) -> Vector3:
	var stick := Steering.flat(player.intent.aim)
	return stick.normalized() if stick.length() > 0.3 else Vector3(player.team.attack_sign, 0.0, 0.0)


static func _n(key: String, fallback: float) -> float:
	return ChestBall.number(key, fallback)
