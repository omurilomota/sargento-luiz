extends Node
## Teste de contratos do Sprint 1 (core). Roda como cena:
##   godot --headless --path godot res://tests/core_test.tscn
## Exit 0 = todos os contratos; exit 1 = pelo menos um FALHA (nomeado).
## Contratos: recursos de dados, flow field contornando parede, tiro com
## varredura acertando inimigo, ammo por arma e i-frame do jogador.

var _falhas: Array[String] = []


func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK   ", label)
	else:
		_falhas.append(label)
		print("FALHA ", label)


func _ready() -> void:
	_testar_recursos()
	_testar_flow_field()
	await _testar_tiro_e_dano()
	if _falhas.is_empty():
		print("CORE TEST GODOT OK")
		get_tree().quit(0)
	else:
		push_error("CORE TEST GODOT FALHAS: %d" % _falhas.size())
		get_tree().quit(1)


func _testar_recursos() -> void:
	var pistola: WeaponData = load("res://data/weapons/pistola.tres")
	_check(pistola != null and pistola.damage == 12.0 and pistola.magazine_size == 10,
		"pistola.tres carrega com dano 12 / pente 10 (config.ts)")
	var grunt: EnemyData = load("res://data/enemies/grunt.tres")
	_check(grunt != null and grunt.health == 20.0 and not grunt.can_shoot,
		"grunt.tres carrega melee com 20 HP")
	var spitter: EnemyData = load("res://data/enemies/spitter.tres")
	_check(spitter != null and spitter.can_shoot and spitter.preferred_range_max > spitter.preferred_range_min,
		"spitter.tres carrega atirador com faixa de distancia")


func _testar_flow_field() -> void:
	# Grade 5x5, parede vertical em x=2 exceto a porta em y=4.
	var campo := FlowField.new()
	campo.setup(5, 5, 64.0)
	for y in range(4):
		campo.set_blocked(Vector2i(2, y), true)
	campo.compute(Vector2i(0, 2))
	# Seguir o gradiente a partir de (4,2) precisa chegar ao alvo (0,2)
	# passando pela porta — nunca atravessar a coluna bloqueada.
	var celula := Vector2i(4, 2)
	var chegou := false
	for _passo in range(24):
		if celula == Vector2i(0, 2):
			chegou = true
			break
		var dir := campo.direction_at(campo.center_of(celula) + Vector2(10, 0))
		var proxima := celula + Vector2i(int(round(dir.x)), int(round(dir.y)))
		if not campo.in_bounds(proxima) or campo.blocked[campo.index_of(proxima)]:
			break
		celula = proxima
	if celula == Vector2i(0, 2):
		chegou = true
	_check(chegou, "flow field contorna a parede pela porta e chega ao alvo")


func _testar_tiro_e_dano() -> void:
	var arena := Node2D.new()
	add_child(arena)

	var player_scene: PackedScene = load("res://scenes/player/player.tscn")
	var enemy_scene: PackedScene = load("res://scenes/enemies/enemy.tscn")
	var player: Node2D = player_scene.instantiate()
	player.global_position = Vector2(0, 100)
	arena.add_child(player)

	var inimigo: Node2D = enemy_scene.instantiate()
	inimigo.set("data", load("res://data/enemies/grunt.tres"))
	inimigo.global_position = Vector2(240, 100)
	arena.add_child(inimigo)

	await get_tree().physics_frame
	await get_tree().physics_frame

	var ctrl: WeaponController = player.get_node("WeaponController")
	var vida_antes: float = inimigo.get("health")
	var atirou := ctrl.try_shoot(Vector2.RIGHT, player.global_position + Vector2(30, 0))
	_check(atirou, "controlador dispara com a pistola")
	_check(ctrl.ammo_of_current() == 9, "ammo desce para 9 apos 1 tiro (pente de 10)")

	# O projétil precisa acertar o inimigo em ate ~90 passos fisicos.
	var acertou := false
	for _i in range(90):
		await get_tree().physics_frame
		if not is_instance_valid(inimigo):
			acertou = true
			break
		if float(inimigo.get("health")) < vida_antes:
			acertou = true
			break
	_check(acertou, "projetil com varredura acerta o inimigo (sem tunneling)")

	# I-frame: dois golpes no mesmo instante contam uma vez so.
	player.call("take_damage", 10.0, 2)
	var vida_depois_1: float = player.get("health")
	player.call("take_damage", 10.0, 2)
	_check(float(player.get("health")) == vida_depois_1 and vida_depois_1 == 90.0,
		"i-frame do jogador absorve o segundo golpe simultaneo")
