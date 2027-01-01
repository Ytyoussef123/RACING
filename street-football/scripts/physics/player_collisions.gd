class_name PlayerCollisions
extends RefCounted
## Players can't walk through each other: overlapping bodies are pushed apart. Teammates share the
## push equally; between opponents BodyContact decides who gives way. Opponents keep a little more room
## (contact_room) that yields under pressure, and they lose the speed that drives them into each other,
## so they lean on one another instead of running on the spot. Each one knows where the other is
## (Player.touch_body: he puts his arm up). Numbers: data/config/player.json (contact_*).


static func resolve(ctx: MatchContext) -> void:
	var players := ctx.all_players
	var count := players.size()
	var room_beside := _n("contact_room", 0.0)
	var room_facing := _n("contact_room_facing", 0.0)
	var give := _n("contact_room_give", 0.2)
	for i in range(count):
		var a := players[i]
		for j in range(i + 1, count):
			var b := players[j]
			if a.held and b.held:
				continue
			var d := Vector2(b.position.x - a.position.x, b.position.z - a.position.z)
			var min_dist := a.radius + b.radius
			var dist := d.length()
			var rivals := a.team != b.team and not a.is_down() and not b.is_down()
			var room := 0.0
			if rivals and dist > 0.0001 and dist < min_dist + room_facing:
				# Face to face their chests and knees need more room than shoulder to shoulder.
				var way := Vector3(d.x / dist, 0.0, d.y / dist)
				var facing := maxf(0.0, a.motion.facing.dot(way)) * maxf(0.0, -b.motion.facing.dot(way))
				room = lerpf(room_beside, room_facing, facing)
			if dist >= min_dist + room:
				continue
			var n := d / dist if dist > 0.0001 else Vector2(1.0, 0.0)
			var overlap := maxf(0.0, min_dist - dist)
			if rivals:
				overlap += (min_dist + room - maxf(dist, min_dist)) * give
			var share := BodyContact.share(a, b, ctx)
			var push_a := overlap * share
			var push_b := overlap - push_a
			a.position.x -= n.x * push_a
			a.position.z -= n.y * push_a
			b.position.x += n.x * push_b
			b.position.z += n.y * push_b
			if rivals:
				_lean(a, b, n, share, 1.0 - clampf((dist - min_dist) / maxf(0.01, room), 0.0, 1.0))
	for p in players:
		p.clamp_to_court(ctx.court)


## `n`: from a to b. `press`: how close they are, 0 (just touching) to 1.
static func _lean(a: Player, b: Player, n: Vector2, share: float, press: float) -> void:
	var way := Vector3(n.x, 0.0, n.y)
	if press > _n("contact_arm_press", 0.3):
		a.touch_body(way, b)
		b.touch_body(-way, a)
	if a.slide_time > 0.0 or b.slide_time > 0.0:
		return
	var closing := (a.motion.velocity - b.motion.velocity).dot(way)
	if closing <= 0.0:
		return
	var stopped := closing * press * _n("contact_stop", 0.6)
	a.motion.velocity -= way * stopped * share
	b.motion.velocity += way * stopped * (1.0 - share)


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("player", key, fallback))
