class_name TeamCard
extends Control
## A crew's half of the "choose the crews" page: its color, its best man, its badge, name and
## rating, and the 5 players. Tapping a player emits player_pressed (the screen opens his page).
## side 0 = your crew (texts on the left), 1 = the opponent (texts on the right).

signal player_pressed(profile: PlayerProfile, number: int)

const RADIUS := 44.0
const EDGE := 148.0
## The list of players: this wide, or this part of a narrow panel.
const LIST_WIDTH := 440.0
const LIST_PART := 0.45
const ROW_HEIGHT := 78.0
const HEAD_HEIGHT := 128.0

var side := 0

var _team: TeamData
var _picture: Texture2D
var _badge := CrewBadge.new(null, HEAD_HEIGHT)
var _name := UiBuild.plain("", "heading")
var _rating := UiBuild.plain("", "small")
var _list := UiBuild.vbox(0)


func _init(on_side: int = 0) -> void:
	side = on_side
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	var align := HORIZONTAL_ALIGNMENT_LEFT if side == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	for label: Label in [_name, _rating]:
		label.horizontal_alignment = align
		add_child(label)
	_name.add_theme_font_size_override("font_size", 66)
	add_child(_badge)
	add_child(_list)
	resized.connect(_place)


func show_team(team: TeamData) -> void:
	_team = team
	_picture = PlayerPictures.bust(PlayerPictures.face_of(team))
	_badge.show_team(team)
	_name.text = team.name.to_upper()
	_rating.text = tr("LABEL_TEAM_RATING") % team_rating(team)
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for entry in team.players:
		var profile: PlayerProfile = Roster.player(str(entry.get("id", "")))
		if profile != null:
			_list.add_child(_player_row(profile, int(entry.get("number", 0))))
	_place()
	queue_redraw()


## Average of the players' best overall ratings.
static func team_rating(team: TeamData) -> int:
	var total := 0
	var count := 0
	for entry in team.players:
		var profile: PlayerProfile = Roster.player(str(entry.get("id", "")))
		if profile != null:
			total += Ratings.best_overall(profile)
			count += 1
	return roundi(float(total) / float(maxi(1, count)))


func _list_width() -> float:
	return minf(LIST_WIDTH, size.x * LIST_PART)


func _place() -> void:
	var words := size.x - EDGE - HEAD_HEIGHT - 44.0
	var from_left := side == 0
	_badge.size = Vector2(HEAD_HEIGHT, HEAD_HEIGHT)
	_badge.position = Vector2(EDGE - 12.0 if from_left else size.x - EDGE - HEAD_HEIGHT + 12.0, 26.0)
	_name.position = Vector2(EDGE + HEAD_HEIGHT if from_left else 32.0, 26.0)
	_name.size = Vector2(words, 80.0)
	_rating.position = Vector2(_name.position.x, 96.0)
	_rating.size = Vector2(words, 50.0)
	var wide := _list_width()
	_list.size = Vector2(wide, 5.0 * ROW_HEIGHT)
	_list.position = Vector2(EDGE if from_left else size.x - EDGE - wide, size.y - 5.0 * ROW_HEIGHT - 36.0)


func _draw() -> void:
	if _team == null:
		return
	var box := Rect2(Vector2.ZERO, size)
	# A black kit shows on the menu blue.
	var kit := _team.color("kit", Color.WHITE)
	if kit.get_luminance() < HudDraw.num("dark_kit_luminance", 0.16):
		kit = UiTheme.color("tile_flat")
	UiDraw.fade(self, box, RADIUS, [[0.0, kit.darkened(0.72)], [1.0, kit.darkened(0.15 if kit.get_luminance() < 0.3 else 0.38)]])
	if _picture != null:
		var tall := size.y * 0.98
		var room := size.x - EDGE - _list_width()
		var middle := EDGE + _list_width() + room * 0.46 if side == 0 else room * 0.54
		UiDraw.picture(self, _picture, Rect2(middle - tall * 0.5, size.y - tall, tall, tall), box, RADIUS)


func _player_row(profile: PlayerProfile, number: int) -> Button:
	var row := Button.new()
	row.theme_type_variation = "BareButton"
	row.custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
	row.focus_mode = FOCUS_NONE
	row.pressed.connect(func() -> void:
		Sfx.play("ui_click")
		player_pressed.emit(profile, number))
	row.draw.connect(_draw_row.bind(row, profile))
	return row


func _draw_row(row: Button, profile: PlayerProfile) -> void:
	var letters := UiTheme.font_size("body")
	var middle := ROW_HEIGHT * 0.5
	var ink := UiTheme.color("text")
	UiDraw.text_left(row, UiTheme.font, UiBuild.position_name(str(profile.positions[0])), Vector2(0.0, middle), letters, Color(ink, 0.75))
	UiDraw.text_left(row, UiTheme.font, profile.short_name, Vector2(104.0, middle), letters, ink, row.size.x - 164.0)
	UiDraw.text_left(row, UiTheme.font_strong, str(Ratings.best_overall(profile)), Vector2(row.size.x - 44.0, middle), letters, ink)
	row.draw_rect(Rect2(0.0, ROW_HEIGHT - 3.0, row.size.x, 3.0), Color(ink, 0.17))
