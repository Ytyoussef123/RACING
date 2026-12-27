class_name ClipCleaner
extends RefCounted
## Makes a recorded movement flow between its pictures (30 a second), once, when it is read (look only):
##  - a picture that jumps away from its two neighbours (a camera reading an ankle wrong for a moment)
##    is brought back between them; the legs of a movement that is not a way of running (clean_whole) only
##    when they jump far (clean_leg_times), a kick keeps its whip;
##  - a movement that ends as it starts plays in a loop without a seam.
## Numbers: data/config/animation.json (clean_*).

const LEGS := ["UpLeg", "Leg"]


static func clean(anim: Animation, name: String) -> void:
	var loops := true
	for track in range(anim.get_track_count()):
		var kind := anim.track_get_type(track)
		if kind != Animation.TYPE_ROTATION_3D and kind != Animation.TYPE_POSITION_3D:
			continue
		var count := anim.track_get_key_count(track)
		if count > 2 and kind == Animation.TYPE_ROTATION_3D \
				and (anim.track_get_key_value(track, 0) as Quaternion).angle_to(anim.track_get_key_value(track, count - 1)) > 0.03:
			loops = false
	if loops:
		anim.loop_mode = Animation.LOOP_LINEAR
	var gait := _list("clean_whole").has(name)
	for track in range(anim.get_track_count()):
		if anim.track_get_type(track) != Animation.TYPE_ROTATION_3D or anim.track_get_path(track).get_subname_count() == 0:
			continue
		var bone := ModelLibrary.short(str(anim.track_get_path(track).get_subname(0)))
		var leg := LEGS.any(func(end: String) -> bool: return bone.ends_with(end))
		for time in range(int(_n("clean_times", 2))):
			_calm(anim, track, loops, _n("clean_leg_times", 3.0) if leg and not gait else 1.0)


## Each picture too far from the middle of its neighbours goes toward it, the more the farther it is.
static func _calm(anim: Animation, track: int, loops: bool, times: float) -> void:
	var count := anim.track_get_key_count(track)
	if count < 5:
		return
	var keys: Array[Quaternion] = []
	for i in range(count):
		keys.append(anim.track_get_key_value(track, i))
	# A movement read 60 times a second moves half as far between two pictures.
	times *= (anim.track_get_key_time(track, 2) - anim.track_get_key_time(track, 1)) * 30.0
	var from := deg_to_rad(_n("clean_from_degrees", 3.0) * times)
	var to := deg_to_rad(_n("clean_to_degrees", 10.0) * times)
	for i in range(count):
		if not loops and (i == 0 or i == count - 1):
			continue
		# In a loop the last picture is the first one.
		var before := keys[i - 1] if i > 0 else keys[count - 2]
		var after := keys[i + 1] if i < count - 1 else keys[1]
		var middle := before.slerp(after, 0.5)
		var part := smoothstep(from, to, keys[i].angle_to(middle)) * _n("clean_share", 0.66)
		if part > 0.0:
			anim.track_set_key_value(track, i, keys[i].slerp(middle, part))


static func _list(key: String) -> Array:
	return Config.get_value("animation", key, [])


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("animation", key, fallback))
