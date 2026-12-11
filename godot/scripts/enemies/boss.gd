class_name Boss
extends Enemy
## Executor de padrão do chefão (o boss.ts do TS): herda movimento,
## separação, contato e morte do Enemy; o que muda é o ataque —
## leque de projéteis em vez de tiro único, investida periódica com
## aviso, e aceleração abaixo de 40% de HP. Padrões novos entram como
## dado (frações/mergulho) em vez de if por fase.

signal telegraphed(text: String)

const SUMMON_SCENE: PackedScene = preload("res://scenes/enemies/enemy.tscn")

var _charge_left: float = 0.0
var _charge_cooldown: float = 5.0
var _summon_marks: Array[float] = [0.66, 0.33] ## fracoes de HP que invocam reforcos
var _aimed_left: float = 2.5 ## relogio do tiro unico telegrafado (aimed_every)


func _physics_process(delta: float) -> void:
	if dead or data == null:
		return
	_flash_left = maxf(0.0, _flash_left - delta)
	if _flash_left <= 0.0:
		body.modulate = _tint_real
	_contact_left = maxf(0.0, _contact_left - delta)
	_charge_cooldown = maxf(0.0, _charge_cooldown - delta)

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		velocity = Vector2.ZERO
		return
	var to_player := player.global_position - global_position
	var dist := to_player.length()
	var yaw := body.rotation
	if dist > 1.0:
		yaw = to_player.angle()

	if _charge_cooldown <= 0.0 and _charge_left <= 0.0 and dist > 170.0 \
			and not ((data as BossData) != null and not (data as BossData).can_charge):
		_charge_left = 0.7
		_charge_cooldown = 5.0
		anim.punch(1.12)
		telegraphed.emit("%s AVANÇA — SAIA DA LINHA" % data.nome_mostrar().to_upper())

	var fracao := health / maxf(data.health, 1.0)
	while not _summon_marks.is_empty() and fracao < _summon_marks[0]:
		_summon_marks.pop_front()
		_invocar()
	var limiar_furia := (data as BossData).enrage_below if (data as BossData) != null else 0.4
	var multiplicador := 3.1 if _charge_left > 0.0 else (1.3 if fracao < limiar_furia else 1.0)
	_charge_left = maxf(0.0, _charge_left - delta)

	_shoot_left -= delta
	if _shoot_left <= 0.0 and dist <= 520.0:
		_shoot_left = data.shoot_rate
		_fire_at(player.global_position)

	var bd2 := data as BossData
	if bd2 != null and bd2.aimed_every > 0.0:
		_aimed_left -= delta
		if _aimed_left <= 0.0 and dist <= 620.0:
			_aimed_left = bd2.aimed_every
			anim.punch(1.1)
			_fire_at(player.global_position, true)

	velocity = _direction_to(player.global_position) * data.speed * multiplicador * speed_scale + _separation()
	if (data as BossData) != null and (data as BossData).is_static:
		velocity = Vector2.ZERO
	move_and_slide()
	anim.update_anim(delta, velocity, yaw)

	if dist <= data.radius + 18.0 and _contact_left <= 0.0:
		_contact_left = 0.9
		if player.has_method("take_damage"):
			player.call("take_damage", data.damage, 2)


## Invoca reforços do summon_path do dado ao cruzar 66%/33% do HP.
## Eles não contam como inimigo de onda (o chefe e o gate da fase).
func _invocar() -> void:
	var bd := data as BossData
	if bd == null or bd.summon_path == "":
		return
	var host := get_tree().current_scene
	if host == null:
		host = get_tree().root
	for i in range(bd.summon_count):
		var m: Node2D = SUMMON_SCENE.instantiate()
		m.set("data", load(bd.summon_path))
		host.add_child(m)
		m.global_position = global_position + Vector2(randf_range(-90.0, 90.0), randf_range(-90.0, 90.0))


## Leque do chefão: 3 projéteis acima de 70% de HP, 5 abaixo — a rampa
## de faixas do pattern do TS, sem if de fase no nível.
func _fire_at(target: Vector2, avulso: bool = false) -> void:
	anim.recoil(2.5)
	if avulso:
		var dir_avulso := (target - global_position).normalized()
		var pa: Projectile = PROJECTILE_SCENE.instantiate()
		pa.setup(dir_avulso, data.bullet_speed * 1.4, data.damage * 1.5 * dmg_scale, 2)
		var host_a := get_tree().current_scene
		if host_a == null:
			host_a = get_tree().root
		host_a.add_child(pa)
		pa.global_position = global_position + dir_avulso * (data.radius + 6.0)
		return
	var fracao := health / maxf(data.health, 1.0)
	var quantidade := 3 if fracao > 0.7 else 5
	var base := (target - global_position).normalized()
	for i in range(quantidade):
		var offset := 0.0
		if quantidade > 1:
			offset = lerpf(-0.32, 0.32, float(i) / float(quantidade - 1))
		var dir := base.rotated(offset)
		var p: Projectile = PROJECTILE_SCENE.instantiate()
		p.setup(dir, data.bullet_speed, data.damage * dmg_scale, 2)
		var host := get_tree().current_scene
		if host == null:
			host = get_tree().root
		host.add_child(p)
		p.global_position = global_position + dir * (data.radius + 8.0)
