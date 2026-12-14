class_name BuildController
extends Node

## Posicionamento de múltiplas torres. Cada tipo tem no máximo uma instância.
## Torres guardadas não existem no tabuleiro; torres colocadas podem ser
## recolhidas pela hotbar ou pelo clique direto.

signal tower_placed(cell: Vector2i)
signal hotbar_changed(entries: Array)
signal active_tower_changed(tower_id: StringName)
signal drag_active_changed(active: bool)
signal layout_changed

const INVALID_CELL := Vector2i(-999, -999)
const HOTBAR_SLOTS := 4

@export var drop_edge_margin := 1.0

var _pieces: Dictionary[StringName, TowerPiece] = {}
var _active_id: StringName = &""
var _held: TowerPiece
var _pending_spawn: TowerPiece
var _origin_cell := INVALID_CELL
var _origin_slot := -1
var _hotbar_slots: Array[StringName] = []
var _hover_cell := INVALID_CELL
var _hover_valid := false
var _release_cell := INVALID_CELL
var _tower_grab_lock_state := false
var _ui_suppressed := false
var _drag_active := false
var _drop_slot := -1

@onready var _board: Board = %Board
@onready var _hand: HandController = %HandPlayer
@onready var _towers: Node3D = %Towers
@onready var _game: GameManager = %GameManager
@onready var _progression: ProgressionManager = %ProgressionManager


func _ready() -> void:
	for i in HOTBAR_SLOTS:
		_hotbar_slots.append(&"")
	_hand.grab_started.connect(_on_grab_started)
	_hand.grab_released.connect(_on_grab_released)
	_hand.grab_selector = _pick_tower_at_hand
	_hand.press_guard = _can_start_grab


func start_with_saved_towers(saved_towers: Array) -> void:
	if not _pieces.is_empty():
		return

	var saved_cells: Dictionary[StringName, Vector2i] = {}
	for entry in saved_towers:
		if not (entry is Dictionary):
			continue
		var id := StringName(entry.get("id", ""))
		var cell := _cell_from_value(entry.get("cell"))
		if id != &"" and cell != INVALID_CELL:
			saved_cells[id] = cell

	for id in _progression.get_unlocked_tower_ids():
		var saved_cell: Vector2i = saved_cells.get(id, INVALID_CELL)
		if saved_cell != INVALID_CELL and _board.is_buildable(saved_cell):
			_spawn_tower_at(id, saved_cell)

	# A torre principal sempre entra na mão se não tiver sido posicionada.
	if not _pieces.has(&"core") and _progression.is_tower_unlocked(&"core"):
		_spawn_tower_in_hand(&"core")

	_tower_grab_lock_state = _game.state != RunState.State.BUILD
	for piece in _pieces.values():
		piece.grab_locked = _tower_grab_lock_state
	_emit_hotbar()


func _cell_from_value(value) -> Vector2i:
	if value is Array and value.size() >= 2:
		return Vector2i(int(value[0]), int(value[1]))
	if value is Vector2i:
		return value
	return INVALID_CELL


func get_active_tower_id() -> StringName:
	return _active_id


func get_active_tower_data() -> TowerData:
	return _progression.get_tower_data(_active_id)


func get_active_tower_stats() -> TowerStats:
	return _progression.get_tower_stats(_active_id)


func get_tower_cell(id: StringName) -> Vector2i:
	var piece := _pieces.get(id) as TowerPiece
	return piece.cell if piece != null and piece.is_placed else INVALID_CELL


func has_placed_tower() -> bool:
	for id in _pieces:
		var piece := _pieces[id] as TowerPiece
		if piece != null and piece.is_placed:
			return true
	return false


func has_pending_or_held() -> bool:
	return _held != null or _pending_spawn != null


func is_dragging() -> bool:
	return _drag_active


func get_towers_save_data() -> Array:
	var result: Array = []
	for id in _pieces:
		var piece := _pieces[id] as TowerPiece
		if piece == null or not piece.is_placed:
			continue
		result.append({
			"id": String(id),
			"cell": [piece.cell.x, piece.cell.y],
		})
	return result


func get_hotbar_entries() -> Array:
	_sync_hotbar_slots()
	var entries: Array = []
	for i in HOTBAR_SLOTS:
		var id := _hotbar_slots[i]
		var data := _progression.get_tower_data(id) if id != &"" else null
		if id == &"" or data == null:
			entries.append({"id": "", "empty": true})
			continue
		entries.append({
			"id": String(id),
			"name": data.display_name,
			"state": "guardada",
			"active": id == _active_id,
			"color": data.color,
			"data": data,
		})
	return entries


## Sincroniza a atribuição livre dos slots: torres colocadas/na mão não
## ocupam slot; torres guardadas desbloqueadas preenchem as vagas restantes.
func _sync_hotbar_slots() -> void:
	var unlocked := _progression.get_unlocked_tower_ids()
	var unavailable: Dictionary[StringName, bool] = {}
	for id in _pieces:
		unavailable[id] = true
	var held_id := _current_hand_tower_id()

	var assigned: Dictionary[StringName, bool] = {}
	for i in HOTBAR_SLOTS:
		var id := _hotbar_slots[i]
		if id == &"":
			continue
		if (
			not _progression.is_tower_unlocked(id)
			or assigned.has(id)
			or unavailable.has(id)
			or id == held_id
		):
			_hotbar_slots[i] = &""
			continue
		assigned[id] = true

	for id in unlocked:
		if assigned.has(id) or unavailable.has(id) or id == held_id:
			continue
		var slot := _first_empty_hotbar_slot()
		if slot < 0:
			break
		_hotbar_slots[slot] = id
		assigned[id] = true


func _first_empty_hotbar_slot() -> int:
	for i in HOTBAR_SLOTS:
		if _hotbar_slots[i] == &"":
			return i
	return -1


func _current_hand_tower_id() -> StringName:
	if _held != null:
		return _held.get_tower_id()
	if _pending_spawn != null:
		return _pending_spawn.get_tower_id()
	return &""


func apply_stats(stats_by_id: Dictionary) -> void:
	for id in _pieces:
		var piece := _pieces[id] as TowerPiece
		var stats := stats_by_id.get(id) as TowerStats
		if piece != null and stats != null:
			piece.apply_stats(stats)


func set_ui_suppressed(value: bool) -> void:
	_ui_suppressed = value
	if value:
		_set_drag_active(false)
		_stop_preview()


## Atalho interno por ID. A hotbar em si trabalha com índices de slot.
func select_tower(id: StringName) -> void:
	if _ui_suppressed or _game.state != RunState.State.BUILD:
		return
	if not _progression.is_tower_unlocked(id):
		return
	_sync_hotbar_slots()
	var index := _hotbar_slots.find(id)
	if index >= 0:
		select_hotbar_slot(index)
		return
	var piece := _pieces.get(id) as TowerPiece
	if piece != null:
		return
	_spawn_tower_in_hand(id)


func select_hotbar_slot(index: int) -> void:
	if _ui_suppressed or _game.state != RunState.State.BUILD:
		return
	if index < 0 or index >= HOTBAR_SLOTS:
		return

	if _held != null or _pending_spawn != null:
		store_held_tower(index)
		return

	if _hand.is_catching():
		_hand.cancel_catch()

	var id := _hotbar_slots[index]
	if id == &"" or not _progression.is_tower_unlocked(id):
		return

	_hotbar_slots[index] = &""
	_spawn_tower_in_hand(id, index)


## Inicia o arraste diretamente de um slot da hotbar (press do mouse no slot).
## O slot é esvaziado e a torre passa para a mão; _origin_slot guarda o destino
## de retorno caso o drop não seja válido.
func begin_drag_from_slot(index: int) -> void:
	if _ui_suppressed or _game.state != RunState.State.BUILD:
		return
	if _drag_active or has_pending_or_held():
		return
	if index < 0 or index >= HOTBAR_SLOTS:
		return

	_sync_hotbar_slots()
	var id := _hotbar_slots[index]
	if id == &"" or not _progression.is_tower_unlocked(id):
		return
	if _progression.get_tower_data(id) == null or _progression.get_tower_stats(id) == null:
		return

	_hotbar_slots[index] = &""
	_drop_slot = -1
	_release_cell = INVALID_CELL
	_spawn_tower_in_hand(id, index)
	if _held != null or _pending_spawn != null:
		_set_drag_active(true)
	else:
		_hotbar_slots[index] = id
		_emit_hotbar()


## Chamado no release do mouse durante um arraste. O HUD informa o slot sob o
## cursor (-1 = nenhum); o restante (célula válida ou retorno) é resolvido no
## _on_grab_released.
func finish_drag(slot_index: int, screen_position: Vector2) -> void:
	if not _drag_active:
		return
	if _held == null and _pending_spawn == null:
		_set_drag_active(false)
		return
	_drop_slot = slot_index
	_hand.request_release(screen_position)


## Guarda a torre na mão no slot indicado. Se o slot tiver outra torre, ela vai
## para a mão. slot_index < 0 usa o primeiro slot vazio (clique nos vãos).
func store_held_tower(slot_index: int = -1) -> void:
	if _ui_suppressed or _game.state != RunState.State.BUILD:
		return

	if _held == null and _pending_spawn == null:
		if _hand.is_catching():
			_hand.cancel_catch()
		return

	var id := _current_hand_tower_id()
	if id == &"":
		return

	_sync_hotbar_slots()
	var target := slot_index
	if target < 0 or target >= HOTBAR_SLOTS:
		target = _first_empty_hotbar_slot()
	if target < 0:
		return

	for i in HOTBAR_SLOTS:
		if _hotbar_slots[i] == id:
			_hotbar_slots[i] = &""
	var displaced := _hotbar_slots[target]
	_hotbar_slots[target] = id
	_discard_hand_tower()

	if displaced != &"" and displaced != id:
		_spawn_tower_in_hand(displaced)
	else:
		active_tower_changed.emit(_active_id)
		_emit_hotbar()
	layout_changed.emit()


func _discard_hand_tower() -> void:
	if _pending_spawn != null:
		var pending := _pending_spawn
		_pending_spawn = null
		_hand.cancel_catch()
		_discard_new_piece(pending)
	elif _held != null:
		var held := _held
		_held = null
		_hand.cancel_grab()
		_discard_new_piece(held)

	_origin_cell = INVALID_CELL
	_origin_slot = -1
	_drop_slot = -1
	_active_id = &""
	_set_drag_active(false)
	_hand.release_guard = Callable()
	_stop_preview()


func _restore_piece_to_hotbar(piece: TowerPiece, preferred_slot: int) -> void:
	if piece == null:
		return
	var id := piece.get_tower_id()
	var target := preferred_slot
	if target < 0 or target >= HOTBAR_SLOTS or _hotbar_slots[target] != &"":
		target = _first_empty_hotbar_slot()
	if target >= 0:
		_hotbar_slots[target] = id
	_discard_new_piece(piece)


func cancel_placement() -> void:
	_drop_slot = -1
	_set_drag_active(false)
	if _pending_spawn != null:
		var pending := _pending_spawn
		_pending_spawn = null
		_hand.cancel_catch()
		_restore_piece_to_hotbar(pending, _origin_slot)
		_origin_slot = -1
		_active_id = &""
		_hand.release_guard = Callable()
		_stop_preview()
		active_tower_changed.emit(_active_id)
		_emit_hotbar()
		return

	if _held == null:
		_hand.cancel_catch()
		_hand.release_guard = Callable()
		_stop_preview()
		return

	var piece := _held
	_held = null
	_hand.cancel_grab()

	if _origin_cell != INVALID_CELL:
		piece.place(_origin_cell, _board.cell_to_world(_origin_cell))
		_board.register_tower(_origin_cell, piece)
		tower_placed.emit(_origin_cell)
	else:
		_restore_piece_to_hotbar(piece, _origin_slot)

	_origin_cell = INVALID_CELL
	_origin_slot = -1
	_active_id = &""
	_hand.release_guard = Callable()
	_stop_preview()
	active_tower_changed.emit(_active_id)
	_emit_hotbar()


func _process(_delta: float) -> void:
	_sync_tower_grab_locks()

	if _ui_suppressed or _game.state != RunState.State.BUILD:
		_board.hide_hand_preview()
		_board.hide_preview()
		return

	if _pending_spawn != null and not _hand.is_catching() and _hand.get_held_body() != _pending_spawn:
		var pending := _pending_spawn
		_pending_spawn = null
		_restore_piece_to_hotbar(pending, _origin_slot)
		_origin_slot = -1
		_active_id = &""
		active_tower_changed.emit(_active_id)
		_emit_hotbar()

	_update_hand_preview()

	if _held == null:
		return

	var cell := _board.world_to_cell(_hand.get_target_position())
	var valid := _board.is_buildable(cell)
	if cell == _hover_cell and valid == _hover_valid:
		return

	_hover_cell = cell
	_hover_valid = valid

	if not _board.is_in_bounds(cell):
		_board.hide_preview()
		return

	_board.show_highlight(cell, valid)
	_board.show_range(_board.cell_to_world(cell), _held.stats.attack_range if _held.stats != null else 3.0)


func _unhandled_input(event: InputEvent) -> void:
	if _ui_suppressed or _game.state != RunState.State.BUILD:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			cancel_placement()
			get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if _ui_suppressed or _game.state != RunState.State.BUILD:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		cancel_placement()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_1:
		_select_hotbar_index(0)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_2:
		_select_hotbar_index(1)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_3:
		_select_hotbar_index(2)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_4:
		_select_hotbar_index(3)
		get_viewport().set_input_as_handled()


func _select_hotbar_index(index: int) -> void:
	if index < 0 or index >= HOTBAR_SLOTS:
		return
	select_hotbar_slot(index)


func _can_release_held() -> bool:
	if _held == null:
		return true
	# O release nunca é bloqueado: o resultado (colocar, guardar ou voltar à
	# origem) é resolvido no _on_grab_released, permitindo o drag and drop.
	var target := _hand.get_target_position()
	_release_cell = _board.world_to_cell(target)
	return true


func _pick_tower_at_hand() -> Grabbable:
	if _ui_suppressed or _game.state != RunState.State.BUILD:
		return null
	var cell := _board.world_to_cell(_hand.get_cursor_board_position())
	if not _board.is_in_bounds(cell):
		return null
	var candidate := _board.get_tower(cell) as TowerPiece
	if candidate == null or candidate.is_held or candidate.grab_locked:
		return null
	if _pieces.get(candidate.get_tower_id()) != candidate:
		return null
	return candidate


## Fora do BUILD o clique não inicia CATCH nem grab. Sem isso, clicar/arrastar
## na WAVE só produzia animação e um snap desnecessário no release.
func _can_start_grab() -> bool:
	return not _ui_suppressed and _game.state == RunState.State.BUILD


func _sync_tower_grab_locks() -> void:
	var should_lock := _game.state != RunState.State.BUILD
	if should_lock and (_held != null or _pending_spawn != null or _hand.is_catching()):
		cancel_placement()
	if should_lock == _tower_grab_lock_state:
		return
	_tower_grab_lock_state = should_lock
	for id in _pieces:
		var piece := _pieces[id] as TowerPiece
		if piece != null and piece.is_placed:
			piece.grab_locked = should_lock


func _update_hand_preview() -> void:
	if _board == null or _hand == null:
		return
	# Só esconde o preview quando há torre na mão. Durante um CATCH com a mão
	# vazia (press no vazio) a célula/anel de pega continua visível.
	if _held != null or _pending_spawn != null:
		_board.hide_hand_preview()
		return
	var center := _hand.get_grab_region_position()
	var cell := _board.world_to_cell(center)
	if not _board.is_in_bounds(cell):
		_board.hide_hand_preview()
		return
	_board.show_hand_preview(cell, _hand.get_grab_radius())


func _on_grab_started(body: Grabbable) -> void:
	var piece := body as TowerPiece
	if piece == null:
		return

	var id := piece.get_tower_id()
	if piece == _pending_spawn:
		_pending_spawn = null
		_held = piece
		_origin_cell = INVALID_CELL
		_drop_slot = -1
		_release_cell = INVALID_CELL
		_active_id = id
		_hand.release_guard = _can_release_held
		piece.visible = true
		active_tower_changed.emit(_active_id)
		_emit_hotbar()
		return

	if not piece.is_placed:
		return

	if _held != null:
		cancel_placement()

	_held = piece
	_origin_cell = piece.cell
	_origin_slot = -1
	_drop_slot = -1
	_release_cell = INVALID_CELL
	_board.unregister_tower(piece.cell)
	piece.is_placed = false
	_hover_cell = INVALID_CELL
	_active_id = id
	_hand.release_guard = _can_release_held
	_set_drag_active(true)
	active_tower_changed.emit(_active_id)
	_emit_hotbar()


func _on_grab_released(body: Grabbable, _velocity: Vector3) -> void:
	if _held == null or body != _held:
		return

	var slot := _drop_slot
	_drop_slot = -1
	_set_drag_active(false)

	if slot >= 0:
		_release_cell = INVALID_CELL
		_store_held_in_slot(slot)
		return

	var cell := _release_cell
	_release_cell = INVALID_CELL
	if not _board.is_in_bounds(cell) or not _board.is_buildable(cell):
		_return_held()
		return

	_place_held(cell)


func _place_held(cell: Vector2i) -> void:
	var piece := _held
	if piece == null:
		return

	piece.place(cell, _board.cell_to_world(cell))
	_board.register_tower(cell, piece)
	_held = null
	_origin_cell = INVALID_CELL
	_origin_slot = -1
	_drop_slot = -1
	_hand.release_guard = Callable()
	_stop_preview()
	_hand.retract_after_place()
	tower_placed.emit(cell)
	active_tower_changed.emit(_active_id)
	_emit_hotbar()


func _return_held() -> void:
	if _held == null:
		return
	var piece := _held
	_held = null
	if _origin_cell != INVALID_CELL:
		piece.place(_origin_cell, _board.cell_to_world(_origin_cell))
		_board.register_tower(_origin_cell, piece)
		tower_placed.emit(_origin_cell)
	else:
		_restore_piece_to_hotbar(piece, _origin_slot)
	_origin_cell = INVALID_CELL
	_origin_slot = -1
	_drop_slot = -1
	_hand.release_guard = Callable()
	_stop_preview()
	_active_id = &""
	active_tower_changed.emit(_active_id)
	_emit_hotbar()
	layout_changed.emit()


## Guarda a torre arrastada em um slot da hotbar. Slot ocupado troca: a torre
## deslocada vai para a origem da arrastada (célula ou slot original).
func _store_held_in_slot(slot: int) -> void:
	if slot < 0 or slot >= HOTBAR_SLOTS:
		_return_held()
		return

	var piece := _held
	if piece == null:
		return

	_sync_hotbar_slots()
	var id := piece.get_tower_id()
	var displaced := _hotbar_slots[slot]
	if displaced == id or slot == _origin_slot:
		_return_held()
		return

	var origin_slot := _origin_slot
	var origin_cell := _origin_cell

	_hotbar_slots[slot] = id
	_held = null
	_origin_cell = INVALID_CELL
	_origin_slot = -1
	_drop_slot = -1
	_active_id = &""
	_hand.release_guard = Callable()
	_stop_preview()
	_discard_new_piece(piece)

	if displaced != &"":
		if origin_slot >= 0:
			_hotbar_slots[origin_slot] = displaced
		elif origin_cell != INVALID_CELL:
			_spawn_tower_at(displaced, origin_cell)
		else:
			var empty := _first_empty_hotbar_slot()
			if empty >= 0:
				_hotbar_slots[empty] = displaced

	active_tower_changed.emit(_active_id)
	_emit_hotbar()
	layout_changed.emit()


func _set_drag_active(value: bool) -> void:
	if _drag_active == value:
		return
	_drag_active = value
	drag_active_changed.emit(value)


func _stop_preview() -> void:
	_hover_cell = INVALID_CELL
	_hover_valid = false
	_board.hide_preview()


func _spawn_tower_in_hand(id: StringName, origin_slot: int = -1) -> void:
	var piece := _create_piece(id)
	if piece == null:
		return
	piece.visible = false
	_towers.add_child(piece)
	_pieces[id] = piece
	_pending_spawn = piece
	_origin_cell = INVALID_CELL
	_origin_slot = origin_slot
	_active_id = id
	_hand.grab_body(piece)
	active_tower_changed.emit(_active_id)
	_emit_hotbar()


func _spawn_tower_at(id: StringName, cell: Vector2i) -> void:
	var piece := _create_piece(id)
	if piece == null:
		return
	piece.visible = true
	_towers.add_child(piece)
	piece.place(cell, _board.cell_to_world(cell))
	_board.register_tower(cell, piece)
	_pieces[id] = piece
	piece.grab_locked = _game.state != RunState.State.BUILD
	tower_placed.emit(cell)
	_emit_hotbar()


func _create_piece(id: StringName) -> TowerPiece:
	var data := _progression.get_tower_data(id)
	var stats := _progression.get_tower_stats(id)
	if data == null or stats == null:
		push_warning("BuildController: torre '%s' sem dados/stats." % id)
		return null
	var piece := TowerPiece.new()
	piece.setup(data, stats)
	return piece


func _discard_new_piece(piece: TowerPiece) -> void:
	if piece == null:
		return
	var id := piece.get_tower_id()
	if _pieces.get(id) == piece:
		_pieces.erase(id)
	if is_instance_valid(piece):
		piece.queue_free()


func _emit_hotbar() -> void:
	hotbar_changed.emit(get_hotbar_entries())
