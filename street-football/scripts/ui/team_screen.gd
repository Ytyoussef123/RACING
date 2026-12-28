class_name TeamScreen
extends MenuScreen
## My Team: one page for who plays and in which formation. The crew stands on the court, the other players
## are on the right, the formations at the bottom; the round button turns the men into their cards and back.
## The person changes two places by dragging one player onto the other, or by touching both.
## The same page is step 2 of a quick match (on_the_way), also for a street crew: then nobody is on the right
## and the places are the best ones (SlotAssigner), as in the match.

const VIEW_SIDE := 124.0
const GAP := 24.0
## The round button's middle, from the middle of the screen: it stays there in every formation.
const VIEW_RIGHT := 372.0
const TOP := 214.0
const BOTTOM := 188.0
const PANEL_MOST := 404.0

## Step 2 of a quick match, not the My Crew page.
var on_the_way := false

var _board := CrewBoard.new()
var _strength := CrewStrength.new()
var _player_card := PlayerCard.new()
var _formations := UiBuild.hbox(14)
var _person := PersonBar.new()
var _bottom_left := Control.new()
var _view_button: Button
var _done: Button
## Title of the panel on the right; none for a street crew.
var _others: Control
var _mine := true
## The player chosen by a touch, "" when none is.
var _chosen := ""


func _ready() -> void:
	_mine = not on_the_way or MatchSetup.get_home_team_id() == SaveGame.MY_CREW_ID
	if _mine and MatchSetup.get_home_team_id() == SaveGame.MY_CREW_ID:
		MatchSetup.formation_id = SaveGame.formation_id
	build_frame("TITLE_FORMATION" if on_the_way else "MENU_MY_CREW", _board)
	_board.can_change = _mine
	_board.touched.connect(_on_touched)
	_board.dropped.connect(_change_places)
	_board.shop_pressed.connect(_open_shop)
	top_bar.add_child(_strength)
	top_bar.move_child(_strength, 2)
	if _mine:
		add_coins()
		_others = Control.new()
		_others.mouse_filter = MOUSE_FILTER_IGNORE
		_others.draw.connect(_paint_others)
		add_child(_others)
	_build_bottom()
	add_child(_board.hand)
	_player_card.swap_pressed.connect(func(id: String) -> void:
		_chosen = id
		_refresh())
	_player_card.level_pressed.connect(_level_up)
	add_child(_player_card)
	_board.resized.connect(_place)
	_place()


func go_back() -> void:
	if _player_card.visible:
		_player_card.hide()
		return
	Screens.go("team_select" if on_the_way else "main_menu")


func _build_bottom() -> void:
	footer.alignment = BoxContainer.ALIGNMENT_BEGIN
	_bottom_left.mouse_filter = MOUSE_FILTER_IGNORE
	_bottom_left.size_flags_vertical = SIZE_SHRINK_CENTER
	footer.add_child(_bottom_left)
	for part: Control in [_formations, _person]:
		part.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_bottom_left.add_child(part)
	var group := ButtonGroup.new()
	for formation_id in FormationData.all_ids():
		var chip := FormationChip.new(str(formation_id), group)
		chip.button_pressed = str(formation_id) == _formation_id()
		chip.pressed.connect(_choose_formation.bind(str(formation_id)))
		_formations.add_child(chip)
	_person.stats_pressed.connect(func() -> void: _player_card.show_player(Roster.player(_chosen), 0, true))
	_person.level_pressed.connect(_level_up)
	_view_button = UiBuild.round_button("cards", _turn)
	_view_button.name = "BTN_VIEW"
	_view_button.custom_minimum_size = Vector2(VIEW_SIDE, VIEW_SIDE)
	# White all around: it is not one of the formations.
	for state: String in ["normal", "hover", "pressed"]:
		var box: StyleBoxFlat = _view_button.get_theme_stylebox(state, "RoundButton").duplicate()
		box.border_color = UiTheme.color("selected")
		box.set_border_width_all(5)
		_view_button.add_theme_stylebox_override(state, box)
	footer.add_child(_view_button)
	footer.add_child(UiBuild.spacer())
	if on_the_way:
		_done = add_footer_button("BTN_NEXT", func() -> void: Screens.go("court_select"), true)
	else:
		_done = add_footer_button("BTN_DONE", go_back, true)
	_done.custom_minimum_size.y = PersonBar.HEIGHT
	_done.size_flags_vertical = SIZE_SHRINK_CENTER


## Everything that depends on the size of the screen.
func _place() -> void:
	var edge := float(Config.get_value("ui", "screen_margin_x", 104))
	var panel := minf(PANEL_MOST, 370.0 + (size.x - 1920.0) * 0.16)
	_bottom_left.custom_minimum_size = Vector2(size.x * 0.5 + VIEW_RIGHT - VIEW_SIDE * 0.5 - GAP - edge, PersonBar.HEIGHT)
	_done.custom_minimum_size.x = panel
	var room := Rect2(size.x - edge - panel, TOP, panel, size.y - TOP - BOTTOM) if _mine else Rect2()
	if _mine:
		_others.position = Vector2(room.position.x, 146.0)
		_others.size = Vector2(panel, 60.0)
	_board.arrange(room, Rect2(0.0, 0.0, size.x, 150.0))
	_refresh()


func _formation_id() -> String:
	return SaveGame.formation_id if _mine else MatchSetup.get_formation_id()


func _refresh() -> void:
	var formation := FormationData.load_formation(_formation_id())
	var team := SaveGame.my_crew_data() if _mine else Roster.team(MatchSetup.get_home_team_id())
	var five := team.players if _mine else _best_places(team, formation)
	var others: Array[String] = []
	if _mine:
		others = SaveGame.bench()
		coins_pill.refresh()
		_others.queue_redraw()
	_board.show_crew(five, formation, others, _chosen)
	_strength.show_crew(team, five, formation, tr("SQUAD_STRENGTH") if _mine else team.name)
	_formations.visible = _chosen.is_empty()
	_person.visible = not _chosen.is_empty()
	if not _chosen.is_empty():
		var slot := SaveGame.starters.find(_chosen)
		_person.show_player(Roster.player(_chosen), formation.role(slot) if slot >= 0 else "")


## A street crew's players in the order of the places the match will give them.
func _best_places(team: TeamData, formation: FormationData) -> Array:
	var profiles: Array[PlayerProfile] = []
	for entry in team.players:
		profiles.append(Roster.player(str(entry.get("id", ""))))
	var five: Array = []
	for index in SlotAssigner.assign(profiles, formation):
		five.append(team.players[index])
	return five


func _choose_formation(formation_id: String) -> void:
	if _mine:
		SaveGame.set_formation(formation_id)
	if on_the_way or MatchSetup.get_home_team_id() == SaveGame.MY_CREW_ID:
		MatchSetup.formation_id = formation_id
	_refresh()


## The first touch chooses a player, a second one on another player changes their places.
func _on_touched(player_id: String) -> void:
	if player_id.is_empty() and _chosen.is_empty():
		return
	Sfx.play("ui_click")
	if player_id.is_empty() or player_id == _chosen:
		_chosen = ""
		_refresh()
	elif _chosen.is_empty() or (not SaveGame.starters.has(_chosen) and not SaveGame.starters.has(player_id)):
		_chosen = player_id
		_refresh()
	else:
		_change_places(_chosen, player_id)


func _change_places(a: String, b: String) -> void:
	SaveGame.swap(a, b)
	_chosen = ""
	Sfx.play("ui_click")
	_refresh()


func _turn() -> void:
	_board.turn()
	_view_button.icon = UiBuild.icon("cards" if _board.standing else "camera")


func _level_up(player_id: String) -> void:
	SaveGame.upgrade(player_id)
	_refresh()
	if _player_card.visible:
		_player_card.show_player(Roster.player(player_id), 0, true)


func _open_shop() -> void:
	MatchSetup.shop_from = "formation_select" if on_the_way else "squad"
	Screens.go("shop")


func _paint_others() -> void:
	var count := str(SaveGame.bench().size())
	var width := UiTheme.font_strong.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	UiDraw.text_left(_others, UiTheme.font, tr("LABEL_BENCH"), Vector2(0.0, 30.0), 40, UiTheme.color("text_dim"))
	UiDraw.text_left(_others, UiTheme.font_strong, count, Vector2(_others.size.x - width - 8.0, 30.0), 44, UiTheme.color("accent_3"))
