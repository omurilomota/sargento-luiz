extends Control
## Menu inicial da reconstrucao. A fatia jogavel e a Cidade em Ruinas;
## as demais fases entram no parity (Sprint 3) como botoes/selecao.

const SLICE_SCENE := "res://scenes/levels/cidade_ruinas.tscn"


func _ready() -> void:
	$VBox/PlayButton.pressed.connect(func() -> void:
		get_tree().change_scene_to_file(SLICE_SCENE))
	$VBox/QuitButton.pressed.connect(func() -> void: get_tree().quit())
