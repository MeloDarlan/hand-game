@tool
extends Control

## Cena de calibração das curvas de canto. Edite os recursos UpgradeCurveStyle
## nos spinboxes (ou no inspector) e veja a curva encostar nas setas.
## Abra em scenes/dev/curve_calibration.tscn.

const CONNECTOR_SCENE := preload("res://scenes/ui/components/upgrade_connector.tscn")
const GUIDE_SCRIPT := preload("res://scripts/dev/curve_calibration_guide.gd")
const DEFAULT_LEFT := preload("res://resources/ui/curves/curve_left.tres")
const DEFAULT_RIGHT := preload("res://resources/ui/curves/curve_right.tres")

const CELL_SIZE := Vector2(300.0, 210.0)

@export var style_left: UpgradeCurveStyle = DEFAULT_LEFT
@export var style_right: UpgradeCurveStyle = DEFAULT_RIGHT

var _entries: Array[Dictionary] = []
var _style_infos: Array[Dictionary] = []
var _built := false
var _last_signature := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_last_signature = _signature()


func _process(_delta: float) -> void:
	var signature := _signature()
	if signature == _last_signature:
		return
	_last_signature = signature
	_refresh_all()


func _build() -> void:
	if _built:
		return
	_built = true

	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color(0.018, 0.022, 0.028)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	margin.add_child(columns)

	var controls_scroll := ScrollContainer.new()
	controls_scroll.custom_minimum_size = Vector2(370.0, 0.0)
	controls_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(controls_scroll)

	var controls := VBoxContainer.new()
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_theme_constant_override("separation", 8)
	controls_scroll.add_child(controls)

	var title := Label.new()
	title.text = "CURVAS — AJUSTE AO VIVO"
	title.add_theme_font_size_override("font_size", 18)
	controls.add_child(title)

	_add_style_controls(controls, "ESQUERDA (_1)", style_left)
	_add_style_controls(controls, "DIREITA (_2)", style_right)

	var preview_scroll := ScrollContainer.new()
	preview_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(preview_scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	preview_scroll.add_child(grid)

	var cases: Array[Dictionary] = [
		{
			"label": "direita → cima",
			"path": PackedVector2Array([
				Vector2(20, 110), Vector2(130, 110), Vector2(130, 20)
			]),
		},
		{
			"label": "direita → baixo",
			"path": PackedVector2Array([
				Vector2(20, 110), Vector2(130, 110), Vector2(130, 190)
			]),
		},
		{
			"label": "cima → direita",
			"path": PackedVector2Array([
				Vector2(130, 190), Vector2(130, 110), Vector2(240, 110)
			]),
		},
		{
			"label": "baixo → direita",
			"path": PackedVector2Array([
				Vector2(130, 20), Vector2(130, 110), Vector2(240, 110)
			]),
		},
	]

	for active in [true, false]:
		for case_data in cases:
			_add_preview_cell(grid, case_data, active)

	_refresh_all()


func _add_style_controls(parent: VBoxContainer, title_text: String, style: UpgradeCurveStyle) -> void:
	if style == null:
		return
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 2)
	parent.add_child(section)

	var label := Label.new()
	label.text = title_text
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.4))
	section.add_child(label)

	_add_float(section, "pivot.x", style.pivot.x, 0.0, 400.0, 0.5,
		func(value: float) -> void:
			style.pivot.x = value
			_on_style_changed()
	)
	_add_float(section, "pivot.y", style.pivot.y, 0.0, 400.0, 0.5,
		func(value: float) -> void:
			style.pivot.y = value
			_on_style_changed()
	)
	_add_float(section, "scale", style.scale, 0.02, 1.5, 0.001,
		func(value: float) -> void:
			style.scale = value
			_on_style_changed()
	)
	_add_int(section, "patch_left", style.patch_left,
		func(value: int) -> void:
			style.patch_left = value
			_on_style_changed()
	)
	_add_int(section, "patch_top", style.patch_top,
		func(value: int) -> void:
			style.patch_top = value
			_on_style_changed()
	)
	_add_int(section, "patch_right", style.patch_right,
		func(value: int) -> void:
			style.patch_right = value
			_on_style_changed()
	)
	_add_int(section, "patch_bottom", style.patch_bottom,
		func(value: int) -> void:
			style.patch_bottom = value
			_on_style_changed()
	)
	_add_float(section, "reach_in", style.reach_in, 0.0, 200.0, 0.1,
		func(value: float) -> void:
			style.reach_in = value
			_on_style_changed()
	)
	_add_float(section, "reach_out", style.reach_out, 0.0, 200.0, 0.1,
		func(value: float) -> void:
			style.reach_out = value
			_on_style_changed()
	)

	var info := Label.new()
	info.add_theme_font_size_override("font_size", 11)
	info.add_theme_color_override("font_color", Color(0.6, 0.72, 0.85))
	section.add_child(info)
	_style_infos.append({"style": style, "label": info})

	var save := Button.new()
	save.text = "Salvar este estilo"
	save.pressed.connect(_save_style.bind(style))
	section.add_child(save)


func _add_preview_cell(
	grid: GridContainer,
	case: Dictionary,
	active: bool
) -> void:
	var path: PackedVector2Array = case["path"]
	var cell := VBoxContainer.new()
	cell.custom_minimum_size = CELL_SIZE + Vector2(0.0, 24.0)
	cell.add_theme_constant_override("separation", 4)
	grid.add_child(cell)

	var title := Label.new()
	title.text = "%s — %s" % [
		case["label"],
		"LARANJA / ATIVO" if active else "AZUL / BLOQUEADO",
	]
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override(
		"font_color",
		Color(1.0, 0.72, 0.35) if active else Color(0.45, 0.7, 1.0)
	)
	cell.add_child(title)

	var frame := Control.new()
	frame.custom_minimum_size = CELL_SIZE
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(frame)

	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color(0.04, 0.05, 0.065)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(background)

	var connector := CONNECTOR_SCENE.instantiate() as UpgradeConnector
	connector.curve_style_left = style_left
	connector.curve_style_right = style_right
	connector.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_child(connector)
	connector.configure(path, active, true)

	var guide := GUIDE_SCRIPT.new() as CurveCalibrationGuide
	guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_child(guide)

	var corner_index := _corner_index(path)
	var corner := path[corner_index]
	var direction_in := (path[corner_index] - path[corner_index - 1]).normalized()
	var direction_out := (path[corner_index + 1] - path[corner_index]).normalized()
	var reach := _reach_for(direction_in, direction_out)
	guide.setup(path, corner, direction_in, direction_out, reach.x, reach.y)

	_entries.append({
		"connector": connector,
		"guide": guide,
		"path": path,
		"active": active,
		"corner": corner,
		"direction_in": direction_in,
		"direction_out": direction_out,
	})


func _refresh_all() -> void:
	for entry in _entries:
		var connector: UpgradeConnector = entry["connector"]
		var guide: CurveCalibrationGuide = entry["guide"]
		if connector == null or not is_instance_valid(connector):
			continue
		connector.curve_style_left = style_left
		connector.curve_style_right = style_right
		connector.configure(entry["path"], entry["active"], true)
		if guide != null and is_instance_valid(guide):
			var reach := _reach_for(entry["direction_in"], entry["direction_out"])
			guide.setup(
				entry["path"],
				entry["corner"],
				entry["direction_in"],
				entry["direction_out"],
				reach.x,
				reach.y
			)

	for info in _style_infos:
		var style: UpgradeCurveStyle = info["style"]
		var label: Label = info["label"]
		if style == null:
			continue
		var reach := style.effective_reach()
		var node := style.node_size()
		label.text = "efetivo %.1f / %.1f  •  nó %.0f x %.0f" % [
			reach.x,
			reach.y,
			node.x,
			node.y,
		]


func _save_style(style: UpgradeCurveStyle) -> void:
	if style == null:
		return
	var path := style.resource_path
	if path.is_empty():
		path = (
			"res://resources/ui/curves/curve_left.tres"
			if style == style_left
			else "res://resources/ui/curves/curve_right.tres"
		)
	var result := ResourceSaver.save(style, path)
	print("Estilo salvo em %s (erro %d)" % [path, result])


func _on_style_changed() -> void:
	_last_signature = _signature()
	_refresh_all()


func _reach_for(direction_in: Vector2, direction_out: Vector2) -> Vector2:
	var style := style_left if _is_left_turn(direction_in, direction_out) else style_right
	return style.effective_reach() if style != null else Vector2.ZERO


func _corner_index(path: PackedVector2Array) -> int:
	for i in range(1, path.size() - 1):
		var incoming := path[i] - path[i - 1]
		var outgoing := path[i + 1] - path[i]
		if incoming.length_squared() <= 0.0001 or outgoing.length_squared() <= 0.0001:
			continue
		if absf(incoming.normalized().dot(outgoing.normalized())) > 0.9999:
			continue
		return i
	return 1


func _is_left_turn(direction_in: Vector2, direction_out: Vector2) -> bool:
	return direction_in.cross(direction_out) < -0.001


func _signature() -> String:
	return "%s|%s" % [_style_signature(style_left), _style_signature(style_right)]


func _style_signature(style: UpgradeCurveStyle) -> String:
	if style == null:
		return "null"
	return "%.4f,%.4f,%.4f,%d,%d,%d,%d,%.4f,%.4f" % [
		style.pivot.x,
		style.pivot.y,
		style.scale,
		style.patch_left,
		style.patch_top,
		style.patch_right,
		style.patch_bottom,
		style.reach_in,
		style.reach_out,
	]


func _add_float(
	parent: VBoxContainer,
	label_text: String,
	value: float,
	min_value: float,
	max_value: float,
	step: float,
	on_change: Callable
) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(110.0, 0.0)
	row.add_child(label)
	var spin := SpinBox.new()
	spin.min_value = min_value
	spin.max_value = max_value
	spin.step = step
	spin.value = value
	spin.custom_minimum_size = Vector2(120.0, 0.0)
	spin.value_changed.connect(on_change)
	row.add_child(spin)
	parent.add_child(row)


func _add_int(
	parent: VBoxContainer,
	label_text: String,
	value: int,
	on_change: Callable
) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(110.0, 0.0)
	row.add_child(label)
	var spin := SpinBox.new()
	spin.min_value = 0
	spin.max_value = 500
	spin.step = 1
	spin.value = value
	spin.custom_minimum_size = Vector2(120.0, 0.0)
	spin.value_changed.connect(
		func(value_changed: float) -> void:
			on_change.call(int(value_changed))
	)
	row.add_child(spin)
	parent.add_child(row)
