extends CharacterBody2D
## Bala, o cão do parque (V3): mancando até ser tratado, depois segue o
## jogador rente e late pra zumbi fora da visão (radar sonoro). Morde quem
## encosta. Pode morrer pra sempre — a coleira vira lembrança.

signal morreu(cao: Node2D)
signal latido

var health: float = 30.0
var dead: bool = false
var curado: bool = false
var ancora: Node2D = null ## jogador que ele acompanha

var _bite_left: float = 0.0
var _bark_left: float = 0.0
var _spr: Sprite2D

const VELOCIDADE := 300.0
const ALCANCE_LATE := 300.0


func _ready() -> void:
	add_to_group("companheiros")
	_spr = Sprite2D.new()
	_spr.name = "Body"
	_spr.texture = load("res://assets/sprites/enemies/bala_00.png")
	_spr.scale = Vector2(0.55, 0.55)
	_spr.rotation = 0.25 ## mancando até ser tratado
	add_child(_spr)
	var forma := CollisionShape2D.new()
	forma.name = "CollisionShape2D"
	var circ := CircleShape2D.new()
	circ.radius = 14.0
	forma.shape = circ
	add_child(forma)


func _physics_process(delta: float) -> void:
	if dead:
		velocity = Vector2.ZERO
		return
	_bite_left = maxf(0.0, _bite_left - delta)
	_bark_left = maxf(0.0, _bark_left - delta)
	if not curado or ancora == null or not is_instance_valid(ancora):
		velocity = Vector2.ZERO
		return
	_alertar()
	_morder()
	var alvo := ancora.global_position + Vector2(-52, 18)
	var dif := alvo - global_position
	if dif.length() > 420.0:
		global_position = alvo
		dif = alvo - global_position
	velocity = dif.normalized() * VELOCIDADE if dif.length() > 64.0 else Vector2.ZERO
	move_and_slide()
	if dif.length() > 4.0:
		_spr.rotation = dif.angle() + PI / 2.0


## Late pra zumbi fora da visão (radar sonoro): o nível traduz em aviso.
func _alertar() -> void:
	if _bark_left > 0.0:
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Node2D
		if en != null and is_instance_valid(en) and not bool((en as Node).get("dead")) \
				and global_position.distance_to(en.global_position) <= ALCANCE_LATE:
			_bark_left = 6.0
			latido.emit()
			return


func _morder() -> void:
	if _bite_left > 0.0:
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Node2D
		if en != null and is_instance_valid(en) and not bool((en as Node).get("dead")) \
				and global_position.distance_to(en.global_position) <= 44.0:
			en.call("take_damage", 6.0, 1)
			_bite_left = 0.8
			return


## Fogo inimigo morde o cão (fação 2); morre uma vez só, pra sempre.
func take_damage(amount: float, from_faction: int = 0) -> void:
	if dead or from_faction != 2:
		return
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		dead = true
		remove_from_group("companheiros")
		_spr.rotation = 1.5
		_spr.modulate = Color(0.5, 0.45, 0.4)
		var forma := get_node_or_null("CollisionShape2D") as CollisionShape2D
		if forma != null:
			forma.set_deferred("disabled", true)
		morreu.emit(self)
