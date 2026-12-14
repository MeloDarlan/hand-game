@tool
class_name UpgradeConnector
extends Control

## Desenha o caminho entre dois cards. As setas são NinePatchRects com as
## fatias ponta/corpo/base; as curvas dos cantos são um NinePatchRect próprio
## (UpgradeCurve), posicionado/rotacionado a partir do pivô da textura.

const CURVE_SCENE := preload("res://scenes/ui/components/upgrade_curve.tscn")
const DEFAULT_STYLE_LEFT := preload("res://resources/ui/curves/curve_left.tres")
const DEFAULT_STYLE_RIGHT := preload("res://resources/ui/curves/curve_right.tres")

const ARROW_WIDTH := 24.0
const ARROW_NATIVE_WIDTH := 111.0
const ARROW_SCALE := ARROW_WIDTH / ARROW_NATIVE_WIDTH
const HEAD_NATIVE := 110.0
const BASE_NATIVE := 44.0

const FULL_REGION := Rect2(188.0, 35.0, 111.0, 389.0)
const BODY_BASE_REGION := Rect2(188.0, 145.0, 111.0, 279.0)
const BODY_HEAD_REGION := Rect2(188.0, 35.0, 111.0, 345.0)
const BODY_REGION := Rect2(188.0, 145.0, 111.0, 235.0)

## Laranja padrão do caminho ativo.
const DEFAULT_ACTIVE_COLOR := Color(1.0, 0.5, 0.25)

@export_group("Setas")
## Textura cinza da seta; a cor é aplicada pelo shader texture_tint.
@export var arrow_texture: Texture2D
@export var color_active := DEFAULT_ACTIVE_COLOR
@export var color_inactive := Color(0.0, 0.5, 1.0)
@export_range(0.0, 1.0, 0.01) var inactive_alpha := 0.55
@export_range(0.0, 1.0, 0.01) var shading := 1.0

@export_group("Curvas")
@export var curve_style_left: UpgradeCurveStyle = DEFAULT_STYLE_LEFT
@export var curve_style_right: UpgradeCurveStyle = DEFAULT_STYLE_RIGHT

var _points := PackedVector2Array()
var _active := true
var _show_head := true
var _arrow_pieces: Array[Dictionary] = []
var _curve: UpgradeCurve


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	_ensure_curve()


func configure(path: PackedVector2Array, active: bool, show_head := true) -> void:
	_points = path
	_active = active
	_show_head = show_head
	_update_curve()
	_rebuild_arrow_pieces()


## Usado pela cena de calibração quando o UpgradeCurveStyle muda.
func refresh_style() -> void:
	_update_curve()
	_rebuild_arrow_pieces()


func set_active(active: bool) -> void:
	if _active == active:
		return
	_active = active
	_update_arrow_pieces()
	if _curve != null:
		_curve.set_active(active)


## Define as cores do caminho. O inativo mantém o azul padrão quando não é
## passado, então a árvore pode trocar só a cor do ramo ativo.
func set_colors(
	active_color: Color,
	inactive_color: Color,
	shading_amount := -1.0
) -> void:
	color_active = active_color
	color_inactive = inactive_color
	if shading_amount >= 0.0:
		shading = shading_amount
	_update_arrow_pieces()
	if _curve != null:
		_curve.set_colors(
			_resolved_tint(true),
			_resolved_tint(false),
			shading
		)


func set_active_color(active_color: Color) -> void:
	set_colors(active_color, color_inactive)


func _ensure_curve() -> void:
	if _curve != null:
		return
	_curve = CURVE_SCENE.instantiate() as UpgradeCurve
	_curve.name = "Curve"
	add_child(_curve)


func _update_curve() -> void:
	_ensure_curve()
	var corner_index := _find_corner_index()
	if corner_index < 0:
		_curve.clear()
		return
	var direction_in := (_points[corner_index] - _points[corner_index - 1]).normalized()
	var direction_out := (_points[corner_index + 1] - _points[corner_index]).normalized()
	_curve.configure(
		_style_for(direction_in, direction_out),
		_points[corner_index],
		direction_in,
		_active,
		_resolved_tint(true),
		_resolved_tint(false),
		shading
	)


func _find_corner_index() -> int:
	for i in range(1, _points.size() - 1):
		var incoming := _points[i] - _points[i - 1]
		var outgoing := _points[i + 1] - _points[i]
		if incoming.length_squared() <= 0.0001 or outgoing.length_squared() <= 0.0001:
			continue
		if absf(incoming.normalized().dot(outgoing.normalized())) > 0.9999:
			continue
		return i
	return -1


func _style_for(
	direction_in: Vector2,
	direction_out: Vector2
) -> UpgradeCurveStyle:
	return curve_style_left if _is_left_turn(direction_in, direction_out) else curve_style_right


func _rebuild_arrow_pieces() -> void:
	for entry in _arrow_pieces:
		var old_node: Control = entry.get("node")
		if old_node != null and is_instance_valid(old_node):
			old_node.queue_free()
	_arrow_pieces.clear()
	if _points.size() < 2:
		return

	var piece_count := _points.size() - 1
	for i in range(piece_count):
		var a := _points[i]
		var b := _points[i + 1]
		var direction := (b - a).normalized()
		if direction.is_zero_approx():
			continue
		var start_trim := 0.0
		var end_trim := 0.0
		if i > 0:
			var in_start := (a - _points[i - 1]).normalized()
			var style := _style_for(in_start, direction)
			if style != null:
				start_trim = style.effective_reach().y
		if i < piece_count - 1:
			var out_end := (_points[i + 2] - b).normalized()
			var style := _style_for(direction, out_end)
			if style != null:
				end_trim = style.effective_reach().x

		var piece_start := a + direction * start_trim
		var piece_end := b - direction * end_trim
		if piece_start.distance_to(piece_end) <= 1.0:
			continue

		var region := BODY_REGION
		var margin_top := 0.0
		var margin_bottom := 0.0
		var head_end := false

		if _show_head:
			if piece_count == 1:
				region = FULL_REGION
				margin_top = HEAD_NATIVE
				margin_bottom = BASE_NATIVE
				head_end = true
			elif i == 0:
				region = BODY_BASE_REGION
				margin_bottom = BASE_NATIVE
			elif i == piece_count - 1:
				region = BODY_HEAD_REGION
				margin_top = HEAD_NATIVE
				head_end = true

		_create_arrow_piece(
			region,
			margin_top,
			margin_bottom,
			piece_start,
			piece_end,
			head_end
		)


func _create_arrow_piece(
	region: Rect2,
	margin_top: float,
	margin_bottom: float,
	start: Vector2,
	end: Vector2,
	head_end: bool
) -> void:
	var display_length := start.distance_to(end)
	if display_length <= 1.0:
		return
	var direction := (end - start).normalized()
	var native_length := display_length / ARROW_SCALE
	var atlas := AtlasTexture.new()
	atlas.atlas = arrow_texture
	atlas.region = region

	var wrapper := Control.new()
	wrapper.size = Vector2(ARROW_NATIVE_WIDTH, native_length)
	wrapper.pivot_offset = (
		Vector2(ARROW_NATIVE_WIDTH * 0.5, 0.0) if head_end
		else Vector2(ARROW_NATIVE_WIDTH * 0.5, native_length)
	)
	wrapper.position = (
		end - wrapper.pivot_offset if head_end
		else start - wrapper.pivot_offset
	)
	wrapper.rotation = Vector2.UP.angle_to(direction)
	wrapper.scale = Vector2(ARROW_SCALE, ARROW_SCALE)
	wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var nine := NinePatchRect.new()
	nine.texture = atlas
	nine.material = TintableCanvasItem.make_material(_piece_tint(), shading)
	nine.patch_margin_top = int(margin_top)
	nine.patch_margin_bottom = int(margin_bottom)
	nine.patch_margin_left = 0
	nine.patch_margin_right = 0
	nine.size = Vector2(ARROW_NATIVE_WIDTH, native_length)
	nine.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	nine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrapper.add_child(nine)

	add_child(wrapper)
	_arrow_pieces.append({"node": wrapper, "material": nine.material})


func _update_arrow_pieces() -> void:
	var tint := _piece_tint()
	for entry in _arrow_pieces:
		var material: ShaderMaterial = entry.get("material")
		if material != null:
			material.set_shader_parameter("tint", tint)


func _piece_tint() -> Color:
	return _resolved_tint(_active)


func _resolved_tint(active: bool) -> Color:
	var tint := color_active if active else color_inactive
	if not active:
		tint.a *= inactive_alpha
	return tint


func _is_left_turn(direction_in: Vector2, direction_out: Vector2) -> bool:
	return direction_in.cross(direction_out) < -0.001
