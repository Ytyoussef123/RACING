class_name StepAhead
extends RefCounted
## The next steps of the game in thought, for the last step of a pass (PassStep): nobody touches the ball, only the ground slows it,
## and he goes on as he is asked to go now. So he sets his feet to the ball where it will be; the ball does not roll to his foot.

## Where the ball and he will be (flat) after 0, 1, 2... steps of the game.
var ball: Array[Vector3] = []
var him: Array[Vector3] = []

## His motion run ahead (a copy, TouchPlan does the same).
static var _thought: PlayerMotion


static func look(player: Player, ctx: MatchContext, steps: int, delta: float) -> StepAhead:
	if _thought == null:
		_thought = PlayerMotion.new()
	_thought.copy_from(player.motion)
	var on := StepAhead.new()
	var twin := ctx.ball.copy()
	var his := ctx.possession.holder == player
	var place := Steering.flat(player.position)
	on.ball.append(Steering.flat(twin.position))
	on.him.append(place)
	for i in range(steps):
		if his:
			player.handling.dribbling.slows_down(twin, place, delta)
		twin.step(delta)
		player.steps.goes_on(_thought, Steering.flat(twin.position).distance_to(place), his, delta)
		place += Steering.flat(_thought.velocity) * delta
		on.ball.append(Steering.flat(twin.position))
		on.him.append(place)
	return on


## How many steps of the game `seconds` are, as KickSwing counts them.
static func steps(seconds: float, delta: float) -> int:
	return maxi(0, ceili(seconds / delta - 0.001))
