class_name SlideTackle
extends RefCounted
## The user's own slide tackle (look only), from his Mixamo files "Soccer Tackle" on his own man: he throws an arm up, goes
## down on one side with the other leg stretched to the ball, slides, and pushes himself up again. It plays when TACKLE is
## pressed on the run (`plays`); the slide made before it (tacle_humain) stays for a tackle from slow or standing.
## How far he slides, when the ball is won, the fouls and how long he is out of play are TackleRules' and Player's.
## Numbers: data/config/animation.json (slide_tackle); moments are those of the recording (s).

## The movement (body.json model_clips); the action in the game stays "tackle_run".
const CLIP := "tackle_slide"

## Where the recording is.
var moment: float = 0.0
var _time: float = INF
var _way: Vector3 = Vector3.ZERO
var _far: float = 0.0
var _ahead: Vector3 = Vector3.ZERO
## How far he is shown to the side of the leg he stretches (m).
var _aside: float = 0.0
var _side: float = 1.0
## The way his body is shown (radians) while he is down, how far that is from the way he faces, and how fast he turns to it.
var _held: float = 0.0
var _turned: float = 0.0
var _turning: float = 0.0


## Whether a slide begun at `speed` (m/s) is this one.
static func plays(speed: float) -> bool:
	return speed >= float(_n("from_speed", 2.5))


static func playing(a: PlayerAnimator) -> bool:
	return a.clip == CLIP and not a.action.is_empty()


## The leg he stretches (+1 right, -1 left): he goes down on the side of the ball and reaches across with the leg that is
## farther from it, as in the files. For a ball straight ahead, or far away: the leg that comes forward in his stride (`coming`).
static func leg(tackler: Player, ball: Vector3, coming: float) -> float:
	var way := Steering.flat(tackler.motion.velocity)
	way = way.normalized() if way.length() > 0.5 else tackler.motion.facing
	var to := Steering.flat(ball - tackler.position)
	var to_right := to.dot(Vector3(-way.z, 0.0, way.x))
	return coming if absf(to_right) < float(_n("ahead", 0.15)) or to.length() > float(_n("ball_near", 5.0)) else -signf(to_right)


## He still lies and plays the ball (a pass, a shot, a ball that comes to him): with the foot he has stretched, on the ground.
## He does not stand for it from one picture to the next.
static func lies(a: PlayerAnimator, action: String) -> bool:
	return playing(a) and is_instance_valid(a.model) and a.model.clip_at < float(_n("lies_until", 1.2)) and (_n("lying_plays", []) as Array).has(action)


## How long that foot stays where it met the ball (s).
static func poke_keeps() -> float:
	return float(_n("poke_keeps", 0.1))


## The foot goes where the ball is now: until it has met it.
func aims(a: PlayerAnimator) -> bool:
	return a.slide_took < 0.0 or a.poke_left > poke_keeps()


## Every picture while it plays, before the pose. `speed`: how fast he goes now.
func update(delta: float, a: PlayerAnimator, model: ModelBody, velocity: Vector3) -> void:
	if not playing(a):
		_time = INF
		return
	a.poke_left = maxf(0.0, a.poke_left - delta)
	var speed := Vector2(velocity.x, velocity.z).length()
	if a.action_time < _time:
		_ahead = Vector3.ZERO
		_aside = 0.0
		_side = a.side
		moment = at(a.action_time)
		_way = Vector3(velocity.x, 0.0, velocity.z).normalized()
		_far = clampf(speed / float(_n("full_speed", 7.8)), 0.0, 1.0)
	elif a.sliding:
		moment = maxf(moment, at(a.action_time))
	else:
		# The slide is over: he gets up as in the recording, sooner when he runs on.
		moment += delta * lerpf(float(_n("up_rate", 1.15)), float(_n("up_rate_runs", 1.7)), smoothstep(0.5, float(_n("runs_on", 2.5)), speed))
	_time = a.action_time
	model.clip_at = moment
	_go_to_ball(delta, a, model.place())
	_go_beside(delta, a, model.place())
	a.action_duration = 9.0
	var runs := smoothstep(float(_n("stands_under", 0.6)), float(_n("runs_on", 2.5)), speed)
	runs = maxf(runs, smoothstep(0.3, 1.0, absf(_turned)))
	if moment >= lerpf(float(_n("ends", 1.72)), float(_n("ends_runs", 1.42)), runs):
		# From the pose he is in to his stride, or to standing tall.
		a.action = ""
		a.joins(-lerpf(float(_n("ends_seconds", 0.4)), float(_n("ends_runs_seconds", 0.25)), runs))
		if speed > 0.5:
			model.stride.meet_stride(model, velocity.normalized(), delta)


## He goes another way than he slid: he does not spin on his knee. He pushes himself up first, then turns on his feet.
## `now`: the way his body would be shown. Returns how far it is still turned from it (radians). Every picture, after `update`.
func turn(delta: float, a: PlayerAnimator, now: float) -> float:
	if playing(a) and a.sliding:
		_held = now
	if playing(a) and moment < float(_n("turn_from", 1.36)):
		_turned = wrapf(_held - now, -PI, PI)
		_turning = 0.0
	elif _turned != 0.0:
		var push := deg_to_rad(float(_n("turn_push", 3600.0)))
		_turning = minf(minf(_turning + push * delta, deg_to_rad(float(_n("turn_speed", 480.0)))), sqrt(2.0 * push * absf(_turned)))
		_turned = move_toward(_turned, 0.0, _turning * delta)
	return _turned


## The ball is won and still out of his foot's reach (the rule takes a ball farther than a leg is long): his body is shown a
## little nearer to it until the foot has met it, then comes back to its place.
func _go_to_ball(delta: float, a: PlayerAnimator, place: Vector3) -> void:
	var wanted := Vector3.ZERO
	if a.slide_wins and a.ball_known:
		var to := Vector3(a.ball_at.x - place.x, 0.0, a.ball_at.z - place.z)
		wanted = to.normalized() * clampf(to.length() - float(_n("leg_reach", 1.1)), 0.0, float(_n("ahead_most", 0.3)))
	_ahead = _ahead.lerp(wanted, 1.0 - exp(-delta * float(_n("ahead_rate", 16.0) if a.slide_wins else _n("ahead_back", 3.0))))


## Behind a man who runs away with the ball he slides beside him, not into his legs: the ball is a little to the side he goes
## down on, and his leg reaches across to it. Once it is beside or behind him he stays on his line, and comes back to his place as he gets up.
func _go_beside(delta: float, a: PlayerAnimator, place: Vector3) -> void:
	var to := Vector3(a.ball_at.x - place.x, 0.0, a.ball_at.z - place.z)
	var rate := float(_n("beside_back", 3.0))
	var wanted := 0.0
	if a.sliding:
		rate = float(_n("beside_rate", 8.0))
		wanted = _aside
		if a.ball_known and not a.slide_wins and to.length() < float(_n("ball_near", 5.0)) and to.dot(_way) > float(_n("foot_ahead_from", 0.35)):
			wanted = clampf(to.dot(_right()) * _side + float(_n("beside", 0.3)), 0.0, float(_n("beside_most", 0.35)))
			wanted *= smoothstep(0.0, float(_n("beside_from", 2.0)), a.ball_speed.dot(_way))
	_aside = lerpf(_aside, wanted, 1.0 - exp(-delta * rate))


func _right() -> Vector3:
	return Vector3(-_way.z, 0.0, _way.x)


## How much the stretched foot goes to the ball `away` from him (flat): `usual` in reach, all the way once it is won or when he plays it, not at all
## to a ball that is beside or behind him: the carrier has gone past him with it.
func foot_goes(a: PlayerAnimator, away: Vector3, usual: float) -> float:
	if a.slide_wins or a.poke_left > 0.0:
		return 1.0
	return usual * smoothstep(float(_n("foot_ahead_from", 0.35)), float(_n("foot_ahead_to", 0.6)), away.dot(_way))


## How fast it goes there (shares a second).
func foot_rate(a: PlayerAnimator) -> float:
	return float(_n("foot_rate_won", 10.0)) if (a.slide_wins or a.poke_left > 0.0) and playing(a) else float(Config.get_value("animation", "slide_foot_rate", 7.0))


## His feet are on the ground again.
func stands() -> bool:
	return moment > float(_n("feet_from", 1.15))


## He is shown a little behind his place at the end of the slide and comes back to it as he gets up: his body goes on over
## the foot that stands, as in the recording, while the player has stopped (world, flat).
func shift() -> Vector3:
	var goes: Array = _n("behind_from", [0.6, 1.05])
	var comes: Array = _n("behind_to", [1.12, 1.5])
	return _ahead + _right() * _aside * _side - _way * _far * float(_n("behind", 0.3)) * smoothstep(float(goes[0]), float(goes[1]), moment) * (1.0 - smoothstep(float(comes[0]), float(comes[1]), moment))


## The moment of the recording `time` seconds after the button while he slides: "clock" gives [seconds, moment]..., without a
## corner between two parts.
static func at(time: float) -> float:
	var clock: Array = _n("clock", [[0.0, 0.0], [1.0, 1.0]])
	for i in range(1, clock.size()):
		if time < float(clock[i][0]):
			var long := float(clock[i][0]) - float(clock[i - 1][0])
			var t := maxf(0.0, time - float(clock[i - 1][0])) / long
			var t2 := t * t
			var t3 := t2 * t
			return float(clock[i - 1][1]) * (2.0 * t3 - 3.0 * t2 + 1.0) + _pace(clock, i - 1) * long * (t3 - 2.0 * t2 + t) \
				+ float(clock[i][1]) * (3.0 * t2 - 2.0 * t3) + _pace(clock, i) * long * (t3 - t2)
	return float(clock[-1][1])


## How fast the recording goes at that point of the clock: between the two parts it joins.
static func _pace(clock: Array, i: int) -> float:
	var before := _slope(clock, maxi(1, i))
	var after := _slope(clock, mini(clock.size() - 1, i + 1))
	return 2.0 * before * after / maxf(0.0001, before + after)


static func _slope(clock: Array, i: int) -> float:
	return (float(clock[i][1]) - float(clock[i - 1][1])) / maxf(0.0001, float(clock[i][0]) - float(clock[i - 1][0]))


static func _n(key: String, fallback: Variant) -> Variant:
	return (Config.get_value("animation", "slide_tackle", {}) as Dictionary).get(key, fallback)
