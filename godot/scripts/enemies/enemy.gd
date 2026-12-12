class_name Enemy
extends CharacterBody2D
## Inimigo generico guiado por EnemyData + flow field do nivel.
## Melee persegue pelo gradiente; atirador mantem distancia preferida,
## recua/strafe e atira projétil da propria faccao. Separacao entre
## corpos por empurrao suave (o empilhamento some, como no TS).

signal died(enemy: Enemy)

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectiles/projectile.tscn")
const GOSMA_TEX: Texture2D = preload("res://assets/sprites/particles/gosma_00.png")

@export var data: EnemyData

var health: float = 20.0
var dead: bool = false
var dmg_scale: float = 1.0 ## dificuldade dinâmica do nível (dano)
var speed_scale: float = 1.0 ## dificuldade dinâmica do nível (velocidade)

var _shoot_left: float = 0.0
var _contact_left: float = 0.0
var _flash_left: float = 0.0
var _lado: float = 1.0 ## lado do strafe do atirador (inverte ao bater)
var _virar_left: float = 0.0 ## cooldown da inversão de lado
var _preso_left: float = 0.0 ## tempo querendo andar sem sair do lugar
var _desvio_left: float = 0.0 ## segundos do passo lateral anti-travamento
var _desvio_dir: Vector2 = Vector2.ZERO
var _pos_anterior: Vector2 = Vector2.ZERO
var _tint_real: Color = Color.WHITE ## tint do dado levantada pro branco (o sprite nao pode ficar escuro)

@onready var body: Sprite2D = $Body
@onready var anim: BodyAnim = $BodyAnim
@onready var shape_node: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	if data == null:
		data = load("res://data/enemies/grunt.tres")
	health = data.health
	if data.sprite != null:
		body.texture = data.sprite
	var lift := 0.35 if data is BossData else 0.55
	_tint_real = data.tint.lerp(Color.WHITE, lift)
	body.modulate = _tint_real
	if data is BossData:
		body.scale *= (data as BossData).visual_scale
	anim.set_base_texture(body.texture)
	if data.sprite != null:
		for fam in ["soldier1", "survivor1", "robot1", "manBlue", "zombie1"]:
			if data.sprite.resource_path.contains("/" + fam + "_"):
				var frames: Array = []
				var completo := true
				for i in range(4):
					var wp := "res://assets/sprites/player/%s_walk%d.png" % [fam, i]
					if ResourceLoader.exists(wp):
						frames.append(load(wp))
					else:
						completo = false
				if completo:
					anim.walk_frames = frames
				break
	# Tipos desenhados do zero (gen2): ciclo de caminhada próprio
	# _walk0-3.png ao lado da base _00 (pernas de passo alternando).
	if "/gen2/" in data.sprite.resource_path:
		var base_gen2 := data.sprite.resource_path.trim_suffix("_00.png")
		var frames_gen2: Array = []
		var completo_gen2 := true
		for i in range(4):
			var wp2 := "%s_walk%d.png" % [base_gen2, i]
			if ResourceLoader.exists(wp2):
				frames_gen2.append(load(wp2))
			else:
				completo_gen2 = false
		if completo_gen2:
			anim.walk_frames = frames_gen2
	var forma := CircleShape2D.new()
	forma.radius = data.radius
	shape_node.shape = forma
	_shoot_left = randf_range(0.4, data.shoot_rate) if data.can_shoot else 0.0
	_lado = 1.0 if get_instance_id() % 2 == 0 else -1.0
	_pos_anterior = global_position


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
		body.modulate = _tint_real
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

	# Agente de crachá (Travessia): com o jogador disfarçado pelo crachá
	# roubado, para, não atira e não encosta — obedece o "registro".
	if data.registrado and float(player.get("badge_left")) > 0.0 \
			and not data.hunts_objective:
		velocity = Vector2.ZERO
		move_and_slide()
		_pos_anterior = global_position
		anim.update_anim(delta, Vector2.ZERO, yaw)
		return

	var move_dir := _direction_to(player.global_position)
	if data.can_shoot:
		if dist > maxf(data.preferred_range_max, 1.0):
			pass # avanca pelo flow
		elif dist < data.preferred_range_min:
			move_dir = (-to_player.normalized() * 0.7 + move_dir * 0.3).normalized()
		else:
			# Strafe sem cegar pro mapa: flow manda na base, o lado só
			# decora — antes o de-lado fixo raspava parede e travava.
			move_dir = (move_dir * 0.65 \
				+ to_player.normalized().orthogonal() * _lado * 0.5).normalized()
		_shoot_left -= delta
		if _shoot_left <= 0.0 and dist <= 460.0:
			_shoot_left = data.shoot_rate
			_fire_at(player.global_position)

	move_dir = _desvio_por_percepcao(move_dir)
	velocity = move_dir * data.speed * speed_scale + _separation()
	_anti_travamento(delta)
	move_and_slide()
	_inverter_lado_ao_bater(delta)
	anim.update_anim(delta, velocity, yaw)

	if dist <= data.radius + 18.0 and _contact_left <= 0.0:
		_contact_left = 0.8
		if player.has_method("take_damage"):
			player.call("take_damage", data.damage * dmg_scale, 2)
	# Encostou no cão (Bala): o fogo morde ele também — companheiro morre.
	var cao := get_tree().get_first_node_in_group("companheiros") as Node2D
	if cao != null and is_instance_valid(cao) and not bool(cao.get("dead")) \
			and _contact_left <= 0.0 \
			and global_position.distance_to(cao.global_position) <= data.radius + 24.0:
		_contact_left = 0.8
		if cao.has_method("take_damage"):
			cao.call("take_damage", data.damage * dmg_scale, 2)
	# Encostou no protegido (mensageiro da Travessia): o fogo morde ele.
	var prot := get_tree().get_first_node_in_group("objective_target") as Node2D
	if prot != null and prot != player and is_instance_valid(prot) \
			and _contact_left <= 0.0 \
			and global_position.distance_to(prot.global_position) <= data.radius + 18.0:
		_contact_left = 0.8
		if prot.has_method("take_damage") and not bool(prot.get("dead")):
			prot.call("take_damage", data.damage * dmg_scale, 2)


## Bateu em algo querendo andar de lado: troca o lado do strafe.
func _inverter_lado_ao_bater(delta: float) -> void:
	_virar_left = maxf(0.0, _virar_left - delta)
	if get_slide_collision_count() > 0 and _virar_left <= 0.0 and data.can_shoot:
		_lado = -_lado
		_virar_left = 0.5


## Quer andar e não saiu do lugar (porta, canto, pilha de corpos): passo
## lateral temporário pra escapar, em vez de empurrar a parede pra sempre.
func _anti_travamento(delta: float) -> void:
	if _desvio_left > 0.0:
		_desvio_left -= delta
		velocity = _desvio_dir * data.speed * speed_scale + _separation()
		return
	if velocity.length() > 20.0:
		# Limiar relativo: inimigo lento anda ~1,3px/frame sem estar preso.
		var esperado := velocity.length() * delta
		if global_position.distance_to(_pos_anterior) < esperado * 0.25:
			_preso_left += delta
		else:
			_preso_left = 0.0
		if _preso_left >= 0.8:
			_preso_left = 0.0
			_desvio_left = 0.6
			_desvio_dir = velocity.normalized().orthogonal() * _lado
			_lado = -_lado ## próxima vez tenta o outro lado
	_pos_anterior = global_position


func _direction_to(target: Vector2) -> Vector2:
	var level := get_tree().get_first_node_in_group("level")
	if level == null:
		return (target - global_position).normalized()
	if data != null and data.hunts_objective and level.has_method("flow_direction_to"):
		return level.call("flow_direction_to", global_position, target)
	var flu := Vector2.ZERO
	if level.has_method("flow_direction"):
		flu = level.call("flow_direction", global_position, target)
	# Perto do alvo o flow perde resolução de célula (devolve o centro da
	# própria célula e o inimigo parava olhando a 30px do jogador): perto
	# assim, vai direto; longe, o flow manda.
	var dist_alvo := global_position.distance_to(target)
	if flu.length() < 0.1 or dist_alvo < 64.0:
		return (target - global_position).normalized()
	if dist_alvo < 96.0:
		return (flu + (target - global_position).normalized()).normalized()
	return flu


## Desvio por percepção: o flow só conhece parede, não prop — raio curto
## à frente; batendo, vira pro lado livre em vez de empurrar o caixote.
func _desvio_por_percepcao(dir: Vector2) -> Vector2:
	if dir.length() < 0.1 or _livre_a_frente(dir, 56.0):
		return dir
	# Lados primeiro; atrás de prop largo os dois lados batem também —
	# ângulos maiores (quase voltar) acham a saída que o flow queria.
	for angulo in [0.95, -0.95, 1.9, -1.9]:
		var desvio := dir.rotated(angulo)
		if _livre_a_frente(desvio, 48.0):
			return desvio
	return dir


func _livre_a_frente(dir: Vector2, alcance: float) -> bool:
	var consulta := PhysicsRayQueryParameters2D.create(
		global_position, global_position + dir * alcance, collision_mask)
	consulta.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(consulta).is_empty()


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


func _sfx(slug: String) -> void:
	var audio := get_node_or_null("/root/AudioDirector")
	if audio != null:
		audio.call("play_sfx", slug)


func _fire_at(target: Vector2) -> void:
	anim.recoil(2.0)
	_sfx("spit" if data.goo_color.a > 0.0 else "enemyShoot")
	var dir := (target - global_position).normalized().rotated(randf_range(-0.06, 0.06))
	var p: Projectile = PROJECTILE_SCENE.instantiate()
	var cuspe := data.goo_color.a > 0.0
	p.setup(dir, data.bullet_speed, data.damage * dmg_scale, 2, false, 0.0, false, null,
		data.goo_color if cuspe else Color.WHITE, 1.8 if cuspe else 1.0)
	var host := get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(p)
	p.global_position = global_position + dir * (data.radius + 6.0)


## Gosma do hit/morte: borrifo curto (voa e apaga) + decalque no chao
## que fica alguns segundos. Pool simples pelo grupo "goo" (teto 40).
func _gosma(qtd: int, decalque: bool = false) -> void:
	if data == null or data.goo_color.a <= 0.0:
		return
	var host := get_tree().current_scene
	if host == null:
		host = get_tree().root
	var existentes := get_tree().get_nodes_in_group("goo")
	while existentes.size() > 40:
		(existentes[0] as Node).queue_free()
		existentes.remove_at(0)
	var cor_base := data.goo_color.lerp(Color8(106, 122, 90), 0.45) ## #6A7A5A: dessatura a gosma
	var spray_qtd := mini(qtd, 2) if not decalque else qtd ## hit contido em 2; morte mantem o contador
	for i in range(spray_qtd):
		var s := Sprite2D.new()
		s.texture = GOSMA_TEX
		var cor := cor_base
		cor.a = 0.55
		s.modulate = cor
		s.rotation = randf() * TAU
		s.scale = Vector2.ONE * randf_range(0.28, 0.4)
		host.add_child(s)
		s.add_to_group("goo")
		s.global_position = global_position + Vector2(randf_range(-12.0, 12.0), randf_range(-12.0, 12.0))
		var destino := s.global_position + Vector2(randf_range(-28.0, 28.0), randf_range(-28.0, 28.0))
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(s, "global_position", destino, 0.32)
		tw.tween_property(s, "modulate:a", 0.0, 0.32)
		tw.chain().tween_callback(s.queue_free)
	if decalque:
		var d := Sprite2D.new()
		d.texture = GOSMA_TEX
		var cor2 := cor_base
		cor2.a = 0.30
		d.modulate = cor2
		d.scale = Vector2(0.9, 0.55)
		d.rotation = randf() * TAU
		host.add_child(d)
		d.add_to_group("goo")
		d.global_position = global_position
		var tw2 := create_tween()
		tw2.tween_interval(4.0)
		tw2.tween_property(d, "modulate:a", 0.0, 0.8)
		tw2.tween_callback(d.queue_free)


## from_faction 1 = dano do jogador (projétil/explosao dele).
func take_damage(amount: float, from_faction: int = 0) -> void:
	if dead or from_faction != 1:
		return
	health = maxf(0.0, health - amount)
	_flash_left = 0.09
	body.modulate = Color(2.2, 1.4, 1.2)
	anim.punch()
	_gosma(3)
	if health <= 0.0:
		_gosma(5, true)
		dead = true
		died.emit(self)
		# Corpo cai antes de sumir (play_death) — o sinal ja saiu, ento o
		# gate de fase/onda nao espera o visual.
		shape_node.set_deferred("disabled", true)
		anim.play_death()
		get_tree().create_timer(0.35).timeout.connect(Callable(self, "queue_free"))
