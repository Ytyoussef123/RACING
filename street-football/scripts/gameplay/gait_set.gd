class_name GaitSet
extends RefCounted
## The recorded ways of going in one direction (body.json: model_gaits ahead, model_side_gaits to the side, model_back_gaits backward), from
## the slowest to the fastest: at each speed he goes between the two around it, in step. Part of Stride.

## The slower one, the faster one ("": none), and how much of the faster one.
var slow: String = ""
var fast: String = ""
var share: float = 0.0
## How far he goes in one stride (m).
var stride: float = 2.1
## Where his stride begins in each of them ("phase" in the list: share of the stride).
var _slow_from: float = 0.0
var _fast_from: float = 0.0
## Played from its end to its beginning ("reversed"): a man who jogs forward, seen so, jogs backward.
var _slow_reversed: bool = false
var _fast_reversed: bool = false
var _all: Array


func _init(list: String) -> void:
	_all = ModelBody._cfg(list, [])


## The two around `speed` (m/s). `size`: how long his strides are beside those of the recordings.
func at_speed(speed: float, size: float) -> void:
	fast = ""
	share = 0.0
	if _all.is_empty():
		return
	var low: Dictionary = _all[0]
	stride = float(low.get("stride", stride))
	for i in range(1, _all.size()):
		if speed < float(low.get("speed", 0.0)):
			break
		var high: Dictionary = _all[i]
		fast = str(high.get("clip", ""))
		_fast_from = float(high.get("phase", 0.0))
		_fast_reversed = bool(high.get("reversed", false))
		share = clampf((speed - float(low.get("speed", 0.0))) / maxf(0.01, float(high.get("speed", 1.0)) - float(low.get("speed", 0.0))), 0.0, 1.0)
		stride = lerpf(float(low.get("stride", stride)), float(high.get("stride", stride)), share)
		if share < 1.0 or i == _all.size() - 1:
			break
		low = high
	slow = str(low.get("clip", ""))
	_slow_from = float(low.get("phase", 0.0))
	_slow_reversed = bool(low.get("reversed", false))
	stride *= size


## Shows them where his stride is (`phase`), with weight `w`.
func mix(b: ModelBody, phase: float, w: float, mirror: bool = false) -> void:
	if not b.recordings._clips.has(slow) or w <= 0.0:
		return
	# The faster one is written over the slower one: what the slower one shows is counted before that. With `w` for both, a man who set off kept
	# a quarter of a walk until the picture in which the next pair of gaits began, and his hips jumped 5 cm.
	var over := w * share if share > 0.01 and b.recordings._clips.has(fast) else 0.0
	if w > over:
		_one(b, slow, fposmod(phase + _slow_from, 1.0), _slow_reversed, (w - over) / (1.0 - over), mirror)
	if over > 0.0:
		_one(b, fast, fposmod(phase + _fast_from, 1.0), _fast_reversed, over, mirror)


func _one(b: ModelBody, clip: String, at: float, reversed: bool, w: float, mirror: bool) -> void:
	b.mixer._mix(b, clip, (1.0 - at if reversed else at) * (b.recordings._clips[clip] as Animation).length, w, mirror)
