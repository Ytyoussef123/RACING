class_name TouchChoice
extends RefCounted
## Which foot plays the ball in a dribble, and with which part of the shoe: the toes straight on, the inside across him, the outside to the side
## of that foot, the sole to bring it back (look only, TouchActs asks). Before each touch every foot and every part has a price: how far the shoe
## has to go, whether he stands on it, whether it crosses the other leg, how well that part sends the ball that way. The cheapest one
## plays it. Numbers: data/config/touches.json.

const TOES := "toes"
const LACES := "laces"
const INSIDE := "inside"
const OUTSIDE := "outside"
const SOLE := "sole"

## What came out at the last touch: the foot (+1 right, -1 left), the part, and its price (to see why, in the test room).
var foot: float = 1.0
var part: String = TOES
var price: float = 0.0
## How far that foot has to go beside what it can do in the time (1: just so).
var short: float = 0.0
## He runs fast and nobody is near: he pushes it far ahead with the top of his foot.
var open_field: bool = false
## With this part and no other (ToePoke); empty: any.
var only: String = ""
## In a tight place: the other foot than the last time, left, right, left, right.
var takes_turns: bool = false

## The foot of the touch before this one.
var _last: float = 0.0

static var _parts: Dictionary = {}
static var _prices: Dictionary = {}


## The ball is at `ball` (from his middle, flat) when the foot gets to it in `seconds`, and goes `push` (flat, one long). `facing`: where he looks;
## `feet`: where each shoe would be then if it went on with him (from his middle, flat; left, right); `carries`: how much he stands on each one
## then (0..1); `strong`: his better foot (+1 right). `gone`: a touch on its way has gone so much of it (0..1) with the foot and part chosen before.
## `rival`: the nearest defender, from his middle (flat; ZERO: nobody near): the foot on the other side plays it, his body is between.
func choose(ball: Vector3, push: Vector3, facing: Vector3, feet: Array[Vector3], carries: Array[float], seconds: float, strong: float,
		gone: float = 0.0, rival: Vector3 = Vector3.ZERO) -> void:
	_read()
	var right := Vector3(-facing.z, 0.0, facing.x)
	var way := rad_to_deg(atan2(push.dot(right), push.dot(facing)))
	var was := foot if gone > 0.0 else 0.0
	_last = foot if gone == 0.0 else _last
	var with := part
	var far := float(_prices["rival_far"])
	var shown := 0.0 if rival == Vector3.ZERO else rival.normalized().dot(right) * float(_prices["rival"]) * clampf((far - rival.length()) / (far - 1.0), 0.0, 1.0)
	price = INF
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		for name: String in _parts:
			if name == LACES and not open_field or not only.is_empty() and name != only:
				continue
			var cost := _cost(_parts[name], name, ball, push, facing, right, way * side, side, feet[i], seconds)
			cost += maxf(0.0, shown * side) + float(_prices["carries"]) * carries[i] - (float(_prices["strong_outside" if name == OUTSIDE else "strong"]) if side == strong else 0.0)
			cost += float(_prices["again"]) if takes_turns and side == _last else 0.0
			if was != 0.0:
				cost += gone * ((float(_prices["other_foot"]) if side != was else 0.0) + (float(_prices["other_part"]) if name != with else 0.0))
			if cost < price:
				price = cost
				foot = side
				part = name
				short = feet[i].distance_to(_there(_parts[name], name, ball, push, facing)) / (maxf(0.1, seconds) * float(_prices["fastest"]))


## `way`: degrees from where he looks to where the ball goes, + to the outside of this foot.
func _cost(one: Dictionary, name: String, ball: Vector3, push: Vector3, facing: Vector3, right: Vector3, way: float, side: float, shoe: Vector3, seconds: float) -> float:
	var off := absf(wrapf(way - float(one["way"]), -180.0, 180.0)) - float(one["free"])
	var cost := maxf(0.0, off) / float(one["each"])
	var there := _there(one, name, ball, push, facing)
	cost += maxf(0.0, shoe.distance_to(there) - float(_prices["fastest"]) * seconds) * float(_prices["far"])
	# Farther from his hip than his leg goes.
	cost += maxf(0.0, there.distance_to(right * side * float(_prices["hip"])) - float(_prices["leg"])) * float(_prices["long"])
	# Past the line of the leg he stands on.
	return cost + maxf(0.0, -there.dot(right) * side - float(_prices["legs"])) * float(_prices["crosses"])


## Where the middle of the shoe is when that part plays the ball.
static func _there(one: Dictionary, name: String, ball: Vector3, push: Vector3, facing: Vector3) -> Vector3:
	return ball - (facing if name in [TOES, LACES] else push) * float(one["gap"])


## How far the whole leg turns (radians, + out) so that this part of the shoe looks the way the ball goes: `way` as above.
static func opens(part_name: String, way: float) -> float:
	_read()
	var one: Dictionary = _parts.get(part_name, {})
	var most := float(one.get("turns", 0.0))
	# Square to it the shoe points straight ahead: a ball that goes more ahead than that turns the inside out and the outside in.
	var square := -90.0 if part_name == INSIDE else 90.0
	return deg_to_rad(clampf(wrapf(way - square, -180.0, 180.0), -most, most))


static func number(key: String) -> float:
	_read()
	return float(_prices.get(key, 0.0))


static func _read() -> void:
	if _parts.is_empty():
		_parts = Config.get_value("touches", "parts", {})
		_prices = Config.get_value("touches", "prices", {})
