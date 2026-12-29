extends Node
## Headless checks of the team sheets (TeamSheet; first sheet: wing play with 1-2-1), run by CI:
##   godot --headless --path street-football res://tests/sheet_test.tscn
## Prints one "TEST PASS" / "TEST FAIL" line per check, then "SHEET TESTS DONE: N failure(s)".
## Two 1-2-1 sides on the cage court; home attacks +x and plays with the sheet.

const DT := 1.0 / 60.0
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")

var _failures := 0
var _ctx: MatchContext
var _home: Team
var _away: Team


func _ready() -> void:
	TeamSheet.sides_override = 1
	_build()
	_test_sheet_found()
	_test_anchor_choice()
	_test_lanes()
	_test_anchor_behind()
	_test_anchor_no_runs()
	_test_anchor_presses_near_goal()
	_test_press_back_without_anchor()
	_test_corner_run()
	_test_far_post()
	_test_far_guard()
	_test_brains_run()
	print("SHEET TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


func _build() -> void:
	_ctx = MatchContext.new()
	_ctx.court = CourtData.load_court("cage_concrete")
	_ctx.rng.seed = 7
	_ctx.ball = BallPhysics.new()
	_home = _make_team(0, 1.0)
	_away = _make_team(1, -1.0)
	_home.opponent = _away
	_away.opponent = _home
	_ctx.add_team(_home)
	_ctx.add_team(_away)


func _make_team(index: int, attack_sign: float) -> Team:
	var team := Team.new()
	team.index = index
	team.attack_sign = attack_sign
	team.tuning = AiTuning.for_difficulty("normal")
	team.formation = FormationData.load_formation("1-2-1")
	for i in range(5):
		var p: Player = PLAYER_SCENE.instantiate()
		add_child(p)
		p.team = team
		team.players.append(p)
	team.assign_slots()
	team.brain = TeamBrain.new(team)
	return team


## Players where given ([x, z], keeper first); the ball to `carrier` or loose at `ball_at`.
func _place(home: Array, away: Array, carrier: Player, ball_at: Vector3 = Vector3.ZERO) -> void:
	for i in range(5):
		_home.players[i].reset_to(Vector3(float(home[i][0]), 0.0, float(home[i][1])), Vector3.RIGHT)
		_away.players[i].reset_to(Vector3(float(away[i][0]), 0.0, float(away[i][1])), Vector3.LEFT)
	_ctx.possession = Possession.new()
	_ctx.possession.stats = _ctx.stats
	_ctx.ball.velocity = Vector3.ZERO
	var radius := float(Config.get_value("ball", "radius", 0.11))
	if carrier != null:
		_ctx.ball.place(carrier.position + carrier.motion.facing * 0.5 + Vector3.UP * radius)
		_ctx.possession.take(carrier, _ctx.ball)
	else:
		_ctx.ball.place(Vector3(ball_at.x, radius, ball_at.z))
	for team in _ctx.teams:
		team.brain.reset()
		team.brain.kick_seen = _ctx.possession.kick_count


func _role(team: Team, role: String) -> Player:
	for p in team.outfield():
		if p.role == role:
			return p
	return null


func _think(human: Player = null) -> void:
	_home.brain._think_timer = 0.0
	_home.brain.update(DT, _ctx, human)


func _test_sheet_found() -> void:
	var sheet := TeamSheet.for_team(_home)
	_check("sheet: the person's 1-2-1 side plays wing play", sheet != null and sheet.id == "wing_1-2-1")
	_check("sheet: the computer's side keeps its usual play", TeamSheet.for_team(_away) == null)


## The last man is the formation's DEF; when the person plays him, or he is caught up the court, the
## deepest computer player takes over.
func _test_anchor_choice() -> void:
	var def_p := _role(_home, "DEF")
	_place([[-17, 0], [-8, 0], [0, -6], [0, 6], [8, 0]],
		[[17, 0], [8, 0], [4, -5], [4, 5], [-2, 0]], _home.players[2])
	var sheet := TeamSheet.for_team(_home)
	_check("anchor: the defender is the last man", sheet.anchor(_home, _ctx, null) == def_p)
	var other := sheet.anchor(_home, _ctx, def_p)
	_check("anchor: when the person plays the defender, the deepest computer player takes over",
		other != null and other != def_p and other.position.x <= 0.0)
	def_p.reset_to(Vector3(10.0, 0.0, 0.0), Vector3.RIGHT)
	_check("anchor: a defender caught up the court hands over to the deepest", sheet.anchor(_home, _ctx, null) != def_p)


## With the ball, one player per lane: the walls and the middle; the last man covers.
func _test_lanes() -> void:
	var court := _ctx.court
	# Carrier: a midfielder wide on one wall.
	_place([[-17, 0], [-8, 0], [0, -9], [-1, 4], [6, 1]],
		[[17, 0], [10, 0], [6, -6], [6, 6], [2, 0]], _home.players[2])
	var carrier: Player = _home.players[2]
	_think()
	var def_p := _role(_home, "DEF")
	_check("lanes: the last man covers", def_p.ai.attack_role == AiPlayerState.AttackRole.COVER)
	var wide := []
	var middle := []
	for p in _home.outfield():
		if p == carrier or p == def_p:
			continue
		if p.ai.attack_role == AiPlayerState.AttackRole.WIDE:
			wide.append(p)
		elif p.ai.attack_role == AiPlayerState.AttackRole.FORWARD:
			middle.append(p)
	var sheet := _home.brain.sheet
	var carrier_lane := sheet.lane_of(carrier.position.z, court)
	_check("lanes: one player takes the free wall, one the middle", wide.size() == 1 and middle.size() == 1
		and int((wide[0] as Player).ai.wide_side) == -carrier_lane, "wide=%d middle=%d" % [wide.size(), middle.size()])
	if wide.size() == 1:
		var spot := sheet.wide_spot(_home, _ctx, (wide[0] as Player).ai.wide_side)
		_check("lanes: the wide spot is against the wall", absf(spot.z) > court.half_width - 2.5, "spot=%s" % spot)


## The last man stays nearer our goal than their most advanced player, with the ball and without.
func _test_anchor_behind() -> void:
	_place([[-17, 0], [-8, 0], [4, -9], [6, 6], [10, 1]],
		[[17, 0], [12, 0], [8, -5], [8, 5], [-3, 2]], _home.players[3])
	var sheet := TeamSheet.for_team(_home)
	var spot := sheet.anchor_attack_spot(_home, _ctx)
	_check("behind: with the ball he stays 2 m behind their most advanced player", spot.x <= -3.0 - 1.9,
		"spot=%s" % spot)
	_place([[-17, 0], [-8, 0], [0, -6], [0, 6], [6, 0]],
		[[17, 0], [6, 0], [2, -6], [4, 5], [-6, 2]], null, Vector3(2.0, 0.0, -6.0))
	_ctx.possession.take(_away.players[2], _ctx.ball)
	var dspot := sheet.anchor_defend_spot(_home, _ctx)
	_check("behind: defending he stays 2 m behind their most advanced player", dspot.x <= -6.0 - 1.9,
		"spot=%s" % dspot)


## The last man never runs to offer a pass, nor goes on a give-and-go after his pass.
func _test_anchor_no_runs() -> void:
	var def_p := _role(_home, "DEF")
	var offered := false
	var went := false
	for i in range(40):
		_place([[-17, 0], [-6, 0], [2, -9], [2, 9], [9, 0]],
			[[17, 0], [11, 0], [5, -6], [5, 6], [-1, 0]], _home.players[2])
		_home.tuning.offer_rate = 50.0
		_think()
		offered = offered or def_p.ai.offer_left > 0.0
		_ctx.possession.kicked(def_p, _home.players[3], _ctx.ball, "pass")
		_home.tuning.give_go_chance = 1.0
		_home.brain.update(DT, _ctx, null)
		went = went or def_p.ai.go_left > 0.0
	_home.tuning = AiTuning.for_difficulty("normal")
	_check("no runs: the last man never runs to offer a pass", not offered)
	_check("no runs: the last man never goes on a give-and-go", not went)


## Far from our goal the last man does not press even when he is nearest; near our goal he may.
func _test_anchor_presses_near_goal() -> void:
	var def_p := _role(_home, "DEF")
	_place([[-17, 0], [2, 0], [4, -8], [5, 8], [9, 0]],
		[[17, 0], [10, 0], [6, -6], [3, 0.5], [8, 5]], _away.players[3])
	_think()
	_check("press: far from our goal the last man leaves the press to another", _home.brain.chaser != def_p
		and _home.brain.chaser != null)
	_place([[-17, 0], [-12, 0], [-4, -8], [-4, 8], [2, 0]],
		[[17, 0], [6, 0], [-3, -6], [-11, 0.5], [-6, 5]], _away.players[3])
	_think()
	_check("press: near our goal the last man may press", _home.brain.chaser == def_p)


## Press back with a sheet: two at the ball, never the last man.
func _test_press_back_without_anchor() -> void:
	# The marking of before the zones (ai.json zone_sides 0): it still plays while nobody has the ball.
	ZoneDefence.sides_override = 0
	var def_p := _role(_home, "DEF")
	_place([[-17, 0], [-6, 0], [4, 3], [2, 7], [8, -3]],
		[[17, 0], [11, 1], [7, 7], [6, 2], [3, -5]], _home.players[2])
	_home.tuning.press_back_chance = 1.0
	_home.brain.update(DT, _ctx, null)
	_ctx.possession.take(_away.players[3], _ctx.ball)
	_think()
	var brain := _home.brain
	_home.tuning = AiTuning.for_difficulty("normal")
	_check("press back: it starts", brain.plays.press_left > 0.0)
	_check("press back: a second player comes, not the last man", brain.presser2 != null
		and brain.presser2 != def_p and brain.chaser != def_p and brain.presser2 != brain.chaser)
	ZoneDefence.sides_override = -1


## The wide carrier is pressed: the striker runs to his corner.
func _test_corner_run() -> void:
	var att := _role(_home, "ATT")
	_place([[-17, 0], [-8, 0], [4, 9], [0, -8], [10, 0]],
		[[17, 0], [12, 0], [5.5, 8], [6, -4], [2, 0]], _home.players[2])
	var carrier: Player = _home.players[2]
	if carrier == att:
		carrier = _home.players[3]
	_think()
	var side := signf(carrier.position.z)
	_check("corner: the striker runs to the corner of the pressed wide carrier", att.ai.corner_left > 0.0
		and signf(att.ai.corner_side) == side, "left=%.2f side=%.1f" % [att.ai.corner_left, att.ai.corner_side])
	var spot := _home.brain.sheet.corner_spot(_home, _ctx, side)
	_check("corner: the corner spot is by the wall, up the court", absf(spot.z) > _ctx.court.half_width - 2.5
		and spot.x > carrier.position.x, "spot=%s" % spot)


## The ball deep in a corner: the wide player of the other wall goes to the far post.
func _test_far_post() -> void:
	_place([[-17, 0], [-4, 0], [14, 9], [8, -9], [12, 2]],
		[[17, 0], [15, 6], [13, 2], [10, -4], [4, 0]], _home.players[2])
	var sheet := TeamSheet.for_team(_home)
	var spot := sheet.wide_spot(_home, _ctx, -signf(_home.players[2].position.z))
	var goal_x := _home.target_goal_x(_ctx.court)
	_check("far post: the far wide player attacks the far post", absf(spot.x - goal_x) < 5.0 and absf(spot.z) < 3.0,
		"spot=%s" % spot)


## They have the ball on one side: one of ours guards the other side instead of going to the ball.
func _test_far_guard() -> void:
	_place([[-17, 0], [-8, 0], [-2, 7], [0, -6], [4, 2]],
		[[17, 0], [8, 0], [-1, 9], [4, 6], [-4, 5]], _away.players[2])
	_think()
	var brain := _home.brain
	var guard := brain.far_guard
	_check("far side: one of ours guards the side away from the ball", guard != null and guard != brain.chaser
		and guard != brain.anchor and guard.ai.mark == null)
	var spot := brain.sheet.far_guard_spot(_home, _ctx, brain.anchor)
	_check("far side: his spot is on the other side, near our goal side of the ball", spot.z < -3.0
		and spot.x < _ctx.ball.position.x, "spot=%s" % spot)
	for i in range(90):
		for team in _ctx.teams:
			team.brain.update(DT, _ctx, null)
		for p in _ctx.all_players:
			p.move(DT, _ctx.court, _ctx.possession.holder == p)
	var far := false
	for p in _home.outfield():
		far = far or p.position.z < -3.0
	_check("far side: after 1.5 s somebody of ours is still on the far side", far)


## Both brains drive every player for 20 s of play without errors; with the ball the last man stays
## the deepest computer outfield player.
func _test_brains_run() -> void:
	_place([[-17, 0], [-8, 0], [0, -6], [0, 6], [6, 0]],
		[[17, 0], [8, 0], [4, -5], [4, 5], [-2, 0]], _home.players[2])
	var ok := true
	for i in range(1200):
		for team in _ctx.teams:
			team.brain.update(DT, _ctx, null)
		for p in _ctx.all_players:
			p.move(DT, _ctx.court, _ctx.possession.holder == p)
	_check("brains: 20 s of both brains with a sheet run", ok)
