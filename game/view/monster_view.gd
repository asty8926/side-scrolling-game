class_name MonsterView
extends FighterView
## FighterView for a monster: glows red during its attack's wind-up (the
## telegraph); like every FighterView it disappears while dead. View only; never writes to the sim.

## Color the body pulses toward during the telegraph.
@export var telegraph_color: Color = Color(1.0, 0.15, 0.1)

var _telegraph: float = 0.0
var _dead: bool = false


## 0..1: how far into the current attack's wind-up (0 when not winding up).
func telegraph_amount() -> float:
	return _telegraph


func is_shown_dead() -> bool:
	return _dead


func _on_ticked(tick: int) -> void:
	super(tick)
	var fighters: Array[SimFighter] = driver.world.fighters
	if fighter_index < 0 or fighter_index >= fighters.size():
		return
	var fighter: SimFighter = fighters[fighter_index]
	_dead = fighter.is_dead()
	_telegraph = telegraph_of(driver.world, fighter)


## Wind-up progress of `fighter`'s current move (public for tests).
static func telegraph_of(world: SimWorld, fighter: SimFighter) -> float:
	var move: MoveData = SimCombat.current_move(world, fighter)
	if move == null or move.startup <= 0 or SimCombat.phase_at(move, fighter.move_tick) != SimCombat.Phase.STARTUP:
		return 0.0
	return clampf(float(fighter.move_tick + 1) / float(move.startup), 0.0, 1.0)


func _update_feel(delta: float) -> void:
	super(delta)
	if _body_material == null or _telegraph <= 0.0:
		return
	# Pulse faster as the scratch gets close.
	var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * (8.0 + 16.0 * _telegraph))
	var amount: float = clampf(_telegraph * (0.45 + 0.55 * pulse), 0.0, 1.0)
	_body_material.albedo_color = _body_material.albedo_color.lerp(telegraph_color, amount)
	_body_material.emission_enabled = true
	_body_material.emission = telegraph_color * amount
	_body_material.emission_energy_multiplier = 1.2 * amount
