class_name Projectile
extends Area2D
## Projétil com varredura segmentada: a cada passo fisico, um raycast do
## segmento anterior→novo impede o tunneling em alta velocidade (o
## contrato do swept do TS — Laser a 1200px/s nao atravessa parede).
## Explosivo detona UMA vez (flag _dead), no impacto, no fim da vida ou
## no contato — nunca duas vezes, nunca atravessa explodindo.

const SPARK_SCENE: PackedScene = preload("res://scenes/effects/spark.tscn")
const MAX_DISTANCE := 1300.0

var direction: Vector2 = Vector2.RIGHT
var speed: float = 600.0
var damage: float = 12.0
var faction: int = 1 ## 1 = do jogador, 2 = do inimigo
var explosive: bool = false
var explosion_radius: float = 0.0
var pierce: bool = false

var _life_left: float = 2.0
var _dead: bool = false
var _hits_done: int = 0
var _last_rid: RID = RID()
var _tex: Texture2D = null
var _tint: Color = Color.WHITE
var _escala: float = 1.0

@onready var sprite: Sprite2D = $Sprite2D


func setup(p_direction: Vector2, p_speed: float, p_damage: float, p_faction: int, p_explosive: bool = false, p_radius: float = 0.0, p_pierce: bool = false, p_tex: Texture2D = null, p_tint: Color = Color.WHITE, p_escala: float = 1.0) -> void:
	direction = p_direction.normalized()
	speed = p_speed
	damage = p_damage
	faction = p_faction
	explosive = p_explosive
	explosion_radius = p_radius
	pierce = p_pierce
	_tex = p_tex
	_tint = p_tint
	_escala = p_escala
	_life_left = clampf(MAX_DISTANCE / maxf(speed, 1.0), 0.3, 3.0)


func _ready() -> void:
	rotation = direction.angle()
	if _tex != null:
		sprite.texture = _tex
		# arte de bala e vertical (ponta para cima): gira pro eixo da direcao
		if _tex.get_height() > _tex.get_width():
			sprite.rotation = PI / 2.0
	if _tint != Color.WHITE:
		sprite.modulate = _tint
	sprite.scale = Vector2(0.5, 0.5) * _escala


func _mask() -> int:
	# World(1) + Props(32) sempre; alvo conforme a faccao.
	return (1 << 0) | (1 << 5) | ((1 << 2) if faction == 1 else (1 << 1))


func _physics_process(delta: float) -> void:
	if _dead:
		return
	var from := global_position
	var to := from + direction * speed * delta
	var exclui: Array[RID] = [get_rid()]
	if _last_rid.is_valid():
		exclui.append(_last_rid)
	var params := PhysicsRayQueryParameters2D.create(from, to, _mask(), exclui)
	params.collide_with_areas = false
	params.collide_with_bodies = true
	var hit := get_world_2d().direct_space_state.intersect_ray(params)
	if not hit.is_empty():
		_resolve_hit(hit)
		return
	global_position = to
	_life_left -= delta
	if _life_left <= 0.0:
		if explosive:
			_explode_at(global_position)
		else:
			queue_free()


func _resolve_hit(hit: Dictionary) -> void:
	var pos: Vector2 = hit["position"]
	if explosive:
		_explode_at(pos)
		return
	var collider: Object = hit["collider"]
	if collider != null and collider.has_method("take_damage"):
		collider.call("take_damage", damage, faction)
		# Pierce: atravessa ate 2 inimigos (nunca parede/prop).
		if pierce and _hits_done < 2 and (collider as Node).is_in_group("enemies"):
			_hits_done += 1
			_last_rid = (collider as CollisionObject2D).get_rid()
			_spawn_spark(pos, false)
			global_position = pos + direction * 6.0
			return
	_spawn_spark(pos, false)
	queue_free()


func _explode_at(pos: Vector2) -> void:
	if _dead:
		return
	_dead = true
	var audio := get_node_or_null("/root/AudioDirector")
	if audio != null:
		audio.call("play_sfx", "explosion")
	var group := "enemies" if faction == 1 else "player"
	for alvo in get_tree().get_nodes_in_group(group):
		var node := alvo as Node2D
		if node != null and node.global_position.distance_to(pos) <= explosion_radius:
			if node.has_method("take_damage"):
				node.call("take_damage", damage, faction)
	_spawn_spark(pos, true)
	queue_free()


func _spawn_spark(pos: Vector2, big: bool) -> void:
	var spark: Node2D = SPARK_SCENE.instantiate()
	var host := get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(spark)
	spark.global_position = pos
	if big:
		spark.scale = Vector2(3.0, 3.0)
