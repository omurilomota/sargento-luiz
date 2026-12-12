extends Node2D
## Cache de exploração no chão (casa/parque da Cidade): sprite montado
## pelo nível (tex_path/tinta antes do add_child) e coleta por proximidade.

signal coletado(pickup: Node2D)

var tex_path: String = "res://assets/sprites/ui/large_bullet.png"
var tinta: Color = Color.WHITE

var _t: float = 0.0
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
	if _spr != null:
		_spr.position.y = sin(_t * 3.0) * 3.0
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null and global_position.distance_to(player.global_position) <= 34.0:
		coletado.emit(self)
		queue_free()
