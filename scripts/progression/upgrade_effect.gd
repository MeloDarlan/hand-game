class_name UpgradeEffect
extends Resource

## Um modificador de upgrade. O alvo separa stats da torre de stats do jogador.

enum Target { TOWER, PLAYER }

enum Stat {
	DAMAGE,
	FIRE_RATE,
	RANGE,
	PROJECTILE_SPEED,
	CRIT_CHANCE,
	CRIT_DAMAGE,
	SLOW_FACTOR,
	SLOW_DURATION,
	FREEZE_CHANCE,
	FREEZE_DURATION,
	SHATTER_BONUS,
	PROJECTILE_COUNT,
	AURA_RADIUS,
	AURA_SLOW,
	LASER_PIERCE,
	LASER_CHAIN,
	BURST_EVERY,
	BURST_COUNT,
	BURST_INTERVAL,
	OVERCLOCK_THRESHOLD,
	OVERCLOCK_BONUS,
	KILL_CREDIT_MULT,
	WAVE_BONUS_MULT,
	MAX_LIVES,
	FLICK_STUN_MULT,
	FLICK_RADIUS_BONUS,
}

enum Mode { FLAT, ADD_PERCENT, MULTIPLY }

@export var target: Target = Target.TOWER
@export var stat: Stat = Stat.DAMAGE
@export var mode: Mode = Mode.FLAT
@export var value := 0.0
