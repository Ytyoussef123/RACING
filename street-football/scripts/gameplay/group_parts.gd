class_name GroupParts
extends RefCounted
## The recordings of a celebration of three, laid in one place: who plays which part (CelebrationGroup).


func _lay(g: CelebrationGroup, p: Player, other: Player, hold: Dictionary, t: float, weight: float, room: TogetherRoom) -> void:
	var mirrored := g._hand < 0.0
	var spot := TogetherHands.place_of(other, _other_side(hold["place"]) if mirrored else str(hold["place"]))
	var at: Vector3 = spot[0]
	var out: Vector3 = spot[1]
	var off := 0.0
	for pat: float in hold.get("pats", []):
		var u := (t - pat) / _n("group_pat_seconds", 0.24)
		if u > 0.0 and u < 1.0:
			off = _n("group_pat_height", 0.05) * sin(PI * u)
	if hold.has("rubs"):
		# Round and round on that place.
		var along := Vector3.UP.slide(out).normalized() if absf(out.y) < 0.95 else g._way.slide(out).normalized()
		var angle := t * TAU / float(hold["rubs"][1])
		at += (along * cos(angle) + out.cross(along) * sin(angle)) * float(hold["rubs"][0])
	var elbow := Vector3(hold["elbow"][0], hold["elbow"][1], hold["elbow"][2])
	# Not straight through him: over his shoulder, or out beside his ribs.
	var path := Vector3.ZERO
	if hold.has("path"):
		path = Vector3(hold["path"][0], hold["path"][1], hold["path"][2]) * sqrt(sin(PI * weight))
	if mirrored:
		elbow.x = -elbow.x
		path.x = -path.x
	TogetherHands.lay(p, _other_side(hold["hand"]) if mirrored else str(hold["hand"]), at, out, weight, elbow, off, room, path, g._men[p]["elbows"])


static func _other_side(name: String) -> String:
	return name.replace("left", "right") if name.contains("left") else name.replace("right", "left")


## He takes his part from where he is.
func _join(g: CelebrationGroup, p: Player, ago: float = 0.0) -> void:
	var man: Dictionary = g._men[p]
	man["in"] = true
	man["elbows"] = {}
	man["joined"] = g.time
	man["began"] = g.time - ago
	p.held = true
	_measure(g, p, man, 0.0)
	man["since"] = g.time - ago
	p.animate("celebrate_%s_%s" % [g._move, man["part"]], g._hand)


## How far he is from where his movement has him at `t`, and how much faster he goes: both fade away.
func _measure(g: CelebrationGroup, p: Player, man: Dictionary, t: float) -> void:
	man["since"] = g.time
	man["off"] = Steering.flat(p.position) - _place(g, p, t)
	man["drift"] = (Steering.flat(p.motion.velocity) - (_place(g, p, t + 0.02) - _place(g, p, t)) / 0.02).limit_length(_n("group_drift_most", 4.0))
	man["turn"] = wrapf(g._way.signed_angle_to(p.motion.facing, Vector3.UP) - _turn(g, p, t), -PI, PI)


## Where his movement has him `t` seconds after it began (flat, world).
func _place(g: CelebrationGroup, p: Player, t: float) -> Vector3:
	var row := _row(g, str(g._men[p]["part"]), t)
	var ahead := row.y
	if g._men[p]["part"] == "first" and float(g._setup.get("chests", 0.0)) > 0.0:
		# Two broad chests need more room than the two of the movement.
		var room := TogetherHands.depth(p) + TogetherHands.depth(g.scorer) - float(g._setup["chests"])
		ahead += room * smoothstep(0.2, 0.7, t)
	return g._from + Vector3.UP.cross(g._way) * g._hand * row.x + g._way * ahead


func _turn(g: CelebrationGroup, p: Player, t: float) -> float:
	return deg_to_rad(_row(g, str(g._men[p]["part"]), t).z) * g._hand


## [aside, ahead, turned] at that moment.
func _row(g: CelebrationGroup, part: String, t: float) -> Vector3:
	var track := _track(g, part)
	var rows: Array = track["root"]
	var at := clampf(t / float(track["every"]), 0.0, rows.size() - 1.0)
	var i := mini(int(at), rows.size() - 2)
	var a: Array = rows[i]
	var b: Array = rows[i + 1]
	return Vector3(a[0], a[1], a[2]).lerp(Vector3(b[0], b[1], b[2]), at - i)


func _track(g: CelebrationGroup, part: String) -> Dictionary:
	return Config.get_section("together")["%s_%s" % [g._move, part]]


static func _n(key: String, fallback: float) -> float:
	return float(Config.get_value("celebration", key, fallback))
