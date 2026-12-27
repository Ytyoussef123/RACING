extends Node
## How hard a match is for a person: BalanceBot plays the human's side (switching, receive assist
## and PRESS as on the phone) against the computer, and the lab counts how the ball is lost.
##   godot --headless --fixed-fps 60 --path street-football res://tests/balance_lab.tscn -- seeds=1,2 difficulty=normal
## Options: formation=1-2-1 (the human's side), sheet=0/1/2 (team sheets: none, human's side, both).
## With them it also counts the shape of the human's side ("shape ..." keys, seconds).
## Prints "BALANCE ..." lines (measures only: it checks nothing).

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
var _seconds := 180.0

var _seeds: Array[int] = [1, 2, 3]
var _difficulty := "normal"
var _away := "rooftop_rebels"
var _match: Node
var _index := -1
var _over := false
var _count := {}
var _holder: Player = null
var _held := 0.0
var _won := [0, 0]
var _kick := -1
## The pass on its way: {"by", "side", "clear"}, or empty.
var _pass := {}
var _moves := MovesWatch.new()


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		match parts[0]:
			"seeds":
				_seeds.assign(Array(parts[1].split(",")).map(func(v: String) -> int: return int(v)))
			"difficulty":
				_difficulty = parts[1]
			"seconds":
				_seconds = float(parts[1])
			"away":
				_away = parts[1]
			"formation":
				MatchSetup.formation_id = parts[1]
			"sheet":
				TeamSheet.sides_override = int(parts[1])
	Engine.max_fps = 0
	MatchSetup.test_mode = true
	MatchSetup.test_match_seconds = _seconds
	MatchSetup.difficulty = _difficulty
	MatchSetup.away_team_id = _away
	_start_next()


func _start_next() -> void:
	_index += 1
	if _index >= _seeds.size():
		_report()
		return
	MatchSetup.test_seed = _seeds[_index]
	_over = false
	_holder = null
	_held = 0.0
	_won = [0, 0]
	_kick = -1
	_pass = {}
	_moves.next_match()
	_match = MATCH_SCENE.instantiate()
	add_child(_match)
	_match.full_time.connect(_on_full_time)
	var home: Team = _match.ctx.teams[0]
	# As on the phone: the human's side is not slowed down.
	for p in home.players:
		p.motion.speed_factor = 1.0
	var human := HumanControl.new(home)
	human.select(RestartPlacer.most_attacking(home))
	var bot := BalanceBot.new(_match._touch)
	bot.ctx = _match.ctx
	bot.human = human
	bot.rng.seed = _seeds[_index]
	_match._touch.visible = false
	# set(): _input is also the name of a method of Node.
	_match.set("_input", bot)
	_match._human = human


func _physics_process(delta: float) -> void:
	if _match == null:
		return
	if _over:
		_match.queue_free()
		_match = null
		_start_next.call_deferred()
		return
	var ctx: MatchContext = _match.ctx
	var now := ctx.possession.holder
	var playing: bool = _match.flow.state == MatchFlow.State.PLAYING
	_follow_pass(ctx, now, playing)
	if playing:
		_shape(ctx, delta)
	_moves.watch(ctx, playing, delta)
	for side in range(2):
		if ctx.stats.balls_won[side] > _won[side]:
			_won[side] = ctx.stats.balls_won[side]
			if _holder != null and _holder.team.index != side:
				_add("%s lost: %s" % [_who(_holder), "steal" if now != null and now.team.index == side else "tackle"])
				if now != null and now.team.index == side:
					_add("%s stolen %s" % [_who(_holder), "0-0.3 s" if _held < 0.3 else ("0.3-0.8 s" if _held < 0.8 else "later")])
				_add("%s seconds before a loss" % _who(_holder), _held)
				if _held < 1.5:
					_add("%s lost within 1.5 s" % _who(_holder))
	if now != _holder:
		if now != null and playing:
			_add("%s possessions" % _who(now))
		_holder = now
		_held = 0.0
	elif now != null and playing:
		_held += delta
		_add("%s seconds with the ball" % _who(now), delta)


func _follow_pass(ctx: MatchContext, now: Player, playing: bool) -> void:
	if not _pass.is_empty() and (now != null or not playing):
		var how := "out"
		if now != null:
			how = "to a mate" if now.team.index == _pass["side"] else "to the other side"
		_end_pass(how)
	if ctx.possession.kick_count == _kick:
		return
	_kick = ctx.possession.kick_count
	var kicker := ctx.possession.last_kicker
	if not _pass.is_empty() and kicker != null:
		# Played on first time, before anybody had the ball.
		_end_pass("to a mate" if kicker.team.index == _pass["side"] else "to the other side")
	if kicker == null or ctx.possession.last_kick_kind != "pass" or kicker.is_keeper:
		return
	var target := ctx.possession.pass_target
	_pass = {"by": "computer" if kicker.team.index == 1 else "human", "side": kicker.team.index,
		"clear": target == null or CarrierAI.lane_clear(kicker.position, target.position, kicker.team.opponent)}
	_add("%s passes" % _pass["by"])


func _end_pass(how: String) -> void:
	_add("%s passes %s" % [_pass["by"], how])
	if how == "to the other side":
		_add("%s passes lost, way %s" % [_pass["by"], "open" if _pass["clear"] else "blocked"])
	_pass = {}


func _who(p: Player) -> String:
	return "computer" if p.team.index == 1 else "human"


## The human's side: is somebody of ours behind their most advanced player while they have the ball
## (or none: "exposed"), and with our ball, how often a teammate holds each wall.
func _shape(ctx: MatchContext, delta: float) -> void:
	var home: Team = ctx.teams[0]
	var holder := ctx.possession.holder
	if holder == null or holder.is_keeper:
		return
	var court := ctx.court
	if holder.team == home.opponent:
		var theirs := TeamSheet.most_advanced_frac(home, ctx)
		var ours := 1.0
		for p in home.outfield():
			ours = minf(ours, home.to_frac(p.position.x, court))
		_add("shape their ball", delta)
		if ours > theirs:
			_add("shape exposed", delta)
		# With the ball on one side, somebody of ours on the other side (not all at the ball).
		var hw := court.half_width
		if absf(ctx.ball.position.z) > 0.35 * hw:
			_add("shape their ball wide", delta)
			for p in home.outfield():
				if p.position.z * signf(ctx.ball.position.z) < -0.3 * hw:
					_add("shape far side guarded", delta)
					break
		return
	_add("shape our ball", delta)
	if _far_wall(home, ctx):
		_add("shape far wall held", delta)


## With the ball on one side, a teammate holds the other wall (with the ball in the middle, both
## walls): the switch of play is on.
static func _far_wall(home: Team, ctx: MatchContext) -> bool:
	var hw := ctx.court.half_width
	var bz := ctx.ball.position.z
	var left := false
	var right := false
	for p in home.outfield():
		left = left or p.position.z < -0.6 * hw
		right = right or p.position.z > 0.6 * hw
	if absf(bz) < 0.35 * hw:
		return left and right
	return right if bz < 0.0 else left


func _add(key: String, amount: float = 1.0) -> void:
	_count[key] = float(_count.get(key, 0.0)) + amount


func _on_full_time(home: int, away: int) -> void:
	_over = true
	_add("human goals", home)
	_add("computer goals", away)
	_add("human wins" if home > away else ("draws" if home == away else "computer wins"))
	var stats: MatchStats = _match.ctx.stats
	_add("human shots", stats.shots[0])
	_add("computer shots", stats.shots[1])
	_add("human fouls", stats.fouls[0])
	_add("computer fouls", stats.fouls[1])


func _report() -> void:
	set_physics_process(false)
	_count["matches"] = _seeds.size()
	_count.merge(_moves.values(["human", "computer"]))
	print("BALANCE ", JSON.stringify(_count))
	get_tree().quit()
