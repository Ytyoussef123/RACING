class_name ActionButton
extends RefCounted
## A round on-screen action button (shoot, pass, sprint). TouchControls feeds it fingers and draws it.

var center: Vector2 = Vector2.ZERO
var radius: float = 80.0
var label_key: String = ""
## Pictogram (HudIcons).
var icon: String = ""
## Index of the finger holding the button, -1 when released.
var finger: int = -1

var _presses: int = 0
## Where the finger went down and where it is now; how far it had slid when it was lifted.
var _press_pos: Vector2 = Vector2.ZERO
var _finger_pos: Vector2 = Vector2.ZERO
var _last_slide: Vector2 = Vector2.ZERO


func contains(pos: Vector2, hit_scale: float) -> bool:
	return pos.distance_to(center) <= radius * hit_scale


## How near the finger is, in radiuses (0 = middle, 1 = edge): buttons are close to each other, so a
## finger between two of them goes to the nearest.
func distance(pos: Vector2) -> float:
	return pos.distance_to(center) / maxf(radius, 1.0)


func press(index: int, pos: Vector2 = Vector2.ZERO) -> void:
	finger = index
	_presses += 1
	_press_pos = pos
	_finger_pos = pos
	_last_slide = Vector2.ZERO


func drag(pos: Vector2) -> void:
	_finger_pos = pos


func release() -> void:
	if finger >= 0:
		_last_slide = _finger_pos - _press_pos
	finger = -1


## How far the finger slid since the press (screen pixels): while held, or at its release (until
## the next press).
func slide() -> Vector2:
	return _finger_pos - _press_pos if finger >= 0 else _last_slide


func is_held() -> bool:
	return finger >= 0


## True if the button was pressed since the last call, even for a tap shorter than a frame.
func consume_press() -> bool:
	var pressed := _presses > 0
	_presses = 0
	return pressed


## Glass disc with the action's icon and its name. The main action (shoot, tackle) is filled with
## the accent color; a held button lights up.
func render(canvas: CanvasItem, text: String, main: bool) -> void:
	var held := is_held()
	var ink := UiTheme.color("hud_paper")
	var fill := UiTheme.color("hud_glass_held") if held else UiTheme.color("hud_glass")
	var patch := UiTheme.color("hud_dark_2")
	if main:
		fill = UiTheme.color("hud_main_held") if held else UiTheme.color("hud_main")
		patch = UiTheme.color("accent")
	HudDraw.disc(canvas, center + Vector2(0.0, radius * 0.05), radius * 1.05, UiTheme.color("hud_soft_shadow"))
	HudDraw.disc(canvas, center, radius, fill)
	var line := ink if held else (UiTheme.color("hud_line_main") if main else UiTheme.color("hud_line_strong"))
	HudDraw.ring(canvas, center, radius - 2.0, line, 5.0 if held else 3.5)
	HudIcons.paint(canvas, icon, center - Vector2(0.0, radius * 0.17), radius * 0.5, ink, patch)
	HudDraw.text(canvas, HudDraw.SEMI_BOLD, text, center + Vector2(0.0, radius * 0.64), int(radius * 0.31), ink, radius * 1.4)
