extends "res://tests/tactics_lab.gd"
## Play without the ball while a person keeps it: the carrier of the tactics lab jogs up the court
## with the ball for a few seconds and never passes (nobody may tackle him), from the same starts
## each time. Shows whether his teammates come to offer a pass, and how near the defenders stay.
##   godot --headless --path . res://tests/offer_lab.tscn -- times=20 [mates=teammates] [against=normal]
## Prints "OFFER ..." lines (measures only: it checks nothing).

const STARTS: Array[String] = ["switch_play", "defend_block", "one_two", "overlap"]
const PACE := 0.35

var _moves := MovesWatch.new()


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		if parts.size() == 2:
			options[parts[0]] = parts[1]
	var times := int(options.get("times", 20))
	for name in STARTS:
		_moves = MovesWatch.new()
		for number in range(times):
			_moves.next_match()
			_run(name, number + 1, JITTER, {})
		_moves.report("OFFER %s" % name)
	get_tree().quit()


func _play_step(i: int, look: bool) -> void:
	var me: Player = _cast["A"]
	if i == 0:
		_ctx.teams[0].tuning = AiTuning.for_difficulty(str(options.get("mates", "teammates")))
		_ctx.teams[1].tuning = AiTuning.for_difficulty(str(options.get("against", "normal")))
		for team in _ctx.teams:
			team.tuning.steal_wait = INF
			for p in team.players:
				p.motion.speed_factor = team.tuning.speed_factor
	if _ctx.possession.holder == me:
		me.intent = PlayerIntent.new()
		me.intent.move = Vector3.RIGHT.rotated(Vector3.UP, sin(i * DT * 1.5) * 0.8) * PACE
		_moves.watch(_ctx, i > 30, DT)
	_carrier = me
	super(i, look)
