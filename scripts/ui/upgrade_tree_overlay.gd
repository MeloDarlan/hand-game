class_name UpgradeTreeOverlay
extends Node3D

## Árvore modal renderizada como painel 3D com a UI 2D em um SubViewport.
## A mão continua no mundo principal, atrás/na frente conforme a profundidade.

signal buy_requested(id: StringName)
signal closed
signal pointer_pressed
signal pointer_released

const INFO_PANEL_SCENE := preload("res://scenes/ui/components/upgrade_info_panel.tscn")
const TREE_THEME := preload("res://resources/ui/upgrade_tree_theme.tres")
const PANEL_TEXTURE := preload(
	"res://resources/textures/paint_test/background/pergaminho_painel_9slice.png"
)
## A textura do painel tem 96x96, ou seja, 3x3 tiles de 32 px.
const PANEL_TEXTURE_MARGIN := 32.0
## Escurece o bege do pergaminho para manter os textos claros legíveis.
const PANEL_TINT := Color(0.5, 0.45, 0.38)
## Largura do modal de detalhe; ele desliza INFO_PANEL_WIDTH px para fora.
const INFO_PANEL_WIDTH := 400.0
const INFO_SLIDE_IN_DURATION := 0.28
const INFO_SLIDE_OUT_DURATION := 0.22
## Teto da textura de render da UI (2x 1080p = 3840; 4K exige mais que isso).
const MAX_UI_RENDER_SIZE := 4096

const BRANCH_NAMES := {
	UpgradeData.Branch.CORE: "NÚCLEO",
	UpgradeData.Branch.RAPID: "RÁPIDA",
	UpgradeData.Branch.FROST: "GELO",
	UpgradeData.Branch.LASER: "LASER",
}

## Margem do painel dentro do SubViewport; o slide anima só o eixo Y a partir
## dessa posição de repouso.
const PANEL_INSET := Vector2(42.0, 30.0)
const SLIDE_IN_DURATION := 0.40
const SLIDE_OUT_DURATION := 0.32
## Overshoot do back-ease como fração do percurso (0.9 ≈ 3% ≈ 20-30 px em 1080p).
const SLIDE_OVERSHOOT := 0.9
const DIM_FADE_IN := 0.25
const DIM_FADE_OUT := 0.20

@export var tree_distance := 23.0
## 1.0 = sem oversampling; 2.0 dobra a resolução 2D do painel.
@export_range(1.0, 3.0, 0.1) var ui_oversampling := 2.0

var _progression: ProgressionManager
var _run_state: RunState
var _build: BuildController
var _camera: Camera3D

var _sub_viewport: SubViewport
var _panel: MeshInstance3D
var _panel_material: StandardMaterial3D
var _root: Control
var _dim: ColorRect
var _menu_panel: PanelContainer
var _tree_view: UpgradeTreeViewport
var _canvas: UpgradeTreeCanvas
var _credits_label: Label
var _info_panel: UpgradeInfoPanel
var _selected_id: StringName = &""
var _setup_pending := false
var _open := false
var _closing := false
var _slide_tween: Tween
var _info_tween: Tween


func _ready() -> void:
	_camera = get_parent() as Camera3D
	if _camera == null:
		_camera = get_viewport().get_camera_3d()
	_create_subviewport()
	_build_ui()
	_create_panel()
	hide_overlay()
	set_process(false)
	set_process_input(true)
	if _setup_pending or _progression != null:
		_apply_setup()

func setup(
	progression: ProgressionManager,
	run_state: RunState,
	build: BuildController
) -> void:
	_progression = progression
	_run_state = run_state
	_build = build
	if is_node_ready() and _canvas != null:
		_apply_setup()
	else:
		_setup_pending = true


func _apply_setup() -> void:
	if _canvas == null or _progression == null or _run_state == null:
		return
	_setup_pending = false
	_canvas.setup(_progression, _run_state, self)
	_update_panel_size()
	refresh()


func open() -> void:
	if _open and not _closing:
		return
	var was_closing := _closing
	_open = true
	_closing = false
	_kill_slide_tween()
	_root.visible = true
	_apply_ui_size()
	_update_panel_size()
	_sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_panel.visible = true
	refresh()
	_tree_view.reset_view()
	set_process(true)
	_play_slide_in(was_closing)


func hide_overlay() -> void:
	if _closing:
		return
	if not _open:
		_hide_now()
		return
	_closing = true
	_stop_transients()
	_play_slide_out()


func close() -> void:
	hide_overlay()
	closed.emit()


func _play_slide_in(from_current: bool) -> void:
	if _menu_panel == null:
		return
	var start_offset := _menu_slide_offset() if from_current else _offscreen_offset()
	_set_menu_slide_offset(start_offset)
	if not from_current:
		_dim.modulate.a = 0.0
	var step := func(progress: float) -> void:
		var eased := _ease_out_back(progress, SLIDE_OVERSHOOT)
		_set_menu_slide_offset(lerpf(start_offset, 0.0, eased))
	_slide_tween = create_tween()
	_slide_tween.tween_method(step, 0.0, 1.0, SLIDE_IN_DURATION)
	_slide_tween.parallel().tween_property(_dim, "modulate:a", 1.0, DIM_FADE_IN) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_OUT)


func _play_slide_out() -> void:
	if _menu_panel == null:
		_hide_now()
		return
	_kill_slide_tween()
	_hide_info_panel()
	var start_offset := _menu_slide_offset()
	var end_offset := _offscreen_offset()
	var step := func(progress: float) -> void:
		var eased := _ease_in_back(progress, SLIDE_OVERSHOOT)
		_set_menu_slide_offset(lerpf(start_offset, end_offset, eased))
	_slide_tween = create_tween()
	_slide_tween.tween_method(step, 0.0, 1.0, SLIDE_OUT_DURATION)
	_slide_tween.parallel().tween_property(_dim, "modulate:a", 0.0, DIM_FADE_OUT) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN)
	_slide_tween.tween_callback(_finish_hide)


func _finish_hide() -> void:
	_slide_tween = null
	_hide_now()


func _hide_now() -> void:
	_kill_slide_tween()
	_hide_info_panel(true)
	_open = false
	_closing = false
	_panel.visible = false
	_sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_root.visible = false
	_stop_transients()
	if _menu_panel != null:
		_set_menu_slide_offset(0.0)
	if _dim != null:
		_dim.modulate.a = 1.0
	_selected_id = &""
	if _canvas != null:
		_canvas.set_selected(&"")
	set_process(false)


func _stop_transients() -> void:
	if _tree_view != null:
		_tree_view.cancel_drag()


func _kill_slide_tween() -> void:
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()
	_slide_tween = null


func _set_info_slide(offset: float) -> void:
	if _info_panel == null:
		return
	_info_panel.offset_left = -INFO_PANEL_WIDTH + offset
	_info_panel.offset_right = offset


func _show_info_panel() -> void:
	if _info_panel == null:
		return
	_kill_info_tween()
	var start := INFO_PANEL_WIDTH
	if _info_panel.visible:
		start = _info_panel.offset_right
	else:
		_set_info_slide(INFO_PANEL_WIDTH)
	_info_panel.visible = true
	if start <= 0.01:
		_set_info_slide(0.0)
		return
	_info_tween = create_tween()
	_info_tween.tween_method(_set_info_slide, start, 0.0, INFO_SLIDE_IN_DURATION) \
		.set_trans(Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_OUT)


func _hide_info_panel(immediate := false) -> void:
	if _info_panel == null:
		return
	_kill_info_tween()
	if immediate or not _info_panel.visible:
		_info_panel.visible = false
		_set_info_slide(0.0)
		return
	var start := _info_panel.offset_right
	if start >= INFO_PANEL_WIDTH - 0.01:
		_info_panel.visible = false
		_set_info_slide(0.0)
		return
	_info_tween = create_tween()
	_info_tween.tween_method(_set_info_slide, start, INFO_PANEL_WIDTH, INFO_SLIDE_OUT_DURATION) \
		.set_trans(Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_IN)
	_info_tween.tween_callback(func() -> void:
		_info_panel.visible = false
		_set_info_slide(0.0)
	)


func _kill_info_tween() -> void:
	if _info_tween != null and _info_tween.is_valid():
		_info_tween.kill()
	_info_tween = null


func _menu_slide_offset() -> float:
	return _menu_panel.offset_top - PANEL_INSET.y


func _set_menu_slide_offset(offset: float) -> void:
	_menu_panel.offset_top = PANEL_INSET.y + offset
	_menu_panel.offset_bottom = -PANEL_INSET.y + offset


func _offscreen_offset() -> float:
	if _sub_viewport == null:
		return 0.0
	return float(_target_size().y) + 8.0


# Back-ease com overshoot controlado. O TRANS_BACK nativo usa 1.7 (~10% do
# percurso), exagerado para um painel de tela cheia.
func _ease_out_back(progress: float, overshoot: float) -> float:
	var u := progress - 1.0
	return 1.0 + (overshoot + 1.0) * u * u * u + overshoot * u * u


func _ease_in_back(progress: float, overshoot: float) -> float:
	return (overshoot + 1.0) * progress * progress * progress - overshoot * progress * progress


func refresh() -> void:
	if _progression == null or _run_state == null:
		return
	if _credits_label != null:
		_credits_label.text = "Créditos: %s" % NumberFormat.credits(_run_state.credits)
	if _canvas != null:
		_canvas.refresh_states()
	if _selected_id != &"":
		_update_detail()
	elif _info_panel != null:
		_info_panel.clear()


func select_node(id: StringName) -> void:
	var had_selection := _selected_id != &""
	_selected_id = id
	if _canvas != null:
		_canvas.set_selected(id)
	if id == &"":
		if had_selection:
			_hide_info_panel()
		return
	_update_detail()
	_show_info_panel()


func _on_tree_background_clicked() -> void:
	if _selected_id != &"":
		select_node(&"")


func _center_on_root() -> void:
	if _tree_view == null or _canvas == null or _progression == null:
		return
	if _progression.tree == null:
		return
	_tree_view.center_on(_canvas.get_root_center(), 1.0)


func show_error(text: String) -> void:
	if _info_panel != null:
		_info_panel.show_error(text)


func _process(_delta: float) -> void:
	if not _open:
		return
	_apply_ui_size()
	_update_panel_size()


func _ui_scale() -> float:
	var logical := _target_size()
	var longest := float(maxi(logical.x, logical.y))
	if longest <= 0.0:
		return 1.0
	return maxf(1.0, minf(ui_oversampling, MAX_UI_RENDER_SIZE / longest))


## Renderiza a UI num SubViewport maior mantendo o layout lógico da tela.
## size_2d_override + stretch fazem as fontes/DPITexture serem rasterizadas
## na escala maior; o quad 3D reduz a textura para a tela.
func _apply_ui_size() -> void:
	if _sub_viewport == null:
		return
	var logical := _target_size()
	var scale := _ui_scale()
	var render := Vector2i(
		maxi(roundi(logical.x * scale), 2),
		maxi(roundi(logical.y * scale), 2)
	)
	if (
		_sub_viewport.size != render
		or _sub_viewport.size_2d_override != logical
	):
		_sub_viewport.size = render
		_sub_viewport.size_2d_override = logical
	_sub_viewport.size_2d_override_stretch = true
	_sub_viewport.oversampling = true
	_sub_viewport.oversampling_override = scale


func _input(event: InputEvent) -> void:
	if not _open or _sub_viewport == null:
		return
	if not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	_sub_viewport.push_input(event, true)
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				pointer_pressed.emit()
			else:
				pointer_released.emit()
	get_viewport().set_input_as_handled()


func _create_subviewport() -> void:
	_sub_viewport = SubViewport.new()
	_sub_viewport.name = "TreeUIViewport"
	_sub_viewport.transparent_bg = true
	_sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_sub_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_sub_viewport.handle_input_locally = true
	_sub_viewport.gui_disable_input = false
	_sub_viewport.size_2d_override_stretch = true
	_sub_viewport.oversampling = true
	add_child(_sub_viewport)
	_apply_ui_size()


func _create_panel() -> void:
	_panel = MeshInstance3D.new()
	_panel.name = "TreePanel"
	var quad := QuadMesh.new()
	_panel.mesh = quad
	_panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_panel.position = Vector3(0.0, 0.0, -tree_distance)

	_panel_material = StandardMaterial3D.new()
	_panel_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_panel_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_panel_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_panel_material.no_depth_test = false
	_panel_material.albedo_texture = _sub_viewport.get_texture()
	_panel.material_override = _panel_material
	_panel.visible = false
	add_child(_panel)
	_update_panel_size()


func _target_size() -> Vector2i:
	var visible := get_viewport().get_visible_rect().size
	return Vector2i(maxi(int(visible.x), 1), maxi(int(visible.y), 1))


func _update_panel_size() -> void:
	if _camera == null or _panel == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var aspect := viewport_size.x / maxf(viewport_size.y, 1.0)
	var width := 1.0
	var height := 1.0

	if _camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		if _camera.keep_aspect == Camera3D.KEEP_WIDTH:
			width = _camera.size
			height = width / aspect
		else:
			height = _camera.size
			width = height * aspect
	else:
		height = 2.0 * tree_distance * tan(deg_to_rad(_camera.fov) * 0.5)
		width = height * aspect
		if _camera.keep_aspect == Camera3D.KEEP_WIDTH:
			width = _camera.size
			height = width / aspect

	var quad := _panel.mesh as QuadMesh
	if quad != null:
		quad.size = Vector2(width, height)
	_panel.position = Vector3(0.0, 0.0, -tree_distance)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = TREE_THEME
	_sub_viewport.add_child(_root)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.008, 0.01, 0.014, 0.88)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	_dim = dim

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = PANEL_INSET.x
	panel.offset_top = PANEL_INSET.y
	panel.offset_right = -PANEL_INSET.x
	panel.offset_bottom = -PANEL_INSET.y
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(panel)
	_menu_panel = panel

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	margin.add_child(layout)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	layout.add_child(header)

	var title := Label.new()
	title.text = "ÁRVORE DE UPGRADES"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	header.add_child(title)

	_credits_label = Label.new()
	_credits_label.text = "Créditos: 0"
	_credits_label.add_theme_font_size_override("font_size", 18)
	_credits_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
	header.add_child(_credits_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	var center_button := _make_header_button("CENTRALIZAR", Vector2(150, 40))
	center_button.pressed.connect(_center_on_root)
	header.add_child(center_button)

	var close_button := _make_header_button("FECHAR", Vector2(150, 40))
	close_button.pressed.connect(close)
	header.add_child(close_button)

	var main := Control.new()
	main.name = "TreeArea"
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.clip_contents = true
	layout.add_child(main)

	_tree_view = UpgradeTreeViewport.new()
	_tree_view.name = "TreeViewport"
	_tree_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.add_child(_tree_view)
	_tree_view.background_clicked.connect(_on_tree_background_clicked)

	_canvas = UpgradeTreeCanvas.new()
	_canvas.name = "TreeCanvas"
	_tree_view.setup(_canvas)

	_info_panel = INFO_PANEL_SCENE.instantiate() as UpgradeInfoPanel
	_info_panel.name = "InfoPanel"
	_info_panel.anchor_left = 1.0
	_info_panel.anchor_right = 1.0
	_info_panel.anchor_top = 0.0
	_info_panel.anchor_bottom = 1.0
	_info_panel.offset_left = -INFO_PANEL_WIDTH
	_info_panel.offset_right = 0.0
	_info_panel.offset_top = 0.0
	_info_panel.offset_bottom = 0.0
	main.add_child(_info_panel)
	_info_panel.buy_requested.connect(_on_info_buy_requested)
	_hide_info_panel(true)

	var footer := Label.new()
	footer.text = (
		"Scroll: zoom  •  Arraste fora dos nós: mover  •  "
		+ "Centralizar: volta ao núcleo  •  U/Esc: fechar"
	)
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color(0.55, 0.64, 0.74))
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(footer)



func _update_detail() -> void:
	if _progression == null or _run_state == null or _info_panel == null:
		return
	var node := _progression.get_upgrade(_selected_id)
	if node == null:
		_info_panel.clear()
		return

	var branch_name: String = BRANCH_NAMES.get(node.branch, "?")
	var state := _progression.get_state(node.id, _run_state.credits)
	var lines: Array[String] = []

	var target_data := _progression.get_tower_data(node.target_tower)
	if target_data != null:
		lines.append(target_data.display_name)
	if node.unlocks_tower != &"":
		var unlocked_data := _progression.get_tower_data(node.unlocks_tower)
		if unlocked_data != null:
			lines.append(unlocked_data.display_name)
	if not node.prerequisites.is_empty():
		var names: Array[String] = []
		for prerequisite in node.prerequisites:
			var prerequisite_node := _progression.get_upgrade(prerequisite)
			names.append(prerequisite_node.display_name if prerequisite_node != null else String(prerequisite))
		lines.append("Requer: %s" % ", ".join(names))

	if not node.effects.is_empty():
		lines.append("")
		lines.append("Efeitos")
		for effect in node.effects:
			if effect != null:
				lines.append("• %s" % _describe_effect(effect))
	if not node.grants.is_empty():
		lines.append("• Desbloqueia: %s" % ", ".join(_ability_names(node.grants)))

	if state != ProgressionManager.UpgradeState.LOCKED \
			and state != ProgressionManager.UpgradeState.PURCHASED:
		var preview := _preview_line(node)
		if not preview.is_empty():
			lines.append("")
			lines.append(preview)

	_info_panel.show_upgrade(
		node,
		state,
		_run_state.credits,
		branch_name,
		"\n".join(lines)
	)


func _preview_line(node: UpgradeData) -> String:
	var target_id := node.target_tower
	var preview := _progression.preview_tower(node.id, target_id)
	var current := _progression.get_tower_stats(target_id)
	if preview == null or current == null:
		if node.unlocks_tower != &"":
			var unlocked_data := _progression.get_tower_data(node.unlocks_tower)
			if unlocked_data != null:
				return unlocked_data.display_name
		return ""
	var parts: Array[String] = []
	if not is_equal_approx(preview.damage, current.damage):
		parts.append("Dano %s → %s" % [
			NumberFormat.compact(current.damage),
			NumberFormat.compact(preview.damage),
		])
	if not is_equal_approx(preview.fire_rate, current.fire_rate):
		parts.append("Cadência %s → %s/s" % [
			String.num(current.fire_rate, 2),
			String.num(preview.fire_rate, 2),
		])
	if not is_equal_approx(preview.attack_range, current.attack_range):
		parts.append("Alcance %s → %s" % [
			String.num(current.attack_range, 1),
			String.num(preview.attack_range, 1),
		])
	if not is_equal_approx(preview.crit_chance, current.crit_chance):
		parts.append("Crítico %d%% → %d%%" % [
			roundi(current.crit_chance * 100.0),
			roundi(preview.crit_chance * 100.0),
		])
	if not is_equal_approx(preview.slow_factor, current.slow_factor):
		parts.append("Slow %d%% → %d%%" % [
			roundi(current.slow_factor * 100.0),
			roundi(preview.slow_factor * 100.0),
		])
	var player_preview := _progression.preview_player(node.id)
	var player_current := _progression.player_stats
	if player_preview != null and player_current != null:
		if player_preview.max_lives != player_current.max_lives:
			parts.append("Vidas %d → %d" % [player_current.max_lives, player_preview.max_lives])
		if not is_equal_approx(player_preview.kill_credit_multiplier, player_current.kill_credit_multiplier):
			parts.append("Créditos/abate x%s → x%s" % [
				String.num(player_current.kill_credit_multiplier, 2),
				String.num(player_preview.kill_credit_multiplier, 2),
			])
	var target_data := _progression.get_tower_data(target_id)
	var prefix := "Efeito no build"
	if target_data != null:
		prefix = "Efeito em %s" % target_data.display_name
	return prefix + ": " + ("  •  ".join(parts) if not parts.is_empty() else "já refletido nos stats.")


func _describe_effect(effect: UpgradeEffect) -> String:
	var stat_name := _stat_name(effect.stat)
	match effect.mode:
		UpgradeEffect.Mode.FLAT:
			return "%s +%s" % [stat_name, String.num(effect.value, 2)]
		UpgradeEffect.Mode.ADD_PERCENT:
			return "%s +%d%%" % [stat_name, roundi(effect.value * 100.0)]
		UpgradeEffect.Mode.MULTIPLY:
			return "%s x%s" % [stat_name, String.num(effect.value, 2)]
	return stat_name


func _stat_name(stat: int) -> String:
	match stat:
		UpgradeEffect.Stat.DAMAGE: return "Dano"
		UpgradeEffect.Stat.FIRE_RATE: return "Cadência"
		UpgradeEffect.Stat.RANGE: return "Alcance"
		UpgradeEffect.Stat.PROJECTILE_SPEED: return "Velocidade do projétil"
		UpgradeEffect.Stat.CRIT_CHANCE: return "Chance de crítico"
		UpgradeEffect.Stat.CRIT_DAMAGE: return "Dano crítico"
		UpgradeEffect.Stat.SLOW_FACTOR: return "Slow"
		UpgradeEffect.Stat.SLOW_DURATION: return "Duração do slow"
		UpgradeEffect.Stat.FREEZE_CHANCE: return "Chance de congelar"
		UpgradeEffect.Stat.FREEZE_DURATION: return "Duração do congelamento"
		UpgradeEffect.Stat.SHATTER_BONUS: return "Dano em alvos lentos"
		UpgradeEffect.Stat.PROJECTILE_COUNT: return "Projéteis por tiro"
		UpgradeEffect.Stat.AURA_RADIUS: return "Raio da aura"
		UpgradeEffect.Stat.AURA_SLOW: return "Slow da aura"
		UpgradeEffect.Stat.LASER_PIERCE: return "Perfuração do laser"
		UpgradeEffect.Stat.LASER_CHAIN: return "Cadeia do laser"
		UpgradeEffect.Stat.BURST_EVERY: return "Tiros por rajada"
		UpgradeEffect.Stat.BURST_COUNT: return "Tiros da rajada"
		UpgradeEffect.Stat.BURST_INTERVAL: return "Intervalo da rajada"
		UpgradeEffect.Stat.OVERCLOCK_THRESHOLD: return "Inimigos para overclock"
		UpgradeEffect.Stat.OVERCLOCK_BONUS: return "Bônus de overclock"
		UpgradeEffect.Stat.KILL_CREDIT_MULT: return "Créditos por abate"
		UpgradeEffect.Stat.WAVE_BONUS_MULT: return "Bônus de onda"
		UpgradeEffect.Stat.MAX_LIVES: return "Vidas máximas"
		UpgradeEffect.Stat.FLICK_STUN_MULT: return "Stun do peteleco"
		UpgradeEffect.Stat.FLICK_RADIUS_BONUS: return "Raio do peteleco"
	return "Stat %d" % stat


func _ability_names(grants: Array[StringName]) -> Array[String]:
	var names: Array[String] = []
	for grant in grants:
		match grant:
			&"rapid": names.append("Rápida")
			&"frost": names.append("Gelo")
			&"laser": names.append("Olho Laser")
			&"freeze": names.append("Congelamento")
			&"aura": names.append("Aura Gélida")
			&"burst": names.append("Rajada")
			_ : names.append(String(grant))
	return names


func _on_info_buy_requested(id: StringName) -> void:
	if id == &"" or _progression == null or _run_state == null:
		return
	var state := _progression.get_state(id, _run_state.credits)
	if state != ProgressionManager.UpgradeState.AVAILABLE:
		return
	buy_requested.emit(id)


func _make_panel_style() -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = PANEL_TEXTURE
	box.texture_margin_left = PANEL_TEXTURE_MARGIN
	box.texture_margin_top = PANEL_TEXTURE_MARGIN
	box.texture_margin_right = PANEL_TEXTURE_MARGIN
	box.texture_margin_bottom = PANEL_TEXTURE_MARGIN
	# TILE preserva o grão do papel em vez de esticar o centro 32x32 por
	# toda a tela; as bordas rasgadas continuam fixas nos cantos.
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.modulate_color = PANEL_TINT
	# Sem isso o PanelContainer herda as margens de textura (32 px) como
	# margem de conteúdo e encolhe o layout; o MarginContainer interno
	# continua controlando o espaçamento.
	box.content_margin_left = 0.0
	box.content_margin_top = 0.0
	box.content_margin_right = 0.0
	box.content_margin_bottom = 0.0
	return box


func _make_header_button(text: String, min_size: Vector2) -> HoverTextButton:
	var button := HoverTextButton.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = min_size
	return button
