extends Node
## Captura do Castelo (parity) para conferencia visual do builder.


func _ready() -> void:
	var cena: PackedScene = load("res://scenes/levels/castelo.tscn")
	var nivel: Node2D = cena.instantiate()
	add_child(nivel)
	await get_tree().process_frame
	await get_tree().physics_frame
	nivel.call("skip_intro")
	for _i in range(50):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var erro := img.save_png("user://castelo_capture.png")
	print("CAPTURE castelo erro=", erro)
	get_tree().quit(0 if erro == OK else 1)
