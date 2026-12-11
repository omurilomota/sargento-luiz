extends Node2D
## Crachá roubado no chão (Travessia): o agente registrado derruba ao
## morrer; o jogador recolhe por proximidade e ganha o disfarce.
## Visual: moeda dourada do pack com tint de areia + pulso suave.

signal coletado(pickup: Node2D)

var _t: float = 0.0
var _spr: Sprite2D


func _ready() -> void:
	add_to_group("pickups")
	_spr = Sprite2D.new()
	_spr.texture = load("res://assets/sprites/ui/coinGold.png")
	_spr.modulate = Color(0.95, 0.85, 0.55)
	_spr.scale = Vector2(0.5, 0.5)
	add_child(_spr)


func _process(delta: float) -> void:
	_t += delta
	if _spr != null:
		_spr.position.y = sin(_t * 4.0) * 4.0
		_spr.rotation = sin(_t * 2.0) * 0.25
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null and global_position.distance_to(player.global_position) <= 34.0:
		coletado.emit(self)
		queue_free()
