extends Node
## Counts the curled shots that go in the goal (no keeper) from places along both wings, the shooter running
## parallel to the goal line toward the middle, at the ideal power and with too little or too much of it:
## run=1: played with the button, on the run, SHOOT held as long as the ideal power needs when it is pressed.
## post=near: the slide toward the near post (default far). A ball that touches a post counts as missed.
## keeper=1: with a normal keeper in the goal (with run=1): what he saves is counted as missed.
##   godot --headless --path . res://tests/curl_lab.tscn -- tries=10
## A measure, not a check: CURL LAB lines. The checks are in shot_types_test.

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const STEP := 1.0 / 60.0
## Meters from the goal line, and from the middle of the court.
const AHEAD := [5.0, 8.0, 11.0, 14.0]
const WIDE := [3.0, 6.0, 9.0]

var _tries := 10
## exact=1: without the players' random error, how well the curl itself is aimed.
var _exact := false
var _run := false
var _near := false
var _slide := 0.0
var _keeper: Player = null


func _ready() -> void:
	var keeps := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("tries="):
			_tries = int(arg.get_slice("=", 1))
		if arg == "run=1":
			_run = true
		if arg == "post=near":
			_near = true
		if arg == "keeper=1":
			keeps = true
		if arg == "exact=1":
			_exact = true
	var ctx := MatchContext.new()
	ctx.court = CourtData.load_court("cage_concrete")
	ctx.rng.seed = 7
	ctx.ball = BallPhysics.new()
	var home := _team(0, 1.0)
	var away := _team(1, -1.0)
	home.opponent = away
	away.opponent = home
	ctx.add_team(home)
	ctx.add_team(away)
	var shooter: Player = home.players[0]
	if keeps:
		_keeper = away.players[0]
		_keeper.is_keeper = true
		away.keeper = _keeper
	var files := Array(DirAccess.get_files_at(PlayerProfile.PLAYERS_DIR)).filter(func(f: String) -> bool: return f.ends_with(".json"))
	files.sort()
	var totals := {}
	for i in range(0, files.size(), 4):
		shooter.wears.apply_profile(PlayerProfile.load_player(str(files[i]).get_basename()), "ATT", 9)
		if _exact:
			shooter.sheet["shot_error_degrees"] = 0.0
			shooter.sheet["long_shot_error_per_meter"] = 0.0
		for wing: float in [-1.0, 1.0]:
			for ahead: float in AHEAD:
				for wide: float in WIDE:
					for off: float in [-0.3, -0.15, 0.0, 0.15, 0.3]:
						for n in range(_tries):
							shooter.reset_to(Vector3(ctx.court.half_length - ahead, 0.0, wing * wide), Vector3(0.0, 0.0, -wing))
							ctx.ball.place(shooter.position + Vector3(0.0, ctx.ball.radius, -wing * 0.5))
							ctx.possession.take(shooter, ctx.ball)
							if _keeper != null:
								_keeper.reset_to(Vector3(ctx.court.half_length - 1.0, 0.0, wing * 0.6), Vector3.LEFT)
							shooter.handling.curl_side = 0.0
							shooter.handling.curl_to = wing if _near else -wing
							var ideal := ShotTypes.curl_ideal_power(shooter, ctx)
							_slide = wing if _near else -wing
							if _run:
								_play(shooter, ctx, clampf(ideal + off, 0.0, 1.0))
							else:
								Kicks.shoot(shooter.handling, shooter, ctx, Vector3(ctx.court.half_length, 0.0, 0.0), clampf(ideal + off, 0.0, 1.0), "curl")
							var good := _goes_in(ctx)
							var keys: Array = ["power %+.2f" % off]
							if off == 0.0:
								var strong := (shooter.preferred_foot == "right") == (wing < 0.0)
								keys.append_array(["%s wing" % ("left" if wing < 0.0 else "right"), "%2d m from the line" % ahead, "%d m wide" % wide, "cut in on the %s foot" % ("good" if strong else "weaker")])
							for key: String in keys:
								var row: Array = totals.get_or_add(key, [0, 0])
								row[0] += int(good)
								row[1] += 1
	for key: String in totals:
		print("CURL LAB %-32s %3d %% on target" % [key, roundi(100.0 * totals[key][0] / totals[key][1])])
	get_tree().quit()


## Runs across and shoots with the button.
func _play(p: Player, ctx: MatchContext, power: float) -> void:
	var way := p.motion.facing
	p.set_selected(true)
	var hold := roundi(power * float(Config.get_value("player", "shot_charge_time", 0.9)) / STEP)
	for i in range(20 + hold + 60):
		p.intent = PlayerIntent.new()
		p.intent.move = way
		p.intent.shoot_held = i >= 20 and i < 20 + hold
		p.intent.shot_type = "curl"
		p.intent.curl_to = _slide
		p.move(STEP, ctx.court, ctx.possession.holder == p)
		_keep(ctx)
		p.handling.update(STEP, p, ctx)
		if ctx.possession.holder == null and i > 20:
			return
		ctx.ball.step(STEP)


func _team(index: int, sign_x: float) -> Team:
	var team := Team.new()
	team.index = index
	team.attack_sign = sign_x
	team.tuning = AiTuning.for_difficulty("normal")
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.team = team
	team.players.append(p)
	return team


func _keep(ctx: MatchContext) -> void:
	if _keeper != null:
		_keeper.intent = KeeperAI.intent_for(_keeper, STEP, ctx)
		_keeper.move(STEP, ctx.court, false)


func _goes_in(ctx: MatchContext) -> bool:
	var ball := ctx.ball if _keeper != null else ctx.ball.copy()
	var was := ball.position
	var hit := false
	var touch := ball.radius + ctx.court.post_radius
	for i in range(240):
		ball.step(STEP)
		_keep(ctx)
		if _keeper != null:
			var saves: int = ctx.stats.saves[1]
			KeeperAI.try_save(_keeper, ctx)
			if ctx.stats.saves[1] > saves:
				return false
		if ball.position.x >= ctx.court.half_length:
			var at := was.lerp(ball.position, (ctx.court.half_length - was.x) / maxf(0.0001, ball.position.x - was.x))
			if hit:
				return false
			return absf(at.z) < ctx.court.half_goal_width - ball.radius and at.y < ctx.court.goal_height - ball.radius
		for side: float in [-1.0, 1.0]:
			hit = hit or Vector2(ball.position.x - ctx.court.half_length, ball.position.z - side * ctx.court.half_goal_width).length() < touch
		was = ball.position
	return false
