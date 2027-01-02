class_name SidePassGround
extends RefCounted
## One of the user's own passes on the ground (look only; which one and when: SidePass). In his files he stands upright over
## the foot beside the ball until his leg has come through. Walking or running the player goes on meanwhile: his body stays
## over that foot, a little behind where he runs, and catches up once the foot has left the ground. Carried on over a foot
## that stands he tipped to the front, and the user does not want that. Where it cannot be done (`fits`), today's pass plays.
## Numbers: data/config/animation.json (side_pass).

## Where he started his movement, so that the ball lies where his foot meets it (world, flat).
var start: Vector3 = Vector3.ZERO
## How many seconds after the ball his standing foot leaves the ground.
var leaves: float = 0.5
var fits: bool = true
## An expert plays it at a sprint too: his foot goes as fast as that needs, and stands as long as he takes to pass it (PassStep).
var sprints: bool = false
## So much farther in front (m) he holds his hips over that foot when he runs: with his chest up (KickShape, lean_run) the whole of him
## stays upright. The user: "the back you make it a little bit inclined to the front... You should not."
var hips_ahead: float = 0.0
## And so much higher (m), his knee straighter.
var hips_up: float = 0.0
## How fast he went as he struck the ball (m/s).
var _struck: float = 0.0


## `ball` and `body`: where the ball and he will be at the strike (flat); `speed`: how he goes (flat).
func plan(ball: Vector3, body: Vector3, speed: Vector3, way: Vector3, across: float, side: float, size: float) -> void:
	var faces := SidePass.yaw(way, across, side)
	var pace := speed.length()
	_struck = pace
	start = ball - SidePass.place("ball", across, side, faces, size)
	var need := start + SidePass.hips(across, 0.0, side, faces, size) - body
	# Farther than his body can go in so short a time: all of him stands so much farther from the ball, his leg reaches for it.
	var goes := need.limit_length(_two("carry_most", moves(pace)))
	start += (goes - need) * moves(pace)
	leaves = SidePass._n("stand_most", 0.5)
	if pace > 0.05:
		leaves = clampf((goes.dot(speed / pace) + SidePass._n("behind_him", 0.42)) / pace, 0.0, leaves)
	fits = moves(pace) <= 0.0 or need.distance_to(goes) <= SidePass._n("leg_reaches", 0.2) and leaves >= stands_least(pace) \
		and need.dot(speed.normalized()) >= -SidePass._n("goes_back", 0.12)


## How many seconds after the ball that foot stands at least, and how fast (m/s) it may have to go to be there.
func stands_least(pace: float) -> float:
	var least := SidePass._n("stand_least", 0.1)
	return minf(least, SidePass._n("sprint_passes", 0.36) / maxf(0.1, pace)) if sprints else least


func steps_most(pace: float) -> float:
	return SidePass._n("foot_most", 7.5) + (maxf(0.0, pace - SidePass._n("sprint_from", 2.5)) * SidePass._n("sprint_foot", 2.2) if sprints else 0.0)


## Who brakes right after his pass goes on out of it as he began: his body does not jump back over that foot.
func pace(now: float) -> float:
	return maxf(now, _struck)


## The place of his standing foot (world, flat).
func stand(way: Vector3, across: float, side: float, size: float) -> Vector3:
	return start + SidePass.place("stand", across, side, SidePass.yaw(way, across, side), size)


## How far his hips are from where the game has him, `since` seconds after the ball (below 0: before). `place`: where the game has him,
## before the ball where it will have him then.
func shift(place: Vector3, speed: Vector3, since: float, way: Vector3, across: float, side: float, size: float) -> Vector3:
	var from := start - place
	var faces := SidePass.yaw(way, across, side)
	var hips := SidePass.hips(across, since, side, faces, size)
	hips += (Vector3(sin(faces), 0.0, cos(faces)) * hips_ahead + Vector3.UP * hips_up) * moves(pace(speed.length())) * smoothstep(-0.15, 0.0, since)
	# Standing, he goes back to where he started at the end of the movement, as in the file.
	var stays := from * (1.0 - smoothstep(0.45, 0.9, since)) + hips
	var runs := (from + hips) * (1.0 - smoothstep(leaves, leaves + SidePass._n("catch_up", 0.45), since))
	var goes := moves(pace(speed.length()))
	return stays.lerp(runs, goes).limit_length(_two("carry_farthest", goes))


## 0 standing, 1 walking or running on.
static func moves(pace: float) -> float:
	return smoothstep(SidePass._n("goes_from", 0.3), SidePass._n("goes_all", 1.0), pace)


static func _two(key: String, share: float) -> float:
	var ends: Array = (Config.get_value("animation", "side_pass", {}) as Dictionary)[key]
	return lerpf(float(ends[0]), float(ends[1]), share)
