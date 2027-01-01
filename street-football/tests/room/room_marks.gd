class_name RoomMarks
extends Node3D
## The marks over the picture of the test room, each on or off:
##   bones  his joints and the bones between them
##   feet   a plate under each sole on the ground: green it stands, red it slides, white it lands or leaves
##   pace   on the ground: his speed (blue) and what was asked (yellow); his weight (a dot, and its point on the ground), and on the move the point
##          it presses on with what pulls it: green over his feet, red beside them, where a real man would fall
##   ball   where the ball went (white), where it goes if nobody touches it (light blue), where it hits something, how it turns
##   why    what he is doing, what he did before, and why it changed

const ALL: Array[String] = ["bones", "feet", "pace", "ball", "why"]
const BONES := [["Hips", "Spine"], ["Spine", "Spine1"], ["Spine1", "Spine2"], ["Spine2", "Neck"], ["Neck", "Head"],
	["Spine2", "LeftArm"], ["LeftArm", "LeftForeArm"], ["LeftForeArm", "LeftHand"], ["Spine2", "RightArm"], ["RightArm", "RightForeArm"], ["RightForeArm", "RightHand"],
	["Hips", "LeftUpLeg"], ["LeftUpLeg", "LeftLeg"], ["LeftLeg", "LeftFoot"], ["LeftFoot", "LeftToeBase"],
	["Hips", "RightUpLeg"], ["RightUpLeg", "RightLeg"], ["RightLeg", "RightFoot"], ["RightFoot", "RightToeBase"]]
const LEFT := Color(0.35, 0.85, 1.0)
const RIGHT := Color(1.0, 0.55, 0.8)
const MIDDLE := Color(1.0, 1.0, 1.0)
const STANDS := Color(0.15, 0.95, 0.3, 0.85)
const SLIDES := Color(1.0, 0.1, 0.1, 0.9)
const LANDS := Color(1.0, 1.0, 1.0, 0.45)
const SPEED := Color(0.2, 0.55, 1.0, 0.95)
const ASKED := Color(1.0, 0.9, 0.2, 0.95)
const WEIGHT := Color(1.0, 1.0, 1.0, 0.95)
const FALLS := Color(1.0, 0.45, 0.45, 0.95)
const WENT := Color(1.0, 1.0, 1.0, 0.7)
const GOES := Color(0.4, 0.85, 1.0, 0.9)
## Lifted off the ground so that it is seen on it (m), an arrow's length for 1 m/s.
const LIFT := 0.02
const PER_SPEED := 0.22
## His balance point this far outside his soles is still that of a man who stands (m).
const BALANCED := 0.12

var on: Dictionary = {}
var _ink: RoomInk = RoomInk.new()
var _words: Label = Label.new()


func _ready() -> void:
	add_child(_ink)
	var over := CanvasLayer.new()
	add_child(over)
	over.add_child(_words)
	_words.position = Vector2(14, 10)
	_words.add_theme_font_size_override("font_size", 30)
	_words.add_theme_color_override("font_outline_color", Color.BLACK)
	_words.add_theme_constant_override("outline_size", 9)


func choose(names: PackedStringArray) -> void:
	for name in ALL:
		on[name] = names.has(name) or names.has("all")


## Picture `i` of the tape, seen from `eye`; the bodies are already shown there.
func draw(tape: RoomTape, i: int, eye: Vector3) -> void:
	_words.text = tape.facts[i]["words"] if on.get("why", false) else ""
	_ink.begin(eye)
	if on.get("feet", false):
		_draw_feet(tape, i)
	if on.get("pace", false):
		_draw_pace(tape, i)
	if on.get("ball", false):
		_draw_ball(tape, i)
	if on.get("bones", false):
		_draw_bones(tape.man)
	_ink.finish()


func _draw_bones(man: Player) -> void:
	var model := man.body_shown()
	for pair: Array in BONES:
		if not (model._bones.has(pair[0]) and model._bones.has(pair[1])):
			continue
		var from := model._skeleton.global_transform * model._skeleton.get_bone_global_pose(model._bones[pair[0]]).origin
		var to := model._skeleton.global_transform * model._skeleton.get_bone_global_pose(model._bones[pair[1]]).origin
		var color := LEFT if str(pair[1]).begins_with("Left") else RIGHT if str(pair[1]).begins_with("Right") else MIDDLE
		_ink.line(from, to, color, 0.014)
		_ink.dot(to, 0.02, color)


func _draw_feet(tape: RoomTape, i: int) -> void:
	for foot: Dictionary in tape.feet[i]:
		if foot["state"] == SoleMarks.AIR:
			continue
		var at: Vector3 = foot["at"]
		at.y = tape.floor_at + LIFT
		_ink.plate(at, 0.09, {SoleMarks.STANDS: STANDS, SoleMarks.SLIDES_NOW: SLIDES, SoleMarks.LANDS: LANDS}[foot["state"]])


func _draw_pace(tape: RoomTape, i: int) -> void:
	var f := tape.facts[i]
	var place: Vector3 = f["place"] + Vector3.UP * LIFT
	_ink.arrow(place, (f["asked"] as Vector3) * PER_SPEED, ASKED, 0.05)
	_ink.arrow(place + Vector3.UP * 0.005, (f["speed"] as Vector3) * PER_SPEED, SPEED, 0.03)
	var weight: Vector3 = f["weight"]
	var under := Vector3(weight.x, tape.floor_at + LIFT * 1.5, weight.z)
	# In the air he stands on nothing: no word about it then.
	var out := tape.outside(i)
	var color := WEIGHT if out < BALANCED or out == INF else FALLS
	_ink.line(weight, under, Color(color, 0.5), 0.006)
	_ink.dot(weight, 0.03, color)
	_ink.plate(under, 0.035, color)
	# On the move: where his weight presses with what pulls it (a start, a turn, a stop). Over his feet (green) he keeps his balance.
	var tips := tape.tips(i)
	if tips != INF and (f["pull"] as Vector3).length() > 1.0:
		var at: Vector3 = f["balance"]
		at.y = under.y
		var holds := STANDS if tips < float(PoseFaults.LIMITS["tips"]) else SLIDES
		_ink.line(under, at, holds, 0.01)
		_ink.plate(at, 0.06, holds)


func _draw_ball(tape: RoomTape, i: int) -> void:
	for k in range(maxi(1, i - RoomTape.AHEAD), i + 1):
		_ink.line(tape.facts[k - 1]["ball"], tape.facts[k]["ball"], WENT, 0.012)
		if not str(tape.facts[k]["hit"]).is_empty():
			_ink.dot(tape.facts[k]["ball"], 0.035, WENT)
	if tape.facts[i]["held"]:
		return
	var way := tape.ball_way(i)
	var places: Array[Vector3] = way[0]
	for k in range(1, places.size()):
		_ink.line(places[k - 1], places[k], GOES, 0.012)
	for hit: int in way[1]:
		_ink.dot(places[hit], 0.04, GOES)
	# Its turn round itself: an arrow to the side it bends to.
	var goes: Vector3 = tape.facts[i]["ball_goes"]
	if goes.length() > 0.5:
		_ink.arrow(tape.facts[i]["ball"], Vector3(goes.z, 0.0, -goes.x).normalized() * float(tape.facts[i]["spin"]) * 0.8, ASKED, 0.025)
