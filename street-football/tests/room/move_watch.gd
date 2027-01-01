class_name MoveWatch
extends RefCounted
## What one man is doing, what he did before, for how long, and why it changed (the test room, move_why_test).
## The reason is looked for in what the game knew at that moment (MoveReasons): what was asked of him, the ball, who touched him.
## A change for which nothing of this is true has the reason "": that is a fault to look at.

## A pace is left only when he is this far beyond its limit (m/s): not ten times a second at the limit itself.
const ROOM := 0.25

var man: Player
var move: String = "stand"
var before: String = ""
## Seconds since it began, and how long the one before lasted.
var lasts: float = 0.0
var lasted: float = 0.0
var why: String = ""
## Every change: {"step", "from", "to", "why", "lasted"}.
var changes: Array[Dictionary] = []
var reasons: MoveReasons = MoveReasons.new()
var _pace: int = 0
var _step: int = 0


func _init(p: Player) -> void:
	man = p


## After each step of the game and his look (Player.update_look).
func see(ctx: MatchContext, delta: float) -> void:
	_step += 1
	reasons.see(man, ctx, delta)
	lasts += delta
	var now := _doing()
	if now == move:
		return
	why = reasons.why(man, move, now)
	before = move
	lasted = lasts
	lasts = 0.0
	move = now
	changes.append({"step": _step, "from": before, "to": now, "why": why, "lasted": lasted, "knew": reasons.known() if why.is_empty() else ""})


## The movement shown now: an act by the name of its recording, else how he goes.
func _doing() -> String:
	var a := man._animator
	var model := a.model
	if not a.action.is_empty():
		_pace = -1
		return a.clip
	if man.down_time > 0.0:
		return "down"
	if model._stop_time >= 0.0:
		return model._stop_clip
	if a.pivot > 0.4:
		return "turn_on_the_spot"
	if model._side_steps > 0.5:
		return "side_step"
	var speed := Vector2(man.motion.velocity.x, man.motion.velocity.z).length()
	if model._backward > 0.5 and speed > 0.4:
		return "jog_backward"
	return _paces(speed)


## Stand, walk, jog, run or sprint: the recording of the stride that counts most at his speed (body.json model_gaits).
func _paces(speed: float) -> String:
	var limits := limits()
	var wanted := 0
	for k in range(limits.size()):
		if speed > float(limits[k]):
			wanted = k + 1
	if _pace >= 0 and wanted != _pace:
		var edge := float(limits[maxi(wanted, _pace) - 1])
		if absi(wanted - _pace) == 1 and absf(speed - edge) < (ROOM if edge > 0.5 else 0.1):
			wanted = _pace
	_pace = wanted
	return ["stand", "walk", "jog", "run", "sprint"][wanted]


## The speeds between standing, walking, jogging, running and sprinting (m/s).
static func limits() -> Array[float]:
	var speeds := {}
	for gait: Dictionary in Config.get_value("body", "model_gaits", []):
		speeds[gait["clip"]] = float(gait["speed"])
	return [0.25, (speeds["walk_fast"] + speeds["jog"]) * 0.5, (speeds["jog"] + speeds["run"]) * 0.5, (speeds["run"] + speeds["sprint"]) * 0.5]


func words() -> String:
	return "%s  %.1f s\nbefore: %s  %.1f s\nwhy: %s" % [move, lasts, before if not before.is_empty() else "-", lasted, why if not why.is_empty() else "-" if changes.is_empty() else "NO REASON"]
