class_name CrewMen
extends Control
## Draws the five on the My Team court: shadows and rings on the ground, the standing men (the far ones
## first) and their name plates. When the five are cards only the shadows stay, and CrewBoard shows the cards.

const RING := Vector2(0.23, 0.105)
const SHADOW := Vector2(0.17, 0.0765)
const DASHES := 22

## From the farthest to the nearest.
var men: Array[CrewMan] = []
## The men stand (true) or are cards; `wide` = how open the turn from one to the other is (0..1).
var standing := true
var wide := 1.0
var chosen := ""
var held := ""
var target := ""


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


static func paint_shadow(ci: CanvasItem, at: Vector2, tall: float, alpha: float = 0.45) -> void:
	_ellipse(ci, at, SHADOW * tall, Color(0.0, 0.0, 0.05, alpha))


static func paint_man(ci: CanvasItem, figure: Texture2D, at: Vector2, tall: float, soles: float, open: float = 1.0, alpha: float = 1.0) -> void:
	if figure == null:
		return
	var drawn := Vector2(tall * figure.get_width() / figure.get_height() * open, tall)
	ci.draw_texture_rect(figure, Rect2(at - Vector2(drawn.x * 0.5, tall * soles), drawn), false, Color(1.0, 1.0, 1.0, alpha))


func _draw() -> void:
	for man in men:
		_paint_ground(man)
	if not standing:
		return
	var order := men.duplicate()
	order.sort_custom(func(a: CrewMan, b: CrewMan) -> bool: return a.now_feet.y < b.now_feet.y)
	for man: CrewMan in order:
		if man.id != held:
			# The one under the finger makes room for the one above him.
			paint_man(self, man.figure, man.now_feet + Vector2(man.middle.x - man.feet.x, 0.0), man.now_tall, man.now_soles, wide, 0.4 if man.id == target else 1.0)
	for man in men:
		if man.id != held and man.way >= 1.0:
			_paint_plate(man, wide)


func _paint_ground(man: CrewMan) -> void:
	if man.id == held:
		if standing:
			_ellipse(self, man.feet, RING * man.tall, Color(UiTheme.color("tile_shade"), 0.35))
			_paint_ring(man.feet, man.tall, UiTheme.color("accent_3"), 4.0, true)
			HudDraw.text(self, UiTheme.font_strong, UiBuild.position_name(man.role), man.feet, roundi(man.tall * 0.15), UiTheme.color("accent_3"))
		else:
			BenchPanel.paint_hole(self, man.card_box(), UiBuild.position_name(man.role))
		return
	paint_shadow(self, man.now_feet, man.now_tall)
	if not standing:
		return
	if man.id == target:
		_ellipse(self, man.now_feet, RING * man.now_tall, Color(1.0, 1.0, 1.0, 0.28))
		_paint_ring(man.now_feet, man.now_tall, UiTheme.color("selected"), 9.0)
	elif man.id == chosen:
		_paint_ring(man.now_feet, man.now_tall, UiTheme.color("selected"), 8.0)
	elif not chosen.is_empty() or not held.is_empty():
		_paint_ring(man.now_feet, man.now_tall, UiTheme.color("accent_3"), 4.0)


func _paint_ring(at: Vector2, tall: float, ink: Color, width: float, dashed: bool = false) -> void:
	var points := PackedVector2Array()
	var count := DASHES * 4
	for i in range(count + 1):
		points.append(at + Vector2.from_angle(TAU * i / count) * RING * tall)
	if not dashed:
		draw_polyline(points, ink, width, true)
		return
	for i in range(DASHES):
		draw_polyline(points.slice(i * 4, i * 4 + 3), ink, width, true)


func _paint_plate(man: CrewMan, alpha: float) -> void:
	var box := man.plate
	var middle := box.get_center().y
	var lit := man.id == chosen or man.id == target
	var ink := Color(UiTheme.color("text"), alpha)
	var red := Color(UiTheme.color("bad"), alpha)
	var border := Color(UiTheme.color("selected"), alpha) if lit else (Color.TRANSPARENT if man.natural else red)
	HudDraw.box(self, box, Color(UiTheme.color("tile_shade"), 0.93 * alpha), box.size.y * 0.5, border, 6 if lit else 3)
	HudDraw.disc(self, Vector2(box.position.x + 28.0, middle), 21.0, Color(UiTheme.color("accent"), alpha))
	HudDraw.text(self, UiTheme.font_strong, str(man.number), Vector2(box.position.x + 28.0, middle), 31, ink, 34.0)
	UiDraw.text_left(self, UiTheme.font, man.name, Vector2(box.position.x + 58.0, middle), PlatePlaces.LETTERS, ink)
	UiDraw.text_left(self, UiTheme.font_strong, str(man.best), Vector2(box.position.x + 69.0 + man.plate_name, middle), PlatePlaces.LETTERS, Color(UiTheme.color("accent_3"), alpha))
	if not man.natural:
		# What he is worth at this place.
		var spot := Rect2(box.position.x + 118.0 + man.plate_name, box.position.y + 7.0, 58.0, box.size.y - 14.0)
		HudDraw.box(self, spot, red, 20.0)
		HudDraw.text(self, UiTheme.font_strong, str(man.here), spot.get_center(), PlatePlaces.LETTERS, Color(UiTheme.color("go_ink"), alpha))


static func _ellipse(ci: CanvasItem, at: Vector2, radius: Vector2, ink: Color) -> void:
	ci.draw_set_transform(at, 0.0, Vector2(1.0, radius.y / radius.x))
	ci.draw_circle(Vector2.ZERO, radius.x, ink, true, -1.0, true)
	ci.draw_set_transform(Vector2.ZERO)
