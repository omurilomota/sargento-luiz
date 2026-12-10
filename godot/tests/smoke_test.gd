extends SceneTree
## Smoke do Sprint 0: o projeto importa, a cena inicial carrega e as
## configurações-base estão de pé. Roda headless e no CI:
##   godot --headless --path godot --script res://tests/smoke_test.gd


func _init() -> void:
	var falhas: Array[String] = []

	var caminho_cena := "res://scenes/boot/main.tscn"
	if not ResourceLoader.exists(caminho_cena):
		falhas.append("cena inicial ausente: " + caminho_cena)
	else:
		var cena: PackedScene = load(caminho_cena)
		if cena == null:
			falhas.append("cena inicial nao carregou: " + caminho_cena)
		else:
			var no := cena.instantiate()
			if no == null or no.name != "Main":
				falhas.append("raiz da cena inicial nao e 'Main'")
			else:
				no.free()

	var largura := int(ProjectSettings.get_setting("display/window/size/viewport_width", 0))
	if largura != 1280:
		falhas.append("viewport_width esperado 1280, veio %d" % largura)

	if falhas.is_empty():
		print("SMOKE GODOT OK — projeto importa e a cena inicial carrega")
		quit(0)
	else:
		for falha in falhas:
			push_error("SMOKE GODOT FALHA — " + falha)
		quit(1)
