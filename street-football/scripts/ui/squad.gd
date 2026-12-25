extends MenuScreen
## My Crew: your signed players as tiles, starters then bench. Tap two players to swap them. The
## bar below is about the last one you tapped: his level, his statistics and the next level.

const TILE := Vector2(288.0, 540.0)

var _player_card: PlayerCard
var _warning: Label
var _starters_box: HBoxContainer
var _bench_box: HBoxContainer
var _bar: HBoxContainer
var _crew_pill: Control
## First player of a swap, "" when none is waiting.
var _selected: String = ""
## Player the bar is about.
var _shown: String = ""


func _ready() -> void:
	build_frame("MENU_MY_CREW")
	_warning = UiBuild.label("SQUAD_NO_KEEPER", "small", "bad")
	top_bar.add_child(_warning)
	add_coins()
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	content.add_child(scroll)
	var sides := UiBuild.hbox(56)
	scroll.add_child(sides)
	_starters_box = _side(sides, "LABEL_STARTERS")
	_bench_box = _side(sides, "LABEL_BENCH")
	var card := UiBuild.card()
	content.add_child(card)
	_bar = UiBuild.hbox(24)
	card.add_child(_bar)
	_player_card = PlayerCard.new()
	_player_card.swap_pressed.connect(_start_swap)
	_player_card.level_pressed.connect(_level_up)
	add_child(_player_card)
	_shown = PlayerPictures.face_of(SaveGame.my_crew_data())
	_refresh()


func go_back() -> void:
	if _player_card.visible:
		_player_card.hide()
		return
	Screens.go("main_menu")


func _side(parent: Container, title_key: String) -> HBoxContainer:
	var box := UiBuild.vbox(8)
	box.add_child(UiBuild.label(title_key, "body", "text_dim"))
	var tiles := UiBuild.hbox(24)
	box.add_child(tiles)
	parent.add_child(box)
	return tiles


func _refresh() -> void:
	coins_pill.refresh()
	if _crew_pill != null:
		_crew_pill.free()
	_crew_pill = CrewBadge.pill(SaveGame.my_crew_data())
	top_bar.add_child(_crew_pill)
	top_bar.move_child(_crew_pill, coins_pill.get_index())
	_warning.visible = not SaveGame.has_keeper_starting()
	_fill(_starters_box, SaveGame.starters)
	_fill(_bench_box, SaveGame.bench())
	_fill_bar()


func _fill(box: HBoxContainer, ids: Array[String]) -> void:
	_empty(box)
	for player_id in ids:
		var tile := PlayerTile.new(Roster.player(player_id), TILE)
		tile.toggle_mode = true
		tile.button_pressed = player_id == _selected
		tile.pressed.connect(_on_player_pressed.bind(player_id))
		box.add_child(tile)


func _empty(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _fill_bar() -> void:
	_empty(_bar)
	var profile: PlayerProfile = Roster.player(_shown)
	var words := UiBuild.vbox(-6)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_child(UiBuild.plain(profile.short_name, "button"))
	var hint := UiBuild.plain(tr("SQUAD_LEVEL_HINT" if _selected == _shown else "SQUAD_LEVEL") % SaveGame.level_of(_shown), "small", "text_dim")
	words.add_child(UiBuild.fit(hint))
	_bar.add_child(words)
	var info := UiBuild.button("BTN_STATS")
	info.name = "BTN_INFO"
	info.pressed.connect(_open_card)
	_bar.add_child(info)
	var formation := UiBuild.button("TITLE_FORMATION")
	formation.name = "BTN_FORMATION"
	formation.pressed.connect(_open_formation)
	_bar.add_child(formation)
	_bar.add_child(PlayerCard.level_button(_shown, _level_up.bind(_shown)))


func _open_card() -> void:
	_player_card.show_player(Roster.player(_shown), 0, true)


func _open_formation() -> void:
	MatchSetup.home_team_id = SaveGame.MY_CREW_ID
	MatchSetup.formation_id = SaveGame.formation_id
	MatchSetup.formation_from_squad = true
	Screens.go("formation_select")


func _level_up(player_id: String) -> void:
	SaveGame.upgrade(player_id)
	_refresh()
	if _player_card.visible:
		_open_card()


func _start_swap(player_id: String) -> void:
	_selected = player_id
	_shown = player_id
	_refresh()


## First tap selects a player, a second tap on another player swaps them.
func _on_player_pressed(player_id: String) -> void:
	_shown = player_id
	if _selected.is_empty():
		_selected = player_id
	else:
		if _selected != player_id:
			SaveGame.swap(_selected, player_id)
		_selected = ""
	_refresh()
