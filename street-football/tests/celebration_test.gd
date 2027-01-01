extends Node
## Checks what happens after a goal, from many places of the court: the scorer runs 6 to 9 m, slides no
## farther than a body does, stays on the court, and his teammates come to him before the kick-off and hold him
## (CelebrationGroup), their hands on him; a tap goes straight to the kick-off (SkipTap).
##   godot --headless --path . res://tests/celebration_test.tscn
##   ... -- only=celebrate_knees   (one movement; without it all of them, one after the other)

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0

var _failures := 0
## The celebration that the match plays by itself (_in_the_game), for how long they hold each other, the worst hand and
## how many of these pictures had their bodies worked out on several cores.
var _party: GoalCelebration = null
var _held: float = 0.0
var _off: float = 0.0
var _shared: int = 0


func _ready() -> void:
	MatchSetup.test_mode = true
	var game: Node = MATCH_SCENE.instantiate()
	add_child(game)
	game.process_mode = Node.PROCESS_MODE_DISABLED
	var ctx: MatchContext = game.ctx
	for p in ctx.all_players:
		if p._animator.model == null:
			p.use_model_body()
	var only := ""
	for arg in OS.get_cmdline_user_args():
		only = arg.trim_prefix("only=") if arg.begins_with("only=") else only
	for action: String in Config.get_value("animation", "celebrations", []):
		if not only.is_empty() and action != only:
			continue
		for team in ctx.teams:
			for spot: Vector2 in [Vector2(18.0, 0.5), Vector2(14.0, 7.0), Vector2(15.0, -9.0), Vector2(5.0, 11.0), Vector2(-4.0, 0.0)]:
				_play(ctx, team, action, Vector3(spot.x * team.attack_sign, 0.0, spot.y))
	_skips(game)
	await _in_the_game(game)
	print("CELEBRATION TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _play(ctx: MatchContext, team: Team, action: String, spot: Vector3) -> void:
	RestartPlacer.kickoff(ctx, team.opponent)
	var scorer := RestartPlacer.most_attacking(team)
	_place(team, scorer, spot)
	var party := GoalCelebration.new(ctx, scorer, action)
	var moved := 0.0
	var down_at := -1.0
	var slid := 0.0
	var time := 0.0
	var head_turn := 0.0
	# Counted while he still celebrates.
	var near := 0
	var others := 0
	var held_for := 0.0
	var most_held := 0
	var hands_off := 0.0
	var fastest := 0.0
	var turns := 0.0
	while not party.over() and time < 20.0:
		time += DT
		party.update(DT)
		var from := scorer.position
		var ways := {}
		for p in team.players:
			ways[p] = [p.position, p.motion.facing]
		for p in ctx.all_players:
			p.move(DT, ctx.court, false)
		PlayerCollisions.resolve(ctx)
		if time > 1.0:
			for p in ctx.all_players:
				p.update_look(DT)
				if p.team == team and not p.is_keeper:
					head_turn = maxf(head_turn, _head_turn(p))
			party.settle(DT)
		for p in team.players:
			if p.led:
				fastest = maxf(fastest, p.position.distance_to(ways[p][0]) / DT)
				turns = maxf(turns, absf(rad_to_deg(p.motion.facing.signed_angle_to(ways[p][1], Vector3.UP))) / DT)
		if party.stage == GoalCelebration.Stage.TOGETHER:
			held_for += DT
			most_held = maxi(most_held, team.players.filter(func(p: Player) -> bool: return party.group.holds(p)).size())
			if held_for > 1.2 and held_for < 2.2:
				hands_off = maxf(hands_off, _hand_from(party))
			near = team.players.filter(func(p: Player) -> bool: return p != scorer and p.flat_distance_to(scorer.position) < 2.2).size()
			others = team.opponent.players.filter(func(p: Player) -> bool: return not p.is_keeper and p.flat_distance_to(scorer.position) < 2.5).size()
		if party.stage == GoalCelebration.Stage.MOVE:
			down_at = time if down_at < 0.0 else down_at
			moved += scorer.position.distance_to(from)
			# His knees touch the ground at 0.32 s.
			if time - down_at >= 0.32:
				slid += scorer.position.distance_to(from)
	_check("%s, from %s: the head stays on the shoulders" % [action, spot], head_turn < 85.0, "%.0f degrees" % head_turn)
	var name := "%s, team %d, from %s" % [action, team.index, spot]
	_check(name + ": runs 6 to 9 m first", party.ran > 6.0 and party.ran < 9.0, "%.1f m" % party.ran)
	_check(name + ": then moves less than 3.5 m", moved < 3.5, "%.1f m" % moved)
	if action == "celebrate_knees":
		_check(name + ": slides 1.2 to 1.8 m", slid > 1.2 and slid < 1.8, "%.2f m" % slid)
	_check(name + ": has room around him", absf(scorer.position.x) < ctx.court.half_length - 1.0 \
		and absf(scorer.position.z) < ctx.court.half_width - 1.0, str(scorer.position))
	_check(name + ": teammates beside him", near >= 2, "%d" % near)
	_check(name + ": they hold each other", most_held >= 3 and held_for > 3.0, "%d men, %.1f s" % [most_held, held_for])
	_check(name + ": his hand lies on him", hands_off < 0.05, "%.0f cm" % (hands_off * 100.0))
	_check(name + ": nobody jumps from one place to another", fastest < 9.0 and turns < 460.0, "%.1f m/s, %.0f degrees/s" % [fastest, turns])
	_check(name + ": the kick-off comes 7 to 12 s after the goal", time > 7.0 and time < 12.0, "%.1f s" % time)
	_check(name + ": the other side leaves them alone", others == 0, "%d near" % others)
	_check(name + ": nobody celebrates any more when they go back", team.players.all(func(p: Player) -> bool: return p.is_keeper or p.gesture.is_empty()), "")
	for p in ctx.all_players:
		# Whatever they were doing, the kick-off ends it.
		p.gesture = "up"
		p.animate("celebrate_landed")
		p.update_look(DT)
	RestartPlacer.kickoff(ctx, team.opponent)
	_check(name + ": free again at the kick-off", not scorer.led and scorer.motion.velocity == Vector3.ZERO, "")
	var stuck := 0
	for p in ctx.all_players:
		p.update_look(DT)
		stuck += 0 if p.gesture.is_empty() and p._animator.action.is_empty() and _hands_down(p) else 1
	_check(name + ": nobody keeps his pose at the kick-off", stuck == 0, "%d still in it" % stuck)


## As in an attack: the scorer is there, his teammates are 5 to 14 m behind him.
func _place(team: Team, scorer: Player, spot: Vector3) -> void:
	scorer.reset_to(spot, Vector3(team.attack_sign, 0.0, 0.0))
	var back := 0.0
	for p in team.players:
		if p != scorer and not p.is_keeper:
			back += 4.5
			p.reset_to(Vector3((spot.x * team.attack_sign - back) * team.attack_sign, 0.0, -spot.z + back - 7.0), Vector3(team.attack_sign, 0.0, 0.0))


## How far the middle of the first teammate's palms is from where they should lie on the scorer (m).
func _hand_from(party: GoalCelebration) -> float:
	var p := party.group.first()
	var model := p._animator.model
	var s := model._skeleton
	var far := 0.0
	for hold: Dictionary in party.group._parts._track(party.group, "first")["hands"]:
		var mirrored := party.group._hand < 0.0
		var hand: String = GroupParts._other_side(hold["hand"]) if mirrored else str(hold["hand"])
		var spot := TogetherHands.place_of(party.scorer, GroupParts._other_side(hold["place"]) if mirrored else str(hold["place"]))
		var bone := s.global_transform * s.get_bone_global_pose(int(model._bones[hand.capitalize() + "Hand"]))
		var palm: Array = TogetherHands.body(p)["palm_" + hand]["at"]
		far = maxf(far, (bone * Vector3(palm[0], palm[1], palm[2])).distance_to(spot[0]) - float(Config.get_value("celebration", "group_pat_height", 0.05)))
	return far


## A tap goes straight to the kick-off; a finger that was already down, a slide of the finger and the pause button do not.
func _skips(game: Node) -> void:
	var ctx: MatchContext = game.ctx
	var tap: SkipTap = game._show._tap
	var skipped := [0]
	tap.tapped.connect(func() -> void: skipped[0] += 1)
	var finger := func(down: bool, at: Vector2) -> void:
		var event := InputEventScreenTouch.new()
		event.pressed = down
		event.position = at
		tap._input(event)
	RestartPlacer.kickoff(ctx, ctx.teams[1])
	var party := GoalCelebration.new(ctx, RestartPlacer.most_attacking(ctx.teams[0]), "celebrate")
	game._touch.show()
	game._show.begin(party, game._camera, ctx.court, game._hud.corner_buttons())
	finger.call(true, Vector2(400, 300))
	finger.call(false, Vector2(400, 300))
	_check("skip: not by the finger that was still playing", skipped[0] == 0 and not party.over(), "")
	tap._process(1.0)
	finger.call(true, Vector2(400, 300))
	finger.call(false, Vector2(600, 300))
	_check("skip: not by a slide of the finger", skipped[0] == 0, "")
	var pause: Control = game._hud.corner_buttons()[0]
	finger.call(true, pause.get_global_rect().get_center())
	finger.call(false, pause.get_global_rect().get_center())
	_check("skip: not by the pause button", skipped[0] == 0, "")
	finger.call(true, Vector2(400, 300))
	finger.call(false, Vector2(405, 302))
	_check("skip: by a tap", skipped[0] == 1 and party.over(), "")
	game.flow.stop(20.0, {"type": "kickoff", "team": ctx.teams[1]})
	game._celebration = party
	game._physics_process(DT)
	_check("skip: the kick-off comes at once", game._celebration == null and game.flow.state == MatchFlow.State.PLAYING, "")
	_check("skip: the buttons are back", game._touch.visible and game._touch.is_processing_input() and not tap.visible, "")


## In the match itself the bodies are worked out on several cores (BodyCrew): the hands are laid once they are all done, not
## on where a body was one picture ago.
func _in_the_game(game: Node) -> void:
	var ctx: MatchContext = game.ctx
	var team := ctx.teams[0]
	RestartPlacer.kickoff(ctx, team.opponent)
	var scorer := RestartPlacer.most_attacking(team)
	_place(team, scorer, Vector3(14.0 * team.attack_sign, 0.0, 3.0))
	var party := GoalCelebration.new(ctx, scorer, "celebrate")
	game._celebration = party
	game._show.begin(party, game._camera, ctx.court, game._hud.corner_buttons())
	game.flow.stop(20.0, {"type": "kickoff", "team": team.opponent})
	# After everything that is drawn (CelebrationShow too).
	process_priority = 200
	_party = party
	Engine.max_fps = 60
	game.process_mode = Node.PROCESS_MODE_INHERIT
	for i in range(1200):
		await get_tree().process_frame
		if _held > 1.2 or party.over():
			break
	_party = null
	game.process_mode = Node.PROCESS_MODE_DISABLED
	_check("in the match: they hold each other", _held > 1.2, "%.1f s" % _held)
	_check("in the match: his hand lies on him, worked out on several cores", _off < 0.05 and (_shared > 10 or OS.get_processor_count() < 2), "%.1f cm, %d pictures" % [_off * 100.0, _shared])


func _process(delta: float) -> void:
	if _party == null or _party.stage != GoalCelebration.Stage.TOGETHER or not _party.group.holds(_party.group.first()):
		return
	_held += delta
	if _held > 0.7:
		_off = maxf(_off, _hand_from(_party))
		_shared += BodyCrew.pictures_shared
	BodyCrew.pictures_shared = 0


## Degrees between his head and his chest.
func _head_turn(p: Player) -> float:
	var model := p._animator.model
	if model == null:
		return 0.0
	var s := model._skeleton
	var chest := s.get_bone_global_pose(model._bones.get("Spine2", model._bones["Spine"])).basis.orthonormalized() \
		* s.get_bone_global_rest(model._bones.get("Spine2", model._bones["Spine"])).basis.orthonormalized().inverse()
	var head := s.get_bone_global_pose(model._bones["Head"]).basis.orthonormalized() * s.get_bone_global_rest(model._bones["Head"]).basis.orthonormalized().inverse()
	return absf(rad_to_deg((chest.inverse() * head).get_euler().y))


## Both hands lower than the shoulders.
func _hands_down(p: Player) -> bool:
	var model := p._animator.model
	if model == null:
		return true
	var s := model._skeleton
	for side: String in ["Left", "Right"]:
		var hand := s.global_transform * s.get_bone_global_pose(model._bones[side + "Hand"]).origin
		var shoulder := s.global_transform * s.get_bone_global_pose(model._bones[side + "Arm"]).origin
		if hand.y > shoulder.y:
			return false
	return true


func _check(what: String, ok: bool, seen: String) -> void:
	if not ok:
		_failures += 1
	print("TEST %s: %s (%s)" % ["PASS" if ok else "FAIL", what, seen])
