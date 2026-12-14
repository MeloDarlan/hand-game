@tool
class_name UpgradeCurveStyle
extends Resource

## Ajustes da curva de canto usada pelo UpgradeConnector.
##
## A textura é usada como NinePatchRect: a dobra fica nas fatias fixas e os
## braços (as tiras de 4 px nas bordas) esticam até o alcance pedido. O pivô é
## o canto real do caminho dentro do recorte; é em torno dele que a curva gira.
## A arte é cinza; as cores ativa/inativa vêm do UpgradeConnector.

## Textura cinza da curva. A cor é aplicada pelo UpgradeConnector via
## texture_tint.gdshader, então a mesma textura serve para qualquer cor.
@export var texture: Texture2D

## Recorte da textura em pixels nativos. Inclui a dobra + 4 px de cada braço.
@export var region := Rect2i(214, 116, 150, 188)

## Canto real do caminho dentro do recorte (px nativos, relativo ao canto
## superior esquerdo). Para a curva _1: (33, 34). Para a _2 espelhada: (117, 34).
@export var pivot := Vector2(33.0, 34.0)

## Escala uniforme da curva. 0.216 é a mesma escala das setas (24/111).
@export var scale := 0.216

## Fatias fixas do NinePatchRect. A dobra ocupa o canto onde as duas margens
## maiores se encontram; os 4 px restantes de cada braço ficam esticáveis.
@export var patch_left := 146
@export var patch_top := 184
@export var patch_right := 0
@export var patch_bottom := 0

## Direção de entrada natural da arte: LEFT na curva _1, RIGHT na _2.
@export var entry := Vector2.LEFT

## Alcance desejado de cada braço a partir do pivô, em pixels de tela.
## Valores menores que o mínimo da dobra são elevados ao mínimo.
@export var reach_in := 25.3
@export var reach_out := 33.3


func _safe_scale() -> float:
	return maxf(scale, 0.001)


func bend_size() -> Vector2:
	return Vector2(
		float(patch_left + patch_right),
		float(patch_top + patch_bottom)
	)


## Distância do pivô até a borda do canto onde a dobra está encostada.
func horizontal_inset() -> float:
	var width := float(region.size.x)
	return pivot.x if entry.x < 0.0 else width - pivot.x


func node_size() -> Vector2:
	var scale_value := _safe_scale()
	var bend := bend_size()
	return Vector2(
		maxf(bend.x, horizontal_inset() + reach_in / scale_value),
		maxf(bend.y, pivot.y + reach_out / scale_value)
	)


## Alcance efetivo depois de respeitar o tamanho mínimo da dobra (px de tela).
func effective_reach() -> Vector2:
	var size := node_size()
	var scale_value := _safe_scale()
	return Vector2(
		(size.x - horizontal_inset()) * scale_value,
		(size.y - pivot.y) * scale_value
	)


## Posição do pivô dentro do nó já esticado (px nativos do nó).
func pivot_local() -> Vector2:
	var size := node_size()
	var inset := float(region.size.x) - pivot.x
	return Vector2(
		pivot.x if entry.x < 0.0 else size.x - inset,
		pivot.y
	)
