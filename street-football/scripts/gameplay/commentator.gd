class_name Commentator
extends Node
## Match commentary: watches the match and decides what is worth saying (CommentaryVoice says it).
## It only reads the match and draws its own luck, so it never changes how a match plays.
## Sentences: data/commentary/<language>.json (recorded by tools/commentary/record.py).
## Numbers: data/config/commentary.json.

const LINES_DIR := "res://data/commentary/"

var voice: CommentaryVoice

var _ctx: MatchContext
var _flow: MatchFlow
var _lines: Dictionary = {}
var _rng := RandomNumberGenerator.new()
## Sentences not used yet, by group: all are heard once before one comes back.
var _unused: Dictionary = {}
## The shot on its way: {"far": bool, "chip": bool}, or empty.
var _shot: Dictionary = {}
## The last player who had the ball, and the pass that left him ("by", "through"), or empty.
var _holder: Player = null
var _pass: Dictionary = {}
var _state: MatchFlow.State = MatchFlow.State.PLAYING
var _goals_by: Dictionary = {}
var _length: float = 0.0
var _clock_said: Array[String] = []
var _quiet_wait: float = 0.0


func _init(ctx: MatchContext, flow: MatchFlow) -> void:
	_ctx = ctx
	_flow = flow
	if MatchSetup.test_seed != 0:
		_rng.seed = MatchSetup.test_seed
	var language := str(Config.get_value("commentary", "language", "en"))
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LINES_DIR + language + ".json"))
	if typeof(parsed) == TYPE_DICTIONARY:
		_lines = (parsed as Dictionary).get("lines", {})
	else:
		push_error("Commentator: cannot read the '%s' sentences" % language)
	voice = CommentaryVoice.new(language)
	add_child(voice)


## Before the first kick-off: who plays whom.
func open() -> void:
	_length = _flow.time_left
	_quiet_wait = _n("quiet_min_seconds", 3.5)
	_say("open", [_line("open"), _crew(0), _line("against"), _crew(1)])


## Every step of the match, before its events are cleared.
func update(delta: float) -> void:
	voice.update(delta)
	var before := _state
	_state = _flow.state
	if _state == MatchFlow.State.STOPPED and before == MatchFlow.State.PLAYING:
		_on_stop()
	elif _state == MatchFlow.State.PLAYING:
		if before == MatchFlow.State.STOPPED:
			_on_play_again()
		for event in _ctx.events:
			_on_event(event)
		_watch_ball()
		_watch_clock()
		if voice.silence > _quiet_wait:
			_fill_silence()


func on_goal(side: int) -> void:
	var kicker := _ctx.possession.last_kicker
	var shot := _shot
	_shot = {}
	_pass = {}
	if kicker == null or kicker.team.index != side:
		_say("goal", [_line("own_goal"), _score(), _leader()])
		return
	var id := _id(kicker)
	_goals_by[id] = int(_goals_by.get(id, 0)) + 1
	_say("goal", [_line("goal"), "name_%s_loud" % id, _line(_goal_story(side, int(_goals_by[id]), shot)), _score(), _leader()])


func on_full_time(_home: int, _away: int) -> void:
	_say("full_time", [_line("full_time"), _score(), _leader()])


## Replacements made together (MatchBench.apply): one remark names the first ones, so that they do not
## push each other out.
func on_replacements(changes: Array[Dictionary]) -> void:
	var clips: Array[String] = []
	for change in changes.slice(0, int(_n("replacements_named", 2.0))):
		var on: PlayerProfile = change["in_profile"]
		var off: PlayerProfile = change["out_profile"]
		clips.append_array([_line("sub_on"), "name_" + on.id, _line("sub_off"), "name_" + off.id])
	if not clips.is_empty():
		_say("replacement", clips)


## What this goal means, or how it was scored.
func _goal_story(side: int, his_goals: int, shot: Dictionary) -> String:
	var ours := _flow.scores[side]
	var theirs := _flow.scores[1 - side]
	if _flow.time_left <= _n("goal_late_seconds", 25.0) and (ours == theirs or ours == theirs + 1):
		return "goal_late"
	if his_goals == 3:
		return "goal_three"
	if _rng.randf() < _n("goal_quality_chance", 0.4):
		if bool(shot.get("chip", false)):
			return "goal_chip"
		return "goal_far" if bool(shot.get("far", false)) else "goal_any"
	if ours + theirs == 1:
		return "goal_first"
	if ours == theirs:
		return "goal_level"
	if ours == theirs + 1:
		return "goal_lead"
	if his_goals == 2:
		return "goal_two"
	return "goal_back" if ours < theirs else "goal_more"


func _on_event(event: Dictionary) -> void:
	match str(event["kind"]):
		"shot":
			_on_shot(_ctx.possession.last_kicker)
		"save":
			_shot = {}
			_say("save", [_line("big_save" if float(event["strength"]) >= _n("big_save_speed", 17.0) else "save")])
		"post":
			if not _shot.is_empty():
				_say("post", [_line("post")])
		"wall":
			# On a court with walls, a missed shot hits the wall behind the goal.
			if absf(_ctx.ball.position.x) > _ctx.court.half_length - 0.5:
				_missed()
		"tackle_won":
			_say("tackle", [_line("tackle")])
		"shoulder_won":
			_say("tackle", [_line("strong")])
		"skill":
			_say("skill", [_line("skill_lost" if str(event["label"]) == "SKILL_FAILED" else "skill")])


func _on_shot(shooter: Player) -> void:
	if shooter == null:
		return
	var goal := Vector3(shooter.team.target_goal_x(_ctx.court), 0.0, 0.0)
	var far := shooter.flat_distance_to(goal) >= _n("far_shot_distance", 13.0)
	_shot = {"far": far, "chip": _ctx.possession.last_shot_type == "chip"}
	if far:
		_say("shot", [_line("far_shot")])
	elif _rng.randf() < _n("shot_name_chance", 0.55):
		_say("shot", ["name_%s_loud" % _id(shooter), _line("name_shot")])
	else:
		_say("shot", [_line("shot")])


func _missed() -> void:
	if _shot.is_empty():
		return
	_shot = {}
	var at := _ctx.ball.position
	_say("miss", [_line("over" if at.y > _ctx.court.goal_height and absf(at.z) < _ctx.court.half_goal_width else "wide")])


## The referee stopped the match (goals have their own call).
func _on_stop() -> void:
	if not _ctx.foul.is_empty():
		_say("foul", [_line("hurt" if bool(_ctx.foul["hurt"]) else "foul")])
	else:
		var plan: Dictionary = _flow.pending.get("plan", {})
		match str(plan.get("key", "")):
			"MSG_CORNER":
				_say("corner", [_line("corner")])
			"MSG_KICK_IN":
				_say("kick_in", [_line("kick_in")])
			"MSG_GOAL_KICK":
				_missed()
	_shot = {}
	_pass = {}


func _on_play_again() -> void:
	_holder = _ctx.possession.holder
	if _holder == null and _ctx.possession.last_touch_team == -1:
		_say("restart", [_line("restart")])


## Names the player who takes the ball, praises a through pass, notices a pass cut out.
func _watch_ball() -> void:
	var possession := _ctx.possession
	var now := possession.holder
	if now == null:
		if possession.last_kick_kind == "pass" and possession.last_kicker != null:
			_pass = {"by": possession.last_kicker, "through": possession.last_through}
		return
	if now == _holder:
		return
	var came := _pass
	_holder = now
	_pass = {}
	_shot = {}
	if now.is_keeper:
		return
	if not came.is_empty():
		var by: Player = came["by"]
		if by.team != now.team:
			if _say("cut_out", [_line("cut_out")]):
				return
		elif by != now and bool(came["through"]) and _say("through", [_line("through")]):
			return
	var goal := Vector3(now.team.target_goal_x(_ctx.court), 0.0, 0.0)
	if now.flat_distance_to(goal) < _n("danger_distance", 9.0):
		var remark: Array[String] = [_line("danger")]
		if _rng.randf() < _n("danger_name_chance", 0.5):
			remark.push_front("name_" + _id(now))
		if _say("danger", remark):
			return
	_say("name", ["name_" + _id(now)])


func _watch_clock() -> void:
	for moment: Array in [["last_minute", "last_minute_seconds", 60.0], ["last_seconds", "last_seconds", 12.0]]:
		var at := _n(moment[1], moment[2])
		if _flow.time_left <= at and _length > at * 1.5 and not _clock_said.has(moment[0]):
			_clock_said.append(moment[0])
			_say(moment[0], [_line(moment[0])])


func _fill_silence() -> void:
	_quiet_wait = _rng.randf_range(_n("quiet_min_seconds", 3.5), _n("quiet_max_seconds", 7.0))
	var group := "quiet"
	if _length - _flow.time_left > _n("score_talk_after_seconds", 35.0) and _rng.randf() < _n("score_talk_chance", 0.35):
		var gap := absi(_flow.scores[0] - _flow.scores[1])
		if gap == 0:
			group = "quiet_nil" if _flow.scores[0] == 0 else "quiet_level"
		else:
			group = "quiet_close" if gap == 1 else "quiet_wide"
	_say("quiet", [_line(group)])


## False when he keeps quiet (chance, said a moment ago, or busy with something better).
func _say(topic: String, clips: Array[String]) -> bool:
	if _rng.randf() >= CommentaryVoice.topic_number(topic, "chance"):
		return false
	return voice.say(topic, clips)


## One recorded sentence of a group.
func _line(group: String) -> String:
	var left: Array = _unused.get(group, [])
	if left.is_empty():
		left = range(((_lines.get(group, {}) as Dictionary).get("say", []) as Array).size())
		if left.is_empty():
			return ""
		_unused[group] = left
	return "%s_%d" % [group, left.pop_at(_rng.randi_range(0, left.size() - 1))]


func _score() -> String:
	return "score_%d_%d" % [maxi(_flow.scores[0], _flow.scores[1]), mini(_flow.scores[0], _flow.scores[1])]


## The crew in front, "" when level or when the score is too high to be recorded.
func _leader() -> String:
	if _flow.scores[0] == _flow.scores[1] or not voice.has_clip(_score()):
		return ""
	return _crew(0 if _flow.scores[0] > _flow.scores[1] else 1)


func _crew(side: int) -> String:
	var team := _ctx.teams[side]
	return "crew_" + team.data.id if team.data != null else ""


static func _id(player: Player) -> String:
	return player.profile.id if player.profile != null else ""


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("commentary", key, fallback))
