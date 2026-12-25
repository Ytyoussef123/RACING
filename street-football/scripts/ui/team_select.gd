extends MenuScreen
## Quick match, step 1: your crew against the opponent, each changed with the arrows.
## Tap a player to see his statistics.

const ARROW_EDGE := 24.0
const VS_SIDE := 148.0

var _home_card: TeamCard
var _away_card: TeamCard
var _player_card: PlayerCard


func _ready() -> void:
	build_frame("TITLE_TEAM_SELECT")
	_player_card = PlayerCard.new()
	var row := UiBuild.hbox(40)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	_home_card = _side(row, "Home", 0)
	_away_card = _side(row, "Away", 1)
	content.add_child(row)
	var middle := CenterContainer.new()
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	middle.offset_bottom = -60.0
	add_child(middle)
	middle.add_child(_versus())
	add_footer_button("BTN_NEXT", func() -> void: Screens.go("formation_select"), true)
	add_child(_player_card)
	_refresh()


func go_back() -> void:
	if _player_card.visible:
		_player_card.hide()
		return
	Screens.go("main_menu")


func _side(row: HBoxContainer, prefix: String, side: int) -> TeamCard:
	var card := TeamCard.new(side)
	card.player_pressed.connect(_player_card.show_player)
	row.add_child(card)
	_arrow(card, prefix + "Prev", "back", side == 0, prefix == "Home", -1)
	_arrow(card, prefix + "Next", "next", side == 1, prefix == "Home", 1)
	return card


## The outer arrow is in the middle of the edge, the inner one below, away from the VS badge.
func _arrow(card: TeamCard, id: String, icon: String, outer: bool, home: bool, step: int) -> void:
	var arrow := UiBuild.round_button(icon, _cycle.bind(home, step))
	arrow.name = id
	var on_left := icon == "back"
	var edge := ARROW_EDGE if outer else 72.0
	var side := UiBuild.ROUND_SIZE
	arrow.anchor_left = 0.0 if on_left else 1.0
	arrow.anchor_right = arrow.anchor_left
	arrow.anchor_top = 0.5 if outer else 1.0
	arrow.anchor_bottom = arrow.anchor_top
	arrow.offset_left = edge if on_left else -edge - side
	arrow.offset_right = arrow.offset_left + side
	arrow.offset_top = -side * 0.5 if outer else -side - 32.0
	arrow.offset_bottom = arrow.offset_top + side
	card.add_child(arrow)


func _versus() -> Control:
	var badge := Control.new()
	badge.mouse_filter = MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2(VS_SIDE, VS_SIDE)
	badge.draw.connect(func() -> void:
		var middle := Vector2(VS_SIDE, VS_SIDE) * 0.5
		HudDraw.disc(badge, middle, VS_SIDE * 0.5, UiTheme.color("go"))
		HudDraw.text(badge, UiTheme.FONT_STRONG, tr("LABEL_VS"), middle, 72, UiTheme.color("go_ink")))
	return badge


func _cycle(home: bool, step: int) -> void:
	if home:
		MatchSetup.home_team_id = MatchSetup.cycle_team(MatchSetup.get_home_team_id(), step, "", true)
		if MatchSetup.get_away_team_id() == MatchSetup.home_team_id:
			MatchSetup.away_team_id = MatchSetup.cycle_team(MatchSetup.home_team_id, 1, "")
	else:
		MatchSetup.away_team_id = MatchSetup.cycle_team(MatchSetup.get_away_team_id(), step, MatchSetup.get_home_team_id())
	_refresh()


func _refresh() -> void:
	_home_card.show_team(Roster.team(MatchSetup.get_home_team_id()))
	_away_card.show_team(Roster.team(MatchSetup.get_away_team_id()))
