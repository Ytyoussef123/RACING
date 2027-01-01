class_name MatchScene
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
## Its parts: what it stops for, what is seen and heard, the pause, the teams.
var _referee: MatchReferee = MatchReferee.new()
var _sights: MatchSights = MatchSights.new()
var _pauses: MatchPause = MatchPause.new()
var _teams: MatchTeams = MatchTeams.new()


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
	_teams._build_teams(self)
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
	_hud.pause_pressed.connect(func() -> void: _pauses._open_pause(self))
	_pause_menu = PAUSE_MENU_SCENE.instantiate()
	add_child(_pause_menu)
	_pause_menu.resume_pressed.connect(func() -> void: _pauses._close_pause(self))
	_pause_menu.formation_pressed.connect(func() -> void: _pauses._on_formation_pressed(self))
	_pause_menu.replacements_confirmed.connect(func(lineup: Array[String]) -> void: _pauses._on_replacements(self, lineup))
	_pause_menu.quit_pressed.connect(func() -> void: Screens.go("main_menu"))
	_hud.formation_pressed.connect(func() -> void: _pauses._on_formation_pressed(self))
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
		_referee._check_play(self, event, delta)
	else:
		if _celebration != null and _celebration.over():
			flow.end_stop()
		_run_pending(flow.tick_stop(delta))
	_commentator.update(delta)
	_sights._play_events(self)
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


func _anim(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))


## Fair order: the player who acts first changes every frame.
func _update_ball_handling(delta: float) -> void:
	var count := ctx.all_players.size()
	for i in range(count):
		var p := ctx.all_players[(i + _frame) % count]
		p.handling.update(delta, p, ctx)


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
			MatchSetup.last_result = _referee._build_result(self)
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
	_pauses._make_changes(self)
	_put_at_kick_off(kicking)
	if celebrated:
		_camera.snap_to(ctx.ball.position, ctx.court)


func _put_at_kick_off(kicking: Team) -> void:
	RestartPlacer.kickoff(ctx, kicking)
	if _human != null:
		_human.select(RestartPlacer.most_attacking(ctx.teams[0]))
		_human.controlled.set_selected(true)


## Android back button: pause, or resume when already paused.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if get_tree().paused:
			if not _pause_menu.go_back():
				_pauses._close_pause(self)
		else:
			_pauses._open_pause(self)
