extends Node
## Teste do parity (Sprint 3): abre as 15 cenas novas, confirma mapa/
## jogador/HUD, pula a intro, completa o objetivo pelo caminho de
## debug, derruba a fila de chefes (desfile do Nucleo incluso) e
## confere a loja. Roda headless:
##   godot --headless --path godot res://tests/parity_test.tscn

const CHAVES: Array[String] = [
	"rodovia", "floresta", "hospital", "caverna", "fabrica", "trens",
	"ponte", "pantano", "refinaria", "subestacao", "vulcao", "porto",
	"castelo", "espaco", "bunker",
]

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
	_check(_concluiu, "parity concluiu as 15 fases")
	if _falhas.is_empty():
		print("PARITY TEST GODOT OK (%d falhas: 0)" % _falhas.size())
		get_tree().quit(0)
	else:
		push_error("PARITY TEST GODOT FALHAS: %d" % _falhas.size())
		get_tree().quit(1)


func _matar_chefes(nivel: Node) -> void:
	# Desfile do Nucleo: mata chefe apos chefe ate a loja abrir.
	for _volta in range(6):
		await get_tree().create_timer(0.25).timeout
		if String(nivel.get("state")) == "shop":
			return
		for e in get_tree().get_nodes_in_group("boss"):
			if is_instance_valid(e):
				e.call("take_damage", 999999.0, 1)
	await get_tree().create_timer(0.3).timeout


func _run() -> void:
	for chave in CHAVES:
		var cena: PackedScene = load("res://scenes/levels/%s.tscn" % chave)
		_check(cena != null, "%s: cena carrega" % chave)
		if cena == null:
			return
		var nivel: Node2D = cena.instantiate()
		nivel.set("breath_seconds", 0.05)
		add_child(nivel)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var walls: TileMapLayer = nivel.get_node_or_null("Walls") as TileMapLayer
		_check(walls != null and walls.get_used_cells().size() >= 600,
			"%s: mapa 30x20 completo" % chave)
		_check(nivel.get_node_or_null("Player") != null, "%s: jogador presente" % chave)
		nivel.call("skip_intro")
		await get_tree().physics_frame
		_check(int(nivel.call("active_enemy_count")) > 0, "%s: onda 1 nasceu" % chave)
		nivel.call("debug_complete_objective")
		await get_tree().physics_frame
		if chave == "ponte":
			# Simetria quebrada de propósito: a Ponte não tem chefe.
			_check(get_tree().get_nodes_in_group("boss").is_empty()
				and String(nivel.get("state")) == "shop",
				"ponte: atravessar abre a loja sem chefe")
		else:
			_check(get_tree().get_nodes_in_group("boss").size() >= 1 or String(nivel.get("state")) == "boss",
				"%s: chefe spawna apos o objetivo" % chave)
		await _matar_chefes(nivel)
		if chave == "rodovia":
			# Travessia curta (V3): pedágio cai e a estrada segue, sem loja.
			_check(String(nivel.get("state")) == "done",
				"rodovia: pedágio cai e a travessia fecha sem loja")
		else:
			_check(String(nivel.get("state")) == "shop", "%s: chefe cai e a loja abre" % chave)
		nivel.queue_free()
		await get_tree().process_frame
	_concluiu = true
