extends Node3D
## 5v5 match: builds the court and the two teams, then runs the fixed-step loop:
## input -> switching -> AI intents -> movement -> collisions -> saves -> ball handling -> ball
## -> goal / out / clock. Score and clock are in MatchFlow, restarts in RestartPlacer.

signal goal_scored(team_index: int)
signal full_time(home_score: int, away_score: int)

const PAUSE_MENU_SCENE := preload("res://scenes/ui/pause_menu.tscn")
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")

var ctx := MatchContext.new()
var flow := MatchFlow.new()

var _input: HumanInput
var _human: HumanControl
var _frame: int = 0
## Shoulder to shoulder duels, and the falls.
var _duels: BodyDuel = BodyDuel.new()
var _goals: Array[Dictionary] = []
var _pause_menu: PauseMenu
## Replacements of the home crew.
var _bench: MatchBench
## The goal being celebrated, or null.
var _celebration: GoalCelebration = null
var _show: CelebrationShow
## Shows each goal again after its celebration, or null.
var _replay: GoalReplay = null
## Everybody warms up before the first kick-off, or null.
var _warm_up: WarmUp = null
var _message_left: float = 0.0
var _commentator: Commentator
## The rainy night of a court whose look is "night", or null.
var _night: NightMatch

@onready var _builder: CourtBuilder = $Court
@onready var _ball: Ball = $Ball
@onready var _players_root: Node3D = $Players
@onready var _effects: Effects = $Effects
@onready var _pass_line: PassLine = $PassLine
@onready var _camera: MatchCamera = $Camera
@onready var _hud: MatchHud = $UI/Hud
@onready var _touch: TouchControls = $UI/TouchControls


func _ready() -> void:
	Sfx.want_music(bool(Config.get_value("audio", "music_in_match", false)))
	if MatchSetup.test_mode and MatchSetup.test_seed != 0:
		ctx.rng.seed = MatchSetup.test_seed
	else:
		ctx.rng.randomize()
	ctx.court = CourtData.load_court(MatchSetup.get_court_id(), Settings.pitch_size)
	ctx.ball = _ball.physics
	_ball.ctx = ctx
	ctx.ball.apply_surface(ctx.court.ball_friction_mult, ctx.court.ball_bounce_mult)
	_builder.build(ctx.court)
	CourtLight.apply($Sun, $WorldEnvironment)
	BodyDress.darkest = SnowMatch.number("own_black", 0.14) if SnowMatch.wanted(ctx.court) else 0.0
	_build_teams()
	add_child(BodyCrew.new())
	if NightMatch.wanted(ctx.court):
		_night = NightMatch.new()
		add_child(_night)
		_night.build(ctx, _builder, $Sun, $WorldEnvironment, _ball)
		_effects.dust_color = _night.dust_color()
	elif SnowMatch.wanted(ctx.court):
		var snow := SnowMatch.new()
		add_child(snow)
		snow.build(ctx, _builder, $Sun, $WorldEnvironment)
		_effects.dust_color = SnowMatch.dust_color()
	_input = HumanInput.new(_touch)
	if not MatchSetup.test_mode:
		_human = HumanControl.new(ctx.teams[0])
	_touch.visible = _human != null
	_show = CelebrationShow.new(_touch)
	add_child(_show)
	if GoalReplay.wanted():
		_replay = GoalReplay.new(ctx, flow, _ball, _camera, _hud)
		add_child(_replay)
	_hud.pause_pressed.connect(_open_pause)
	_pause_menu = PAUSE_MENU_SCENE.instantiate()
	add_child(_pause_menu)
	_pause_menu.resume_pressed.connect(_close_pause)
	_pause_menu.formation_pressed.connect(_on_formation_pressed)
	_pause_menu.replacements_confirmed.connect(_on_replacements)
	_pause_menu.quit_pressed.connect(func() -> void: Screens.go("main_menu"))
	_hud.formation_pressed.connect(_on_formation_pressed)
	_hud.set_court_name(ctx.court.name_key)
	for side in range(2):
		var team := ctx.teams[side]
		_hud.set_crew(side, team.short_name(), team.data.crest if team.data != null else "", team.color)
	_hud.set_formation_name(ctx.teams[0].formation.id)
	flow.start(MatchSetup.get_match_seconds())
	FrameRate.watch_match()
	tree_exiting.connect(FrameRate.stop_watching)
	_begin(ctx.teams[ctx.rng.randi_range(0, 1)])
	_commentator = Commentator.new(ctx, flow)
	add_child(_commentator)
	goal_scored.connect(_commentator.on_goal)
	full_time.connect(_commentator.on_full_time)
	_commentator.open()
	_camera.opening = _warm_up != null
	_camera.snap_to(_warm_up.looks_at() if _warm_up != null else ctx.ball.position, ctx.court)


func _build_teams() -> void:
	var home_data: TeamData = Roster.team(MatchSetup.get_home_team_id())
	var away_data: TeamData = Roster.team(MatchSetup.get_away_team_id())
	var mates_tuning := AiTuning.for_difficulty(str(Config.get_value("ai", "teammates_difficulty", "normal")))
	var opp_tuning := AiTuning.for_difficulty(MatchSetup.get_difficulty())
	var home_speed := mates_tuning.speed_factor if MatchSetup.test_mode else 1.0
	var away_alt := TeamFactory.kits_clash(home_data.color("kit", Color.WHITE), away_data.color("kit", Color.BLACK))
	var home := TeamFactory.build(_players_root, PLAYER_SCENE, 0, home_data, MatchSetup.get_formation_id(),
		false, mates_tuning, home_speed)
	var away := TeamFactory.build(_players_root, PLAYER_SCENE, 1, away_data,
		str(Config.get_value("ai", "opponent_formation", "1-2-1")), away_alt, opp_tuning, opp_tuning.speed_factor)
	home.opponent = away
	away.opponent = home
	ctx.add_team(home)
	ctx.add_team(away)
	_bench = MatchBench.new(home)


func _physics_process(delta: float) -> void:
	if _replay != null and _replay.playing:
		_play_again(delta)
		return
	_frame += 1
	_bench.rest(delta)
	var human_player: Player = _human.controlled if _human != null else null
	if _human != null:
		var attacking := _human.is_attacking(ctx)
		var clearing := _human.clears(ctx)
		var intent := _input.read(attacking, clearing)
		if _warm_up != null and (WarmUp.asked(intent) or _touch.consume_tap()):
			_whistle()
		if _celebration == null and _warm_up == null:
			_human.update(delta, intent, ctx)
			human_player = _human.controlled
			human_player.intent = HumanAssists.apply(human_player, intent, attacking, delta, ctx, _human)
		_touch.set_defense_layout(not attacking, clearing, human_player.ball_in_hands)
	var playing := flow.state == MatchFlow.State.PLAYING
	if playing:
		KickOffWait.tick(ctx, delta)
	for team in ctx.teams:
		team.brain.update(delta, ctx, human_player)
	if _celebration != null:
		_celebrate(delta)
	elif _warm_up != null:
		_warm_up.update(delta)
	for p in ctx.all_players:
		DribbleAssist.adjust(p, ctx)
		p.reception.guide(p, ctx, delta)
		p.move(delta, ctx.court, ctx.possession.holder == p)
	PlayerCollisions.resolve(ctx)
	if playing:
		_duels.update(ctx, delta)
		for team in ctx.teams:
			KeeperAI.try_save(team.keeper, ctx)
		_update_ball_handling(delta)
	var event := _ball.simulate(delta, ctx.court)
	if not ctx.ball.last_hit.is_empty():
		ctx.emit_event(ctx.ball.last_hit, ctx.ball.position, ctx.ball.last_hit_speed)
	if playing and ctx.possession.holder != null:
		ctx.stats.possession_time[ctx.possession.holder.team.index] += delta
	if playing:
		_check_play(event, delta)
	else:
		if _celebration != null and _celebration.over():
			flow.end_stop()
		_run_pending(flow.tick_stop(delta))
	_commentator.update(delta)
	_play_events()
	_hud.set_score(flow.scores[0], flow.scores[1])
	_hud.set_clock(flow.clock_text())


## Every picture: the camera, the pass line and the player's tag follow what is drawn (between two steps).
func _process(delta: float) -> void:
	if _replay != null and _replay.playing:
		return
	var part := Engine.get_physics_interpolation_fraction()
	_camera.opening = _warm_up != null and _warm_up.seen_near()
	_follow(delta, part)
	_pass_line.follow(_human.controlled if _human != null and flow.state == MatchFlow.State.PLAYING else null, ctx, delta, part)
	PlayerTag.update(_hud, _camera, _human.controlled if _human != null and _celebration == null else null, part)


func _follow(delta: float, part: float) -> void:
	if _celebration != null:
		_camera.follow(delta, _celebration.scorer.shown_position(part), _celebration.scorer.motion.velocity, ctx.court, part)
	elif _warm_up != null:
		_camera.follow(delta, _warm_up.looks_at(), Vector3.ZERO, ctx.court)
	else:
		_camera.follow(delta, ctx.ball.shown(part), ctx.ball.velocity, ctx.court)


## Turns this frame's match events into effects (and, with Sfx, sounds), then clears them.
func _play_events() -> void:
	for e in ctx.events:
		var kind := str(e["kind"])
		var at: Vector3 = e["position"]
		var strength := float(e["strength"])
		Sfx.play_event(kind, strength)
		if _replay != null:
			_replay.hears(kind, strength)
		match kind:
			"tackle_won", "shoulder_won", "foul", "duel_fall":
				_effects.dust(at)
			"post":
				_camera.shake(_anim("hit_shake_strength", 0.12), _anim("hit_shake_seconds", 0.2))
			"skill":
				var label := str(e.get("label", ""))
				if not label.is_empty() and not _camera.is_position_behind(at):
					_hud.show_callout(tr(label), _camera.unproject_position(at + Vector3.UP * 2.4))
				Sfx.play("kick_soft", 10.0)
			"wall":
				if strength > 8.0:
					_camera.shake(_anim("hit_shake_strength", 0.12) * 0.6, _anim("hit_shake_seconds", 0.2))
	ctx.events.clear()


func _anim(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))


## Fair order: the player who acts first changes every frame.
func _update_ball_handling(delta: float) -> void:
	var count := ctx.all_players.size()
	for i in range(count):
		var p := ctx.all_players[(i + _frame) % count]
		p.handling.update(delta, p, ctx)


func _check_play(event: CourtBounds.Event, delta: float) -> void:
	var goal_side := GoalDetector.check(ctx.ball, ctx.court)
	if goal_side != 0:
		var scorer: Team = ctx.teams[0] if ctx.teams[0].attack_sign == float(goal_side) else ctx.teams[1]
		flow.scores[scorer.index] += 1
		_record_goal(scorer)
		goal_scored.emit(scorer.index)
		ctx.possession.release(ctx.ball)
		_hud.show_message(tr("MSG_GOAL"))
		Sfx.play("goal_horn")
		# An own goal is not celebrated.
		flow.stop(float(Config.get_value("celebration", "longest_seconds", 20.0)) if _celebration != null else float(Config.get_value("match", "goal_message_seconds", 2.0)),
			{"type": "kickoff", "team": scorer.opponent})
		return
	if not ctx.foul.is_empty():
		var free_kick := Fouls.restart_plan(ctx)
		if ctx.possession.holder != null and not ctx.possession.holder.ball_in_hands:
			ctx.possession.release(ctx.ball)
		_hud.show_message(tr(str(free_kick["key"])))
		Sfx.play("whistle_short")
		var hurt := bool(ctx.foul["hurt"])
		if hurt and not _camera.is_position_behind(ctx.foul["spot"]):
			_hud.show_callout(tr("CALLOUT_HURT"), _camera.unproject_position((ctx.foul["spot"] as Vector3) + Vector3.UP * 2.0))
		flow.stop(float(Config.get_value("match", "foul_hurt_message_seconds" if hurt else "foul_message_seconds", 2.6)),
			{"type": "restart", "plan": free_kick})
		return
	if event == CourtBounds.Event.OUT:
		var plan := RestartPlacer.plan_out(ctx)
		ctx.possession.release(ctx.ball)
		_hud.show_message(tr(str(plan["key"])))
		Sfx.play("whistle_short")
		flow.stop(float(Config.get_value("match", "restart_message_seconds", 1.5)),
			{"type": "restart", "plan": plan})
		return
	if flow.tick_clock(delta):
		ctx.possession.release(ctx.ball)
		_hud.show_message("%s  %d – %d" % [tr("MSG_FULL_TIME"), flow.scores[0], flow.scores[1]])
		Sfx.play("whistle_end")
		flow.finish(float(Config.get_value("match", "full_time_message_seconds", 4.0)))
		full_time.emit(flow.scores[0], flow.scores[1])


func _run_pending(action: Dictionary) -> void:
	if action.is_empty():
		return
	match str(action.get("type", "")):
		"kickoff":
			_kick_off(action["team"])
		"whistle":
			_whistle()
		"restart":
			_hud.hide_message()
			RestartPlacer.apply_restart(ctx, action["plan"])
			if _replay != null:
				_replay.cut()
		"end":
			MatchSetup.last_result = _build_result()
			if not MatchSetup.test_mode:
				var earned := SaveGame.record_match(flow.scores[0], flow.scores[1], MatchSetup.get_difficulty())
				MatchSetup.last_result["coins_earned"] = earned
				MatchSetup.last_result["coins_total"] = SaveGame.coins
			if not MatchSetup.test_mode:
				Screens.go("results")


## Between a goal and the kick-off: GoalCelebration moves everybody; GOAL! does not hide it.
func _celebrate(delta: float) -> void:
	_celebration.update(delta)
	if _message_left > 0.0:
		_message_left -= delta
		if _message_left <= 0.0:
			_hud.hide_message()
	if _replay != null and _celebration.stage == GoalCelebration.Stage.LEAVE and not _celebration.over():
		_replay.comes()


## The goal is shown again (GoalReplay) in place of the run back to their places: the match waits until it is over, or skipped.
func _play_again(delta: float) -> void:
	_show.rest()
	_commentator.update(delta)
	if _replay.over() or _celebration.over():
		flow.end_stop()
		_run_pending(flow.tick_stop(delta))


## The match appears: everybody is at his place and warms up, the clock waits (WarmUp). Without a warm-up, it starts.
func _begin(kicking: Team) -> void:
	if not WarmUp.wanted():
		_kick_off(kicking)
		return
	_put_at_kick_off(kicking)
	_warm_up = WarmUp.new(ctx, kicking)
	flow.stop(WarmUp.seconds(), {"type": "whistle"})


## The end of the warm-up, or the person cuts it short.
func _whistle() -> void:
	_warm_up.finish()
	_warm_up = null
	flow.play()
	Sfx.play("whistle_short")


func _kick_off(kicking: Team) -> void:
	var celebrated := _celebration != null
	if celebrated:
		_show.end()
	if _replay != null:
		_replay.end()
	_celebration = null
	_hud.hide_message()
	Sfx.play("whistle_short")
	_make_changes()
	_put_at_kick_off(kicking)
	if celebrated:
		_camera.snap_to(ctx.ball.position, ctx.court)


func _put_at_kick_off(kicking: Team) -> void:
	RestartPlacer.kickoff(ctx, kicking)
	if _human != null:
		_human.select(RestartPlacer.most_attacking(ctx.teams[0]))
		_human.controlled.set_selected(true)


func _on_formation_pressed() -> void:
	var team := ctx.teams[0]
	team.set_formation(FormationData.load_formation(FormationData.next_id(team.formation.id)))
	MatchSetup.formation_id = team.formation.id
	_hud.set_formation_name(team.formation.id)
	_pause_menu.set_formation_name(team.formation.id)


## At once, behind the pause menu; during a goal celebration, at the kick-off.
func _on_replacements(lineup: Array[String]) -> void:
	_bench.plan(lineup)
	if _celebration == null:
		_make_changes()
	_close_pause()


func _make_changes() -> void:
	var lines: Array[String] = []
	var changes := _bench.apply()
	if _night != null and not changes.is_empty():
		_night.show_players()
	for change in changes:
		lines.append(tr("MSG_REPLACEMENT") % [change["in"], change["out"]])
	if _replay != null and not changes.is_empty():
		_replay.cut()
	if not lines.is_empty():
		_hud.show_notice("\n".join(lines))
		_commentator.on_replacements(changes)


func _open_pause() -> void:
	if flow.state == MatchFlow.State.FULL_TIME:
		return
	_touch.release_all()
	get_tree().paused = true
	_pause_menu.open(ctx.teams[0].formation.id, _bench)


func _close_pause() -> void:
	_pause_menu.close()
	get_tree().paused = false


## Android back button: pause, or resume when already paused.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if get_tree().paused:
			if not _pause_menu.go_back():
				_close_pause()
		else:
			_open_pause()


## The scorer is the last player who kicked the ball: from the scoring team, or an own goal.
func _record_goal(scorer_team: Team) -> void:
	var kicker := ctx.possession.last_kicker
	if kicker != null and kicker.team == scorer_team:
		var ways: Array = Config.get_value("animation", "celebrations", ["celebrate"])
		_celebration = GoalCelebration.new(ctx, kicker, str(ways[(_goals.size() + absi(hash(kicker.display_name))) % ways.size()]))
		if _human != null:
			_human.controlled.set_selected(false)
		_show.begin(_celebration, _camera, ctx.court, _hud.corner_buttons())
		_message_left = float(Config.get_value("celebration", "message_seconds", 2.0))
		if _replay != null:
			_replay.goal(kicker)
	var goal_x := scorer_team.target_goal_x(ctx.court)
	var colors: Array[Color] = [scorer_team.color, scorer_team.keeper_color, Color.WHITE]
	_effects.confetti(Vector3(goal_x, 0.0, 0.0), colors)
	_camera.shake(_anim("goal_shake_strength", 0.35), _anim("goal_shake_seconds", 0.5))
	var elapsed := MatchSetup.get_match_seconds() - flow.time_left
	var seconds := int(elapsed)
	_goals.append({
		"team": scorer_team.index,
		"scorer": kicker.display_name if kicker != null else "?",
		"own_goal": kicker != null and kicker.team != scorer_team,
		"time": "%d:%02d" % [seconds / 60, seconds % 60],
	})


func _build_result() -> Dictionary:
	var stats := ctx.stats
	return {
		"home_id": ctx.teams[0].data.id if ctx.teams[0].data != null else "",
		"away_id": ctx.teams[1].data.id if ctx.teams[1].data != null else "",
		"home_score": flow.scores[0],
		"away_score": flow.scores[1],
		"goals": _goals.duplicate(),
		"stats": {
			"shots": [stats.shots[0], stats.shots[1]],
			"saves": [stats.saves[0], stats.saves[1]],
			"passes_completed": [stats.passes_completed[0], stats.passes_completed[1]],
			"balls_won": [stats.balls_won[0], stats.balls_won[1]],
			"fouls": [stats.fouls[0], stats.fouls[1]],
			"possession": [stats.possession_percent(0), stats.possession_percent(1)],
		},
	}
