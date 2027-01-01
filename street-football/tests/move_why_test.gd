extends "res://tests/balance_lab.gd"
## Headless check that no man changes what he does without a reason: whole matches (BalanceBot against the computer), every man
## watched at every step (MoveWatch). Prints the changes that have none, and "WHY TESTS DONE: N failure(s)".
##   godot --headless --fixed-fps 60 --path . res://tests/move_why_test.tscn -- seeds=1,2 seconds=90

## He did something else for less than this between two times of the same movement: he only twitched (s).
const TWITCH := 0.12

var _watches: Array[MoveWatch] = []
var _changes := 0
var _ways := 0
var _none := 0
var _twitches := 0
var _kinds: Dictionary = {}
var _short: Dictionary = {}
## Changes between two ways of going that the table (moves.json) does not allow.
var _not_allowed: Dictionary = {}


func _ready() -> void:
	Config.get_section("performance")["out_of_sight_every"] = 1
	process_priority = 100
	super()


func _start_next() -> void:
	_sum_up()
	super()
	if _match == null or _over:
		return
	for p: Player in _match.ctx.all_players:
		if p._animator.model == null:
			p.use_model_body()
		_watches.append(MoveWatch.new(p))


func _process(delta: float) -> void:
	if _match == null or _over:
		return
	for watch in _watches:
		watch.see(_match.ctx, delta)
		var driver := watch.man._animator._driver
		if driver == null:
			continue
		var going := driver._going
		if going.since == 0.0 and not going.before.is_empty():
			_ways += 1
			if not ((Config.get_value("moves", "ways", {})[going.before] as Dictionary)["next"] as Array).has(going.now):
				var pair := "%s -> %s" % [going.before, going.now]
				_not_allowed[pair] = int(_not_allowed.get(pair, 0)) + 1


func _sum_up() -> void:
	for watch in _watches:
		for k in range(watch.changes.size()):
			var change := watch.changes[k]
			_changes += 1
			if str(change["why"]).is_empty():
				_none += 1
				var kind := "%s -> %s" % [change["from"], change["to"]]
				_kinds[kind] = int(_kinds.get(kind, 0)) + 1
				print("  no reason: %s at step %d, %s" % [kind, change["step"], change["knew"]])
			if k > 0 and change["lasted"] < TWITCH and watch.changes[k - 1]["from"] == change["to"]:
				_twitches += 1
				var which := "%s in %s" % [change["from"], change["to"]]
				_short[which] = int(_short.get(which, 0)) + 1
	_watches.clear()


func _report() -> void:
	_sum_up()
	set_process(false)
	print("WHY %d changes, %d without a reason: %s" % [_changes, _none, _sorted(_kinds)])
	print("WHY %d twitches shorter than %.2f s: %s" % [_twitches, TWITCH, _sorted(_short)])
	var failures := 0 if _changes > 200 and _none == 0 else 1
	print("TEST %s no_change_without_a_reason" % ["PASS" if failures == 0 else "FAIL"])
	print("WHY %d changes of the way he goes, not in the table: %s" % [_ways, _sorted(_not_allowed)])
	print("TEST %s every_change_is_in_the_table" % ["PASS" if _not_allowed.is_empty() and _ways > 200 else "FAIL"])
	failures += 0 if _not_allowed.is_empty() and _ways > 200 else 1
	print("WHY TESTS DONE: %d failure(s)" % failures)
	get_tree().quit(failures)


func _sorted(kinds: Dictionary) -> String:
	var names := kinds.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return kinds[a] > kinds[b])
	return ", ".join(names.map(func(n: String) -> String: return "%s x%d" % [n, kinds[n]]))
