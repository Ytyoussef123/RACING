class_name HudIcons
extends RefCounted
## Pictograms of the touch buttons, drawn as shapes (no image files). `c` is the middle of the icon,
## `s` half its size, `ink` its color and `patch` the color of the ball's patches.


static func paint(ci: CanvasItem, id: String, c: Vector2, s: float, ink: Color, patch: Color) -> void:
	var w := s * 0.17
	match id:
		"shoot": _shoot(ci, c, s, w, ink, patch)
		"clear", "long_kick": _clear(ci, c, s, w, ink, patch)
		"pass": _pass(ci, c, s, w, ink, patch)
		"throw": _throw(ci, c, s, w, ink, patch)
		"through": _through(ci, c, s, w, ink, patch)
		"sprint": _sprint(ci, c, s, w, ink)
		"press": _press(ci, c, s, w, ink, patch)
		"switch": _switch(ci, c, s, w, ink)
		"tackle": _tackle(ci, c, s, w, ink, patch)
		"match_up": _match_up(ci, c, s, w, ink)


static func _line(ci: CanvasItem, c: Vector2, s: float, from: Vector2, to: Vector2, ink: Color, w: float) -> void:
	HudDraw.path(ci, PackedVector2Array([c + from * s, c + to * s]), ink, w)


## Ball flying up to the right with speed lines.
static func _shoot(ci: CanvasItem, c: Vector2, s: float, w: float, ink: Color, patch: Color) -> void:
	HudDraw.ball(ci, c + Vector2(0.34, -0.26) * s, s * 0.52, ink, patch)
	_line(ci, c, s, Vector2(-0.98, 0.16), Vector2(-0.36, -0.10), ink, w)
	_line(ci, c, s, Vector2(-0.80, 0.62), Vector2(-0.10, 0.26), ink, w)
	_line(ci, c, s, Vector2(-0.24, 0.92), Vector2(0.16, 0.52), ink, w)


## Ball with a long high arc.
static func _clear(ci: CanvasItem, c: Vector2, s: float, w: float, ink: Color, patch: Color) -> void:
	HudDraw.ball(ci, c + Vector2(-0.62, 0.50) * s, s * 0.38, ink, patch)
	var arc := PackedVector2Array()
	for i in range(17):
		var t := i / 16.0
		arc.append(c + Vector2(lerpf(-0.50, 0.70, t), -0.06 - sin(t * PI * 0.8) * 0.72) * s)
	HudDraw.path(ci, arc, ink, w)
	HudDraw.arrow_head(ci, c + Vector2(0.96, 0.02) * s, Vector2(0.62, 1.0).normalized(), s * 0.46, ink)


static func _pass(ci: CanvasItem, c: Vector2, s: float, w: float, ink: Color, patch: Color) -> void:
	HudDraw.ball(ci, c + Vector2(-0.55, 0.0) * s, s * 0.42, ink, patch)
	_line(ci, c, s, Vector2(0.10, 0.0), Vector2(0.62, 0.0), ink, w)
	HudDraw.arrow_head(ci, c + Vector2(1.0, 0.0) * s, Vector2.RIGHT, s * 0.46, ink)


## Keeper: ball above an open glove, and an arrow.
static func _throw(ci: CanvasItem, c: Vector2, s: float, w: float, ink: Color, patch: Color) -> void:
	HudDraw.ball(ci, c + Vector2(-0.48, -0.24) * s, s * 0.40, ink, patch)
	var palm := PackedVector2Array()
	for i in range(13):
		palm.append(c + (Vector2(-0.48, -0.10) + Vector2.RIGHT.rotated(PI * i / 12.0) * 0.62) * s)
	HudDraw.path(ci, palm, ink, w)
	_line(ci, c, s, Vector2(-0.48, 0.56), Vector2(-0.48, 0.90), ink, w * 1.6)
	_line(ci, c, s, Vector2(0.38, -0.24), Vector2(0.66, -0.24), ink, w)
	HudDraw.arrow_head(ci, c + Vector2(1.04, -0.24) * s, Vector2.RIGHT, s * 0.46, ink)


## Tactics board: the ball goes between two opponents (crosses).
static func _through(ci: CanvasItem, c: Vector2, s: float, w: float, ink: Color, patch: Color) -> void:
	HudDraw.ball(ci, c + Vector2(-0.70, 0.56) * s, s * 0.36, ink, patch)
	for cross: Vector2 in [Vector2(-0.42, -0.50), Vector2(0.52, 0.52)]:
		_line(ci, c, s, cross + Vector2(-0.22, -0.22), cross + Vector2(0.22, 0.22), ink, w * 0.9)
		_line(ci, c, s, cross + Vector2(-0.22, 0.22), cross + Vector2(0.22, -0.22), ink, w * 0.9)
	_line(ci, c, s, Vector2(-0.24, 0.20), Vector2(0.62, -0.50), ink, w)
	HudDraw.arrow_head(ci, c + Vector2(0.98, -0.80) * s, Vector2(0.86, -0.70).normalized(), s * 0.48, ink)


## Three chevrons, brighter toward the front.
static func _sprint(ci: CanvasItem, c: Vector2, s: float, w: float, ink: Color) -> void:
	for i in range(3):
		var x := -0.72 + i * 0.60
		HudDraw.path(ci, PackedVector2Array([c + Vector2(x, -0.62) * s, c + Vector2(x + 0.46, 0.0) * s,
			c + Vector2(x, 0.62) * s]), Color(ink, ink.a * (0.45 + i * 0.275)), w * 1.25, false)


## Three arrows closing in on the ball.
static func _press(ci: CanvasItem, c: Vector2, s: float, w: float, ink: Color, patch: Color) -> void:
	HudDraw.ball(ci, c, s * 0.36, ink, patch)
	for i in range(3):
		var out := Vector2.UP.rotated(TAU * i / 3.0)
		_line(ci, c, s, out * 1.08, out * 0.84, ink, w)
		HudDraw.arrow_head(ci, c + out * s * 0.50, -out, s * 0.38, ink)


static func _switch(ci: CanvasItem, c: Vector2, s: float, w: float, ink: Color) -> void:
	for way: float in [-1.0, 1.0]:
		var y := 0.36 * way
		_line(ci, c, s, Vector2(-0.80 * way, y), Vector2(0.50 * way, y), ink, w)
		HudDraw.arrow_head(ci, c + Vector2(0.95 * way, y) * s, Vector2(way, 0.0), s * 0.48, ink)


## A boot with studs reaching the ball.
static func _tackle(ci: CanvasItem, c: Vector2, s: float, w: float, ink: Color, patch: Color) -> void:
	var boot := PackedVector2Array()
	for p: Vector2 in [Vector2(-1.0, -0.62), Vector2(-0.42, -0.72), Vector2(-0.28, -0.20), Vector2(0.10, 0.06),
			Vector2(0.34, 0.18), Vector2(0.38, 0.46), Vector2(-0.82, 0.46)]:
		boot.append(c + p * s)
	HudDraw.shape(ci, boot, ink)
	for x: float in [-0.66, -0.26, 0.14]:
		_line(ci, c, s, Vector2(x, 0.56), Vector2(x, 0.68), ink, w * 0.8)
	HudDraw.ball(ci, c + Vector2(0.74, 0.34) * s, s * 0.32, ink, patch)


## An opponent inside a target frame.
static func _match_up(ci: CanvasItem, c: Vector2, s: float, w: float, ink: Color) -> void:
	HudDraw.disc(ci, c + Vector2(0.0, -0.28) * s, s * 0.25, ink)
	var shoulders := PackedVector2Array()
	for i in range(17):
		shoulders.append(c + Vector2(0.0, 0.58) * s + Vector2.LEFT.rotated(PI * i / 16.0) * s * 0.48)
	HudDraw.shape(ci, shoulders, ink)
	for q: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
		var corner := q * 0.88
		HudDraw.path(ci, PackedVector2Array([c + (corner - Vector2(q.x * 0.36, 0.0)) * s, c + corner * s,
			c + (corner - Vector2(0.0, q.y * 0.36)) * s]), ink, w * 0.8, false)
