class_name BoardTouch
extends RefCounted
## Reads one finger on the My Team court: a touch, a scroll of the panel, or a player picked up (the finger
## moved, or stayed a short time) and carried until it lets go.

signal tapped(on: String)
signal lifted(on: String)
signal carried(at: Vector2)
signal scrolled(pixels: float)
## The finger that carried somebody is gone. canceled: it was lost (a call, another app), not lifted.
signal let_go(canceled: bool)

const HOLD_SECONDS := 0.19
## A finger that moves less than this is still a touch.
const SLIP := 18.0

enum Finger { NONE, DOWN, CARRY, SCROLL, IDLE }

## What is under a point: a player's id, "shop", or "".
var find: Callable
## True if this one can be picked up; true if a finger starting there scrolls the panel up and down.
var can_carry: Callable
var can_scroll: Callable

var point := Vector2.ZERO
var _finger := Finger.NONE
var _on := ""
var _start := Vector2.ZERO
var _seconds := 0.0
var _slipped := false


## True when the event was for the court.
func read(event: InputEvent) -> bool:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var button := event as InputEventMouseButton
		if button.pressed:
			_press(button.position)
		else:
			_release(button.canceled)
		return true
	if event is InputEventMouseMotion and _finger != Finger.NONE:
		_move((event as InputEventMouseMotion).position)
		return true
	return false


func is_carrying() -> bool:
	return _finger == Finger.CARRY


## A finger that stays picks the player up. True while there is something to wait for.
func wait(delta: float) -> bool:
	if _finger != Finger.DOWN or not can_carry.call(_on):
		return false
	_seconds += delta
	if _seconds >= HOLD_SECONDS:
		_lift()
	return true


## The finger is lost.
func stop() -> void:
	var was := _finger
	_finger = Finger.NONE
	if was == Finger.CARRY:
		let_go.emit(true)


func _press(at: Vector2) -> void:
	stop()
	_finger = Finger.DOWN
	_start = at
	point = at
	_seconds = 0.0
	_slipped = false
	_on = find.call(at)


func _move(at: Vector2) -> void:
	var step := at.y - point.y
	point = at
	if not _slipped and at.distance_to(_start) > SLIP:
		_slipped = true
		var way := at - _start
		if _finger == Finger.DOWN and absf(way.y) > absf(way.x) and can_scroll.call(_start):
			_finger = Finger.SCROLL
			step = way.y
		elif _finger == Finger.DOWN and can_carry.call(_on):
			_lift()
		elif _finger == Finger.DOWN:
			_finger = Finger.IDLE
	if _finger == Finger.SCROLL:
		scrolled.emit(-step)
	elif _finger == Finger.CARRY:
		carried.emit(at)


func _lift() -> void:
	_finger = Finger.CARRY
	lifted.emit(_on)


func _release(canceled: bool) -> void:
	var was := _finger
	_finger = Finger.NONE
	if was == Finger.CARRY:
		# Picked up by a slow touch and never moved: it was a touch.
		let_go.emit(canceled or not _slipped)
	if not canceled and not _slipped and (was == Finger.DOWN or was == Finger.CARRY):
		tapped.emit(_on)
