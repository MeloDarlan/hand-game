class_name PlayerStats
extends StatBlock

## Stats globais da run: economia, vidas e o peteleco da mão.

const BASE_MAX_LIVES := 10


var max_lives: int:
	get:
		return maxi(roundi(value(UpgradeEffect.Stat.MAX_LIVES, float(BASE_MAX_LIVES))), 1)

var kill_credit_multiplier: float:
	get:
		return maxf(value(UpgradeEffect.Stat.KILL_CREDIT_MULT, 1.0), 0.0)

var wave_bonus_multiplier: float:
	get:
		return maxf(value(UpgradeEffect.Stat.WAVE_BONUS_MULT, 1.0), 0.0)

var flick_stun_multiplier: float:
	get:
		return maxf(value(UpgradeEffect.Stat.FLICK_STUN_MULT, 1.0), 0.1)

var flick_radius_bonus: float:
	get:
		return maxf(value(UpgradeEffect.Stat.FLICK_RADIUS_BONUS, 0.0), 0.0)


func clone() -> PlayerStats:
	var copy := PlayerStats.new()
	copy.copy_modifiers_from(self)
	return copy
