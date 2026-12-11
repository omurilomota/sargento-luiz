class_name ClassData
extends Resource
## Classe do jogador (fonte: CLASSES em src/systems/classes.ts).
## Dado puro: multiplicadores e sprite — a aplicacao mora no Player.

@export var class_id: String = "soldado"
@export var display_name: String = "SOLDADO"
@export var desc: String = "+15% dano"
@export var color: Color = Color(0.478, 0.604, 0.416)
@export var sprite_base: String = "soldier1" ## prefixo dos PNGs em assets/sprites/player/
@export var damage_mult: float = 1.15
@export var speed_mult: float = 1.0
@export var reload_mult: float = 1.0 ## <1 recarrega mais rapido (ROBO 0.8 = +20%)
@export var health_per_second: float = 0.0 ## MEDICO: vida/s durante o combate
