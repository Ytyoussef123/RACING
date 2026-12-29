class_name WarmUp
extends RefCounted
## Before the first kick-off everybody warms up at his place: one hops, one opens his hips, one stretches his calf, one
## breathes with his hands on his hips and looks at a teammate. Not two neighbours the same, not at the same moment; some
## are already in it when the match appears. `ready_seconds` before the whistle they finish and turn to the ball.
## The person never waits for it: his stick or a tap ends it (`asked`), the whistle goes and he plays from the pose he is in.
## The movements are recorded (tools/players/warm_ups.py); ModelDriver carries the hips over the feet (`hips`).
## It writes every player's intent after the team brains, as GoalCelebration. Numbers: data/config/warm_up.json.

const ACTIONS: Array[String] = ["warm_hops", "warm_run", "warm_side", "warm_turn", "warm_hips", "warm_calf", "warm_breath"]

var _ctx: MatchContext
var _clock: float = 0.0
## Player -> {"parts" (what he still has to do), "does" (all his movements), "mate" (seconds), "at" (the teammate he looks at)}.
var _plans: Dictionary = {}


## Is there one in this match?
static func wanted() -> bool:
	return seconds() > 0.0 and (not MatchSetup.test_mode or MatchSetup.test_warm_up)


static func seconds() -> float:
	return float(_cfg("seconds", 0.0))


## `kicking`: the side that kicks off; everybody is at his kick-off place already.
func _init(ctx: MatchContext, kicking: Team) -> void:
	_ctx = ctx
	var taker := RestartPlacer.most_attacking(kicking)
	# The ball is his from the start: a tap on PASS is a pass.
	ctx.possession.take(taker, ctx.ball)
	var plans: Array = _cfg("plans", [])
	var next := ctx.rng.randi_range(0, maxi(0, plans.size() - 1))
	# From one goal to the other: neighbours follow each other in this list, so do their plans.
	var line := ctx.all_players.filter(func(p: Player) -> bool: return not p.is_keeper)
	line.sort_custom(func(a: Player, b: Player) -> bool: return a.position.x < b.position.x)
	for i in range(line.size()):
		if line[i] == taker or plans.is_empty():
			_plan(line[i], _cfg("taker", {}))
			continue
		var beside: Array = _plans[line[i - 1]]["does"] if i > 0 else []
		if i + 1 < line.size() and line[i + 1] == taker:
			beside = beside + _movements(_cfg("taker", {}))
		for other in range(plans.size()):
			next += 1
			if not _movements(plans[next % plans.size()]).any(func(action: String) -> bool: return beside.has(action)):
				break
		_plan(line[i], plans[next % plans.size()])
	for team in ctx.teams:
		var keepers: Array = _cfg("keepers", [])
		if team.keeper != null and not keepers.is_empty():
			_plan(team.keeper, keepers[team.index % keepers.size()])
	_start_parts()


func _plan(p: Player, plan: Dictionary) -> void:
	_plans[p] = {"parts": (plan.get("parts", []) as Array).duplicate(), "does": _movements(plan), "mate": plan.get("mate", [0.0, 0.0]), "at": _nearest_mate(p)}
	var looks := deg_to_rad(float(plan.get("looks", 0.0)))
	if looks != 0.0:
		p.face_now(Vector3(p.team.attack_sign * cos(looks), 0.0, sin(looks)))


static func _movements(plan: Dictionary) -> Array:
	return (plan.get("parts", []) as Array).map(func(part: Array) -> String: return str(part[0]))


## Has the person asked for the match to begin?
static func asked(intent: PlayerIntent) -> bool:
	return intent.move.length() > 0.2 or intent.sprint or intent.shoot_held or intent.pass_pressed or intent.through_pressed \
		or intent.clear_pressed or intent.pass_held or intent.through_held or intent.clear_held or intent.tackle_pressed \
		or intent.switch_pressed or intent.press_held or intent.match_up_held


## Every step, after the brains and before the players move.
func update(delta: float) -> void:
	_clock += delta
	var ready := _clock > seconds() - float(_cfg("ready_seconds", 0.75))
	if not ready:
		_start_parts()
	for p in _ctx.all_players:
		p.intent = PlayerIntent.new()
		var plan: Dictionary = _plans.get(p, {})
		if ready:
			p.end_warm_up()
			p.intent.face = Steering.flat(_ctx.ball.position - p.position)
			continue
		var when: Array = plan.get("mate", [0.0, 0.0])
		if plan.get("at") != null and _clock >= float(when[0]) and _clock < float(when[1]):
			p.watch((plan["at"] as Player).position + Vector3.UP * 1.6)
		else:
			p.look_free()


## What the camera looks at: his own side first, then the ball.
func looks_at() -> Vector3:
	var goes: Array = _cfg("camera_goes", [0.0, 1.0])
	var aside := float(_cfg("camera_aside", 0.0)) * (1.0 - smoothstep(float(goes[0]), float(goes[1]), _clock))
	return _ctx.ball.position + Vector3.LEFT * _ctx.teams[0].attack_sign * aside


## Is the camera still near them?
func seen_near() -> bool:
	return _clock < seconds() - float(_cfg("camera_back_seconds", 1.3))


## The movements whose moment has come.
func _start_parts() -> void:
	for p: Player in _plans:
		var parts: Array = _plans[p]["parts"]
		if not parts.is_empty() and _clock >= float(parts[0][1]):
			var part: Array = parts.pop_front()
			p.warm_up(str(part[0]), float(part[2]), maxf(0.0, _clock - float(part[1])))


## The whistle: everybody plays, from the pose he is in.
func finish() -> void:
	for p in _ctx.all_players:
		p.end_warm_up()


static func is_one(action: String) -> bool:
	return action.begins_with("warm_")


func _nearest_mate(p: Player) -> Player:
	var best: Player = null
	for other in p.team.players:
		if other != p and not other.is_keeper and (best == null or p.flat_distance_to(other.position) < p.flat_distance_to(best.position)):
			best = other
	return best


static func _cfg(key: String, fallback: Variant) -> Variant:
	return Config.get_value("warm_up", key, fallback)
