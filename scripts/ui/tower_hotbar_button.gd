class_name TowerHotbarButton
extends Button

## Slot quadrado da hotbar de torres. Mostra a miniatura da torre quando ela
## está disponível; slots vazios exibem apenas o quadrado com cantos suaves.

const SLOT_SIZE := Vector2(80, 80)
const CORNER_RADIUS := 14
const ICON_MARGIN := 9.0

var tower_id: StringName = &""
var slot_empty := false
var slot_tooltip := ""
var tower_data: TowerData

var _entry: Dictionary = {}
var _icon: TextureRect
var _drop_target := false
var _thumbnail_texture: Texture2D
var _inspect_texture: Texture2D
var _inspecting := false


func _init() -> void:
	custom_minimum_size = SLOT_SIZE
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	_icon = TextureRect.new()
	_icon.name = "Thumbnail"
	_icon.anchor_right = 1.0
	_icon.anchor_bottom = 1.0
	_icon.offset_left = ICON_MARGIN
	_icon.offset_top = ICON_MARGIN
	_icon.offset_right = -ICON_MARGIN
	_icon.offset_bottom = -ICON_MARGIN
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.use_parent_material = true
	_icon.visible = false
	add_child(_icon)


func setup(entry: Dictionary) -> void:
	_entry = entry
	slot_empty = false
	_drop_target = false
	tower_id = StringName(entry.get("id", ""))
	tower_data = entry.get("data") as TowerData
	_inspecting = false
	_inspect_texture = null
	disabled = false
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_entry(entry)


func setup_empty() -> void:
	_entry.clear()
	slot_empty = true
	_drop_target = false
	tower_id = &""
	tower_data = null
	slot_tooltip = ""
	text = ""
	disabled = true
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_thumbnail_texture = null
	_inspect_texture = null
	_inspecting = false
	_icon.texture = null
	_icon.visible = false
	_apply_empty_style()


func set_entry(entry: Dictionary) -> void:
	_entry = entry
	var name := String(entry.get("name", String(tower_id)))
	var state := String(entry.get("state", "guardada"))
	var active := bool(entry.get("active", false))
	var accent: Color = entry.get("color", Color(0.85, 0.9, 1.0))
	var state_text := "Guardada"
	match state:
		"na_mao":
			state_text = "Na mão"
		"no_tabuleiro":
			state_text = "No tabuleiro"

	tooltip_text = ""
	slot_tooltip = "%s\n%s" % [name, state_text]
	_apply_tower_style(accent, state, active)


func set_mask_material(material: Material) -> void:
	self.material = material


func set_drop_target(active: bool) -> void:
	if not slot_empty:
		return
	_drop_target = active
	mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND if active else Control.CURSOR_ARROW
	)
	_apply_empty_style()


func set_thumbnail(texture: Texture2D) -> void:
	if slot_empty:
		return
	_thumbnail_texture = texture
	if _inspecting:
		return
	_icon.texture = texture
	_icon.visible = texture != null


## Alterna entre a textura estática e o render 3D ao vivo do hover.
func set_inspecting(active: bool, live_texture: Texture2D = null) -> void:
	if slot_empty:
		return
	if active and live_texture != null:
		_inspecting = true
		_inspect_texture = live_texture
		_icon.texture = live_texture
		_icon.visible = true
		return

	_inspecting = false
	_inspect_texture = null
	_icon.texture = _thumbnail_texture
	_icon.visible = _thumbnail_texture != null


func _apply_tower_style(accent: Color, state: String, active: bool) -> void:
	var fill := Color(0.04, 0.06, 0.09, 0.96)
	var border := accent.darkened(0.25)
	var width := 2
	match state:
		"na_mao":
			fill = Color(0.06, 0.09, 0.13, 0.98)
			border = accent
			width = 3
		"no_tabuleiro":
			fill = Color(0.035, 0.09, 0.075, 0.96)
			border = Color(0.35, 0.95, 0.65)
			width = 2
	if active:
		fill = fill.lightened(0.06)
		border = accent.lightened(0.25)
		width = 3

	add_theme_stylebox_override("normal", _make_box(fill, border, width))
	add_theme_stylebox_override("hover", _make_box(fill.lightened(0.07), border.lightened(0.25), maxi(width, 3)))
	add_theme_stylebox_override("pressed", _make_box(fill.darkened(0.08), accent, 3))
	add_theme_stylebox_override(
		"disabled",
		_make_box(Color(0.025, 0.03, 0.045, 0.8), Color(0.22, 0.28, 0.36, 0.5), 2)
	)


func _apply_empty_style() -> void:
	var box := _make_box(
		Color(0.025, 0.035, 0.05, 0.78),
		Color(0.16, 0.22, 0.3, 0.6),
		1
	)
	var hover := box
	if _drop_target:
		hover = _make_box(
			Color(0.035, 0.055, 0.08, 0.9),
			Color(0.35, 0.6, 0.9, 0.9),
			2
		)
	add_theme_stylebox_override("normal", box)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("pressed", box)
	add_theme_stylebox_override("disabled", box)


func _make_box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(CORNER_RADIUS)
	box.content_margin_left = 0.0
	box.content_margin_right = 0.0
	box.content_margin_top = 0.0
	box.content_margin_bottom = 0.0
	return box
