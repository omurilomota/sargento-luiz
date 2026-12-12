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
var _sucata: bool = false ## carro baleado demais: vira sucata e fica na cena
var _flash_left: float = 0.0

@onready var body: Sprite2D = get_node_or_null("Body") as Sprite2D
@onready var shape_node: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D

const TEX_POR_KIND := {
	"crate": "res://assets/sprites/tiles/tile_129.png",
	"barrel": "res://assets/sprites/props/barril_00.png",
	"car": "res://assets/sprites/props/carro_00.png",
	"nest": "res://assets/sprites/tiles/tile_181.png",
	"rocket": "res://assets/sprites/props/foguete.png",
	"tree": "res://assets/sprites/props/arvore_00.png",
	"fuel": "res://assets/sprites/props/combustivel_00.png",
}


## Cenas packadas fora do editor podem vir sem os filhos da instância
## (o loader descarta os registros duplicados de unique_id). Recria
## Body/CollisionShape2D que faltarem, com a arte do kind.
func _garantir_filhos() -> void:
	if get_node_or_null("Body") == null:
		var s := Sprite2D.new()
		s.name = "Body"
		var caminho := str(TEX_POR_KIND.get(kind, "res://assets/sprites/tiles/tile_129.png"))
		if ResourceLoader.exists(caminho):
			s.texture = load(caminho)
		s.scale = Vector2(0.45, 0.45) if kind == "car" else Vector2(0.14, 0.14) if kind == "rocket" else Vector2(0.8, 0.8)
		add_child(s)
	if get_node_or_null("CollisionShape2D") == null:
		var c := CollisionShape2D.new()
		c.name = "CollisionShape2D"
		add_child(c)


func _ready() -> void:
	_garantir_filhos()
	# Mesmo pack fora do editor das cenas: duplicado vira inerte
	# (invisível/desabilitado) — remover apagava o nó mantido junto.
	# Aqui o ÚLTIMO é o snapshot com a textura do builder (carro/barril),
	# então a varredura é de trás pra frente mantendo o último par.
	var vistos := {}
	var objetos := {}
	var filhos := get_children()
	filhos.reverse()
	for f in filhos:
		if objetos.has(f.get_instance_id()):
			continue
		objetos[f.get_instance_id()] = true
		var chave := f.name + "|" + f.get_class()
		if not vistos.has(chave):
			vistos[chave] = true
			continue
		if f is Sprite2D:
			(f as Sprite2D).visible = false
		elif f is CollisionShape2D:
			(f as CollisionShape2D).disabled = true
		else:
			f.process_mode = Node.PROCESS_MODE_DISABLED
	body = get_node_or_null("Body") as Sprite2D
	shape_node = get_node_or_null("CollisionShape2D") as CollisionShape2D
	# O merge do loader pode manter a textura-base (caixa) no lugar da
	# do kind (carro/barril): força textura/escala do kind no ready.
	var tex_kind := str(TEX_POR_KIND.get(kind, ""))
	if tex_kind != "" and ResourceLoader.exists(tex_kind):
		body.texture = load(tex_kind)
	body.scale = Vector2(0.45, 0.45) if kind == "car" else Vector2(0.14, 0.14) if kind == "rocket" else Vector2(0.8, 0.8)
	body.modulate = Color.WHITE
	match kind:
		"barrel":
			max_health = 20.0
			prop_radius = 20.0
		"car":
			max_health = 80.0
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
			body.modulate = _cor_do_carro() if kind == "car" else Color.WHITE


## Fuligem progressiva do carro: escurece em terços conforme apanha —
## a vida dele aparece antes de virar sucata (não parece mais infinito).
func _cor_do_carro() -> Color:
	if _sucata:
		return Color(0.32, 0.30, 0.28)
	var frac := clampf(health / maxf(max_health, 1.0), 0.0, 1.0)
	if frac >= 0.67:
		return Color.WHITE
	var tom := lerpf(0.62, 1.0, (frac - 0.34) / 0.33) if frac >= 0.34 \
		else lerpf(0.35, 0.62, frac / 0.34)
	return Color(tom, tom * 0.97, tom * 0.92)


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
	if kind == "car":
		# Carro não é mais infinito: baleado pelo jogador, vira sucata.
		_flash_left = 0.06
		body.modulate = Color(1.8, 1.5, 1.2)
		if not _sucata and from_faction == 1:
			health -= amount
			if health <= 0.0:
				_virar_sucata()
		return
	if kind == "tree":
		_flash_left = 0.06
		body.modulate = Color(1.8, 1.5, 1.2)
		return
	if from_faction != 1 and not (kind == "rocket" and from_faction == 2):
		return
	health -= amount
	_flash_left = 0.09
	body.modulate = Color(2.0, 1.6, 1.2)
	# Barril so detona ao zerar o HP (regra do damageProp do TS);
	# o estrago leve so racha — nunca explode de raspao.
	if health <= 0.0:
		_break()


## Sucata: escura, torta, continua obstáculo — mas acabou a perfeição.
func _virar_sucata() -> void:
	_sucata = true
	body.modulate = Color(0.32, 0.30, 0.28)
	body.rotation += 0.12
	_spawn_spark()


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
