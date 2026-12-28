extends Node
## Headless test of the My Team page (scripts/ui/team_screen.gd) with a finger on the screen:
##   godot --headless --path street-football res://tests/team_screen_test.tscn
## Touch, hold, drag and drop of men, cards and the bench, the button, the shop, the formations, plates that
## cover nobody, and the places kept in the save and in the match.
## Prints "TEST PASS"/"TEST FAIL" lines, then "TEAM SCREEN TESTS DONE: N failure(s)".

const SIZES: Array[Vector2] = [Vector2(1920.0, 1080.0), Vector2(2340.0, 1080.0), Vector2(2520.0, 1080.0), Vector2(1920.0, 1200.0)]
const KEEPER := "bruno_sallestra"
const DEFENDER := "ilyes_benzerrak"
const STRIKER := "moussa_kandere"

var _failures := 0
var _stage: SubViewport
var _screen: TeamScreen
var _board: CrewBoard
var _finger := Vector2.ZERO


func _ready() -> void:
	Screens.test_mode = true
	SaveGame.in_memory = true
	_stage = SubViewport.new()
	_stage.size = Vector2i(SIZES[1])
	_stage.handle_input_locally = true
	add_child(_stage)
	_run.call_deferred()


func _run() -> void:
	await _test_touches()
	await _test_drag()
	await _test_bench_drag()
	await _test_cards()
	await _test_lost_finger()
	await _test_scroll()
	await _test_shop()
	await _test_street_crew()
	await _test_every_formation()
	await _test_match_places()
	print("TEAM SCREEN TESTS DONE: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("TEST PASS ", test_name)
	else:
		_failures += 1
		print("TEST FAIL ", test_name, " ", detail)


func _open(screen_id: String = "squad", fresh: bool = true) -> void:
	if fresh:
		SaveGame.start_new()
	if _screen != null:
		_screen.free()
	_screen = load(str(Config.get_value("ui", "screens", {})[screen_id])).instantiate()
	_stage.add_child(_screen)
	_board = _screen._board
	await _wait(3)


func _wait(frames: int) -> void:
	for i in range(frames):
		await get_tree().process_frame


## Until nobody slides any more.
func _settle() -> void:
	for i in range(600):
		await get_tree().process_frame
		if not _board.is_moving():
			return


func _send(event: InputEvent) -> void:
	_stage.push_input(event, true)


func _finger_down(at: Vector2) -> void:
	_button(at, true)


func _button(at: Vector2, down: bool, canceled: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.global_position = at
	event.pressed = down
	event.canceled = canceled
	_finger = at
	_send(event)


func _finger_to(at: Vector2) -> void:
	for i in range(1, 9):
		var event := InputEventMouseMotion.new()
		event.position = _finger.lerp(at, i / 8.0)
		event.global_position = event.position
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		_send(event)
	_finger = at


func _tap(at: Vector2) -> void:
	_finger_down(at)
	_button(at, false)
	await _settle()


func _drag(id: String, to: Vector2) -> void:
	_finger_down(_board.point_of(id))
	_finger_to(to)
	await get_tree().create_timer(0.2).timeout


func _drop() -> void:
	_button(_finger, false)
	await _settle()


func _slot(id: String) -> int:
	return SaveGame.starters.find(id)


func _nobody_lost(label: String) -> void:
	var all := SaveGame.starters + SaveGame.bench()
	var once := {}
	for id in all:
		once[id] = true
	var shirts := {}
	for id in SaveGame.starters:
		shirts[SaveGame.shirts.get(id)] = true
	_check(label + ": everybody is there once, five different numbers", once.size() == SaveGame.owned.size() and all.size() == once.size()
		and shirts.size() == 5 and SaveGame.shirts.size() == 5, str(SaveGame.shirts))


func _test_touches() -> void:
	await _open()
	_check("opens on the standing men", _board.standing)
	await _tap(_board.point_of(DEFENDER))
	_check("touch: chooses a player and shows his bar", _screen._chosen == DEFENDER and _screen._person.visible and not _screen._formations.visible)
	await _tap(_board.point_of(DEFENDER))
	_check("touch: a second time lets him go", _screen._chosen.is_empty() and _screen._formations.visible)
	var from := _slot(DEFENDER)
	var to := _slot(STRIKER)
	await _tap(_board.point_of(DEFENDER))
	await _tap(_board.point_of(STRIKER))
	_check("touch: two players change places", _slot(DEFENDER) == to and _slot(STRIKER) == from and _screen._chosen.is_empty())
	await _tap(_board.point_of(DEFENDER))
	await _tap(Vector2(_stage.size) * Vector2(0.5, 0.75))
	_check("touch: on the empty court lets him go", _screen._chosen.is_empty())
	_finger_down(_board.point_of(DEFENDER))
	await get_tree().create_timer(0.35).timeout
	_check("hold: he is picked up", _board.hand.id == DEFENDER)
	await _drop()
	_check("hold: without moving it is a touch", _screen._chosen == DEFENDER and _board.hand.id.is_empty())


func _test_drag() -> void:
	await _open()
	var from := _slot(DEFENDER)
	var to := _slot(STRIKER)
	var before := SaveGame.starters.duplicate()
	var target := _board.point_of(STRIKER)
	await _drag(DEFENDER, target)
	var finger_gap := _board.hand.at - (target - Vector2(0.0, CarriedPlayer.ABOVE))
	_check("drag: his body is under the finger", _board.hand.visible and _board.hand.id == DEFENDER and absf(finger_gap.x) < 1.0, str(finger_gap))
	_check("drag: he is not at his place, the striker is lit", _board._men.held == DEFENDER and _board._men.target == STRIKER)
	_check("drag: nothing changes before the drop", SaveGame.starters == before)
	await _drop()
	_check("drag: the defender is the striker now", _slot(DEFENDER) == to and _slot(STRIKER) == from and not _board.hand.visible)
	_nobody_lost("drag")
	before = SaveGame.starters.duplicate()
	await _drag(DEFENDER, Vector2(_stage.size.x * 0.45, _stage.size.y * 0.72))
	_check("drag: nobody under him", _board._men.target.is_empty())
	await _drop()
	_check("drag: dropped on nobody he goes back", SaveGame.starters == before and _board.man_of(DEFENDER).now_feet.is_equal_approx(_board.man_of(DEFENDER).feet))


func _test_bench_drag() -> void:
	await _open()
	var newcomer := SaveGame.bench()[0]
	var place := _slot(STRIKER)
	var shirt: int = SaveGame.shirts[STRIKER]
	await _drag(newcomer, _board.point_of(STRIKER))
	await _drop()
	_check("bench: he takes the striker's place and number", _slot(newcomer) == place and int(SaveGame.shirts[newcomer]) == shirt and SaveGame.bench().has(STRIKER))
	await _drag(newcomer, _board.point_of(STRIKER))
	await _drop()
	_check("bench: a man dropped on the bench goes out", _slot(STRIKER) == place and SaveGame.bench().has(newcomer))
	var bench := SaveGame.bench()
	await _drag(bench[0], _board.point_of(bench[1]))
	await _drop()
	_check("bench: two on the bench change nothing", SaveGame.bench() == bench)
	await _drag(KEEPER, _board.point_of(bench[1]))
	await _drop()
	_check("bench: no keeper in goal is allowed and said", not SaveGame.has_keeper_starting() and _screen._strength._red_line() == tr("SQUAD_NO_KEEPER"))
	_nobody_lost("bench")


func _test_cards() -> void:
	await _open()
	var spots := {}
	for id in SaveGame.starters:
		spots[id] = _board.man_of(id).middle
	_press("BTN_VIEW")
	await _settle()
	var same := not _board.standing and _board._cards.visible and not _board._men.standing
	for card: MiniCard in _board._cards.get_children():
		same = same and (card.position + card.size * 0.5).is_equal_approx(spots[card.player_id]) and is_equal_approx(card.scale.x, 1.0)
	_check("cards: each man's card is where he stood", same)
	var to := _slot(STRIKER)
	await _drag(DEFENDER, _board.point_of(STRIKER))
	_check("cards: the card is in the hand", _board.hand._card != null)
	await _drop()
	_check("cards: they change places too", _slot(DEFENDER) == to)
	_press("BTN_VIEW")
	await _settle()
	_check("cards: a second press brings the men back", _board.standing and not _board._cards.visible and _board._men.standing)
	_nobody_lost("cards")


func _test_lost_finger() -> void:
	await _open()
	var before := SaveGame.starters.duplicate()
	await _drag(DEFENDER, _board.point_of(STRIKER))
	_board.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _settle()
	_check("a call during a drag: he goes back", SaveGame.starters == before and _board.hand.id.is_empty())
	_button(_finger, false)
	await _drag(DEFENDER, _board.point_of(STRIKER))
	_button(_finger, false, true)
	await _settle()
	_check("a canceled touch: he goes back", SaveGame.starters == before and _board.hand.id.is_empty())


func _test_scroll() -> void:
	SaveGame.start_new()
	SaveGame.coins = 999999
	for id in Roster.free_agent_ids():
		SaveGame.buy_player(id)
	await _open("squad", false)
	var bench := SaveGame.bench()
	var last := bench[-1]
	_check("long bench: it scrolls", _board.bench_scrolls() and _board.point_of(last).y > _board._bench_room.end.y)
	_finger_down(_board.point_of(bench[2]))
	_finger_to(_board.point_of(bench[2]) - Vector2(0.0, 2000.0))
	_check("long bench: a finger up and down scrolls and carries nobody", _board.hand.id.is_empty() and _board.point_of(last).y < _board._bench_room.end.y)
	_button(_finger, false)
	await _settle()
	await _drag(last, _board.point_of(STRIKER))
	await _drop()
	_check("long bench: the last one can be dragged in", _slot(last) >= 0)


func _test_shop() -> void:
	await _open()
	var cells := _board._bench._cells
	await _tap(_board._bench.position + cells[-1].get_center())
	_check("free place: opens the shop", Screens.last_requested == "shop")
	var shop: MenuScreen = load("res://scenes/menus/shop.tscn").instantiate()
	add_child(shop)
	shop.go_back()
	_check("shop: its arrow comes back here", Screens.last_requested == "squad")
	shop.free()


func _test_street_crew() -> void:
	MatchSetup.home_team_id = "concrete_kings"
	await _open("formation_select")
	var starters := SaveGame.starters.duplicate()
	_check("street crew: nobody on the right", not _board._bench.visible)
	await _tap(_board._men.men[0].middle)
	_check("street crew: only looked at", _screen._chosen.is_empty() and SaveGame.starters == starters)
	MatchSetup.home_team_id = ""


## In every formation, at every size: the plates cover no face, and no card covers another one, the panel or
## the strength of the crew.
func _test_every_formation() -> void:
	SaveGame.start_new()
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var covered := 0
	var cards := 0
	var slowest := 0
	var total := 0
	var looked := 0
	for screen_size in SIZES:
		_stage.size = Vector2i(screen_size)
		await _open("squad", false)
		var left := _board._bench_room.position.x
		for formation_id: String in FormationData.all_ids():
			SaveGame.set_formation(formation_id)
			for i in range(12):
				var ids := SaveGame.owned.duplicate()
				SaveGame.swap(ids[random.randi() % ids.size()], ids[random.randi() % ids.size()])
				var began := Time.get_ticks_usec()
				_screen._refresh()
				slowest = maxi(slowest, Time.get_ticks_usec() - began)
				total += Time.get_ticks_usec() - began
				looked += 1
				covered += _faults(_board._men.men, left)
				cards += _card_faults(_board._men.men, left)
	_check("plates: %d line-ups, none covers a face or another plate" % looked, covered == 0, str(covered))
	_check("cards: none covers another or the panel", cards == 0, str(cards))
	var all := 0
	var worst := 0
	for i in range(60):
		SaveGame.set_formation(str(FormationData.all_ids()[i % 5]))
		_screen._refresh()
		var began := Time.get_ticks_usec()
		PlatePlaces.place(_board._men.men, Rect2(20.0, 0.0, _board._bench_room.position.x - 30.0, 1080.0), _board._top_bar)
		all += Time.get_ticks_usec() - began
		worst = maxi(worst, Time.get_ticks_usec() - began)
	print("TEAM SCREEN plates: %.1f ms on average, %.1f at worst" % [all / 60000.0, worst / 1000.0])
	print("TEAM SCREEN change of places: %.1f ms on average, %.1f at worst (pictures loaded for the first time)" % [total / 1000.0 / looked, slowest / 1000.0])
	_stage.size = Vector2i(SIZES[1])


func _faults(men: Array[CrewMan], left: float) -> int:
	var faults := 0
	for man in men:
		if man.plate.end.x > left or man.plate.position.x < 0.0:
			faults += 1
		for other in men:
			var body := other.body()
			body.size.y *= 0.5
			if man.plate.intersects(body) or (other != man and man.plate.intersects(other.plate)):
				faults += 1
	return faults


func _card_faults(men: Array[CrewMan], left: float) -> int:
	var faults := 0
	for man in men:
		if man.card_box().end.x > left or man.card_box().intersects(_screen._strength.get_global_rect()):
			faults += 1
		for other in men:
			if other != man and man.card_box().intersects(other.card_box()):
				faults += 1
	return faults


## The match plays with the places he chose; another formation in the match places them again, and the
## first one brings them back.
func _test_match_places() -> void:
	SaveGame.start_new()
	SaveGame.set_formation("2-1-1")
	SaveGame.swap(DEFENDER, STRIKER)
	var wanted := SaveGame.starters.duplicate()
	var court := Node3D.new()
	add_child(court)
	var team := TeamFactory.build(court, preload("res://scenes/player/player.tscn"), 0, Roster.team(SaveGame.MY_CREW_ID), "2-1-1", false, null, 1.0)
	_check("match: everybody plays where he was put", _on_court(team) == wanted, str(_on_court(team)))
	var striker := team.players[wanted.find(DEFENDER)]
	_check("match: the defender is the striker", striker.role == "ATT" and striker.profile.id == DEFENDER)
	team.set_formation(FormationData.load_formation("1-2-1"))
	_check("match: another formation keeps the same man in goal", _on_court(team)[0] == wanted[0] and team.keeper.profile.id == wanted[0])
	team.set_formation(FormationData.load_formation("2-1-1"))
	_check("match: back to the first one, his places again", _on_court(team) == wanted)
	court.free()
	court = Node3D.new()
	add_child(court)
	team = TeamFactory.build(court, preload("res://scenes/player/player.tscn"), 0, Roster.team(SaveGame.MY_CREW_ID), "2-2", false, null, 1.0)
	_check("match: in a formation he did not arrange, each where he is strongest", team.keeper.profile.id == KEEPER)
	court.free()


## The ids in the order of the places.
func _on_court(team: Team) -> Array[String]:
	var out: Array[String] = ["", "", "", "", ""]
	for p in team.players:
		out[p.slot_index] = p.profile.id
	return out


func _press(button_name: String) -> void:
	(_screen.find_child(button_name, true, false) as Button).pressed.emit()
