class_name Enemy
extends CharacterBody2D
## Inimigo generico guiado por EnemyData + flow field do nivel.
## Melee persegue pelo gradiente; atirador mantem distancia preferida,
## recua/strafe e atira projétil da propria faccao. Separacao entre
## corpos por empurrao suave (o empilhamento some, como no TS).

signal died(enemy: Enemy)

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectiles/projectile.tscn")

@export var data: EnemyData

var health: float = 20.0
var dead: bool = false

var _shoot_left: float = 0.0
var _contact_left: float = 0.0
var _flash_left: float = 0.0

@onready var body: Sprite2D = $Body
@onready var anim: BodyAnim = $BodyAnim
@onready var shape_node: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	if data == null:
		data = load("res://data/enemies/grunt.tres")
	health = data.health
	if data.sprite != null:
		body.texture = data.sprite
	body.modulate = data.tint
	var forma := CircleShape2D.new()
	forma.radius = data.radius
	shape_node.shape = forma
	_shoot_left = randf_range(0.4, data.shoot_rate) if data.can_shoot else 0.0


func _target_node() -> Node2D:
	if data != null and data.hunts_objective:
		var objetivo := get_tree().get_first_node_in_group("objective_target") as Node2D
		if objetivo != null:
			return objetivo
	return get_tree().get_first_node_in_group("player") as Node2D


func _physics_process(delta: float) -> void:
	if dead or data == null:
		return
	_flash_left = maxf(0.0, _flash_left - delta)
	if _flash_left <= 0.0:
		body.modulate = data.tint
	_contact_left = maxf(0.0, _contact_left - delta)

	var player := _target_node()
	if player == null:
		velocity = Vector2.ZERO
		return
	var to_player := player.global_position - global_position
	var dist := to_player.length()
	var yaw := body.rotation
	if dist > 1.0:
		yaw = to_player.angle()

	var move_dir := _direction_to(player.global_position)
	if data.can_shoot:
		if dist > maxf(data.preferred_range_max, 1.0):
			pass # avanca pelo flow
		elif dist < data.preferred_range_min:
			move_dir = -to_player.normalized()
		else:
			var lado := 1.0 if get_instance_id() % 2 == 0 else -1.0
			move_dir = to_player.normalized().orthogonal() * lado * 0.45
		_shoot_left -= delta
		if _shoot_left <= 0.0 and dist <= 460.0:
			_shoot_left = data.shoot_rate
			_fire_at(player.global_position)

	velocity = move_dir * data.speed + _separation()
	move_and_slide()
	anim.update_anim(delta, velocity, yaw)

	if dist <= data.radius + 18.0 and _contact_left <= 0.0:
		_contact_left = 0.8
		if player.has_method("take_damage"):
			player.call("take_damage", data.damage, 2)


func _direction_to(target: Vector2) -> Vector2:
	var level := get_tree().get_first_node_in_group("level")
	if level == null:
		return (target - global_position).normalized()
	if data != null and data.hunts_objective and level.has_method("flow_direction_to"):
		return level.call("flow_direction_to", global_position, target)
	if level.has_method("flow_direction"):
		return level.call("flow_direction", global_position, target)
	return (target - global_position).normalized()


func _separation() -> Vector2:
	var empurrao := Vector2.ZERO
	for outro in get_tree().get_nodes_in_group("enemies"):
		var o := outro as Node2D
		if o == null or o == self:
			continue
		var d := global_position - o.global_position
		var dist := d.length()
		if dist > 0.1 and dist < 48.0:
			empurrao += d.normalized() * (48.0 - dist) * 2.0
	return empurrao


func _fire_at(target: Vector2) -> void:
	anim.recoil(2.0)
	var dir := (target - global_position).normalized().rotated(randf_range(-0.06, 0.06))
	var p: Projectile = PROJECTILE_SCENE.instantiate()
	p.setup(dir, data.bullet_speed, data.damage, 2)
	var host := get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(p)
	p.global_position = global_position + dir * (data.radius + 6.0)


## from_faction 1 = dano do jogador (projétil/explosao dele).
func take_damage(amount: float, from_faction: int = 0) -> void:
	if dead or from_faction != 1:
		return
	health = maxf(0.0, health - amount)
	_flash_left = 0.09
	body.modulate = Color(2.2, 1.4, 1.2)
	anim.punch()
	if health <= 0.0:
		dead = true
		died.emit(self)
		# Corpo cai antes de sumir (play_death) — o sinal ja saiu, ento o
		# gate de fase/onda nao espera o visual.
		shape_node.set_deferred("disabled", true)
		anim.play_death()
		get_tree().create_timer(0.35).timeout.connect(Callable(self, "queue_free"))
