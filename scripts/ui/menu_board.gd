extends Node3D

## Diorama do tabuleiro no fundo do menu: gira em torno do próprio eixo.
## A paleta é a mesma de Board, aplicada sem iluminação para o visual chapado
## do jogo continuar legível mesmo com o menu escurecendo o fundo.

const PALETTE := {
	"Prototype_Foundation": Color8(55, 65, 72),
	"Prototype_Rim_North": Color8(91, 105, 111),
	"Prototype_Rim_South": Color8(91, 105, 111),
	"Prototype_Rim_West": Color8(91, 105, 111),
	"Prototype_Rim_East": Color8(91, 105, 111),
	"Grass_Tiles_A": Color8(104, 151, 93),
	"Grass_Tiles_B": Color8(95, 140, 85),
	"Road_Edge": Color8(125, 91, 61),
	"Road_Surface": Color8(194, 164, 119),
	"Spawn_Post_Left": Color8(166, 92, 72),
	"Spawn_Post_Right": Color8(166, 92, 72),
	"Spawn_Top": Color8(166, 92, 72),
	"Core_Base": Color8(82, 104, 118),
	"Core_Ring": Color8(76, 178, 199),
	"Core_Crystal": Color8(91, 203, 224),
}

@export var rotation_speed_degrees := 9.0
@export var hide_foundation := true
@export var camera_target := Vector3.ZERO

@onready var _pivot: Node3D = $Pivot
@onready var _map: Node3D = $Pivot/Map
@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	_camera.look_at(camera_target, Vector3.UP)
	_apply_material_palette_recursive(_map)

	if hide_foundation:
		var foundation := find_child("Prototype_Foundation", true, false)
		if foundation is MeshInstance3D:
			foundation.visible = false


func _process(delta: float) -> void:
	_pivot.rotate_y(deg_to_rad(rotation_speed_degrees) * delta)


func _apply_material_palette_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		var lookup_name := String(mesh_node.name)
		if not PALETTE.has(lookup_name) and mesh_node.mesh != null:
			lookup_name = String(mesh_node.mesh.resource_name)
		if PALETTE.has(lookup_name):
			mesh_node.material_override = _make_flat_material(PALETTE[lookup_name])
	for child in node.get_children():
		_apply_material_palette_recursive(child)


func _make_flat_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.roughness = 1.0
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
