extends Node
## Autoload "FrameRate": applies the frame-rate settings from data/config/performance.json, and tells
## the players' bodies whether the phone keeps up (full_motion).
## Phase 8 will add the automatic fallback to fallback_fps on slow phones here.

## True: every body moves on every picture. False: the phone is too slow for it, so the bodies' recorded
## movements are read less often (body.json model_pose_every).
var full_motion: bool = true

var _watching: bool = false
var _wait: float = 0.0
var _slow_time: float = 0.0


func _ready() -> void:
	Engine.max_fps = int(_n("target_fps", 60))
	Engine.physics_ticks_per_second = int(_n("physics_ticks_per_second", 60))


func _process(delta: float) -> void:
	if not _watching or not full_motion:
		return
	# Loading makes the first pictures slow: they do not count.
	_wait -= delta
	if _wait > 0.0:
		return
	_slow_time = _slow_time + delta if Engine.get_frames_per_second() < _n("full_motion_min_fps", 54) else 0.0
	if _slow_time > _n("full_motion_slow_seconds", 3.0):
		full_motion = false


## A match starts: full movement again, until the phone proves too slow for it.
func watch_match() -> void:
	full_motion = true
	_watching = true
	_slow_time = 0.0
	_wait = _n("full_motion_wait_seconds", 5.0)


func stop_watching() -> void:
	_watching = false


func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("performance", key, fallback))
