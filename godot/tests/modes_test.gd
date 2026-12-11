extends Node
## Teste dos modos novos (headless): LOCAL spawna P2 das setas que anda;
## COMPETITIVO mantem bots que pagam moedas ao morrer; upgrade de loja
## acumula no RunState e compoe o multiplicador de classe.
##   godot --headless --path godot res://tests/modes_test.tscn

var _falhas: Array[String] = []


func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK   ", label)
	else:
		_falhas.append(label)
		print("FALHA ", label)


func _ready() -> void:
	await get_tree().process_frame
	var run := get_node_or_null("/root/RunState")
	_check(run != null, "RunState presente")

	# --- LOCAL 2P na Cidade ---
	run.set("mode", "local")
	run.set("class_id", "soldado")
	run.call("reset_upgrades")
	var cena: PackedScene = load("res://scenes/levels/cidade_ruinas.tscn")
	var nivel: Node2D = cena.instantiate()
	add_child(nivel)
	await get_tree().physics_frame
	var p2: Node2D = nivel.get("_player2")
	_check(p2 != null, "LOCAL spawna o P2")
	_check(p2 != null and bool(p2.get("is_p2")), "P2 marcado is_p2")
	nivel.call("skip_intro")
	await get_tree().physics_frame
	_check(p2 != null and p2.is_physics_processing(), "P2 com fisica ligada no combate")
	var p2_antes: Vector2 = p2.global_position
	Input.action_press("p2_move_right")
	for i in range(20):
		await get_tree().physics_frame
	Input.action_release("p2_move_right")
	_check(p2.global_position.x > p2_antes.x + 10.0, "P2 anda com a seta direita")

	# --- upgrade de loja (estado shop direto) ---
	nivel.set("state", "shop")
	nivel.set("coins", 200)
	var player := nivel.get_node("Player") as Node2D
	var mult_antes := float(player.get_node("WeaponController").get("class_damage_mult"))
	nivel.call("buy_upgrade", "damage")
	_check(int(run.get("up_damage")) == 1, "compra de dano acumula no RunState")
	_check(int(nivel.get("coins")) == 120, "dano custa 80 moedas")
	var mult_depois := float(player.get_node("WeaponController").get("class_damage_mult"))
	_check(mult_depois > mult_antes * 1.09, "dano da run compoe sobre a classe")
	# Engasgo/condicao: tiros repetidos (cooldown e pente forcados).
	var ctrl := player.get_node("WeaponController")
	var chave_pistola := "res://data/weapons/pistola.tres"
	var engasgou := false
	for i in range(200):
		ctrl.set("_cooldown", 0.0)
		var ammo_dic: Dictionary = ctrl.get("_ammo")
		ammo_dic[chave_pistola] = 10
		ctrl.set("_ammo", ammo_dic)
		ctrl.try_shoot(Vector2.RIGHT, player.global_position + Vector2(30, 0))
		if bool(ctrl.call("is_jammed")):
			engasgou = true
			break
	_check(engasgou, "arma engasga apos muitos tiros sem recarga")
	_check(float(ctrl.call("condition_of", load(chave_pistola))) < 100.0,
		"condicao da arma desgasta com o uso")
	ctrl.call("start_reload")
	await get_tree().create_timer(1.4).timeout
	_check(not bool(ctrl.call("is_jammed")), "recarga limpa o engasgo")

	nivel.call("buy_upgrade", "shield")
	_check(int(run.get("up_shield")) == 1, "compra de escudo acumula no RunState")
	_check(int(player.get("shield_max")) == 4, "escudo maximo sobe para 4")
	nivel.set("coins", 500)
	nivel.call("buy_weapon", 1)
	var save_w := get_node_or_null("/root/SaveSystem")
	_check(save_w != null and (save_w.call("owned_weapons") as Array).has(1),
		"shotgun comprada entra na posse persistida")
	_check((ctrl.get("weapons") as Array).size() == 2, "arsenal reconstruido com 2 armas")
	nivel.call("buy_perk")
	_check(int(run.get("perk_level")) == 1 and int(run.get("up_damage")) == 2,
		"perk da escada soma no dano da run")
	nivel.set("coins", 60)
	nivel.call("buy_heal")
	_check(int(run.get("medkits")) == 1, "medkit comprado vai pro estoque")
	player.set("health", 40.0)
	player.call("usar_medkit")
	_check(float(player.get("health")) == 70.0 and int(run.get("medkits")) == 0,
		"H consome o medkit e cura 30")
	(nivel.get_node("HUD") as Node).call("show_shop", true)
	var pos_loja := player.global_position
	Input.action_press("move_right")
	for i in range(10):
		await get_tree().physics_frame
	Input.action_release("move_right")
	_check(player.global_position.distance_to(pos_loja) < 1.0,
		"com a loja aberta o jogador não anda (sem vazar input)")
	nivel.set("coins", 500)
	nivel.call("_ao_pedir_skin", 1)
	var save_skin := get_node_or_null("/root/SaveSystem")
	_check(save_skin != null and (save_skin.call("owned_skins") as Array).has(1)
		and int(save_skin.call("skin_idx")) == 1,
		"skin Deserto comprada na loja e equipada")
	var ach := get_node_or_null("/root/Achievements")
	if ach != null:
		ach.call("registrar_abate", 10, false)
	var save_node := get_node_or_null("/root/SaveSystem")
	_check(save_node != null and (save_node.get("data")["achievements"] as Array).has("first_kill"),
		"conquista de primeiro abate persistida no save")

	# --- COMPETITIVO na Rodovia ---
	run.set("mode", "competitive")
	var cena2: PackedScene = load("res://scenes/levels/rodovia.tscn")
	var nivel2: Node2D = cena2.instantiate()
	add_child(nivel2)
	await get_tree().physics_frame
	nivel2.call("skip_intro")
	var limite := Time.get_ticks_msec() + 20000
	while get_tree().get_nodes_in_group("bots").is_empty() \
			and Time.get_ticks_msec() < limite:
		await get_tree().process_frame
	var bots := get_tree().get_nodes_in_group("bots")
	_check(not bots.is_empty(), "COMPETITIVO spawna bot no campo")
	if not bots.is_empty():
		var moedas_antes := int(nivel2.get("coins"))
		bots[0].call("take_damage", 999999.0, 1)
		for i in range(10):
			await get_tree().physics_frame
		_check(int(nivel2.get("coins")) > moedas_antes, "bot morto paga moedas")

	if _falhas.is_empty():
		print("MODES TEST GODOT OK")
		get_tree().quit(0)
	else:
		push_error("MODES TEST GODOT FALHAS: %d" % _falhas.size())
		get_tree().quit(1)
