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
	var material := _cor_do_material(collider)
	if collider != null and collider.has_method("take_damage"):
		collider.call("take_damage", damage, faction)
		# Pierce: atravessa ate 2 inimigos (nunca parede/prop).
		if pierce and _hits_done < 2 and (collider as Node).is_in_group("enemies"):
			_hits_done += 1
			_last_rid = (collider as CollisionObject2D).get_rid()
			_spawn_spark(pos, false, material[0], int(material[1]), float(material[2]))
			global_position = pos + direction * 6.0
			return
	_spawn_spark(pos, false, material[0], int(material[1]), float(material[2]))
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


## Cor e peso do impacto pelo material atingido: corpo ganha gosma
## escura e pouca, carro faísca laranja (metal), parede só poeira
## cinza em 4 partículas. O branco padrão era o spark sem cor — lia
## como "negócio branco" batendo em qualquer coisa.
func _cor_do_material(colisor: Object) -> Array:
	if colisor != null and (colisor as Node).is_in_group("enemies"):
		return [Color(0.42, 0.48, 0.30), 6, 0.8]
	if colisor != null and (colisor as Node).is_in_group("player"):
		return [Color(0.55, 0.35, 0.28), 6, 0.8]
	if colisor != null and (colisor as Node).is_in_group("props"):
		var tipo_prop := ""
		if "kind" in colisor:
			tipo_prop = str((colisor as Object).get("kind"))
		if tipo_prop == "car":
			return [Color(1.0, 0.60, 0.24), 12, 1.3]
		return [Color(0.85, 0.62, 0.32), 8, 1.0]
	return [Color(0.58, 0.55, 0.48), 4, 0.7]


func _spawn_spark(pos: Vector2, big: bool, cor: Color = Color.WHITE,
		quantidade: int = 10, escala: float = 1.0) -> void:
	var spark: Node2D = SPARK_SCENE.instantiate()
	# amount/color antes do add_child: o _ready do spark já emite.
	if spark is CPUParticles2D:
		(spark as CPUParticles2D).amount = quantidade
		(spark as CPUParticles2D).color = cor
	var host := get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(spark)
	spark.global_position = pos
	if big:
		spark.scale = Vector2(3.0, 3.0)
	elif escala != 1.0:
		spark.scale = Vector2.ONE * escala
