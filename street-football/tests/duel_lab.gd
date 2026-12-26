extends "res://tests/balance_lab.gd"
## Counts the duels of real matches (BalanceBot against the computer): how long they last, who staggers
## and falls. Same options as balance_lab.
##   godot --headless --fixed-fps 60 --path . res://tests/duel_lab.tscn -- seeds=1,2 seconds=120
## Prints the BALANCE line, with the "duel" counts in it (measures only: it checks nothing).

var _lasting := {}
var _down := {}
var _stagger := {}


func _physics_process(delta: float) -> void:
	if _match != null and not _over:
		_watch(delta)
	super(delta)


func _watch(delta: float) -> void:
	var ctx: MatchContext = _match.ctx
	for a in ctx.teams[0].players:
		for b in ctx.teams[1].players:
			var key := [a, b]
			if BodyDuel.side_by_side(a, b, ctx):
				_lasting[key] = float(_lasting.get(key, 0.0)) + delta
				_add("duel seconds", delta)
			elif _lasting.has(key):
				var t: float = _lasting[key]
				_add("duels %s" % ("0-0.3 s" if t < 0.3 else ("0.3-1 s" if t < 1.0 else "over 1 s")))
				_lasting.erase(key)
	for p in ctx.all_players:
		var side := "human" if p.team.index == 0 else "computer"
		if p.is_down() and not _down.get(p, false):
			_add("%s falls%s" % [side, "" if ctx.foul.is_empty() else " (foul)"])
		_down[p] = p.is_down()
		if p.footing.stagger_left > 0.0 and not _stagger.get(p, false):
			_add("%s staggers" % side)
		_stagger[p] = p.footing.stagger_left > 0.0
