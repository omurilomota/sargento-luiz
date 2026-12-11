extends CharacterBody2D
## NPC de evento (Fernando/Júlio/Doutor): acompanha o jogador a 56px,
## tem vida e morre por fogo inimigo (o Júlio pode morrer no Castelo).
## Criado por código pelo nível (sprite + colisão montados na spawn).

signal died(npc: Node)

var health: float = 60.0
var dead: bool = false
var ancora: Node2D = null ## jogador que ele acompanha

@onready var corpo: Sprite2D = $Body


func _physics_process(_delta: float) -> void:
	if dead or ancora == null or not is_instance_valid(ancora):
		velocity = Vector2.ZERO
		return
	var alvo := ancora.global_position + Vector2(56, 0)
	var dif := alvo - global_position
	velocity = dif.normalized() * 135.0 if dif.length() > 72.0 else Vector2.ZERO
	move_and_slide()
	if dif.length() > 1.0:
		corpo.rotation = dif.angle()


## from_faction 2 = fogo inimigo (o jogador não fere NPC aliado).
func take_damage(amount: float, from_faction: int = 0) -> void:
	if dead or from_faction != 2:
		return
	health = maxf(0.0, health - amount)
	corpo.modulate = Color(2.2, 1.4, 1.2)
	get_tree().create_timer(0.09).timeout.connect(func() -> void:
		if is_instance_valid(corpo):
			corpo.modulate = Color.WHITE)
	if health <= 0.0:
		dead = true
		died.emit(self)
		var forma := get_node_or_null("CollisionShape2D") as CollisionShape2D
		if forma != null:
			forma.set_deferred("disabled", true)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(corpo, "rotation", corpo.rotation + 1.4, 0.6)
		tw.tween_property(corpo, "modulate:a", 0.35, 0.6)
