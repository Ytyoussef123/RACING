class_name LimbSolver
extends RefCounted
## Bends an arm or a leg (two bones) so that its end reaches a point, keeping the knee or elbow on
## the side where it already is. Pure geometry, in the skeleton's space.

## The last share of the length, where it gives way.
const SOFT := 0.04
## How far in front of the straight line the knee is held at least when its side is chosen, as a share of the thigh.
const FRONT := 0.06
## Cosine of the smallest angle between the two bones: a knee or an elbow folds 152 degrees at most.
const FOLDED := 0.883
## Shares of the full length: under the first it is not touched, from the second on it reaches fully.
const FOLDS_FROM := 0.28
const FOLDS_TO := 0.45


## a, b, c: hip, knee, ankle (or shoulder, elbow, wrist). Returns [turn of the upper bone, turn of
## the lower bone, where the end really is, where the knee is]: turns to put in front of the bones' global bases.
## `stretch`: share of the full length the limb may reach. `bend`: pulls the knee that way (a leg recorded almost
## straight does not say which way it folds). `keep`: as straight as it already is, it may stay.
## `hinge`: the axis of the knee (to his left), so that it never folds backward. `folds`: a leg folded to the hip keeps its
## movement.
static func solve(a: Vector3, b: Vector3, c: Vector3, target: Vector3, stretch: float, bend: Vector3 = Vector3.ZERO, keep: bool = false,
		hinge: Vector3 = Vector3.ZERO, folds: bool = false) -> Array:
	var upper := a.distance_to(b)
	var lower := b.distance_to(c)
	var way := target - a
	var length := way.length()
	if length < 0.0001 or upper < 0.0001 or lower < 0.0001:
		return [Basis.IDENTITY, Basis.IDENTITY, c, b]
	var dir := way / length
	length = maxf(maxf(reach(length, (upper + lower) * stretch), minf(length, a.distance_to(c)) if keep else 0.0), sqrt(upper * upper + lower * lower - 2.0 * upper * lower * FOLDED))
	var knee := arc(c - a, dir) * (b - a)
	knee += bend
	var side := knee - dir * knee.dot(dir)
	if side.length() < upper * 0.001:
		side = dir.cross(Vector3.RIGHT).cross(dir)
	if hinge != Vector3.ZERO:
		# A knee folds one way only: almost straight, or straighter than straight, it comes back in front.
		var front := dir.cross(hinge).normalized()
		var out_by := side.dot(front) / upper
		side += front * upper * maxf(0.0, FRONT - out_by) * (1.0 if out_by > 0.0 else 1.0 + minf(1.0, -out_by / FRONT))
	var along := (upper * upper + length * length - lower * lower) / (2.0 * length)
	var out := sqrt(maxf(0.0, upper * upper - along * along))
	var new_b := a + dir * along + side.normalized() * out
	var new_c := a + dir * length
	var high := arc(b - a, new_b - a)
	var low := arc(c - b, new_c - new_b)
	# Folded almost to the hip (a slide), a centimeter of the foot is half a turn of the knee: the movement is left as it is.
	var open := 1.0 if not folds else smoothstep(FOLDS_FROM, FOLDS_TO, way.length() / (upper + lower))
	if open < 1.0:
		high = Basis(Quaternion.IDENTITY.slerp(high.get_rotation_quaternion(), open))
		low = Basis(Quaternion.IDENTITY.slerp(low.get_rotation_quaternion(), open))
		new_b = a + high * (b - a)
		new_c = new_b + low * (c - b)
	return [high, low, new_c, new_b]


## Almost at its full length a limb gives way little by little: pulled to the end at once, the knee
## would snap straight in one picture (the last centimeter of reach is 20 degrees of knee).
static func reach(length: float, most: float) -> float:
	var free := most * (1.0 - SOFT)
	if length <= free:
		return length
	return free + (most - free) * (1.0 - exp(-(length - free) / (most - free)))


## The shortest turn from one direction to another.
static func arc(from: Vector3, to: Vector3) -> Basis:
	var f := from.normalized()
	var t := to.normalized()
	if f.is_zero_approx() or t.is_zero_approx() or f.dot(t) < -0.9999:
		return Basis.IDENTITY
	return Basis(Quaternion(f, t))


## On the way from one place to another, a foot (or a hand) swings around the hip: in a straight line it
## would go through it, the knee folded to nothing. `part`: 0 at `from`, 1 at `to`.
static func swing(hip: Vector3, from: Vector3, to: Vector3, part: float) -> Vector3:
	var a := from - hip
	var b := to - hip
	var far := a.length()
	var end := b.length()
	if part <= 0.0 or far < 0.05 or end < 0.05:
		return from.lerp(to, clampf(part, 0.0, 1.0))
	if part >= 1.0:
		return to
	var axis := a.cross(b)
	if axis.length() < 0.0001:
		return from.lerp(to, part)
	axis = axis.normalized()
	var angle := a.angle_to(b)
	# A leg swings under the hip: folded high behind him before a shot, the shortest way to the ball would go over it.
	if angle > 1.6 and (Basis(axis, angle * 0.5) * a).y > 0.0:
		angle -= TAU
	return hip + (Basis(axis, angle * part) * (a / far)) * lerpf(far, end, part)


## `foot` with its sole flat, by `share`, pointing the same way. `rest`: the foot of a man who stands.
static func sole_flat(foot: Basis, rest: Basis, share: float) -> Basis:
	var way := foot * rest.inverse() * Vector3.BACK
	var level := Basis(Vector3.UP, atan2(way.x, way.z)) * rest
	return Basis(foot.get_rotation_quaternion().slerp(level.get_rotation_quaternion(), share))


## How much the heel must come up (radians) so that the foot is not folded toward the shin more than a
## person's: `turns` from solve, `toe` from the ankle, never under `least`, little by little from `soft` before it.
static func heel_up(turns: Array, toe: Vector3, down: bool, least: float, soft: float) -> float:
	var up := (turns[3] as Vector3) - (turns[2] as Vector3)
	var fold := up.angle_to(toe)
	if fold >= least + soft:
		return 0.0
	var allowed := least + soft * exp((fold - least - soft) / soft)
	# The knee folds as the ankle rises, which closes the ankle again: a little more.
	return (allowed - fold) * (1.35 if down else 1.0)
