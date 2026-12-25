class_name PlaysWatch
extends RefCounted
## Counts what comes of the tactics played together (TeamPlays) in the match simulation: each time
## one was on, whether it was played or not, then in the next seconds a shot, or the ball won
## back (after losing it). The ones not played show what happens without it.

const SECONDS := 8.0
const BACK_SECONDS := 4.0

var _open: Array = []
var _sums: Dictionary = {}
var _draws := {}


func watch(ctx: MatchContext, now: float) -> void:
	for team in ctx.teams:
		if team.brain == null:
			continue
		var draw: Array = team.brain.plays.last_draw
		if int(draw[2]) != int(_draws.get(team.index, 0)):
			_draws[team.index] = draw[2]
			_open.append({"key": "%s %s" % [draw[0], "played" if draw[1] else "not played"], "team": team, "at": now,
				"shots": ctx.stats.shots[team.index], "back": false, "lost": false})
	for k in range(_open.size() - 1, -1, -1):
		var one: Dictionary = _open[k]
		var team: Team = one["team"]
		var holder := ctx.possession.holder
		if holder != null and holder.team == team and now - float(one["at"]) < BACK_SECONDS:
			one["back"] = true
		if holder != null and holder.team != team and now - float(one["at"]) < BACK_SECONDS:
			one["lost"] = true
		if now - float(one["at"]) > SECONDS:
			var sum: Array = _sums.get_or_add(one["key"], [0, 0, 0, 0])
			sum[0] += 1
			sum[1] += int(ctx.stats.shots[team.index] > int(one["shots"]))
			sum[2] += int(one["back"])
			sum[3] += int(one["lost"])
			_open.remove_at(k)


## A new match: the counters of the brains start again.
func next_match() -> void:
	_open.clear()
	_draws.clear()


func report() -> void:
	var keys := _sums.keys()
	keys.sort()
	for key: String in keys:
		var sum: Array = _sums[key]
		print("MATCH PLAYS %s: %d times, a shot within %d s %d, ours within %d s %d, theirs %d" % [key, sum[0], int(SECONDS), sum[1], int(BACK_SECONDS), sum[2], sum[3]])
