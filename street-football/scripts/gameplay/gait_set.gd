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
## The list, read once: the speed, the stride and the phase of each row, whether it is played backward, and its clip for this man.
var _speeds: PackedFloat32Array = []
var _strides: PackedFloat32Array = []
var _phases: PackedFloat32Array = []
var _turned: Array[bool] = []
var _clips: Array[String] = []


## `who`: which man he is. A row of the list may have "others", the same way of going by other people: each man has his own.
func _init(list: String, who: int = 0) -> void:
	for row: Dictionary in ModelBody._cfg(list, []):
		_speeds.append(float(row.get("speed", 0.0)))
		_strides.append(float(row.get("stride", stride)))
		_phases.append(float(row.get("phase", 0.0)))
		_turned.append(bool(row.get("reversed", false)))
		var others: Array = row.get("others", [])
		var which := who % (others.size() + 1)
		_clips.append(str(row.get("clip", "")) if which == 0 else str(others[which - 1]))


## The two around `speed` (m/s). `size`: how long his strides are beside those of the recordings. `tired` (0..1): his knees come up less and his
## steps are shorter, as if he went slower.
func at_speed(speed: float, size: float, tired: float = 0.0) -> void:
	fast = ""
	share = 0.0
	if _clips.is_empty():
		return
	speed *= 1.0 - _tired_slower * tired
	var k := 0
	while k < _clips.size() - 2 and speed >= _speeds[k + 1]:
		k += 1
	stride = _strides[k]
	if speed >= _speeds[k] and _clips.size() > 1:
		fast = _clips[k + 1]
		_fast_from = _phases[k + 1]
		_fast_reversed = _turned[k + 1]
		share = clampf((speed - _speeds[k]) / maxf(0.01, _speeds[k + 1] - _speeds[k]), 0.0, 1.0)
		stride = lerpf(stride, _strides[k + 1], share)
	slow = _clips[k]
	_slow_from = _phases[k]
	_slow_reversed = _turned[k]
	stride *= size * (1.0 - _tired_shorter * tired)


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


var _tired_slower: float = float(ModelBody._cfg("tired_slower", 0.25))
var _tired_shorter: float = float(ModelBody._cfg("tired_shorter", 0.08))
