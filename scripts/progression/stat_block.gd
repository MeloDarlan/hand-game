class_name StatBlock
extends RefCounted

## Buckets de modificadores compartilhados por TowerStats e PlayerStats.
## A ordem de aplicação é determinística: flat -> percentual aditivo -> multiplicativo.

var _flat: Dictionary[int, float] = {}
var _percent: Dictionary[int, float] = {}
var _mult: Dictionary[int, float] = {}


func add_effect(effect: UpgradeEffect) -> void:
	if effect == null:
		return

	var stat := int(effect.stat)
	match effect.mode:
		UpgradeEffect.Mode.FLAT:
			_flat[stat] = float(_flat.get(stat, 0.0)) + effect.value
		UpgradeEffect.Mode.ADD_PERCENT:
			_percent[stat] = float(_percent.get(stat, 0.0)) + effect.value
		UpgradeEffect.Mode.MULTIPLY:
			_mult[stat] = float(_mult.get(stat, 1.0)) * effect.value


func value(stat: int, base: float) -> float:
	var result: float = base + float(_flat.get(stat, 0.0))
	result *= 1.0 + float(_percent.get(stat, 0.0))
	result *= float(_mult.get(stat, 1.0))
	return result


func copy_modifiers_from(other: StatBlock) -> void:
	if other == null:
		return
	_flat = other._flat.duplicate()
	_percent = other._percent.duplicate()
	_mult = other._mult.duplicate()
