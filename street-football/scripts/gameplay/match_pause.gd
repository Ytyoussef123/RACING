class_name MatchPause
extends RefCounted
## The pause menu of a match: the formation, the replacements (MatchScene, MatchBench).


func _on_formation_pressed(m: MatchScene) -> void:
	var team := m.ctx.teams[0]
	team.set_formation(FormationData.load_formation(FormationData.next_id(team.formation.id)))
	MatchSetup.formation_id = team.formation.id
	m._hud.set_formation_name(team.formation.id)
	m._pause_menu.set_formation_name(team.formation.id)


## At once, behind the pause menu; during a goal celebration, at the kick-off.
func _on_replacements(m: MatchScene, lineup: Array[String]) -> void:
	m._bench.plan(lineup)
	if m._celebration == null:
		_make_changes(m)
	_close_pause(m)


func _make_changes(m: MatchScene) -> void:
	var lines: Array[String] = []
	var changes := m._bench.apply()
	if m._night != null and not changes.is_empty():
		m._night.show_players()
	for change in changes:
		lines.append(tr("MSG_REPLACEMENT") % [change["in"], change["out"]])
	if m._replay != null and not changes.is_empty():
		m._replay.cut()
	if not lines.is_empty():
		m._hud.show_notice("\n".join(lines))
		m._commentator.on_replacements(changes)


func _open_pause(m: MatchScene) -> void:
	if m.flow.state == MatchFlow.State.FULL_TIME:
		return
	m._touch.release_all()
	m.get_tree().paused = true
	m._pause_menu.open(m.ctx.teams[0].formation.id, m._bench)


func _close_pause(m: MatchScene) -> void:
	m._pause_menu.close()
	m.get_tree().paused = false
