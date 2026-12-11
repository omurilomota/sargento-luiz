extends Node
## Teste do menu (headless): linhas de modo/classe montadas com os
## habilitados certos, teclado 5-8/4/ENTER seleciona e abre a Cidade,
## e a saida da loja da Cidade encadeia para a Rodovia (campanha).
##   godot --headless --path godot res://tests/menu_test.tscn

var _falhas: Array[String] = []


func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK   ", label)
	else:
		_falhas.append(label)
		print("FALHA ", label)


func _tecla(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func _ready() -> void:
	await get_tree().process_frame
	var cena: PackedScene = load("res://scenes/boot/main.tscn")
	_check(cena != null, "menu carrega")
	var menu: Node = cena.instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	await get_tree().process_frame
	await get_tree().process_frame

	var modos: Node = menu.get_node("ModeRows")
	var classes: Node = menu.get_node("ClassRows")
	_check(modos.get_child_count() == 5, "5 linhas de modo (com TRAVESSIA)")
	_check(classes.get_child_count() == 4, "4 linhas de classe")
	_check(not (modos.get_child(0) as Button).disabled, "CAMPANHA habilitada")
	_check(not (modos.get_child(1) as Button).disabled, "COMPETITIVO habilitado (bots)")
	_check(not (modos.get_child(2) as Button).disabled, "LOCAL habilitado (P2)")
	_check(not (modos.get_child(3) as Button).disabled, "HARDCORE habilitado")
	_check(not (menu.get_node("DevGrid") as Control).visible, "grade dev oculta no boot")

	# Teclado: 6 = SOBREVIVENTE, 2 = COMPETITIVO, 4 = HARDCORE.
	menu.call("_unhandled_input", _tecla(KEY_6))
	_check(int(menu.get("_class_index")) == 1, "tecla 6 seleciona SOBREVIVENTE")
	menu.call("_unhandled_input", _tecla(KEY_2))
	_check(int(menu.get("_mode_index")) == 1, "tecla 2 seleciona COMPETITIVO")
	menu.call("_unhandled_input", _tecla(KEY_4))
	_check(int(menu.get("_mode_index")) == 3, "tecla 4 seleciona HARDCORE")

	# ENTER: abre a Cidade com modo/classe escolhidos.
	menu.call("_unhandled_input", _tecla(KEY_ENTER))
	for i in range(10):
		await get_tree().process_frame
	var run := get_node_or_null("/root/RunState")
	_check(get_tree().current_scene != null
		and get_tree().current_scene.name == "CidadeRuinas", "ENTER abre a Cidade em Ruinas")
	_check(run != null and String(run.get("mode")) == "hardcore", "RunState recebe HARDCORE")
	_check(run != null and String(run.get("class_id")) == "sobrevivente", "RunState recebe SOBREVIVENTE")

	# Campanha: fechar a Cidade no HARDCORE (sem loja) vai pra Rodovia.
	var cidade: Node = get_tree().current_scene
	cidade.set("state", "shop")
	cidade.call("_finish_slice")
	for i in range(10):
		await get_tree().process_frame
	_check(get_tree().current_scene != null
		and get_tree().current_scene.name == "Phase_rodovia",
		"fim da Cidade encadeia para a Rodovia")

	if _falhas.is_empty():
		print("MENU TEST GODOT OK")
		get_tree().quit(0)
	else:
		push_error("MENU TEST GODOT FALHAS: %d" % _falhas.size())
		get_tree().quit(1)
