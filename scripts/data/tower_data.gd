class_name TowerData
extends Resource

## Definição da única torre. Stats de combate base vivem aqui; tudo que é
## desbloqueável vem da árvore de upgrades.

@export var id: StringName = &"core"
@export var display_name := "Torre da Mão"
@export_multiline var description := ""
@export var color := Color(0.95, 0.8, 0.25)
@export var grip_height := 0.9
## Torre liberada desde o início da run (a principal).
@export var default_unlocked := false
## Habilidades que a torre já possui sem upgrade (ex.: Olho Laser).
@export var base_abilities: Array[StringName] = []

@export_group("Visual")
@export var visual_scene: PackedScene
@export_range(0.1, 2.0, 0.05) var visual_scale := 1.0
@export var muzzle_offset := Vector3(0.0, 0.0, 0.3)
## Gira a cabeça em relação ao alvo. Também define a frente do visual nas
## miniaturas da hotbar: a pupila do Olho Laser aponta para -Z, então usa 180.
@export var aim_yaw_offset_degrees := 0.0

@export_group("Combate base")
@export var base_damage := 24.0
@export var base_attack_range := 4.5
@export var base_fire_interval := 1.2
@export var base_projectile_speed := 12.0

@export_group("Animation")
@export var anticipation_enabled := false
@export_range(0.1, 1.0, 0.01) var anticipation_duration := 0.34
@export_range(0.0, 0.5, 0.01) var anticipation_squash := 0.18
@export_range(0.0, 0.5, 0.01) var anticipation_stretch := 0.28
