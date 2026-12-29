extends Node
## What the man who has just passed or crossed does while the ball travels, in whole matches: which way he faces,
## where he goes and how fast, until somebody has the ball (and a second after).
##   godot --headless --fixed-fps 60 --path . res://tests/watch_pass_lab.tscn -- out=/tmp/watch.json seeds=1,2 seconds=120
## The person's side is played by BalanceBot; crosses=1: near a wall in the other half he plays balls in the air too.
## difficulty=, formation=, away=, court=50x28, try=... (ConfigTry). Read it with tools/motion_lab/watch_pass.py.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const AFTER := 60

var _out := "/tmp/watch.json"
var _seeds: Array[int] = [1]
var _seconds := 120.0
var _index := -1
var _crosses := false
var _match: Node
var _over := false
var _kicks := 0
var _time := 0.0
var _open: Array[Dictionary] = []
var _done: Array[Dictionary] = []
var _games: Array[Dictionary] = []


## BalanceBot, who also crosses: PASS or THROUGH with the finger up.
class Crosser extends BalanceBot:
	func read(attacking: bool, clearing: bool = false) -> PlayerIntent:
		var intent := super.read(attacking, clearing)
		var me := human.controlled
		if attacking and (intent.pass_held or intent.through_held or _air):
			var far := me.team.to_frac(me.position.x, ctx.court) > 0.5 and absf(me.position.z) > ctx.court.half_width * 0.45
			_air = (far or _air) and (intent.pass_held or intent.through_held)
			intent.pass_lofted = _air and intent.pass_held
			intent.through_lofted = _air and intent.through_held
		return intent
	var _air := false


func _ready() -> void:
	ConfigTry.apply(OS.get_cmdline_user_args())
	MatchSetup.difficulty = "normal"
	MatchSetup.away_team_id = "rooftop_rebels"
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out": _out = parts[1]
			"seeds": _seeds.assign(Array(parts[1].split(",")).map(func(v: String) -> int: return int(v)))
			"seconds": _seconds = float(parts[1])
			"crosses": _crosses = parts[1] == "1"
			"difficulty": MatchSetup.difficulty = parts[1]
			"away": MatchSetup.away_team_id = parts[1]
			"formation": MatchSetup.formation_id = parts[1]
			"court":
				var size := parts[1].split("x")
				ConfigTry.pitch(float(size[0]), float(size[1]))
	Engine.max_fps = 0
	SaveGame.in_memory = true
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = _seconds
	_next()


func _next() -> void:
	_index += 1
	if _index >= _seeds.size():
		var file := FileAccess.open(_out, FileAccess.WRITE)
		file.store_string(JSON.stringify({"passes": _done, "games": _games}))
		file.close()
		print("WATCH PASS LAB DONE: %d passes" % _done.size())
		get_tree().quit()
		return
	MatchSetup.test_seed = _seeds[_index]
	_over = false
	_kicks = 0
	_time = 0.0
	_match = MATCH_SCENE.instantiate()
	add_child(_match)
	_match.full_time.connect(func(_a = null, _b = null) -> void: _over = true)
	var ctx: MatchContext = _match.ctx
	var home: Team = ctx.teams[0]
	for p in home.players:
		p.motion.speed_factor = 1.0
	var human := HumanControl.new(home)
	human.select(RestartPlacer.most_attacking(home))
	var bot: BalanceBot = Crosser.new(_match._touch) if _crosses else BalanceBot.new(_match._touch)
	bot.ctx = ctx
	bot.human = human
	bot.rng.seed = _seeds[_index]
	_match._touch.visible = false
	_match.set("_input", bot)
	_match._human = human
	# The bodies are not looked at: without them a match takes a third of the time.
	for p: Player in ctx.all_players:
		if p._animator.model != null:
			p._animator.model = null
			p.set_process(false)


func _physics_process(delta: float) -> void:
	if _match == null:
		return
	var ctx: MatchContext = _match.ctx
	if _over:
		var stats: MatchStats = ctx.stats
		_games.append({"seed": _seeds[_index], "goals": _match.flow.scores.duplicate(), "shots": stats.shots, "passes": stats.passes,
			"done": stats.passes_completed, "won": stats.balls_won, "time": stats.possession_time})
		_done.append_array(_open)
		_open.clear()
		_match.queue_free()
		_match = null
		_next.call_deferred()
		return
	_time += delta
	var possession := ctx.possession
	if possession.kick_count != _kicks:
		_kicks = possession.kick_count
		var by := possession.last_kicker
		if possession.last_kick_kind == "pass" and by != null and not by.is_keeper:
			_open.append({"seed": _seeds[_index], "at": _time, "team": by.team.index, "man": ctx.all_players.find(by), "role": by.role, "sign": by.team.attack_sign,
				"target": ctx.all_players.find(possession.pass_target), "through": possession.last_through, "up": ctx.ball.velocity.y,
				"way": [ctx.ball.velocity.x, ctx.ball.velocity.z], "person": by.selected or by == _match._human.controlled, "end": -1, "how": "", "rows": []})
	for one in _open.duplicate():
		var p: Player = ctx.all_players[one["man"]]
		if one["end"] < 0:
			var how := ""
			if _match.flow.state != MatchFlow.State.PLAYING:
				how = "stop"
			elif possession.holder != null:
				how = "self" if possession.holder == p else ("mate" if possession.holder.team == p.team else "lost")
			elif possession.kick_count != _kicks_of(one):
				how = "played on"
			if not how.is_empty():
				one["end"] = one["rows"].size()
				one["how"] = how
		one["rows"].append([p.position.x, p.position.z, p.motion.velocity.x, p.motion.velocity.z, p.motion.facing.x, p.motion.facing.z,
			ctx.ball.position.x, ctx.ball.position.y, ctx.ball.position.z, int(p == _match._human.controlled), int(ctx.possession.pass_target != null), _why(p, ctx)])
		if one["end"] >= 0 and one["rows"].size() > one["end"] + AFTER or one["rows"].size() > 400:
			_done.append(one)
			_open.erase(one)


## What moves him now.
func _why(p: Player, ctx: MatchContext) -> String:
	var s := p.ai
	if p == _match._human.controlled:
		return "person"
	var job := ""
	if s.go_left > 0.0:
		job = "give and go"
	elif s.run_left > 0.0:
		job = "run in behind"
	elif (p.team.brain as TeamBrain).plays.part_of(p) != TeamPlays.Part.NONE:
		job = "tactic"
	elif s.offer_left > 0.0:
		job = "offers"
	elif not AttackRoles.in_possession(p.team, ctx):
		job = "defends"
	else:
		job = str(AiPlayerState.AttackRole.find_key(s.attack_role))
	return job + ("" if s.after_pass <= 0.0 else (" settles" if s.after_pass > Steering.num("after_pass_jog_seconds", 1.2) else " jogs"))


func _kicks_of(one: Dictionary) -> int:
	if not one.has("kick"):
		one["kick"] = _match.ctx.possession.kick_count
	return one["kick"]
