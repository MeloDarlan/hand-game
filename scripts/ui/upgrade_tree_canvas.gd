class_name UpgradeTreeCanvas
extends Control

## Canvas customizado: posiciona os cards, calcula os caminhos e monta o
## trilho da raiz. O desenho das conexões fica no UpgradeConnector.

const CARD_SCENE := preload("res://scenes/ui/components/upgrade_card.tscn")
const CONNECTOR_SCENE := preload("res://scenes/ui/components/upgrade_connector.tscn")

const BOUNDS_HALF_WIDTH := 75.0
const BOUNDS_TOP := 50.0
## Centro do card + 50 px do frame + NAME_HEIGHT (nome em duas linhas).
const BOUNDS_BOTTOM := 112.0
const BUS_GAP := 60.0
## Abre espaço entre os tiers para a cabeça da seta caber abaixo do nome.
## 1.35 cobre a área de nome em duas linhas (NAME_HEIGHT = 62).
const VERTICAL_SPACING_SCALE := 1.35
## Com os nomes quebrados em duas linhas, as palavras cabem no espaçamento
## horizontal original.
const HORIZONTAL_SPACING_SCALE := 1.2
const CANVAS_PADDING := Vector2(40.0, 30.0)
const MIN_CANVAS_SIZE := Vector2(400.0, 400.0)

var _progression: ProgressionManager
var _run_state: RunState
var _overlay: UpgradeTreeOverlay

var _cards: Dictionary[StringName, UpgradeCard] = {}
var _connectors: Array[Dictionary] = []
var _bus: UpgradeConnector
var _content_bounds := Rect2()
var _selected_id: StringName = &""


func setup(
	progression: ProgressionManager,
	run_state: RunState,
	overlay: UpgradeTreeOverlay
) -> void:
	_progression = progression
	_run_state = run_state
	_overlay = overlay
	mouse_filter = Control.MOUSE_FILTER_PASS
	rebuild()


func rebuild() -> void:
	for child in get_children():
		child.queue_free()
	_cards.clear()
	_connectors.clear()
	_bus = null
	_content_bounds = Rect2()
	if _progression == null or _progression.tree == null:
		return

	var rects: Dictionary[StringName, Rect2] = {}
	for node in _progression.tree.nodes:
		if node == null:
			continue
		rects[node.id] = Rect2(
			_node_position(node) - UpgradeCard.FRAME_SIZE * 0.5,
			UpgradeCard.FRAME_SIZE
		)

	_content_bounds = _compute_bounds(rects)
	_create_connectors(rects)
	_create_cards()

	custom_minimum_size = Vector2(
		maxf(_content_bounds.end.x + CANVAS_PADDING.x, MIN_CANVAS_SIZE.x),
		maxf(_content_bounds.end.y + CANVAS_PADDING.y, MIN_CANVAS_SIZE.y)
	)
	size = custom_minimum_size
	refresh_states()
	set_selected(_selected_id)


func _node_position(node: UpgradeData) -> Vector2:
	return Vector2(
		node.tree_position.x * HORIZONTAL_SPACING_SCALE,
		node.tree_position.y * VERTICAL_SPACING_SCALE
	)


func refresh_states() -> void:
	if _progression == null or _run_state == null:
		return
	for id in _cards:
		var card: UpgradeCard = _cards[id]
		if card == null or not is_instance_valid(card):
			continue
		card.set_node_state(_progression.get_state(id, _run_state.credits))
	for entry in _connectors:
		var from: StringName = entry["from"]
		var connector: UpgradeConnector = entry["connector"]
		if connector == null or not is_instance_valid(connector):
			continue
		connector.set_active(_progression.is_purchased(from))
	if _bus != null and is_instance_valid(_bus):
		_bus.set_active(_progression.is_purchased(_progression.tree.root_id))


func set_selected(id: StringName) -> void:
	_selected_id = id
	for card_id in _cards:
		var card: UpgradeCard = _cards[card_id]
		if card == null or not is_instance_valid(card):
			continue
		card.set_selected(card_id == id)


func get_content_bounds() -> Rect2:
	return _content_bounds


## Centro do frame de um slot, no espaço do canvas.
func get_node_center(id: StringName) -> Vector2:
	if _progression == null:
		return _content_bounds.get_center()
	var node := _progression.get_upgrade(id)
	if node == null:
		return _content_bounds.get_center()
	return _node_position(node)


## Centro do primeiro slot da árvore (raiz), usado pelo botão "Centralizar".
func get_root_center() -> Vector2:
	if _progression == null or _progression.tree == null:
		return _content_bounds.get_center()
	return get_node_center(_progression.tree.root_id)


func _compute_bounds(rects: Dictionary[StringName, Rect2]) -> Rect2:
	var bounds := Rect2()
	var has_bounds := false
	for id in rects:
		var center := rects[id].get_center()
		var card_bounds := Rect2(
			center.x - BOUNDS_HALF_WIDTH,
			center.y - BOUNDS_TOP,
			BOUNDS_HALF_WIDTH * 2.0,
			BOUNDS_TOP + BOUNDS_BOTTOM
		)
		if has_bounds:
			bounds = bounds.merge(card_bounds)
		else:
			bounds = card_bounds
			has_bounds = true

	if _progression.tree != null and rects.has(_progression.tree.root_id):
		var root_rect: Rect2 = rects[_progression.tree.root_id]
		var bus_y := root_rect.end.y + UpgradeCard.NAME_HEIGHT + BUS_GAP
		bounds = bounds.merge(Rect2(bounds.position.x, bus_y - 20.0, bounds.size.x, 40.0))
	return bounds


func _end_below_name(path: PackedVector2Array) -> PackedVector2Array:
	if path.size() < 2:
		return path
	var last := path.size() - 1
	var enters_from_below := (
		absf(path[last].x - path[last - 1].x) <= 0.5
		and path[last].y < path[last - 1].y
	)
	if enters_from_below:
		path[last] = Vector2(
			path[last].x,
			path[last].y + UpgradeCard.NAME_HEIGHT
		)
	return path


func _create_connectors(rects: Dictionary[StringName, Rect2]) -> void:
	var root_id := _progression.tree.root_id
	var root_rect := Rect2()
	if rects.has(root_id):
		root_rect = rects[root_id]
	var root_color := Color(1.0, 0.78, 0.3)
	for node in _progression.tree.nodes:
		if node != null and node.id == root_id:
			root_color = node.accent_color
			break

	var branch_entries: Array[UpgradeData] = []
	for node in _progression.tree.nodes:
		if node == null:
			continue
		if (
			node.branch != UpgradeData.Branch.CORE
			and node.tier == 1
			and root_id in node.prerequisites
		):
			branch_entries.append(node)

	if root_rect.size != Vector2.ZERO and not branch_entries.is_empty():
		var root_bottom := root_rect.end.y + UpgradeCard.NAME_HEIGHT
		var bus_y := root_bottom + BUS_GAP
		var max_x := root_rect.end.x
		for entry in branch_entries:
			max_x = maxf(max_x, _node_position(entry).x)
		var bus_path := PackedVector2Array([
			Vector2(root_rect.get_center().x, root_bottom),
			Vector2(root_rect.get_center().x, bus_y),
			Vector2(max_x, bus_y),
		])
		_bus = _add_connector(
			bus_path,
			_progression.is_purchased(root_id),
			false,
			root_color
		)

		for entry in branch_entries:
			if not rects.has(entry.id):
				continue
			var entry_rect: Rect2 = rects[entry.id]
			var riser_x := entry_rect.get_center().x
			var riser_path := _end_below_name(PackedVector2Array([
				Vector2(riser_x - 40.0, bus_y),
				Vector2(riser_x, bus_y),
				Vector2(riser_x, entry_rect.end.y + 3.0),
			]))
			var riser := _add_connector(
				riser_path,
				_progression.is_purchased(root_id),
				true,
				root_color
			)
			_connectors.append({"from": root_id, "to": entry.id, "connector": riser})

	for node in _progression.tree.nodes:
		if node == null or not rects.has(node.id):
			continue
		var target_rect: Rect2 = rects[node.id]
		for prerequisite in node.prerequisites:
			if (
				prerequisite == root_id
				and node.branch != UpgradeData.Branch.CORE
				and node.tier == 1
			):
				continue
			if not rects.has(prerequisite):
				continue
			var source_rect: Rect2 = rects[prerequisite]
			var obstacles: Array[Rect2] = []
			for id in rects:
				if id == prerequisite or id == node.id:
					continue
				obstacles.append(rects[id])
			var path := _end_below_name(
				UpgradeTreeRouter.route(source_rect, target_rect, obstacles)
			)
			var connector := _add_connector(
				path,
				_progression.is_purchased(prerequisite),
				true,
				node.accent_color
			)
			_connectors.append({
				"from": prerequisite,
				"to": node.id,
				"connector": connector,
			})


func _create_cards() -> void:
	for node in _progression.tree.nodes:
		if node == null:
			continue
		var card := CARD_SCENE.instantiate() as UpgradeCard
		card.name = "Node_%s" % node.id
		card.position = _node_position(node) - UpgradeCard.FRAME_SIZE * 0.5
		card.size = UpgradeCard.CARD_SIZE
		add_child(card)
		card.setup(node, _progression.get_state(node.id, _run_state.credits))
		card.pressed.connect(_overlay.select_node.bind(node.id))
		_cards[node.id] = card


func _add_connector(
	path: PackedVector2Array,
	active: bool,
	show_head: bool,
	accent: Color
) -> UpgradeConnector:
	var connector := CONNECTOR_SCENE.instantiate() as UpgradeConnector
	connector.position = Vector2.ZERO
	# Um Control de tamanho zero é culled pelo renderer; a área grande mantém
	# os comandos de _draw visíveis em qualquer ponto do canvas.
	connector.size = Vector2(4096.0, 4096.0)
	add_child(connector)
	connector.set_active_color(accent)
	connector.configure(path, active, show_head)
	return connector
