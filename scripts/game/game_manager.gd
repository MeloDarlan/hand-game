class_name GameManager
extends Node

## Orquestra run, ondas, torre, árvore e save. Não calcula stats nem paga
## recompensas diretamente: delega para RunState/Progression/WaveDirector.

signal upgrade_tree_toggled(open: bool)

const DEBUG_CREDIT_GRANT := 100
const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"

var upgrade_tree_open := false
var _initialized := false
var _checkpoint_credits := 0
var _checkpoint_lives := 0
var _failed_wave_index := 0
var _pause_open := false
var _pause_pending_action := Callable()

@onready var _hud: GameHUD = %HUD
@onready var _waves: WaveDirector = %WaveDirector
@onready var _board: Board = %Board
@onready var _run_state: RunState = %RunState
@onready var _progression: ProgressionManager = %ProgressionManager
@onready var _build: BuildController = %BuildController
@onready var _hand: HandController = %HandPlayer
@onready var _flick: FlickController = %FlickController
@onready var _tree: UpgradeTreeOverlay = %UpgradeTreeOverlay
@onready var _outline: Node = %OcclusionOutline
@onready var _pause: PauseMenu = %PauseMenu

var state: RunState.State:
	get:
		return _run_state.state if _run_state != null else RunState.State.BUILD


func _ready() -> void:
	_hud.start_wave_pressed.connect(_try_start_wave)
	_hud.tree_pressed.connect(_toggle_tree)
	_hud.retry_pressed.connect(_retry_wave)
	_waves.wave_started.connect(_on_wave_started)
	_waves.wave_cleared.connect(_on_wave_cleared)
	_waves.enemy_killed.connect(_on_enemy_killed)
	_waves.enemy_leaked.connect(_on_enemy_leaked)
	_progression.stats_changed.connect(_on_stats_changed)
	_progression.towers_changed.connect(_on_towers_changed)
	_build.tower_placed.connect(_on_tower_placed)
	_build.hotbar_changed.connect(_on_hotbar_changed)
	_build.active_tower_changed.connect(_on_active_tower_changed)
	_build.drag_active_changed.connect(_hud.set_drag_active)
	_build.layout_changed.connect(_on_tower_layout_changed)
	_hud.hotbar_slot_pressed.connect(_on_hotbar_slot_pressed)
	_hud.hotbar_drag_started.connect(_on_hotbar_drag_started)
	_hud.drag_released.connect(_on_hotbar_drag_released)
	_hud.hotbar_store_requested.connect(_on_hotbar_store_requested)
	_run_state.credits_changed.connect(_hud.set_credits)
	_run_state.lives_changed.connect(_hud.set_lives)
	_run_state.wave_changed.connect(_hud.set_wave)
	_run_state.state_changed.connect(_on_state_changed)
	_tree.buy_requested.connect(_on_buy_requested)
	_tree.closed.connect(_on_tree_closed)
	_tree.pointer_pressed.connect(_hand.ui_press)
	_tree.pointer_released.connect(_hand.ui_release)
	_tree.closed.connect(_hand.ui_release)
	_pause.resume_requested.connect(_resume_from_pause)
	_pause.retry_requested.connect(_retry_from_pause)
	_pause.menu_requested.connect(_menu_from_pause)
	_pause.closed.connect(_on_pause_closed)

	# Os managers irmãos ainda podem não ter rodado _ready (a ordem dos nós é
	# sequencial). Adia a carga para depois de todo o scene tree estar pronto.
	call_deferred("_initialize_run")


func _initialize_run() -> void:
	if not is_inside_tree():
		return
	if _outline != null and _outline.has_method("get_ui_mask_material"):
		_hud.set_ui_mask_material(_outline.get_ui_mask_material())
	_tree.setup(_progression, _run_state, _build)
	_load_or_new()
	_initialized = true
	_refresh()
	if _build.get_tower_cell(&"core") == BuildController.INVALID_CELL:
		_hud.show_wave_toast("Posicione a torre com a mão. [U] abre a árvore de upgrades.")


func _load_or_new() -> void:
	var data := SaveManager.load_run()
	if data.is_empty():
		_run_state.reset_new_run()
		_progression.from_save([])
		_waves.set_next_wave_index(0)
		_build.start_with_saved_towers([])
		_checkpoint_credits = _run_state.credits
		_checkpoint_lives = _run_state.lives
		return

	_run_state.from_save(data)
	_progression.from_save(data.get("purchased", []))
	var wave_index := maxi(int(data.get("wave_index", 0)), 0)
	_waves.set_next_wave_index(wave_index)
	_run_state.set_wave_index(wave_index, false)
	_checkpoint_credits = _run_state.credits
	_checkpoint_lives = _run_state.lives
	_build.start_with_saved_towers(_saved_towers_from_data(data))


func _saved_towers_from_data(data: Dictionary) -> Array:
	var towers = data.get("towers", [])
	if towers is Array and not towers.is_empty():
		return towers
	# Migração do save antigo, que guardava uma única torre principal.
	var cell := _cell_from_save(data.get("tower_cell"))
	if cell != BuildController.INVALID_CELL:
		return [{"id": "core", "cell": [cell.x, cell.y]}]
	return []


func _cell_from_save(value) -> Vector2i:
	if value is Array and value.size() >= 2:
		return Vector2i(int(value[0]), int(value[1]))
	return BuildController.INVALID_CELL


func _refresh() -> void:
	_board.rotation_enabled = _run_state.state == RunState.State.BUILD and not upgrade_tree_open
	_hud.set_credits(_run_state.credits)
	_hud.set_lives(_run_state.lives, _run_state.max_lives)
	_hud.set_wave(_waves.get_wave_number())
	_hud.set_start_enabled(
		_run_state.state == RunState.State.BUILD and not upgrade_tree_open
	)
	_hud.set_tree_enabled(_run_state.state == RunState.State.BUILD)
	_hud.set_hotbar_enabled(_run_state.state == RunState.State.BUILD and not upgrade_tree_open)
	_refresh_summary()


func _refresh_summary() -> void:
	var tower_id := _build.get_active_tower_id()
	if tower_id == &"":
		var unlocked := _progression.get_unlocked_tower_ids()
		if not unlocked.is_empty():
			tower_id = unlocked[0]
	var data := _progression.get_tower_data(tower_id)
	var stats := _progression.get_tower_stats(tower_id)
	if data != null and stats != null:
		_hud.set_build_summary(data.display_name, stats, _progression.player_stats)


func _on_stats_changed(stats_by_id: Dictionary, player: PlayerStats) -> void:
	_run_state.set_max_lives(player.max_lives, _initialized)
	_build.apply_stats(stats_by_id)
	_flick.apply_player_stats(player)
	_refresh_summary()
	if upgrade_tree_open:
		_tree.refresh()


func _on_towers_changed(_unlocked_ids: Array) -> void:
	_hud.set_hotbar(_build.get_hotbar_entries())
	_hud.set_hotbar_holding(_build.has_pending_or_held())
	_refresh_summary()


func _on_hotbar_changed(entries: Array) -> void:
	_hud.set_hotbar(entries)
	_hud.set_hotbar_holding(_build.has_pending_or_held())


func _on_hotbar_store_requested() -> void:
	if _initialized:
		_build.store_held_tower()


func _on_active_tower_changed(_tower_id: StringName) -> void:
	_refresh_summary()


func _on_hotbar_slot_pressed(slot_index: int) -> void:
	if not _initialized:
		return
	_build.select_hotbar_slot(slot_index)


func _on_hotbar_drag_started(slot_index: int) -> void:
	if not _initialized:
		return
	_build.begin_drag_from_slot(slot_index)


func _on_hotbar_drag_released(slot_index: int, screen_position: Vector2) -> void:
	if not _initialized:
		return
	_build.finish_drag(slot_index, screen_position)


func _on_tower_placed(_cell: Vector2i) -> void:
	if _initialized:
		_save_checkpoint()


func _on_tower_layout_changed() -> void:
	if _initialized:
		_save_checkpoint()


func _on_state_changed(_state: RunState.State) -> void:
	if _state != RunState.State.BUILD and upgrade_tree_open:
		_set_tree_open(false)
	_refresh()


func _try_start_wave() -> void:
	if not _initialized:
		return
	if _run_state.state != RunState.State.BUILD or upgrade_tree_open:
		return
	if not _waves.has_next_wave():
		return
	if not _build.has_placed_tower():
		_hud.show_wave_toast("Posicione ao menos uma torre antes de iniciar a onda.")
		return
	if _build.has_pending_or_held() or _hand.is_catching():
		_build.cancel_placement()
	_progression.recompute()
	_build.apply_stats(_progression.tower_stats_by_id)
	_waves.start_next_wave()


func _on_wave_started(index: int) -> void:
	_run_state.set_wave_index(index)
	_run_state.set_state(RunState.State.WAVE)
	_checkpoint_credits = _run_state.credits
	_checkpoint_lives = _run_state.lives
	_refresh()
	_save_checkpoint()


func _on_wave_cleared(index: int, bonus: int) -> void:
	if _run_state.state == RunState.State.GAME_OVER:
		return

	var total_bonus := roundi(float(bonus) * _progression.player_stats.wave_bonus_multiplier)
	_run_state.add_credits(total_bonus)
	_run_state.set_state(RunState.State.BUILD)
	_run_state.set_wave_index(_waves.get_next_wave_index(), false)
	_hud.show_wave_toast(
		"Onda %d limpa  •  +%s créditos  •  U para a árvore" % [
			index + 1,
			NumberFormat.credits(total_bonus),
		]
	)
	if (index + 1) % 5 == 0 and has_node("/root/AudioManager"):
		AudioManager.play_sfx("level_complete", 0.75)
	_save_checkpoint()
	_refresh()


func _on_enemy_killed(raw_reward: int) -> void:
	if _run_state.state == RunState.State.GAME_OVER:
		return
	var reward := roundi(float(raw_reward) * _progression.player_stats.kill_credit_multiplier)
	_run_state.add_credits(reward)
	_run_state.total_kills += 1


func _on_enemy_leaked(base_damage: int) -> void:
	if _run_state.state == RunState.State.GAME_OVER:
		return
	_run_state.set_lives(_run_state.lives - base_damage)
	if _run_state.lives <= 0:
		_game_over()


func _game_over() -> void:
	_failed_wave_index = _run_state.wave_index
	_run_state.set_state(RunState.State.GAME_OVER)
	_waves.abort_wave()
	_clear_combat()
	_hud.show_game_over(_run_state.wave_index + 1, _run_state.highest_wave)
	_save_checkpoint()
	_refresh()


func _retry_wave() -> void:
	if not _initialized:
		return
	if _run_state.state != RunState.State.GAME_OVER:
		return
	_restart_wave_from_checkpoint(_failed_wave_index)
	_hud.hide_game_over()


## Repete uma onda a partir do checkpoint do início dela. Mantém upgrades e
## torres; restaura créditos do checkpoint e vidas cheias.
func _restart_wave_from_checkpoint(index: int) -> void:
	var wave_index := maxi(index, 0)
	# A onda repetida vem do RunState (fonte única), não do contador interno do
	# WaveDirector: assim o retry não perde a onda nem reinicializa a run.
	_waves.set_next_wave_index(wave_index)
	_run_state.set_wave_index(wave_index, false)
	_progression.recompute()
	_run_state.set_credits(_checkpoint_credits)
	_run_state.set_lives(_run_state.max_lives)
	_run_state.set_state(RunState.State.BUILD)
	_waves.abort_wave()
	_clear_combat()
	if not _build.has_pending_or_held() and _build.get_tower_cell(&"core") == BuildController.INVALID_CELL:
		_build.select_tower(&"core")
	_save_checkpoint()
	_refresh()


func _restart_current_wave() -> void:
	_restart_wave_from_checkpoint(_run_state.wave_index)


func _open_pause() -> bool:
	if not _initialized or _pause_open:
		return false
	if _run_state.state == RunState.State.GAME_OVER:
		return false
	if upgrade_tree_open:
		return false
	# Com torre na mão ou CATCH em andamento, deixa o BuildController cancelar
	# a colocação primeiro; não abre a pausa no mesmo Esc.
	if _build.has_pending_or_held() or _hand.is_catching():
		return false
	_flick.cancel_charge()
	_hand.ui_release()
	_pause_open = true
	_pause.set_retry_enabled(_run_state.state == RunState.State.WAVE)
	_hand.set_cursor_visible(true)
	get_tree().paused = true
	_pause.open()
	return true


func _resume_from_pause() -> void:
	if not _pause_open:
		return
	_pause_pending_action = Callable()
	_pause.close()


func _retry_from_pause() -> void:
	if not _pause_open:
		return
	if _run_state.state != RunState.State.WAVE:
		return
	_pause_pending_action = _restart_current_wave
	_pause.close()


func _menu_from_pause() -> void:
	if not _pause_open:
		return
	_pause_pending_action = _go_to_main_menu
	_pause.close()


func _on_pause_closed() -> void:
	if not _pause_open:
		return
	_pause_open = false
	get_tree().paused = false
	_hand.set_cursor_visible(false)
	var action := _pause_pending_action
	_pause_pending_action = Callable()
	_refresh()
	if action.is_valid():
		action.call()


func _go_to_main_menu() -> void:
	if _initialized:
		_save_checkpoint()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _clear_combat() -> void:
	_waves.clear_active_enemies()
	var projectiles := get_tree().get_first_node_in_group("projectiles")
	if projectiles != null:
		for child in projectiles.get_children():
			child.queue_free()
	for beam in get_tree().get_nodes_in_group("laser_beams"):
		beam.queue_free()


func _toggle_tree() -> void:
	if not _initialized:
		return
	if upgrade_tree_open:
		_set_tree_open(false)
	elif _run_state.state == RunState.State.BUILD:
		_set_tree_open(true)


func _set_tree_open(open: bool) -> void:
	if open == upgrade_tree_open:
		return
	if open:
		if _run_state.state != RunState.State.BUILD:
			return
		_hand.cancel_flick_charge()
		_hand.set_interaction_enabled(false)
		_flick.set_enabled(false)
		_build.set_ui_suppressed(true)
		_board.rotation_enabled = false
		_hud.visible = false
		_tree.open()
	else:
		_tree.hide_overlay()
		_hand.ui_release()
		_hud.visible = true
		_hand.set_interaction_enabled(true)
		_flick.set_enabled(true)
		_build.set_ui_suppressed(false)
		_board.rotation_enabled = _run_state.state == RunState.State.BUILD
	upgrade_tree_open = open
	upgrade_tree_toggled.emit(open)
	_refresh()


func _on_tree_closed() -> void:
	if upgrade_tree_open:
		_set_tree_open(false)


func _on_buy_requested(id: StringName) -> void:
	if not _initialized:
		return
	if _run_state.state != RunState.State.BUILD:
		return
	if _progression.buy(id, _run_state):
		_tree.refresh()
		_save_checkpoint()
		_refresh()
	else:
		_tree.show_error("Créditos insuficientes ou pré-requisito bloqueado.")


func _save_checkpoint() -> void:
	var purchased: Array[String] = []
	for id in _progression.to_save():
		purchased.append(String(id))
	var saved_credits := _run_state.credits
	var saved_lives := _run_state.lives
	if _run_state.state == RunState.State.WAVE:
		saved_credits = _checkpoint_credits
		saved_lives = _checkpoint_lives
	elif _run_state.state == RunState.State.GAME_OVER:
		saved_credits = _checkpoint_credits
		saved_lives = _run_state.max_lives
	var data := {
		"credits": saved_credits,
		"lives": saved_lives,
		"max_lives": _run_state.max_lives,
		"wave_index": _run_state.wave_index,
		"highest_wave": _run_state.highest_wave,
		"total_kills": _run_state.total_kills,
		"total_credits_earned": _run_state.total_credits_earned,
		"purchased": purchased,
		"towers": _build.get_towers_save_data(),
	}
	SaveManager.save_run(data)


func _unhandled_key_input(event: InputEvent) -> void:
	if not _initialized:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return

	if event.keycode == KEY_U or event.physical_keycode == KEY_U:
		_toggle_tree()
		get_viewport().set_input_as_handled()
		return

	if event.keycode == KEY_R or event.physical_keycode == KEY_R:
		if _run_state.state == RunState.State.GAME_OVER:
			get_viewport().set_input_as_handled()
			_retry_wave()
		return

	if (
		(event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE)
		and upgrade_tree_open
	):
		get_viewport().set_input_as_handled()
		_set_tree_open(false)
		return

	if event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE:
		if _open_pause():
			get_viewport().set_input_as_handled()
		return

	match event.keycode:
		KEY_SPACE:
			_try_start_wave()
			get_viewport().set_input_as_handled()
		KEY_F2:
			if OS.is_debug_build():
				_run_state.add_credits(DEBUG_CREDIT_GRANT)
				get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _initialized:
		if is_instance_valid(_run_state) and is_instance_valid(_progression):
			_save_checkpoint()


func _exit_tree() -> void:
	# Nunca deixa o próximo scene tree herdar a pausa.
	var tree := get_tree()
	if tree != null:
		tree.paused = false
