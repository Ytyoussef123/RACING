class_name Passage
extends RefCounted
## A recorded way from one way of going to another (look only): he sets off from standing, he stops. It is played by the meters he goes, not by
## the seconds: where the person had gone so far, he is in the same pose, so a foot on the ground stands still whatever his speed. A start
## counts the meters from where he stood, a stop those that are left. His stride (Stride) keeps step with a start, and a stop begins at the
## step he is in. Numbers: data/config/moves.json ("passages"); the recordings: tools/players/ground_moves.py. Going says when one begins,
## LayerLegs shows it.

const SET_OFF := "set_off"
const STOP := "halt"

## The one he is in ("": none), seen in a mirror, how much of it is shown, and how far he has gone in it (m).
var clip: String = ""
var mirror: bool = false
var weight: float = 0.0
var gone: float = 0.0
## Where he is in the recording (s).
var at: float = 0.0
var _setup: Dictionary = {}
var _meters: PackedFloat32Array = []
## Meters of his for one of the recording.
var _size: float = 1.0
var _stops: bool = false
## How fast he was when it began (m/s).
var _was_fast: float = 0.0

## Recording -> how far its hips have gone at each sixtieth of a second (m of its own skeleton).
static var _ways: Dictionary = {}


func playing() -> bool:
	return not clip.is_empty()


func stopping() -> bool:
	return playing() and _stops


## He sets off, `from` meters ago.
func begin(b: ModelBody, which: String, mirrored: bool, from: float = 0.0) -> void:
	if not _take(b, which):
		return
	mirror = mirrored
	_size *= _n("stretch", 1.0)
	gone = from
	at = _moment(gone / _size)


## He stops within `left` meters: with the steps that go on from the one he is in, a little longer or shorter if needed.
func begin_stop(b: ModelBody, which: String, left: float, speed: float) -> void:
	if not _take(b, which):
		return
	_stops = true
	_was_fast = speed
	var whole := _size
	var best := INF
	for other in [false, true]:
		for k in range(9):
			var stretch := lerpf(_n("stretch_least", 0.9), _n("stretch_most", 1.3), k / 8.0)
			var there := _moment(_end() - left / (whole * stretch))
			var off := absf(fposmod(_phase(there, other) - b.stride._phase + 0.5, 1.0) - 0.5) + 0.1 * absf(stretch - 1.0)
			if off < best:
				best = off
				mirror = other
				_size = whole * stretch
				at = there


## How much lower he goes on his legs as he brakes (m): the faster he was, the more his knees take. `brakes`: how hard he brakes now (0..1).
func sits(brakes: float) -> float:
	if not stopping():
		return 0.0
	return remap(clampf(_was_fast, _n("low_from", 3.0), _n("low_to", 6.5)), _n("low_from", 3.0), _n("low_to", 6.5), _n("low", 0.0), _n("low_most", 0.0)) * clampf(brakes, 0.0, 1.0) * weight


func _take(b: ModelBody, which: String) -> bool:
	if not b.recordings.has_clip(which):
		return false
	clip = which
	weight = 1.0
	gone = 0.0
	_stops = false
	_setup = (Config.get_value("moves", "passages", {}) as Dictionary).get(which, {})
	_size = b.recordings.size_for(b, which)
	_meters = _way_of(b, which)
	return true


## It is over, or something else begins (PoseCarry joins the two).
func forget() -> void:
	clip = ""
	weight = 0.0


## He goes on at `speed` (m/s) for `delta` seconds. `left`: how far he still goes before he stands (m), for a stop.
func advance(b: ModelBody, delta: float, speed: float, left: float = 0.0) -> void:
	if not playing():
		return
	gone += speed * delta
	var most := delta * _n("fastest", 9.0)
	if _stops:
		# Once he stands the last step goes on by itself.
		at = clampf(_moment(_end() - left / _size), at + delta * _n("slowest", 1.0), at + most)
	else:
		at = minf(_moment(gone / _size), at + most)
	var ends: Array = _setup.get("ends", [0.0, 1.0])
	var wanted := 1.0 - smoothstep(float(ends[0]), float(ends[1]), at)
	# Whole from its first picture on: PoseCarry joins it to what he did (Going._joins), a weight that grows as well moved his head twice.
	weight = wanted
	if at >= float(ends[1]):
		forget()
	elif not _stops and at < float(ends[0]):
		b.stride._phase = _phase(at, mirror)


## His stride at this moment of it: it lands when he does ("lands": the moments a foot, then the other one, comes down; "first": the left one
## does first, 1, or the right one, -1).
func _phase(moment: float, mirrored: bool) -> float:
	var lands: Array = _setup.get("lands", [])
	if lands.size() < 2:
		return 0.0
	var k := 0
	while k < lands.size() - 2 and moment >= float(lands[k + 1]):
		k += 1
	var steps := k + (moment - float(lands[k])) / maxf(0.01, float(lands[k + 1]) - float(lands[k]))
	return fposmod(_n("lands_at", 0.255) + 0.5 * steps + (0.5 if mirrored != (_n("first", 1.0) < 0.0) else 0.0), 1.0)


## When the person had gone that far (s).
func _moment(meters: float) -> float:
	var k := _meters.bsearch(meters)
	if k <= 0:
		return 0.0
	if k >= _meters.size():
		return float(_meters.size() - 1) / 60.0
	return (k - 1 + (meters - _meters[k - 1]) / maxf(0.0001, _meters[k] - _meters[k - 1])) / 60.0


## Where the person stands at the end of a stop (m).
func _end() -> float:
	return _meters[mini(_meters.size() - 1, int(_n("stands", 99.0) * 60.0))]


func _n(key: String, fallback: float) -> float:
	return float(_setup.get(key, fallback))


static func _way_of(b: ModelBody, which: String) -> PackedFloat32Array:
	var anim: Animation = b.recordings._clips[which]
	if not _ways.has(anim):
		var way: PackedFloat32Array = []
		for k in range(int(anim.length * 60.0) + 1):
			way.append(maxf(way[-1] + 0.0001 if k > 0 else 0.0, b._blender.hips_beside(anim, k / 60.0).y))
		_ways[anim] = way
	return _ways[anim]
