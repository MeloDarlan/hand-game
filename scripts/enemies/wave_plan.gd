class_name WavePlan
extends RefCounted

## Plano de spawn montado pelo WaveDirector. Não muta EnemyData.

class Spawn:
	var enemy_data: EnemyData
	var time := 0.0
	var health_multiplier := 1.0
	var speed_multiplier := 1.0
	var reward_multiplier := 1.0
	var visual_scale := 1.0
	var tint := Color.WHITE
	var is_elite := false
	var is_boss := false

var wave_number := 1
var bonus_credits := 0
var spawns: Array[Spawn] = []


func add_spawn(spawn: Spawn) -> void:
	if spawn != null and spawn.enemy_data != null:
		spawns.append(spawn)
