class_name HandEdits
extends RefCounted
## The last word on a pose (look only): what the user corrected by hand on the page of the movement editor
## (tools/movement_editor). A correction belongs to a movement and to a moment of it; it comes in and goes out softly around
## that moment, every time the movement plays, on every body and for either foot. Nothing else reads the corrected pose:
## ModelBody gives the pose back (`restore`) before it works out the next picture.
##
## data/config/hand_edits.json, "edits", in the order they are put on. One edit:
##   movements: keys of body.json model_clips (["roulette"], ["jog", "run"]...); at: the moment in that movement's own clock
##     (seconds of the recording; 0..1 for a stride, CYCLES); before, after: how long it comes in and goes out;
##     hold_before, hold_after: how long it stays full around `at`; full: how much of the pose that movement was when he
##     corrected it (0..1): it shows whole from there on;
##   both: (strides) the same for the other side half a stride later;
##   hips: {move, turn}; turns: {bone: turn}; feet: {Left / Right: {move, turn, swivel}}.
## Moves are in meters, turns are vectors (axis x radians), in the axes of the body standing up: X his left, Y up, Z ahead;
## a turn is the one of the bone seen from its parent. They are written for the right foot; mirrored when the left one plays.
## The feet stay where the movement puts them when the hips change; `swivel` turns the knee around the leg.
## tools/movement_editor/page/pose.js does the same sums for the page: change both, then run tools/movement_editor/check.mjs.

const SIDES: Array[String] = ["Left", "Right"]
## The movements that go round and round: their clock is a share of the cycle.
const CYCLES: Array[String] = ["walk", "walk_fast", "jog", "run", "sprint", "jog_backward", "side_step", "idle", "idle_b", "guard"]
## A share changes no faster than this (per second), and goes away so when the movement has been cut short.
const FASTEST := 20.0
const LEAVES := 8.0

## What plays in this picture: [movement, moment, share 0..1, side +1 / -1 (mirrored), 1 for a cycle].
var playing: Array = []

var _s: Skeleton3D
var _clips: ClipBlender
var _limbs: LimbPlacer
## The share of each edit shown now: [normal, mirrored] for each.
var _shown: Array = []
## Bone -> its turn before the edits, and the place of the hips.
var _kept: Dictionary = {}
var _hips: int = -1
var _hips_at: Vector3 = Vector3.INF

## Movement -> the numbers of its edits in `_all`.
static var _of: Dictionary = {}
## Every edit ready to use: {"edit", "ways": [as written, mirrored]}.
static var _all: Array = []
static var _read: bool = false
## Keeps `playing` although there is no edit: tests/dump_bones.gd records it for the page.
static var recording: bool = false


func setup(clips: ClipBlender, limbs: LimbPlacer) -> void:
	_clips = clips
	_s = clips.skeleton
	_limbs = limbs
	_hips = clips.bones["Hips"]
	if not _read:
		read(Config.get_section("hand_edits"))
	reset()


func reset() -> void:
	_kept.clear()
	_hips_at = Vector3.INF
	playing.clear()
	_shown.clear()
	for i in range(_all.size()):
		_shown.append([0.0, 0.0])


## Reads the edits (tests may give their own). "on": 0 plays none of them.
static func read(section: Dictionary) -> void:
	_read = true
	_of.clear()
	_all.clear()
	if float(section.get("on", 1.0)) <= 0.0:
		return
	for edit: Dictionary in section.get("edits", []):
		for movement: String in edit.get("movements", []):
			if not _of.has(movement):
				_of[movement] = []
			_of[movement].append(_all.size())
		_all.append({"edit": edit, "ways": [_way(edit, false), _way(edit, true)]})


## A new picture begins: nothing plays yet.
func begin() -> void:
	playing.clear()


## This movement is mixed into the pose with that weight, over what was there (ModelBody._mix). `at`: seconds in it.
func play(movement: String, at: float, length: float, weight: float, mirrored: bool) -> void:
	if _all.is_empty() and not recording:
		return
	var cycle := movement in CYCLES
	fade(playing.size(), weight)
	if weight > 0.001:
		playing.append([movement, at / maxf(0.001, length) if cycle else at, weight, -1.0 if mirrored else 1.0, 1.0 if cycle else 0.0])


## What played before the entry `count` shows less: something covers it by `weight`.
func fade(count: int, weight: float) -> void:
	for i in range(count):
		playing[i][2] = float(playing[i][2]) * (1.0 - clampf(weight, 0.0, 1.0))


## Only a part of what has just been mixed is shown over what played `before` it.
func half_way(before: Array, share: float) -> void:
	for now: Array in playing:
		now[2] = float(now[2]) * share
	for was: Array in before:
		was[2] = float(was[2]) * (1.0 - share)
		playing.append(was)


## The pose as the game made it, before the next one is worked out.
func restore() -> void:
	for bone: int in _kept:
		_s.set_bone_pose_rotation(bone, _kept[bone])
	_kept.clear()
	if _hips_at != Vector3.INF:
		_s.set_bone_pose_position(_hips, _hips_at)
		_hips_at = Vector3.INF


## Puts the edits on the finished pose, before the helper bones of the joints.
func finish(delta: float) -> void:
	if _all.is_empty():
		return
	if _shown.size() != _all.size():
		reset()
	var wanted := {}
	for now: Array in playing:
		for number: int in _of.get(now[0], []):
			var edit: Dictionary = _all[number]["edit"]
			var way := 1 if float(now[3]) < 0.0 else 0
			_add(wanted, number * 2 + way, float(now[2]) * share_at(edit, float(now[1]), float(now[4])))
			if bool(edit.get("both", false)) and float(now[4]) > 0.0:
				_add(wanted, number * 2 + 1 - way, float(now[2]) * share_at(edit, float(now[1]) - float(now[4]) * 0.5, float(now[4])))
	for number in range(_all.size()):
		for way in range(2):
			var key := number * 2 + way
			var before: float = _shown[number][way]
			if before == 0.0 and not wanted.has(key):
				continue
			var rate := FASTEST if wanted.has(key) else LEAVES
			var full := maxf(0.05, float((_all[number]["edit"] as Dictionary).get("full", 1.0)))
			var share := move_toward(before, minf(1.0, float(wanted.get(key, 0.0)) / full), rate * delta)
			_shown[number][way] = share
			if share > 0.0005:
				_put(_all[number]["ways"][way], share)


static func _add(shares: Dictionary, key: int, share: float) -> void:
	shares[key] = float(shares.get(key, 0.0)) + share


## How much of an edit shows at this moment of its movement.
static func share_at(edit: Dictionary, at: float, cycle: float) -> float:
	var away := at - float(edit.get("at", 0.0))
	if cycle > 0.0:
		away = wrapf(away, -cycle * 0.5, cycle * 0.5)
	var side := "after" if away >= 0.0 else "before"
	var stays := float(edit.get("hold_" + side, 0.0))
	return 1.0 - smoothstep(stays, stays + maxf(0.001, float(edit.get(side, 0.15))), absf(away))


func _put(way: Dictionary, share: float) -> void:
	var to_world := _s.global_transform
	var unit := maxf(0.0001, to_world.basis.get_scale().y)
	var legs := _limbs.legs()
	var before: Array = []
	var feet: Dictionary = way["feet"]
	var moves_legs: bool = way["hips_changed"] or not feet.is_empty()
	if moves_legs:
		for leg: Array in legs:
			before.append([_s.get_bone_global_pose(leg[0]), _s.get_bone_global_pose(leg[1]), _s.get_bone_global_pose(leg[2])])
	if way["hips_changed"]:
		if _hips_at == Vector3.INF:
			_hips_at = _s.get_bone_pose_position(_hips)
		_s.set_bone_pose_position(_hips, _s.get_bone_pose_position(_hips) + (way["hips_move"] as Vector3) * share / unit)
		_turn(_hips, PoseCarry._turn((way["hips_turn"] as Vector3) * share))
	for bone: String in way["turns"]:
		if _clips.bones.has(bone):
			_turn(_clips.bones[bone], PoseCarry._turn((way["turns"][bone] as Vector3) * share))
	if not moves_legs:
		return
	for i in range(2):
		var foot: Dictionary = feet.get(SIDES[i], {})
		if way["hips_changed"] or not foot.is_empty():
			_stand(legs[i], _limbs.hinges()[i], before[i], foot, share, to_world, unit)


## Turns a bone by a turn given in the axes of the standing body.
func _turn(bone: int, by: Quaternion) -> void:
	_keep(bone)
	var parent := _clips.parents[bone]
	var above := _clips.rest_global[parent].get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	_s.set_bone_pose_rotation(bone, (above.inverse() * by * above * _s.get_bone_pose_rotation(bone)).normalized())


func _keep(bone: int) -> void:
	if not _kept.has(bone):
		_kept[bone] = _s.get_bone_pose_rotation(bone)


## The leg goes from where its hip is now to where the foot was, moved as asked, the knee on its side.
func _stand(leg: Array, hinge: Vector3, before: Array, foot: Dictionary, share: float, to_world: Transform3D, unit: float) -> void:
	var thigh: Transform3D = before[0]
	var shin: Transform3D = before[1]
	var ankle: Transform3D = before[2]
	var sole := (Basis(PoseCarry._turn((foot.get("turn", Vector3.ZERO) as Vector3) * share)) * ankle.basis).orthonormalized()
	var goal := ankle.origin + (foot.get("move", Vector3.ZERO) as Vector3) * share / unit
	# Not deeper in the ground than the court allows, nor than it already was.
	var toe := _s.get_bone_rest(leg[3]).origin
	var toe_was := (to_world * (ankle * toe)).y
	var ankle_was := (to_world * ankle.origin).y
	var lacks := maxf(minf(_n("human_foot_height", 0.03), toe_was) - (to_world * (goal + sole * toe)).y, minf(0.05, ankle_was) - (to_world * goal).y)
	if lacks > 0.0:
		goal.y += lacks / unit
	var hip := _s.get_bone_global_pose(leg[0]).origin
	var thigh_was := thigh.basis.orthonormalized()
	var shin_was := shin.basis.orthonormalized()
	var turns := LimbSolver.solve(hip, hip + shin.origin - thigh.origin, hip + ankle.origin - thigh.origin, goal, 0.999, Vector3.ZERO, true, thigh_was * hinge)
	var new_thigh := (turns[0] as Basis) * thigh_was
	var new_shin := (turns[1] as Basis) * shin_was
	var swivel := float(foot.get("swivel", 0.0)) * share
	if swivel != 0.0:
		var around := Basis(((turns[2] as Vector3) - hip).normalized(), swivel)
		new_thigh = around * new_thigh
		new_shin = around * new_shin
	var above := _s.get_bone_global_pose(_s.get_bone_parent(leg[0])).basis.orthonormalized()
	for step: Array in [[leg[0], above, new_thigh], [leg[1], new_thigh, new_shin], [leg[2], new_shin, sole]]:
		_keep(step[0])
		_s.set_bone_pose_rotation(step[0], ((step[1] as Basis).inverse() * (step[2] as Basis)).get_rotation_quaternion())


## An edit ready to use, as written or mirrored left to right.
static func _way(edit: Dictionary, mirrored: bool) -> Dictionary:
	var hips: Dictionary = edit.get("hips", {})
	var out := {"hips_move": _move(hips.get("move", []), mirrored), "hips_turn": _axis(hips.get("turn", []), mirrored), "turns": {}, "feet": {}}
	out["hips_changed"] = out["hips_move"] != Vector3.ZERO or out["hips_turn"] != Vector3.ZERO
	var turns: Dictionary = edit.get("turns", {})
	for bone: String in turns:
		out["turns"][_other(bone) if mirrored else bone] = _axis(turns[bone], mirrored)
	var feet: Dictionary = edit.get("feet", {})
	for side: String in feet:
		var foot: Dictionary = feet[side]
		out["feet"][_other(side) if mirrored else side] = {"move": _move(foot.get("move", []), mirrored), "turn": _axis(foot.get("turn", []), mirrored),
			"swivel": float(foot.get("swivel", 0.0)) * (-1.0 if mirrored else 1.0)}
	return out


static func _move(row: Array, mirrored: bool) -> Vector3:
	return Vector3.ZERO if row.size() < 3 else Vector3(-row[0] if mirrored else row[0], row[1], row[2])


static func _axis(row: Array, mirrored: bool) -> Vector3:
	return Vector3.ZERO if row.size() < 3 else Vector3(row[0], -row[1], -row[2]) if mirrored else Vector3(row[0], row[1], row[2])


static func _other(bone: String) -> String:
	return bone.replace("Left", "Right") if bone.contains("Left") else bone.replace("Right", "Left")


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("body", key, fallback))
