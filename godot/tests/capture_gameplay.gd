extends Node
## Captura da intro da Rodovia (dialogo com largura de tela) para
## conferencia visual. EM JANELA, --resolution 1280x720.

func _ready() -> void:
	await get_tree().process_frame
	var cena: PackedScene = load("res://scenes/levels/rodovia.tscn")
	var nivel: Node2D = cena.instantiate()
	add_child(nivel)
	for i in range(160):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var caminho := "user://gameplay_capture.png"
	var erro := img.save_png(caminho)
	print("CAPTURE GAMEPLAY erro=", erro, " user_dir=", OS.get_user_data_dir())
	# segunda foto: loja tematica aberta sobre o mundo
	var hud: Node = nivel.get_node("HUD")
	hud.call("show_shop", true)
	for i in range(25):
		await get_tree().process_frame
	var img2 := get_viewport().get_texture().get_image()
	var erro2 := img2.save_png("user://gameplay_shop.png")
	print("CAPTURE SHOP erro=", erro2)
	get_tree().quit(0 if erro == OK and erro2 == OK else 1)
