class_name DribblePace
extends RefCounted
## The rhythm of a dribble, by speed (Dribbling.Mode): he plays the ball when it is at his foot, it runs ahead of him, the ground
## slows it, he catches up with it and plays it again. Between two touches nothing else moves it: it never goes along with him.
## How far it runs is chosen so that he meets it again about one stride later (two steps), three behind a knock-on.
## Numbers: data/config/player.json (touch_modes, reach_*).

const NAMES: Array[String] = ["walk", "run", "sprint", "knock_on", "calm"]


## A number of this way of going: "reach" (m from his middle to the ball when he plays it), "gap" (m, the farthest it runs
## ahead), "slows" (m/s2, what his touch takes off its roll besides the ground).
static func of(mode: Dribbling.Mode, what: String) -> float:
	var modes: Dictionary = Config.get_value("player", "touch_modes", {})
	return float((modes.get(NAMES[mode], {}) as Dictionary).get(what, 0.5))


## The farthest his touch sends it: a good dribbler keeps it closer (`closer`), a poor one lets it run.
static func gap(mode: Dribbling.Mode, closer: float) -> float:
	var reach := of(mode, "reach")
	return reach + (of(mode, "gap") - reach) * closer


## A foot can be on a ball there (`to_ball` from his middle, flat; `facing`): in front of him as far as a step goes, less to the
## sides, hardly behind. `low`: he goes down on his legs for it (a cut out of a sprint).
static func in_reach(to_ball: Vector3, facing: Vector3, low: bool = false) -> bool:
	var ahead := to_ball.dot(facing)
	var aside := absf(to_ball.dot(Vector3(-facing.z, 0.0, facing.x)))
	var most := (_n("reach_low", 0.86) if low else _n("reach_ahead", 0.7)) if ahead > 0.0 else _n("reach_behind", 0.45)
	var side := _n("reach_aside_low", 0.72) if low else _n("reach_aside", 0.6)
	return (ahead / most) * (ahead / most) + (aside / side) * (aside / side) <= 1.0


## The same for a man who turns on the spot (BallRound): he has the time to stretch his leg to it.
static func in_round_reach(to_ball: Vector3, facing: Vector3) -> bool:
	return in_reach(to_ball * _n("reach_ahead", 0.7) / _n("reach_round", 0.8), facing)


## The speed (m/s) of a ball played `ahead` meters in front of him that runs `farthest` meters ahead of him at its farthest.
## He goes at `speed`, on his way to `goes` (m/s) by `gathers` m/s each second (up or down); the ball loses `slows` m/s2
## besides the ground.
static func push(farthest: float, ahead: float, speed: float, goes: float, gathers: float, slows: float) -> float:
	# Braking he catches up less than he goes now.
	var least := clampf(goes, speed * _n("touch_braking_share", 0.8), speed) + _n("touch_least_push", 0.5)
	if ahead >= farthest:
		return least
	var low := least
	var high := maxf(speed, goes) + _n("dribble_max_push", 6.0)
	for again in range(9):
		var middle := (low + high) * 0.5
		if _runs(ahead, middle, speed, goes, gathers, slows, farthest) > farthest:
			high = middle
		else:
			low = middle
	return low


## How far ahead of him it gets, stopping to look once it is past `enough`.
static func _runs(ahead: float, ball: float, speed: float, goes: float, gathers: float, slows: float, enough: float) -> float:
	var friction := float(Config.get_value("ball", "rolling_friction", 1.6)) + slows
	var drag := float(Config.get_value("ball", "rolling_drag", 0.25))
	var step := 1.0 / 40.0
	var most := ahead
	for i in range(48):
		ahead += (ball - speed) * step
		most = maxf(most, ahead)
		if most > enough or ball <= speed and absf(speed - goes) < 0.05:
			break
		ball = maxf(0.0, ball - (friction + drag * ball) * step)
		speed = move_toward(speed, goes, gathers * step)
	return most


## Seconds until he has caught up with a ball `gap` meters beyond the reach of his foot (-1: not within a second).
static func catches(gap: float, ball: float, speed: float, slows: float) -> float:
	var friction := float(Config.get_value("ball", "rolling_friction", 1.6)) + slows
	var drag := float(Config.get_value("ball", "rolling_drag", 0.25))
	var step := 1.0 / 60.0
	for i in range(60):
		if gap <= 0.0:
			return i * step
		gap += (ball - speed) * step
		ball = maxf(0.0, ball - (friction + drag * ball) * step)
	return -1.0


## What he slows a ball by (m/s2) so that it dies `distance` meters on, rolling at `speed`.
static func dies_at(distance: float, slows: float) -> float:
	var ground := float(Config.get_value("ball", "rolling_friction", 1.6)) + slows
	var speed := sqrt(2.0 * ground * maxf(0.0, distance))
	# The faster it rolls the more the air holds it back, too: two thirds of its first speed on its way.
	return sqrt(2.0 * (ground + float(Config.get_value("ball", "rolling_drag", 0.25)) * speed * 0.667) * maxf(0.0, distance))


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
