class_name MatchBench
extends RefCounted
## Replacements during the match, for the crew that has a bench (My Crew): who is on the bench, and
## the changes the person has asked for. A replacement takes the exact place of the man he
## replaces: the same Player node gets another identity (Player.become), so the ball, the jobs and the
## person's control go on. No limit, and who went off can come back, as tired as he was minus his rest.
## The crew saved in My Crew does not change.

var team: Team
## Signed players who are not on the court now.
var waiting: Array[String] = []
## Player id -> shirt number, the same for the whole match.
var _numbers: Dictionary = {}
## Player id -> {"energy", "injury"} of those who went off (the others are fresh).
var _states: Dictionary = {}
## The five asked for, in the order of team.players; empty when there is nothing to change.
var _planned: Array[String] = []


func _init(home: Team) -> void:
	team = home
	if team.data == null or team.data.id != SaveGame.MY_CREW_ID:
		return
	var number := 0
	for p in team.players:
		_numbers[p.profile.id] = p.number
		number = maxi(number, p.number)
	for player_id in SaveGame.bench():
		number += 1
		_numbers[player_id] = number
		waiting.append(player_id)


func has_players() -> bool:
	return not waiting.is_empty()


## The ids on the court, in the order of team.players: as asked for, or as they are.
func lineup() -> Array[String]:
	if not _planned.is_empty():
		return _planned.duplicate()
	return on_court()


func on_court() -> Array[String]:
	var ids: Array[String] = []
	for p in team.players:
		ids.append(p.profile.id)
	return ids


## How fresh a player is (0..1), on the court or on the bench.
func energy_of(player_id: String) -> float:
	for p in team.players:
		if p.profile.id == player_id:
			return p.energy
	return float((_states.get(player_id, {}) as Dictionary).get("energy", 1.0))


func plan(ids: Array[String]) -> void:
	_planned = ids.duplicate()


## Makes the changes asked for. Returns [{"in", "out", "in_profile", "out_profile"}]: the names, and who they
## are (the Player object is the same before and after).
func apply() -> Array[Dictionary]:
	var changes: Array[Dictionary] = []
	for i in range(_planned.size()):
		var p := team.players[i]
		var id := _planned[i]
		if id == p.profile.id or not waiting.has(id):
			continue
		var out := p.profile
		_states[out.id] = {"energy": p.energy, "injury": p.injury_left}
		waiting[waiting.find(id)] = out.id
		var state: Dictionary = _states.get(id, {})
		p.become(Roster.player(id), int(_numbers[id]), _body_of(id))
		p.energy = float(state.get("energy", 1.0))
		p.injury_left = float(state.get("injury", 0.0))
		TeamFactory.dress(team, p, false)
		changes.append({"in": p.display_name, "out": out.short_name, "in_profile": p.profile, "out_profile": out})
	_planned.clear()
	return changes


## Those on the bench get their breath back, as a player who stands still.
func rest(delta: float) -> void:
	var recover := StatEffects.num("energy_recover_per_second", 0.04) * StatEffects.num("walk_recover_mult", 1.6)
	for player_id in waiting:
		if _states.has(player_id):
			var state: Dictionary = _states[player_id]
			state["energy"] = minf(1.0, float(state["energy"]) + recover * delta)
			state["injury"] = maxf(0.0, float(state["injury"]) - delta)


## His own man or the home team's body: never the man of somebody who has just gone off, which
## Player.model_scene could give him by role.
static func _body_of(player_id: String) -> String:
	var own := BodyDress.home_man(player_id)
	return own if not own.is_empty() else str(Config.get_value("body", "home_body", ""))
