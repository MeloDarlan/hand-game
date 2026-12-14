@tool
class_name CurveCalibrationGuide
extends Control

## Overlay de depuração da cena de calibração: desenha o caminho, o pivô do
## canto e os dois pontos de trim onde a seta deve encostar na curva.

var path := PackedVector2Array()
var corner := Vector2.ZERO
var direction_in := Vector2.RIGHT
var direction_out := Vector2.DOWN
var trim_in := 0.0
var trim_out := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(
	p_path: PackedVector2Array,
	p_corner: Vector2,
	p_direction_in: Vector2,
	p_direction_out: Vector2,
	p_trim_in: float,
	p_trim_out: float
) -> void:
	path = p_path
	corner = p_corner
	direction_in = p_direction_in
	direction_out = p_direction_out
	trim_in = p_trim_in
	trim_out = p_trim_out
	queue_redraw()


func _draw() -> void:
	for i in range(path.size() - 1):
		draw_line(path[i], path[i + 1], Color(0.35, 0.95, 0.55, 0.55), 1.0)

	var half := Vector2(10.0, 0.0)
	draw_line(corner - half, corner + half, Color(1.0, 0.35, 0.35, 0.9), 1.5)
	draw_line(corner - Vector2(0.0, 10.0), corner + Vector2(0.0, 10.0),
		Color(1.0, 0.35, 0.35, 0.9), 1.5)

	_draw_trim(corner - direction_in * trim_in, direction_in)
	_draw_trim(corner + direction_out * trim_out, direction_out)


func _draw_trim(point: Vector2, direction: Vector2) -> void:
	var perpendicular := Vector2(-direction.y, direction.x) * 7.0
	draw_line(point - perpendicular, point + perpendicular,
		Color(0.4, 0.75, 1.0, 0.95), 1.5)
