extends Node
## Headless checks of the tricks done foot by foot (TrickMove, data/config/tricks.json), run by CI:
##   godot --headless --path street-football res://tests/tricks_test.tscn
## Each trick at four paces and to both sides: he keeps the ball near him, turns in steps and not at once, comes out the right way,
## and the thumb has him back as soon as it may. Prints "TRICKS TESTS DONE: N failure(s)".

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const PACES := {"standing": 0.0, "walking": 1.7, "running": 4.0, "sprinting": 6.5}
## The fastest he may turn in a trick (degrees a second): a person, not a door.
const TURNS_AT_MOST := 620.0

var _failures := 0
## The draws of the game are the same at each run (seed=<n> tries others).
var _seed := 7


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("seed="):
			_seed = int(arg.substr(5))
	# Whether a trick comes off is a draw: here it always does (_lost_in_the_middle draws its own).
	Config.get_section("skills")["max_success"] = 1.0
	Config.get_section("skills")["base_success"] = 1.0
	for side: float in [1.0, -1.0]:
		for pace: String in PACES:
			_keeps_it("drag_back", pace, side, 180.0)
			_keeps_it("step_over", pace, side, 45.0)
			_keeps_it("elastico", pace, side, 46.0)
			_dodges(pace, side)
	_thumb_has_him_back()
	_kick_waits_for_the_trick()
	for away: float in [1.6, 2.0, 2.5, 2.9]:
		for pace: String in ["walking", "running"]:
			_over_the_man(pace, away)
	_through_his_legs()
	_back_to_a_mate()
	_lost_in_the_middle()
	print("TRICKS TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


func _team(index: int, attack: float) -> Team:
	var team := Team.new()
	team.index = index
	team.attack_sign = attack
	team.tuning = AiTuning.for_difficulty("normal")
	return team


func _spawn(team: Team, pos: Vector3, facing: Vector3) -> Player:
	var player: Player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.team = team
	player.reset_to(pos, facing)
	team.players.append(player)
	return player


## He runs along +x with the ball at his foot. Returns [ctx, he, the man in front of him or null].
func _setup(pace: float, specials: Array, man_at: float = 0.0) -> Array:
	var home := _team(0, 1.0)
	var away := _team(1, -1.0)
	home.opponent = away
	away.opponent = home
	var he := _spawn(home, Vector3.ZERO, Vector3.RIGHT)
	var profile := PlayerProfile.new()
	profile.short_name = "Test"
	profile.positions = ["WING"]
	profile.skill_moves = 5
	profile.special_skills.assign(specials)
	he.profile = profile
	he.motion.velocity = Vector3(pace, 0.0, 0.0)
	var man: Player = _spawn(away, Vector3(man_at, 0.0, 0.0), Vector3.LEFT) if man_at > 0.0 else null
	var ctx := MatchContext.new()
	ctx.court = CourtData.load_court("cage_concrete")
	ctx.ball = BallPhysics.new()
	ctx.rng.seed = _seed
	ctx.ball.place(Vector3(0.55, ctx.ball.radius, 0.05))
	ctx.ball.velocity = Vector3(pace, 0.0, 0.0)
	ctx.teams.assign([home, away])
	ctx.all_players.assign([he] if man == null else [he, man])
	ctx.possession.take(he, ctx.ball)
	return [ctx, he, man]


func _free_all(ctx: MatchContext) -> void:
	for p: Player in ctx.all_players:
		p.queue_free()


func _step(ctx: MatchContext) -> void:
	for p: Player in ctx.all_players:
		p.move(DT, ctx.court, ctx.possession.holder == p)
	for p: Player in ctx.all_players:
		p.handling.update(DT, p, ctx)
	ctx.ball.step(DT)
	CourtBounds.resolve(ctx.ball, ctx.court)


func _angle(he: Player) -> float:
	return rad_to_deg(Vector3.RIGHT.signed_angle_to(he.motion.facing, Vector3.DOWN))


func _keeps_it(trick: String, pace: String, side: float, turns: float) -> void:
	var s := _setup(PACES[pace], ["flip_flap"] if trick == "elastico" else [])
	var ctx: MatchContext = s[0]
	var he: Player = s[1]
	var flick := Vector3.LEFT if trick == "drag_back" else Vector3(0.0, 0.0, side)
	if trick == "drag_back":
		# The sole of the foot on the side of the ball.
		ctx.ball.position.z = 0.2 * side
	var done := SkillMoves.perform(he, ctx, flick, 0.0)
	var farthest := 0.0
	var fastest := 0.0
	var lasted := 0.0
	var was := he.motion.facing
	while he.trick.active() and lasted < 2.5:
		_step(ctx)
		lasted += DT
		farthest = maxf(farthest, he.flat_distance_to(ctx.ball.position))
		fastest = maxf(fastest, rad_to_deg(was.angle_to(he.motion.facing)) / DT)
		was = he.motion.facing
	var turned := absf(_angle(he))
	var right_side := trick == "drag_back" or signf(_angle(he)) == side
	_check("%s %s to the %s: he keeps the ball, turns in steps and comes out the right way" % [trick, pace, "right" if side > 0.0 else "left"],
		done == trick and ctx.possession.holder == he and farthest < 1.15 and fastest < TURNS_AT_MOST and absf(turned - turns) < 3.0 and right_side and lasted < 1.5,
		"did=%s ball up to %.2f m, turns %.0f deg/s, turned %.0f (%.0f), %.2f s" % [done, farthest, fastest, turned, turns, lasted])
	_free_all(ctx)


## As quick as before: the ball is away within 0.2 s and he loses no speed; his body comes round in steps.
func _dodges(pace: String, side: float) -> void:
	var s := _setup(PACES[pace], [])
	var ctx: MatchContext = s[0]
	var he: Player = s[1]
	he.intent.move = Vector3.RIGHT
	he.intent.sprint = pace == "sprinting"
	var done := SkillMoves.perform_named(he, ctx, "dodge_right" if side > 0.0 else "dodge_left", 0.0)
	var left_at := -1.0
	var way := Vector3.ZERO
	var fastest := 0.0
	var slowest := INF
	var t := 0.0
	var was := he.motion.facing
	while t < 0.45:
		_step(ctx)
		t += DT
		if left_at < 0.0 and not he.trick.active():
			left_at = t
			way = Steering.flat(ctx.ball.velocity).normalized()
		if he.trick.active() or he.trick.runs_on:
			fastest = maxf(fastest, rad_to_deg(was.angle_to(he.motion.facing)) / DT)
			slowest = minf(slowest, he.motion.velocity.length())
			was = he.motion.facing
	var across := rad_to_deg(Vector3.RIGHT.signed_angle_to(way, Vector3.DOWN)) * side
	_check("dodge %s to the %s: the ball goes across at once, he follows in steps" % [pace, "right" if side > 0.0 else "left"],
		done == "dodge" and left_at > 0.0 and left_at < 0.2 and absf(across - 40.0) < 2.0 and fastest < TURNS_AT_MOST and slowest > float(PACES[pace]) * 0.9,
		"did=%s ball away after %.2f s, %.0f deg across, turns %.0f deg/s, slowest %.1f m/s" % [done, left_at, across, fastest, slowest])
	_free_all(ctx)


## From `free` on the stick ends it: he goes where the thumb says.
func _thumb_has_him_back() -> void:
	for trick: String in ["drag_back", "step_over", "elastico"]:
		var s := _setup(4.0, ["flip_flap"] if trick == "elastico" else [])
		var ctx: MatchContext = s[0]
		var he: Player = s[1]
		SkillMoves.perform(he, ctx, Vector3.LEFT if trick == "drag_back" else Vector3.BACK, 0.0)
		he.intent.move = Vector3.FORWARD
		var t := 0.0
		while he.trick.active() and t < 2.0:
			_step(ctx)
			t += DT
		var free := float(TrickMove.setup_of(trick)["free"])
		_check("%s: the stick has him back after %.2f s" % [trick, free], t < free + 0.06, "after %.2f s" % t)
		_free_all(ctx)


## A pass asked in the middle of it goes as soon as the trick may end, not before and not never.
func _kick_waits_for_the_trick() -> void:
	var s := _setup(4.0, [])
	var ctx: MatchContext = s[0]
	var he: Player = s[1]
	SkillMoves.perform(he, ctx, Vector3.BACK, 0.0)
	var left_at := -1.0
	var kicks := ctx.possession.kick_count
	for i in range(120):
		he.intent.pass_pressed = i == 24
		he.intent.aim = Vector3.RIGHT
		_step(ctx)
		if left_at < 0.0 and ctx.possession.kick_count > kicks:
			left_at = i * DT
	_check("a pass asked in a step-over goes when it is over", left_at > 0.5 and left_at < 1.1, "after %.2f s" % left_at)
	_free_all(ctx)


## The rainbow: behind his back, over his own head and over the man, and it comes down where he can have it.
func _over_the_man(pace: String, away: float) -> void:
	var s := _setup(PACES[pace], ["rainbow"], away)
	var ctx: MatchContext = s[0]
	var he: Player = s[1]
	var man: Player = s[2]
	var done := SkillMoves.perform(he, ctx, Vector3.RIGHT, 0.0)
	var over_him := INF
	var over_man := INF
	var kicked := false
	var lands := -INF
	# Fooled: he does not put his foot on it before it is up.
	man.handling.block_control(5.0)
	for i in range(150):
		he.intent.move = Vector3.RIGHT
		# Round the man.
		if kicked:
			he.intent.move = Vector3(1.0, 0.0, 0.4).normalized()
		man.intent.move = Vector3.ZERO
		_step(ctx)
		kicked = kicked or not he.trick.active()
		if not kicked:
			continue
		if he.flat_distance_to(ctx.ball.position) < 0.2:
			over_him = minf(over_him, ctx.ball.position.y)
		if man.flat_distance_to(ctx.ball.position) < man.radius + ctx.ball.radius:
			over_man = minf(over_man, ctx.ball.position.y)
		if ctx.ball.position.y <= ctx.ball.radius + 0.01:
			lands = ctx.ball.position.x - man.position.x
			break
	_check("rainbow %s, a man %.1f m away: over his own head and over the man" % [pace, away],
		done == "rainbow" and over_him > he.height and over_man > man.height + 0.1 and (lands > 0.4 and lands < 5.0 or ctx.possession.holder == he),
		"did=%s over him %.2f, over the man %.2f, comes down %.1f m behind him" % [done, over_him, over_man, lands])
	_free_all(ctx)


func _through_his_legs() -> void:
	var s := _setup(4.0, ["nutmeg"], 1.5)
	var ctx: MatchContext = s[0]
	var he: Player = s[1]
	var man: Player = s[2]
	var done := SkillMoves.perform(he, ctx, Vector3.RIGHT, 0.0)
	var t := 0.0
	while he.trick.active() and t < 1.0:
		_step(ctx)
		t += DT
	var behind := false
	for i in range(40):
		_step(ctx)
		behind = behind or ctx.ball.position.x > man.position.x + 0.5 and absf(ctx.ball.position.z - man.position.z) < 0.4
	_check("nutmeg: a foot first, then the ball goes between his legs", done == "nutmeg" and t > 0.1 and t < 0.3 and behind,
		"did=%s after %.2f s, behind him: %s" % [done, t, behind])
	_free_all(ctx)


func _back_to_a_mate() -> void:
	for pace: String in ["walking", "running", "sprinting"]:
		var s := _setup(PACES[pace], ["heel_flick"])
		var ctx: MatchContext = s[0]
		var he: Player = s[1]
		var mate := _spawn(he.team, Vector3(-6.0, 0.0, 1.0), Vector3.RIGHT)
		ctx.all_players.append(mate)
		var done := SkillMoves.perform(he, ctx, Vector3.LEFT, 0.0)
		var nearest := INF
		for i in range(150):
			_step(ctx)
			nearest = minf(nearest, mate.flat_distance_to(ctx.ball.position))
		_check("heel flick %s: the ball goes back to the teammate" % pace, done == "heel_flick" and nearest < 1.0, "did=%s, %.1f m from him at the nearest" % [done, nearest])
		_free_all(ctx)


## Somebody takes the ball in the middle of it: the trick is over, he is his own again.
func _lost_in_the_middle() -> void:
	var s := _setup(4.0, [], 6.0)
	var ctx: MatchContext = s[0]
	var he: Player = s[1]
	SkillMoves.perform(he, ctx, Vector3.LEFT, 0.0)
	for i in range(15):
		_step(ctx)
	ctx.possession.take(s[2], ctx.ball)
	_step(ctx)
	_check("robbed in the middle of a drag-back he is his own again", not he.trick.active() and not he.in_a_trick())
	_free_all(ctx)
