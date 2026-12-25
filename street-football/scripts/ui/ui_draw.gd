class_name UiDraw
extends RefCounted
## Drawing helpers of the menu tiles: rounded corners on pictures and on color fades, without
## clipping (cheap on phones).

const CORNER_STEPS := 8


static func rounded(rect: Rect2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var centers: Array[Vector2] = [rect.position + Vector2(r, r), Vector2(rect.end.x - r, rect.position.y + r),
		rect.end - Vector2(r, r), Vector2(rect.position.x + r, rect.end.y - r)]
	for corner in range(4):
		for i in range(CORNER_STEPS + 1):
			points.append(centers[corner] + Vector2.LEFT.rotated((corner + float(i) / CORNER_STEPS) * PI * 0.5) * r)
	return points


## Color fade from top to bottom inside a rounded box. stops: [[part of the height, color], ...],
## the first at 0 and the last at 1.
static func fade(ci: CanvasItem, rect: Rect2, radius: float, stops: Array) -> void:
	var shape := rounded(rect, radius)
	for i in range(stops.size() - 1):
		var top := rect.position.y + rect.size.y * float(stops[i][0])
		var bottom := rect.position.y + rect.size.y * float(stops[i + 1][0])
		var from: Color = stops[i][1]
		var to: Color = stops[i + 1][1]
		if bottom - top < 0.5 or (from.a <= 0.0 and to.a <= 0.0):
			continue
		for part in _cut(shape, Rect2(rect.position.x - 1.0, top, rect.size.x + 2.0, bottom - top)):
			var colors := PackedColorArray()
			for p in part:
				colors.append(from.lerp(to, clampf((p.y - top) / (bottom - top), 0.0, 1.0)))
			ci.draw_polygon(part, colors)


## `texture` drawn over `place`, seen only inside the rounded box.
static func picture(ci: CanvasItem, texture: Texture2D, place: Rect2, box: Rect2, radius: float, tint: Color = Color.WHITE) -> void:
	if texture == null:
		return
	for part in _cut(rounded(box, radius), place):
		var uvs := PackedVector2Array()
		for p in part:
			uvs.append((p - place.position) / place.size)
		ci.draw_polygon(part, PackedColorArray([tint]), uvs, texture)


## Where a picture goes to fill `box` without being stretched (focus: 0..1, the part kept in view).
static func cover(texture: Texture2D, box: Rect2, focus: Vector2 = Vector2(0.5, 0.5)) -> Rect2:
	var size := texture.get_size()
	size *= maxf(box.size.x / size.x, box.size.y / size.y)
	return Rect2(box.position + (box.size - size) * focus, size)


static func outline(ci: CanvasItem, rect: Rect2, radius: float, color: Color, width: float) -> void:
	HudDraw.box(ci, rect, Color.TRANSPARENT, radius, color, int(width))


## Text from its left edge, `middle` = the middle of its capitals; smaller if wider than max_width.
static func text_left(ci: CanvasItem, font: Font, value: String, at: Vector2, size: int, ink: Color, max_width: float = 0.0) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if max_width > 0.0 and width > max_width:
		size = maxi(1, floori(size * max_width / width))
	ci.draw_string(font, at + Vector2(0.0, size * HudDraw.CAP_HEIGHT * 0.5), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)


static func _cut(shape: PackedVector2Array, rect: Rect2) -> Array[PackedVector2Array]:
	var area := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	return Geometry2D.intersect_polygons(shape, area)
