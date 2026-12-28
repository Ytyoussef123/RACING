class_name CrewStrength
extends Control
## Badge and strength of a crew at the top of the My Team page: the average of the five at their best, and in
## red what they are worth at these places when somebody is out of position.

var _team: TeamData
var _caption := ""
var _force := 0
var _there := 0
var _no_keeper := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(0.0, 92.0)


## places: the crew's players in the order of the formation's places.
func show_crew(team: TeamData, places: Array, formation: FormationData, caption: String) -> void:
	_team = team
	_caption = caption
	_force = TeamCard.team_rating(team)
	var total := 0.0
	for slot in range(places.size()):
		total += Ratings.overall(Roster.player(str(places[slot]["id"])), formation.role(slot))
	_there = roundi(total / maxf(1.0, places.size()))
	_no_keeper = not places.is_empty() and not (Roster.player(str(places[0]["id"])) as PlayerProfile).is_keeper()
	custom_minimum_size.x = _words_left() + maxf(_width(UiTheme.font, _caption, 40), _width(UiTheme.font, _red_line(), 36))
	queue_redraw()


func _red_line() -> String:
	if _there >= _force and not _no_keeper:
		return ""
	return tr("SQUAD_NO_KEEPER") if _no_keeper else tr("SQUAD_THERE") % _there


func _words_left() -> float:
	return 111.0 + _width(UiTheme.font_strong, str(_force), 92)


func _draw() -> void:
	if _team == null:
		return
	var middle := size.y * 0.5
	CrewCrest.paint(self, _team.crest, Vector2(42.0, middle), 36.0, _team.color("kit", Color.WHITE))
	UiDraw.text_left(self, UiTheme.font_strong, str(_force), Vector2(95.0, middle), 92, UiTheme.color("text"))
	var red := _red_line()
	UiDraw.text_left(self, UiTheme.font, _caption, Vector2(_words_left(), middle - (20.0 if not red.is_empty() else 0.0)), 40, UiTheme.color("text_dim"))
	if not red.is_empty():
		UiDraw.text_left(self, UiTheme.font, red, Vector2(_words_left(), middle + 22.0), 36, UiTheme.color("bad"))


static func _width(font: Font, words: String, letters: int) -> float:
	return font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
