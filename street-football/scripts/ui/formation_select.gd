extends MenuScreen
## The formation: your crew standing on the court, and the formations to choose from. Quick match,
## step 2, or opened from My Crew (MatchSetup.formation_from_squad): then DONE goes back there.

## Screens narrower than this (16:9) get smaller formation buttons.
const NARROW := 2200.0

var _preview: FormationPreview
var _from_squad := false


func _ready() -> void:
	_from_squad = MatchSetup.formation_from_squad
	MatchSetup.formation_from_squad = false
	_preview = FormationPreview.new()
	build_frame("TITLE_FORMATION", _preview)
	top_bar.add_child(CrewBadge.pill(Roster.team(MatchSetup.get_home_team_id())))
	var narrow := get_viewport_rect().size.x < NARROW
	footer.add_theme_constant_override("separation", 16 if narrow else 24)
	var group := ButtonGroup.new()
	for formation_id in FormationData.all_ids():
		var id := str(formation_id)
		var chip := FormationChip.new(id, group, narrow)
		chip.button_pressed = id == MatchSetup.get_formation_id()
		chip.pressed.connect(_select.bind(id))
		footer.add_child(chip)
	footer.add_child(UiBuild.spacer())
	if _from_squad:
		add_footer_button("BTN_DONE", go_back, true)
	else:
		add_footer_button("BTN_NEXT", func() -> void: Screens.go("court_select"), true)
	footer.get_child(-1).custom_minimum_size.x = 240.0
	_refresh()


func go_back() -> void:
	Screens.go("squad" if _from_squad else "team_select")


func _select(formation_id: String) -> void:
	MatchSetup.formation_id = formation_id
	if MatchSetup.get_home_team_id() == SaveGame.MY_CREW_ID:
		SaveGame.formation_id = formation_id
		SaveGame.save()
	_refresh()


func _refresh() -> void:
	_preview.show_formation(Roster.team(MatchSetup.get_home_team_id()),
		FormationData.load_formation(MatchSetup.get_formation_id()))
