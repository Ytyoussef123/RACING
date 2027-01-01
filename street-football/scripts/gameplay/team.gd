class_name Team
extends RefCounted
## One side: its players, formation, colors, attack direction and AI tuning.

## 0 = home (the human side), 1 = away.
var index: int = 0
## +1 when the team attacks the goal at +x, -1 for the goal at -x.
var attack_sign: float = 1.0
var color: Color = Color.WHITE
var keeper_color: Color = Color.WHITE
var formation: FormationData
## The crew's data (name, colors...), or null for test teams.
var data: TeamData = null
var players: Array[Player] = []
var keeper: Player
var opponent: Team
var brain: TeamBrain
var tuning: AiTuning
## The last hard shots its players showed, newest at the end (look only: HardShot.choose varies them).
var hard_shots: Array[String] = []
## How many of its players have fallen in a duel (GetUp varies how they get up).
var falls: int = 0


func own_goal_x(court: CourtData) -> float:
	return -attack_sign * court.half_length


func target_goal_x(court: CourtData) -> float:
	return attack_sign * court.half_length


## 0 at our own goal line, 1 at the opponent's goal line.
func to_frac(x: float, court: CourtData) -> float:
	return (x * attack_sign + court.half_length) / court.length


func frac_to_x(frac: float, court: CourtData) -> float:
	return attack_sign * (frac * court.length - court.half_length)


func outfield() -> Array[Player]:
	var result: Array[Player] = []
	for p in players:
		if not p.is_keeper:
			result.append(p)
	return result


func closest_outfield_to(pos: Vector3, exclude: Player = null) -> Player:
	var best: Player = null
	var best_dist := INF
	for p in players:
		if p.is_keeper or p == exclude or p.is_down():
			continue
		var d := p.flat_distance_to(pos)
		if d < best_dist:
			best_dist = d
			best = p
	return best


func nearest_distance_to(pos: Vector3) -> float:
	var best := INF
	for p in players:
		best = minf(best, p.flat_distance_to(pos))
	return best


## Applies a new formation and puts every player in the slot that suits him. Who is in goal stays there.
func set_formation(new_formation: FormationData) -> void:
	formation = new_formation
	assign_slots()


## Places players in the formation slots and gives them their roles and stats: where the person put them
## (My Crew in the formation it was arranged for), otherwise where each is strongest (SlotAssigner).
## Players without a profile keep their order.
func assign_slots() -> void:
	var profiles: Array[PlayerProfile] = []
	for p in players:
		if p.profile == null:
			profiles.clear()
			break
		profiles.append(p.profile)
	var order: Array[int] = []
	if profiles.size() == players.size() and not _chosen_places():
		order = SlotAssigner.assign(profiles, formation, players.find(keeper))
	else:
		for i in range(players.size()):
			order.append(i)
	keeper = null
	for slot in range(order.size()):
		var p := players[order[slot]]
		p.slot_index = slot
		p.is_keeper = formation.role(slot) == "GK"
		if p.profile != null and p.display_name.is_empty():
			p.wears.apply_profile(p.profile, formation.role(slot), p.number)
		else:
			p.set_role(formation.role(slot))
		if p.is_keeper:
			keeper = p


## Their order in the team is then the order of the places, also after replacements; not if somebody
## else is in goal by now, because who is in goal stays there.
func _chosen_places() -> bool:
	return data != null and data.placed_for == formation.id and (keeper == null or players.find(keeper) == 0)


func display_name() -> String:
	return data.name if data != null else "Team %d" % (index + 1)


func short_name() -> String:
	return data.short_name if data != null else "T%d" % (index + 1)
