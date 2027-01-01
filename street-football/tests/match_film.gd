extends "res://tests/balance_lab.gd"
## Films every player of a real match (BalanceBot against the computer), 30 times a second, for
## tools/motion_lab/audit.py, which looks for the moments that don't look like football.
##   godot --headless --fixed-fps 60 --path . res://tests/match_film.tscn -- out=/tmp/film.json seeds=1 seconds=45
## Same bones as tests/motion_lab.gd, plus what each player was doing ("doing", one line per frame).

const LAB := preload("res://tests/motion_lab.gd")

var _out := "user://match_film.json"
var _lab: Node = LAB.new()
var _film := {"fps": 30, "bones": [], "looks": {}, "cases": {}}
var _frame := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.substr(4)
	# Every man as he looks when he is seen: out of sight his body is worked out at one picture of three, which reads as jerks.
	Config.get_section("performance")["out_of_sight_every"] = 1
	process_priority = 100
	super()


func _start_next() -> void:
	super()
	if _match == null or _over:
		return
	var record := {"ball": [], "cast": {}, "events": []}
	for p: Player in _match.ctx.all_players:
		if p._animator.model == null:
			p.use_model_body()
		var id := "%s%d" % ["K" if p.is_keeper else "P", _match.ctx.all_players.find(p)]
		_lab._cast[id] = p
		record["cast"][id] = {"at": [], "turn": [], "hips": [], "bones": [], "doing": [], "team": p.team.index}
		p.set_meta("look", p.profile.id)
		_lab._describe(p, p.profile.id, Roster.team("concrete_kings").kit_style(p.team.index == 1, p.is_keeper), _film)
	_film["cases"]["match_%d" % _seeds[_index]] = record


func _process(_delta: float) -> void:
	if _match == null or _over:
		return
	_frame += 1
	if _frame % 2 != 0:
		return
	var record: Dictionary = _film["cases"]["match_%d" % _seeds[_index]]
	_lab._ball = _match._ball if "_ball" in _match else _match.get("ball")
	_lab._write(record)
	for id: String in _lab._cast:
		var p: Player = _lab._cast[id]
		var a := p._animator
		record["cast"][id]["doing"].append([a.action, a.clip, snappedf(a.action_time, 0.01), snappedf(a.accel, 0.1), a.has_ball,
			snappedf(a.model.stride._side_steps, 0.01), snappedf(a.model.guard, 0.01), a.model.stride._backward, a.model.stride._stop_time >= 0.0, _match.flow.state,
			snappedf(a.touch_time, 0.01), snappedf(a.brace, 0.01), snappedf(rad_to_deg(a.travel), 1.0), _job(p), snappedf(p.flat_distance_to(p.ai.spot), 0.1)])


## What the game asks of him: who the person steers, or his job with or without the ball.
func _job(p: Player) -> String:
	var ctx: MatchContext = _match.ctx
	if _match._human != null and _match._human.controlled == p:
		return "person"
	if ctx.possession.holder == p:
		return "carrier"
	if ctx.possession.pass_target == p:
		return "receiver"
	if AttackRoles.in_possession(p.team, ctx):
		if p.ai.go_left > 0.0 or p.ai.run_left > 0.0:
			return "attacking run"
		return ["free", "support", "forward", "cover behind", "wide"][p.ai.attack_role]
	var brain: TeamBrain = p.team.brain
	return "chaser" if brain.chaser == p else ("cover" if brain.cover == p else ("marker" if p.ai.mark != null else "zone"))


func _report() -> void:
	set_process(false)
	var file := FileAccess.open(_out, FileAccess.WRITE)
	file.store_string(JSON.stringify(_film))
	file.close()
	_lab._cast.clear()
	_lab.free()
	print("MATCH FILM DONE: %d frames" % (_frame / 2))
	super()
