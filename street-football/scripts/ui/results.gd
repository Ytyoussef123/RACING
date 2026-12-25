extends MenuScreen
## After the final whistle: win / draw / loss, the score, the goals (time, scorer), the match stats
## and the coins earned, with the man of the match on the left. REMATCH plays the same match again.

const STAT_ROWS := [
	["STAT_POSSESSION", "possession"],
	["STAT_SHOTS", "shots"],
	["STAT_PASSES", "passes_completed"],
	["STAT_BALLS_WON", "balls_won"],
	["STAT_SAVES", "saves"],
	["STAT_FOULS", "fouls"],
]
const LEFT_PART := 0.355

var _home: TeamData
var _away: TeamData


func _ready() -> void:
	build_frame("", ScreenBackground.new(0.4, 0.4))
	var r: Dictionary = MatchSetup.last_result
	_home = Roster.team(str(r.get("home_id", MatchSetup.get_home_team_id())))
	_away = Roster.team(str(r.get("away_id", MatchSetup.get_away_team_id())))
	var goals: Array = r.get("goals", [])
	var man := HeroView.new(_best_man(goals), 0.94)
	man.anchor_right = LEFT_PART
	man.anchor_bottom = 1.0
	add_child(man)
	move_child(man, 1)
	# Everything stands to the right of the player.
	var margin := content.get_parent().get_parent() as MarginContainer
	margin.anchor_left = LEFT_PART
	margin.add_theme_constant_override("margin_left", 0)
	top_bar.visible = false
	var home_score := int(r.get("home_score", 0))
	var away_score := int(r.get("away_score", 0))
	content.add_child(_headline(home_score, away_score))
	content.add_child(_score_row(home_score, away_score))
	var row := UiBuild.hbox(28)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_child(_goals_card(goals))
	row.add_child(_stats_card(r.get("stats", {})))
	content.add_child(row)
	if r.has("coins_earned"):
		footer.add_child(UiBuild.coin())
		footer.add_child(UiBuild.plain(tr("COINS_EARNED") % int(r["coins_earned"]), "button"))
	footer.add_child(UiBuild.spacer())
	add_footer_button("BTN_MAIN_MENU", go_back)
	add_footer_button("BTN_REMATCH", func() -> void: Screens.go("match"), true)


func go_back() -> void:
	Screens.go("main_menu")


## Your best scorer, or your crew's best man if you did not score.
func _best_man(goals: Array) -> String:
	var counts := {}
	for goal: Dictionary in goals:
		if int(goal.get("team", 0)) == 0 and not bool(goal.get("own_goal", false)):
			var scorer := str(goal.get("scorer", ""))
			counts[scorer] = int(counts.get(scorer, 0)) + 1
	var best := ""
	var most := 0
	for entry in _home.players:
		var id := str(entry.get("id", ""))
		var scored := int(counts.get(Roster.player(id).short_name, 0))
		if scored > most:
			most = scored
			best = id
	return best if most > 0 else PlayerPictures.face_of(_home)


func _headline(home_score: int, away_score: int) -> Label:
	var key := "RESULT_DRAW"
	if home_score > away_score:
		key = "RESULT_WIN"
	elif home_score < away_score:
		key = "RESULT_LOSS"
	return UiBuild.label(key, "title")


func _score_row(home_score: int, away_score: int) -> HBoxContainer:
	var row := UiBuild.hbox(28)
	row.add_child(CrewBadge.new(_home, 140.0))
	row.add_child(UiBuild.plain(_home.name, "button"))
	var score := UiBuild.plain("%d – %d" % [home_score, away_score], "title")
	score.add_theme_font_size_override("font_size", 164)
	score.add_theme_constant_override("line_spacing", 0)
	score.custom_minimum_size.y = 150.0
	row.add_child(score)
	row.add_child(UiBuild.plain(_away.name, "button"))
	row.add_child(CrewBadge.new(_away, 140.0))
	return row


func _goals_card(goals: Array) -> PanelContainer:
	var card := UiBuild.card()
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	var box := UiBuild.vbox(6)
	card.add_child(box)
	box.add_child(UiBuild.label("LABEL_GOALS", "body"))
	if goals.is_empty():
		box.add_child(UiBuild.label("NO_GOALS", "small", "text_dim"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := UiBuild.vbox(6)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	for goal: Dictionary in goals:
		var line := UiBuild.hbox(24)
		var time := UiBuild.plain(str(goal.get("time", "")), "small", "text_dim")
		time.custom_minimum_size.x = 76.0
		line.add_child(time)
		var scorer := str(goal.get("scorer", "?"))
		if bool(goal.get("own_goal", false)):
			scorer += " (%s)" % tr("LABEL_OWN_GOAL")
		var who := UiBuild.plain(scorer, "small", "text" if int(goal.get("team", 0)) == 0 else "bar_rival")
		who.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(UiBuild.fit(who))
		list.add_child(line)
	return card


func _stats_card(stats: Dictionary) -> PanelContainer:
	var card := UiBuild.card()
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.5
	var box := UiBuild.vbox(0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(box)
	for row: Array in STAT_ROWS:
		var values: Array = stats.get(str(row[1]), [0, 0])
		box.add_child(_stat_line(str(row[0]), int(values[0]), int(values[1]), "%" if str(row[1]) == "possession" else ""))
	return card


func _stat_line(text_key: String, home: int, away: int, suffix: String) -> HBoxContainer:
	var line := UiBuild.hbox(28)
	line.size_flags_vertical = SIZE_EXPAND_FILL
	var middle := UiBuild.vbox(0)
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := UiBuild.label(text_key, "small", "text", HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_font_size_override("font_size", 32)
	middle.add_child(title)
	var bar := StatBar.new(12.0)
	bar.split = true
	bar.top_value = maxf(1.0, home + away)
	bar.value = home if home + away > 0 else 0.5
	middle.add_child(bar)
	for value: int in [home, away]:
		var number := UiBuild.plain(str(value) + suffix, "body", "text", HORIZONTAL_ALIGNMENT_CENTER)
		number.custom_minimum_size.x = 92.0
		line.add_child(number)
	line.add_child(middle)
	line.move_child(middle, 1)
	return line
