extends "res://tests/balance_lab.gd"
var _seen: Dictionary = {}
func _ready() -> void:
	Config.get_section("performance")["out_of_sight_every"] = 1
	process_priority = 100
	super()
func _start_next() -> void:
	super()
	if _match == null or _over:
		return
	for p: Player in _match.ctx.all_players:
		if p._animator.model == null:
			p.use_model_body()
func _process(_delta: float) -> void:
	if _match == null or _over:
		return
	for p: Player in _match.ctx.all_players:
		var a: PlayerAnimator = p._animator
		if TurnBack.playing(a) and _seen.get(p) != a.started:
			_seen[p] = a.started
			var ball: BallPhysics = _match.ctx.ball
			var to := Vector3(ball.position.x - p.position.x, 0, ball.position.z - p.position.z)
			var back: TurnBack = a._driver._cut.back

			print("TB %s speed %.1f ball %.1f m ahead %.1f has %s side %s" % [a.clip, back._speed, to.length(), to.normalized().dot(back._way), a.has_ball, "mine" if _match.ctx.possession.last_touch_team == p.team.index else "theirs"])
