extends MenuScreen
## Quick match, step 3: the court (walls or not), the difficulty and the match length, then PLAY.

const DIFFICULTY_KEYS := {"easy": "DIFF_EASY", "normal": "DIFF_NORMAL", "hard": "DIFF_HARD"}


func _ready() -> void:
	build_frame("TITLE_COURT")
	add_coins()
	var courts := UiBuild.hbox(28)
	courts.size_flags_vertical = SIZE_EXPAND_FILL
	var court_group := ButtonGroup.new()
	for court_id in Config.get_value("match", "courts", ["cage_concrete"]):
		courts.add_child(_court_tile(str(court_id), court_group))
	content.add_child(courts)
	var difficulties: Array = []
	for diff in Config.get_value("match", "difficulties", ["easy", "normal", "hard"]):
		difficulties.append([str(diff), str(DIFFICULTY_KEYS.get(str(diff), diff))])
	_option("LABEL_DIFFICULTY", UiBuild.segments("Diff", difficulties, MatchSetup.get_difficulty(),
		func(id: String) -> void: MatchSetup.difficulty = id))
	var lengths: Array = []
	for minutes in Config.get_value("ui", "match_minutes", [3, 4, 5]):
		lengths.append([str(int(minutes)), tr("MINUTES_FMT") % int(minutes)])
	_option("LABEL_MATCH_LENGTH", UiBuild.segments("Minutes", lengths, str(MatchSetup.get_match_minutes()),
		func(id: String) -> void: MatchSetup.match_minutes = int(id), false))
	footer.add_theme_constant_override("separation", 48)
	footer.add_child(UiBuild.spacer())
	var play := add_footer_button("BTN_PLAY", func() -> void: Screens.go("match"), true)
	play.custom_minimum_size = Vector2(360.0, 132.0)
	play.size_flags_vertical = SIZE_SHRINK_END
	play.add_theme_font_size_override("font_size", 64)


func go_back() -> void:
	Screens.go("formation_select")


func _court_tile(court_id: String, group: ButtonGroup) -> PictureTile:
	var court := CourtData.load_court(court_id)
	var rule := tr("COURT_WALLS_ON") if court.walls else tr("COURT_WALLS_OFF")
	if court.ball_friction_mult > 1.2:
		rule = tr("COURT_SAND")
	var unlocked := SaveGame.court_unlocked(court_id)
	var tile := PictureTile.new(court.name_key, rule)
	tile.name = "Court_" + court_id
	tile.cover_picture = PlayerPictures.court(court_id)
	tile.title_size = 60
	tile.size_flags_horizontal = SIZE_EXPAND_FILL
	tile.toggle_mode = true
	tile.button_group = group
	tile.disabled = not unlocked
	tile.price = 0 if unlocked else SaveGame.court_price(court_id)
	if not unlocked and MatchSetup.get_court_id() == court_id:
		MatchSetup.court_id = ""
	tile.button_pressed = unlocked and court_id == MatchSetup.get_court_id()
	tile.pressed.connect(func() -> void: MatchSetup.choose_court(court_id))
	return tile


func _option(title_key: String, choices: Control) -> void:
	var box := UiBuild.vbox(6)
	box.size_flags_vertical = SIZE_SHRINK_END
	box.add_child(UiBuild.label(title_key, "small", "text_dim"))
	box.add_child(choices)
	footer.add_child(box)
