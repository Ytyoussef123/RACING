class_name PlayerCollisions
extends RefCounted
## Players can't walk through each other: overlapping bodies are pushed apart. Teammates share the
## push equally; between opponents BodyContact decides who gives way.


static func resolve(ctx: MatchContext) -> void:
	var players := ctx.all_players
	var count := players.size()
	for i in range(count):
		var a := players[i]
		for j in range(i + 1, count):
			var b := players[j]
			var d := Vector2(b.position.x - a.position.x, b.position.z - a.position.z)
			var min_dist := a.radius + b.radius
			var dist := d.length()
			if dist >= min_dist:
				continue
			var n := d / dist if dist > 0.0001 else Vector2(1.0, 0.0)
			var overlap := min_dist - dist
			var push_a := overlap * BodyContact.share(a, b, ctx)
			var push_b := overlap - push_a
			a.position.x -= n.x * push_a
			a.position.z -= n.y * push_a
			b.position.x += n.x * push_b
			b.position.z += n.y * push_b
	for p in players:
		p.clamp_to_court(ctx.court)
