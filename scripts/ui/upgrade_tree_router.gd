class_name UpgradeTreeRouter

## Roteador simples para a árvore: gera caminhos retos ou em L, testando as
## duas opções contra os retângulos dos outros cards.

const EDGE_GAP := 2.0
const ALIGN_THRESHOLD := 10.0
const OBSTACLE_MARGIN := 6.0
const COLLISION_PENALTY := 1000.0


static func route(
	source: Rect2,
	target: Rect2,
	obstacles: Array[Rect2]
) -> PackedVector2Array:
	var source_center := source.get_center()
	var target_center := target.get_center()
	var dx := target_center.x - source_center.x
	var dy := target_center.y - source_center.y

	if absf(dy) <= ALIGN_THRESHOLD:
		var y := (source_center.y + target_center.y) * 0.5
		var start_x := source.end.x + EDGE_GAP if dx >= 0.0 else source.position.x - EDGE_GAP
		var end_x := target.position.x - EDGE_GAP if dx >= 0.0 else target.end.x + EDGE_GAP
		return PackedVector2Array([Vector2(start_x, y), Vector2(end_x, y)])

	if absf(dx) <= ALIGN_THRESHOLD:
		var x := (source_center.x + target_center.x) * 0.5
		var start_y := source.end.y + EDGE_GAP if dy >= 0.0 else source.position.y - EDGE_GAP
		var end_y := target.position.y - EDGE_GAP if dy >= 0.0 else target.end.y + EDGE_GAP
		return PackedVector2Array([Vector2(x, start_y), Vector2(x, end_y)])

	var horizontal_path := _horizontal_first(source, target)
	var vertical_path := _vertical_first(source, target)
	var horizontal_score := _score(horizontal_path, obstacles)
	var vertical_score := _score(vertical_path, obstacles)

	if horizontal_score < vertical_score:
		return horizontal_path
	if vertical_score < horizontal_score:
		return vertical_path

	# Sem colisão nos dois: prefere entrar por baixo/cima (trecho final
	# vertical). Isso evita dividir a mesma borda com uma saída lateral do nó.
	return horizontal_path


static func _horizontal_first(source: Rect2, target: Rect2) -> PackedVector2Array:
	var source_center := source.get_center()
	var target_center := target.get_center()
	var exit_right := target_center.x > source_center.x
	var start_x := source.end.x + EDGE_GAP if exit_right else source.position.x - EDGE_GAP
	var start := Vector2(start_x, source_center.y)
	var corner := Vector2(target_center.x, source_center.y)
	var enter_below := target_center.y > source_center.y
	var end_y := target.position.y - EDGE_GAP if enter_below else target.end.y + EDGE_GAP
	var end := Vector2(target_center.x, end_y)
	return PackedVector2Array([start, corner, end])


static func _vertical_first(source: Rect2, target: Rect2) -> PackedVector2Array:
	var source_center := source.get_center()
	var target_center := target.get_center()
	var exit_down := target_center.y > source_center.y
	var start_y := source.end.y + EDGE_GAP if exit_down else source.position.y - EDGE_GAP
	var start := Vector2(source_center.x, start_y)
	var corner := Vector2(source_center.x, target_center.y)
	var enter_right := target_center.x > source_center.x
	var end_x := target.position.x - EDGE_GAP if enter_right else target.end.x + EDGE_GAP
	var end := Vector2(end_x, target_center.y)
	return PackedVector2Array([start, corner, end])


static func _score(path: PackedVector2Array, obstacles: Array[Rect2]) -> float:
	var score := 0.0
	for i in range(path.size() - 1):
		for obstacle in obstacles:
			if _segment_hits_rect(path[i], path[i + 1], obstacle.grow(OBSTACLE_MARGIN)):
				score += COLLISION_PENALTY
	return score


static func _segment_hits_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	if rect.has_point(a) or rect.has_point(b):
		return true
	var p1 := rect.position
	var p2 := Vector2(rect.end.x, rect.position.y)
	var p3 := rect.end
	var p4 := Vector2(rect.position.x, rect.end.y)
	return (
		Geometry2D.segment_intersects_segment(a, b, p1, p2) != null
		or Geometry2D.segment_intersects_segment(a, b, p2, p3) != null
		or Geometry2D.segment_intersects_segment(a, b, p3, p4) != null
		or Geometry2D.segment_intersects_segment(a, b, p4, p1) != null
	)
