class_name FlowField
extends RefCounted
## Campo de fluxo sobre o grid do nivel — o contrato provado do TS
## (tilemap.ts: Dijkstra da celula do jogador, custo 60 ao entrar em
## hazard, descida por gradiente). 30x20 = 600 celulas: recomputar e
## barato; o nivel chama compute() quando o jogador troca de celula.
##
## Entrar em celula de hazard custa 60 (nao e proibida): o inimigo desvia
## quando existe rota e atravessa quando nao existe.

const HAZARD_COST := 60

var cols: int = 0
var rows: int = 0
var cell_size: float = 64.0
var blocked: Array[bool] = []
var hazard: Array[bool] = []
var dist: Array[int] = []
var flow: Array[Vector2] = []


func setup(p_cols: int, p_rows: int, p_cell_size: float) -> void:
	cols = p_cols
	rows = p_rows
	cell_size = p_cell_size
	var n := cols * rows
	blocked.resize(n)
	blocked.fill(false)
	hazard.resize(n)
	hazard.fill(false)
	dist.resize(n)
	dist.fill(-1)
	flow.resize(n)
	flow.fill(Vector2.ZERO)


func index_of(cell: Vector2i) -> int:
	return cell.y * cols + cell.x


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < cols and cell.y < rows


func cell_of(world_pos: Vector2) -> Vector2i:
	return Vector2i(
		clampi(int(floor(world_pos.x / cell_size)), 0, cols - 1),
		clampi(int(floor(world_pos.y / cell_size)), 0, rows - 1))


func center_of(cell: Vector2i) -> Vector2:
	return Vector2(
		(float(cell.x) + 0.5) * cell_size,
		(float(cell.y) + 0.5) * cell_size)


func set_blocked(cell: Vector2i, value: bool) -> void:
	if in_bounds(cell):
		blocked[index_of(cell)] = value


func set_hazard(cell: Vector2i, value: bool) -> void:
	if in_bounds(cell):
		hazard[index_of(cell)] = value


## Dijkstra simples O(n^2) — n e pequeno (centenas), clareza vence heap.
func compute(target: Vector2i) -> void:
	dist.fill(-1)
	flow.fill(Vector2.ZERO)
	if not in_bounds(target):
		return
	var closed: Array[bool] = []
	closed.resize(cols * rows)
	closed.fill(false)
	dist[index_of(target)] = 0
	while true:
		var atual := -1
		var menor := -1
		for i in range(dist.size()):
			if not closed[i] and dist[i] >= 0 and (menor < 0 or dist[i] < menor):
				menor = dist[i]
				atual = i
		if atual < 0:
			break
		closed[atual] = true
		var celula := Vector2i(atual % cols, atual / cols)
		for vizinho in [celula + Vector2i(1, 0), celula + Vector2i(-1, 0), celula + Vector2i(0, 1), celula + Vector2i(0, -1)]:
			if not in_bounds(vizinho) or blocked[index_of(vizinho)]:
				continue
			var custo := HAZARD_COST if hazard[index_of(vizinho)] else 1
			var novo := dist[atual] + custo
			var idx := index_of(vizinho)
			if dist[idx] < 0 or novo < dist[idx]:
				dist[idx] = novo
	# Gradiente descendente: cada celula aponta para o vizinho mais barato.
	for y in range(rows):
		for x in range(cols):
			var celula := Vector2i(x, y)
			var idx := index_of(celula)
			if dist[idx] < 0 or celula == target:
				continue
			var melhor: Vector2i = celula
			var melhor_dist := dist[idx]
			for vizinho in [celula + Vector2i(1, 0), celula + Vector2i(-1, 0), celula + Vector2i(0, 1), celula + Vector2i(0, -1)]:
				if in_bounds(vizinho) and dist[index_of(vizinho)] >= 0 and dist[index_of(vizinho)] < melhor_dist:
					melhor_dist = dist[index_of(vizinho)]
					melhor = vizinho
			if melhor != celula:
				flow[idx] = (center_of(melhor) - center_of(celula)).normalized()


## Direcao de perseguicao na posicao dada. Sem campo (celula bloqueada ou
## inalcançavel), devolve o vetor para o centro da propria celula — o
## passoDeCelula do TS: mirar no centro realinha o corpo no vao da porta.
func direction_at(world_pos: Vector2) -> Vector2:
	var celula := cell_of(world_pos)
	var idx := index_of(celula)
	if flow[idx] != Vector2.ZERO:
		return flow[idx]
	return (center_of(celula) - world_pos).normalized()
