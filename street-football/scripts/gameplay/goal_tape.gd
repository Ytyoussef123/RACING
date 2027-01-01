class_name GoalTape
extends RefCounted
## The last seconds of the match as they were drawn (look only): where each man stood, how each of his joints was turned, and
## the ball. GoalReplay writes it while they play and shows it again after a goal: the same bodies in the same poses, nothing is
## played a second time. It only keeps numbers, always in the same places: about 3 MB, whatever the length of the match.
## The joints that carry only the skin (hips, knees, elbows, back, shoulders) are worked out again from the others.
## Times are seconds of play (GoalReplay.now).

## Pictures closer than this are one.
const TOGETHER := 0.004

## The ball, and the men.
var _ball: Ball
var _ball_when: PackedFloat32Array = []
var _ball_places: PackedVector3Array = []
var _ball_turns: Array[Quaternion] = []
var _ball_count: int = 0
var _ball_now: int = 0
var _tracks: Array[Track] = []
var _room: int


func _init(men: Array[Player], ball: Ball, seconds: float) -> void:
	_ball = ball
	_room = maxi(2, ceili(seconds * 60.0))
	_ball_when.resize(_room)
	_ball_places.resize(_room)
	_ball_turns.resize(_room)
	for p in men:
		_tracks.append(Track.new(p, _room))


## Nothing on it: they have just been put in their places, what was before does not go with what comes.
func cut() -> void:
	_ball_count = 0
	for track in _tracks:
		track.count = 0


## This picture, once every body of it is finished.
func write(at: float) -> void:
	if _ball_count == 0 or at - _ball_when[(_ball_count - 1) % _room] > TOGETHER:
		var i := _ball_count % _room
		_ball_when[i] = at
		_ball_places[i] = _ball.position
		_ball_turns[i] = _ball.turned()
		_ball_count += 1
	for track in _tracks:
		track.write(at)


## Every man has a body that can be shown again.
func whole() -> bool:
	return _ball_count > 1 and _tracks.all(func(t: Track) -> bool: return t.count > 1)


## The oldest moment it still has.
func begins() -> float:
	return _ball_when[maxi(0, _ball_count - _room) % _room] if _ball_count > 0 else INF


func ends() -> float:
	return _ball_when[(_ball_count - 1) % _room] if _ball_count > 0 else -INF


func ball_at(at: float) -> Vector3:
	var k := _look_up(_ball_when, _ball_count, at)
	return _ball_places[k % _room].lerp(_ball_places[mini(k + 1, _ball_count - 1) % _room], _share(_ball_when, _ball_count, k, at))


## Where that man was (flat).
func man_at(p: Player, at: float) -> Vector3:
	for track in _tracks:
		if track.man == p:
			return track.place_at(at)
	return p.position


func men() -> Array[Player]:
	var all: Array[Player] = []
	for track in _tracks:
		all.append(track.man)
	return all


## Draws that moment again. Later and later moments, or any moment after rewind().
func show(at: float, delta: float) -> void:
	_ball_now = _find(_ball_when, _ball_count, _ball_now, at)
	var next := mini(_ball_now + 1, _ball_count - 1)
	var from := _ball_places[_ball_now % _room]
	var to := _ball_places[next % _room]
	var share := _share(_ball_when, _ball_count, _ball_now, at)
	var speed := from.distance_to(to) / maxf(0.001, _ball_when[next % _room] - _ball_when[_ball_now % _room])
	_ball.show_again(from.lerp(to, share), _ball_turns[_ball_now % _room].slerp(_ball_turns[next % _room], share), speed)
	for track in _tracks:
		track.show(at, delta)


func rewind() -> void:
	_ball_now = _ball_count - 1
	for track in _tracks:
		track.now = track.count - 1


## The last number of `when` that is not later than `at`.
static func _look_up(when: PackedFloat32Array, count: int, at: float) -> int:
	var room := when.size()
	var low := maxi(0, count - room)
	var high := count - 1
	while low < high:
		var k := (low + high + 1) / 2
		if when[k % room] <= at:
			low = k
		else:
			high = k - 1
	return low


## The same, looked for from `near` on: the next picture is close to this one.
static func _find(when: PackedFloat32Array, count: int, near: int, at: float) -> int:
	var room := when.size()
	var first := maxi(0, count - room)
	var k := clampi(near, first, count - 1)
	while k > first and when[k % room] > at:
		k -= 1
	while k < count - 1 and when[(k + 1) % room] <= at:
		k += 1
	return k


## How far `at` is from number `k` to the next one (0..1).
static func _share(when: PackedFloat32Array, count: int, k: int, at: float) -> float:
	if k + 1 >= count:
		return 0.0
	var room := when.size()
	var from := when[k % room]
	return clampf((at - from) / maxf(0.0001, when[(k + 1) % room] - from), 0.0, 1.0)


## One man. A man out of the picture has his body worked out less often (Player.look._out_of_sight): his own moments, not those of
## the others, or he would go on by jerks when the replay looks at him from another side.
class Track:
	extends RefCounted
	var man: Player
	var count: int = 0
	var now: int = 0
	var _room: int
	var _model: ModelBody = null
	var _bones: PackedInt32Array = []
	var _when: PackedFloat32Array = []
	## x, z: where he stood; y: how his body was turned (radians).
	var _places: PackedVector3Array = []
	var _hips: PackedVector3Array = []
	## The turns of his joints, one moment after the other.
	var _turns: Array[Quaternion] = []

	func _init(p: Player, room: int) -> void:
		man = p
		_room = room
		_when.resize(room)
		_places.resize(room)
		_hips.resize(room)

	func write(at: float) -> void:
		var model := man.body_shown()
		if model == null:
			count = 0
			return
		if model != _model:
			# Somebody else has come on in his place.
			_model = model
			_bones = model.posed_bones()
			_turns.resize(_room * _bones.size())
			count = 0
		if count > 0 and (at - _when[(count - 1) % _room] <= GoalTape.TOGETHER or not man.look_is_new()):
			return
		var i := count % _room
		_when[i] = at
		_places[i] = man.look.drawn_at()
		_hips[i] = model.write_pose(_bones, _turns, i * _bones.size())
		count += 1

	func place_at(at: float) -> Vector3:
		var k := GoalTape._look_up(_when, count, at)
		var place := _places[k % _room].lerp(_places[mini(k + 1, count - 1) % _room], GoalTape._share(_when, count, k, at))
		return Vector3(place.x, 0.0, place.z)

	func show(at: float, delta: float) -> void:
		now = GoalTape._find(_when, count, now, at)
		var a := now % _room
		var b := mini(now + 1, count - 1) % _room
		var share := GoalTape._share(_when, count, now, at)
		var from := _places[a]
		var to := _places[b]
		var speed := Vector3(to.x - from.x, 0.0, to.z - from.z) / maxf(0.001, _when[b] - _when[a])
		man.look.show_again(Vector3(lerpf(from.x, to.x, share), 0.0, lerpf(from.z, to.z, share)), lerp_angle(from.y, to.y, share))
		_model.show_pose(delta, speed, _bones, _hips[a].lerp(_hips[b], share), _turns, a * _bones.size(), b * _bones.size(), share)
