class_name PlatePlaces
extends RefCounted
## Finds a place for the five name plates of the My Team court: under the feet, a little to the side, or
## above the head, so that none covers a man, a face or another plate. The least moved set wins.

const HEIGHT := 54.0
const LETTERS := 36
## Width of a plate around the name; wider with the red rating of a man out of position.
const AROUND := 126.0
const AROUND_RED := 184.0
const STEP := 10
const REACH := 260
## Above the head costs as much as this many pixels to the side; over legs, this many.
const ABOVE_COST := 95.0
const LEGS_COST := 150.0
const CHOICES := 60


## free: the part of the screen plates may use. top_bar: what they must leave free above.
static func place(men: Array[CrewMan], free: Rect2, top_bar: Rect2) -> void:
	var bodies: Array[Rect2] = []
	for man in men:
		bodies.append(man.body())
	var choices: Array = []
	for i in range(men.size()):
		choices.append(_choices(men[i], i, bodies, free, top_bar))
	var search := _Search.new()
	search.choices = choices
	search.go(0, 0.0, [])
	for i in range(men.size()):
		men[i].plate = search.best[i] if search.best.size() == men.size() \
			else Rect2(maxf(free.position.x, men[i].feet.x - _width(men[i]) * 0.5), men[i].feet.y + 18.0, _width(men[i]), HEIGHT)


static func _width(man: CrewMan) -> float:
	man.plate_name = UiTheme.font.get_string_size(man.name, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTERS).x
	return man.plate_name + (AROUND if man.natural else AROUND_RED)


## The possible places of one plate, the cheapest first: [[cost, box], ...].
static func _choices(man: CrewMan, index: int, bodies: Array[Rect2], free: Rect2, top_bar: Rect2) -> Array:
	var out: Array = []
	var width := _width(man)
	for above: bool in [false, true]:
		for d in range(0, REACH + 1, STEP):
			for side: float in ([1.0, -1.0] if d > 0 else [1.0]):
				var y := bodies[index].position.y - 62.0 if above else man.feet.y + 18.0
				var box := Rect2(man.feet.x - width * 0.5 + d * side, y, width, HEIGHT)
				if not free.encloses(box) or top_bar.intersects(box):
					continue
				var cost := d + (ABOVE_COST if above else 0.0)
				for k in range(bodies.size()):
					if (above or k != index) and bodies[k].grow(3.0).intersects(box):
						# Over the legs of another if nothing else is free, never over a face or a shirt.
						cost += LEGS_COST if box.position.y >= bodies[k].position.y + bodies[k].size.y * 0.52 else INF
				if cost < INF:
					out.append([cost, box])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out.slice(0, CHOICES)


class _Search:
	var choices: Array = []
	var best: Array = []
	var least := INF

	func go(index: int, cost: float, taken: Array) -> void:
		if index == choices.size():
			least = cost
			best = taken.duplicate()
			return
		for choice: Array in choices[index]:
			if cost + float(choice[0]) >= least:
				return
			var box: Rect2 = choice[1]
			if taken.any(func(other: Rect2) -> bool: return other.grow(6.0).intersects(box)):
				continue
			taken.append(box)
			go(index + 1, cost + float(choice[0]), taken)
			taken.pop_back()
