class_name HudDraw
extends RefCounted
## Small drawing helpers shared by the match overlay (score card, touch buttons, pause button):
## fonts, centered text, rounded boxes, round-ended lines, arrow heads and a little ball.

const SEMI_BOLD: Font = preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
const BOLD: Font = preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
const EXTRA_BOLD: Font = preload("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")
## Height of a capital letter, as a part of the font size: centers text on its capitals.
const CAP_HEIGHT := 0.7


## Number of the match overlay: ui.json -> match_hud.
static func num(key: String, fallback: float) -> float:
	var numbers: Dictionary = Config.get_value("ui", "match_hud", {})
	return float(numbers.get(key, fallback))


## Text centered on `center`; the letters get smaller when it is wider than max_width (0 = no limit).
static func text(ci: CanvasItem, font: Font, value: String, center: Vector2, size: int, ink: Color, max_width: float = 0.0) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if max_width > 0.0 and width > max_width:
		size = maxi(1, floori(size * max_width / width))
		width = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_string(font, center + Vector2(-width * 0.5, size * CAP_HEIGHT * 0.5), value,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)


static func disc(ci: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	ci.draw_circle(center, radius, color, true, -1.0, true)


static func ring(ci: CanvasItem, center: Vector2, radius: float, color: Color, width: float) -> void:
	ci.draw_arc(center, radius, 0.0, TAU, 72, color, width, true)


static func box(ci: CanvasItem, rect: Rect2, fill: Color, radius: float, border: Color = Color.TRANSPARENT, border_width: int = 0) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(int(radius))
	style.corner_detail = 16
	style.border_color = border
	style.set_border_width_all(border_width)
	ci.draw_style_box(style, rect)


## Line through the points, with round ends when `round_ends` is on.
static func path(ci: CanvasItem, points: PackedVector2Array, ink: Color, width: float, round_ends: bool = true) -> void:
	ci.draw_polyline(points, ink, width, true)
	if round_ends:
		disc(ci, points[0], width * 0.5, ink)
		disc(ci, points[-1], width * 0.5, ink)


## Filled shape with smooth edges.
static func shape(ci: CanvasItem, points: PackedVector2Array, fill: Color) -> void:
	ci.draw_colored_polygon(points, fill)
	var outline := points.duplicate()
	outline.append(points[0])
	ci.draw_polyline(outline, fill, 1.5, true)


static func arrow_head(ci: CanvasItem, tip: Vector2, direction: Vector2, size: float, ink: Color) -> void:
	var side := direction.orthogonal() * size * 0.62
	var back := tip - direction * size
	shape(ci, PackedVector2Array([tip, back + side, back - side]), ink)


static func ball(ci: CanvasItem, center: Vector2, radius: float, ink: Color, patch: Color) -> void:
	disc(ci, center, radius, ink)
	var pentagon := PackedVector2Array()
	for i in range(5):
		var out := Vector2.UP.rotated(TAU * i / 5.0) * radius
		pentagon.append(center + out * 0.4)
		ci.draw_line(center + out * 0.4, center + out * 0.86, patch, maxf(1.5, radius * 0.13), true)
	ci.draw_colored_polygon(pentagon, patch)


## White or dark, whichever reads best on `fill`.
static func ink_on(fill: Color) -> Color:
	return UiTheme.color("hud_dark") if fill.get_luminance() > num("light_fill_luminance", 0.5) else UiTheme.color("hud_paper")
