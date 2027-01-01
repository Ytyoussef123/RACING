extends Node
## Headless checks of the shot types (ShotTypes, Kicks.shoot, KeeperSave, KeeperAI coming out,
## AiShots), run by CI:  godot --headless --path street-football res://tests/shot_types_test.tscn
## Prints one "TEST PASS" / "TEST FAIL" line per check, then "SHOT TYPES TESTS DONE: N failure(s)".
## Players have no profile (neutral stats, no aim error) on the cage court; home attacks +x.

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")

var _failures := 0
var _nodes: Array[Player] = []


func _ready() -> void:
	_test_slide_types()
	_test_low()
	_test_chip()
	_test_curl()
	_test_skill()
	_test_keeper_save()
	_test_keeper_comes_out()
	_test_ai_choice()
	_test_held_shot_type()
	_test_hard_shot()
	_test_hard_shots_vary()
	_test_shot_numbers()
	_test_either_leg()
	_test_volley()
	_test_volley_beside_the_others()
	_test_curl_from_the_wings()
	_test_curl_near_post()
	_test_curl_given_up()
	print("SHOT TYPES TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


## Every number the scripts ask of a shot (HardShot.value) is written, for that shot or for all: a missing one writes a warning at
## each kick in a debug build, and that costs time on a phone. Those of one movement only are asked of it alone.
func _test_shot_numbers() -> void:
	var numbers := Config.get_section("animation")
	var shots: Dictionary = (numbers["hard_shots"] as Dictionary).merged(numbers["hard_others"])
	var asked := RegEx.create_from_string("value\\([a-z_.]+, \"(hard_[a-z_]+)\"")
	var only := ["hard_fit", "hard_fit_first", "hard_fit_stand", "hard_foot_open", "hard_travel_share", "hard_turn_share", "hard_turn_max"]
	var missing := []
	for file in DirAccess.get_files_at("res://scripts/gameplay"):
		if file.ends_with(".gd"):
			for found in asked.search_all(FileAccess.get_file_as_string("res://scripts/gameplay/" + file)):
				var key := found.get_string(1)
				if not numbers.has(key) and not only.has(key) and shots.values().any(func(shot: Dictionary) -> bool: return not shot.has(key)) and not missing.has(key):
					missing.append(key)
	_check("every number of a shot is written", missing.is_empty(), str(missing))


## [ctx, shooter, home, away, keeper]: the shooter holds the ball at `at` facing +x; the away
## keeper stands `keeper_out` m off his line (x = +18 goal).
## The volley (Volley.meeting): a ball coming down from his right toward the recorded foot is met by the right foot,
## from his left by the left one; a ball passing high over him is not volleyed.
func _test_volley() -> void:
	var setup := _setup(Vector3(12.0, 0.0, 0.0))
	var ctx: MatchContext = setup[0]
	var shooter: Player = setup[1]
	ctx.possession.release(ctx.ball)
	var way := Vector3.RIGHT
	for side: float in [1.0, -1.0]:
		var spot := Volley.contact_point(shooter.position, way, side)
		var flat := Vector3(2.0, 0.0, -8.0 * side)
		ctx.ball.place(spot - flat * 0.4 + Vector3.UP * (0.35 + 0.4 + 0.5 * 9.81 * 0.16))
		ctx.ball.velocity = flat + Vector3.DOWN
		var meet := Volley.meeting(shooter, ctx, way)
		_check("volley: a ball from his %s is met by his %s foot" % ["right" if side > 0.0 else "left", "right" if side > 0.0 else "left"],
			not meet.is_empty() and float(meet["side"]) == side and absf(float(meet["t"]) - 0.4) < 0.1 and float(meet["miss"]) < 0.15, str(meet))
	ctx.ball.place(shooter.position + Vector3(-1.0, 2.5, 3.0))
	ctx.ball.velocity = Vector3(2.0, 0.5, -8.0)
	_check("volley: a ball high over him is not volleyed", Volley.meeting(shooter, ctx, way).is_empty())


## The finger passes by the curled shot on its way to another one: he shoots with his own leg again. In the air, a slide
## left or right is a volley from both sides.
func _test_curl_given_up() -> void:
	for last: String in ["low", ""]:
		var setup := _setup(Vector3(8.0, 0.0, 6.0))
		var ctx: MatchContext = setup[0]
		var shooter: Player = setup[1]
		shooter.preferred_foot = "right"
		for i in range(60):
			shooter.intent = PlayerIntent.new()
			shooter.intent.shoot_held = i < 30
			shooter.intent.shot_type = "curl" if i < 10 else last
			shooter.handling.update(DT, shooter, ctx)
			if ctx.possession.holder != shooter:
				break
		_check("curl given up for a '%s' shot: his own leg" % last, ctx.possession.holder != shooter and shooter._animator.side == 1.0, str(shooter._animator.side))
	for side: float in [1.0, -1.0]:
		var hit := _shot_at_a_cross(0.6, "curl", true, "", side)
		_check("curl on a ball in the air from the %s: a volley" % ("right" if side > 0.0 else "left"), hit["volley"] and hit["kind"] == "shot", str(hit))


## The volley beside the other shots: it takes the ball it suits at any power, the other balls keep their usual shot, and
## what is pressed while his leg swings never loses the ball.
func _test_volley_beside_the_others() -> void:
	for power: float in [0.2, 0.8]:
		var hit := _shot_at_a_cross(power, "", true, "")
		_check("volley: a cross at his foot is volleyed (power %.1f)" % power, hit["volley"] and hit["kind"] == "shot", str(hit))
	for shot: Array in [[0.8, "", "kick_hard"], [0.4, "", "kick_power"], [0.6, "low", "kick_placed"], [0.6, "curl", "kick_curl"]]:
		var hit := _shot_at_a_cross(shot[0], shot[1], false, "")
		_check("volley: a ball that rolls keeps its shot (%s, power %.1f)" % [shot[2], shot[0]],
			not hit["volley"] and hit["kind"] == "shot" and hit["action"] == shot[2], str(hit))
	var chip := _shot_at_a_cross(0.6, "chip", true, "")
	_check("volley: a chip stays a chip", not chip["volley"] and chip["kind"] == "shot" and chip["action"] == "chip", str(chip))
	var passes := _shot_at_a_cross(0.6, "", true, "pass")
	_check("volley: PASS during the swing plays the pass", passes["volley"] and passes["kind"] == "pass", str(passes))
	var slides := _shot_at_a_cross(0.6, "", true, "slide")
	_check("volley: a SPRINT slide during the swing does not take it away", slides["volley"] and slides["kind"] == "shot", str(slides))
	var lost := _shot_at_a_cross(0.6, "", true, "lost")
	_check("volley: given up when an opponent takes the ball", lost["volley"] and lost["kind"].is_empty() and not lost["waits"], str(lost))


## A shot waits while a teammate's ball comes from the right (`side` -1: the left): in the air down to the volley's foot, or rolling to his feet.
## `then`: what happens 10 frames after the volley starts ("pass", "slide", "lost": an opponent has the ball).
func _shot_at_a_cross(power: float, type: String, in_the_air: bool, then: String, side: float = 1.0) -> Dictionary:
	var setup := _setup(Vector3(10.0, 0.0, 0.0))
	var ctx: MatchContext = setup[0]
	var shooter: Player = setup[1]
	var mate := _spawn(setup[2], Vector3(8.0, 0.0, 7.0 * side))
	var thief := _spawn(setup[3], Vector3(10.0, 0.0, -8.0 * side))
	shooter.selected = true
	ctx.possession.release(ctx.ball)
	ctx.possession.kicked(mate, shooter, ctx.ball, "pass")
	var spot := Volley.contact_point(shooter.position, Vector3.RIGHT, side) if in_the_air else Vector3(10.4, 0.0, 0.1)
	var flat := Vector3(1.0, 0.0, -8.0 * side)
	var seconds := 0.45
	ctx.ball.place(spot - flat * seconds + Vector3.UP * (0.35 + 0.5 * 9.81 * seconds * seconds if in_the_air else _radius()))
	ctx.ball.velocity = flat
	shooter.handling._asked._queue(shooter.handling, "shot", power, Vector3.RIGHT, false)
	shooter.handling._asked._queued_point = Vector3(ctx.court.half_length, 0.0, 0.0)
	shooter.handling._asked._queued_shot_type = type
	if type == "curl":
		shooter.handling.kick_foot = ShotTypes.curl_foot(shooter, ctx)
		shooter.handling.curl_side = ShotTypes.far_side(shooter, ctx)
	var kicks := ctx.possession.kick_count
	var hit := {"volley": false, "kind": "", "action": "", "waits": false}
	var since := 0
	for i in range(70):
		shooter.intent = PlayerIntent.new()
		since += 1 if hit["volley"] else 0
		if since == 10:
			shooter.intent.pass_pressed = then == "pass"
			shooter.intent.skill_move = "dodge_left" if then == "slide" else ""
			if then == "lost":
				ctx.possession.take(thief, ctx.ball)
		shooter.handling.update(DT, shooter, ctx)
		hit["volley"] = hit["volley"] or shooter._animator.action == Volley.ACTION
		if ctx.possession.kick_count > kicks:
			hit["kind"] = ctx.possession.last_kick_kind
			hit["action"] = shooter._animator.action
			break
		if ctx.possession.holder == null:
			ctx.ball.step(DT)
		shooter.update_look(DT)
	hit["waits"] = shooter.handling.has_queued_kick()
	return hit


func _setup(at: Vector3, keeper_out: float = 1.0) -> Array:
	for p in _nodes:
		p.queue_free()
	_nodes.clear()
	var home := Team.new()
	home.index = 0
	home.attack_sign = 1.0
	home.tuning = AiTuning.for_difficulty("normal")
	var away := Team.new()
	away.index = 1
	away.attack_sign = -1.0
	away.tuning = AiTuning.for_difficulty("normal")
	home.opponent = away
	away.opponent = home
	var ctx := MatchContext.new()
	ctx.court = CourtData.load_court("cage_concrete")
	ctx.rng.seed = 3
	var shooter := _spawn(home, at)
	var keeper := _spawn(away, Vector3(ctx.court.half_length - keeper_out, 0.0, 0.0))
	keeper.is_keeper = true
	away.keeper = keeper
	ctx.ball = BallPhysics.new()
	ctx.ball.place(at + Vector3(0.4, _radius(), 0.0))
	ctx.add_team(home)
	ctx.add_team(away)
	ctx.possession.take(shooter, ctx.ball)
	return [ctx, shooter, home, away, keeper]


func _spawn(team: Team, pos: Vector3) -> Player:
	var p: Player = PLAYER_SCENE.instantiate()
	add_child(p)
	p.team = team
	team.players.append(p)
	p.reset_to(pos, Vector3.RIGHT)
	_nodes.append(p)
	return p


## Free flight of the kicked ball (no walls, no keeper): where it crosses the goal line x = 18
## (Vector3.INF if it never does), its highest point before that, and where it first lands.
func _flight(ctx: MatchContext) -> Dictionary:
	var sim := ctx.ball.copy()
	var goal_x := ctx.court.half_length
	var cross := Vector3.INF
	var max_y := sim.position.y
	var landed := Vector3.INF
	var previous := sim.position
	for i in range(240):
		var falling := sim.velocity.y < 0.0
		sim.step(DT)
		if previous.x < goal_x and sim.position.x >= goal_x and cross == Vector3.INF:
			var t := (goal_x - previous.x) / maxf(0.0001, sim.position.x - previous.x)
			cross = previous.lerp(sim.position, t)
		if cross == Vector3.INF:
			max_y = maxf(max_y, sim.position.y)
		if falling and sim.velocity.y >= 0.0 and landed == Vector3.INF:
			landed = sim.position
		previous = sim.position
	return {"cross": cross, "max_y": max_y, "landed": landed}


func _shoot(at: Vector3, type: String, charge: float, keeper_out: float = 1.0) -> Dictionary:
	var setup := _setup(at, keeper_out)
	var ctx: MatchContext = setup[0]
	var shooter: Player = setup[1]
	var goal := Vector3(ctx.court.half_length, 0.0, 0.0)
	Kicks.shoot(shooter.handling, shooter, ctx, goal, charge, type)
	var result := _flight(ctx)
	result["velocity"] = ctx.ball.velocity
	result["from"] = ctx.ball.position
	return result


func _test_slide_types() -> void:
	var ok := HumanInput.shot_type_for(Vector2(0.1, -1.0)) == "chip" and HumanInput.shot_type_for(Vector2(0.0, 1.0)) == "low" \
		and HumanInput.shot_type_for(Vector2(1.0, 0.2)) == "curl" and HumanInput.shot_type_for(Vector2(-1.0, -0.3)) == "curl" \
		and HumanInput.shot_type_for(Vector2.ZERO) == ""
	_check("slide: up chip, down low, left or right curl, none normal", ok)


func _test_low() -> void:
	var low := _shoot(Vector3(6.0, 0.0, 0.0), "low", 0.6)
	var cross: Vector3 = low["cross"]
	_check("low shot: stays on the ground and reaches the goal", float(low["max_y"]) < 0.2 and cross != Vector3.INF
		and absf(cross.z) < 1.5, "max_y=%.2f cross=%s" % [float(low["max_y"]), cross])


func _test_chip() -> void:
	var at := Vector3(6.0, 0.0, 0.0)
	var setup := _setup(at)
	var ctx: MatchContext = setup[0]
	var ideal := ShotTypes.chip_ideal_power(ctx.ball.position, Vector3(ctx.court.half_length, 0.0, 0.0))
	var good := _shoot(at, "chip", ideal)
	var good_cross: Vector3 = good["cross"]
	_check("chip: the right power drops it under the bar", good_cross != Vector3.INF and good_cross.y > 0.3
		and good_cross.y < 1.9, "ideal=%.2f cross=%s" % [ideal, good_cross])
	var strong := _shoot(at, "chip", 1.0)
	var strong_cross: Vector3 = strong["cross"]
	_check("chip: too much power flies over the bar", strong_cross != Vector3.INF and strong_cross.y > 2.2,
		"cross=%s" % strong_cross)
	var soft := _shoot(at, "chip", 0.1)
	var soft_landed: Vector3 = soft["landed"]
	_check("chip: too little power comes down short", soft_landed != Vector3.INF and soft_landed.x < ctx.court.half_length - 2.0,
		"landed=%s" % soft_landed)
	_check("chip: it rises well above a keeper's reach", float(good["max_y"]) > 2.8, "max_y=%.2f" % float(good["max_y"]))


func _test_curl() -> void:
	var at := Vector3(6.0, 0.0, -5.0)
	var setup := _setup(at)
	var ctx: MatchContext = setup[0]
	var shooter: Player = setup[1]
	var ideal := ShotTypes.curl_ideal_power(shooter, ctx)
	var good := _shoot(at, "curl", ideal)
	var cross: Vector3 = good["cross"]
	var v: Vector3 = good["velocity"]
	var from: Vector3 = good["from"]
	var straight_z := from.z + v.z / v.x * (ctx.court.half_length - from.x)
	_check("curl: the right power goes in inside the far post", cross != Vector3.INF and cross.z > 0.3 and cross.z < 1.45
		and cross.y < 1.95, "ideal=%.2f cross=%s" % [ideal, cross])
	_check("curl: it starts wide of the far post and curls back in", straight_z > cross.z + 0.5,
		"straight=%.2f cross=%.2f" % [straight_z, cross.z])
	var soft := _shoot(at, "curl", ideal - 0.25)
	var soft_cross: Vector3 = soft["cross"]
	_check("curl: too little power curls into the middle", soft_cross != Vector3.INF and soft_cross.z < cross.z - 0.3,
		"soft=%s ideal=%s" % [soft_cross, cross])
	var strong := _shoot(at, "curl", ideal + 0.25)
	var strong_cross: Vector3 = strong["cross"]
	_check("curl: too much power goes wider or over the bar", strong_cross != Vector3.INF
		and (strong_cross.z > cross.z + 0.2 or strong_cross.y > 2.0), "strong=%s ideal=%s" % [strong_cross, cross])
	var right := _shoot(Vector3(6.0, 0.0, 5.0), "curl", ideal)
	var right_cross: Vector3 = right["cross"]
	_check("curl: from the other side it curls to the other post", right_cross != Vector3.INF and right_cross.z < -0.3
		and right_cross.z > -1.45, "cross=%s" % right_cross)


func _test_skill() -> void:
	var setup := _setup(Vector3(6.0, 0.0, 0.0))
	var good: Player = setup[1]
	var poor := _spawn(setup[2], Vector3(0.0, 0.0, 3.0))
	good.sheet["shot_error_degrees"] = 0.8
	poor.sheet["shot_error_degrees"] = 6.0
	var good_power := ShotTypes.skilled(good, 0.6, 0.9)
	var poor_power := ShotTypes.skilled(poor, 0.6, 0.9)
	_check("good-power zone: a better finisher's shot stays closer to the ideal power",
		absf(good_power - 0.6) < absf(poor_power - 0.6) - 0.1, "good=%.2f poor=%.2f" % [good_power, poor_power])


func _test_keeper_save() -> void:
	var setup := _setup(Vector3(6.0, 0.0, 0.0))
	var ctx: MatchContext = setup[0]
	var keeper: Player = setup[4]
	ctx.possession.release(ctx.ball)
	var at_him := _save_chance(ctx, keeper, Vector3(20.0, 0.0, 0.0), 0.0)
	var corner := _save_chance(ctx, keeper, Vector3(20.0, 0.0, 5.6), 0.0)
	var slow := _save_chance(ctx, keeper, Vector3(11.0, 0.0, 0.0), 0.0)
	var fast := _save_chance(ctx, keeper, Vector3(26.0, 0.0, 0.0), 0.0)
	var curled := _save_chance(ctx, keeper, Vector3(20.0, 0.0, 0.0), 0.8)
	_check("keeper: a shot at him is saved more often than one in the corner", at_him > corner + 0.15,
		"at_him=%.2f corner=%.2f" % [at_him, corner])
	_check("keeper: a faster shot is saved less often", slow > fast, "slow=%.2f fast=%.2f" % [slow, fast])
	_check("keeper: a curling shot is saved less often", curled < at_him, "curled=%.2f straight=%.2f" % [curled, at_him])


func _save_chance(ctx: MatchContext, keeper: Player, velocity: Vector3, spin: float) -> float:
	ctx.ball.place(Vector3(12.0, 1.0, 0.0))
	ctx.ball.kick(velocity, spin)
	return KeeperSave.chance(keeper, ctx)


func _test_keeper_comes_out() -> void:
	# 4 m from the goal line of the 42 m cage court.
	var near := _keeper_line_distance(Vector3(17.0, 0.0, 0.0))
	var far := _keeper_line_distance(Vector3(2.0, 0.0, 0.0))
	# He stops within 0.25 m of his spot (Steering.seek), so 1.8 m out reads about 1.6 m.
	_check("keeper: comes off his line as an attacker with the ball closes in", near > far + 0.4,
		"near=%.2f far=%.2f" % [near, far])


## How far off his line the keeper stands after 3 s with an attacker holding the ball at `at`.
func _keeper_line_distance(at: Vector3) -> float:
	var setup := _setup(at)
	var ctx: MatchContext = setup[0]
	var keeper: Player = setup[4]
	for i in range(180):
		keeper.intent = KeeperAI.intent_for(keeper, DT, ctx)
		keeper.move(DT, ctx.court, false)
	return ctx.court.half_length - keeper.position.x


func _test_ai_choice() -> void:
	var setup := _setup(Vector3(8.0, 0.0, 0.0), 3.0)
	var ctx: MatchContext = setup[0]
	var shooter: Player = setup[1]
	var home: Team = setup[2]
	home.tuning.chip_tendency = 1.0
	home.tuning.curl_tendency = 0.0
	home.tuning.low_tendency = 0.0
	var out_choice := AiShots.choose(shooter, ctx, 10.0)
	setup = _setup(Vector3(8.0, 0.0, 0.0), 0.5)
	ctx = setup[0]
	shooter = setup[1]
	home = setup[2]
	home.tuning.chip_tendency = 1.0
	home.tuning.curl_tendency = 0.0
	home.tuning.low_tendency = 0.0
	var line_choice := AiShots.choose(shooter, ctx, 10.0)
	_check("AI: chips a keeper off his line, not one on it", out_choice == "chip" and line_choice == "",
		"out=%s line=%s" % [out_choice, line_choice])
	var charge := AiShots.charge(shooter, ctx, "curl", Vector3.ZERO, 0.5)
	_check("AI: a curled shot gets about the ideal power, below the red end",
		absf(charge - ShotTypes.curl_ideal_power(shooter, ctx)) <= home.tuning.shot_power_error + 0.001 and charge < 0.85,
		"charge=%.2f" % charge)


## SHOOT held with a slide down, then released with no slide: still a low shot (kept from the hold).
func _test_held_shot_type() -> void:
	var setup := _setup(Vector3(6.0, 0.0, 0.0))
	var ctx: MatchContext = setup[0]
	var shooter: Player = setup[1]
	for i in range(45):
		if ctx.possession.holder != shooter:
			break
		var intent := PlayerIntent.new()
		intent.move = Vector3.RIGHT
		intent.shoot_held = i < 30
		intent.shot_type = "low" if i < 30 else ""
		shooter.intent = intent
		shooter.handling.update(DT, shooter, ctx)
	_check("held SHOOT: the slide's shot type is kept for the release", ctx.possession.holder != shooter
		and absf(ctx.ball.velocity.y) < 0.01 and ctx.ball.velocity.x > 8.0, "v=%s" % ctx.ball.velocity)


func _radius() -> float:
	return float(Config.get_value("ball", "radius", 0.11))


## Which shot plays at which power (the user's choice): a hard shot above half of the bar, the strong one at half and
## below, the light one for a short press; and only for a shot with no slide.
func _test_hard_shot() -> void:
	_check("a short press keeps the light shot", KickSwing.action_for("shot", false, 0.1, "") == "kick")
	_check("half of the bar plays the strong shot", KickSwing.action_for("shot", false, 0.5, "") == "kick_power"
		and KickSwing.action_for("shot", false, 0.3, "") == "kick_power")
	_check("above half of the bar, a hard shot", KickSwing.action_for("shot", false, 0.51, "") == "kick_hard")
	_check("a slide on SHOOT keeps its own movement", KickSwing.action_for("shot", false, 0.9, "low") == "kick_placed"
		and KickSwing.action_for("shot", false, 0.9, "chip") == "chip")
	for action: String in ["kick_power", "kick_hard_b", "kick_hard_c", "kick_hard_jog"]:
		var setup: Dictionary = (Config.get_value("body", "model_clips", {}) as Dictionary)[action]
		var clip := ModelLibrary.animation_named(str(setup["scene"]), str(setup["anim"]))
		_check("%s has its own movement" % action, clip != null and clip.length > float(setup["start"]))


## The game varies the hard shots: only movements that exist, never the same one twice in a row when another suits as
## well, the one that suits his stride first, and the same match plays the same.
func _test_hard_shots_vary() -> void:
	var clips: Dictionary = Config.get_value("body", "model_clips", {})
	for which: String in Config.get_value("animation", "hard_shots", {}):
		_check("%s is a recorded movement" % which, clips.has(which))
	var all := (Config.get_value("animation", "hard_shots", {}) as Dictionary).keys()
	const JOG := "kick_hard_jog"
	for speed: float in [3.7, 6.0]:
		var jogs := speed < 5.0
		var recent: Array[String] = []
		var seen := {}
		var twice := 0
		for i in range(30):
			var which := HardShot.choose(fposmod(i * 0.37, 1.0), 1.0 if i % 3 else -1.0, 1.0, false, recent, speed)
			if not recent.is_empty() and recent[-1] == which:
				twice += 1
			recent.append(which)
			seen[which] = true
		_check("at %.1f m/s, every hard shot is seen, the one for a jog only at a jog" % speed,
			all.all(func(which: String) -> bool: return seen.has(which) == (jogs or which != JOG)), str(seen.keys()))
		_check("at %.1f m/s, never the same one twice in a row" % speed, twice == 0, str(recent))
		if jogs:
			_check("at a jog, his own shot every second time", recent[0] == JOG and recent.count(JOG) == 15, str(recent))
	_check("the shot for a jog never first time, walking or standing", not JOG in [HardShot.choose(0.0, 1.0, 1.0, true, [] as Array[String], 3.7),
		HardShot.choose(0.0, 1.0, 1.0, false, [] as Array[String], 1.6), HardShot.choose(0.0, 1.0, 0.0, false, [] as Array[String], 0.0)])
	for first_time: bool in [true, false]:
		var one := HardShot.choose(0.0, 1.0, 0.0, first_time, [] as Array[String])
		var last: Array[String] = [one]
		_check("standing or first time, another one suits after it", HardShot.choose(0.0, 1.0, 0.0, first_time, last) != one)


## Any player shoots with either leg when it is asked (PlayerIntent.kick_foot), with the same ball; without asking, with
## his good one, whatever he used before.
func _test_either_leg() -> void:
	for good: String in ["right", "left"]:
		var ball: Array[Vector3] = []
		for asked: float in [1.0, -1.0, 0.0]:
			var setup := _setup(Vector3(6.0, 0.0, 0.0))
			var ctx: MatchContext = setup[0]
			var shooter: Player = setup[1]
			shooter.preferred_foot = good
			var side := _shot_side(ctx, shooter, asked)
			ball.append(ctx.ball.velocity)
			var wanted := asked if asked != 0.0 else -1.0 if good == "left" else 1.0
			_check("a %s-footed player, leg asked %d: the shot has that leg" % [good, int(asked)], side == wanted, "side %s" % side)
			_check("the leg asked for is forgotten after the shot", shooter.handling.kick_foot == 0.0)
		_check("the leg changes the look only, not the ball", ball[0].is_equal_approx(ball[1]) and ball[0].is_equal_approx(ball[2]), str(ball))


## Holds and releases SHOOT; the leg is asked only on the first frames. Returns the side of the movement.
func _shot_side(ctx: MatchContext, shooter: Player, asked: float) -> float:
	var side := 0.0
	for i in range(80):
		var intent := PlayerIntent.new()
		intent.shoot_held = i < 35
		intent.kick_foot = asked if i < 5 else 0.0
		shooter.intent = intent
		shooter.handling.update(DT, shooter, ctx)
		if shooter._animator.playing("kick_hard"):
			side = shooter._animator.side
	return side


## A curled shot on the run across the goal, from both wings and for both good legs: the leg whose inside bends the ball
## that way, C's movement, and at the ideal power it goes in from anywhere (no aim error here).
func _test_curl_from_the_wings() -> void:
	for wing: float in [-1.0, 1.0]:
		for good: String in ["right", "left"]:
			var out := 0
			var side := 0.0
			for at: Vector3 in [Vector3(16.0, 0.0, 9.0), Vector3(13.0, 0.0, 6.0), Vector3(7.0, 0.0, 9.0), Vector3(10.0, 0.0, 3.0)]:
				var setup := _setup(Vector3(at.x, 0.0, at.z * wing))
				var ctx: MatchContext = setup[0]
				var shooter: Player = setup[1]
				shooter.preferred_foot = good
				var way := Vector3(0.0, 0.0, -wing)
				shooter.reset_to(shooter.position, way)
				ctx.ball.place(shooter.position + way * 0.45 + Vector3.UP * _radius())
				ctx.possession.take(shooter, ctx.ball)
				var held := roundi(ShotTypes.curl_ideal_power(shooter, ctx) * 0.9 / DT)
				for i in range(held + 60):
					shooter.intent = PlayerIntent.new()
					shooter.intent.move = way
					shooter.intent.shoot_held = i < held
					shooter.intent.shot_type = "curl"
					shooter.intent.kick_foot = -1.0
					shooter.move(DT, ctx.court, ctx.possession.holder == shooter)
					shooter.handling.update(DT, shooter, ctx)
					if ctx.possession.holder == null:
						break
					ctx.ball.step(DT)
				if shooter._animator.clip == "kick_curl":
					side = shooter._animator.side
				var cross: Vector3 = _flight(ctx)["cross"]
				# The ball bends to the side of the other leg: toward the middle, back from wide of the far post.
				if cross == Vector3.INF or absf(cross.z) > ctx.court.half_goal_width - _radius() or cross.y > ctx.court.goal_height - _radius():
					out += 1
			_check("curl from the %s wing, a %s-footed player: %s leg" % ["left" if wing < 0.0 else "right", good, "right" if wing < 0.0 else "left"], side == -wing, "side %s" % side)
			_check("curl from the %s wing: in the goal at the ideal power" % ("left" if wing < 0.0 else "right"), out == 0, "%d of 4 out" % out)


## The slide toward the near post: the same leg as for the far one, the ball bends out to it and goes in beside it, for
## both teams; the post does not change while he takes his last step; without a side asked (the computer) it is the far one.
func _test_curl_near_post() -> void:
	for wing: float in [-1.0, 1.0]:
		for slide: float in [-1.0, 1.0]:
			var near := slide == wing
			var out := 0
			var name := "curl from the %s wing, slide %s" % ["left" if wing < 0.0 else "right", "left" if slide < 0.0 else "right"]
			for at: Vector3 in [Vector3(16.0, 0.0, 9.0), Vector3(13.0, 0.0, 6.0), Vector3(7.0, 0.0, 9.0), Vector3(10.0, 0.0, 3.0)]:
				var setup := _setup(Vector3(at.x, 0.0, at.z * wing))
				var ctx: MatchContext = setup[0]
				var shooter: Player = setup[1]
				var way := Vector3(0.0, 0.0, -wing)
				shooter.reset_to(shooter.position, way)
				ctx.ball.place(shooter.position + way * 0.45 + Vector3.UP * _radius())
				ctx.possession.take(shooter, ctx.ball)
				shooter.handling.curl_to = slide
				var held := roundi(ShotTypes.curl_ideal_power(shooter, ctx) * 0.9 / DT)
				for i in range(held + 60):
					shooter.intent = PlayerIntent.new()
					shooter.intent.move = way
					shooter.intent.shoot_held = i < held
					# The finger is up after the release: the side stays the one of the slide.
					shooter.intent.shot_type = "curl" if i < held else ""
					shooter.intent.curl_to = slide if i < held else 0.0
					shooter.move(DT, ctx.court, ctx.possession.holder == shooter)
					shooter.handling.update(DT, shooter, ctx)
					if ctx.possession.holder == null:
						break
					ctx.ball.step(DT)
				var leg := shooter._animator.side
				var from := ctx.ball.position
				var straight := from.z + ctx.ball.velocity.z / ctx.ball.velocity.x * (ctx.court.half_length - from.x)
				var cross: Vector3 = _flight(ctx)["cross"]
				var in_goal := cross != Vector3.INF and absf(cross.z) < ctx.court.half_goal_width - _radius() and cross.y < ctx.court.goal_height - _radius()
				# Both bend to the side he comes from: his right leg from the left wing.
				if not in_goal or signf(cross.z) != slide or leg != -wing or (cross.z - straight) * wing <= 0.2:
					out += 1
			_check("%s: in beside the %s post, bent the same way" % [name, "near" if near else "far"], out == 0, "%d of 4 not" % out)
	var setup := _setup(Vector3(13.0, 0.0, -6.0))
	var ctx: MatchContext = setup[0]
	var shooter: Player = setup[1]
	_check("curl: no side asked is the far post", ShotTypes.curl_side(shooter, ctx) == 1.0)
	shooter.handling.curl_to = -1.0
	_check("curl: the left post for a team that attacks to the right", ShotTypes.curl_target(shooter, ctx).z < -0.5)
	shooter.team.attack_sign = -1.0
	_check("curl: his left post is the other one when his team attacks to the left", ShotTypes.curl_target(shooter, ctx).z > 0.5)
