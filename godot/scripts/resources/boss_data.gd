class_name BossData
extends EnemyData
## EnemyData + comportamento de chefao. is_static = estrutura que nao se
## move (TORRE, TRANSFORMADOR, NUCLEO): atira em leque plantado. can_charge
## liga a investida telegrafada do executor (boss.gd).

@export var is_static: bool = false
@export var can_charge: bool = true
@export var enrage_below: float = 0.4
@export var visual_scale: float = 1.0 ## escala do sprite (assinatura por chefe)
@export var summon_path: String = "" ## reforços invocados nos marcos de HP
@export var summon_count: int = 2
@export var aimed_every: float = 0.0 ## segundos entre tiros únicos telegrafados (0 = desligado)
