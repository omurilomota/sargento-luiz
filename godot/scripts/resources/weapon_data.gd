class_name WeaponData
extends Resource
## Dados de uma arma (fonte: WEAPONS em src/config.ts do projeto TS).
## O estado mutavel (ammo, recarga) NAO mora aqui — ver WeaponController.

## spread = meio-cone em radianos (offset maximo do tiro em relacao a mira).
@export var weapon_name: String = "Pistola"
@export var damage: float = 12.0
@export var shoot_rate: float = 0.35 ## segundos entre disparos
@export var bullet_speed: float = 600.0
@export var bullet_count: int = 1
@export var spread: float = 0.0
@export var magazine_size: int = 10
@export var reload_time: float = 1.2
@export var price: int = 30
@export var explosive: bool = false
@export var explosion_radius: float = 0.0
@export var pierce: bool = false ## atravessa ate 2 inimigos extras
@export var melee: bool = false ## Destruidor: arco corpo a corpo, sem municao
@export var melee_range: float = 0.0
@export var melee_arc: float = 0.0 ## radianos cheios do arco
@export var pose: String = "gun" ## stand | hold | gun | machine | silencer | reload
@export var projectile_tint: Color = Color(1, 1, 1) ## tinta da bala (laser/raios/gel)
@export var projectile_scale: float = 1.0
