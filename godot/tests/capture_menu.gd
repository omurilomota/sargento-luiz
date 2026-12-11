extends Node
## Captura do menu para conferencia visual (1280x720). Salva em
## user://menu_capture.png e sai. Rodar EM JANELA com --resolution 1280x720
## (headless devolve imagem nula — render dummy).

func _ready() -> void:
	await get_tree().process_frame
	var cena: PackedScene = load("res://scenes/boot/main.tscn")
	var menu: Node = cena.instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	for i in range(30):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var caminho := "user://menu_capture.png"
	var erro := img.save_png(caminho)
	print("CAPTURE MENU erro=", erro, " caminho=", caminho)
	# segunda foto: configuracoes abertas (sliders de volume visiveis?)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_O
	ev.pressed = true
	menu.call("_unhandled_input", ev)
	for i in range(15):
		await get_tree().process_frame
	var img2 := get_viewport().get_texture().get_image()
	var erro2 := img2.save_png("user://menu_settings.png")
	print("CAPTURE SETTINGS erro=", erro2)
	get_tree().quit(0 if erro == OK and erro2 == OK else 1)
