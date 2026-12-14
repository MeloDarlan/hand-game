class_name WaveScalingData
extends Resource

## Configura o loop híbrido: ondas autorais iniciais e escala procedural infinita.

@export_group("Autorais")
@export var authored_waves: Array[WaveData] = []
## Índice 0-based da primeira onda procedural. 5 = onda 6 em diante.
@export var procedural_start_index := 5

@export_group("Quantidade")
@export var base_runner_count := 10
@export var runner_count_growth := 1.5
@export var max_runner_count := 40
@export var base_brute_count := 1
@export var brute_count_growth := 0.5
@export var max_brute_count := 12
@export var brute_start_delay := 2.0

@export_group("Escala")
@export var health_growth := 1.12
@export var speed_growth := 1.015
@export var max_speed_multiplier := 1.6
@export var reward_growth := 1.08
@export var spawn_interval_base := 0.9
@export var spawn_interval_step := 0.02
@export var min_spawn_interval := 0.35
@export var bonus_base := 30
@export var bonus_per_wave := 15

@export_group("Marcos")
@export var elite_every := 5
@export var boss_every := 10
