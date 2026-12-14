@tool
class_name TintableCanvasItem
extends CanvasItem

## Aplica uma cor arbitrária a uma textura cinza usando o shader
## texture_tint.gdshader. Pode ser anexado a qualquer TextureRect, NinePatchRect
## ou Sprite2D: escolha a cor em `tint` no Inspector e o material é criado
## automaticamente, sem precisar de uma textura por cor.
##
## O shader preserva o sombreado da arte: o cinza do corpo recebe a cor exata,
## sombras ficam mais escuras e os realces brancos continuam claros.

const SHADER := preload("res://resources/shaders/texture_tint.gdshader")

@export var tint := Color.WHITE:
	set(value):
		tint = value
		_apply()

@export_range(0.0, 1.0, 0.01) var shading := 1.0:
	set(value):
		shading = value
		_apply()

var _tint_material: ShaderMaterial


## Cria um material independente para nós montados por código.
## `base_luminance` é a luminância do corpo da textura: 0.604 para as artes
## cinza (154/255); artes coloridas passam a sua própria luminância para que o
## corpo receba exatamente o `tint`.
static func make_material(
	color: Color,
	shading_amount := 1.0,
	base_luminance := 0.604
) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = SHADER
	result.resource_local_to_scene = true
	result.set_shader_parameter("tint", color)
	result.set_shader_parameter("shading", shading_amount)
	result.set_shader_parameter("base_luminance", base_luminance)
	return result


func _ready() -> void:
	_apply()


func _apply() -> void:
	if not is_inside_tree():
		return

	var current := material
	if current is ShaderMaterial and (current as ShaderMaterial).shader == SHADER:
		_tint_material = current
	else:
		_tint_material = make_material(tint, shading)
		material = _tint_material

	_tint_material.set_shader_parameter("tint", tint)
	_tint_material.set_shader_parameter("shading", shading)
