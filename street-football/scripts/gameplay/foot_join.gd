class_name FootJoin
extends RefCounted
## The feet between two movements: one after the other, each by a small step (PoseCarry).

static var _numbers: Dictionary = {}


## He stands on both feet and the new movement wants both elsewhere: one steps, then the other. Both at once would slide.
## `feet` as asked: the one that waits is asked to stay. Returns the foot that goes now after its wait (-1: none).
func _one_by_one(c: PoseCarry, may: bool, starts: bool, feet: Array[Transform3D]) -> int:
	if starts:
		c._waits = -1
		if may and c.kicking < 0 and c._ready > 2:
			var far: Array[float] = [0.0, 0.0]
			for i in range(2):
				var place := c._places[i + 1]
				var stands := place.shown().y + (Basis(c._foot_turns[i]) * c.toes[i]).y - c.floors < 0.03 and place.speed().length() < _carry_wait_speed
				far[i] = (place.shown() - feet[i].origin).slide(Vector3.UP).length() if stands else 0.0
			if minf(far[0], far[1]) > _carry_wait_from:
				c._waits = 0 if far[0] < far[1] else 1
				c._wait_at = Transform3D(Basis(c._foot_turns[c._waits]), c._places[c._waits + 1].shown())
	elif c._waits >= 0:
		var first := c._places[2 - c._waits].glide
		if not first.playing() or first.left() < _carry_wait_until:
			var goes := c._waits
			c._waits = -1
			return goes
	if c._waits >= 0:
		feet[c._waits] = c._wait_at
	return -1


## Where a foot goes while its leg is joined: high in the air as the leg swings, near the ground along
## its own way in the world (a foot that stands does not move, one that comes down lands where it must).
func _foot_between(c: PoseCarry, swung: Transform3D, asked: Transform3D, gap: Vector3, i: int, delta: float) -> Transform3D:
	var glide := c._places[i + 1].glide
	var part := glide.left() if glide.playing() else 0.0
	var at := asked.origin + gap
	# A foot that is asked to stand near here is down before its join is over: it does not hover over its place.
	var sole := asked.origin.y + (asked.basis.orthonormalized() * c.toes[i]).y - c.floors
	at.y -= maxf(0.0, gap.y) * (1.0 - smoothstep(_carry_down_until, 1.0, part)) * (1.0 - smoothstep(0.02, 0.07, sole)) \
		* (1.0 - smoothstep(_carry_down_near, _carry_down_far, Vector2(gap.x, gap.z).length()))
	# It steps over the ground, it does not slide on it.
	at.y += pow(maxf(0.0, sin(part * PI)), 1.5) * (1.0 - smoothstep(0.12, 0.25, at.y)) \
		* minf(_carry_step_lift, Vector2(glide.gap.x, glide.gap.z).length() * 0.7)
	if c.steps_in and i != c.kicking:
		at.y = maxf(at.y, asked.origin.y + minf(_carry_step_lift if c.step_to == Vector3.INF else _carry_step_high, Vector2(gap.x, gap.z).length() * _carry_step_over))
	var turn := Quaternion.IDENTITY.slerp(c._foot_turn_gaps[i], part) * asked.basis.get_rotation_quaternion()
	var wanted := 0.0 if _swing_leaves(c, i) else 1.0 - smoothstep(_carry_low, _carry_high, minf(at.y, swung.origin.y))
	# It does not change its mind at once.
	c._low[i] = wanted if c._places[i + 1].just_started or part <= 0.0 else move_toward(c._low[i], wanted, _carry_low_rate * delta)
	if c.step_to != Vector3.INF and i != c.kicking:
		c._low[i] = 1.0
	var low := c._low[i]
	var foot := Transform3D(Basis(swung.basis.get_rotation_quaternion().slerp(turn, low)), swung.origin.lerp(at, low))
	# Whatever its way, not lower than both feet it goes between.
	var under := minf(asked.origin.y + (asked.basis.orthonormalized() * c.toes[i]).y, c.floors) - (foot.origin.y + (foot.basis * c.toes[i]).y)
	foot.origin.y += maxf(0.0, under)
	if c.step_to != Vector3.INF and i != c.kicking:
		# Its toes hang as it comes: they pass over the ground too.
		foot.origin.y += maxf(0.0, minf(_carry_step_high, Vector2(gap.x, gap.z).length() * _carry_step_over) - (foot.origin.y + (foot.basis * c.toes[i]).y - c.floors))
	if i != c.kicking:
		# Nor far above both: the speed it had does not throw it up in the air.
		# Joined again before the first join is over, it counts from where it should have been.
		if c._places[i + 1].just_started or not c._joined[i]:
			c._from_high[i] = maxf(c._from_high[i], c._asked_high[i]) if c._joined[i] else c._asked_high[i]
		else:
			# It comes down as a foot does that has to carry him.
			c._from_high[i] = maxf(asked.origin.y, c._from_high[i] - _carry_over_falls * delta)
		var over := foot.origin.y - maxf(c._from_high[i], asked.origin.y) - _carry_over_free
		if over > 0.0:
			var most := _carry_over_most
			foot.origin.y += most * (1.0 - exp(-over / most)) - over
	return foot


func _swing_leaves(c: PoseCarry, i: int) -> bool:
	return i == c.kicking and not c._leaves.is_empty() and c._places[i + 1].glide.playing()


static func _n(key: String, fallback: float) -> float:
	if _numbers.is_empty():
		_numbers = Config.get_section("animation")
	return _numbers.get(key, fallback)


## The numbers of data/config above, read once for each body (tools/speed/numbers_once.py).
var _carry_down_far: float = _n("carry_down_far", 0.25)
var _carry_down_near: float = _n("carry_down_near", 0.08)
var _carry_down_until: float = _n("carry_down_until", 0.6)
var _carry_high: float = _n("carry_high", 0.32)
var _carry_low: float = _n("carry_low", 0.12)
var _carry_low_rate: float = _n("carry_low_rate", 8.0)
var _carry_over_falls: float = _n("carry_over_falls", 3.0)
var _carry_over_free: float = _n("carry_over_free", 0.04)
var _carry_over_most: float = _n("carry_over_most", 0.06)
var _carry_step_high: float = _n("carry_step_high", 0.06)
var _carry_step_lift: float = _n("carry_step_lift", 0.07)
var _carry_step_over: float = _n("carry_step_over", 0.5)
var _carry_wait_from: float = _n("carry_wait_from", 0.06)
var _carry_wait_speed: float = _n("carry_wait_speed", 0.4)
var _carry_wait_until: float = _n("carry_wait_until", 0.1)
