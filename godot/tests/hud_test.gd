extends Node
## Teste do HUD 3 colunas (headless): minimapa alimentado com paredes e
## inimigos, barra do chefe ao spawna-lo, escudo estruturado, typewriter
## com retrato do falante e pausa com botoes.
##   godot --headless --path godot res://tests/hud_test.tscn

var _falhas: Array[String] = []


func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK   ", label)
	else:
		_falhas.append(label)
		print("FALHA ", label)


func _ready() -> void:
	await get_tree().process_frame
	var hud_solo := SliceHud.new()
	hud_solo._marcar_input()
	hud_solo.free()
	_check(true, "marcar input sem viewport não crasha")
	var cena: PackedScene = load("res://scenes/levels/cidade_ruinas.tscn")
	var nivel: Node2D = cena.instantiate()
	add_child(nivel)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var hud: Node = nivel.get_node("HUD")

	nivel.call("skip_intro")
	await get_tree().physics_frame
	nivel.call("_atualizar_hud", 0.3)
	var minimap: Node = hud.get("_minimap")
	_check(minimap != null, "minimapa montado no HUD")
	_check(minimap != null and (minimap.get("walls") as Array).size() > 100,
		"minimapa recebeu as paredes do TileMapLayer")
	_check(minimap != null and (minimap.get("enemy_positions") as Array).size() >= 2,
		"minimapa recebeu os residentes da vila sul (exploração)")

	var shield_label := hud.get("_shield_label") as Label
	_check(shield_label != null and shield_label.text.contains("●●●"),
		"escudo estruturado mostra 3 cargas")

	hud.call("set_reload_progress", 0.5)
	var reload_bar := hud.get("_reload_bar") as ProgressBar
	_check(reload_bar != null and reload_bar.visible and reload_bar.value == 50.0,
		"barra de recarga aparece a metade")

	nivel.call("debug_spawn_boss")
	await get_tree().physics_frame
	nivel.call("_atualizar_hud", 0.3)
	var boss_bar := hud.get("_boss_bar") as ProgressBar
	_check(boss_bar != null and boss_bar.visible and boss_bar.value > 0.0,
		"barra do chefe aparece com vida cheia")

	hud.call("set_dialogue", "Luiz: Teste de typewriter")
	_check(bool(hud.call("is_typing")), "dialogo comeca digitando")
	_check(bool((hud.get("_speaker_chip") as Label).visible), "chip do falante aparece")
	_check(bool((hud.get("_portrait") as TextureRect).visible), "retrato do Luiz aparece")
	hud.call("complete_typing")
	_check(not bool(hud.call("is_typing")), "complete_typing termina a fala")
	var chip := hud.get("_speaker_chip") as Label
	_check(chip.offset_bottom <= (hud.get("dialogue_label") as Label).offset_top - 4.0,
		"nome do falante não sobrepõe a primeira linha")
	hud.call("radio_line", "Vale: Linha curta de combate")
	var radio := hud.get("_radio_label") as Label
	_check(radio != null and radio.visible and radio.text.begins_with("VALE"),
		"legenda de rádio aparece no topo em combate")
	hud.call("_avancar_radio")
	_check(not radio.visible, "clique/ENTER dispensa a legenda de rádio")
	hud.call("radio_line", "Vale: Fecha sozinha")
	hud.call("_process", 5.0)
	_check(not radio.visible, "legenda de rádio fecha sozinha após a leitura")
	_check(str(hud.get("_dialogue_full")) == "Teste de typewriter",
		"legenda de rádio não toca na caixa de diálogo da intro")
	var wrows: Array = hud.get("_weapon_rows")
	_check(not wrows.is_empty()
		and str(((wrows[0] as Dictionary)["item"] as Dictionary)["icone"]).contains("/weapons/weapon_"),
		"ícone da arma na loja é a arma do pack")
	var grain := hud.get("_grain_rect") as ColorRect
	_check(grain != null and grain.material != null, "grain de tela montado no HUD")
	if grain != null:
		var antes := grain.visible
		hud.call("_alternar_grain")
		_check(grain.visible == not antes, "toggle da pausa liga/desliga o grain")
		hud.call("_alternar_grain")

	hud.call("set_dialogue", "Luiz: Teste de typewriter")
	hud.call("complete_typing")
	var painel_dialogo := hud.get("dialogue_panel") as Control
	var painel_loja := hud.get("shop_panel") as Control
	hud.call("show_shop", true)
	_check(not painel_dialogo.visible, "loja aberta esconde o dialogo")
	_check(painel_loja.get_index() > painel_dialogo.get_index(),
		"painel da loja fica na frente do dialogo")
	hud.call("show_shop", false)
	_check(painel_dialogo.visible, "fechar a loja restaura o dialogo")

	hud.call("toggle_pause")
	var botoes: Dictionary = hud.get("_pause_buttons")
	_check(get_tree().paused and botoes.size() >= 4, "pausa abre com botoes (continuar/musica/efeitos/menu)")
	hud.call("toggle_pause")
	_check(not get_tree().paused, "pausa fecha e o mundo volta")

	if _falhas.is_empty():
		print("HUD TEST GODOT OK")
		get_tree().quit(0)
	else:
		push_error("HUD TEST GODOT FALHAS: %d" % _falhas.size())
		get_tree().quit(1)
