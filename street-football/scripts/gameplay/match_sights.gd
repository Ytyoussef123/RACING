class_name MatchSights
extends RefCounted
## What happened in this picture, seen and heard: dust, a shake of the camera, the name of a skill move (MatchScene).


## Turns this frame's match events into effects (and, with Sfx, sounds), then clears them.
func _play_events(m: MatchScene) -> void:
	for e in m.ctx.events:
		var kind := str(e["kind"])
		var at: Vector3 = e["position"]
		var strength := float(e["strength"])
		Sfx.play_event(kind, strength)
		if m._replay != null:
			m._replay.hears(kind, strength)
		match kind:
			"tackle_won", "shoulder_won", "foul", "duel_fall":
				m._effects.dust(at)
			"post":
				m._camera.shake(_anim("hit_shake_strength", 0.12), _anim("hit_shake_seconds", 0.2))
			"skill":
				var label := str(e.get("label", ""))
				if not label.is_empty() and not m._camera.is_position_behind(at):
					m._hud.show_callout(tr(label), m._camera.unproject_position(at + Vector3.UP * 2.4))
				Sfx.play("kick_soft", 10.0)
			"wall":
				if strength > 8.0:
					m._camera.shake(_anim("hit_shake_strength", 0.12) * 0.6, _anim("hit_shake_seconds", 0.2))
	m.ctx.events.clear()


func _anim(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
