extends Node
## Teste do modo Travessia (slice da Cidade): ordem remixada por seed,
## agente dropa crachá e para com o jogador disfarçado, lembranças na
## loja com efeito recomposto, perda permanente do mensageiro e spawn
## por orçamento com arquétipo novo por onda.
##   godot --headless --path godot res://tests/travessia_test.tscn

var _falhas: Array[String] = []

const FLAG: String = "cidade_mensageiro_morreu"


func _check(cond: bool, label: String) -> void:
	print(("OK   " if cond else "FALHA ") + label)
	if not cond:
		_falhas.append(label)


func _save() -> Node:
	return get_node_or_null("/root/SaveSystem")


func _limpar_estado_teste() -> void:
	var save := _save()
	if save == null:
		return
	var d: Dictionary = save.get("data")
	var flags: Array = d.get("story_flags", [])
	for f in [FLAG, "dia_cidade_patio", "dia_cidade_cuspidor", "dia_cidade_rapidos",
			"dia_cidade_vigia", "dia_cidade_vigia_caiu", "dia_cracha_roubado",
			"dia_cracha_contexto", "dia_nivaldo", "dia_tiago_saque", "dia_tiago_enterro"]:
		flags.erase(f)
	var limpas: Array = []
	for f in flags:
		if not str(f).begins_with("vasculhado_"):
			limpas.append(f)
	flags = limpas
	var contadores: Dictionary = d.get("counters", {})
	contadores.erase("remorso")
	d["counters"] = contadores
	d["story_flags"] = flags
	d["diary"] = []
	save.call("save_data")
	save.call("set_lembrancas_owned", [])
	save.call("set_lembrancas_equipped", [])


func _instanciar_cidade() -> Node2D:
	var cena: PackedScene = load("res://scenes/levels/cidade_ruinas.tscn")
	var nivel: Node2D = cena.instantiate()
	add_child(nivel)
	await get_tree().physics_frame
	await get_tree().physics_frame
	nivel.call("skip_intro")
	await get_tree().physics_frame
	return nivel


func _liberar(nivel: Node2D) -> void:
	nivel.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _agente_vivo() -> Node2D:
	for e in get_tree().get_nodes_in_group("enemies"):
		var dados := (e as Node).get("data") as EnemyData
		if dados != null and dados.registrado and not bool((e as Node).get("dead")):
			return e as Node2D
	return null


func _ready() -> void:
	await _run()
	_check(_concluiu_teste(), "teste da Travessia concluiu o roteiro (sem erro no meio)")
	if _falhas.is_empty():
		print("TRAVESSIA TEST GODOT OK")
		get_tree().quit(0)
	else:
		push_error("TRAVESSIA TEST GODOT FALHAS: %d" % _falhas.size())
		get_tree().quit(1)


var _ok_roteiro: bool = false


func _concluiu_teste() -> bool:
	return _ok_roteiro


func _run() -> void:
	var run := get_node_or_null("/root/RunState")
	_check(run != null, "RunState presente")
	if run == null:
		return
	run.set("mode", "travessia")
	run.set("travessia_seed", 42)
	run.call("preparar_travessia")
	var ordem: Array = run.get("travessia_order")
	_check(ordem.size() == 7 and int(ordem[0]) == 0,
		"Travessia: Cidade primeiro num pool de 7 lugares ancorados")
	var vistos := {}
	var permutacao := ordem.size() == 7
	for i in ordem:
		if vistos.has(int(i)):
			permutacao = false
		vistos[int(i)] = true
	_check(permutacao, "Travessia: ordem sem repetição dentro do pool")
	_check(ordem.has(4) and ordem.has(5) and not ordem.has(1),
		"Travessia: Caverna/Fábrica dentro, Rodovia fora do sorteio")
	var disp: EnemyData = load("res://data/bosses/mothership.tres")
	_check(disp.nome_mostrar() == "Dispersor",
		"MOTHERSHIP virou Dispersor na tela")
	var port: EnemyData = load("res://data/bosses/sentinel.tres")
	_check(port.nome_mostrar() == "Porteiro" and port.display_name == "sentinel",
		"SENTINEL virou Porteiro sem trocar a chave interna")

	_limpar_estado_teste()
	var nivel := await _instanciar_cidade()
	var player := nivel.get_node("Player") as Node2D
	var radio_ini := (nivel.get_node("HUD").get("_radio_label") as Label)
	_check(radio_ini != null and radio_ini.visible,
		"história viva: beat de rádio dispara ao entrar no pátio")
	var save_hist := _save()
	var tem_diario_patio := false
	if save_hist != null:
		for e in save_hist.call("diary_entries"):
			if str((e as Dictionary)["texto"]).contains("pátio do quartel"):
				tem_diario_patio = true
	_check(tem_diario_patio, "história viva: entrada de diário do pátio registrada")
	# Casas e parque: miolo escavado, porta aberta, loot dentro.
	var walls_c := nivel.get_node("Walls") as TileMapLayer
	_check(walls_c.get_cell_source_id(Vector2i(6, 15)) == 0
		and walls_c.get_cell_source_id(Vector2i(5, 17)) == 0,
		"casa do Almeida: interior e porta são chão andável")
	var parque := nivel.get_node_or_null("Parque") as TileMapLayer
	_check(parque != null and parque.get_used_cells().size() > 20,
		"parque do noroeste tem grama colocada")
	(player.controller as Node).call("add_reserve", "leve", -9999)
	player.set("health", 9999.0)
	player.global_position = Vector2(6.5 * 64.0, 15.5 * 64.0)
	nivel.call("_checar_zonas_historia", Vector2i(6, 15))
	for i in range(8):
		await get_tree().process_frame
	_check(int(player.controller.call("reserva_de", "leve")) == 0,
		"vasculha exige tempo parado (ainda não creditou)")
	await get_tree().create_timer(3.2).timeout
	_check(int(player.controller.call("reserva_de", "leve")) == 30,
		"cache vasculhado repõe a reserva leve")
	_check(_save() != null and bool(_save().call("has_flag", "dia_casa_almeida")),
		"entrar na casa grava o beat dela uma vez")
	_check(_save() != null and bool(_save().call("has_flag", "vasculhado_leve_6x15")),
		"vasculhado persiste no save (não renasce)")
	# Tiago: saquear credita e sobe remorso; enterrar depois é recusado.
	player.set("health", 9999.0)
	var saque_no: Node2D = null
	var enterro_no: Node2D = null
	for cand in get_tree().get_nodes_in_group("pickups"):
		var idp := str((cand as Node).get("id_persistente"))
		if idp.contains("tiago_saque"):
			saque_no = cand as Node2D
		elif idp.contains("tiago_enterro"):
			enterro_no = cand as Node2D
	_check(saque_no != null and enterro_no != null, "corpo do Tiago tem as duas interações")
	var res_antes_tiago := int(player.controller.call("reserva_de", "leve"))
	player.global_position = saque_no.global_position
	await get_tree().create_timer(2.7).timeout
	_check(int(player.controller.call("reserva_de", "leve")) == res_antes_tiago + 10
		and int(_save().call("get_counter", "remorso")) >= 1,
		"saquear o Tiago dá as balas e sobe remorso")
	var remorso_depois := int(_save().call("get_counter", "remorso"))
	player.global_position = enterro_no.global_position
	await get_tree().create_timer(3.7).timeout
	_check(int(_save().call("get_counter", "remorso")) == remorso_depois,
		"enterrar depois de saquear é recusado (escolha é uma só)")
	var hud_m := nivel.get_node("HUD")
	var textos_tab := ""
	for filho in (hud_m.get("_missoes_rows") as Node).get_children():
		textos_tab += (filho as Label).text + "|"
	_check(textos_tab.contains("O mais novo"),
		"TAB lista a missão do mais novo")
	# Nivaldo na garagem: existe e a primeira entrada grava a cancela.
	_check(nivel.get_node_or_null("Nivaldo") != null, "Nivaldo presente na garagem")
	nivel.call("_checar_zonas_historia", Vector2i(20, 9))
	_check(bool(_save().call("has_flag", "dia_nivaldo")),
		"falar com o Nivaldo avança a missão da cancela")
	# Ruído: um tiro de pistola sobe o medidor da horda.
	nivel.set("_ruido", 0.0)
	var ctrl_t: Node = player.get_node("WeaponController")
	(player.get_node("Body") as Sprite2D).rotation = 0.0
	ctrl_t.set("_cooldown", 0.0)
	ctrl_t.call("try_shoot", Vector2.RIGHT, player.call("_posicao_boca"))
	_check(float(nivel.get("_ruido")) > 0.15, "tiro alto sobe o ruído que chama a horda")
	# Devolve o jogador pro spawn com vida cheia pro resto do roteiro.
	player.global_position = Vector2(992, 928)
	player.set("health", float(player.get("max_health")))

	# Ritmo: fila da onda traz o agente (arquétipo novo da onda 1).
	var fila: Array = nivel.get("_fila_spawn")
	_check(fila.has("res://data/enemies/agente.tres") or _agente_vivo() != null,
		"onda 1 traz agente registrado na fila ou em campo")
	# Arquétipo novo da onda 3: a fila montada contém corredor.
	nivel.call("_start_wave", 2)
	var fila3: Array = nivel.get("_fila_spawn")
	var tem_runner := fila3.has("res://data/enemies/runner.tres")
	for e in get_tree().get_nodes_in_group("enemies"):
		var dd := (e as Node).get("data") as EnemyData
		if dd != null and dd.display_name == "runner":
			tem_runner = true
	_check(tem_runner, "onda 3 apresenta o corredor (arquétipo novo)")
	var tem_elite := fila3.has("vigia_elite")
	for e_elite in get_tree().get_nodes_in_group("enemies"):
		var dd_elite := (e_elite as Node).get("data") as EnemyData
		if dd_elite != null and dd_elite.display_name == "vigia":
			tem_elite = true
	_check(tem_elite, "onda 3 da Travessia traz o Vigia de volta como elite")
	# Volta pra onda 1 via _start_wave(0) pro roteiro do crachá — com o
	# campo limpo, senão o teto de vivos do gotejamento trava a fila.
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.call("take_damage", 99999.0, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	nivel.call("_start_wave", 0)
	var guarda := 0
	while _agente_vivo() == null and guarda < 30:
		nivel.call("_tick_spawn_travessia", 1.0)
		await get_tree().process_frame
		guarda += 1
	var agente := _agente_vivo()
	_check(agente != null, "gotejamento coloca o agente em campo")
	if agente == null:
		_ok_roteiro = true
		return
	var pos_agente := agente.global_position
	agente.call("take_damage", 99999.0, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not get_tree().get_nodes_in_group("pickups").is_empty(),
		"agente morto derruba o crachá")
	var pickup: Node2D = null
	for cand in get_tree().get_nodes_in_group("pickups"):
		var scr := (cand as Node).get_script() as Script
		if scr != null and scr.resource_path.contains("cracha"):
			pickup = cand as Node2D
			break
	if pickup != null:
		player.global_position = pickup.global_position
	for i in range(8):
		await get_tree().process_frame
	_check(float(player.get("badge_left")) > 0.0, "recolher o crachá liga o disfarce")
	var hud_t := nivel.get_node("HUD")
	var radio_t := hud_t.get("_radio_label") as Label
	_check(radio_t != null and radio_t.visible and radio_t.text.begins_with("VALE"),
		"crachá recolhido vira legenda de rádio, não caixa grande")
	_check(_save() != null and bool(_save().call("has_flag", "dia_cracha_contexto")),
		"primeira coleta grava o contexto do registro (por que registrados obedecem)")
	hud_t.call("_avancar_radio")
	_check(not radio_t.visible, "avanço fecha a legenda do crachá na hora")

	# Obediência: com todo o resto morto, o agente parado não fere.
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.call("take_damage", 99999.0, 1)
	await get_tree().process_frame
	var agente2 := nivel.call("_spawn_enemy", load("res://data/enemies/agente.tres")) as Node2D
	agente2.global_position = player.global_position + Vector2(30, 0)
	var pos2 := agente2.global_position
	var hp_antes := float(player.get("health"))
	for i in range(25):
		await get_tree().physics_frame
	_check(agente2.global_position.distance_to(pos2) < 3.0,
		"registrado para com o jogador disfarçado")
	_check(float(player.get("health")) == hp_antes,
		"registrado parado não fere o jogador")
	player.set("badge_left", 0.01)
	for i in range(6):
		await get_tree().physics_frame
	_check(float(player.get("badge_left")) == 0.0, "disfarce expira")

	# Lembranças: compra/equipamento com efeito recomposto.
	nivel.set("coins", 600)
	nivel.set("state", "shop")
	var ctrl: Node = player.get_node("WeaponController")
	var dano0 := float(ctrl.get("class_damage_mult"))
	var rec0 := float(ctrl.get("reload_mult"))
	nivel.call("alternar_lembranca", "cracha_arthur")
	var save := _save()
	_check(save != null and (save.call("lembrancas_owned") as Array).has("cracha_arthur")
		and (save.call("lembrancas_equipped") as Array).has("cracha_arthur"),
		"crachá do Arthur comprado e equipado")
	_check(absf(float(ctrl.get("class_damage_mult")) - dano0 * 1.08) < 0.002,
		"crachá do Arthur: dano +8% recomposto")
	nivel.call("alternar_lembranca", "radio_vale")
	_check(absf(float(ctrl.get("reload_mult")) - rec0 * 0.88) < 0.002,
		"rádio do Vale: recarga -12% recomposta")
	nivel.call("alternar_lembranca", "cracha_arthur")
	_check(not (save.call("lembrancas_equipped") as Array).has("cracha_arthur")
		and absf(float(ctrl.get("class_damage_mult")) - dano0) < 0.002,
		"desequipar o crachá desfaz o bônus")
	# Munição por calibre: reserva finita, clamp no teto e no zero.
	ctrl.call("add_reserve", "leve", -9999)
	_check(int(ctrl.call("reserva_de", "leve")) == 0, "reserva leve zera e não negativa")
	ctrl.call("add_reserve", "leve", 7)
	_check(int(ctrl.call("reserva_de", "leve")) == 7, "drop repõe a reserva por calibre")
	var fam_grunt := str(ctrl.call("familia_do_inimigo", load("res://data/enemies/grunt.tres")))
	var fam_spit := str(ctrl.call("familia_do_inimigo", load("res://data/enemies/spitter.tres")))
	_check(fam_grunt == "leve" and fam_spit == "energia",
		"família do drop segue o tipo do inimigo (melee leve, atirador energia)")
	# Estoque da visita: até 3 armas, determinístico na mesma posse.
	var estoque: Array = nivel.call("_itens_loja_armas")
	var estoque2: Array = nivel.call("_itens_loja_armas")
	_check(not estoque.is_empty() and estoque.size() <= 3
		and str(estoque[0]["index"]) == str(estoque2[0]["index"]),
		"prateleira de armas tem no máximo 3 e é determinística")
	# Carro: HP finito vira sucata e continua na cena.
	var carro: Node = null
	for p in get_tree().get_nodes_in_group("props"):
		if str(p.get("kind")) == "car":
			carro = p
			break
	_check(carro != null, "há carro na Cidade")
	if carro != null:
		_check(float(carro.get("max_health")) == 80.0, "carro tem HP finito (80, não infinito)")
	var ruas := nivel.get_node_or_null("Ruas") as TileMapLayer
	_check(ruas != null and ruas.get_used_cells().size() > 50,
		"Cidade tem camada de ruas de asfalto")
	if carro != null:
		carro.call("take_damage", 9999.0, 1)
		await get_tree().process_frame
		_check(bool(carro.get("_sucata")) and is_instance_valid(carro),
			"carro baleado demais vira sucata e fica na cena")
	# Inimigo anda: grunt posto a 300px se aproxima em 1s de física.
	# Vida de teste: o jogador fica parado no meio da horda nas seções idle.
	player.set("health", 9999.0)
	var andante := nivel.call("_spawn_enemy", load("res://data/enemies/grunt.tres")) as Node2D
	andante.global_position = player.global_position + Vector2(300, 0)
	var pos_ini := andante.global_position
	for i in range(60):
		await get_tree().physics_frame
	_check(andante.is_inside_tree() and andante.global_position.distance_to(pos_ini) > 30.0,
		"inimigo caminha de verdade (não fica parado no spawn)")
	for e_sobra in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e_sobra) and e_sobra != andante:
			e_sobra.call("take_damage", 99999.0, 1)
	for i in range(25):
		await get_tree().physics_frame
	nivel.set("state", "wave") ## a seção de lembranças pôs "shop": flow congela no estado shop
	player.global_position = Vector2(992, 928)
	player.set("health", 9999.0)
	andante.global_position = player.global_position + Vector2(120, 0)
	andante.set("_preso_left", 0.0)
	andante.set("_desvio_left", 0.0)
	andante.set("_pos_anterior", andante.global_position)
	var dist_ini := andante.global_position.distance_to(player.global_position)
	for i in range(15):
		await get_tree().physics_frame
	_check(andante.global_position.distance_to(player.global_position) < dist_ini - 8.0,
		"perto do jogador o inimigo vai direto (não para olhando a 30px)")
	await _liberar(nivel)

	# Perda permanente: protegido existe, morre, flag grava, retry não traz de volta.
	_limpar_estado_teste()
	nivel = await _instanciar_cidade()
	var prot := nivel.get("_protegido") as Node2D
	_check(prot != null, "Travessia: mensageiro presente no combate")
	if prot != null:
		prot.call("take_damage", 9999.0, 2)
		for i in range(6):
			await get_tree().process_frame
	_check(save != null and bool(save.call("has_flag", FLAG)),
		"morte do mensageiro grava a flag permanente")
	await _liberar(nivel)
	nivel = await _instanciar_cidade()
	_check(nivel.get("_protegido") == null,
		"retry: mensageiro não volta depois da perda")
	await _liberar(nivel)

	# Simetria quebrada: a Ponte não tem chefe — atravessar abre a loja.
	var cena_ponte: PackedScene = load("res://scenes/levels/ponte.tscn")
	var ponte: Node2D = cena_ponte.instantiate()
	add_child(ponte)
	await get_tree().physics_frame
	await get_tree().physics_frame
	ponte.call("debug_spawn_boss")
	await get_tree().process_frame
	_check(get_tree().get_nodes_in_group("boss").is_empty()
		and String(ponte.get("state")) == "shop",
		"Ponte sem chefe: o pedido de chefe abre a loja direto")
	await _liberar(ponte)

	_limpar_estado_teste()
	run.set("mode", "campaign")
	_ok_roteiro = true
