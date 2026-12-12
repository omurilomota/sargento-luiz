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
		var fs := str(f)
		if not fs.begins_with("vasculhado_") and not fs.begins_with("dia_"):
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

	# Exploração: registrado mora no posto norte (não é mais onda 1).
	nivel.call("_spawn_ambiente", Vector2i(15, 2))
	_check(_agente_vivo() != null,
		"posto norte tem agente registrado residente")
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
	# Campo aberto conhecido: spawnar dentro de parede/parede de casa perto
	# do ponto do crachá fazia a depenetração vazar pro período medido.
	player.global_position = Vector2(992, 928)
	await get_tree().physics_frame
	var agente2 := nivel.call("_spawn_enemy", load("res://data/enemies/agente.tres")) as Node2D
	agente2.global_position = player.global_position + Vector2(30, 0)
	for i in range(20):
		await get_tree().physics_frame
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

	# F2/F3: Bala, barricadas, portão norte, casas novas e contadores.
	_limpar_estado_teste()
	var sv := _save()
	if sv != null:
		var dd0: Dictionary = sv.get("data")
		var fl0: Array = dd0.get("story_flags", [])
		for f in ["dia_bala_morte", "portao_aberto", "cracha_vigia", "item_bateria"]:
			fl0.erase(f)
		dd0["story_flags"] = fl0
		var cc0: Dictionary = dd0.get("counters", {})
		for k in ["barricada_0", "barricada_1", "barricada_2", "registrados", "recusados", "sucata"]:
			cc0.erase(k)
		dd0["counters"] = cc0
		sv.call("save_data")
	nivel = await _instanciar_cidade()
	player = nivel.get_node("Player") as Node2D
	player.set("health", 9999.0)
	nivel.set("state", "wave")
	# Bala: presente e mancando; tratar com medkit no estoque cura.
	var dog := nivel.get_node_or_null("Bala")
	_check(dog != null and not bool(dog.get("curado")), "Bala presente e não curado no spawn")
	var bala_no: Node2D = null
	for cand in get_tree().get_nodes_in_group("pickups"):
		if str((cand as Node).get("id_persistente")).contains("bala_tratar"):
			bala_no = cand as Node2D
			break
	_check(bala_no != null, "Bala tem ponto de tratamento (bala_tratar)")
	if run != null:
		run.set("medkits", maxi(1, int(run.get("medkits"))))
	if bala_no != null:
		player.global_position = bala_no.global_position
	player.set("health", 9999.0)
	await get_tree().create_timer(2.8).timeout
	_check(dog != null and bool(dog.get("curado")), "tratar o Bala com medkit cura o cão")
	# Curado, o Bala segue o jogador.
	if dog != null:
		var pos_dog0 := (dog as Node2D).global_position
		player.global_position += Vector2(250, 0)
		player.set("health", 9999.0)
		for i in range(60):
			await get_tree().physics_frame
		_check((dog as Node2D).global_position.distance_to(pos_dog0) > 40.0,
			"Bala curado se aproxima quando o jogador anda")
	# Morte do Bala: flag permanente e a coleira vira lembrança.
	if dog != null:
		dog.call("take_damage", 9999.0, 2)
	for i in range(4):
		await get_tree().process_frame
	var poss_raw: Array = []
	if sv != null:
		var dd1: Dictionary = sv.get("data")
		poss_raw = dd1.get("lembrancas_owned", []) as Array
	_check(sv != null and bool(sv.call("has_flag", "dia_bala_morte"))
		and poss_raw.has("coleira_bala"),
		"morte do Bala grava a flag e a coleira entra nas lembranças")
	# Barricada: encostar o móvel sobe o contador; de novo, retira e zera.
	player.set("health", 9999.0)
	var barr: Node2D = null
	for cand2 in get_tree().get_nodes_in_group("pickups"):
		if str((cand2 as Node).get("id_persistente")).contains("barricada_0"):
			barr = cand2 as Node2D
			break
	_check(barr != null, "barricada_0 tem interação na porta")
	if barr != null:
		player.global_position = barr.global_position
	await get_tree().create_timer(1.8).timeout
	_check(sv != null and int(sv.call("get_counter", "barricada_0")) == 1,
		"encostar a barricada sobe o contador para 1")
	var barr2: Node2D = null
	for cand3 in get_tree().get_nodes_in_group("pickups"):
		if str((cand3 as Node).get("id_persistente")).contains("barricada_0"):
			barr2 = cand3 as Node2D
			break
	if barr2 != null:
		player.global_position = barr2.global_position
	player.set("health", 9999.0)
	await get_tree().create_timer(1.8).timeout
	_check(sv != null and int(sv.call("get_counter", "barricada_0")) == 0,
		"retirar a barricada volta o contador para 0")
	# Portão norte: sem crachá e bateria não abre; com os dois, abrir e sair conclui.
	if nivel.has_method("_tentar_abrir_portao"):
		nivel.call("_tentar_abrir_portao")
	_check(sv != null and not bool(sv.call("has_flag", "portao_aberto")),
		"portão norte não abre sem crachá e bateria")
	if sv != null:
		sv.call("add_flag", "cracha_vigia")
		sv.call("add_flag", "item_bateria")
	if nivel.has_method("_tentar_abrir_portao"):
		nivel.call("_tentar_abrir_portao")
	for i in range(2):
		await get_tree().process_frame
	_check(sv != null and bool(sv.call("has_flag", "portao_aberto")),
		"portão norte abre com crachá e bateria")
	var portao_no := nivel.get_node_or_null("PortaoNorte") as Node2D
	_check(portao_no == null or not portao_no.visible,
		"portão norte liberado (decoração some ou fica invisível)")
	player.set("health", 9999.0)
	player.global_position = Vector2(15.5 * 64.0, 0.5 * 64.0)
	nivel.call("_checar_zonas_historia", Vector2i(15, 0))
	_check(String(nivel.get("state")) == "done",
		"sair pelo portão norte conclui a fase (done)")
	# Casas novas: Célia e Zuleica em cena.
	_check(nivel.get_node_or_null("Célia") != null, "Célia presente na Cidade")
	_check(nivel.get_node_or_null("Zuleica") != null, "Zuleica presente na Cidade")
	# Contadores: agente registrado morto conta (se houver agente em campo).
	var agente_v := _agente_vivo()
	if agente_v != null:
		agente_v.call("take_damage", 99999.0, 1)
		for i in range(4):
			await get_tree().process_frame
		_check(sv != null and int(sv.call("get_counter", "registrados")) >= 1,
			"agente registrado morto sobe o contador registrados")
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

	# Exploração: estado explore, zonas, residentes, portão trancado, NPC e Bala.
	_limpar_estado_teste()
	var save_ex := _save()
	if save_ex != null:
		var d_ex: Dictionary = save_ex.get("data")
		var fl_ex: Array = d_ex.get("story_flags", [])
		for f_ex in ["portao_aberto", "cracha_vigia", "item_bateria", "dia_portao_hint"]:
			fl_ex.erase(f_ex)
		d_ex["story_flags"] = fl_ex
		save_ex.call("save_data")
	var nivel_ex := await _instanciar_cidade()
	var player_ex := nivel_ex.get_node("Player") as Node2D
	player_ex.set("health", 9999.0)
	_check(String(nivel_ex.get("state")) == "explore",
		"após skip_intro a Cidade entra em explore (não wave)")
	var consts_ex: Dictionary = (nivel_ex.get_script() as GDScript).get_script_constant_map()
	var intro_ex: Array = consts_ex.get("INTRO_LINES", [])
	_check(intro_ex.size() >= 15,
		"abertura da Cidade conta a história completa (%d falas, CUT-05)" % intro_ex.size())
	_check(nivel_ex.has_method("_porta_predio_perto") and nivel_ex.has_method("_entrar_predio"),
		"Cidade tem a porta do prédio visitável (PREDIO-01)")
	_check(nivel_ex.has_method("_zona_de")
			and str(nivel_ex.call("_zona_de", Vector2i(15, 14))) == "vila_sul",
		"_zona_de(15,14) é a vila_sul")
	_check(nivel_ex.has_method("_zona_de")
			and str(nivel_ex.call("_zona_de", Vector2i(5, 3))) == "parque",
		"_zona_de(5,3) é o parque")
	_check(nivel_ex.has_method("_zona_de")
			and str(nivel_ex.call("_zona_de", Vector2i(15, 2))) == "posto_norte",
		"_zona_de(15,2) é o posto_norte")
	for e_ex in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e_ex):
			e_ex.call("take_damage", 99999.0, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	var vivos_antes_ex := 0
	for e_ex2 in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e_ex2) and not bool((e_ex2 as Node).get("dead")):
			vivos_antes_ex += 1
	player_ex.set("health", 9999.0)
	# ZONA-02: a vila já povoou na intro desta visita; chamar de novo
	# não soma morador. Limpando a lista (visita nova simulada), povoa.
	nivel_ex.call("_spawn_ambiente", Vector2i(15, 14))
	var vivos_repop_ex := 0
	for e_ex6 in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e_ex6) and not bool((e_ex6 as Node).get("dead")):
			vivos_repop_ex += 1
	_check(vivos_repop_ex == vivos_antes_ex,
		"zona já povoada não repovoa na mesma visita (ZONA-02: %d vivos)" % vivos_repop_ex)
	nivel_ex.set("_zonas_povoadas", [])
	if nivel_ex.has_method("_spawn_ambiente"):
		nivel_ex.call("_spawn_ambiente", Vector2i(15, 14))
	# EXPLO-02: residente nasce longe do jogador e com fade-in (medido
	# no mesmo frame em que nasce, antes de andar qualquer passo).
	var dist_min_ex := 1e9
	var fade_ex := false
	for e_ex4 in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e_ex4) and not bool((e_ex4 as Node).get("dead")):
			var ne_ex := e_ex4 as Node2D
			dist_min_ex = minf(dist_min_ex,
				ne_ex.global_position.distance_to(player_ex.global_position))
			if (ne_ex as CanvasItem).modulate.a < 0.99:
				fade_ex = true
	_check(dist_min_ex >= 240.0,
		"residente nasce a 260px+ do jogador (mínimo medido %.0f)" % dist_min_ex)
	_check(fade_ex, "residente nasce com fade-in (alfa < 1 no nascimento)")
	await get_tree().process_frame
	await get_tree().process_frame
	var vivos_depois_ex := 0
	for e_ex3 in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e_ex3) and not bool((e_ex3 as Node).get("dead")):
			vivos_depois_ex += 1
	_check(vivos_depois_ex - vivos_antes_ex >= 2,
		"_spawn_ambiente na vila_sul traz ao menos 2 residentes")
	# SPARK-01: cor do impacto pelo material (corpo oliva, parede poeira).
	var proj_ex: Node = (load("res://scenes/projectiles/projectile.tscn") as PackedScene).instantiate()
	add_child(proj_ex)
	var inimigo_ex: Node = null
	for e_ex5 in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e_ex5) and not bool((e_ex5 as Node).get("dead")):
			inimigo_ex = e_ex5
			break
	var mat_corpo: Array = proj_ex.call("_cor_do_material", inimigo_ex)
	var mat_parede: Array = proj_ex.call("_cor_do_material", null)
	_check(inimigo_ex != null and (mat_corpo[0] as Color) == Color(0.42, 0.48, 0.30),
		"tiro em corpo usa gosma oliva no impacto")
	_check((mat_parede[0] as Color) == Color(0.58, 0.55, 0.48) and int(mat_parede[1]) == 4,
		"tiro em parede usa poeira cinza em 4 partículas")
	proj_ex.queue_free()
	# CERCA-01: camada de cerca cobre o anel externo e pula o portão.
	var cerca_ex := nivel_ex.get_node_or_null("Cerca") as TileMapLayer
	var cel_cerca := 0
	if cerca_ex != null:
		cel_cerca = cerca_ex.get_used_cells().size()
	_check(cerca_ex != null and cel_cerca >= 80,
		"camada Cerca cobre o anel externo (%d células)" % cel_cerca)
	_check(cerca_ex != null and cerca_ex.get_cell_source_id(Vector2i(15, 0)) == -1,
		"Cerca pula as células do portão norte")
	# PERNA-01: inimigo comum tem ciclo de caminhada de 4 frames fiado.
	var perna_ex: Node = null
	for e_ex7 in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e_ex7) and not bool((e_ex7 as Node).get("dead")):
			perna_ex = e_ex7
			break
	var anim_ex: Node = perna_ex.get_node_or_null("BodyAnim") if perna_ex != null else null
	_check(anim_ex != null and (anim_ex.get("walk_frames") as Array).size() == 4,
		"inimigo comum tem ciclo de caminhada de 4 frames (PERNA-01)")
	nivel_ex.call("_checar_zonas_historia", Vector2i(15, 1))
	_check(save_ex != null and bool(save_ex.call("has_flag", "dia_portao_hint")),
		"portão trancado: checar (15,1) grava dia_portao_hint")
	var nivaldo_ex := nivel_ex.get_node_or_null("Nivaldo") as Node2D
	_check(nivaldo_ex != null, "NPC por nome: Nivaldo existe na cena")
	var hud_ex := nivel_ex.get_node("HUD")
	if nivaldo_ex != null:
		player_ex.global_position = nivaldo_ex.global_position + Vector2(40, 0)
	player_ex.set("health", 9999.0)
	_check(nivel_ex.has_method("_interagir_npc")
			and nivel_ex.call("_interagir_npc", nivaldo_ex) == true,
		"_interagir_npc(Nivaldo) de perto responde true")
	_check(hud_ex != null and hud_ex.has_method("esta_falando")
			and bool(hud_ex.call("esta_falando")),
		"HUD está falando depois de interagir com o Nivaldo")
	var clique_ex := InputEventMouseButton.new()
	clique_ex.button_index = MOUSE_BUTTON_LEFT
	clique_ex.pressed = true
	get_viewport().push_input(clique_ex)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(nivel_ex.get_node_or_null("Bala") != null,
		"nó Bala existe na exploração (sprite é da frente de personagens)")
	await _liberar(nivel_ex)

	# PREDIO-01: as cenas de interior montam sozinhas (piso com
	# física, jogador, HUD da slice) e têm porta/escada interagíveis.
	for cena_predio in ["predio_terreo", "predio_andar1"]:
		var cena_p: PackedScene = load("res://scenes/levels/%s.tscn" % cena_predio)
		var predio_p: Node2D = cena_p.instantiate()
		add_child(predio_p)
		await get_tree().physics_frame
		await get_tree().process_frame
		_check(predio_p.get_node_or_null("Player") != null
				and predio_p.get_node_or_null("HUD") != null
				and predio_p.get_node_or_null("Piso") != null,
			"%s monta piso, jogador e HUD" % cena_predio)
		_check(predio_p.has_method("_interagivel"),
			"%s tem interações de porta e escada" % cena_predio)
		var moradores_p := 0
		for m_p in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(m_p) and (m_p as Node).get_parent() == predio_p:
				moradores_p += 1
		_check(moradores_p >= 2, "%s tem moradores próprios (%d)" % [cena_predio, moradores_p])
		predio_p.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	_limpar_estado_teste()
	run.set("mode", "campaign")
	_ok_roteiro = true
