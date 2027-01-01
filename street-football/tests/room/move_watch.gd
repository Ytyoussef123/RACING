class_name MoveWatch
extends RefCounted
## What one man is doing, what he did before, for how long, and why it changed (the test room, move_why_test).
## The reason is looked for in what the game knew at that moment (MoveReasons): what was asked of him, the ball, who touched him.
## A change for which nothing of this is true has the reason "": that is a fault to look at.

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


## The movement shown now: an act by the name of its recording, else how he goes (Going).
func _doing() -> String:
	if not man._animator.action.is_empty():
		return man._animator.clip
	return "down" if man.down_time > 0.0 else man._animator.doing()


func words() -> String:
	return "%s  %.1f s\nbefore: %s  %.1f s\nwhy: %s" % [move, lasts, before if not before.is_empty() else "-", lasted, why if not why.is_empty() else "-" if changes.is_empty() else "NO REASON"]
