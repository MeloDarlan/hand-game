class_name WaveDirector
extends Node

## Ondas híbridas: autorais no começo, procedurais e infinitas depois.
## Não conhece créditos nem HUD; emite recompensas cruas.

signal wave_started(index: int)
signal wave_cleared(index: int, bonus: int)
signal enemy_killed(raw_reward: int)
signal enemy_leaked(base_damage: int)

const DEFAULT_SCALING_PATH := "res://resources/waves/wave_scaling.tres"
const DEFAULT_RUNNER_PATH := "res://resources/enemies/runner.tres"
const DEFAULT_BRUTE_PATH := "res://resources/enemies/brute.tres"
const AUTHORED_PATHS := [
	"res://resources/waves/wave_01.tres",
	"res://resources/waves/wave_02.tres",
	"res://resources/waves/wave_03.tres",
	"res://resources/waves/wave_04.tres",
	"res://resources/waves/wave_05.tres",
]

@export var scaling: WaveScalingData
@export var runner_data: EnemyData
@export var brute_data: EnemyData

var _next_index := 0
var _current_index := 0
var _current_plan: WavePlan
var _queue: Array = []
var _clock := 0.0
var _running := false
var _alive := 0

@onready var _board: Board = %Board
@onready var _enemies_root: Node3D = %Enemies


func _ready() -> void:
	if scaling == null:
		scaling = load(DEFAULT_SCALING_PATH) as WaveScalingData
	if runner_data == null:
		runner_data = load(DEFAULT_RUNNER_PATH) as EnemyData
	if brute_data == null:
		brute_data = load(DEFAULT_BRUTE_PATH) as EnemyData
	if scaling != null and scaling.authored_waves.is_empty():
		for path in AUTHORED_PATHS:
			var wave := load(path) as WaveData
			if wave != null:
				scaling.authored_waves.append(wave)
	set_process(false)


func _process(delta: float) -> void:
	_clock += delta

	while not _queue.is_empty() and float(_queue[0].time) <= _clock:
		var entry: WavePlan.Spawn = _queue.pop_front()
		_spawn(entry)

	_check_clear()


func start_next_wave() -> void:
	if _running:
		return
	var plan := _build_plan(_next_index)
	if plan == null or plan.spawns.is_empty():
		push_warning("WaveDirector: plano vazio para a onda %d." % (_next_index + 1))
		return

	_current_index = _next_index
	_current_plan = plan
	_queue = plan.spawns.duplicate()
	_clock = 0.0
	_alive = 0
	_running = true
	set_process(true)
	wave_started.emit(_current_index)


func abort_wave() -> void:
	_running = false
	_queue.clear()
	set_process(false)


func clear_active_enemies() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		node.queue_free()
	_alive = 0
	_queue.clear()
	_running = false
	set_process(false)


func get_wave_number() -> int:
	var index := _current_index if _running else _next_index
	return index + 1


func get_next_wave_index() -> int:
	return _next_index


func set_next_wave_index(index: int) -> void:
	_next_index = maxi(index, 0)
	_current_index = _next_index
	_running = false
	_queue.clear()
	set_process(false)


func has_next_wave() -> bool:
	return true


func is_running() -> bool:
	return _running


func get_wave_preview() -> String:
	var plan := _build_plan(_next_index)
	if plan == null:
		return ""
	var runners := 0
	var brutes := 0
	for spawn in plan.spawns:
		if spawn.enemy_data == runner_data:
			runners += 1
		else:
			brutes += 1
	var parts: Array[String] = []
	if runners > 0:
		parts.append("%d corredores" % runners)
	if brutes > 0:
		parts.append("1 bruto" if brutes == 1 else "%d brutos" % brutes)
	return " + ".join(parts)


func _build_plan(index: int) -> WavePlan:
	if scaling == null:
		return null
	if index < scaling.authored_waves.size():
		return _build_authored_plan(index)
	return _build_procedural_plan(index)


func _build_authored_plan(index: int) -> WavePlan:
	var wave := scaling.authored_waves[index] as WaveData
	if wave == null:
		return null
	var plan := WavePlan.new()
	plan.wave_number = index + 1
	plan.bonus_credits = wave.bonus_credits
	if plan.bonus_credits <= 0:
		plan.bonus_credits = _bonus_for_wave(plan.wave_number)

	var time := 0.0
	for group_resource in wave.groups:
		var group := group_resource as WaveGroup
		if group == null or group.enemy_data == null:
			continue
		time += group.start_delay
		for _i in group.count:
			var spawn := WavePlan.Spawn.new()
			spawn.enemy_data = group.enemy_data
			spawn.time = time
			plan.add_spawn(spawn)
			time += group.spawn_interval
	return plan


func _build_procedural_plan(index: int) -> WavePlan:
	if runner_data == null or brute_data == null:
		return null

	var start := maxi(scaling.procedural_start_index, 0)
	var t := maxi(index - start, 0)
	var wave_number := index + 1
	var plan := WavePlan.new()
	plan.wave_number = wave_number
	plan.bonus_credits = _bonus_for_wave(wave_number)

	var runner_count := mini(
		roundi(scaling.base_runner_count + scaling.runner_count_growth * t),
		scaling.max_runner_count
	)
	var brute_count := mini(
		roundi(scaling.base_brute_count + scaling.brute_count_growth * t),
		scaling.max_brute_count
	)
	var health_multiplier := pow(scaling.health_growth, t)
	var speed_multiplier := minf(1.0 + (scaling.speed_growth - 1.0) * t, scaling.max_speed_multiplier)
	var reward_multiplier := pow(scaling.reward_growth, t)
	var spawn_interval := maxf(
		scaling.spawn_interval_base - scaling.spawn_interval_step * t,
		scaling.min_spawn_interval
	)

	var time := 0.0
	for _i in runner_count:
		var spawn := WavePlan.Spawn.new()
		spawn.enemy_data = runner_data
		spawn.time = time
		spawn.health_multiplier = health_multiplier
		spawn.speed_multiplier = speed_multiplier
		spawn.reward_multiplier = reward_multiplier
		plan.add_spawn(spawn)
		time += spawn_interval

	time = scaling.brute_start_delay
	for _i in brute_count:
		var spawn := WavePlan.Spawn.new()
		spawn.enemy_data = brute_data
		spawn.time = time
		spawn.health_multiplier = health_multiplier
		spawn.speed_multiplier = speed_multiplier
		spawn.reward_multiplier = reward_multiplier
		plan.add_spawn(spawn)
		time += maxf(spawn_interval * 1.5, 0.6)

	if scaling.elite_every > 0 and wave_number % scaling.elite_every == 0:
		var elite := WavePlan.Spawn.new()
		elite.enemy_data = brute_data
		elite.time = time + 1.0
		elite.health_multiplier = health_multiplier * 3.0
		elite.speed_multiplier = speed_multiplier * 1.1
		elite.reward_multiplier = reward_multiplier * 2.0
		elite.visual_scale = 1.22
		elite.tint = Color(1.0, 0.78, 0.25)
		elite.is_elite = true
		plan.add_spawn(elite)

	if scaling.boss_every > 0 and wave_number % scaling.boss_every == 0:
		var boss := WavePlan.Spawn.new()
		boss.enemy_data = brute_data
		boss.time = time + 2.5
		boss.health_multiplier = health_multiplier * 9.0
		boss.speed_multiplier = speed_multiplier * 0.85
		boss.reward_multiplier = reward_multiplier * 5.0
		boss.visual_scale = 1.55
		boss.tint = Color(1.0, 0.32, 0.32)
		boss.is_boss = true
		plan.add_spawn(boss)

	return plan


func _bonus_for_wave(wave_number: int) -> int:
	if scaling == null:
		return 30
	return roundi(scaling.bonus_base + scaling.bonus_per_wave * (wave_number - 1))


func _spawn(entry: WavePlan.Spawn) -> void:
	if entry == null or entry.enemy_data == null:
		return
	var enemy := Enemy.new()
	_enemies_root.add_child(enemy)
	enemy.setup(
		entry.enemy_data,
		_board.get_path_world_points(),
		entry.health_multiplier,
		entry.speed_multiplier,
		entry.reward_multiplier,
		entry.visual_scale,
		entry.tint
	)
	enemy.died.connect(_on_enemy_died)
	enemy.leaked.connect(_on_enemy_leaked)
	_alive += 1


func _on_enemy_died(enemy: Enemy) -> void:
	_alive = maxi(_alive - 1, 0)
	enemy_killed.emit(enemy.reward_credits)
	_check_clear()


func _on_enemy_leaked(enemy: Enemy) -> void:
	_alive = maxi(_alive - 1, 0)
	var damage := enemy.data.base_damage if enemy.data != null else 1
	enemy_leaked.emit(damage)
	_check_clear()


func _check_clear() -> void:
	if not _running:
		return
	if not _queue.is_empty() or _alive > 0:
		return

	_running = false
	set_process(false)
	var cleared_index := _current_index
	var bonus := _current_plan.bonus_credits if _current_plan != null else 0
	_next_index = cleared_index + 1
	wave_cleared.emit(cleared_index, bonus)
