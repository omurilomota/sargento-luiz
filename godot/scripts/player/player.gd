class_name Player
extends CharacterBody2D
## Jogador P1: move com WASD, mira com o mouse, dash da invulnerabilidade
## curta. A pose do corpo vem da familia da arma equipada (as 6 poses do
## Kenney nao sao frames de animacao — o corpo gira para a mira).

signal died
signal health_changed(value: float, maximum: float)

const POSE_PATHS := {
	"stand": "res://assets/sprites/player/manBlue_stand.png",
	"hold": "res://assets/sprites/player/manBlue_hold.png",
	"gun": "res://assets/sprites/player/manBlue_gun.png",
	"machine": "res://assets/sprites/player/manBlue_machine.png",
	"silencer": "res://assets/sprites/player/manBlue_silencer.png",
	"reload": "res://assets/sprites/player/manBlue_reload.png",
}
const SLICE_WEAPONS := [
	"res://data/weapons/pistola.tres",
	"res://data/weapons/shotgun.tres",
	"res://data/weapons/metralhadora.tres",
]

@export var speed: float = 230.0
@export var max_health: float = 100.0

var health: float = 100.0
var dead: bool = false

var _invuln_left: float = 0.0
var _flash_left: float = 0.0
var _dash_left: float = 0.0
var _dash_cd_left: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _poses: Dictionary = {}

@onready var body: Sprite2D = $Body
@onready var muzzle: Marker2D = $Muzzle
@onready var controller: WeaponController = $WeaponController


func _ready() -> void:
	health = max_health
	for key in POSE_PATHS:
		_poses[key] = load(POSE_PATHS[key])
	var armas: Array = []
	for caminho in SLICE_WEAPONS:
		armas.append(load(caminho))
	controller.setup(armas)
	body.texture = _poses.get("gun", body.texture)
	health_changed.emit(health, max_health)


func _physics_process(delta: float) -> void:
	if dead:
		velocity = Vector2.ZERO
		return
	_invuln_left = maxf(0.0, _invuln_left - delta)
	_dash_cd_left = maxf(0.0, _dash_cd_left - delta)
	_dash_left = maxf(0.0, _dash_left - delta)

	var move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var aim := get_global_mouse_position() - global_position
	if aim.length() > 1.0:
		body.rotation = aim.angle()

	if Input.is_action_just_pressed("dash") and _dash_cd_left <= 0.0 and move != Vector2.ZERO:
		_dash_dir = move.normalized()
		_dash_left = 0.18
		_dash_cd_left = 0.9
		_invuln_left = maxf(_invuln_left, 0.25)

	if _dash_left > 0.0:
		velocity = _dash_dir * speed * 2.6
	else:
		velocity = move * speed
	move_and_slide()

	if Input.is_action_pressed("shoot") and aim.length() > 1.0:
		controller.try_shoot(aim.normalized(), muzzle.global_position)
	if Input.is_action_just_pressed("reload"):
		controller.start_reload()
	if Input.is_action_just_pressed("weapon_prev"):
		# ciclo reverso simples: volta uma casa
		var n := controller.weapons.size()
		if n > 0:
			controller.switch_to((controller.current_index - 1 + n) % n)
	for i in range(1, 10):
		if Input.is_action_just_pressed("weapon_%d" % i):
			controller.switch_to(i - 1)

	_update_pose()
	_update_flash(delta)


func _update_pose() -> void:
	var w := controller.current()
	if w == null:
		return
	var pose := "reload" if controller.is_reloading() else w.pose
	if _poses.has(pose) and body.texture != _poses[pose]:
		body.texture = _poses[pose]


func _update_flash(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			body.modulate = Color.WHITE


## Dano de faccao 2 (inimigo/projetil dele). O i-frame vale para contato
## e projetil (contrato do TS: invencibilidade de 0,5s apos o golpe).
func take_damage(amount: float, from_faction: int = 0) -> void:
	if dead or _invuln_left > 0.0 or from_faction != 2:
		return
	health = maxf(0.0, health - amount)
	_invuln_left = 0.5
	_flash_left = 0.09
	body.modulate = Color(2.2, 0.7, 0.7)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		dead = true
		died.emit()


func heal(amount: float) -> void:
	if dead:
		return
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)
