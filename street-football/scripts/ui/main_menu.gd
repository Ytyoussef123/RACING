extends MenuScreen
## Home page: the crew's best man on the night court and three big doors: quick match, my crew and
## shop. Settings is the gear in the corner. Android back quits the app here.

const TILES_PART := 0.486
const GAP := 24


func _ready() -> void:
	build_frame("", ScreenBackground.new(0.0, 0.4))
	var crew := SaveGame.my_crew_data()
	var man := HeroView.new(PlayerPictures.face_of(crew), 0.97)
	man.anchor_left = 0.03
	man.anchor_right = 0.57
	man.anchor_bottom = 1.0
	add_child(man)
	move_child(man, 1)
	top_bar.add_child(CrewBadge.pill(crew))
	top_bar.move_child(top_bar.get_child(-1), 0)
	add_coins()
	var gear := UiBuild.round_button("gear", func() -> void: Screens.go("settings"))
	gear.name = "MENU_SETTINGS"
	top_bar.add_child(gear)
	var row := UiBuild.hbox(0)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.size_flags_vertical = SIZE_EXPAND_FILL
	content.add_child(row)
	var left := UiBuild.spacer()
	left.mouse_filter = MOUSE_FILTER_IGNORE
	left.size_flags_stretch_ratio = 1.0 - TILES_PART
	row.add_child(left)
	row.add_child(_doors())


func go_back() -> void:
	get_tree().quit()


func _doors() -> VBoxContainer:
	var doors := UiBuild.vbox(GAP)
	doors.size_flags_horizontal = SIZE_EXPAND_FILL
	doors.size_flags_stretch_ratio = TILES_PART
	var play := _door("MENU_QUICK_MATCH", tr("MENU_QUICK_MATCH_SUB"), "team_select")
	play.fill = UiTheme.color("go")
	play.ink = UiTheme.color("go_ink")
	play.title_size = 122
	play.size_flags_stretch_ratio = 1.12
	play.side_picture = load("res://assets/art/ui/ball.webp")
	play.side_height = 1.0
	play.side_center = Vector2(0.88, 0.36)
	doors.add_child(play)
	var pair := UiBuild.hbox(GAP)
	pair.size_flags_vertical = SIZE_EXPAND_FILL
	doors.add_child(pair)
	var crew := _door("MENU_MY_CREW", tr("MENU_MY_CREW_SUB") % SaveGame.owned.size(), "squad")
	crew.fill = UiTheme.color("tile_flat")
	crew.side_picture = PlayerPictures.bust(_second_man())
	crew.side_height = 0.98
	crew.side_center = Vector2(0.81, 0.53)
	crew.side_text_edge = 0.24
	pair.add_child(crew)
	var shop := _door("MENU_SHOP", tr("MENU_SHOP_SUB"), "shop")
	shop.cover_picture = ScreenBackground.COURT
	pair.add_child(shop)
	return doors


func _door(text_key: String, line: String, screen_id: String) -> PictureTile:
	var tile := PictureTile.new(text_key, line)
	tile.name = text_key
	tile.size_flags_horizontal = SIZE_EXPAND_FILL
	tile.size_flags_vertical = SIZE_EXPAND_FILL
	tile.pressed.connect(func() -> void: Screens.go(screen_id))
	return tile


## Someone else than the man standing on the left.
func _second_man() -> String:
	var others := SaveGame.my_crew_data()
	var first := PlayerPictures.face_of(others)
	others.players = others.players.filter(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) != first)
	return PlayerPictures.face_of(others)
