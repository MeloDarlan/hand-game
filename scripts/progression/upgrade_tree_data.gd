class_name UpgradeTreeData
extends Resource

## Catálogo completo da árvore. A validação de IDs/ciclos fica no ProgressionManager.

@export var nodes: Array[UpgradeData] = []
@export var root_id: StringName = &"core_root"
