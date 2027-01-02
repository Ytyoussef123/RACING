class_name HardShot
extends RefCounted
## The hard shots (look only), recorded movements joined to the run. `choose` says which one plays: change the rule
## there. The movement starts at the moment of its run-up that looks like the stride he is in, catches up during his
## last step, and plays the strike at its own speed. After it his running cycle is set to the same step, so his legs
## go on running from there. The ball leaves when the game says (KickSwing).
## Numbers: data/config/animation.json (hard_*, and hard_shots for what each movement has of its own).

## The action in the game; the movement it plays is one of hard_shots (body.json model_clips).
const ACTION := "kick_hard"
## The curled shot: made from kick_hard_c, joined to the run in the same way (hard_others).
const CURL := "kick_curl"

## The movement in progress.
var clip: String = ACTION
## Seconds before the ball where the movement starts for this shot.
var _from: float = 0.0
var _serial: int = -1
var _landed: bool = false


## The movement plays at its own speed up to the ball; after it, hard_after ([seconds after the ball in the game, in the
## movement]...) may bring him down sooner than in the recording.
static func after(which: String, time: float) -> float:
	var clock: Array = value(which, "hard_after", [])
	if time <= 0.0 or clock.size() < 2:
		return time
	return _at(clock, time) if time < float(clock[-1][0]) else float(clock[-1][1]) + time - float(clock[-1][0])


## hard_others, asked for dozens of times a picture.
static var _others: Dictionary = {}


## A shot joined to the run by this class: the hard ones, the curled one, and since they have a last step too, the
## older shots (hard_others).
static func is_one(action: String) -> bool:
	if _others.is_empty():
		_others = Config.get_value("animation", "hard_others", {"": ""})
	return not action.is_empty() and (action.begins_with(ACTION) or _others.has(action))


## Which hard shot plays. The ones that suit him now (hard_fit: how far each is from the pose he is in, by stride,
## standing or first time) within hard_fit_margin of the best; of these, the one his team has not shown for the
## longest. A shot made for a jog (hard_jog: from and to which speed, m/s) plays every second time at that speed, never
## otherwise. `recent`: the last ones, newest at the end. No random number: the same match plays the same.
static func choose(phase: float, side: float, run: float, first_time: bool, recent: Array[String], speed: float = 0.0) -> String:
	var shots: Dictionary = Config.get_value("animation", "hard_shots", {})
	var far := {}
	for which: String in shots:
		var jog: Array = value(which, "hard_jog", [])
		if not jog.is_empty():
			if not first_time and speed >= float(jog[0]) and speed <= float(jog[1]) and (recent.is_empty() or recent[-1] != which):
				return which
			if shots.size() > 1:
				continue
		var running: float = float(value(which, "hard_fit_first", 0.0)) if first_time \
			else _at(value(which, "hard_fit", [[0.0, 0.0], [1.0, 0.0]]), stride(phase, side))
		far[which] = lerpf(float(value(which, "hard_fit_stand", 0.0)), running, run)
	if far.is_empty():
		return ACTION
	var best: float = far.values().min()
	var pick := ""
	for which: String in far:
		if float(far[which]) > best + _n("hard_fit_margin", 0.15):
			continue
		var ago := recent.rfind(which)
		if pick.is_empty() or ago < recent.rfind(pick) or (ago == recent.rfind(pick) and float(far[which]) < float(far[pick])):
			pick = which
	return pick


## His stride as if he kicked with the right foot (0..1).
static func stride(phase: float, side: float) -> float:
	return fposmod(phase + (0.0 if side >= 0.0 else 0.5), 1.0)


## Where the movement is: seconds from the ball. `serial` changes with every movement; `phase`: his stride (0..1);
## `run`: how much he runs (0..1).
func at(serial: int, time: float, lead: float, phase: float, side: float, run: float) -> float:
	if serial != _serial and time < lead:
		_serial = serial
		_landed = false
		var whole := _n("hard_whip", 0.1)
		_from = lerpf(_n("hard_stand", 0.3), _enter(clip, stride(phase, side)), run)
		# First time there is no time for the whole step: it starts later in the movement, not faster.
		_from = minf(_from, whole + maxf(0.0, lead - whole) * _n("hard_fastest", 1.6))
	if lead <= 0.0:
		return time
	var left := lead - time
	var whip := minf(_n("hard_whip", 0.1), lead)
	if left <= whip or lead <= whip:
		return after(clip, -left)
	return -(whip + (left - whip) * (maxf(_from, whip) - whip) / (lead - whip))


## Seconds he needs before the ball: the end of his stride, then the strike. A stride that is already the last step
## leaves sooner; one that has just begun is played a little faster (hard_catch_up) and waits hard_lead_max at most.
static func lead_for(which: String, phase: float, side: float, run: float) -> float:
	var step := _enter(which, stride(phase, side))
	var whip := _n("hard_whip", 0.1)
	var own: Array = value(which, "hard_lead", [])
	if not own.is_empty():
		return _at(own, stride(phase, side))
	var running := clampf(whip + (step - whip) / _n("hard_catch_up", 1.15), float(value(which, "hard_lead_min", 0.2)), float(value(which, "hard_lead_max", 0.38)))
	return lerpf(float(value(which, "hard_lead_stand", 0.28)), running, run)


## The ball leaves on a whole step of the game: with hard_on_step the foot is at the ball in the picture before, the last one
## where it lies there, whatever the length of his last step. Without it the leg could be a step past the ball.
static func on_step(which: String, lead: float) -> float:
	if float(value(which, "hard_on_step", 0.0)) <= 0.0:
		return lead
	var step := 1.0 / Engine.physics_ticks_per_second
	return ceilf(lead / step - 0.001) * step


## While he takes his last step the ball rolls as far ahead of him as his foot will hit it: less or more slowed by the
## ground than usual, never pushed forward. Returns its new speed (flat). `gap`: from him to the ball, flat. `kick`:
## where it will go; running across it, he brings the ball a little to that side (hard_ball_side).
static func ball_speed(which: String, gap: Vector3, ball: Vector3, him: Vector3, left: float, delta: float, kick: Vector3) -> Vector3:
	var way := him.normalized()
	if way == Vector3.ZERO or left < delta or gap.dot(way) < 0.0:
		return ball
	var ahead := him.length() + (float(value(which, "hard_ball_ahead", 0.42)) - gap.dot(way)) / left
	var now := ball.dot(way)
	ball += way * clampf(ahead - now, -_n("hard_ball_brake", 14.0) * delta, _n("hard_ball_keep", 9.0) * delta)
	var side := float(value(which, "hard_ball_side", 0.0))
	if side > 0.0:
		var out := kick - way * kick.dot(way)
		var beside := out.normalized()
		var wanted := (side * out.length() - gap.dot(beside)) / left
		ball += beside * clampf(wanted - ball.dot(beside), -_n("hard_ball_brake", 14.0) * delta, _n("hard_ball_brake", 14.0) * delta)
	return ball


## Where the ball will be from him at the contact, flat, slowed as above (ball_speed): so his standing foot knows its place from the start.
static func ball_then(which: String, gap: Vector3, ball: Vector3, him: Vector3, left: float) -> Vector3:
	var way := him.normalized()
	var free := gap + (ball - him) * left
	if way == Vector3.ZERO or left <= 0.0 or gap.dot(way) < 0.0:
		return free
	var ahead := free.dot(way)
	var reached := clampf(float(value(which, "hard_ball_ahead", 0.42)), ahead - 0.5 * _n("hard_ball_brake", 14.0) * left * left, ahead + 0.5 * _n("hard_ball_keep", 9.0) * left * left)
	return free + way * (reached - ahead)


## His hips lean away over the standing foot while the leg swings wide, as in the video: how far (m) to that side now.
static func aside(which: String, time: float, lead: float) -> float:
	if lead <= 0.0:
		return 0.0
	var after := time - lead
	# A short last step leaves less time to lean.
	return float(value(which, "hard_aside", 0.12)) * clampf(lead / _n("hard_aside_full", 0.3), 0.0, 1.0) * (smoothstep(-minf(lead, float(value(which, "hard_aside_from", 0.27))), -float(value(which, "hard_aside_by", 0.05)), after) if after < 0.0 else 1.0 - smoothstep(0.08, _n("hard_aside_out", 0.55), after))


## After the ball his body stays back over the standing foot, as in the recording (hard_travel: [seconds after the ball, how
## far his hips have gone, m]...). In the game he runs on: without this his hips pass the foot that still stands, and his
## whole body tips to the front. It catches up while he is in the air. `velocity`: how he runs. Look only.
static func held_back(which: String, since: float, velocity: Vector3) -> Vector3:
	var path: Array = value(which, "hard_travel", [])
	if since <= 0.0 or path.size() < 2:
		return Vector3.ZERO
	var way := Vector3(velocity.x, 0.0, velocity.z)
	var ahead := way.length() * since - _at(path, since)
	var keeps := 1.0 - smoothstep(float(value(which, "hard_travel_from", 0.2)), float(value(which, "hard_travel_to", 0.55)), since)
	return -way.normalized() * maxf(0.0, ahead) * keeps


## His last step is in the air: the foot that will stand beside the ball.
static func stepping(time: float, lead: float) -> bool:
	return lead > _n("hard_step_from", 0.27) and time > lead - _n("hard_step_from", 0.27) and time < lead - _n("hard_stand_down", 0.07)


## He is off the ground after the ball (hard_jump: from and to how many seconds after it; empty: his foot stays as long as it carries him).
static func jumping(which: String, since: float) -> bool:
	var jump: Array = value(which, "hard_jump", [])
	return jump.size() == 2 and since >= float(jump[0]) and since < float(jump[1])


## The phase his stride must have now to land into it, once per shot; -1: leave it.
func landing(time: float, lead: float, side: float, rate: float) -> float:
	var after := time - lead
	if _landed or after < 0.1:
		return -1.0
	_landed = true
	return fposmod(float(value(clip, "hard_land_phase", 0.93)) + (0.0 if side >= 0.0 else 0.5) - rate * (_n("hard_run_at", 0.5) - after), 1.0)


## How much of the movement shows `since` seconds after the ball: running, he lands first; standing, he only puts his foot down.
static func weight(which: String, since: float, speed: float) -> float:
	var run := smoothstep(1.2, 3.0, speed)
	return 1.0 - smoothstep(lerpf(_n("hard_through_stand", 0.16), float(value(which, "hard_through", 0.38)), run), lerpf(_n("hard_out_stand", 0.56), float(value(which, "hard_out", 0.62)), run), since)


static func _enter(which: String, phase: float) -> float:
	return _at(value(which, "hard_enter", [[0.0, 0.25], [1.0, 0.25]]), phase)


## A number between the two points of the list around `phase`.
static func _at(list: Array, phase: float) -> float:
	for i in range(1, list.size()):
		if phase <= float(list[i][0]):
			return remap(phase, float(list[i - 1][0]), float(list[i][0]), float(list[i - 1][1]), float(list[i][1]))
	return float(list[-1][1])


## A number of that movement, or the common one.
static func value(which: String, key: String, fallback: Variant) -> Variant:
	var own: Dictionary = (Config.get_value("animation", "hard_shots", {}) as Dictionary).get(which, {})
	if own.is_empty():
		own = (Config.get_value("animation", "hard_others", {}) as Dictionary).get(which, {})
	return own[key] if own.has(key) else Config.get_value("animation", key, fallback)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
