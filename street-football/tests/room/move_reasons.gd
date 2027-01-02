class_name MoveReasons
extends RefCounted
## Why a man's movement changed (MoveWatch): what the game knew about him in the last moments, and the reason each movement needs.

## How long something that happened can still be the reason (s).
const RECENT := 0.6
## How fast what was asked before is forgotten (m/s in a second).
const ANSWERS := 6.0
## From here on an opponent can reach him with a slide, and a ball can be on its way to him (m).
const REACH := 2.6
const CLOSE := 1.6
const COMES := 7.0
## He takes a ball that rolls away in front of him when he is so near to it (m) and goes so much faster (m/s).
const REACHES := 3.5
const FASTER := 1.0
## A kick that was asked waits for the ball.
const KICK_WAITS := 3.0

const KICKS := ["pass", "kick", "chip", "cross", "volley", "throw"]
const CONTROLS := ["receive"]
const PACES := ["stand", "walk", "jog", "run", "sprint"]

## What happened -> how long ago (s).
var _ago: Dictionary = {}
var _speed: float = 0.0
var _was_speed: float = 0.0
var _goal: float = 0.0
## The fastest and the slowest he was asked lately: his body answers a little later.
var _most: float = 0.0
var _least: float = 0.0
var _place: Vector3 = Vector3.INF
var _asked: Vector3 = Vector3.ZERO
var _off: float = 0.0
## Where everybody was in the step before.
var _places: Dictionary = {}
var _looks: bool = false
var _last_act: String = ""
## How far the ball is from him (m), and how fast the two come together (m/s).
var _ball: float = INF
var _closes: float = 0.0


## Notes what is true for him in this step.
func see(p: Player, ctx: MatchContext, delta: float) -> void:
	for what: String in _ago:
		_ago[what] += delta
	var i := p.intent
	_was_speed = lerpf(_was_speed, _speed, 1.0 - exp(-8.0 * delta))
	_speed = Vector2(p.motion.velocity.x, p.motion.velocity.z).length()
	_goal = p.motion.goal_speed()
	_most = maxf(_goal, _most - ANSWERS * delta)
	_least = minf(_goal, _least + ANSWERS * delta)
	# A restart puts everybody in his place, him too when he was nearly there.
	var moved := 0
	for one in ctx.all_players:
		moved += 1 if _places.has(one) and (_places[one] as Vector3).distance_to(one.position) > 0.5 else 0
		_places[one] = one.position
	_note("placed", moved > 2 or _place != Vector3.INF and _place.distance_to(p.position) > 0.5)
	_place = p.position
	_asked = Vector3(i.move.x, 0.0, i.move.z)
	_looks = i.face.length() > 0.1 or p.is_keeper
	_off = rad_to_deg(_asked.angle_to(p.motion.velocity)) if _speed > 0.3 and _asked.length() > 0.1 else 0.0
	_note("kick", i.pass_pressed or i.through_pressed or i.clear_pressed or i.shoot_held or i.pass_held or i.through_held or i.clear_held
		or p.handling.has_queued_kick() or p.handling.is_charging or not p.handling.held_kick.kind.is_empty())
	_note("skill", i.skill != Vector3.ZERO or not i.skill_move.is_empty())
	_note("tackle", i.tackle_pressed or i.press_held or p.slide_time > 0.0)
	_note("shoulder", i.shoulder_pressed)
	_note("turns", _off > 35.0)
	_note("led", p.led)
	_note("touched", p._contact_left > 0.0 or p.stun_timer > 0.0 or p.down_time > 0.0)
	_note("down", p.down_time > 0.0)
	_note("holds", p.ball_in_hands)
	_note("ball", ctx.possession.holder == p)
	if ctx.ball != null:
		var way := Vector3(ctx.ball.position.x - p.position.x, 0.0, ctx.ball.position.z - p.position.z)
		_note("near", way.length() < 1.8)
		_ball = way.length()
		_closes = Vector3(p.motion.velocity.x - ctx.ball.velocity.x, 0.0, p.motion.velocity.z - ctx.ball.velocity.z).dot(way.normalized())
		_note("reaches", _ball < REACHES and _closes > FASTER)
		_note("comes", p.reception.expecting() or way.length() < COMES and ctx.ball.velocity.dot(way.normalized()) < -1.0)
	for other in ctx.all_players:
		var far := other.position.distance_to(p.position)
		if other != p and far < CLOSE:
			_note("close" if other.team != p.team else "mate", true)
		elif other.team != p.team and far < REACH:
			_note("reach", true)
	_note("fence", absf(p.position.x) > ctx.court.half_length - p.radius - 0.05 or absf(p.position.z) > ctx.court.half_width - p.radius - 0.05)
	_note("act", not p._animator.action.is_empty())
	if not p._animator.action.is_empty():
		_last_act = p._animator.clip


## What it knew, in words, for a change that has no reason.
func known() -> String:
	var all := "speed %.1f (was %.1f), asked %.1f, %.0f degrees off, at %.1f, %.1f, the ball %.1f m away, nearer by %.1f m/s" % [_speed, _was_speed, _goal, _off,
		_place.x, _place.z, _ball, _closes]
	for what: String in _ago:
		if _ago[what] < RECENT:
			all += ", %s %.2f" % [what, _ago[what]]
	return all


func _note(what: String, is_true: bool) -> void:
	if is_true:
		_ago[what] = 0.0


func _since(what: String) -> float:
	return float(_ago.get(what, INF))


func _just(what: String) -> bool:
	return _since(what) < RECENT


## The reason of the change, "" when there is none.
func why(p: Player, from: String, to: String) -> String:
	if p._animator.action.is_empty():
		return _why_he_goes(p, from, to)
	return _why_he_acts(p, p._animator.action, to)


## Another way of going: what was asked, or what came in between.
func _why_he_goes(p: Player, from: String, to: String) -> String:
	if _just("placed"):
		return "put in his place (restart)"
	if to == "down":
		return "he fell"
	if to == "turn_on_the_spot":
		return "asked another way, nearly standing" if p.motion.spot.on or _just("turns") else ""
	if to in ["side_step", "backward"]:
		if from == "turn_on_the_spot" or p.motion.spot.on:
			return "he turns round on his way"
		return "he goes one way and looks another" if _looks or _just("turns") or _just("led") else ""
	if to in ["stop", "stop_run"]:
		return "asked to stop" if _goal < 0.5 else "asked to go slower" if _least < _was_speed - 0.2 else _in_his_way() if not _in_his_way().is_empty() else "he brakes to turn" if _just("turns") else ""
	if not from in PACES and _since("act") < 0.1:
		return "%s is over" % from
	if from in ["down", "side_step", "backward", "turn_on_the_spot", "stop", "stop_run"]:
		return "%s is over" % from
	if _just("led"):
		return "he is led (celebration, restart)"
	var up := PACES.find(to) > PACES.find(from)
	if up and _most > _speed - 0.3:
		return "asked %.1f m/s" % _most
	if not up and _least < _speed + 0.3:
		return "asked %.1f m/s" % _goal if _goal > 0.05 else "asked to stand"
	if not up and _just("turns"):
		return "he turns %.0f degrees" % _off
	if not _in_his_way().is_empty():
		return _in_his_way()
	if not up and (_just("skill") or _just("kick") or _just("ball")):
		return "slower for the ball"
	return ""


## What stops a man who was asked to go on.
func _in_his_way() -> String:
	return "a body in his way" if _just("touched") or _since("mate") < 0.1 else "the fence in his way" if _just("fence") else ""


## An act needs its own cause.
func _why_he_acts(p: Player, action: String, clip: String) -> String:
	if clip.begins_with("celebrate") or clip.begins_with("warm"):
		return "a goal" if clip.begins_with("celebrate") else "before the kick-off"
	if action in ["catch", "scoop", "place", "dive"] or p.is_keeper and (action.begins_with("throw") or action == KeeperHands.DROP_KICK):
		return "the keeper plays the ball" if p.is_keeper else ""
	if action == "cut":
		return "he turns" if _just("turns") or _off > 20.0 or _just("ball") and _asked.length() > 0.1 else ""
	if action in ["stumble", "tackled", "fall", "fall_light", "fall_back"]:
		return "an opponent touched him" if _just("touched") or _just("close") or _just("reach") or _just("mate") else ""
	if action.ends_with("_up"):
		return "he gets up" if _just("down") else ""
	if action.begins_with("tackle"):
		return "he tackles" if _just("tackle") or _just("close") else ""
	if action == "shoulder":
		return "shoulder to shoulder" if _just("shoulder") or _just("close") else ""
	if action == "roulette" or TrickMove.is_one(action):
		return "a skill was asked" if _just("skill") or _just("ball") else ""
	for control: String in CONTROLS:
		if action.begins_with(control):
			return "the ball comes to him" if _just("comes") or _just("near") else "he runs up to the ball" if _just("reaches") else ""
	for kick: String in KICKS:
		if action.begins_with(kick):
			return "a kick was asked" if _since("kick") < KICK_WAITS else ""
	return ""
