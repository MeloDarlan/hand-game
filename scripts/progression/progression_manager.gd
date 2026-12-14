class_name ProgressionManager
extends Node

## Carrega a árvore, valida o catálogo, compra nós e recalcula stats por torre.

signal upgrade_purchased(id: StringName)
signal stats_changed(stats_by_id: Dictionary, player: PlayerStats)
signal towers_changed(unlocked_ids: Array)
signal catalog_loaded

enum UpgradeState { LOCKED, UNAFFORDABLE, AVAILABLE, PURCHASED }

const DEFAULT_TREE_PATH := "res://resources/upgrades/upgrade_tree.tres"
const DEFAULT_TOWER_PATHS := [
	"res://resources/towers/core_tower.tres",
	"res://resources/towers/eye_laser_tower.tres",
]

@export var tree: UpgradeTreeData
@export var tower_catalog: Array[TowerData] = []

var purchased: Array[StringName] = []
var tower_stats_by_id: Dictionary[StringName, TowerStats] = {}
var player_stats: PlayerStats
var unlocked_tower_ids: Array[StringName] = []

var _catalog: Dictionary[StringName, UpgradeData] = {}
var _purchased_lookup: Dictionary[StringName, bool] = {}
var _tower_catalog_by_id: Dictionary[StringName, TowerData] = {}


func _ready() -> void:
	if tree == null:
		tree = load(DEFAULT_TREE_PATH) as UpgradeTreeData
	if tower_catalog.is_empty():
		for path in DEFAULT_TOWER_PATHS:
			var data := load(path) as TowerData
			if data != null:
				tower_catalog.append(data)

	_validate_tower_catalog()
	_validate_catalog()
	_purchased_lookup.clear()
	purchased.clear()
	if tree != null and _catalog.has(tree.root_id):
		_purchased_lookup[tree.root_id] = true
		purchased.append(tree.root_id)
	recompute()
	catalog_loaded.emit()


func _validate_tower_catalog() -> void:
	_tower_catalog_by_id.clear()
	for data in tower_catalog:
		if data == null:
			continue
		if data.id == &"":
			push_error("ProgressionManager: TowerData sem ID.")
			continue
		if _tower_catalog_by_id.has(data.id):
			push_error("ProgressionManager: TowerData duplicada '%s'." % data.id)
			continue
		_tower_catalog_by_id[data.id] = data


func _validate_catalog() -> void:
	_catalog.clear()
	if tree == null:
		push_error("ProgressionManager: UpgradeTreeData não carregada.")
		return

	for node in tree.nodes:
		if node == null:
			continue
		if node.id == &"":
			push_error("ProgressionManager: upgrade sem ID.")
			continue
		if _catalog.has(node.id):
			push_error("ProgressionManager: ID duplicado '%s'." % node.id)
			continue
		_catalog[node.id] = node

	if not _catalog.has(tree.root_id):
		push_error("ProgressionManager: raiz '%s' não existe." % tree.root_id)

	for node in _catalog.values():
		for prerequisite in node.prerequisites:
			if not _catalog.has(prerequisite):
				push_error(
					"ProgressionManager: '%s' exige '%s', que não existe."
					% [node.id, prerequisite]
				)
		if node.target_tower != &"" and not _tower_catalog_by_id.has(node.target_tower):
			push_warning(
				"ProgressionManager: '%s' aponta para torre inexistente '%s'."
				% [node.id, node.target_tower]
			)
		if node.unlocks_tower != &"" and not _tower_catalog_by_id.has(node.unlocks_tower):
			push_warning(
				"ProgressionManager: '%s' desbloqueia torre inexistente '%s'."
				% [node.id, node.unlocks_tower]
			)

	if _catalog.has(tree.root_id):
		_assert_acyclic(tree.root_id, {}, {})


func _assert_acyclic(
	node_id: StringName,
	visiting: Dictionary[StringName, bool],
	visited: Dictionary[StringName, bool]
) -> void:
	if visited.has(node_id):
		return
	if visiting.has(node_id):
		push_error("ProgressionManager: ciclo detectado em '%s'." % node_id)
		return
	visiting[node_id] = true
	var node: UpgradeData = _catalog.get(node_id)
	if node != null:
		for prerequisite in node.prerequisites:
			_assert_acyclic(prerequisite, visiting, visited)
	visiting.erase(node_id)
	visited[node_id] = true


func recompute() -> void:
	var unlocked_lookup: Dictionary[StringName, bool] = {}
	for data in tower_catalog:
		if data != null and data.default_unlocked:
			unlocked_lookup[data.id] = true

	if tree != null:
		for node in tree.nodes:
			if node == null or not _purchased_lookup.has(node.id):
				continue
			if node.unlocks_tower != &"" and _tower_catalog_by_id.has(node.unlocks_tower):
				unlocked_lookup[node.unlocks_tower] = true

	unlocked_tower_ids.clear()
	tower_stats_by_id.clear()
	for data in tower_catalog:
		if data == null or not unlocked_lookup.has(data.id):
			continue
		unlocked_tower_ids.append(data.id)
		var stats := TowerStats.new()
		stats.setup_from_data(data)
		tower_stats_by_id[data.id] = stats

	player_stats = PlayerStats.new()

	if tree != null:
		for node in tree.nodes:
			if node == null or not _purchased_lookup.has(node.id):
				continue
			var target: TowerStats = tower_stats_by_id.get(node.target_tower)
			for effect in node.effects:
				if effect == null:
					continue
				if effect.target == UpgradeEffect.Target.PLAYER:
					player_stats.add_effect(effect)
				elif target != null:
					target.add_effect(effect)
			if target != null:
				for ability in node.grants:
					target.abilities[ability] = true

	stats_changed.emit(tower_stats_by_id, player_stats)
	towers_changed.emit(unlocked_tower_ids.duplicate())


func get_upgrade(id: StringName) -> UpgradeData:
	return _catalog.get(id)


func get_catalog() -> Dictionary[StringName, UpgradeData]:
	return _catalog


func get_tower_data(id: StringName) -> TowerData:
	return _tower_catalog_by_id.get(id)


func get_tower_stats(id: StringName) -> TowerStats:
	return tower_stats_by_id.get(id)


func get_unlocked_tower_ids() -> Array[StringName]:
	return unlocked_tower_ids.duplicate()


func is_tower_unlocked(id: StringName) -> bool:
	return tower_stats_by_id.has(id)


func get_state(id: StringName, credits: int) -> UpgradeState:
	if _purchased_lookup.has(id):
		return UpgradeState.PURCHASED
	var node: UpgradeData = _catalog.get(id)
	if node == null:
		return UpgradeState.LOCKED
	for prerequisite in node.prerequisites:
		if not _purchased_lookup.has(prerequisite):
			return UpgradeState.LOCKED
	if credits >= node.cost:
		return UpgradeState.AVAILABLE
	return UpgradeState.UNAFFORDABLE


func can_buy(id: StringName, credits: int) -> bool:
	return get_state(id, credits) == UpgradeState.AVAILABLE


func buy(id: StringName, run_state: RunState) -> bool:
	if run_state == null:
		return false
	var node: UpgradeData = _catalog.get(id)
	if node == null or _purchased_lookup.has(id):
		return false
	for prerequisite in node.prerequisites:
		if not _purchased_lookup.has(prerequisite):
			return false
	if not run_state.spend(node.cost):
		return false

	_purchased_lookup[id] = true
	if not purchased.has(id):
		purchased.append(id)
	recompute()
	upgrade_purchased.emit(id)
	return true


func preview_tower(id: StringName, tower_id: StringName = &"core") -> TowerStats:
	var current := get_tower_stats(tower_id)
	if current == null:
		return null
	var preview := current.clone()
	var node: UpgradeData = _catalog.get(id)
	if node != null and not _purchased_lookup.has(id) and node.target_tower == tower_id:
		for effect in node.effects:
			if effect != null and effect.target == UpgradeEffect.Target.TOWER:
				preview.add_effect(effect)
		for ability in node.grants:
			preview.abilities[ability] = true
	return preview


func preview_player(id: StringName) -> PlayerStats:
	var preview := player_stats.clone() if player_stats != null else PlayerStats.new()
	var node: UpgradeData = _catalog.get(id)
	if node != null and not _purchased_lookup.has(id):
		for effect in node.effects:
			if effect != null and effect.target == UpgradeEffect.Target.PLAYER:
				preview.add_effect(effect)
	return preview


func is_purchased(id: StringName) -> bool:
	return _purchased_lookup.has(id)


func to_save() -> Array[StringName]:
	return purchased.duplicate()


func from_save(saved_ids: Array) -> void:
	_purchased_lookup.clear()
	purchased.clear()
	for value in saved_ids:
		var id := StringName(value)
		if _catalog.has(id) and not _purchased_lookup.has(id):
			_purchased_lookup[id] = true
			purchased.append(id)
	if tree != null and _catalog.has(tree.root_id) and not _purchased_lookup.has(tree.root_id):
		_purchased_lookup[tree.root_id] = true
		purchased.append(tree.root_id)
	recompute()
