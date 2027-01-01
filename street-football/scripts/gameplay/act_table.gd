class_name ActTable
extends RefCounted
## One table for what a man does with his body and for what may stop it: data/config/acts.json. Every act (a kick, a pass, a control, a
## skill, a turn, a tackle, a fall) has the same four parts: prepare, contact, follow, free. An act that begins asks `may` first.

const PREPARE := "prepare"
const CONTACT := "contact"
const FOLLOW := "follow"
const FREE := "free"

## Act -> its kind, found once.
static var _kinds: Dictionary = {}


## "kick", "pass", "receive", "skill", "turn", "tackle", "fall", "keeper", "show"; "" for an act the table does not know.
static func kind(action: String) -> String:
	if _kinds.has(action):
		return _kinds[action]
	var best := ""
	var long := 0
	var kinds: Dictionary = Config.get_value("acts", "kinds", {})
	for which: String in kinds:
		for start: String in kinds[which]:
			if start.length() > long and action.begins_with(start):
				best = which
				long = start.length()
	_kinds[action] = best
	return best


## In which part an act is, `time` seconds after it began: its foot meets the ball `lead` seconds after that (0: it meets none), and it lasts
## `duration` seconds.
static func part(action: String, time: float, lead: float, duration: float) -> String:
	var which := kind(action)
	if lead > 0.0 or which == "kick" or which == "pass":
		var on := float(Config.get_value("acts", "contact", 0.02))
		if time < lead - on:
			return PREPARE
		if time <= lead + on:
			return CONTACT
		return FOLLOW if time < lead + _of("follow", which) else FREE
	return PREPARE if time < duration * _of("free", which) else FREE


## Whether `next` may begin over what he does now.
static func may(a: PlayerAnimator, next: String) -> bool:
	if a.action.is_empty():
		return true
	return allows(a.action, part(a.action, a.action_time, a.lead, a.action_duration), next)


static func allows(action: String, in_part: String, next: String) -> bool:
	var rows: Dictionary = (Config.get_value("acts", "stopped_by", {}) as Dictionary).get(kind(action), {})
	if in_part == FREE or not rows.has(in_part):
		return true
	var by: Array = rows[in_part]
	return by.has(kind(next)) or by.has("all")


static func _of(key: String, which: String) -> float:
	return float((Config.get_value("acts", key, {}) as Dictionary).get(which, 0.0))
