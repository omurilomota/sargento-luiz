extends Node2D
## Cápsula ejetada de um disparo ranged (V3): pousa no chão ao lado da
## boca e fica lá — sem _process, sem lifetime própria. Some quando a
## cena troca (é filho dela) ou quando o teto do grupo "casings"
## libera a mais antiga (weapon_controller).

const TEX: Texture2D = preload("res://assets/sprites/ui/large_bullet.png")

var _spr: Sprite2D


func _ready() -> void:
	add_to_group("casings")
	_spr = Sprite2D.new()
	_spr.texture = TEX
	_spr.scale = Vector2(0.18, 0.18)
	_spr.rotation = randf_range(0.0, TAU)
	_spr.modulate = Color(0.85, 0.82, 0.75)
	add_child(_spr)
