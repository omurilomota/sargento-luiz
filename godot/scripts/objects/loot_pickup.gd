extends Node2D
## Vasculha de exploração (V3): ficar perto enche o tempo de busca;
## sair esvazia. Quem vasculha é quieto mas lento — e fica vasculhado:
## o nível não respawna se o save já tem a flag do id_persistente.

signal coletado(pickup: Node2D)

var tex_path: String = "res://assets/sprites/ui/large_bullet.png"
var tinta: Color = Color.WHITE
var id_persistente: String = "" ## "vasculhado_<kind>_<celula>" — round-trip no save
var tempo_busca: float = 2.5 ## segundos parado vasculhando
var celula_origem: Vector2i = Vector2i.ZERO ## pra re-spawnar intercambiáveis (troca/barricada)
var desloc_origem: Vector2 = Vector2.ZERO

var _t: float = 0.0
var _progresso: float = 0.0
var _spr: Sprite2D


func _ready() -> void:
	add_to_group("pickups")
	_spr = Sprite2D.new()
	if ResourceLoader.exists(tex_path):
		_spr.texture = load(tex_path)
	_spr.modulate = tinta
	_spr.scale = Vector2(0.55, 0.55)
	add_child(_spr)


func _process(delta: float) -> void:
	_t += delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var perto := player != null \
		and global_position.distance_to(player.global_position) <= 34.0
	if perto:
		_progresso = minf(tempo_busca, _progresso + delta)
	else:
		_progresso = maxf(0.0, _progresso - delta * 1.5)
	if _spr != null:
		_spr.position.y = sin(_t * 3.0) * 3.0
		var pulso := 0.55 * (1.0 + 0.35 * (_progresso / maxf(tempo_busca, 0.01)))
		_spr.scale = Vector2(pulso, pulso)
	if perto and _progresso >= tempo_busca:
		coletado.emit(self)
		queue_free()
