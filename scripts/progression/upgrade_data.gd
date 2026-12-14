class_name UpgradeData
extends Resource

## Nó da árvore de upgrades. O ID é estável e usado no save.

enum Branch { CORE, RAPID, FROST, LASER }

@export var id: StringName = &""
@export var display_name := ""
@export_multiline var description := ""
@export var branch: Branch = Branch.CORE
@export var tier := 1
@export var cost := 50
@export var prerequisites: Array[StringName] = []
## Torre alvo dos efeitos de TOWER. Efeitos de PLAYER são globais.
@export var target_tower: StringName = &"core"
## Se preenchido, comprar este nó desbloqueia uma nova torre.
@export var unlocks_tower: StringName = &""
## Habilidades desbloqueadas: &"laser", &"burst", &"freeze", &"aura", etc.
@export var grants: Array[StringName] = []
@export var effects: Array[UpgradeEffect] = []
## Posição no canvas da árvore (UI).
@export var tree_position := Vector2.ZERO
@export var icon: Texture2D
@export var accent_color := Color(0.85, 0.9, 1.0)
