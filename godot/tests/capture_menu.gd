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
	get_tree().quit(0 if erro == OK else 1)
