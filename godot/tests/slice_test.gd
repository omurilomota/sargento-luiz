extends Node
## Teste da vertical slice (headless): instancia a Cidade em Ruinas e
## joga o loop inteiro por fora — intro pulada, onda 1 nasce, o campo
## limpa, as ondas avancam, o VIGIA spawna, morre, a loja abre e compra.
##   godot --headless --path godot res://tests/slice_test.tscn

var _falhas: Array[String] = []
var _concluiu: bool = false


func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK   ", label)
	else:
		_falhas.append(label)
		print("FALHA ", label)


func _ready() -> void:
	await _run()
	_check(_concluiu, "teste da slice concluiu o roteiro inteiro (sem erro no meio)")
	if _falhas.is_empty():
		print("SLICE TEST GODOT OK")
		get_tree().quit(0)
	else:
		push_error("SLICE TEST GODOT FALHAS: %d" % _falhas.size())
		get_tree().quit(1)


func _matar_todos() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.call("take_damage", 99999.0, 1)


func _run() -> void:
	var cena: PackedScene = load("res://scenes/levels/cidade_ruinas.tscn")
	_check(cena != null, "cidade_ruinas.tscn carrega")
	if cena == null:
		return
	var nivel: Node2D = cena.instantiate()
	add_child(nivel)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var walls: TileMapLayer = nivel.get_node("Walls")
	_check(walls.get_used_cells().size() >= 600, "TileMapLayer tem o mapa inteiro (30x20)")
	_check(nivel.get_node_or_null("Player") != null, "jogador presente na cena")
	_check(nivel.get_node_or_null("HUD") != null, "HUD presente na cena")

	# Flow field do nivel: do canto oposto ao jogador, a direcao nao pode
	# ser nula (o Dijkstra achou caminho no mapa real).
	var direcao: Vector2 = nivel.call("flow_direction", Vector2(1500, 150), Vector2(900, 900))
	_check(direcao != Vector2.ZERO, "flow_direction do nivel acha caminho no mapa")

	nivel.call("skip_intro")
	await get_tree().physics_frame
	_check(int(nivel.get("wave_index")) == 0, "intro pulada entra na onda 1")
	_check(int(nivel.call("active_enemy_count")) == 4, "onda 1 nasce com 4 grunts")

	# Pausa congela: alterna duas vezes e confere o estado.
	var hud: Node = nivel.get_node("HUD")
	hud.call("toggle_pause")
	_check(get_tree().paused, "pausa congela a arvore")
	hud.call("toggle_pause")
	_check(not get_tree().paused, "pausa volta a rodar")

	# Limpa as 3 ondas: spawn por orçamento (gotejamento) — matar em
	# lotes ate a fila da onda esvaziar e a próxima nascer.
	for onda in range(3):
		var guarda := 0
		while int(nivel.get("wave_index")) < onda + 1 and guarda < 80 \
				and String(nivel.get("state")) == "wave":
			_matar_todos()
			await get_tree().create_timer(0.35).timeout
			guarda += 1
		if onda < 2:
			_check(int(nivel.get("wave_index")) == onda + 1,
				"onda %d limpa avanca para a %d" % [onda + 1, onda + 2])
	_check(int(nivel.get("_boss_alive")) == 1 or get_tree().get_nodes_in_group("boss").size() == 1,
		"VIGIA spawna apos a ultima onda")

	_matar_todos()
	await get_tree().create_timer(0.4).timeout
	_check(String(nivel.get("state")) == "shop", "queda do chefe abre a loja (estado shop)")

	# Loja: saldo sobe com os abates; medkit comprado vai pro estoque (H usa).
	nivel.set("coins", 100)
	var player: Node2D = nivel.get_node("Player")
	player.set("health", 40.0)
	nivel.call("buy_heal")
	var run_loja := get_node_or_null("/root/RunState")
	_check(run_loja != null and int(run_loja.get("medkits")) == 1,
		"medkit comprado entra no estoque da run")
	_check(float(player.get("health")) == 40.0, "medkit nao cura na compra")
	_check(int(nivel.get("coins")) == 50, "medkit custa 50 moedas")
	player.call("usar_medkit")
	_check(float(player.get("health")) == 70.0, "usar medkit (H) cura 30")

	# Isola do save compartilhado: com o portão já aberto de outra rodada,
	# fechar a loja devolve o campo (PORTAO-01) em vez de fechar a slice.
	var save_iso := get_node_or_null("/root/SaveSystem")
	if save_iso != null:
		var d_iso: Dictionary = save_iso.get("data")
		var flags_iso: Array = d_iso.get("story_flags", [])
		flags_iso.erase("portao_aberto")
		d_iso["story_flags"] = flags_iso
		save_iso.call("save_data")
	nivel.call("_finish_slice")
	_check(String(nivel.get("state")) == "done", "sair da loja fecha a slice")
	_concluiu = true
