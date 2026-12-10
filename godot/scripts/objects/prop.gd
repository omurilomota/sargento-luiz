class_name Prop
extends StaticBody2D
## Prop destrutível do mapa: caixote (vira moeda), barril (explosivo com
## reação em cadeia) e carro (cobertura permanente — HP infinito e o
## sprite nunca some, contrato do playtest do TS). Bloqueia movimento e
## projétil (camada Props); o dano é da facção do jogador (1).

signal destroyed(prop: Prop)

const SPARK_SCENE: PackedScene = preload("res://scenes/effects/spark.tscn")
const CHAIN_RADIUS := 130.0

@export var kind: String = "crate" ## crate | barrel | car
@export var prop_radius: float = 24.0

var max_health: float = 20.0
var health: float = 20.0

var _dead: bool = false
var _flash_left: float = 0.0

@onready var body: Sprite2D = $Body
@onready var shape_node: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	match kind:
		"barrel":
			max_health = 12.0
			prop_radius = 20.0
		"car":
			max_health = 99999.0
			prop_radius = 34.0
		"nest":
			max_health = 60.0
			prop_radius = 28.0
		"rocket":
			max_health = 300.0
			prop_radius = 30.0
		"tree":
			max_health = 99999.0
			prop_radius = 20.0
		"fuel":
			max_health = 99999.0
			prop_radius = 28.0
		_:
			max_health = 20.0
			prop_radius = 26.0
	health = max_health
	var forma := CircleShape2D.new()
	forma.radius = prop_radius
	shape_node.shape = forma


func _process(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			body.modulate = Color.WHITE


func take_damage(amount: float, from_faction: int = 0) -> void:
	if _dead:
		return
	# Regras por kind (contratos do TS): combustivel e intocavel (a fase
	# nao pode ficar impossivel); foguete so toma dano de inimigo (o tiro
	# do jogador nao fere a propria protecao); carro/arvore sao cobertura
	# permanente — a bala morre, o blocker fica.
	if kind == "fuel":
		return
	if kind == "rocket" and from_faction != 2:
		return
	if kind == "car" or kind == "tree":
		_flash_left = 0.06
		body.modulate = Color(1.8, 1.5, 1.2)
		return
	if from_faction != 1 and not (kind == "rocket" and from_faction == 2):
		return
	health -= amount
	_flash_left = 0.09
	body.modulate = Color(2.0, 1.6, 1.2)
	if kind == "barrel" or health <= 0.0:
		_break()


func _break() -> void:
	if _dead:
		return
	_dead = true
	if kind == "barrel":
		_explode_chain()
	_spawn_spark()
	destroyed.emit(self)
	queue_free()


func _explode_chain() -> void:
	for alvo in get_tree().get_nodes_in_group("enemies"):
		var e := alvo as Node2D
		if e != null and e.global_position.distance_to(global_position) <= CHAIN_RADIUS:
			if e.has_method("take_damage"):
				e.call("take_damage", 35.0, 1)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null and player.global_position.distance_to(global_position) <= CHAIN_RADIUS:
		if player.has_method("take_damage"):
			player.call("take_damage", 20.0, 2)
	for outro in get_tree().get_nodes_in_group("props"):
		var p := outro as Prop
		if p != null and p != self and not p._dead and p.kind == "barrel" \
				and p.global_position.distance_to(global_position) <= CHAIN_RADIUS:
			p._break()


func _spawn_spark() -> void:
	var spark: Node2D = SPARK_SCENE.instantiate()
	var host := get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(spark)
	spark.global_position = global_position
	if kind == "barrel":
		spark.scale = Vector2(4.0, 4.0)
