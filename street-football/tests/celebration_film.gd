extends "res://tests/match_film.gd"
## Films the first goal of a real match, from a moment before it to the kick-off, as a case of the
## motion lab page (tools/motion_lab/pack.py).
##   godot --headless --fixed-fps 60 --path . res://tests/celebration_film.tscn -- out=/tmp/knees.json seeds=2 way=celebrate_knees
## way: the celebration to film, whoever scores. The case has its name.

const BEFORE := 45
var _way := "celebrate_knees"
var _goal_at := -1
var _from := Vector3.ZERO


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("way="):
			_way = arg.substr(4)
	Config.get_section("animation")["celebrations"] = [_way]
	super()


func _process(delta: float) -> void:
	super(delta)
	if _match == null or _over or _frame % 2 != 0:
		return
	var record: Dictionary = _film["cases"]["match_%d" % _seeds[_index]]
	var last := (record["ball"] as Array).size() - 1
	if _goal_at < 0:
		if not _match._referee._goals.is_empty():
			_goal_at = last
			var scorer: Player = _match.ctx.possession.last_kicker
			record["star"] = _lab._cast.find_key(scorer)
			record["events"].append([BEFORE / 30.0, "goal"])
			print("FILM goal by %s, team %d, own %s, frame %d" % [scorer.display_name, scorer.team.index, _match._referee._goals[0]["own_goal"], last])
		return
	if _match.flow.state != MatchFlow.State.PLAYING:
		return
	# The kick-off: everybody is back in his place, the film stops just before.
	var first := maxi(0, _goal_at - BEFORE)
	record["ball"] = (record["ball"] as Array).slice(first, last)
	for id: String in record["cast"]:
		var one: Dictionary = record["cast"][id]
		one["who"] = (_lab._cast[id] as Player).profile.id
		one.erase("team")
		one.erase("doing")
		for part in ["at", "turn", "hips", "bones"]:
			one[part] = (one[part] as Array).slice(first, last)
	_film["cases"] = {_way: record}
	for p: Player in _match.ctx.all_players:
		var kit: Dictionary = p.team.data.kit_style(false, p.is_keeper)
		for part in ["shirt", "trim", "shorts", "socks"]:
			_film["looks"][p.profile.id][part] = (kit[part] as Color).to_html(false)
		_film["looks"][p.profile.id]["pattern"] = maxi(0, (Config.get_value("body", "kit_patterns", ["plain"]) as Array).find(str(kit.get("pattern", "plain"))))
	var file := FileAccess.open(_out, FileAccess.WRITE)
	file.store_string(JSON.stringify(_film))
	file.close()
	print("CELEBRATION FILM DONE: %d frames" % (record["ball"] as Array).size())
	get_tree().quit()
