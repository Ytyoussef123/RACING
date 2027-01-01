class_name PlayerBody
extends RefCounted
## Who he is and what he wears: his name and numbers, his body, his kit (Player, BodyDress).

var _p: Player


func _init(who: Player) -> void:
	_p = who


## Gives this player an identity and the stats for his role.
func apply_profile(new_profile: PlayerProfile, new_role: String, shirt_number: int) -> void:
	_p.profile = new_profile
	_p.number = shirt_number
	_p.display_name = _p.profile.short_name
	_p.strength = _p.profile.attr("strength")
	_p.balance = _p.profile.attr("balance")
	_p.preferred_foot = _p.profile.preferred_foot
	_p.weak_foot = _p.profile.weak_foot
	_p.height = _p.profile.height_cm / 100.0
	_scale_body()
	_apply_look()
	_p.set_role(new_role)


## Somebody else takes his place during the match (MatchBench): same spot, same job, same ball.
## `human`: the newcomer's body.
func become(new_profile: PlayerProfile, shirt_number: int, human: String) -> void:
	_p.stun_timer = 0.0
	_p.slide_time = 0.0
	_p.tackle_pending = false
	_p.slide_wins = null
	_p.down_time = 0.0
	_p.roulette.cancel()
	_p.trick.cancel()
	_p.footing.reset()
	var worn := _p._animator.model
	_p._animator.model = null
	if worn != null:
		worn.take_off()
	apply_profile(new_profile, _p.role, shirt_number)
	if worn != null and not use_model_body(human):
		_p._rig_shown(true)
	_p._animator.reset()


## Dresses the player: shirt in the kit color, shorts, socks, number; keepers wear gloves.
## style: TeamData.kit_style() (without it: shorts and socks from the kit color).
func set_kit(kit_color: Color, style: Dictionary = {}) -> void:
	_p._rig.set_kit(kit_color, _p.is_keeper)
	if _p._animator.model == null:
		return
	if _p._animator.model.dress == null:
		_p._animator.model.set_kit(kit_color)
		return
	var kit := style if not style.is_empty() else {"shirt": kit_color, "trim": Color.WHITE,
		"shorts": kit_color.darkened(0.45), "socks": kit_color}
	_p._animator.model.dress.set_kit(kit, _p.number, _p.is_keeper)


## The body he wears: a man made by the user for the home team, else one for his skin tone.
func model_scene() -> String:
	if _p.profile == null:
		return ""
	var own := ""
	if _p.team != null and _p.team.index == 0:
		# In My Crew a player keeps his man in every formation. Another crew gives them by role,
		# each man once, and the others wear its kit.
		if _p.team.data != null and _p.team.data.id == SaveGame.MY_CREW_ID:
			own = BodyDress.crew_man(_p.profile.id)
		else:
			own = BodyDress.home_man(_p.role)
			var same := _p.team.players.filter(func(p: Player) -> bool: return BodyDress.home_man(p.role) == own)
			if not same.is_empty() and same[0] != _p:
				own = ""
	return own if not own.is_empty() else BodyDress.body_scene(_p.profile.id, _skin())


## Wears a skinned 3D human (ModelBody) instead of the coded body. False if it cannot load.
## `human`: the scene of the body, or his own (model_scene).
func use_model_body(human: String = "") -> bool:
	var model := ModelBody.new()
	if human.is_empty():
		human = model_scene()
	if not model.build(_p._body, float(Config.get_value("body", "reference_height", 1.75)), human, _first_step()):
		return false
	_p._rig_shown(false)
	_p._animator.model = model
	if _p.profile != null:
		_apply_look()
	return true


## Where in his stride he begins: another place for each man on the pitch (they do not run in step), the same one each time
## the same match is played.
func _first_step() -> float:
	var side := _p.team.index * _p.team.players.size() if _p.team != null else 0
	return fposmod((side + _p.slot_index) * float(Config.get_value("body", "first_step_apart", 0.37)), 1.0)


## The body is built for reference_height (data/config/body.json) and scaled to the player's height.
func _scale_body() -> void:
	_p._body.scale = Vector3.ONE * _p.height / float(Config.get_value("body", "reference_height", 1.75))


func _skin() -> Color:
	return _p.profile.look_color("skin", Color.html(str(Config.get_value("body", "default_skin", "#c68a5e"))))


func _apply_look() -> void:
	var hair := _p.profile.look_color("hair", Color.html(str(Config.get_value("body", "default_hair", "#1e1610"))))
	var style := str(_p.profile.look.get("hair_style", "short"))
	var boots := PlayerRig.boot_color_for(_p.profile.id)
	_p._rig.set_look(_skin(), hair, style, boots)
	if _p._animator.model != null and _p._animator.model.dress != null:
		_p._animator.model.dress.set_look(_p.profile.id, _skin(), hair, style, boots)
		_p._animator.model.dress.set_build(_p.strength)
