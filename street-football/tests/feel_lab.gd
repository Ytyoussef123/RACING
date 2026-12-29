extends Node
## Writes where everybody is in whole matches, 30 times a second, to measure how the play feels (speeds, starts,
## turns, reactions, spacing) outside the game, the same way as in a film of another game.
##   godot --headless --fixed-fps 60 --path . res://tests/feel_lab.tscn -- out=/tmp/feel seeds=1,2 seconds=180
## The person's side is played by BalanceBot (bot=runner, bot=holder: RunnerBot, who runs with the ball or keeps it). Options: difficulty=, formation=, away=, court=50x28 (ConfigTry), try=... (ConfigTry).
## One file a match: <out>/<seed>.csv. First line: court length, court width, then team:keeper of each man.
## Then: time, state, holder, controlled, kicks, kind of the last kick, ball x y z, x z facing of each man, and what each one does (_letter).

const MATCH_SCENE := preload("res://scenes/match/match.tscn")

var _out := "/tmp/feel"
var _seeds: Array[int] = [1]
var _seconds := 180.0
var _difficulty := "normal"
var _away := "rooftop_rebels"
var _bot := ""
var _match: Node
var _index := -1
var _file: FileAccess
var _time := 0.0
var _tick := 0
var _over := false
## Who stands within 1.5 m of the man with the ball, and doing what ("FEEL WHY": share of the time he has it).
var _why := {}
## By job: how often, how often under 2 m/s, how often over 4.5 m/s, and the way he still has to his spot ("FEEL PACE").
var _pace := {}
## Who else is within 4 m of the man with the ball, by job ("FEEL CROWD": men on average).
var _crowd := {}


func _ready() -> void:
	ConfigTry.apply(OS.get_cmdline_user_args())
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"out": _out = parts[1]
			"seeds": _seeds.assign(Array(parts[1].split(",")).map(func(v: String) -> int: return int(v)))
			"seconds": _seconds = float(parts[1])
			"difficulty": _difficulty = parts[1]
			"away": _away = parts[1]
			"formation": MatchSetup.formation_id = parts[1]
			"bot": _bot = parts[1]
			"court":
				var size := parts[1].split("x")
				ConfigTry.pitch(float(size[0]), float(size[1]))
	DirAccess.make_dir_recursive_absolute(_out)
	Engine.max_fps = 0
	SaveGame.in_memory = true
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = _seconds
	MatchSetup.difficulty = _difficulty
	MatchSetup.away_team_id = _away
	_next()


func _next() -> void:
	_index += 1
	if _index >= _seeds.size():
		print("FEEL WHY ", JSON.stringify(_why))
		print("FEEL PACE ", JSON.stringify(_pace))
		print("FEEL CROWD ", JSON.stringify(_crowd))
		print("FEEL DONE")
		get_tree().quit()
		return
	MatchSetup.test_seed = _seeds[_index]
	_over = false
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
	var bot: BalanceBot = BalanceBot.new(_match._touch) if _bot.is_empty() else RunnerBot.new(_match._touch)
	if bot is RunnerBot:
		(bot as RunnerBot).holds = _bot == "holder"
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
	_file = FileAccess.open("%s/%d.csv" % [_out, _seeds[_index]], FileAccess.WRITE)
	var head := ["%.1f" % ctx.court.length, "%.1f" % ctx.court.width]
	for p in ctx.all_players:
		head.append("%d:%d" % [p.team.index, int(p.is_keeper)])
	_file.store_line(",".join(head))


func _physics_process(delta: float) -> void:
	if _match == null:
		return
	if _over:
		_file.close()
		var stats: MatchStats = _match.ctx.stats
		print("FEEL %d: %s" % [_seeds[_index], str(_match.flow.scores)])
		print("FEEL STATS ", JSON.stringify({"goals": _match.flow.scores, "shots": stats.shots, "saves": stats.saves,
			"passes done": stats.passes_completed, "balls won": stats.balls_won, "fouls": stats.fouls, "seconds with the ball": stats.possession_time}))
		_match.queue_free()
		_match = null
		_next.call_deferred()
		return
	_time += delta
	_tick += 1
	if _tick % 2 != 0:
		return
	var ctx: MatchContext = _match.ctx
	var line := ["%.3f" % _time, str(int(_match.flow.state)), str(ctx.all_players.find(ctx.possession.holder)),
		str(ctx.all_players.find(_match._human.controlled)), str(ctx.possession.kick_count), str(ctx.possession.last_kick_kind),
		"%.3f" % ctx.ball.position.x, "%.3f" % ctx.ball.position.y, "%.3f" % ctx.ball.position.z]
	for p in ctx.all_players:
		line.append("%.3f" % p.position.x)
		line.append("%.3f" % p.position.z)
		line.append("%.3f" % atan2(p.motion.facing.x, p.motion.facing.z))
	line.append("".join(ctx.all_players.map(_letter)))
	_file.store_line(",".join(line))
	if _match.flow.state == MatchFlow.State.PLAYING:
		_count_near(ctx)
		_count_pace(ctx)


## What he does without the ball, in one letter: P presses, C covers, M marks, H the person's player, the zones 1 to 5.
func _letter(p: Player) -> String:
	var brain: TeamBrain = p.team.brain
	if p == _match._human.controlled:
		return "H"
	if p == brain.chaser:
		return "P"
	if brain.get("zone") != null and brain.zone.on:
		return str(int(brain.zone.jobs.get(p, 0)))
	return "C" if p == brain.cover else ("M" if p.ai.mark != null else "-")


## The nearest opponent of the man with the ball, when he is within 1.5 m: his job, by the side with the ball.
func _count_near(ctx: MatchContext) -> void:
	var holder := ctx.possession.holder
	if holder == null or holder.is_keeper:
		return
	var side := "person " if holder.team.index == 0 else "computer "
	_why[side + "all"] = int(_why.get(side + "all", 0)) + 1
	var near: Player = null
	for p in holder.team.opponent.outfield():
		if near == null or p.flat_distance_to(holder.position) < near.flat_distance_to(holder.position):
			near = p
	if near.flat_distance_to(holder.position) >= 1.5:
		return
	var brain: TeamBrain = near.team.brain
	var job := "other"
	if near == _match._human.controlled:
		job = "bot"
	elif brain.plays.press_left > 0.0:
		job = "press back"
	elif near == brain.chaser:
		if BodyDuel.beside(near, holder) != Vector3.ZERO:
			job = "shoulder"
		elif near.ai.contain_go > 0.0:
			job = "goes in"
		elif Containment._must_go(near, holder, ctx):
			job = "goal or loose"
		else:
			job = "contains"
	elif near.ai.mark != null:
		job = "marks him" if near.ai.mark == holder else "marks another"
	elif near == brain.cover:
		job = "covers"
	_why[side + job] = int(_why.get(side + job, 0)) + 1


func _count_pace(ctx: MatchContext) -> void:
	if ctx.possession.holder != null and not ctx.possession.holder.is_keeper:
		_crowd["all"] = int(_crowd.get("all", 0)) + 1
	for p in ctx.all_players:
		if p.is_keeper:
			continue
		var brain: TeamBrain = p.team.brain
		var s := p.ai
		var job := "slot"
		if p == _match._human.controlled:
			job = "bot"
		elif ctx.possession.holder == p:
			job = "ball"
		elif ctx.possession.pass_target == p:
			job = "receives"
		elif AttackRoles.in_possession(p.team, ctx):
			if s.go_left > 0.0:
				job = "+go"
			elif s.run_left > 0.0:
				job = "+run"
			elif brain.plays.part_of(p) != TeamPlays.Part.NONE:
				job = "+play"
			elif s.offer_left > 0.0:
				job = "+offer"
			else:
				job = "+" + str(AiPlayerState.AttackRole.find_key(s.attack_role))
		elif brain.plays.press_left > 0.0:
			job = "press back"
		elif p == brain.chaser:
			job = "chaser"
		elif brain.get("zone") != null and brain.zone.on:
			job = "zone " + str(brain.zone.jobs.get(p, 0))
		elif p == brain.far_guard:
			job = "far guard"
		elif p == brain.cover:
			job = "cover"
		elif s.mark != null:
			job = "marks"
		var holder := ctx.possession.holder
		if holder != null and not holder.is_keeper and holder != p and p.flat_distance_to(holder.position) < 4.0:
			var who := ("mate " if p.team == holder.team else "opponent ") + job
			_crowd[who] = int(_crowd.get(who, 0)) + 1
		var one: Array = _pace.get(job, [0, 0, 0, 0.0])
		var speed := Steering.flat(p.motion.velocity).length()
		one[0] += 1
		one[1] += int(speed < 2.0)
		one[2] += int(speed > 4.5)
		one[3] += p.flat_distance_to(s.spot) if s.has_spot else 0.0
		_pace[job] = one
