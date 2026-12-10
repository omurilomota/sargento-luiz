class_name PhaseData
extends Resource
## Dados de uma fase (fonte: PHASES em src/config.ts, extraidos na
## migracao e conferidos contra o TS). O diretor de objetivo e o
## PhaseLevel leem daqui — fase nova e .tres novo, nao script novo.

@export var phase_name: String = ""
@export var map_key: String = ""
@export var hazard: String = "none"
@export var objective: String = "clear" ## clear|survive|destroy|protect|reach|collect
@export var objective_target: int = 0
@export var waves: int = 3
@export var difficulty: float = 1.0
@export var enemy_pool: Array = [] ## caminhos res://data/enemies/*.tres
@export var boss_path: String = ""
@export var boss_queue: Array = [] ## fase final: desfile de chefes em ordem
