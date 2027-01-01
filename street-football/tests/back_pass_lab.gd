extends Node
## Back passes to our own keeper with nobody near, played by a person in the real match (his finger
## taps or holds PASS, his stick stays or is let go): how many end in our own goal?
##   godot --headless --path . res://tests/back_pass_lab.tscn -- [from=0] [crews=2] [show=5] [court=city_night] [only=tap]
## Prints one "BACK PASS" line per case, and the first `show` own goals in detail (measures only).
## tests/back_pass_test.gd makes checks of it, tests/back_pass_film.gd films one.

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0
const SECONDS := 4.0
## What the person does: how long PASS is down (steps), and how long his stick points at the keeper
## after that. "running": he runs toward the keeper when he passes.
const CASES := {
	"tap, stick let go": {"down": 6, "stick": 3},
	"tap, stick stays": {"down": 6, "stick": 999},
	"tap, stick lifted then back on our goal": {"down": 6, "stick": 3, "again": 80},
	"tap on the run, stick stays 0.4 s": {"down": 6, "stick": 24, "running": true},
	"tap on the run, stick stays": {"down": 6, "stick": 999, "running": true},
	"held half, stick stays 0.4 s": {"down": 36, "stick": 24},
	"held full, stick let go": {"down": 60, "stick": 3},
	"held full, stick stays": {"down": 60, "stick": 999},
	"through, stick stays 0.4 s": {"down": 6, "stick": 24, "button": "through"},
	"in the air half, stick stays 0.4 s": {"down": 18, "stick": 24, "lofted": true},
	"computer": {"down": 0, "stick": 0, "computer": true},
}
const CREWS := ["concrete_kings", "rooftop_rebels"]


## The person's thumbs.
class Thumbs extends HumanInput:
	var next := PlayerIntent.new()

	func read(_attacking: bool, _clearing: bool = false) -> PlayerIntent:
		return next


var _game: Node
var _thumbs: Thumbs
var _args := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		_args[parts[0]] = parts[1] if parts.size() > 1 else ""
	var show_left := int(_args.get("show", "0"))
	for crew in CREWS.slice(int(_args.get("from", "0")), int(_args.get("crews", "2"))):
		_open(crew, str(_args.get("court", "cage_concrete")))
		for name: String in CASES:
			if not name.begins_with(str(_args.get("only", ""))):
				continue
			var count := _count(CASES[name], show_left)
			show_left = maxi(0, show_left - int(count["own"]) - int(count["other"]))
			print("BACK PASS %s | %s: %s" % [crew, name, count])
		_game.free()
	print("BACK PASS LAB DONE")
	get_tree().quit()


## A real match, stepped by hand, with a person on the home side.
func _open(crew: String, court: String) -> void:
	MatchSetup.test_mode = true
	MatchSetup.test_seed = 5
	MatchSetup.test_match_seconds = 100000.0
	MatchSetup.home_team_id = crew
	MatchSetup.away_team_id = "harbor_hounds"
	MatchSetup.court_id = court
	_game = MATCH_SCENE.instantiate()
	add_child(_game)
	_game.process_mode = Node.PROCESS_MODE_DISABLED
	for p: Player in _game.ctx.teams[0].players:
		p.motion.speed_factor = 1.0
	_thumbs = Thumbs.new(_game._touch)
	_game.set("_input", _thumbs)


## One case from every place: {"runs", "own" (own goals), "taken" (the keeper has it), "other"}.
func _count(case: Dictionary, show: int = 0) -> Dictionary:
	var result := {"runs": 0, "own": 0, "taken": 0, "other": 0}
	for d: float in [5.0, 8.0, 11.0, 14.0, 17.0, 20.0]:
		for angle: float in [-60.0, -40.0, -20.0, 0.0, 20.0, 40.0, 60.0]:
			var spot := spot_at(d, angle)
			# Holding PASS for a second he runs on: from too near he would run into the goal himself.
			if int(case["down"]) > 40 and d < 10.0:
				continue
			if absf(spot.z) > _game.ctx.court.half_width - 1.0:
				continue
			for run in range(3):
				var told: Array[String] = []
				var end := play(spot, case, run + 1, told)
				result["runs"] += 1
				result[end] += 1
				if end != "taken" and show > 0 and (end == "own" or not _args.has("own")):
					show -= 1
					print("  %s from %.0f m, %.0f degrees\n    %s" % [end.to_upper(), d, angle, "\n    ".join(told)])
	return result


## A place `d` meters from our goal, `angle` degrees off its middle.
func spot_at(d: float, angle: float) -> Vector3:
	var home: Team = _game.ctx.teams[0]
	return Vector3(home.own_goal_x(_game.ctx.court), 0.0, 0.0) \
		+ Vector3(home.attack_sign, 0.0, 0.0).rotated(Vector3.UP, deg_to_rad(angle)) * d


## Places everybody: the passer with the ball at `spot`, our keeper where he stands, nobody near.
func set_up(spot: Vector3, case: Dictionary, dice: int) -> Player:
	var ctx: MatchContext = _game.ctx
	var home: Team = ctx.teams[0]
	var away: Team = ctx.teams[1]
	var s := home.attack_sign
	var goal := Vector3(home.own_goal_x(ctx.court), 0.0, 0.0)
	_game.flow.start(180.0)
	_game._celebration = null
	_game._message_left = 0.0
	ctx.rng.seed = dice * 101
	for i in range(5):
		home.players[i].reset_to(Vector3(s * (4.0 + i), 0.0, -9.0 + i * 4.0), Vector3(s, 0.0, 0.0))
		away.players[i].reset_to(Vector3(s * (10.0 + i), 0.0, 8.0 - i * 4.0), Vector3(-s, 0.0, 0.0))
	away.keeper.reset_to(-goal * 0.95, Vector3(-s, 0.0, 0.0))
	home.keeper.reset_to(goal + (spot - goal).normalized(), (spot - goal).normalized())
	var passer: Player = home.outfield()[0]
	var way := (goal - spot).normalized() if case.has("running") else Vector3(s, 0.0, 0.0)
	passer.reset_to(spot, way)
	ctx.possession.reset(ctx.ball)
	ctx.ball.place(spot + way * 0.5 + Vector3.UP * ctx.ball.radius)
	ctx.possession.take(passer, ctx.ball)
	for team in ctx.teams:
		team.brain.reset()
	_game._human = null if case.has("computer") else HumanControl.new(home)
	if _game._human != null:
		_game._human.select(passer)
	_thumbs.next = PlayerIntent.new()
	return passer


## What the person's thumbs do at `step`: he waits (or runs) a third of a second, then passes.
func thumbs_at(step: int, case: Dictionary, passer: Player) -> PlayerIntent:
	var intent := PlayerIntent.new()
	var keeper: Player = passer.team.keeper
	var pressed := 20
	var lifted := pressed + int(case["down"])
	if step >= (0 if case.has("running") else pressed - 6) and step < lifted + int(case["stick"]):
		intent.move = _aim_from(passer, keeper)
	if case.has("again") and step > int(case["again"]):
		intent.move = Vector3(-passer.team.attack_sign, 0.0, 0.0)
	var down := step >= pressed and step < lifted
	intent.pass_held = down and case.get("button", "pass") == "pass"
	intent.through_held = down and case.get("button", "pass") == "through"
	intent.pass_lofted = down and case.has("lofted")
	return intent


var _stick := Vector3.ZERO


## The stick points from the passer to the keeper; it stays so once the ball has left.
func _aim_from(passer: Player, keeper: Player) -> Vector3:
	if _game.ctx.possession.holder == passer:
		_stick = Steering.flat(keeper.position - passer.position).normalized()
	return _stick


## Plays one back pass: "own", "taken" (he still has it a second later) or "other".
func play(spot: Vector3, case: Dictionary, dice: int, told: Array[String] = []) -> String:
	var passer := set_up(spot, case, dice)
	var ctx: MatchContext = _game.ctx
	var keeper: Player = passer.team.keeper
	var goals: int = _game.flow.scores[1]
	var held := 0
	for step in range(int(SECONDS / DT)):
		_thumbs.next = thumbs_at(step, case, passer)
		if case.has("computer") and step == 20:
			# The computer's own pass (its players choose it themselves in a match).
			passer.handling._asked._queue(passer.handling, "pass", Kicks.AUTO, _aim_from(passer, keeper), true)
			passer.handling._asked._queued_mate = keeper
		_game._physics_process(DT)
		if step % 6 == 0:
			var ball := ctx.ball
			told.append("%.1f s ball %.2f, %.2f, %.1f m high, %.1f m/s | keeper %.2f, %.2f at %.1f m/s, %.2f m away%s" % [step * DT, ball.position.x,
				ball.position.z, ball.position.y, ball.horizontal_speed(), keeper.position.x, keeper.position.z, Steering.flat(keeper.motion.velocity).length(),
				keeper.flat_distance_to(ball.position), " HAS IT" if ctx.possession.holder == keeper else ""])
		if _game.flow.scores[1] > goals:
			return "own"
		held += 1 if ctx.possession.holder == keeper else 0
		if held > 90:
			return "taken"
	return "taken" if held > 0 else "other"
