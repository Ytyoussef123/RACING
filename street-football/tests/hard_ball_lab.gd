extends "res://tests/back_pass_lab.gd"
## A pass on the ground comes to each man of the user's crew, soft to very hard, from in front, from the side, from behind and
## across his way; the person's stick is let go, held, or he runs. Does the ball stay his, and how far does it get from him?
##   godot --headless --path . res://tests/hard_ball_lab.tscn -- [who=keeper] [only=stick] [show=1] [kick=1]
## The pass is hit from 8 places a few centimeters apart: at 15 m/s a ball goes 25 cm between two steps of the game, and what
## happens depends on where it is when he takes it. Prints "HARD BALL" lines (measures only; hard_ball_test makes checks of it).
## kick=1: PASS is tapped as the ball comes (`taps`, seconds from the moment it is his): does the ball leave, and when?

const MEN := ["moussa_kandere", "leon_achterbosch", "arjun_malhovar", "ilyes_benzerrak", "keeper"]
## from: where the ball comes from (degrees off the way he looks, 0: in front); stick: the way the thumb asks, seen the same way
## (null: let go), all the time or once the ball is his (then); runs: he is already on his way when the pass leaves.
const BALLS := {
	"stick let go": {"from": 0.0},
	"stick let go, from the side": {"from": 70.0},
	"stick let go, from behind": {"from": 180.0},
	"stick held to the ball": {"from": 0.0, "stick": 0.0},
	"stick held to a side": {"from": 0.0, "stick": 90.0},
	"stick held on, same way as the ball": {"from": 0.0, "stick": 180.0},
	"runs, ball from in front": {"from": 0.0, "stick": 0.0, "runs": true},
	"runs, ball across": {"from": 75.0, "stick": 0.0, "runs": true},
	"runs, ball from behind": {"from": 155.0, "stick": 0.0, "runs": true},
	"runs, lets go as it comes": {"from": 0.0, "stick": 0.0, "runs": true, "lets_go": true},
}
const SPEEDS := [9.0, 12.0, 15.0, 18.0, 21.0, 24.0]
const TAPS := [-0.25, 0.0, 0.1, 0.25]
const PLACES := 8
const HERE := Vector3(0.0, 0.0, 3.0)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		_args[parts[0]] = parts[1] if parts.size() > 1 else ""
	_open_crew()
	for name: String in BALLS:
		if not name.begins_with(str(_args.get("only", ""))):
			continue
		if _args.has("kick"):
			_kicks(name)
			continue
		for who: String in MEN:
			if who != str(_args.get("who", who)):
				continue
			var line := PackedStringArray()
			for speed: float in SPEEDS:
				var sum := tally(name, who, speed)
				line.append("%2.0f m/s %d/%d lost, %.2f m" % [speed, sum["lost"], sum["runs"], sum["far"]])
			print("HARD BALL %s | %s: %s" % [name, who, " | ".join(line)])
	print("HARD BALL LAB DONE")
	get_tree().quit()


## The user's own crew at home.
func _open_crew() -> void:
	SaveGame.in_memory = true
	SaveGame.start_new()
	_open(SaveGame.MY_CREW_ID, str(_args.get("court", "cage_concrete")))


## All the places for one man and one speed: {"runs", "lost" (no longer his within a second, or never his), "far" (m, on average
## the farthest it got from him in that second)}.
func tally(name: String, who: String, speed: float) -> Dictionary:
	var sum := {"runs": 0, "lost": 0, "far": 0.0}
	for i in range(PLACES):
		var told: Array[String] = []
		var end := receive(BALLS[name], who, speed, i, INF, told)
		if end.is_empty():
			continue
		sum["runs"] += 1
		sum["lost"] += 1 if end["lost"] else 0
		sum["far"] += float(end["far"])
		if end["lost"] and int(_args.get("show", "0")) > 0:
			_args["show"] = str(int(_args["show"]) - 1)
			print("  %s %s %.0f m/s place %d\n    %s" % [name, who, speed, i, "\n    ".join(told)])
	sum["far"] /= maxf(1.0, sum["runs"])
	return sum


func man(who: String) -> Player:
	var home: Team = _game.ctx.teams[0]
	if who == "keeper":
		return home.keeper
	for p in home.players:
		if p.profile != null and p.profile.id == who:
			return p
	return null


func _kicks(name: String) -> void:
	for tap: float in TAPS:
		var line := PackedStringArray()
		for speed: float in SPEEDS:
			var left := 0
			var runs := 0
			var after := 0.0
			for who: String in MEN:
				for i in range(PLACES):
					var end := receive(BALLS[name], who, speed, i, tap)
					if end.is_empty():
						continue
					runs += 1
					if end["left"] >= 0.0:
						left += 1
						after += end["left"]
			line.append("%2.0f m/s %d/%d leave, %.2f s after" % [speed, left, runs, after / maxf(1.0, left)])
		print("HARD BALL KICK %s, PASS %+.2f s: %s" % [name, tap, " | ".join(line)])


## Plays one ball: {"lost", "far", "left" (seconds from the tap until the ball leaves his foot, -1: it does not)}; {} when the
## ball never comes near him. `tap`: seconds after the ball is his (INF: no tap).
func receive(ball: Dictionary, who: String, speed: float, place: int, tap: float = INF, told: Array[String] = []) -> Dictionary:
	var ctx: MatchContext = _game.ctx
	var him := serve(ball, who, speed, place)
	var had := -1
	var far := 0.0
	var pressed := -1
	var near := false
	for step in range(150):
		var now := since(him, step, had)
		thumb(ball, him, now, had >= 0)
		if pressed < 0 and now >= tap:
			pressed = step
		_thumbs.next.pass_pressed = pressed >= 0 and step == pressed
		_game._physics_process(DT)
		_others_stay(him)
		var dist := him.flat_distance_to(ctx.ball.position)
		near = near or dist < 1.2
		if ctx.possession.last_kicker == him:
			return {"lost": false, "far": far, "left": (step - pressed) * DT if pressed >= 0 else -1.0}
		if had < 0 and ctx.possession.holder == him:
			had = step
		if dist < 2.5:
			told.append("%3d ball %.2f m away, %.1f m/s | he goes %.1f m/s%s" % [step, dist, ctx.ball.horizontal_speed(), Steering.flat(him.motion.velocity).length(), " HIS" if ctx.possession.holder == him else ""])
		if had >= 0:
			far = maxf(far, dist)
			if ctx.possession.holder != him:
				return {"lost": true, "far": maxf(far, 2.4), "left": -1.0}
			if step - had >= 60 and pressed < 0:
				return {"lost": false, "far": far, "left": -1.0}
		elif near and dist > 2.0:
			break
	return {"lost": true, "far": 2.4, "left": -1.0} if near else {}


## Everybody at his place, the pass just hit. Returns the man it goes to.
func serve(ball: Dictionary, who: String, speed: float, place: int) -> Player:
	var ctx: MatchContext = _game.ctx
	var home: Team = ctx.teams[0]
	var him := man(who)
	var at := HERE if who != "keeper" else Vector3(home.own_goal_x(ctx.court) + home.attack_sign * 2.5, 0.0, 0.0)
	_game.flow.start(180.0)
	_game._celebration = null
	ctx.rng.seed = 7
	var i := 0
	for p in ctx.all_players:
		if p != him:
			p.reset_to(Vector3(lerpf(-0.42, 0.42, i / 8.0) * ctx.court.length, 0.0, -ctx.court.half_width + 0.6), Vector3.BACK)
			i += 1
	var looks := Vector3(home.attack_sign, 0.0, 0.0)
	var from := looks.rotated(Vector3.UP, deg_to_rad(float(ball["from"])))
	him.reset_to(at, looks)
	var mate: Player = home.outfield().filter(func(p: Player) -> bool: return p != him)[0]
	# He meets it at his running pace: the pass is hit where he will be.
	var pace := him.motion.top_speed(false) if ball.has("runs") else 0.0
	var away := 10.0 + place * 0.045
	mate.reset_to(at + looks * pace * away / speed + from * away, -from)
	if ball.has("runs"):
		him.motion.velocity = looks * pace
	ctx.possession.reset(ctx.ball)
	ctx.ball.place(mate.position - from * 0.5 + Vector3.UP * ctx.ball.radius)
	ctx.possession.take(mate, ctx.ball)
	for team in ctx.teams:
		team.brain.reset()
	_game._human = HumanControl.new(home)
	_game._human.select(him)
	ctx.possession.kicked(mate, him, ctx.ball, "pass")
	mate.handling.block_control(3.0)
	# The ground takes a little of its speed on the way: hit so that it comes with `speed`.
	ctx.ball.kick(-from * (speed + 0.35 * away), 0.0)
	_thumbs.next = PlayerIntent.new()
	return him


## Seconds since the ball is his (`had`: the step he took it, -1: not yet); below 0 until it is at his foot.
func since(him: Player, step: int, had: int) -> float:
	if had >= 0:
		return (step - had) * DT
	var left := FirstTouch.seconds_to_foot(him, _game.ctx)
	return -left if left >= 0.0 else -INF


## What the thumb does now.
func thumb(ball: Dictionary, him: Player, now: float, his: bool) -> void:
	_thumbs.next = PlayerIntent.new()
	if not ball.has("stick") or ball.has("lets_go") and now > -0.15:
		return
	if ball.has("runs") or his or now > -0.2:
		_thumbs.next.move = Vector3(him.team.attack_sign, 0.0, 0.0).rotated(Vector3.UP, deg_to_rad(float(ball["stick"])))


func _others_stay(him: Player) -> void:
	for p in _game.ctx.all_players:
		if p != him:
			p.position.z = minf(p.position.z, -_game.ctx.court.half_width + 1.0)
