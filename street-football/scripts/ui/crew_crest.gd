class_name CrewCrest
extends RefCounted
## Invented badge of a crew: a shield in its shirt color with its own mark, drawn as shapes.
## The mark is the crew's "crest" (data/teams/*.json; progression.json for My Crew):
## crown, tower, bolt, star, paw, skull or sun.


static func paint(ci: CanvasItem, mark: String, c: Vector2, r: float, color: Color) -> void:
	_shield(ci, c, r * 1.16, UiTheme.color("hud_paper"))
	_shield(ci, c, r * 1.02, UiTheme.color("hud_dark"))
	_shield(ci, c, r * 0.90, color)
	var ink := HudDraw.ink_on(color)
	match mark:
		"crown": _crown(ci, c, r, ink)
		"tower": _tower(ci, c, r, ink, color)
		"bolt": _polygon(ci, c, r, ink, [Vector2(0.18, -0.66), Vector2(-0.44, 0.10), Vector2(-0.06, 0.10),
			Vector2(-0.20, 0.72), Vector2(0.44, -0.12), Vector2(0.06, -0.12)])
		"paw": _paw(ci, c, r, ink)
		"skull": _skull(ci, c, r, ink, color)
		"sun": _sun(ci, c, r, ink)
		_: _star(ci, c, r, ink)


static func _shield(ci: CanvasItem, c: Vector2, r: float, fill: Color) -> void:
	var points := PackedVector2Array([c + Vector2(-0.82, -0.86) * r, c + Vector2(0.0, -1.0) * r, c + Vector2(0.82, -0.86) * r])
	for i in range(17):
		var angle := PI * i / 16.0
		points.append(c + Vector2(0.82 * cos(angle), 0.12 + 0.94 * sin(angle)) * r)
	HudDraw.shape(ci, points, fill)


static func _polygon(ci: CanvasItem, c: Vector2, r: float, ink: Color, corners: Array) -> void:
	var points := PackedVector2Array()
	for corner: Vector2 in corners:
		points.append(c + corner * r)
	HudDraw.shape(ci, points, ink)


static func _crown(ci: CanvasItem, c: Vector2, r: float, ink: Color) -> void:
	for x: float in [-0.52, 0.0, 0.52]:
		var tip := Vector2(x, -0.52 if x == 0.0 else -0.36)
		_polygon(ci, c, r, ink, [tip, Vector2(x * 0.62 + 0.24, 0.12), Vector2(x * 0.62 - 0.24, 0.12)])
		HudDraw.disc(ci, c + tip * r, r * 0.09, ink)
	ci.draw_rect(Rect2(c + Vector2(-0.52, 0.16) * r, Vector2(1.04, 0.20) * r), ink)


static func _tower(ci: CanvasItem, c: Vector2, r: float, ink: Color, color: Color) -> void:
	for x: float in [-0.48, -0.14, 0.20]:
		ci.draw_rect(Rect2(c + Vector2(x, -0.58) * r, Vector2(0.28, 0.26) * r), ink)
	ci.draw_rect(Rect2(c + Vector2(-0.48, -0.36) * r, Vector2(0.96, 0.20) * r), ink)
	_polygon(ci, c, r, ink, [Vector2(-0.34, -0.18), Vector2(0.34, -0.18), Vector2(0.42, 0.52), Vector2(-0.42, 0.52)])
	ci.draw_rect(Rect2(c + Vector2(-0.13, 0.14) * r, Vector2(0.26, 0.38) * r), color)


static func _star(ci: CanvasItem, c: Vector2, r: float, ink: Color) -> void:
	var points: Array = []
	for i in range(10):
		points.append(Vector2.UP.rotated(PI * i / 5.0) * (0.64 if i % 2 == 0 else 0.27))
	_polygon(ci, c, r, ink, points)


static func _paw(ci: CanvasItem, c: Vector2, r: float, ink: Color) -> void:
	var pad: Array = []
	for i in range(16):
		var out := Vector2.RIGHT.rotated(TAU * i / 16.0)
		pad.append(Vector2(out.x * 0.36, 0.28 + out.y * 0.28))
	_polygon(ci, c, r, ink, pad)
	for toe: Vector2 in [Vector2(-0.46, -0.08), Vector2(-0.17, -0.36), Vector2(0.17, -0.36), Vector2(0.46, -0.08)]:
		HudDraw.disc(ci, c + toe * r, r * 0.15, ink)


static func _skull(ci: CanvasItem, c: Vector2, r: float, ink: Color, color: Color) -> void:
	HudDraw.disc(ci, c + Vector2(0.0, -0.14) * r, r * 0.48, ink)
	HudDraw.box(ci, Rect2(c + Vector2(-0.27, 0.12) * r, Vector2(0.54, 0.42) * r), ink, r * 0.1)
	for x: float in [-0.20, 0.20]:
		HudDraw.disc(ci, c + Vector2(x, -0.10) * r, r * 0.14, color)
	for x: float in [-0.10, 0.10]:
		ci.draw_line(c + Vector2(x, 0.34) * r, c + Vector2(x, 0.54) * r, color, maxf(1.0, r * 0.07), true)


static func _sun(ci: CanvasItem, c: Vector2, r: float, ink: Color) -> void:
	HudDraw.disc(ci, c, r * 0.28, ink)
	for i in range(8):
		var out := Vector2.UP.rotated(TAU * i / 8.0)
		var side := out.orthogonal() * 0.11
		_polygon(ci, c, r, ink, [out * 0.66, out * 0.38 + side, out * 0.38 - side])
