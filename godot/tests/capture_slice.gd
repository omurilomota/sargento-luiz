extends Node
## Captura de tela da slice para conferência visual (equivalente ao
## npm run visual do TS). Salva em user://slice_capture.png e sai.


func _ready() -> void:
	var cena: PackedScene = load("res://scenes/levels/cidade_ruinas.tscn")
	var nivel: Node2D = cena.instantiate()
	add_child(nivel)
	await get_tree().process_frame
	await get_tree().physics_frame
	nivel.call("skip_intro")
	nivel.call("debug_spawn_boss")
	var boss := get_tree().get_first_node_in_group("boss") as Node2D
	var jogador := nivel.get_node("Player") as Node2D
	if boss != null and jogador != null:
		boss.global_position = jogador.global_position + Vector2(280, -90)
	for _i in range(50):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var caminho := "user://slice_capture.png"
	var erro := img.save_png(caminho)
	print("CAPTURE ", caminho, " erro=", erro, " user_dir=", OS.get_user_data_dir())
	get_tree().quit(0 if erro == OK else 1)
