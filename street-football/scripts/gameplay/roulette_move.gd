class_name RouletteMove
extends RefCounted
## The roulette: a first touch to one side pulls the defender there, then the player stops the ball
## under his sole, spins with his back to the defender and drags it with the other foot into the
## space on the other side. He keeps the ball all along (it can still be tackled); he and the ball
## follow the paths of data/config/skills.json (roulette_*), drawn on the ground from where he starts:
## [to the exit side, ahead] in meters. The body's movement is built from the same paths
## (tools/players/keyed_moves.py): rebuild it when they change.

var active: bool = false
## Below 0: he runs on while his foot comes to the ball (roulette_windup).
var time: float = 0.0

## Seconds left just after it, while he still turns softly.
var coming_out: float = 0.0

var _from: Vector3 = Vector3.ZERO
var _ahead: Vector3 = Vector3.RIGHT
## Toward the side where he comes out.
var _exit: Vector3 = Vector3.BACK
var _start_speed: float = 0.0
var _ball_from: Vector2 = Vector2.ZERO
var _fooled: bool = false
var _begin_next: bool = false


func start(player: Player, ctx: MatchContext, exit_side: float) -> void:
	active = true
	time = -windup()
	_fooled = false
	_ahead = player.motion.facing
	_exit = Vector3(-_ahead.z, 0.0, _ahead.x) * exit_side
	_start_speed = maxf(0.0, player.motion.velocity.dot(_ahead))
	_begin(player, ctx.ball)


## The paths start from where he and the ball are now.
func _begin(player: Player, ball: BallPhysics) -> void:
	_from = player.position
	var to := ball.position - player.position
	_ball_from = Vector2(to.dot(_exit), to.dot(_ahead))


## Seconds from the flick until his foot is on the ball.
static func windup() -> float:
	return _n("roulette_windup", 0.0)


func cancel() -> void:
	active = false
	coming_out = 0.0


## Just after it: how fast he turns to his next way (1: as usual).
func turn_share(delta: float) -> float:
	if coming_out <= 0.0:
		return 1.0
	coming_out -= delta
	return _n("roulette_out_turn", 0.5)


## +1 when he comes out to his right, -1 to his left: the side with room, away from the defenders.
## A flick that leans clearly to one side decides.
static func exit_side(player: Player, ctx: MatchContext, flick: Vector3) -> float:
	var right := Vector3(-player.motion.facing.z, 0.0, player.motion.facing.x)
	var leaning := flick.normalized().dot(right)
	if absf(leaning) > _n("roulette_flick_lean", 0.35):
		return signf(leaning)
	var best := 1.0
	var best_room := -INF
	for side: float in [1.0, -1.0]:
		var out := player.position + right * side * 1.3 + player.motion.facing * 1.6
		var room := minf(2.0, minf(ctx.court.half_length - absf(out.x), ctx.court.half_width - absf(out.z)) * 2.0)
		if player.team.opponent != null:
			for opp in player.team.opponent.players:
				room = minf(room, opp.flat_distance_to(out))
		if room > best_room + 0.1:
			best = side
			best_room = room
	return best


## Moves the player for this step (in place of his own running).
func step(player: Player, delta: float) -> void:
	if time < 0.0:
		time = minf(0.0, time + delta)
		player.motion.velocity = _ahead * _start_speed
		player.motion.turn_rate = 0.0
		if time >= 0.0:
			_begin_next = true
		return
	var before := _place("roulette_body", time, Vector2.ZERO, _start_speed)
	time += delta
	var now := _place("roulette_body", time, Vector2.ZERO, _start_speed)
	var move := now - before
	player.motion.velocity = (_exit * move.x + _ahead * move.y) / maxf(delta, 0.0001)
	var turn := deg_to_rad(_curve(_times(), _numbers("roulette_turn"), time, 0.0))
	player.motion.facing = (_ahead * cos(turn) - _exit * sin(turn)).normalized()
	player.motion.turn_rate = 0.0


## Takes the ball along (in place of the dribbling). The defenders are fooled by the first touch.
func carry(player: Player, ctx: MatchContext, delta: float) -> void:
	if time < 0.0 or _begin_next:
		# It rolls on in front of him, to where his foot meets it.
		var spot := player.position + _ahead * _n("roulette_ball_start", 0.5)
		var to := Steering.flat(spot - ctx.ball.position)
		var go := _ahead * _start_speed + (to / maxf(-time, delta * 2.0)).limit_length(_n("roulette_ball_gather", 2.5))
		ctx.ball.controlled = true
		ctx.ball.velocity.x = go.x
		ctx.ball.velocity.z = go.z
		if _begin_next:
			_begin_next = false
			_begin(player, ctx.ball)
		ctx.possession.touched(player)
		if time < 0.0:
			return
	var last := float(_times()[-1])
	var next := time + delta
	var way: Vector3
	if next < last:
		way = Steering.flat(_ball_place(next) - ctx.ball.position) / maxf(delta, 0.0001)
	else:
		# The last push: it rolls on ahead of him.
		way = (_ball_place(last) - _ball_place(last - 0.05)) / 0.05
	way = way.limit_length(_n("roulette_ball_max_speed", 9.0))
	ctx.ball.controlled = next < last
	ctx.ball.velocity.x = way.x
	ctx.ball.velocity.z = way.z
	ctx.possession.touched(player)
	if not _fooled and time >= _n("roulette_fool_time", 0.3):
		_fooled = true
		SkillMoves.fool_defenders(player, ctx)
	active = next < last
	if not active:
		coming_out = _n("roulette_out_seconds", 0.35)


func _ball_place(at: float) -> Vector3:
	var here := _place("roulette_ball", at, _ball_from, _start_speed)
	return _from + _exit * here.x + _ahead * here.y


func _place(key: String, at: float, first: Vector2, speed: float) -> Vector2:
	var side: Array = []
	var ahead: Array = []
	for point: Array in Config.get_value("skills", key, []):
		side.append(float(point[0]))
		ahead.append(float(point[1]))
	side[0] = first.x
	ahead[0] = first.y
	return Vector2(_curve(_times(), side, at, 0.0), _curve(_times(), ahead, at, speed))


## A smooth curve through the values, leaving the first one at the speed `out`.
static func _curve(times: Array, values: Array, at: float, out: float) -> float:
	var last := times.size() - 1
	at = clampf(at, float(times[0]), float(times[last]))
	var i := 0
	while i < last - 1 and at >= float(times[i + 1]):
		i += 1
	var slopes: Array[float] = []
	for k: int in [i, i + 1]:
		var a := maxi(0, k - 1)
		var b := mini(last, k + 1)
		slopes.append(out if k == 0 else (float(values[b]) - float(values[a])) / (float(times[b]) - float(times[a])))
	var h := float(times[i + 1]) - float(times[i])
	return _hermite(float(values[i]), float(values[i + 1]), slopes[0] * h, slopes[1] * h, (at - float(times[i])) / h)


static func _hermite(a: float, b: float, slope_a: float, slope_b: float, u: float) -> float:
	var u2 := u * u
	var u3 := u2 * u
	return (2.0 * u3 - 3.0 * u2 + 1.0) * a + (u3 - 2.0 * u2 + u) * slope_a + (3.0 * u2 - 2.0 * u3) * b + (u3 - u2) * slope_b


static func _times() -> Array:
	return Config.get_value("skills", "roulette_times", [0.0, 1.0])


static func _numbers(key: String) -> Array:
	return Config.get_value("skills", key, [0.0, 0.0])


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("skills", key, fallback))
