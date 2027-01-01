class_name TrickMove
extends RefCounted
## A trick with the ball that is done foot by foot on the ground (drag-back): while it lasts he and the ball follow the paths of
## data/config/tricks.json, and his body plays the movement built from the same numbers (tools/players/trick_moves.py): the foot
## that is on the ball is where the ball is. He keeps the ball all along, it can still be tackled. From free on the stick or a
## kick ends it. Pure simulation: no nodes, no random numbers.

## The trick he is doing, "" for none.
var kind: String = ""
## Seconds since it began; below 0 he brakes first, he came too fast for it.
var time: float = 0.0
## The ball has left his foot and his run still follows the path of the trick (a dodge).
var runs_on: bool = false

var _setup: Dictionary = {}
var _times: Array = []
## Where he sends the ball, for a trick that ends in a pass (SkillMoves).
var _way: Vector3 = Vector3.ZERO
## The way he came, and the side of the trick (flat).
var _ahead: Vector3 = Vector3.RIGHT
var _side: Vector3 = Vector3.BACK
var _sign: float = 1.0
var _speed: float = 0.0
## The ball from him when it began, beside where the path has it: made up on the way to the first contact.
var _off: Vector3 = Vector3.ZERO
var _meets: float = 0.2
var _fooled: bool = false
## His body has begun the movement.
var _shown: bool = false


static func setup_of(which: String) -> Dictionary:
	return Config.get_value("tricks", which, {})


static func is_one(which: String) -> bool:
	return Config.get_section("tricks").has(which)


## The side it is done to (+1 right): a drag-back with the sole of his good foot, unless the ball lies on the other side of him.
static func side_for(player: Player, ctx: MatchContext, which: String, flicked: float) -> float:
	if not bool(setup_of(which).get("good_foot", false)):
		return flicked
	return DribbleFeet.foot_for(player, Steering.flat(ctx.ball.position - player.position))


## Seconds he brakes before it, as fast as he goes now.
func _brakes_for(player: Player) -> float:
	var speed := Steering.flat(player.motion.velocity).length()
	return maxf(0.0, speed - float(_setup.get("most_speed", 4.2))) / maxf(1.0, float(_setup.get("brakes", 15.0)))


## `side`: +1 to his right, -1 to his left. `way`: where the ball goes, when he plays it to somebody.
func start(player: Player, ctx: MatchContext, which: String, side: float, way: Vector3) -> void:
	kind = which
	runs_on = false
	_way = way
	_setup = setup_of(which)
	_times = _setup["times"]
	time = -_brakes_for(player)
	_shown = false
	_sign = side
	_ahead = player.motion.facing
	_side = Vector3(-_ahead.z, 0.0, _ahead.x) * side
	_speed = clampf(player.motion.velocity.dot(_ahead), 0.0, 20.0)
	_fooled = false
	_meets = float(_setup.get("meets", 0.2))
	_take_off(player, ctx.ball)


func _take_off(player: Player, ball: BallPhysics) -> void:
	var to := ball.position - player.position
	_off = Vector3(to.dot(_side), to.dot(_ahead), ball.position.y - ball.radius) - _ball(0.0)


func active() -> bool:
	return not kind.is_empty()


func cancel() -> void:
	kind = ""
	runs_on = false


## The stick or a kick may end it now.
func may_end() -> bool:
	return runs_on or active() and time >= float(_setup.get("free", 99.0))


## The stick asks for another way than the trick's, or a kick waits.
func asked_out(intent: PlayerIntent, kick: bool) -> bool:
	var wanted := Steering.flat(intent.move)
	if runs_on:
		# On his new way already, or the stick asks for quite another one.
		return wanted.length() > 0.2 and wanted.angle_to(_way) > deg_to_rad(float(_setup.get("other_way_degrees", 50.0)))
	return kick or wanted.length() > 0.2


## Moves him in this step (in place of his own running).
func step(player: Player, delta: float) -> void:
	if time < 0.0:
		_speed = move_toward(_speed, float(_setup.get("most_speed", 4.2)), float(_setup.get("brakes", 15.0)) * delta)
		player.motion.velocity = _ahead * _speed
		player.motion.turn_rate = 0.0
		time = minf(0.0, time + delta)
		return
	if not _shown:
		_shown = true
		player.animate(kind, _sign, 0.0, 0.0, kind + "_fast" if _speed >= float(_setup.get("fast_from", 99.0)) else "", _way if _setup.has("kick") else _side)
	# From standing he sets off with it.
	_speed = move_toward(_speed, maxf(_speed, float(_setup.get("least_speed", 0.0))), float(_setup.get("sets_off", 12.0)) * delta)
	# The speed in the middle of the step: the path is the one the movement was built on.
	var at := time + delta * 0.5
	var own := _pair("own", at)
	var aside := own.x + (_speed * _one("aside", at) if _setup.has("aside") else 0.0)
	player.motion.velocity = _side * aside + _ahead * (own.y + _speed * _one("pace", at))
	time += delta
	var turned := deg_to_rad(_one("turn", time))
	var facing := (_ahead * cos(turned) + _side * sin(turned)).normalized()
	player.motion.turn_rate = player.motion.facing.signed_angle_to(facing, Vector3.UP) / maxf(delta, 0.0001)
	player.motion.facing = facing
	if runs_on and time >= float(_setup["runs_on"]):
		runs_on = false


## Takes the ball along (in place of the dribbling), after step() of the same picture.
func carry(player: Player, ctx: MatchContext, delta: float) -> void:
	ctx.possession.touched(player)
	if not _fooled and time >= float(_setup.get("fool", 0.3)):
		_fooled = true
		SkillMoves.fool_defenders(player, ctx)
	var ball := ctx.ball
	if time < 0.0:
		_take_off(player, ball)
		return
	if time > float(_setup.get("lets_go", 99.0)):
		# It rolls on by itself, at the speed it has.
		ball.controlled = false
	else:
		ball.controlled = true
		var there := _ball(time) + _off * (1.0 - smoothstep(0.0, _meets, time))
		var goal := player.position + _side * there.x + _ahead * there.y
		goal.y = ball.radius + maxf(0.0, there.z)
		var way := (goal - ball.position) / maxf(delta, 0.0001)
		# Lifted by his foot: what it will fall in this step is added.
		ball.velocity = Vector3(way.x, way.y + ball.falls(delta) if there.z > 0.002 else 0.0, way.z)
	if _setup.has("kick") and time >= float(_setup["kick"]) - 0.0001:
		var which := kind
		kind = ""
		runs_on = _setup.has("runs_on")
		SkillMoves.send(which, player, ctx, _way)
		return
	if time >= float(_times[-1]) - 0.0001:
		kind = ""


## [to the side, ahead, how high above the ground].
func _ball(at: float) -> Vector3:
	var values: Array = _setup["ball"]
	var i := _before(at)
	var flat := _pair("ball", at)
	return Vector3(flat.x, flat.y, lerpf(_height(values[i]), _height(values[i + 1]), _share(i, at)))


static func _height(point: Array) -> float:
	return float(point[2]) if point.size() > 2 else 0.0


func _one(key: String, at: float) -> float:
	var values: Array = _setup[key]
	var i := _before(at)
	return lerpf(float(values[i]), float(values[i + 1]), _share(i, at))


## [to the side, ahead]. The ball's path is a curve, his own speed goes from one value to the next.
func _pair(key: String, at: float) -> Vector2:
	var values: Array = _setup[key]
	var i := _before(at)
	var u := _share(i, at)
	var a := Vector2(values[i][0], values[i][1])
	var b := Vector2(values[i + 1][0], values[i + 1][1])
	if key != "ball":
		return a.lerp(b, u)
	var before := a if i == 0 else Vector2(values[i - 1][0], values[i - 1][1])
	var after := b if i + 2 >= values.size() else Vector2(values[i + 2][0], values[i + 2][1])
	return a.cubic_interpolate_in_time(b, before, after, u, float(_times[i + 1]) - float(_times[i]),
		float(_times[maxi(0, i - 1)]) - float(_times[i]), float(_times[mini(_times.size() - 1, i + 2)]) - float(_times[i]))


func _before(at: float) -> int:
	var i := 0
	while i < _times.size() - 2 and at >= float(_times[i + 1]):
		i += 1
	return i


func _share(i: int, at: float) -> float:
	return clampf((at - float(_times[i])) / (float(_times[i + 1]) - float(_times[i])), 0.0, 1.0)
