extends "res://tests/motion_lab.gd"
## Tactics lab: one tactical situation at a time, five against five, played by the real team brains,
## and written to a JSON file for the "Tactiques" part of the 3D page (see docs/features/tactics.md).
##
##   godot --headless --path . res://tests/tactics_lab.tscn -- out=/tmp/tactics.json [only=a,b] [seed=N]
##   godot --headless --path . res://tests/tactics_lab.tscn -- study=60 [only=a,b]
##
## "study" plays each situation that many times, the players moved a little each time, and prints how
## the through pass ends; nothing is written.

## One picture out of three is kept: 20 a second.
const KEEP := 3
const JITTER := 1.2

var _marks: Array = []
var _running: Dictionary = {}
var _kicks := 0
var _holder: Player = null
var _first_through := {}


func _ready() -> void:
	var options := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		if parts.size() == 2:
			options[parts[0]] = parts[1]
	var only: PackedStringArray = str(options.get("only", "")).split(",", false)
	var names: Array = TacticsLabCases.ALL.keys().filter(func(n: String) -> bool: return only.is_empty() or only.has(n))
	if options.has("study"):
		for name: String in names:
			_study(name, int(options["study"]))
		get_tree().quit()
		return
	var out := {"fps": 60 / KEEP, "bones": [], "looks": {}, "cases": {}}
	var failures := 0
	for name: String in names:
		var record := {}
		var first := int(options.get("seed", 1))
		for number in range(first, first + MAX_SEEDS):
			record = _run(name, number, 0.0, out)
			if done(str(TacticsLabCases.ALL[name].get("want", ""))):
				print("LAB %s: seed %d, %s" % [name, number, _marks])
				break
			record = {}
		if record.is_empty():
			failures += 1
			print("LAB %s: never happened" % name)
		else:
			out["cases"][name] = record
	var file := FileAccess.open(str(options.get("out", "user://tactics_lab.json")), FileAccess.WRITE)
	file.store_string(JSON.stringify(out))
	file.close()
	print("TACTICS LAB DONE: %d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)


## What the situation had to show has happened.
func done(want: String) -> bool:
	if want == "through":
		return _first_through.get("end", "") == "runner" and _marks.any(func(m: Array) -> bool: return m[1] == "shot")
	return want.is_empty() or _marks.any(func(m: Array) -> bool: return m[1] == want)


func _study(name: String, times: int) -> void:
	var ends := {}
	var shots := 0
	var goals := 0
	for number in range(times):
		_run(name, number + 1, JITTER, {})
		var end := str(_first_through.get("end", "none played" if _first_through.is_empty() else "nobody"))
		ends[end] = int(ends.get(end, 0)) + 1
		if OS.get_cmdline_user_args().has("detail") and end in ["lost", "nobody"]:
			print("DETAIL %d %s %s" % [number, end, _marks])
		shots += int(_marks.any(func(m: Array) -> bool: return m[1] == "shot" and str(m[2]) in "ABCD"))
		goals += int(_marks.any(func(m: Array) -> bool: return m[1] == "goal"))
	print("STUDY %s, %d times: first through pass %s; a shot %d, a goal %d" % [name, times, ends, shots, goals])


## Plays a situation; writes its pictures when `out` is given.
func _run(name: String, number: int, jitter: float, out: Dictionary) -> Dictionary:
	var setup: Dictionary = TacticsLabCases.ALL[name]
	_clear()
	_ctx = MatchContext.new()
	_ctx.court = CourtData.load_court("cage_concrete")
	_ctx.rng.seed = number
	var moved := RandomNumberGenerator.new()
	moved.seed = number * 7919
	_ball = BALL_SCENE.instantiate()
	add_child(_ball)
	_ctx.ball = _ball.physics
	var teams: Array[Team] = [Team.new(), Team.new()]
	for i in range(2):
		teams[i].index = i
		teams[i].attack_sign = 1.0 if i == 0 else -1.0
		teams[i].tuning = AiTuning.for_difficulty("normal")
		teams[i].opponent = teams[1 - i]
		teams[i].brain = TeamBrain.new(teams[i])
	var looks := out if not out.is_empty() else {"looks": {}, "bones": []}
	for id: String in setup["at"]:
		var home: bool = TacticsLabCases.HOME.has(id)
		var who: Array = TacticsLabCases.HOME[id] if home else TacticsLabCases.AWAY[id]
		var at: Array = setup["at"][id]
		var spot := Vector3(float(at[0]), 0.0, float(at[1]))
		if jitter > 0.0 and not id in "GK":
			spot += Vector3(moved.randf_range(-jitter, jitter), 0.0, moved.randf_range(-jitter, jitter))
		_cast[id] = _spawn(id, {"team": 0 if home else 1, "who": who[0], "number": who[1], "keeper": id in "GK",
			"at": spot, "facing": Vector3.RIGHT if home else Vector3.LEFT, "phase": 0.37 * _cast.size()}, teams, looks)
		if at.size() > 2:
			(_cast[id] as Player).motion.velocity = Vector3(float(at[2]), 0.0, 0.0)
	for team in teams:
		team.formation = FormationData.load_formation("1-2-1")
		team.assign_slots()
		_ctx.add_team(team)
	var holder: Player = _cast["A"]
	_ball.physics.place(holder.position + holder.motion.facing * 0.48 + Vector3.UP * _ball.physics.radius)
	_ctx.possession.take(holder, _ball.physics)
	for team in teams:
		team.brain.kick_seen = _ctx.possession.kick_count
	_marks = []
	_running = {}
	_kicks = _ctx.possession.kick_count
	# Everybody is already moving when the carrier makes up his mind.
	holder.ai.think_timer = 0.6
	holder.ai.action = AiPlayerState.Action.DRIBBLE
	_holder = holder
	_first_through = {}
	_events = []
	var record := {"ball": [], "cast": {}, "events": []}
	for id: String in _cast:
		record["cast"][id] = {"at": [], "turn": [], "hips": [], "bones": []}
	for i in range(int(float(setup["seconds"]) * 60.0)):
		_play_step(i, not out.is_empty())
		if not out.is_empty() and i % KEEP == 0:
			_write(record)
		if GoalDetector.check(_ctx.ball, _ctx.court) != 0:
			_mark(i, "goal", _ctx.possession.last_kicker)
			if out.is_empty():
				break
			_ctx.ball.velocity *= 0.9
		elif out.is_empty() and _first_through.has("end") and _ctx.possession.last_kick_kind == "shot" and _ctx.possession.holder != null:
			break
	record["events"] = _marks
	return record


## One game step, in the order of match.gd, with both team brains.
func _play_step(i: int, look: bool) -> void:
	for team in _ctx.teams:
		team.brain.update(DT, _ctx, null)
	for p in _ctx.all_players:
		DribbleAssist.adjust(p, _ctx)
		p.reception.guide(p, _ctx, DT)
		p.move(DT, _ctx.court, _ctx.possession.holder == p)
	PlayerCollisions.resolve(_ctx.all_players, _ctx.court)
	for team in _ctx.teams:
		KeeperAI.try_save(team.keeper, _ctx)
	var count := _ctx.all_players.size()
	for k in range(count):
		var p := _ctx.all_players[(k + i) % count]
		p.handling.update(DT, p, _ctx)
	_ball.simulate(DT, _ctx.court)
	_ctx.events.clear()
	if look:
		for p in _ctx.all_players:
			p.update_look(DT)
	_watch(i)


## Notes what matters for the tactics: runs, passes, who takes them, shots.
func _watch(i: int) -> void:
	for id: String in _cast:
		var p: Player = _cast[id]
		var runs := p.ai.run_left > 0.0 or p.ai.go_left > 0.0
		if runs and not _running.get(id, false):
			_mark(i, "run", p)
		_running[id] = runs
	var possession := _ctx.possession
	if possession.kick_count != _kicks:
		_kicks = possession.kick_count
		var kind := "through" if possession.last_through else possession.last_kick_kind
		if kind in ["pass", "through", "shot"]:
			_mark(i, kind, possession.last_kicker, possession.pass_target)
		if _first_through.is_empty() and possession.last_through:
			_first_through = {"target": possession.pass_target, "kick": _kicks}
		_holder = null
	if possession.holder != null and possession.holder != _holder:
		_holder = possession.holder
		_mark(i, "take", _holder)
		if not _first_through.is_empty() and not _first_through.has("end"):
			_first_through["end"] = "runner" if _holder == _first_through["target"] else \
				"teammate" if _holder.team.index == 0 else "lost"


func _mark(i: int, kind: String, who: Player, to: Player = null) -> void:
	if kind == "goal" and _marks.any(func(m: Array) -> bool: return m[1] == "goal"):
		return
	_marks.append([snappedf(i * DT, 0.01), kind, _cast.find_key(who) if who != null else "", _cast.find_key(to) if to != null else ""])
