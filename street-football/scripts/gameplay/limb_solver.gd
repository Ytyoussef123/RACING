class_name LimbSolver
extends RefCounted
## Bends an arm or a leg (two bones) so that its end reaches a point, keeping the knee or elbow on
## the side where it already is. Pure geometry, in the skeleton's space.


## a, b, c: hip, knee, ankle (or shoulder, elbow, wrist). Returns [turn of the upper bone, turn of
## the lower bone, where the end really is]: turns to put in front of the bones' global bases.
## `stretch`: share of the full length the limb may reach. `bend`: pulls the knee that way (a leg recorded almost
## straight does not say which way it folds).
static func solve(a: Vector3, b: Vector3, c: Vector3, target: Vector3, stretch: float, bend: Vector3 = Vector3.ZERO) -> Array:
	var upper := a.distance_to(b)
	var lower := b.distance_to(c)
	var way := target - a
	var length := way.length()
	if length < 0.0001 or upper < 0.0001 or lower < 0.0001:
		return [Basis.IDENTITY, Basis.IDENTITY, c]
	var dir := way / length
	length = clampf(length, absf(upper - lower) * 1.05, (upper + lower) * stretch)
	var knee := arc(c - a, dir) * (b - a)
	knee += bend
	var side := knee - dir * knee.dot(dir)
	if side.length() < upper * 0.001:
		side = dir.cross(Vector3.RIGHT).cross(dir)
	var along := (upper * upper + length * length - lower * lower) / (2.0 * length)
	var out := sqrt(maxf(0.0, upper * upper - along * along))
	var new_b := a + dir * along + side.normalized() * out
	var new_c := a + dir * length
	return [arc(b - a, new_b - a), arc(c - b, new_c - new_b), new_c]


## The shortest turn from one direction to another.
static func arc(from: Vector3, to: Vector3) -> Basis:
	var f := from.normalized()
	var t := to.normalized()
	if f.is_zero_approx() or t.is_zero_approx() or f.dot(t) < -0.9999:
		return Basis.IDENTITY
	return Basis(Quaternion(f, t))
