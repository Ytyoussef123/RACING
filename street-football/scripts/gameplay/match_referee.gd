class_name MatchReferee
extends RefCounted
## What the match stops for: a goal, a foul, the ball out, the end; and the result that is told after it (MatchScene, MatchFlow).

var _goals: Array[Dictionary] = []


func _check_play(m: MatchScene, event: CourtBounds.Event, delta: float) -> void:
	var goal_side := GoalDetector.check(m.ctx.ball, m.ctx.court)
	if goal_side != 0:
		var scorer: Team = m.ctx.teams[0] if m.ctx.teams[0].attack_sign == float(goal_side) else m.ctx.teams[1]
		m.flow.scores[scorer.index] += 1
		_record_goal(m, scorer)
		m.goal_scored.emit(scorer.index)
		m.ctx.possession.release(m.ctx.ball)
		m._hud.show_message(tr("MSG_GOAL"))
		Sfx.play("goal_horn")
		# An own goal is not celebrated.
		m.flow.stop(float(Config.get_value("celebration", "longest_seconds", 20.0)) if m._celebration != null else float(Config.get_value("match", "goal_message_seconds", 2.0)),
			{"type": "kickoff", "team": scorer.opponent})
		return
	if not m.ctx.foul.is_empty():
		var free_kick := Fouls.restart_plan(m.ctx)
		if m.ctx.possession.holder != null and not m.ctx.possession.holder.ball_in_hands:
			m.ctx.possession.release(m.ctx.ball)
		m._hud.show_message(tr(str(free_kick["key"])))
		Sfx.play("whistle_short")
		var hurt := bool(m.ctx.foul["hurt"])
		if hurt and not m._camera.is_position_behind(m.ctx.foul["spot"]):
			m._hud.show_callout(tr("CALLOUT_HURT"), m._camera.unproject_position((m.ctx.foul["spot"] as Vector3) + Vector3.UP * 2.0))
		m.flow.stop(float(Config.get_value("match", "foul_hurt_message_seconds" if hurt else "foul_message_seconds", 2.6)),
			{"type": "restart", "plan": free_kick})
		return
	if event == CourtBounds.Event.OUT:
		var plan := RestartPlacer.plan_out(m.ctx)
		m.ctx.possession.release(m.ctx.ball)
		m._hud.show_message(tr(str(plan["key"])))
		Sfx.play("whistle_short")
		m.flow.stop(float(Config.get_value("match", "restart_message_seconds", 1.5)),
			{"type": "restart", "plan": plan})
		return
	if m.flow.tick_clock(delta):
		m.ctx.possession.release(m.ctx.ball)
		m._hud.show_message("%s  %d – %d" % [tr("MSG_FULL_TIME"), m.flow.scores[0], m.flow.scores[1]])
		Sfx.play("whistle_end")
		m.flow.finish(float(Config.get_value("match", "full_time_message_seconds", 4.0)))
		m.full_time.emit(m.flow.scores[0], m.flow.scores[1])


## The scorer is the last player who kicked the ball: from the scoring team, or an own goal.
func _record_goal(m: MatchScene, scorer_team: Team) -> void:
	var kicker := m.ctx.possession.last_kicker
	if kicker != null and kicker.team == scorer_team:
		var ways: Array = Config.get_value("animation", "celebrations", ["celebrate"])
		m._celebration = GoalCelebration.new(m.ctx, kicker, str(ways[(_goals.size() + absi(hash(kicker.display_name))) % ways.size()]))
		if m._human != null:
			m._human.controlled.set_selected(false)
		m._show.begin(m._celebration, m._camera, m.ctx.court, m._hud.corner_buttons())
		m._message_left = float(Config.get_value("celebration", "message_seconds", 2.0))
		if m._replay != null:
			m._replay.goal(kicker)
	var goal_x := scorer_team.target_goal_x(m.ctx.court)
	var colors: Array[Color] = [scorer_team.color, scorer_team.keeper_color, Color.WHITE]
	m._effects.confetti(Vector3(goal_x, 0.0, 0.0), colors)
	m._camera.shake(_anim("goal_shake_strength", 0.35), _anim("goal_shake_seconds", 0.5))
	var elapsed := MatchSetup.get_match_seconds() - m.flow.time_left
	var seconds := int(elapsed)
	_goals.append({
		"team": scorer_team.index,
		"scorer": kicker.display_name if kicker != null else "?",
		"own_goal": kicker != null and kicker.team != scorer_team,
		"time": "%d:%02d" % [seconds / 60, seconds % 60],
	})


func _build_result(m: MatchScene) -> Dictionary:
	var stats := m.ctx.stats
	return {
		"home_id": m.ctx.teams[0].data.id if m.ctx.teams[0].data != null else "",
		"away_id": m.ctx.teams[1].data.id if m.ctx.teams[1].data != null else "",
		"home_score": m.flow.scores[0],
		"away_score": m.flow.scores[1],
		"goals": _goals.duplicate(),
		"stats": {
			"shots": [stats.shots[0], stats.shots[1]],
			"saves": [stats.saves[0], stats.saves[1]],
			"passes_completed": [stats.passes_completed[0], stats.passes_completed[1]],
			"balls_won": [stats.balls_won[0], stats.balls_won[1]],
			"fouls": [stats.fouls[0], stats.fouls[1]],
			"possession": [stats.possession_percent(0), stats.possession_percent(1)],
		},
	}


func _anim(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
