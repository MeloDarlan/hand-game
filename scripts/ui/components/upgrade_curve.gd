@tool
class_name UpgradeCurve
extends Control

## Curva de canto como NinePatchRect. A dobra fica fixa nas fatias do patch e
## os braços esticam até o alcance pedido; a rotação acontece em torno do pivô
## (o canto real do caminho dentro da textura).

@export var style: UpgradeCurveStyle

var reach_in := 0.0
var reach_out := 0.0

var _nine: NinePatchRect
var _corner := Vector2.ZERO
var _direction_in := Vector2.RIGHT
var _active := true
var _has_corner := false

var _tint_active := Color(1.0, 0.5, 0.25)
var _tint_inactive := Color(0.0, 0.5, 1.0)
var _shading := 1.0
var _tint_material: ShaderMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	_ensure_nine()
	if style != null:
		_apply()


func configure(
	p_style: UpgradeCurveStyle,
	corner: Vector2,
	direction_in: Vector2,
	active: bool,
	tint_active: Color = Color(1.0, 0.5, 0.25),
	tint_inactive: Color = Color(0.0, 0.5, 1.0),
	shading_amount := 1.0
) -> void:
	style = p_style
	_corner = corner
	_direction_in = direction_in
	_active = active
	_tint_active = tint_active
	_tint_inactive = tint_inactive
	_shading = shading_amount
	_has_corner = p_style != null
	_apply()


## Troca as cores sem reconstruir a curva (usado por ramo da árvore).
func set_colors(
	tint_active: Color,
	tint_inactive: Color,
	shading_amount := -1.0
) -> void:
	_tint_active = tint_active
	_tint_inactive = tint_inactive
	if shading_amount >= 0.0:
		_shading = shading_amount
	if _tint_material != null:
		_tint_material.set_shader_parameter("tint", _current_tint())
		_tint_material.set_shader_parameter("shading", _shading)


func clear() -> void:
	_has_corner = false
	visible = false


func set_active(active: bool) -> void:
	if _active == active:
		return
	_active = active
	_apply()


func _ensure_nine() -> void:
	if _nine == null:
		_nine = get_node_or_null("Nine") as NinePatchRect
	if _nine != null:
		_nine.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_nine.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if _tint_material == null:
			_tint_material = TintableCanvasItem.make_material(_current_tint(), _shading)
			_nine.material = _tint_material


func _apply() -> void:
	_ensure_nine()
	if not _has_corner or style == null or _nine == null:
		visible = false
		return

	var texture := style.texture
	if texture == null:
		visible = false
		return

	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = Rect2(style.region)

	var scale_value := maxf(style.scale, 0.001)
	var node_size := style.node_size()
	var pivot_local := style.pivot_local()
	var reach := style.effective_reach()

	_nine.texture = atlas
	_nine.patch_margin_left = style.patch_left
	_nine.patch_margin_top = style.patch_top
	_nine.patch_margin_right = style.patch_right
	_nine.patch_margin_bottom = style.patch_bottom
	_nine.position = Vector2.ZERO
	_nine.size = node_size

	if _tint_material != null:
		_tint_material.set_shader_parameter("tint", _current_tint())
		_tint_material.set_shader_parameter("shading", _shading)

	size = node_size
	pivot_offset = pivot_local
	scale = Vector2(scale_value, scale_value)
	rotation = style.entry.angle_to(_direction_in)
	position = _corner - pivot_local

	reach_in = reach.x
	reach_out = reach.y
	visible = true


func _current_tint() -> Color:
	return _tint_active if _active else _tint_inactive
