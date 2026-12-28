class_name MiniCard
extends Control
## A player as a small card, on the My Team court and among the other players: rating, position, face and
## name. Out of his position it is red, with what he is worth there.

const SIZE := Vector2(188.0, 200.0)
const RADIUS := 26.0
const BAND := 50.0
## In the bust pictures: a head as high as this part of the card, its top this far from the card's top.
const HEAD_PART := 0.37
const HEAD_TOP := 0.035

enum Mark { NONE, CHOSEN, ASKED, TARGET }

var player_id := ""
## What a touch or a drag says about him: chosen (white frame), can be chosen next, or under the finger.
var mark := Mark.NONE:
	set(value):
		if value != mark:
			mark = value
			queue_redraw()

var _role := ""
var _name := ""
var _best := 0
var _here := 0
var _natural := true
var _picture: Texture2D


## role: his place on the court, "" for the others.
func _init(id: String, role: String = "", width: float = SIZE.x) -> void:
	name = "Card_" + id
	mouse_filter = MOUSE_FILTER_IGNORE
	size = SIZE * width / SIZE.x
	pivot_offset = size * 0.5
	var profile: PlayerProfile = Roster.player(id)
	player_id = id
	_natural = role.is_empty() or profile.positions.has(role)
	_role = role if not role.is_empty() else str(profile.positions[0])
	_name = profile.short_name
	_best = Ratings.best_overall(profile)
	_here = Ratings.overall(profile, _role)
	_picture = PlayerPictures.bust(id)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * size.x / SIZE.x)
	var box := Rect2(Vector2.ZERO, SIZE)
	var ink := UiTheme.color("text")
	var red := UiTheme.color("bad")
	var dark := UiTheme.color("go_ink")
	var bottom := UiTheme.color("tile_bottom")
	_shadow(box)
	UiDraw.fade(self, box, RADIUS, [[0.0, UiTheme.color("tile_top")], [1.0, bottom]])
	if _picture != null:
		UiDraw.picture(self, _picture, _bust_place(), box, RADIUS)
	_side_shade(bottom)
	UiDraw.fade(self, box, RADIUS, [[0.0, Color(bottom, 0.0)], [1.0 - BAND / SIZE.y - 0.001, Color(bottom, 0.0)],
		[1.0 - BAND / SIZE.y, UiTheme.color("tile_shade")], [1.0, UiTheme.color("tile_shade")]])
	UiDraw.text_left(self, UiTheme.font_strong, str(_best), Vector2(13.0, 38.0), 60, ink)
	var place := UiBuild.position_name(_role)
	if _natural:
		UiDraw.text_left(self, UiTheme.font_strong, place, Vector2(14.0, 82.0), 34, ink)
	else:
		HudDraw.box(self, Rect2(9.0, 64.0, 58.0, 76.0), red, 12.0)
		HudDraw.text(self, UiTheme.font_strong, place, Vector2(38.0, 82.0), 32, dark, 52.0)
		HudDraw.text(self, UiTheme.font_strong, str(_here), Vector2(38.0, 119.0), 40, dark)
	HudDraw.text(self, UiTheme.font, _name, Vector2(SIZE.x * 0.5, SIZE.y - BAND * 0.5), 32, ink, SIZE.x - 18.0)
	UiDraw.outline(self, box, RADIUS, Color(UiTheme.color("accent_3"), 0.55) if _natural else red, 3.0)
	match mark:
		Mark.CHOSEN: UiDraw.outline(self, box.grow(3.0), RADIUS + 3.0, UiTheme.color("selected"), 8.0)
		Mark.ASKED: UiDraw.outline(self, box.grow(4.0), RADIUS + 4.0, UiTheme.color("accent_3"), 5.0)
		Mark.TARGET: UiDraw.outline(self, box.grow(8.0), RADIUS + 8.0, UiTheme.color("selected"), 10.0)


func _shadow(box: Rect2) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = UiTheme.color("tile_bottom")
	style.set_corner_radius_all(int(RADIUS))
	style.shadow_color = Color(0.0, 0.0, 0.04, 0.42)
	style.shadow_size = 18
	style.shadow_offset = Vector2(0.0, 8.0)
	draw_style_box(style, box)


## The picture is placed by the head (busts.json), so that all the faces have the same size.
func _bust_place() -> Rect2:
	var head: Array = Config.get_section("busts").get(player_id, [0.17, 0.22])
	var side := SIZE.y * HEAD_PART / float(head[1])
	side = clampf(side, SIZE.y, SIZE.y * 2.4)
	return Rect2(SIZE.x * 0.63 - side * 0.5, SIZE.y * HEAD_TOP - side * float(head[0]), side, side)


## Behind the rating and the position the picture is darker.
func _side_shade(ink: Color) -> void:
	var half := UiDraw.rounded(Rect2(0.0, 0.0, SIZE.x * 0.62, SIZE.y - BAND), RADIUS)
	var colors := PackedColorArray()
	for p in half:
		colors.append(Color(ink, 0.75 * (1.0 - p.x / (SIZE.x * 0.62))))
	draw_polygon(half, colors)
