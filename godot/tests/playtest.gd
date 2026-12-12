extends Node
## Playtest roteirizado (revisão de sentido, não de erro estrito):
## joga a Cidade (intro → andar → atirar no barril → chefe → loja),
## a Rodovia (intro → pular de movimento) e o Hospital (intro + evento
## do Médico). Capturas em user://play_*.png para conferência visual.
##   godot --resolution 1280x720 --path godot res://tests/playtest.tscn

var _erros: Array[String] = []


func _check(cond: bool, label: String) -> void:
	print(("OK   " if cond else "FALHA ") + label)
	if not cond:
		_erros.append(label)


func _foto(nome: String) -> void:
	for i in range(6):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://play_%s.png" % nome)
	print("FOTO ", nome)


func _clicar(pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	ev.global_position = pos
	get_viewport().push_input(ev)
	await get_tree().process_frame


func _andar(acao: String, frames: int) -> void:
	Input.action_press(acao)
	for i in range(frames):
		await get_tree().physics_frame
	Input.action_release(acao)


func _ready() -> void:
	await get_tree().process_frame

	# ---------- CIDADE: intro com sentido ----------
	var cena_cid: PackedScene = load("res://scenes/levels/cidade_ruinas.tscn")
	var cid: Node2D = cena_cid.instantiate()
	add_child(cid)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _foto("cidade_intro")
	var painel := cid.get_node("HUD/Root/DialoguePanel") as Control
	var cliques := 0
	while String(cid.get("state")) == "intro" and cliques < 30:
		await _clicar(painel.get_global_rect().get_center())
		cliques += 1
	_check(String(cid.get("state")) == "explore", "Cidade: intro entra em exploração (sem onda)")
	var player := cid.get_node("Player") as Node2D
	var pos0 := player.global_position
	await _andar("move_right", 40)
	_check(player.global_position.x > pos0.x + 40.0, "Cidade: jogador anda de verdade")
	await _foto("cidade_andando")

	# ---------- BARRIL: tiro leve racha, tiro letal detona ----------
	var barril: Node = null
	for p in get_tree().get_nodes_in_group("props"):
		if String(p.get("kind")) == "barrel":
			barril = p
			break
	_check(barril != null, "Cidade: há barril no mapa")
	if barril != null:
		player.global_position = (barril as Node2D).global_position + Vector2(-80, 0)
		await get_tree().physics_frame
		# Corpo pro leste no mesmo frame do tiro: a ponta sai da arma pra lá.
		(player.get_node("Body") as Sprite2D).rotation = 0.0
		var ctrl: Node = player.get_node("WeaponController")
		var dir := Vector2.RIGHT
		ctrl.set("_cooldown", 0.0)
		print("BARREL_HP antes=", barril.get("health"), " boca=", player.call("_posicao_boca"))
		ctrl.try_shoot(dir, player.call("_posicao_boca"))
		for i in range(25):
			await get_tree().process_frame
		print("BARREL_HP depois1=", barril.get("health") if is_instance_valid(barril) else "sumiu")
		_check(is_instance_valid(barril) and not bool(barril.get("_dead")),
			"barril: 1 tiro da pistola não detona (HP sobrou)")
		(player.get_node("Body") as Sprite2D).rotation = 0.0
		ctrl.set("_cooldown", 0.0)
		ctrl.try_shoot(dir, player.call("_posicao_boca"))
		for i in range(30):
			await get_tree().process_frame
		print("BARREL_HP depois2=", barril.get("health") if is_instance_valid(barril) else "sumiu")
		_check(not is_instance_valid(barril), "barril: 2º tiro detona e some")
		await _foto("cidade_barril")

	# ---------- chefe -> loja ----------
	cid.call("debug_spawn_boss")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(not get_tree().get_nodes_in_group("boss").is_empty(), "VIGIA em campo")
	await _foto("cidade_chefe")
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.call("take_damage", 99999.0, 1)
	for i in range(8):
		await get_tree().process_frame
	_check(String(cid.get("state")) == "shop", "queda do chefe abre a loja")
	await _foto("cidade_loja")
	cid.queue_free()
	await get_tree().process_frame

	# ---------- RODOVIA: intro + pular andando ----------
	var cena_rod: PackedScene = load("res://scenes/levels/rodovia.tscn")
	var rod: Node2D = cena_rod.instantiate()
	add_child(rod)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _foto("rodovia_intro")
	var player_rod := rod.get_node("Player") as Node2D
	var corpo_rod := player_rod.get_node("Body") as Sprite2D
	_check(corpo_rod.is_visible_in_tree(), "Rodovia: corpo do jogador visível na árvore")
	var prop_visivel := false
	for p in rod.get_node("Props").get_children():
		for f in p.get_children():
			if f is Sprite2D and (f as Sprite2D).is_visible_in_tree():
				prop_visivel = true
	_check(prop_visivel, "Rodovia: props (carros/caixas) visíveis na árvore")
	var tecla := InputEventKey.new()
	tecla.physical_keycode = KEY_D
	tecla.pressed = true
	get_viewport().push_input(tecla)
	await get_tree().process_frame
	_check(String(rod.get("state")) == "combat", "Rodovia: tecla de movimento pula a intro")
	await _andar("move_right", 30)
	await _foto("rodovia_andando")
	rod.queue_free()
	await get_tree().process_frame

	# ---------- HOSPITAL: intro + evento do Médico ----------
	var cena_hos: PackedScene = load("res://scenes/levels/hospital.tscn")
	var hos: Node2D = cena_hos.instantiate()
	add_child(hos)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _foto("hospital_intro")
	var diflines := 0
	var painel_hos := hos.get_node("HUD/Root/DialoguePanel") as Control
	for i in range(6):
		await _clicar(painel_hos.get_global_rect().get_center())
	await _foto("hospital_medico")
	hos.queue_free()
	await get_tree().process_frame

	print("PLAYTEST_FIM erros=", _erros.size())
	get_tree().quit(1 if not _erros.is_empty() else 0)
