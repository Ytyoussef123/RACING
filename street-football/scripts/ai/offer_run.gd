class_name OfferRun
extends RefCounted
## Runs to offer a pass: while a teammate has the ball, a player who cannot be found where he is
## leaves his defender with a short sprint to a place where the ball can reach him: toward the
## carrier, across, or ahead of him. More often when the carrier
## has nobody free up front or is pressed: then even a free player behind him goes up.
## He stays there a moment (offer_hold_seconds), then his job (AttackShape) takes him back.
## Runs in behind the last defender stay in AttackRoles. Numbers: data/config/ai.json (offer_*).


## Every frame: counts the timers of our players down.
static func tick(team: Team, delta: float) -> void:
	for p in team.outfield():
		var s := p.ai
		s.offer_rest = maxf(0.0, s.offer_rest - delta)
		if s.offer_left <= 0.0:
			continue
		s.offer_left -= delta
		if s.offer_left <= 0.0:
			stop(p)
		elif not s.offer_there and p.flat_distance_to(s.offer_spot) < _n("offer_arrive_distance", 1.0):
			s.offer_there = true
			s.offer_left = minf(s.offer_left, _n("offer_hold_seconds", 0.7))


static func stop(p: Player) -> void:
	p.ai.offer_left = 0.0
	p.ai.offer_there = false
	p.ai.offer_rest = _n("offer_rest_seconds", 0.8)


## Decision tick, `carrier` has the ball or a pass is on its way to him: starts at most one run, and
## offer_together at a time. The last man (cover) only comes when nobody is free.
static func look(team: Team, off: Array[Player], carrier: Player, ctx: MatchContext) -> void:
	if carrier.is_keeper:
		return
	var running := 0
	var free := 0
	var free_ahead := 0
	for p in off:
		running += int(p.ai.offer_left > 0.0)
		if is_free(carrier, p.position, team):
			free += 1
			free_ahead += int(_ahead(carrier, p.position) > 0.0)
	if running >= int(_n("offer_together", 2)):
		return
	var rate := team.tuning.offer_rate
	if free_ahead == 0 or team.opponent.nearest_distance_to(carrier.position) < _n("offer_pressed_distance", 2.5):
		rate *= _n("offer_needed_mult", 2.5)
	if ctx.rng.randf() >= rate * team.tuning.decision_interval:
		return
	var best: Player = null
	var best_spot := Vector3.ZERO
	var best_score := 0.0
	for p in off:
		var s := p.ai
		if s.offer_left > 0.0 or s.offer_rest > 0.0 or s.run_left > 0.0 or s.go_left > 0.0 or s.after_pass > 0.0 \
				or team.brain.plays.part_of(p) != TeamPlays.Part.NONE:
			continue
		if free > 0 and s.attack_role == AiPlayerState.AttackRole.COVER:
			continue
		# A team sheet's last man never leaves his place to offer a pass.
		if team.brain != null and team.brain.is_anchor(p):
			continue
		# A sheet's wide player holds his wall (the last man behind is the safe pass).
		if s.attack_role == AiPlayerState.AttackRole.WIDE:
			continue
		# Free already: he only moves to go up when nobody is free there.
		var stays := is_free(carrier, p.position, team)
		if stays and free_ahead > 0:
			continue
		for at: Vector3 in _places(p, ctx):
			if stays and _ahead(carrier, at) <= 0.0:
				continue
			var score := _score(p, at, carrier, off, ctx)
			if score > best_score:
				best_score = score
				best = p
				best_spot = at
	if best != null:
		best.ai.offer_left = _n("offer_seconds", 2.0)
		best.ai.offer_there = false
		best.ai.offer_spot = best_spot


static func _ahead(carrier: Player, at: Vector3) -> float:
	return (at.x - carrier.position.x) * carrier.team.attack_sign


## The ball can go straight to somebody at `at`: way clear, nobody within offer_room of him, in range.
static func is_free(carrier: Player, at: Vector3, team: Team) -> bool:
	var d := carrier.flat_distance_to(at)
	return d > _n("pass_min_distance", 3.0) and d < _n("offer_far", 16.0) \
		and team.opponent.nearest_distance_to(at) >= _n("offer_room", 2.0) \
		and way_clear(carrier.position, at, team.opponent)


## No opponent on the way of the ball. Unlike CarrierAI.lane_clear, the one pressing the carrier only
## counts when he stands on that side of him.
static func way_clear(from: Vector3, to: Vector3, opponents: Team) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var way := (b - a).normalized()
	var width := _n("pass_lane_width", 1.0)
	for opp in opponents.players:
		var p := Vector2(opp.position.x, opp.position.z)
		if (p - a).normalized().dot(way) > _n("offer_blocks_dot", 0.5) \
				and Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < width:
			return false
	return true


## Places he can run to: offer_distances m from him, offer_ways of them all around, on the court.
static func _places(p: Player, ctx: MatchContext) -> Array[Vector3]:
	var found: Array[Vector3] = []
	var ways := int(_n("offer_ways", 8))
	for distance: float in Config.get_value("ai", "offer_distances", [3.5, 6.0]):
		for k in range(ways):
			var at := Steering.flat(p.position) + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / ways) * distance
			if at.is_equal_approx(AttackShape.clamp_to_court(at, ctx.court)):
				found.append(at)
	return found


## 0: not worth it. The place must be one where he can be found from where the carrier will be, not
## past the last defender (that is a run in behind), away from his teammates.
static func _score(p: Player, at: Vector3, carrier: Player, off: Array[Player], ctx: MatchContext) -> float:
	var team := p.team
	var d := p.flat_distance_to(at)
	var from := Steering.flat(carrier.position) + Steering.flat(carrier.motion.velocity) * _n("offer_lead_seconds", 0.4)
	if not is_free(carrier, at, team) or from.distance_to(at) < Steering.spread("offer_near", 4.0, ctx.court):
		return 0.0
	if team.to_frac(at.x, ctx.court) > AttackShape.last_defender_frac(team, ctx) + _n("offer_past_line", 1.0) / ctx.court.length:
		return 0.0
	for mate in off:
		var his := mate.ai.offer_spot if mate.ai.offer_left > 0.0 else mate.position
		if mate != p and Steering.flat(his - at).length() < Steering.spread("offer_apart", 4.0, ctx.court):
			return 0.0
	# Through the carrier's feet is no way to come.
	if AttackShape.around_carrier(p, at, carrier) != at:
		return 0.0
	var room := minf(team.opponent.nearest_distance_to(at), _n("pass_open_cap", 5.0))
	# How much sooner than any defender he is there (m).
	var lead := INF
	for opp in team.opponent.outfield():
		lead = minf(lead, opp.flat_distance_to(at) - d)
	return 3.0 + clampf(lead, -4.0, 4.0) * _n("offer_lead_weight", 0.3) + room * _n("offer_room_weight", 0.5) + _ahead(carrier, at) * _n("offer_ahead_weight", 0.2) - d * _n("offer_run_cost", 0.12)


static func _n(key: String, fallback: float) -> float:
	return Steering.num(key, fallback)
