extends Control
## Epílogo da campanha: as falas completas de story.ts em tela cheia
## (fundo de concreto, retrato do falante, typewriter). ENTER/clique
## completa e avança; no fim, volta ao menu.

var _idx: int = 0
var _shown: int = 0
var _full: String = ""

@onready var _chip: Label = $Chip
@onready var _portrait: TextureRect = $Portrait
@onready var _body: Label = $Body
@onready var _hint: Label = $Hint

const PORTRAITS := {
	"Luiz": "res://assets/sprites/player/soldier1_hold.png",
	"Vale": "res://assets/sprites/player/womanGreen_hold.png",
	"Fernando": "res://assets/sprites/player/manBrown_hold.png",
}
const CORES := {
	"Luiz": Color(0.478, 0.604, 0.416),
	"Vale": Color(0.376, 0.502, 0.565),
	"Fernando": Color(0.691, 0.439, 0.314),
}


func _ready() -> void:
	var audio := get_node_or_null("/root/AudioDirector")
	if audio != null:
		audio.call("play_music", "epilogo")
	_mostrar()


func _process(delta: float) -> void:
	if _shown < _full.length():
		_shown = mini(_full.length(), _shown + int(55.0 * delta) + 1)
		_body.text = _full.substr(0, _shown)


func _unhandled_input(event: InputEvent) -> void:
	var avancou := false
	if event is InputEventMouseButton and event.is_pressed() \
			and event.button_index == MOUSE_BUTTON_LEFT:
		avancou = true
	elif event.is_action_pressed("advance"):
		avancou = true
	if not avancou:
		return
	if _shown < _full.length():
		_shown = _full.length()
		_body.text = _full
		return
	_idx += 1
	if _idx >= IntroLines.EPILOGUE.size():
		var run := get_node_or_null("/root/RunState")
		if run != null:
			run.call("go_menu")
		return
	_mostrar()


func _mostrar() -> void:
	var linha := str(IntroLines.EPILOGUE[_idx])
	var falante := ""
	var corpo := linha
	var corte := linha.find(": ")
	if corte > 0 and corte < 16 and not linha.substr(0, corte).contains(" "):
		falante = linha.substr(0, corte)
		corpo = linha.substr(corte + 2)
	_full = corpo
	_shown = 0
	_body.text = ""
	_chip.text = falante
	_chip.visible = falante != ""
	_chip.add_theme_color_override("font_color", CORES.get(falante, Color(0.784, 0.722, 0.565)))
	var caminho := str(PORTRAITS.get(falante, ""))
	_portrait.visible = caminho != "" and ResourceLoader.exists(caminho)
	if _portrait.visible:
		_portrait.texture = load(caminho)
	_body.offset_left = 220.0 if _portrait.visible else 80.0
