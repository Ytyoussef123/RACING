extends "res://tests/motion_lab.gd"
## Tactics lab: one tactical situation at a time, five against five, played by the real team brains,
## and written to a JSON file for the "Tactiques" part of the 3D page (see docs/features/tactics.md).
##
##   godot --headless --path . res://tests/tactics_lab.tscn -- out=/tmp/tactics.json [only=a,b] [seed=N] [any=1]
##   godot --headless --path . res://tests/tactics_lab.tscn -- study=60 [only=a,b]
##
## A situation is played with other seeds until it shows what it is about ("want"); "any" keeps the
## first one, whatever happens (the "before" side of the page).
##
## "study" plays each situation that many times, the players moved a little each time, and prints how
## the through pass ends; nothing is written.

## One picture out of three is kept: 20 a second.
const KEEP := 3
const JITTER := 1.2
## Seeds tried for a situation.
const TRIES := 300

var _marks: Array = []
var _running: Dictionary = {}
var _jobs: Dictionary = {}
var _job_list: Array = []
var _kicks := 0
var _holder: Player = null
var _first_through := {}
var options := {}
## The player a person drives (OfferLab), left alone by the brains.
var _carrier: Player = null
## The tactic of the situation was on (draws seen), and when it was played.
var _drawn := 0


func _ready() -> void:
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
		# Looks for a seed that shows the situation, without the bodies (quick), then plays it again
		# with them. The same seed gives the same start in another version of the game.
		var number := int(options.get("seed", 1))
		var last := number + (0 if options.has("any") else TRIES - 1)
		while number <= last:
			_run(name, number, JITTER, {})
			if options.has("any") or done(str(TacticsLabCases.ALL[name].get("want", ""))):
				break
			number += 1
		var record := {}
		if number <= last:
			record = _run(name, number, JITTER, out)
			print("LAB %s: seed %d, %s" % [name, number, _marks])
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


## What the situation had to show has happened (marks: [time, kind, who, to, x, z]).
func done(want: String) -> bool:
	var marks := _marks.filter(func(m: Array) -> bool: return m[1] != "run")
	for k in range(marks.size()):
		var next: Array = marks.slice(k, k + 5)
		while next.size() < 5:
			next.append([INF, "", "", "", 0.0, 0.0])
		if want == "won":
			# Two seconds of defending at least, then one of the four (not the keeper) wins it.
			if next[0][1] in ["lofted", "shot", "goal"]:
				return false
			if not str(next[0][2]) in "ABCD":
				return next[0][1] == "take" and str(next[0][2]) in "1234" and float(next[0][0]) > 2.5
		elif not str(next[0][2]) in "ABCD" or next[1][1] != "take" or next[1][2] != next[0][3]:
			if want == "through" and next[0][1] == "through":
				return false
		elif want == "through" and next[0][1] == "through":
			# The runner takes it and shoots.
			return next[2][1] == "shot" and next[2][2] == next[1][2] and (_first_through.get("between", false) or float(next[0][0]) > 3.0)
		elif want == "one_two" and next[0][1] == "pass" and next[2][1] in ["pass", "through"] and next[2][3] == next[0][2] \
				and next[3][1] == "take" and next[3][2] == next[0][2]:
			# Given back at once, and he is further up.
			if float(next[2][0]) - float(next[1][0]) < 1.2 and float(next[3][4]) - float(next[0][4]) > 5.0:
				return true
		elif want == "lofted" and next[0][1] == "lofted" and absf(float(next[1][5]) - float(next[0][5])) > 9.0:
			return float(next[2][0]) - float(next[1][0]) > 0.7
	return want.is_empty()


## After the tactic is on: how often a shot, a goal, the ball lost (or won back) within 5 s.
func _study_play(name: String, times: int) -> void:
	var sums := {"on": 0, "shot": 0, "goal": 0, "lost": 0, "back": 0}
	var ways := {}
	for number in range(times):
		_run(name, number + 1, JITTER, {})
		var at := INF
		var ended := {}
		var way := ""
		for m: Array in _marks:
			if m[1] == "play":
				if at == INF:
					at = m[0]
					sums["on"] += 1
			elif at < INF and float(m[0]) - at < 5.0:
				var ours := str(m[2]) in "ABCDG"
				if m[1] == "shot" and ours:
					ended["shot"] = 1
				elif m[1] == "goal":
					ended["goal"] = 1
				elif m[1] == "take":
					ended["back" if ours else "lost"] = 1
				if m[1] in ["pass", "through", "lofted", "shot"] and ours and way.length() < 12:
					way += str(m[1]).left(2) + str(m[2]) + str(m[3]) + " "
		for key: String in ended:
			sums[key] += 1
		ways[way] = int(ways.get(way, 0)) + 1
		if OS.get_cmdline_user_args().has("detail") and at < INF:
			print("DETAIL %d %s" % [number + 1, _marks.map(func(m: Array) -> String: return "%.1f %s %s%s" % [m[0], m[1], m[2], m[3]])])
	var keys := ways.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return ways[a] > ways[b])
	print("STUDY %s, %d times: %s; kicks %s" % [name, times, sums, keys.slice(0, 6).map(func(k: String) -> String: return "%s x%d" % [k, ways[k]])])


func _study(name: String, times: int) -> void:
	if TacticsLabCases.ALL[name].has("play"):
		_study_play(name, times)
		return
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
		# Our side plays the tactic of the situation, or none of them; theirs none.
		teams[i].tuning.play_chance = float(i == 0 and setup.get("play", "PRESS_BACK") != "PRESS_BACK")
		teams[i].tuning.press_back_chance = float(i == 0 and setup.get("play", "") == "PRESS_BACK")
		if options.has("noplay"):
			teams[i].tuning.play_chance = 0.0
			teams[i].tuning.press_back_chance = 0.0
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
	var holder: Player = _cast[str(setup.get("holder", "A"))]
	_ball.physics.place(holder.position + holder.motion.facing * 0.48 + Vector3.UP * _ball.physics.radius)
	_ctx.possession.take(holder, _ball.physics)
	for team in teams:
		team.brain.kick_seen = _ctx.possession.kick_count
		team.brain.plays.kick_seen = _ctx.possession.kick_count
		team.brain.plays.only = str(setup.get("play", ""))
	teams[0].brain.plays.they_had = setup.get("play", "") == "COUNTER"
	teams[0].brain.plays.we_had = setup.has("holder")
	_drawn = 0
	_marks = []
	_running = {}
	_jobs = {}
	_job_list = []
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
	record["jobs"] = _job_list
	record["seed"] = number
	return record


## One game step, in the order of match.gd, with both team brains.
func _play_step(i: int, look: bool) -> void:
	for team in _ctx.teams:
		team.brain.update(DT, _ctx, _carrier)
	for p in _ctx.all_players:
		DribbleAssist.adjust(p, _ctx)
		p.reception.guide(p, _ctx, DT)
		p.move(DT, _ctx.court, _ctx.possession.holder == p)
	PlayerCollisions.resolve(_ctx)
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
	var plays: TeamPlays = _ctx.teams[0].brain.plays
	if int(plays.last_draw[2]) != _drawn:
		_drawn = plays.last_draw[2]
		if plays.last_draw[0] == plays.only:
			_mark(i, "play", null)
	for id: String in _cast:
		var p: Player = _cast[id]
		var runs := p.ai.run_left > 0.0 or p.ai.go_left > 0.0 or p.team.brain.plays.part_of(p) != TeamPlays.Part.NONE
		if runs and not _running.get(id, false):
			_mark(i, "run", p)
		_running[id] = runs
		var job := _job(p)
		if job != _jobs.get(id, ""):
			_jobs[id] = job
			_job_list.append([snappedf(i * DT, 0.01), id, job])
	var possession := _ctx.possession
	if possession.kick_count != _kicks:
		_kicks = possession.kick_count
		var kind := "through" if possession.last_through else possession.last_kick_kind
		if kind == "pass" and _ctx.ball.velocity.y > 3.0:
			kind = "lofted"
		if kind in ["pass", "through", "lofted", "shot"]:
			_mark(i, kind, possession.last_kicker, possession.pass_target)
		if _first_through.is_empty() and possession.last_through and possession.last_kicker.team.index == 0:
			var from := Vector2(_ctx.ball.position.x, _ctx.ball.position.z)
			_first_through = {"target": possession.pass_target, "from": from, "defenders": _cast["1"].team.outfield().map(
				func(p: Player) -> Vector2: return Vector2(p.position.x, p.position.z))}
		_holder = null
	if possession.holder != null and possession.holder != _holder:
		_holder = possession.holder
		_mark(i, "take", _holder)
		if not _first_through.is_empty() and not _first_through.has("end"):
			_first_through["end"] = "runner" if _holder == _first_through["target"] else \
				"teammate" if _holder.team.index == 0 else "lost"
			_first_through["between"] = _went_between(_first_through["from"], Vector2(_ctx.ball.position.x, _ctx.ball.position.z),
				_first_through["defenders"])


## The pass went between two defenders: one on each side of its way, less than 5 m from it.
static func _went_between(from: Vector2, to: Vector2, defenders: Array) -> bool:
	var way := (to - from).normalized()
	var left := false
	var right := false
	for at: Vector2 in defenders:
		var along := (at - from).dot(way)
		var aside := (at - from).dot(way.orthogonal())
		if along > 1.0 and along < from.distance_to(to) and absf(aside) < 5.0:
			left = left or aside > 0.0
			right = right or aside <= 0.0
	return left and right


## What he is doing for his side, for the labels of the page.
func _job(p: Player) -> String:
	if p.is_keeper:
		return ""
	var possession := _ctx.possession
	if possession.holder == p:
		return "ball"
	if possession.holder == null and possession.pass_target == p:
		return "receive"
	if AttackRoles.in_possession(p.team, _ctx):
		if p.ai.run_left > 0.0 or p.ai.go_left > 0.0 or p.team.brain.plays.part_of(p) != TeamPlays.Part.NONE:
			return "run"
		return ["", "support", "forward", "cover_back", "wide"][int(p.ai.attack_role)]
	if p == p.team.brain.chaser:
		return "press"
	if p == p.team.brain.cover:
		return "press" if p.team.brain.plays.press_left > 0.0 else "cover"
	return "mark" if p.ai.mark != null else "zone"


func _mark(i: int, kind: String, who: Player, to: Player = null) -> void:
	if kind == "goal" and _marks.any(func(m: Array) -> bool: return m[1] == "goal"):
		return
	_marks.append([snappedf(i * DT, 0.01), kind, _cast.find_key(who) if who != null else "", _cast.find_key(to) if to != null else "",
		snappedf(_ctx.ball.position.x, 0.01), snappedf(_ctx.ball.position.z, 0.01)])
