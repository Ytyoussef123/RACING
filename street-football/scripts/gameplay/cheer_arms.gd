class_name CheerArms
extends RefCounted
## What a player's hands do after a goal (look only): he claps, or puts his hand on the scorer's
## shoulder. The arms wide open and the arms up are coded poses (PlayerAnimator._open_arms).
## LimbPlacer brings the hands there. Numbers: data/config/animation.json (clap_*, pat_*, cheer_*).

var _clap: float = 0.0
var _pat: float = 0.0
var _clock: float = 0.0
var _side: float = 1.0


## `place`, `way`: where the body is and how it is turned.
func update(delta: float, a: PlayerAnimator, limbs: LimbPlacer, place: Vector3, way: Basis) -> void:
	_clock += delta
	var free := a.action.is_empty() and not a.holding
	var rate := delta * _n("clap_blend_rate", 4.0)
	_clap = move_toward(_clap, 1.0 if a.gesture == "clap" and free else 0.0, rate)
	_pat = move_toward(_pat, 1.0 if a.gesture == "pat" and free else 0.0, rate)
	limbs.hands_gap = -1.0
	limbs.touch_weight = 0.0
	var ahead := Vector3(way.z.x, 0.0, way.z.z).normalized()
	if _clap > 0.0:
		# His own rhythm (beat), and the hands stay apart longer than together.
		var beat := absf(sin((_clock + a.beat * 0.37) * PI * (_n("clap_rate", 3.1) + fposmod(a.beat, 3.0) * 0.25)))
		limbs.hands_goal = place + Vector3.UP * _n("clap_height", 1.28) + ahead * _n("clap_ahead", 0.36)
		limbs.hands_gap = lerpf(_n("clap_closed", 0.035), _n("clap_open", 0.17), beat)
		limbs.hands_weight = smoothstep(0.0, 1.0, _clap)
	if _pat > 0.0:
		if _pat < 0.1:
			var to := a.gesture_at - place
			_side = 1.0 if to.z * ahead.x - to.x * ahead.z >= 0.0 else -1.0
		limbs.touch_side = _side
		limbs.touch_goal = a.gesture_at + Vector3.UP * (_n("pat_height", 0.06) + _n("pat_lift", 0.09) * maxf(0.0, sin(_clock * TAU * _n("pat_rate", 1.6))))
		limbs.touch_weight = smoothstep(0.0, 1.0, _pat)
	if a.gesture == "up" and free:
		# Little bounces on his legs.
		limbs.crouch += _n("cheer_up_bounce", 0.05) * a.cheer * absf(sin(_clock * PI * _n("cheer_up_rate", 1.7)))


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
