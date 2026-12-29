extends Node
## Checks the match commentary: every sentence and name is recorded, important remarks cut the others,
## the call of a goal fits before the kick-off, and commentary never changes how a match plays.
##   godot --headless --path . res://tests/commentary_test.tscn
## Add -- log=1 to print what he says in a match, with the time.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0

var _failures := 0


func _ready() -> void:
	var switches := [Settings.sound_on, Settings.commentary_on]
	Settings.sound_on = true
	Settings.commentary_on = true
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = 60.0
	MatchSetup.test_seed = 3
	_test_recordings()
	_test_voice()
	_test_calls()
	_test_same_match()
	Settings.sound_on = switches[0]
	Settings.commentary_on = switches[1]
	print("COMMENTARY TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test_recordings() -> void:
	var voice := CommentaryVoice.new("en")
	var script: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/commentary/en.json"))
	var missing: Array[String] = []
	for group: String in script["lines"]:
		for i in range((script["lines"][group]["say"] as Array).size()):
			_need(voice, "%s_%d" % [group, i], missing)
	for team_id in Roster.home_team_ids():
		_need(voice, "crew_" + team_id, missing)
	for file in DirAccess.get_files_at("res://data/players"):
		_need(voice, "name_" + file.get_basename(), missing)
		_need(voice, "name_%s_loud" % file.get_basename(), missing)
	for a in range((script["numbers"] as Array).size()):
		for b in range(a + 1):
			_need(voice, "score_%d_%d" % [a, b], missing)
	_check("every sentence, player, crew and score is recorded", missing.is_empty(), str(missing))
	voice.free()


func _need(voice: CommentaryVoice, clip: String, missing: Array[String]) -> void:
	if not voice.has_clip(clip):
		missing.append(clip)


func _test_voice() -> void:
	var voice := CommentaryVoice.new("en")
	add_child(voice)
	_check("speaks", voice.say("quiet", ["quiet_0"]) and voice.current["topic"] == "quiet", "")
	_check("a name does not interrupt a goal", _after("goal", ["goal_0", "score_1_0"], "name", ["name_rayan_ouaddi"], voice) == "goal", "")
	_check("a goal cuts a quiet remark", _after("quiet", ["quiet_nil_0"], "goal", ["goal_0"], voice) == "goal", "")
	_check("a save waits for the end of a word at most", _after("shot", ["shot_0"], "save", ["save_0"], voice) == "save", "")
	Settings.commentary_on = false
	voice.current = {}
	_check("silent when switched off", not voice.say("goal", ["goal_0"]), "")
	Settings.commentary_on = true
	_check("a clip that does not exist is skipped", not voice.say("goal", ["", "nothing"]), "")
	voice.free()
	_check("the other sounds are loud again after the match", Sfx.duck_db == 0.0, "")


## The topic being said half a second after `second` came during `first`.
func _after(first: String, clips: Array[String], second: String, other: Array[String], voice: CommentaryVoice) -> String:
	voice.current = {}
	voice.say(first, clips)
	voice.update(DT)
	voice.say(second, other)
	for i in range(30):
		voice.update(DT)
	return str(voice.current.get("topic", ""))


func _test_calls() -> void:
	var game := _open_match()
	var talk: Commentator = game._commentator
	var ctx: MatchContext = game.ctx
	_check("the match opens with the two crews", talk.voice.current.get("topic", "") == "open", "")
	var longest := 0.0
	for i in range(40):
		talk.voice.current = {}
		game.flow.scores.assign([1 + i % 6, i % 4])
		ctx.possession.last_kicker = ctx.teams[0].players[1 + i % 4]
		talk.on_goal(0)
		longest = maxf(longest, _said_in(talk.voice))
	_check("a goal is told before the kick-off", longest < 6.4, "%.1f s" % longest)
	longest = 0.0
	for i in range(12):
		talk.voice.current = {}
		game.flow.scores.assign([i % 5, i % 3])
		talk.on_full_time(0, 0)
		longest = maxf(longest, _said_in(talk.voice))
	_check("the end is told before the results page", longest < float(Config.get_value("match", "full_time_message_seconds", 4.0)), "%.1f s" % longest)
	talk.voice.current = {}
	var changes: Array[Dictionary] = []
	for i in [1, 3]:
		changes.append({"in_profile": ctx.teams[0].players[i].profile, "out_profile": ctx.teams[0].players[i + 1].profile})
	talk.on_replacements([changes[0]])
	_check("a replacement names both players", (talk.voice.current["clips"] as Array).size() == 3, str(talk.voice.current))
	talk.voice.current = {}
	talk.on_replacements(changes)
	_check("two replacements at once are both told", (talk.voice.current["clips"] as Array).size() == 7, str(talk.voice.current))
	game.free()


func _said_in(voice: CommentaryVoice) -> float:
	var seconds := 0.0
	while not voice.current.is_empty():
		voice.update(DT)
		seconds += DT
	return seconds


## The same match with and without commentary goes the same way, step by step. Several matches: in one, nothing may
## happen that would tell them apart (a kick that waits for his stride).
func _test_same_match() -> void:
	for number: int in [3, 6]:
		MatchSetup.test_seed = number
		var talking := _play(true)
		var silent := _play(false)
		_check("match %d: he talks, but not all the time" % number, talking["said"] > 10 and talking["share"] > 0.25 and talking["share"] < 0.8,
			"%d clips, %.0f%% of the time" % [talking["said"], 100.0 * talking["share"]])
		_check("match %d: not a word when switched off" % number, silent["said"] == 0, "%d" % silent["said"])
		_check("match %d: commentary does not change the match" % number, talking["end"] == silent["end"], str([talking["end"], silent["end"]]))
		var parts := -1
		for i in range(mini(talking["way"].size(), silent["way"].size())):
			if talking["way"][i] != silent["way"][i]:
				parts = i
				break
		_check("match %d: nor any moment of it" % number, parts < 0 and talking["way"].size() == silent["way"].size(),
			"the same all along" if parts < 0 else "they part at %.2f s" % (parts * DT))
	Settings.commentary_on = true


## Plays the match to its end, with commentary or without: how it ended, where the ball was at each step, what he said.
func _play(on: bool) -> Dictionary:
	Settings.commentary_on = on
	seed(1)
	var game := _open_match()
	var way := PackedVector3Array()
	var last := ""
	var said := 0
	var spoke := 0.0
	while game.flow.state != MatchFlow.State.FULL_TIME and way.size() < 60 * 100:
		game._physics_process(DT)
		way.append(game.ctx.ball.position)
		var voice: CommentaryVoice = game._commentator.voice
		var now: String = "" if voice.current.is_empty() else voice.stream.resource_path.get_file().get_basename()
		if not now.is_empty():
			spoke += DT
		if now != last:
			last = now
			if not now.is_empty():
				said += 1
				if OS.get_cmdline_user_args().has("log=1"):
					print("SAYS %5.1f %s" % [way.size() * DT, now])
	var end := "%s %s %s %d" % [game.flow.scores, game.ctx.ball.position, game.ctx.stats.summary(0), way.size()]
	game.free()
	return {"end": end, "way": way, "said": said, "share": spoke / (way.size() * DT)}


func _open_match() -> Node:
	var game: Node = MATCH_SCENE.instantiate()
	add_child(game)
	game.process_mode = Node.PROCESS_MODE_DISABLED
	return game


func _check(what: String, ok: bool, detail: String) -> void:
	print("TEST %s: %s%s" % ["PASS" if ok else "FAIL", what, "" if detail.is_empty() else " (%s)" % detail])
	if not ok:
		_failures += 1
