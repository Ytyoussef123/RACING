class_name MovesWatch
extends RefCounted
## Measures the play without the ball, for the match simulation and the balance lab: how often the
## teammates of the carrier start a run and how many are free for a pass, and how near the defenders
## stay to the opponents who could get the ball. Sums only: report() or values() at the end.

const SAMPLE_SECONDS := 0.25
## A run starts when a player who was slow (m/s) gets fast.
const SLOW := 2.5
const FAST := 4.5
## A free teammate: nobody this near him (m), the way of the ball clear, in passing range.
const FREE_ROOM := 2.0
const NEAR := 3.0
const FAR := 18.0
## An opponent counts as marked when a defender is this near (m).
const MARKED := 2.0
## Only the opponents ahead of the ball and this far up the court (their side) matter to the defenders.
const DANGER_FRAC := 0.45

## By side of the carrier: samples, runs started, free teammates, samples with nobody free,
## opponents watched, sum of the distances to the nearest defender, marked, free teammates up front,
## runs to offer a pass (OfferRun).
var _sums := [[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]]
var _fast := {}
var _offering := {}
var _clock := 0.0


func watch(ctx: MatchContext, playing: bool, delta: float) -> void:
	var holder := ctx.possession.holder
	if not playing or holder == null or holder.is_keeper:
		return
	var team := holder.team
	var sum: Array = _sums[team.index]
	for p in team.outfield():
		var offers := p.ai.offer_left > 0.0
		sum[8] += int(offers and not _offering.get(p, false))
		_offering[p] = offers
		var speed := Steering.flat(p.motion.velocity).length()
		if speed < SLOW:
			_fast[p] = false
		elif speed > FAST and not _fast.get(p, true):
			_fast[p] = true
			if p != holder:
				sum[1] += 1
	_clock += delta
	if _clock < SAMPLE_SECONDS:
		return
	_clock = 0.0
	sum[0] += 1
	var free := 0
	for mate in team.outfield():
		if mate == holder:
			continue
		var room := INF
		for opp in team.opponent.outfield():
			room = minf(room, opp.flat_distance_to(mate.position))
		var d := holder.flat_distance_to(mate.position)
		if room >= FREE_ROOM and d > NEAR and d < FAR and _way_clear(holder.position, mate.position, team.opponent):
			free += 1
			sum[7] += int((mate.position.x - holder.position.x) * team.attack_sign > -1.0)
		var ahead := (mate.position.x - holder.position.x) * team.attack_sign > -1.0
		if ahead and team.to_frac(mate.position.x, ctx.court) > DANGER_FRAC:
			sum[4] += 1
			sum[5] += minf(room, 10.0)
			sum[6] += int(room < MARKED)
	sum[2] += free
	sum[3] += int(free == 0)


## No opponent within 1 m of the ball's way; one beside or behind the carrier does not count.
static func _way_clear(from: Vector3, to: Vector3, opponents: Team) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	for opp in opponents.players:
		var p := Vector2(opp.position.x, opp.position.z)
		if (p - a).normalized().dot((b - a).normalized()) > 0.5 and Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < 1.0:
			return false
	return true


## A new match: other players.
func next_match() -> void:
	_fast.clear()
	_offering.clear()


## The sums under names, to add up several runs.
func values(names: Array) -> Dictionary:
	var found := {}
	for side in range(2):
		for k in range(9):
			var what: String = ["samples", "runs", "free", "nobody free", "watched", "gap", "marked", "free ahead", "offers"][k]
			found["moves %s %s" % [names[side], what]] = _sums[side][k]
	return found


func report(title: String = "MATCH MOVES") -> void:
	var s := []
	for k in range(9):
		s.append(float(_sums[0][k]) + float(_sums[1][k]))
	var minutes := maxf(0.01, s[0] * SAMPLE_SECONDS / 60.0)
	print(title + ": %.1f runs a minute with the ball (%.1f to offer a pass), %.2f teammates free (%.2f up front), nobody free %.0f %% of the time; defenders %.2f m from the opponents up front, %.0f %% within %.0f m"
		% [s[1] / minutes, s[8] / minutes, s[2] / maxf(1.0, s[0]), s[7] / maxf(1.0, s[0]), 100.0 * s[3] / maxf(1.0, s[0]), s[5] / maxf(1.0, s[4]), 100.0 * s[6] / maxf(1.0, s[4]), MARKED])
