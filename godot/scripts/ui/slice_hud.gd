class_name SliceHud
extends CanvasLayer
## HUD em jogo (grade de 3 colunas do TS, em nos Control do editor):
## esquerda vida/escudo/municao/recarga/moedas/skills; centro fase/onda/
## objetivo/chefe; direita minimapa e toasts. process_mode ALWAYS segura
## a pausa (o mundo congela de verdade, contrato do playtest do TS).
##
## Os nos base vem da cena (16 fases compartilham este script); o resto
## (minimapa, barras, pausa navegavel, retrato) e montado aqui na _ready
## para nao duplicar a montagem em 16 cenas.

signal heal_requested
signal refill_requested
signal shop_left
signal upgrade_requested(kind: String) ## "damage" | "speed" | "hp" | "shield"

const COR_TITULO := Color(0.784, 0.722, 0.565)
const COR_TEXTO := Color(0.8, 0.8, 0.8)
const COR_DIM := Color(0.55, 0.55, 0.55)
const COR_MUSGO := Color(0.478, 0.604, 0.416)
const COR_MOSTARDA := Color(0.627, 0.502, 0.314)
const COR_PERIGO := Color(0.69, 0.439, 0.314)
const PORTRAITS := {
	"Luiz": "res://assets/sprites/player/soldier1_hold.png",
	"Vale": "res://assets/sprites/player/womanGreen_hold.png",
}

var _fonte_bold: SystemFont
var _phase_label: Label
var _wave_bar: ProgressBar
var _objective_detail: Label
var _boss_bar: ProgressBar
var _boss_plate: Panel
var _boss_name: Label
var _weapon_icon: TextureRect
var _center_plate: Panel
var _weapon_nodes: Array = [] ## ficha da arma some com o dialogo por cima
var _boss_telegraph: bool = false
var _reload_bar: ProgressBar
var _shield_label: Label
var _hint_label: Label
var _toast_label: Label
var _toast_left: float = 0.0
var _minimap: Minimap
var _speaker_chip: Label
var _portrait: TextureRect
var _dialogue_full: String = ""
var _dialogue_shown: int = 0
var _hp_frac: float = 1.0
var _pause_buttons: Dictionary = {}


class Minimap:
	extends Control
	var walls: Array = [] ## celulas Vector2i do TileMapLayer (fonte 1)
	var player_pos := Vector2(-1, -1)
	var extra_pos := Vector2(-1, -1) ## P2 no LOCAL
	var enemy_positions: Array = []
	var boss_pos := Vector2(-1, -1)

	func _draw() -> void:
		var mundo := Vector2(30, 20)
		var cel := size / mundo
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.04, 0.045, 0.85))
		for c in walls:
			var cell := c as Vector2i
			draw_rect(Rect2(Vector2(cell.x, cell.y) * cel, cel), Color(0.5, 0.5, 0.5, 0.85))
		for p in enemy_positions:
			draw_circle((p as Vector2) / 64.0 * cel, 3.0, Color(0.69, 0.31, 0.31))
		if boss_pos.x >= 0.0:
			draw_circle(boss_pos / 64.0 * cel, 5.0, Color(0.878, 0.561, 0.439))
		if extra_pos.x >= 0.0:
			draw_circle(extra_pos / 64.0 * cel, 3.5, Color(0.376, 0.502, 0.565))
		if player_pos.x >= 0.0:
			draw_circle(player_pos / 64.0 * cel, 4.0, Color(0.478, 0.604, 0.416))
		draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), Color(0.784, 0.722, 0.565, 0.35), false, 1.0)


@onready var hp_bar: ProgressBar = $Root/HPBar
@onready var hp_label: Label = $Root/HPLabel
@onready var ammo_label: Label = $Root/AmmoLabel
@onready var coins_label: Label = $Root/CoinsLabel
@onready var wave_label: Label = $Root/WaveLabel
@onready var objective_label: Label = $Root/ObjectiveLabel
@onready var boss_label: Label = $Root/BossLabel
@onready var dialogue_panel: Panel = $Root/DialoguePanel
@onready var dialogue_label: Label = $Root/DialoguePanel/DialogueLabel
@onready var pause_panel: Panel = $Root/PausePanel
@onready var shop_panel: Panel = $Root/ShopPanel
@onready var shop_coins_label: Label = $Root/ShopPanel/VBox/ShopCoinsLabel
@onready var end_label: Label = $Root/EndLabel
@onready var skills_label: Label = $Root/SkillLabel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fonte_bold = SystemFont.new()
	_fonte_bold.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
	_fonte_bold.font_weight = 700
	_montar_loja()
	$Root/ShopPanel/VBox/BuyHeal.pressed.connect(func() -> void: heal_requested.emit())
	$Root/ShopPanel/VBox/BuyAmmo.pressed.connect(func() -> void: refill_requested.emit())
	$Root/ShopPanel/VBox/ShopLeave.pressed.connect(func() -> void: shop_left.emit())
	_conectar_upgrade("BuyDamage", "damage")
	_conectar_upgrade("BuySpeed", "speed")
	_conectar_upgrade("BuyMaxHp", "hp")
	_conectar_upgrade("BuyShield", "shield")
	_montar_layout()
	_montar_pausa()
	_estilizar_paineis()


func _conectar_upgrade(nome_no: String, kind: String) -> void:
	var botao := get_node_or_null("Root/ShopPanel/VBox/" + nome_no) as Button
	if botao != null:
		var capturado := kind
		botao.pressed.connect(func() -> void: upgrade_requested.emit(capturado))


# --- montagem do layout (3 colunas, inset 12 como no TS) ---

func _rotulo(texto: String, tamanho: int, cor: Color, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = texto
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	if bold:
		l.add_theme_font_override("font", _fonte_bold)
	return l


func _colocar(c: Control, ax: float, ay: float, bx: float, by: float,
		ol: float, ot: float, orr: float, ob: float) -> void:
	c.anchor_left = ax
	c.anchor_top = ay
	c.anchor_right = bx
	c.anchor_bottom = by
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = orr
	c.offset_bottom = ob


func _barra(largura: float, altura: float, cor_fill: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(largura, altura)
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(0.06, 0.06, 0.06, 0.85)
	fundo.border_color = Color(0.784, 0.722, 0.565, 0.25)
	fundo.set_border_width_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = cor_fill
	b.add_theme_stylebox_override("background", fundo)
	b.add_theme_stylebox_override("fill", fill)
	return b


## Placa tematica (mesma linguagem do menu): concreto escuro + borda latao.
func _placa(parent: Control, ax: float, ay: float, bx: float, by: float,
		ol: float, ot: float, orr: float, ob: float) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.055, 0.052, 0.048, 0.86)
	s.border_color = Color(0.784, 0.722, 0.565, 0.4)
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	p.add_theme_stylebox_override("panel", s)
	parent.add_child(p)
	_colocar(p, ax, ay, bx, by, ol, ot, orr, ob)
	parent.move_child(p, 0)
	return p


func _criar_placa_esquerda() -> void:
	_placa($Root, 0, 0, 0, 0, 6, 6, 346, 110)


func _criar_ficha_arma() -> void:
	var root := $Root as Control
	var placa := _placa(root, 1, 1, 1, 1, -256, -104, -12, -12)
	_weapon_nodes = [placa]
	_weapon_icon = TextureRect.new()
	_weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_weapon_icon.texture_filter = TextureRect.TEXTURE_FILTER_NEAREST
	_weapon_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_weapon_icon)
	_weapon_nodes.append(_weapon_icon)
	_colocar(_weapon_icon, 1, 1, 1, 1, -248, -96, -204, -52)
	_colocar(ammo_label, 1, 1, 1, 1, -196, -92, -20, -68)
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_estilo(ammo_label, 16, Color(0.91, 0.86, 0.75), true)
	_reload_bar = _barra(176, 6, COR_TEXTO)
	_reload_bar.visible = false
	root.add_child(_reload_bar)
	_weapon_nodes.append(_reload_bar)
	_weapon_nodes.append(ammo_label)
	_colocar(_reload_bar, 1, 1, 1, 1, -196, -60, -20, -54)
	var dica := _rotulo("1-9/Q troca · R recarrega", 9, COR_DIM)
	root.add_child(dica)
	_weapon_nodes.append(dica)
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_colocar(dica, 1, 1, 1, 1, -196, -48, -20, -34)


const WEAPON_POSE := {
	"Pistola": "gun", "Shotgun": "gun", "Metralhadora": "machine",
	"Sniper": "gun", "Laser": "silencer", "Raios": "silencer",
	"Gel": "silencer", "RPG": "gun", "Granada": "gun", "Mina": "gun",
	"Destruidor": "gun",
}


## Loja reconstruida por codigo (fonte unica nas 16 fases): cabecalho,
## linhas com icone/titulo/descricao/preco no padrao das linhas do menu
## e rodape de atalhos como o shop.ts. Os nomes dos nos sao os mesmos
## que a cena ja tinha — os sinais nao mudam.
func _montar_loja() -> void:
	var vbox := $Root/ShopPanel/VBox as VBoxContainer
	for filho in vbox.get_children():
		vbox.remove_child(filho)
		filho.queue_free()
	shop_panel.offset_left = -360
	shop_panel.offset_right = 360
	shop_panel.offset_top = -235
	shop_panel.offset_bottom = 235
	vbox.add_theme_constant_override("separation", 8)
	var titulo := _rotulo("LOJA", 20, COR_TITULO, true)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(titulo)
	shop_coins_label = _rotulo("Saldo: 0 moedas", 13, COR_MOSTARDA, true)
	shop_coins_label.name = "ShopCoinsLabel"
	shop_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(shop_coins_label)
	_linha_loja(vbox, "BuyHeal", "Medkit", "+30 HP na hora", "50",
		"res://assets/sprites/tiles/tile_129.png")
	_linha_loja(vbox, "BuyAmmo", "Repor pentes", "todas as armas cheias", "30",
		"res://assets/sprites/ui/large_bullet.png")
	_linha_loja(vbox, "BuyDamage", "Dano +10%", "permanente nesta run", "80",
		"res://assets/sprites/ui/large_bullet.png", Color(0.878, 0.561, 0.439))
	_linha_loja(vbox, "BuySpeed", "Velocidade +5%", "permanente nesta run", "60",
		"res://assets/sprites/player/survivor1_stand.png")
	_linha_loja(vbox, "BuyMaxHp", "Vida máxima +20", "permanente nesta run · cura 20", "70",
		"res://assets/sprites/player/manBlue_stand.png")
	_linha_loja(vbox, "BuyShield", "Escudo +1 carga", "permanente nesta run", "90",
		"res://assets/sprites/player/robot1_stand.png")
	var sair := Button.new()
	sair.name = "ShopLeave"
	sair.text = "Sair — ENTER continuar"
	sair.custom_minimum_size = Vector2(0, 40)
	sair.focus_mode = Control.FOCUS_NONE
	vbox.add_child(sair)
	var dica := _rotulo("ENTER continuar · M música · S efeitos · O configurações", 10, COR_DIM)
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(dica)


func _linha_loja(vbox: VBoxContainer, nome: String, titulo: String, desc: String,
		preco: String, icone: String, tinta: Color = Color.WHITE) -> void:
	var b := Button.new()
	b.name = nome
	b.text = ""
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 52)
	if ResourceLoader.exists(icone):
		var img := TextureRect.new()
		img.texture = load(icone)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.texture_filter = TextureRect.TEXTURE_FILTER_NEAREST
		img.modulate = tinta
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(img)
		_colocar(img, 0, 0, 0, 0, 10, 9, 44, 43)
	var rot_titulo := _rotulo(titulo, 14, COR_TEXTO, true)
	b.add_child(rot_titulo)
	_colocar(rot_titulo, 0, 0, 0, 0, 54, 5, 340, 25)
	var rot_desc := _rotulo(desc, 11, COR_DIM)
	b.add_child(rot_desc)
	_colocar(rot_desc, 0, 0, 0, 0, 54, 27, 430, 45)
	var rot_preco := _rotulo(preco + " moedas", 13, COR_MOSTARDA, true)
	b.add_child(rot_preco)
	rot_preco.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_colocar(rot_preco, 0, 0, 1, 0, -120, 14, -12, 36)
	vbox.add_child(b)


func _montar_layout() -> void:
	var root := $Root as Control
	# esquerda: HP, escudo, municao+recarga, moedas, skills
	_colocar(hp_bar, 0, 0, 0, 0, 12, 12, 252, 26)
	hp_bar.add_theme_stylebox_override("fill", _fill(COR_MUSGO))
	_colocar(hp_label, 0, 0, 0, 0, 12, 28, 340, 46)
	_estilo(hp_label, 13, COR_TEXTO)
	_shield_label = _rotulo("", 11, COR_DIM)
	$Root.add_child(_shield_label)
	_colocar(_shield_label, 0, 0, 0, 0, 12, 46, 340, 62)
	_colocar(coins_label, 0, 0, 0, 0, 12, 64, 340, 82)
	_estilo(coins_label, 13, COR_MOSTARDA, true)
	_colocar(skills_label, 0, 0, 0, 0, 12, 84, 420, 102)
	_estilo(skills_label, 11, COR_DIM)
	_criar_placa_esquerda()
	_criar_ficha_arma()

	# centro: fase, barra+rotulo de onda, objetivo(+detalhe), chefe
	_center_plate = _placa($Root, 0.5, 0, 0.5, 0, -272, 6, 272, 92)
	_center_plate.visible = false
	_phase_label = _rotulo("", 11, COR_DIM, true)
	$Root.add_child(_phase_label)
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_colocar(_phase_label, 0, 0, 1, 0, 0, 8, 0, 24)
	_wave_bar = _barra(320, 7, COR_MOSTARDA)
	_wave_bar.visible = false
	$Root.add_child(_wave_bar)
	_colocar(_wave_bar, 0.5, 0, 0.5, 0, -160, 26, 160, 33)
	_colocar(wave_label, 0, 0, 1, 0, 0, 34, 0, 52)
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_estilo(wave_label, 12, COR_DIM)
	_colocar(objective_label, 0, 0, 1, 0, 0, 52, 0, 72)
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_estilo(objective_label, 13, COR_TEXTO, true)
	_objective_detail = _rotulo("", 11, COR_DIM)
	$Root.add_child(_objective_detail)
	_objective_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_colocar(_objective_detail, 0, 0, 1, 0, 0, 72, 0, 88)
	_boss_name = _rotulo("", 12, COR_PERIGO, true)
	$Root.add_child(_boss_name)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_colocar(_boss_name, 0, 0, 1, 0, 0, 90, 0, 106)
	_boss_name.visible = false
	_boss_plate = _placa($Root, 0.5, 0, 0.5, 0, -278, 86, 278, 146)
	_boss_plate.visible = false
	_boss_bar = _barra(520, 10, Color(0.545, 0.251, 0.251))
	$Root.add_child(_boss_bar)
	_colocar(_boss_bar, 0.5, 0, 0.5, 0, -260, 108, 260, 118)
	_boss_bar.visible = false
	_colocar(boss_label, 0, 0, 1, 0, 0, 120, 0, 138)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_estilo(boss_label, 11, COR_PERIGO)

	# direita: minimapa emoldurado + toasts
	_placa($Root, 1, 0, 1, 0, -204, 6, -6, 150)
	var mapa_rot := _rotulo("MAPA", 10, COR_DIM, true)
	$Root.add_child(mapa_rot)
	mapa_rot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_colocar(mapa_rot, 1, 0, 1, 0, -196, 8, -20, 24)
	_minimap = Minimap.new()
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Root.add_child(_minimap)
	_colocar(_minimap, 1, 0, 1, 0, -188, 26, -12, 143)
	_toast_label = _rotulo("", 12, COR_MOSTARDA, true)
	$Root.add_child(_toast_label)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_colocar(_toast_label, 1, 0, 1, 0, -320, 138, -12, 176)
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.modulate.a = 0.0

	# rodape: dica contextual e fim de fase/estado
	_hint_label = _rotulo("", 11, COR_DIM)
	$Root.add_child(_hint_label)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_colocar(_hint_label, 0, 1, 1, 1, 0, -128, 0, -112)
	_estilo(end_label, 16, COR_TEXTO, true)

	# dialogo: chip do falante + retrato do pack
	_speaker_chip = _rotulo("", 11, COR_MOSTARDA, true)
	dialogue_panel.add_child(_speaker_chip)
	_colocar(_speaker_chip, 0, 0, 0, 0, 84, 4, 300, 20)
	_speaker_chip.visible = false
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = TextureRect.TEXTURE_FILTER_NEAREST
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_panel.add_child(_portrait)
	_colocar(_portrait, 0, 0, 0, 0, 12, 22, 76, 86)
	_portrait.visible = false
	_estilo(dialogue_label, 14, COR_TEXTO)


func _fill(cor: Color) -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.bg_color = cor
	return f


func _estilo(l: Label, tamanho: int, cor: Color, bold: bool = false) -> void:
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	if bold:
		l.add_theme_font_override("font", _fonte_bold)


func _estilo_painel(p: Panel) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.05, 0.055, 0.92)
	s.border_color = Color(0.784, 0.722, 0.565, 0.35)
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", s)


func _estilo_botao(b: Button) -> void:
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", COR_TEXTO)
	for estado in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(1, 1, 1, 0.04 if estado == "normal" else 0.09 if estado == "hover" else 0.12)
		s.border_color = Color(1, 1, 1, 0.12) if estado == "normal" else COR_TITULO
		s.set_border_width_all(1)
		s.set_corner_radius_all(3)
		b.add_theme_stylebox_override(estado, s)


func _estilizar_paineis() -> void:
	_estilo_painel(dialogue_panel)
	_estilo_painel(shop_panel)
	_estilo_painel(pause_panel)
	shop_panel.offset_left = -360
	shop_panel.offset_right = 360
	shop_panel.offset_top = -235
	shop_panel.offset_bottom = 235
	for filho in $Root/ShopPanel/VBox.get_children():
		if filho is Button:
			_estilo_botao(filho)


func _montar_pausa() -> void:
	pause_panel.offset_top = -130
	pause_panel.offset_bottom = 130
	pause_panel.offset_left = -180
	pause_panel.offset_right = 180
	var caixa := VBoxContainer.new()
	caixa.set_anchors_preset(Control.PRESET_FULL_RECT)
	caixa.add_theme_constant_override("separation", 8)
	pause_panel.add_child(caixa)
	var titulo := _rotulo("PAUSADO", 15, COR_TITULO, true)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(titulo)
	_criar_botao_pausa(caixa, "resume", "Continuar", func() -> void: toggle_pause())
	_criar_botao_pausa(caixa, "music", "Música", func() -> void: _alternar_flag_pausa("music_on", "set_music_enabled", "music"))
	_criar_botao_pausa(caixa, "sfx", "Efeitos", func() -> void: _alternar_flag_pausa("sfx_on", "set_sfx_enabled", "sfx"))
	_criar_botao_pausa(caixa, "menu", "Voltar ao menu", func() -> void:
		get_tree().paused = false
		var run := get_node_or_null("/root/RunState")
		if run != null:
			run.call("go_menu"))
	_atualizar_botoes_pausa()
	var rotulo_antigo := pause_panel.get_node_or_null("PauseLabel") as Label
	if rotulo_antigo != null:
		rotulo_antigo.visible = false


func _criar_botao_pausa(caixa: VBoxContainer, chave: String, texto: String, ao_clicar: Callable) -> void:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(0, 34)
	_estilo_botao(b)
	b.pressed.connect(ao_clicar)
	caixa.add_child(b)
	_pause_buttons[chave] = b


func _alternar_flag_pausa(chave_save: String, metodo_audio: String, chave_botao: String) -> void:
	var save := get_node_or_null("/root/SaveSystem")
	if save == null:
		return
	var novo := not bool(save.call(chave_save))
	save.call("set_" + chave_save, novo)
	var audio := get_node_or_null("/root/AudioDirector")
	if audio != null:
		audio.call(metodo_audio, novo)
	_atualizar_botoes_pausa()


func _atualizar_botoes_pausa() -> void:
	var save := get_node_or_null("/root/SaveSystem")
	if save == null:
		return
	if _pause_buttons.has("music"):
		(_pause_buttons["music"] as Button).text = "Música: %s" % (
			"LIGADA" if bool(save.call("music_on")) else "DESLIGADA")
	if _pause_buttons.has("sfx"):
		(_pause_buttons["sfx"] as Button).text = "Efeitos: %s" % (
			"LIGADOS" if bool(save.call("sfx_on")) else "DESLIGADOS")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		toggle_pause()


func toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	pause_panel.visible = get_tree().paused
	if get_tree().paused:
		_atualizar_botoes_pausa()
		if _pause_buttons.has("resume"):
			(_pause_buttons["resume"] as Button).grab_focus()
	elif get_viewport().gui_get_focus_owner() != null:
		get_viewport().gui_get_focus_owner().release_focus()


func _process(delta: float) -> void:
	# typewriter do dialogo (55 caracteres/s)
	if _dialogue_shown < _dialogue_full.length():
		_dialogue_shown = mini(_dialogue_full.length(), _dialogue_shown + int(55.0 * delta) + 1)
		dialogue_label.text = _dialogue_full.substr(0, _dialogue_shown)
	if _toast_left > 0.0:
		_toast_left -= delta
		_toast_label.modulate.a = clampf(_toast_left / 0.8, 0.0, 1.0)
	if _hp_frac > 0.0 and _hp_frac < 0.3:
		var pulso := 0.75 + 0.25 * sin(float(Time.get_ticks_msec()) / 180.0)
		hp_bar.modulate = Color(1.4 * pulso, pulso, pulso)
	else:
		hp_bar.modulate = Color.WHITE
	if _boss_telegraph and _boss_bar.visible:
		var pulso2 := 0.8 + 0.2 * sin(float(Time.get_ticks_msec()) / 90.0)
		_boss_bar.modulate = Color(1.5 * pulso2, pulso2, pulso2)
	else:
		_boss_bar.modulate = Color.WHITE


# --- API usada pelos niveis (sinais de cima) ---

func set_health(value: float, maximum: float) -> void:
	hp_bar.max_value = maximum
	hp_bar.value = value
	_hp_frac = value / maxf(maximum, 1.0)
	hp_label.text = "HP %d/%d" % [int(value), int(maximum)]


func set_shield(charges: int, maximum: int) -> void:
	var bolas := ""
	for i in range(maximum):
		bolas += "●" if i < charges else "○"
	_shield_label.text = "Escudo %s (%d)" % [bolas, charges]


func set_ammo(current: int, magazine: int, weapon_name: String) -> void:
	ammo_label.text = "%s — %d/%d" % [weapon_name, current, magazine]
	if _weapon_icon != null:
		var pose := String(WEAPON_POSE.get(weapon_name, "gun"))
		var caminho := "res://assets/sprites/player/manBlue_%s.png" % pose
		if ResourceLoader.exists(caminho):
			_weapon_icon.texture = load(caminho)


func set_reload_progress(frac: float) -> void:
	_reload_bar.visible = frac >= 0.0
	if frac >= 0.0:
		_reload_bar.value = frac * 100.0


func set_coins(amount: int) -> void:
	coins_label.text = "Moedas: %d" % amount
	shop_coins_label.text = "Saldo: %d moedas" % amount


var _phase_text: String = ""
var _score: int = 0


func set_phase_name(texto: String) -> void:
	_phase_text = texto.to_upper()
	_atualizar_fase_score()


func set_score(valor: int) -> void:
	_score = valor
	_atualizar_fase_score()


func _atualizar_fase_score() -> void:
	_phase_label.text = _phase_text + (" · %d PTS" % _score if _score > 0 else "")


func _atualizar_placa_centro() -> void:
	if _center_plate != null:
		_center_plate.visible = wave_label.text != "" or objective_label.text != "" \
			or (_boss_bar != null and _boss_bar.visible)


func set_wave(text: String) -> void:
	wave_label.text = text
	_wave_bar.visible = text != ""
	_atualizar_placa_centro()


func set_wave_progress(frac: float) -> void:
	_wave_bar.value = clampf(frac, 0.0, 1.0) * 100.0


func set_objective(text: String) -> void:
	objective_label.text = text
	_atualizar_placa_centro()


func set_objective_detail(text: String) -> void:
	_objective_detail.text = text


func set_boss(text: String) -> void:
	boss_label.text = text


func set_boss_health(value: float, maximum: float, nome: String, telegraph: bool = false) -> void:
	var ativo := maximum > 0.0 and value > 0.0
	_boss_bar.visible = ativo
	_boss_name.visible = ativo
	if _boss_plate != null:
		_boss_plate.visible = ativo
	_atualizar_placa_centro()
	if ativo:
		_boss_bar.max_value = maximum
		_boss_bar.value = value
		_boss_name.text = nome
	_boss_telegraph = telegraph


func set_minimap(walls: Array, player_pos: Vector2, enemy_positions: Array,
		boss_pos: Vector2, extra_pos: Vector2 = Vector2(-1, -1)) -> void:
	_minimap.walls = walls
	_minimap.player_pos = player_pos
	_minimap.enemy_positions = enemy_positions
	_minimap.boss_pos = boss_pos
	_minimap.extra_pos = extra_pos
	_minimap.queue_redraw()


func set_hint(text: String) -> void:
	_hint_label.text = text


func toast(text: String) -> void:
	_toast_label.text = text
	_toast_left = 3.0
	_toast_label.modulate.a = 1.0


func set_dialogue(text: String) -> void:
	dialogue_panel.visible = text != ""
	for no in _weapon_nodes:
		(no as CanvasItem).visible = text == ""
	if text == "":
		_dialogue_full = ""
		_speaker_chip.visible = false
		_portrait.visible = false
		return
	# "Falante: resto" vira chip + retrato; o typewriter revela o resto.
	var corpo := text
	var falante := ""
	var corte := text.find(": ")
	if corte > 0 and corte < 16 and not text.substr(0, corte).contains(" "):
		falante = text.substr(0, corte)
		corpo = text.substr(corte + 2)
	_dialogue_full = corpo
	_dialogue_shown = 0
	dialogue_label.text = ""
	_speaker_chip.text = falante
	_speaker_chip.visible = falante != ""
	var caminho := String(PORTRAITS.get(falante, ""))
	_portrait.visible = caminho != "" and ResourceLoader.exists(caminho)
	if _portrait.visible:
		_portrait.texture = load(caminho)
	dialogue_label.offset_left = 84.0 if _portrait.visible else 12.0
	_speaker_chip.offset_left = 84.0 if _portrait.visible else 12.0


func is_typing() -> bool:
	return _dialogue_shown < _dialogue_full.length()


func complete_typing() -> void:
	_dialogue_shown = _dialogue_full.length()
	dialogue_label.text = _dialogue_full


func show_shop(value: bool) -> void:
	shop_panel.visible = value


func set_skills(text: String) -> void:
	skills_label.text = text


func set_end(text: String) -> void:
	end_label.text = text
	end_label.visible = text != ""
