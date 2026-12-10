extends Control
## Menu inicial da reconstrucao. A fatia jogavel e a Cidade em Ruinas;
## as demais fases entram no parity (Sprint 3) como botoes/selecao.

const SLICE_SCENE := "res://scenes/levels/cidade_ruinas.tscn"


func _ready() -> void:
	$VBox/PlayButton.pressed.connect(func() -> void:
		get_tree().change_scene_to_file(SLICE_SCENE))
	$VBox/QuitButton.pressed.connect(func() -> void: get_tree().quit())
	var save_node := get_node_or_null("/root/SaveSystem")
	var fechadas := int(save_node.call("cleared_count")) if save_node != null else 0
	$VBox/Subtitle.text = "Reconstrucao em Godot 4 — progresso salvo: %d/16 fases" % fechadas
	_popular_fases()


const FASES: Array = [
	["Cidade em Ruinas", "cidade_ruinas"],
	["Rodovia", "rodovia"],
	["Floresta", "floresta"],
	["Hospital", "hospital"],
	["Caverna", "caverna"],
	["Fabrica", "fabrica"],
	["Patio de Trens", "trens"],
	["Ponte", "ponte"],
	["Pantano", "pantano"],
	["Refinaria", "refinaria"],
	["Subestacao", "subestacao"],
	["Vulcao", "vulcao"],
	["Porto", "porto"],
	["Castelo", "castelo"],
	["Espaco", "espaco"],
	["NUCLEO-CENTRAL", "bunker"],
]


func _popular_fases() -> void:
	var grade: GridContainer = $PhaseGrid
	for fase in FASES:
		var b := Button.new()
		b.text = fase[0]
		b.custom_minimum_size = Vector2(190, 34)
		var cena := "res://scenes/levels/%s.tscn" % fase[1]
		b.pressed.connect(func() -> void: get_tree().change_scene_to_file(cena))
		grade.add_child(b)
