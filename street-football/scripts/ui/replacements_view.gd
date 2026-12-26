class_name ReplacementsView
extends Control
## Replacements during the match, over the pause menu: the five on the court above, the bench below.
## Tap a player, then the one who takes his place; the changes are made by CONFIRM, the arrow
## forgets them.

signal confirmed(lineup: Array[String])

const TILE := Vector2(288.0, 340.0)

var _bench: MatchBench
## The five as they will be, in the order of team.players.
var _lineup: Array[String] = []
var _selected: String = ""
var _court_box: HBoxContainer
var _bench_box: HBoxContainer
var _warning: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = UiTheme.color("background")
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(back)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, int(Config.get_value("ui", "screen_margin_x", 104)))
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(Config.get_value("ui", "screen_margin_y", 40)))
	add_child(margin)
	var column := UiBuild.vbox(16)
	margin.add_child(column)
	var top := UiBuild.hbox(24)
	column.add_child(top)
	var arrow := UiBuild.round_button("back", hide)
	arrow.name = "BTN_CANCEL"
	top.add_child(arrow)
	var words := UiBuild.vbox(-8)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(words)
	words.add_child(UiBuild.label("TITLE_REPLACEMENTS", "button"))
	_warning = UiBuild.fit(UiBuild.label("REPLACE_HINT", "small", "text_dim"))
	words.add_child(_warning)
	var confirm := UiBuild.button("BTN_CONFIRM_PLAY", "AccentButton", 420.0)
	confirm.pressed.connect(func() -> void: confirmed.emit(_lineup))
	top.add_child(confirm)
	_court_box = _row(column, "LABEL_ON_COURT")
	_bench_box = _row(column, "LABEL_BENCH")
	hide()


func open(bench: MatchBench) -> void:
	_bench = bench
	_lineup = bench.lineup()
	_selected = ""
	_refresh()
	show()


func _row(parent: Container, title_key: String) -> HBoxContainer:
	parent.add_child(UiBuild.label(title_key, "small", "text_dim"))
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	parent.add_child(scroll)
	var tiles := UiBuild.hbox(24)
	scroll.add_child(tiles)
	return tiles


## Everybody who is not in the five as they will be.
func _bench_ids() -> Array[String]:
	var ids: Array[String] = []
	for player_id: String in _bench.on_court() + _bench.waiting:
		if not _lineup.has(player_id):
			ids.append(player_id)
	return ids


func _refresh() -> void:
	for box: HBoxContainer in [_court_box, _bench_box]:
		for tile in box.get_children():
			box.remove_child(tile)
			tile.queue_free()
	var no_keeper := false
	var players := _bench.team.players.duplicate()
	players.sort_custom(func(a: Player, b: Player) -> bool: return a.slot_index < b.slot_index)
	for p: Player in players:
		var id := _lineup[_bench.team.players.find(p)]
		var tile := _add_tile(_court_box, id, p.role)
		if id != p.profile.id:
			tile.set_tag("TAG_IN", "good")
		if p.is_keeper and not (Roster.player(id) as PlayerProfile).is_keeper():
			no_keeper = true
	for id in _bench_ids():
		var tile := _add_tile(_bench_box, id, "")
		if not _bench.waiting.has(id):
			tile.set_tag("TAG_OUT", "bad")
	_warning.text = "REPLACE_NO_KEEPER" if no_keeper else "REPLACE_HINT"
	_warning.add_theme_color_override("font_color", UiTheme.color("bad" if no_keeper else "text_dim"))


func _add_tile(box: HBoxContainer, id: String, role: String) -> ReplacementTile:
	var tile := ReplacementTile.new(Roster.player(id), TILE, _bench.energy_of(id), role)
	tile.button_pressed = id == _selected
	tile.pressed.connect(_on_tile.bind(id))
	box.add_child(tile)
	return tile


## The first tap chooses a player; a tap on the other row makes the change, on the same row it
## chooses another player.
func _on_tile(id: String) -> void:
	if id == _selected:
		_selected = ""
	elif _selected.is_empty() or _lineup.has(id) == _lineup.has(_selected):
		_selected = id
	else:
		var goes_in := _selected if _lineup.has(id) else id
		var goes_out := id if _lineup.has(id) else _selected
		_lineup[_lineup.find(goes_out)] = goes_in
		_selected = ""
	_refresh()
