class_name TowerStats
extends StatBlock

## Snapshot imutável durante a WAVE. Recalculado pelo ProgressionManager em BUILD.

var base_damage := 20.0
var base_fire_interval := 1.0
var base_attack_range := 4.0
var base_projectile_speed := 12.0
var abilities: Dictionary[StringName, bool] = {}


func setup_from_data(data: TowerData) -> void:
	if data == null:
		return
	base_damage = data.base_damage
	base_fire_interval = data.base_fire_interval
	base_attack_range = data.base_attack_range
	base_projectile_speed = data.base_projectile_speed
	abilities.clear()
	for ability in data.base_abilities:
		abilities[ability] = true


var damage: float:
	get:
		return maxf(value(UpgradeEffect.Stat.DAMAGE, base_damage), 0.01)

var fire_rate: float:
	get:
		return maxf(value(UpgradeEffect.Stat.FIRE_RATE, 1.0 / maxf(base_fire_interval, 0.05)), 0.05)

var fire_interval: float:
	get:
		return 1.0 / fire_rate

var attack_range: float:
	get:
		return maxf(value(UpgradeEffect.Stat.RANGE, base_attack_range), 0.1)

var projectile_speed: float:
	get:
		return maxf(value(UpgradeEffect.Stat.PROJECTILE_SPEED, base_projectile_speed), 0.1)

var crit_chance: float:
	get:
		return clampf(value(UpgradeEffect.Stat.CRIT_CHANCE, 0.0), 0.0, 1.0)

var crit_multiplier: float:
	get:
		return maxf(value(UpgradeEffect.Stat.CRIT_DAMAGE, 1.5), 1.0)

var slow_factor: float:
	get:
		return clampf(value(UpgradeEffect.Stat.SLOW_FACTOR, 0.0), 0.0, 0.9)

var slow_duration: float:
	get:
		return maxf(value(UpgradeEffect.Stat.SLOW_DURATION, 0.0), 0.0)

var freeze_chance: float:
	get:
		return clampf(value(UpgradeEffect.Stat.FREEZE_CHANCE, 0.0), 0.0, 1.0)

var freeze_duration: float:
	get:
		return maxf(value(UpgradeEffect.Stat.FREEZE_DURATION, 0.0), 0.0)

var shatter_bonus: float:
	get:
		return maxf(value(UpgradeEffect.Stat.SHATTER_BONUS, 0.0), 0.0)

var projectile_count: int:
	get:
		return maxi(roundi(value(UpgradeEffect.Stat.PROJECTILE_COUNT, 1.0)), 1)

var aura_radius: float:
	get:
		return maxf(value(UpgradeEffect.Stat.AURA_RADIUS, 0.0), 0.0)

var aura_slow: float:
	get:
		return clampf(value(UpgradeEffect.Stat.AURA_SLOW, 0.0), 0.0, 0.9)

var laser_pierce: int:
	get:
		return maxi(roundi(value(UpgradeEffect.Stat.LASER_PIERCE, 0.0)), 0)

var laser_chain: int:
	get:
		return maxi(roundi(value(UpgradeEffect.Stat.LASER_CHAIN, 0.0)), 0)

var burst_every: int:
	get:
		return maxi(roundi(value(UpgradeEffect.Stat.BURST_EVERY, 0.0)), 0)

var burst_count: int:
	get:
		return maxi(roundi(value(UpgradeEffect.Stat.BURST_COUNT, 3.0)), 1)

var burst_interval: float:
	get:
		return maxf(value(UpgradeEffect.Stat.BURST_INTERVAL, 0.08), 0.02)

var overclock_threshold: int:
	get:
		return maxi(roundi(value(UpgradeEffect.Stat.OVERCLOCK_THRESHOLD, 0.0)), 0)

var overclock_bonus: float:
	get:
		return maxf(value(UpgradeEffect.Stat.OVERCLOCK_BONUS, 0.0), 0.0)

var laser_enabled: bool:
	get:
		return abilities.get(&"laser", false)


func has_ability(ability: StringName) -> bool:
	return bool(abilities.get(ability, false))


func clone() -> TowerStats:
	var copy := TowerStats.new()
	copy.base_damage = base_damage
	copy.base_fire_interval = base_fire_interval
	copy.base_attack_range = base_attack_range
	copy.base_projectile_speed = base_projectile_speed
	copy.copy_modifiers_from(self)
	copy.abilities = abilities.duplicate()
	return copy
