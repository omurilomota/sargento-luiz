extends Node
## Teste do gameplay travado: a intro nao pode deixar o boneco estatico.
## Cliques sobre a caixa de dialogo avancam a fala, tecla de movimento
## pula a intro e o player anda de verdade (posicao muda sob move_right).
##   godot --headless --path godot res://tests/gameplay_test.tscn

var _falhas: Array[String] = []


func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK   ", label)
	else:
		_falhas.append(label)
		print("FALHA ", label)


func _clicar_em(pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	ev.global_position = pos
	get_viewport().push_input(ev)
	await get_tree().process_frame


func _tecla(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	get_viewport().push_input(ev)
	await get_tree().process_frame


func _ready() -> void:
	await get_tree().process_frame
	var cena: PackedScene = load("res://scenes/levels/cidade_ruinas.tscn")
	var nivel: Node2D = cena.instantiate()
	add_child(nivel)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var player := nivel.get_node("Player") as Node2D
	var painel := nivel.get_node("HUD/Root/DialoguePanel") as Control

	_check(painel.get_global_rect().size.x > 900.0,
		"caixa de dialogo tem largura de tela (anchor_right)")
	_check(String(nivel.get("state")) == "intro" and not player.is_physics_processing(),
		"nasce na intro com fisica desligada")

	# Clique sobre a propria caixa de dialogo: 1o completa o typewriter,
	# 2o avanca a fala — ate as 3 falas abrirem o combate.
	for i in range(40):
		await _clicar_em(painel.get_global_rect().get_center())
		if String(nivel.get("state")) == "wave":
			break
	_check(String(nivel.get("state")) == "explore", "cliques na dialogo abrem a exploração")
	_check(player.is_physics_processing(), "fisica do player ligada apos a intro")

	var antes := player.global_position
	Input.action_press("move_right")
	for i in range(30):
		await get_tree().physics_frame
	Input.action_release("move_right")
	_check(player.global_position.x > antes.x + 20.0, "player anda com move_right segurado")

	# Tecla de movimento pula a intro de uma fase generica (PhaseLevel).
	var cena2: PackedScene = load("res://scenes/levels/rodovia.tscn")
	var nivel2: Node2D = cena2.instantiate()
	add_child(nivel2)
	await get_tree().physics_frame
	var player2 := nivel2.get_node("Player") as Node2D
	_check(String(nivel2.get("state")) == "intro", "Rodovia tambem nasce na intro")
	await _tecla(KEY_D)
	var roads := nivel2.get_node_or_null("Roads") as TileMapLayer
	_check(roads != null and roads.get_used_cells().size() >= 60,
		"Rodovia tem a estrada de asfalto desenhada")
	_check(String(nivel2.get("state")) == "combat", "tecla D pula a intro da Rodovia")
	_check(player2.is_physics_processing(), "player da Rodovia com fisica ligada")

	# Cápsulas (V3): tiros ranged deixam cápsula no chão, sob o teto do grupo.
	var ctrl_casq: WeaponController = player.get_node("WeaponController")
	for i in range(3):
		ctrl_casq.try_shoot(Vector2.RIGHT, player.global_position + Vector2(30, 0))
		await get_tree().create_timer(0.4).timeout
	await get_tree().process_frame
	var cascas := get_tree().get_nodes_in_group("casings")
	_check(cascas.size() >= 1, "tiros ranged deixam capsulas no chao (grupo casings >= 1)")
	_check(cascas.size() <= 60, "grupo casings respeita o teto de 60")

	if _falhas.is_empty():
		print("GAMEPLAY TEST GODOT OK")
		get_tree().quit(0)
	else:
		push_error("GAMEPLAY TEST GODOT FALHAS: %d" % _falhas.size())
		get_tree().quit(1)
