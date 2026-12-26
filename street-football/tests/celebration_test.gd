extends Node
## Checks what happens after a goal, from many places of the court: the scorer runs 6 to 9 m, slides no
## farther than a body does, stays on the court, and his teammates come to him before the kick-off.
##   godot --headless --path . res://tests/celebration_test.tscn

const MATCH_SCENE := preload("res://scenes/match/match.tscn")
const DT := 1.0 / 60.0

var _failures := 0


func _ready() -> void:
	MatchSetup.test_mode = true
	var game: Node = MATCH_SCENE.instantiate()
	add_child(game)
	game.process_mode = Node.PROCESS_MODE_DISABLED
	var ctx: MatchContext = game.ctx
	for p in ctx.all_players:
		if p._animator.model == null:
			p.use_model_body()
	for action: String in Config.get_value("animation", "celebrations", []):
		for team in ctx.teams:
			for spot: Vector2 in [Vector2(18.0, 0.5), Vector2(14.0, 7.0), Vector2(15.0, -9.0), Vector2(5.0, 11.0), Vector2(-4.0, 0.0)]:
				_play(ctx, team, action, Vector3(spot.x * team.attack_sign, 0.0, spot.y))
	print("CELEBRATION TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _play(ctx: MatchContext, team: Team, action: String, spot: Vector3) -> void:
	RestartPlacer.kickoff(ctx, team.opponent)
	var scorer := RestartPlacer.most_attacking(team)
	scorer.reset_to(spot, Vector3(team.attack_sign, 0.0, 0.0))
	# As in an attack: his teammates are 5 to 14 m behind him.
	var back := 0.0
	for p in team.players:
		if p != scorer and not p.is_keeper:
			back += 4.5
			p.reset_to(Vector3((spot.x * team.attack_sign - back) * team.attack_sign, 0.0, -spot.z + back - 7.0), Vector3(team.attack_sign, 0.0, 0.0))
	var party := GoalCelebration.new(ctx, scorer, action)
	var moved := 0.0
	var down_at := -1.0
	var slid := 0.0
	var time := 0.0
	var head_turn := 0.0
	# Counted while he still celebrates.
	var near := 0
	var others := 0
	while time < party.seconds():
		time += DT
		party.update(DT)
		var from := scorer.position
		for p in ctx.all_players:
			p.move(DT, ctx.court, false)
		PlayerCollisions.resolve(ctx)
		if time > 1.0:
			for p in ctx.all_players:
				p.update_look(DT)
				if p.team == team and not p.is_keeper:
					head_turn = maxf(head_turn, _head_turn(p))
		if party.stage == GoalCelebration.Stage.MOVE:
			down_at = time if down_at < 0.0 else down_at
			moved += scorer.position.distance_to(from)
			near = team.players.filter(func(p: Player) -> bool: return p != scorer and p.flat_distance_to(scorer.position) < 2.2).size()
			others = team.opponent.players.filter(func(p: Player) -> bool: return not p.is_keeper and p.flat_distance_to(scorer.position) < 2.5).size()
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
