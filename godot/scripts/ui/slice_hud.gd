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
signal upgrade_requested(kind: String) ## "damage" | "speed" | "hp" | "shield" | "piece:<id>"
signal weapon_requested(index: int)
signal perk_requested()
signal skin_requested(idx: int)
signal lembranca_requested(id: String)

const COR_TITULO := Color(0.784, 0.722, 0.565)
const COR_TEXTO := Color(0.8, 0.8, 0.8)
const COR_DIM := Color(0.55, 0.55, 0.55)
const COR_MUSGO := Color(0.478, 0.604, 0.416)
const COR_MOSTARDA := Color(0.627, 0.502, 0.314)
const COR_PERIGO := Color(0.69, 0.439, 0.314)
const PORTRAITS := {
	"Luiz": "res://assets/sprites/player/soldier1_hold.png",
	"Vale": "res://assets/sprites/player/womanGreen_hold.png",
	"Nivaldo": "res://assets/sprites/characters/nivaldo_hold.png",
	"Célia": "res://assets/sprites/characters/celia_hold.png",
	"Zuleica": "res://assets/sprites/characters/zuleica_hold.png",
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
var _medkits_label: Label
var _xp_label: Label
var _power_label: Label
var _combo_label: Label
var _combo: int = 0
var _combo_left: float = 0.0
var _sheet_panel: Panel
var _sheet_rows: VBoxContainer
var _missoes_rows: VBoxContainer = null ## seção MISSÕES da ficha TAB (V3)
var _diary_label: Label
var _records_label: Label
var _pause_dim: ColorRect
var _reload_bar: ProgressBar
var _shield_label: Label
var _hint_label: Label
var _toast_label: Label
var _toast_left: float = 0.0
var _minimap: Minimap
var _speaker_chip: Label
var _portrait: TextureRect
var _shop_dim: ColorRect
var _grain_rect: ColorRect = null ## assinatura visual (grain.gdshader) sob o HUD
var _loja_rows: Array = []
var _loja_idx: int = 0
var _det_icon: TextureRect
var _det_titulo: Label
var _det_desc: Label
var _det_preco: Label
var _det_nivel: Label
var _loja_lista: VBoxContainer
var _loja_rolagem: ScrollContainer
var _boss_ativo: bool = false
var _coluna_armas: VBoxContainer
var _coluna_perk: VBoxContainer
var _coluna_skins: VBoxContainer
var _coluna_lembrancas: VBoxContainer
var _lembranca_rows: Array = []
var _skin_rows: Array = []
var _loja_diario: Label
var _shop_tween: Tween = null
var _weapon_rows: Array = []
var _perk_row: Button = null

const LOJA_ITENS: Array = [
	{"nome": "BuyHeal", "titulo": "Medkit", "desc": "+30 HP na hora", "preco": "50", "icone": "res://assets/sprites/tiles/tile_129.png", "kind": "heal"},
	{"nome": "BuyAmmo", "titulo": "Repor munição", "desc": "reservas cheias por calibre", "preco": "30", "icone": "res://assets/sprites/ui/large_bullet.png", "kind": "ammo"},
	{"nome": "BuyDamage", "titulo": "Dano +10%", "desc": "permanente nesta run, empilha com a classe e a fúria", "preco": "80", "icone": "res://assets/sprites/ui/large_bullet.png", "kind": "damage"},
	{"nome": "BuySpeed", "titulo": "Velocidade +5%", "desc": "permanente nesta run", "preco": "60", "icone": "res://assets/sprites/player/survivor1_stand.png", "kind": "speed"},
	{"nome": "BuyMaxHp", "titulo": "Vida máxima +20", "desc": "permanente nesta run · cura 20 na compra", "preco": "70", "icone": "res://assets/sprites/player/manBlue_stand.png", "kind": "hp"},
	{"nome": "BuyShield", "titulo": "Escudo +1 carga", "desc": "permanente nesta run · +1 carga máxima de escudo", "preco": "90", "icone": "res://assets/sprites/player/robot1_stand.png", "kind": "shield"},
	{"nome": "BuyPecaMira", "titulo": "Peça: Mira refinada", "desc": "dano das armas +8%", "preco": "100", "icone": "res://assets/sprites/ui/large_bullet.png", "kind": "piece:mira"},
	{"nome": "BuyPecaMola", "titulo": "Peça: Mola rápida", "desc": "recarga 15% mais rápida", "preco": "80", "icone": "res://assets/sprites/ui/large_bullet.png", "kind": "piece:mola"},
	{"nome": "BuyPecaCabo", "titulo": "Peça: Cabo estendido", "desc": "+2 de munição no pente de todas as armas", "preco": "90", "icone": "res://assets/sprites/ui/large_bullet.png", "kind": "piece:cabo"},
]
var _dialogue_full: String = ""
var _dialogue_shown: int = 0
var _radio_label: Label = null ## legenda de rádio em combate (topo, sem caixa grande)
var _radio_left: float = 0.0 ## segundos até a legenda sumir
var _prompt_label: Label = null ## prompt de interação sobre a caixa de diálogo
var _prompt_texto: String = ""
var _fala_falante: String = "" ## dono da conversa com NPC em andamento
var _fala_fila: Array = [] ## linhas restantes da conversa; [0] é a atual
var _fala_interna: bool = false ## set_dialogue da própria fila não a cancela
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
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.04, 0.045, 0.45))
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
	_montar_grain()
	_montar_loja()
	_botao_loja("BuyHeal").pressed.connect(func() -> void: heal_requested.emit())
	_botao_loja("BuyAmmo").pressed.connect(func() -> void: refill_requested.emit())
	_botao_loja("ShopLeave").pressed.connect(func() -> void: shop_left.emit())
	_conectar_upgrade("BuyDamage", "damage")
	_conectar_upgrade("BuySpeed", "speed")
	_conectar_upgrade("BuyMaxHp", "hp")
	_conectar_upgrade("BuyShield", "shield")
	_montar_layout()
	_montar_pausa()
	_estilizar_paineis()


## Grain/dither em tela cheia, primeiro filho do Root: processa o mundo
## e tudo que veio antes; HUD/pausa/loja desenham por cima, legíveis.
func _montar_grain() -> void:
	_grain_rect = ColorRect.new()
	_grain_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/grain.gdshader")
	_grain_rect.material = mat
	var save := get_node_or_null("/root/SaveSystem")
	_grain_rect.visible = bool(save.call("grain_on")) if save != null else true
	$Root.add_child(_grain_rect)
	_colocar(_grain_rect, 0, 0, 1, 1, 0, 0, 0, 0)
	$Root.move_child(_grain_rect, 0)


func _alternar_grain() -> void:
	var save := get_node_or_null("/root/SaveSystem")
	if save == null:
		return
	var novo := not bool(save.call("grain_on"))
	save.call("set_grain_on", novo)
	if _grain_rect != null:
		_grain_rect.visible = novo
	_atualizar_botoes_pausa()


## Busca recursiva: com as duas colunas os botoes nao sao filhos diretos da VBox.
func _botao_loja(nome_no: String) -> Button:
	return shop_panel.find_child(nome_no, true, false) as Button


func _conectar_upgrade(nome_no: String, kind: String) -> void:
	var botao := _botao_loja(nome_no)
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


## HUD sem placa: texto sobre o mundo com sombra, como no TS
## (painel sólido foi removido de lá — placa preta bloqueia a vista).
## Mantém a API de _placa: o painel retornado fica fora da árvore.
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
	_colocar(p, ax, ay, bx, by, ol, ot, orr, ob)
	p.visible = false
	return p


func _criar_placa_esquerda() -> void:
	_placa($Root, 0, 0, 0, 0, 6, 6, 346, 124)


func _criar_ficha_arma() -> void:
	var root := $Root as Control
	var placa := _placa(root, 1, 1, 1, 1, -346, -104, -12, -12)
	_weapon_nodes = [placa]
	_weapon_icon = TextureRect.new()
	_weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_weapon_icon.texture_filter = TextureRect.TEXTURE_FILTER_NEAREST
	_weapon_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_weapon_icon)
	_weapon_nodes.append(_weapon_icon)
	_colocar(_weapon_icon, 1, 1, 1, 1, -248, -96, -204, -52)
	_colocar(ammo_label, 1, 1, 1, 1, -330, -92, -20, -68)
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_estilo(ammo_label, 13, Color(0.91, 0.86, 0.75), true)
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
	# Tela cheia: escurece o mundo e o painel cobre a tela com margem de 28px.
	_shop_dim = ColorRect.new()
	_shop_dim.color = Color(0, 0, 0, 0.55)
	_shop_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Root.add_child(_shop_dim)
	_colocar(_shop_dim, 0, 0, 1, 1, 0, 0, 0, 0)
	$Root.move_child(_shop_dim, shop_panel.get_index())
	_shop_dim.visible = false
	_colocar(shop_panel, 0, 0, 1, 1, 44, 40, -44, -40)

	var vbox := $Root/ShopPanel/VBox as VBoxContainer
	for filho in vbox.get_children():
		vbox.remove_child(filho)
		filho.queue_free()
	vbox.add_theme_constant_override("separation", 14)
	var titulo := _rotulo("LOJA", 22, COR_TITULO, true)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(titulo)
	shop_coins_label = _rotulo("Saldo: 0 moedas", 13, COR_MOSTARDA, true)
	shop_coins_label.name = "ShopCoinsLabel"
	shop_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(shop_coins_label)
	var vendedor := HBoxContainer.new()
	vendedor.alignment = BoxContainer.ALIGNMENT_CENTER
	vendedor.add_theme_constant_override("separation", 12)
	vbox.add_child(vendedor)
	var retrato := TextureRect.new()
	retrato.custom_minimum_size = Vector2(36, 36)
	retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	retrato.texture_filter = TextureRect.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/sprites/player/manBrown_hold.png"):
		retrato.texture = load("res://assets/sprites/player/manBrown_hold.png")
	vendedor.add_child(retrato)
	vendedor.add_child(_rotulo("Bóris, o ferragista — compro o que você achar.", 11, COR_DIM))

	var corpo := HBoxContainer.new()
	corpo.add_theme_constant_override("separation", 24)
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(corpo)
	# Rolagem única com as duas colunas de seções (layout do TS: seções
	# empilhadas com cabeçalho, skins e diário embaixo das colunas).
	var rolagem := ScrollContainer.new()
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rolagem.follow_focus = true
	rolagem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corpo.add_child(rolagem)
	_loja_rolagem = rolagem
	var raiz_col := VBoxContainer.new()
	raiz_col.add_theme_constant_override("separation", 14)
	raiz_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.add_child(raiz_col)
	_loja_lista = raiz_col
	var colunas := HBoxContainer.new()
	colunas.add_theme_constant_override("separation", 24)
	colunas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	raiz_col.add_child(colunas)
	var col_esq := _coluna_secao(colunas)
	var col_dir := _coluna_secao(colunas)
	_secao_loja(col_esq, "ARMAS")
	_coluna_armas = _coluna_secao(col_esq)
	_secao_loja(col_esq, "CONSUMO")
	var col_consumo := _coluna_secao(col_esq)
	_secao_loja(col_esq, "PEÇAS")
	var col_pecas := _coluna_secao(col_esq)
	_secao_loja(col_dir, "UPGRADES")
	var col_upgrades := _coluna_secao(col_dir)
	_secao_loja(col_dir, "PERK DA VEZ")
	_coluna_perk = _coluna_secao(col_dir)
	_secao_loja(col_dir, "LEMBRANÇAS")
	_coluna_lembrancas = _coluna_secao(col_dir)
	_loja_rows.clear()
	for i in range(LOJA_ITENS.size()):
		var item: Dictionary = LOJA_ITENS[i]
		var kind_item := str(item["kind"])
		var destino: VBoxContainer = col_consumo
		if kind_item.begins_with("piece:"):
			destino = col_pecas
		elif kind_item in ["damage", "speed", "hp", "shield"]:
			destino = col_upgrades
		_linha_loja(destino, i, item)
	# Skins fora da prateleira: posse troca na pausa; compra volta quando
	# houver sprite de skin de verdade (loja enxuta é a regra nova).
	_secao_loja(raiz_col, "DIÁRIO")
	_loja_diario = _rotulo("", 11, COR_DIM)
	_loja_diario.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	raiz_col.add_child(_loja_diario)

	var detalhe := Panel.new()
	detalhe.custom_minimum_size = Vector2(300, 0)
	corpo.add_child(detalhe)
	_estilo_painel(detalhe)
	var det_vbox := VBoxContainer.new()
	det_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	det_vbox.offset_left = 12
	det_vbox.offset_right = -12
	det_vbox.offset_top = 10
	det_vbox.offset_bottom = -10
	det_vbox.add_theme_constant_override("separation", 12)
	detalhe.add_child(det_vbox)
	_det_icon = TextureRect.new()
	_det_icon.custom_minimum_size = Vector2(0, 110)
	_det_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_det_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_det_icon.texture_filter = TextureRect.TEXTURE_FILTER_NEAREST
	_det_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	det_vbox.add_child(_det_icon)
	_det_titulo = _rotulo("", 17, COR_TEXTO, true)
	_det_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	det_vbox.add_child(_det_titulo)
	_det_desc = _rotulo("", 12, COR_DIM)
	_det_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_det_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	det_vbox.add_child(_det_desc)
	_det_nivel = _rotulo("", 11, COR_MOSTARDA)
	_det_nivel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	det_vbox.add_child(_det_nivel)
	_det_preco = _rotulo("", 16, COR_MOSTARDA, true)
	_det_preco.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	det_vbox.add_child(_det_preco)

	var sair := Button.new()
	sair.name = "ShopLeave"
	sair.text = "Sair — ESC continuar"
	sair.custom_minimum_size = Vector2(0, 42)
	sair.focus_mode = Control.FOCUS_NONE
	vbox.add_child(sair)
	var dica := _rotulo("W/S escolher · ENTER comprar · ESC continuar · M música · S efeitos · O configurações", 11, COR_DIM)
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(dica)
	_selecionar_loja(0)


func _coluna_secao(pai: Container) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pai.add_child(v)
	return v


## Cabeçalho de seção da loja (ARMAS/CONSUMO/PEÇAS/UPGRADES... como no TS).
func _secao_loja(pai: Container, titulo: String) -> void:
	var rot := _rotulo(titulo, 13, COR_TITULO, true)
	pai.add_child(rot)
	var linha_sep := HSeparator.new()
	linha_sep.modulate.a = 0.35
	pai.add_child(linha_sep)


func _linha_loja(lista: VBoxContainer, indice: int, item: Dictionary) -> Button:
	var b := Button.new()
	b.name = str(item["nome"])
	b.text = ""
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 64)
	var icone := str(item["icone"])
	if ResourceLoader.exists(icone):
		var img := TextureRect.new()
		img.texture = load(icone)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.texture_filter = TextureRect.TEXTURE_FILTER_NEAREST
		img.modulate = item.get("tinta", Color.WHITE)
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(img)
		_colocar(img, 0, 0, 0, 0, 12, 12, 48, 48)
	var rot_titulo := _rotulo(str(item["titulo"]), 15, COR_TEXTO, true)
	b.add_child(rot_titulo)
	_colocar(rot_titulo, 0, 0, 0, 0, 60, 8, 360, 30)
	var rot_desc := _rotulo(str(item["desc"]), 11, COR_DIM)
	b.add_child(rot_desc)
	_colocar(rot_desc, 0, 0, 0, 0, 60, 32, 460, 52)
	var rot_preco := _rotulo(str(item["preco"]) + " moedas", 14, COR_MOSTARDA, true)
	b.add_child(rot_preco)
	rot_preco.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_colocar(rot_preco, 0, 0, 1, 0, -140, 18, -12, 42)
	b.mouse_entered.connect(func() -> void: _selecionar_loja(indice, false))
	b.pressed.connect(func() -> void: _selecionar_loja(indice))
	lista.add_child(b)
	_loja_rows.append({"button": b, "item": item})
	return b


## Selecao da loja: destaca a linha e preenche o painel de detalhe.
## rolar=false no hover: o mouse só seleciona; rolar a loja é do jogador
## (wheel/teclado) — forçar o scroll a cada linha sob o cursor brigava
## com o wheel e flickava a loja inteira.
func _selecionar_loja(indice: int, rolar: bool = true) -> void:
	if _loja_rows.is_empty():
		return
	_loja_idx = clampi(indice, 0, _loja_rows.size() - 1)
	for i in range(_loja_rows.size()):
		_estilo_botao((_loja_rows[i] as Dictionary)["button"] as Button, i == _loja_idx)
	if rolar and _loja_rolagem != null:
		var sel := (_loja_rows[_loja_idx] as Dictionary)["button"] as Button
		_loja_rolagem.scroll_vertical = clampi(int(sel.position.y) - 40, 0, 100000)
	var item: Dictionary = (_loja_rows[_loja_idx] as Dictionary)["item"]
	if ResourceLoader.exists(str(item["icone"])):
		_det_icon.texture = load(str(item["icone"]))
	_det_titulo.text = str(item["titulo"])
	_det_desc.text = str(item["desc"])
	_det_preco.text = str(item["preco"]) + " moedas"
	var kind := str(item["kind"])
	var run := get_node_or_null("/root/RunState")
	var save := get_node_or_null("/root/SaveSystem")
	if kind in ["damage", "speed", "hp", "shield"] and run != null:
		_det_nivel.text = "Nível atual: %d" % int(run.get("up_" + kind))
	elif kind.begins_with("piece:"):
		var pecas: Array = save.call("pieces_owned") if save != null else []
		_det_nivel.text = "instalada" if pecas.has(kind.substr(6)) else "não instalada"
	else:
		_det_nivel.text = str(item.get("nivel", "uso imediato"))


func refresh_detalhe() -> void:
	_selecionar_loja(_loja_idx)


## ENTER compra o item selecionado; emitido pelos mesmos sinais dos botoes.
func _comprar_selecionado() -> void:
	var item: Dictionary = (_loja_rows[_loja_idx] as Dictionary)["item"]
	match str(item["kind"]):
		"heal":
			heal_requested.emit()
		"ammo":
			refill_requested.emit()
		"weapon":
			weapon_requested.emit(int(item["weapon_idx"]))
		"skin":
			skin_requested.emit(int(item["skin_idx"]))
		"lembranca":
			lembranca_requested.emit(str(item["lembranca_id"]))
		"perk":
			perk_requested.emit()
		_:
			upgrade_requested.emit(str(item["kind"]))


## Linhas de armas da loja (compradas ou "na mochila"), reconstruidas a cada chamada.
func set_shop_weapons(itens: Array) -> void:
	for linha in _weapon_rows:
		var b := (linha as Dictionary)["button"] as Button
		_loja_rows.erase(linha)
		if is_instance_valid(b):
			b.get_parent().remove_child(b)
			b.queue_free()
	_weapon_rows.clear()
	for item in itens:
		var d: Dictionary = item
		var pose := str(WEAPON_POSE.get(str(d["nome"]), "gun"))
		var linha_item := {
			"nome": "BuyWeapon%d" % int(d["index"]),
			"titulo": str(d["nome"]),
			"desc": "dano %d · cadência %.2fs · pente %d" % [int(d["dano"]), float(d["cad"]), int(d["pente"])],
			"preco": str(d["preco"]),
			# A arma do pack na linha, não o boneco segurando ela.
			"icone": "res://assets/sprites/weapons/weapon_%s.png" % pose,
			"tinta": d.get("tinta", Color.WHITE),
			"kind": "weapon",
			"weapon_idx": int(d["index"]),
			"nivel": "na mochila" if bool(d["owned"]) else "não comprada",
		}
		if bool(d["owned"]):
			linha_item["preco"] = "—"
		var b := _linha_loja(_coluna_armas, _loja_rows.size(), linha_item)
		var capturado := int(d["index"])
		b.pressed.connect(func() -> void: weapon_requested.emit(capturado))
		_weapon_rows.append(_loja_rows[_loja_rows.size() - 1])
	_selecionar_loja(_loja_idx)


## Linha do próximo perk da escada (vazia = escada completa).
func set_shop_perk(item: Dictionary) -> void:
	if _perk_row != null and is_instance_valid(_perk_row):
		for i in range(_loja_rows.size() - 1, -1, -1):
			if (_loja_rows[i] as Dictionary)["button"] == _perk_row:
				_loja_rows.remove_at(i)
		_perk_row.get_parent().remove_child(_perk_row)
		_perk_row.queue_free()
		_perk_row = null
	if item.is_empty():
		_selecionar_loja(_loja_idx)
		return
	_perk_row = _linha_loja(_coluna_perk, _loja_rows.size(), item)
	_perk_row.pressed.connect(func() -> void: perk_requested.emit())
	_selecionar_loja(_loja_idx)


func _montar_layout() -> void:
	var root := $Root as Control
	# esquerda: HP, escudo, municao+recarga, moedas, skills
	_colocar(hp_bar, 0, 0, 0, 0, 12, 12, 252, 26)
	hp_bar.add_theme_stylebox_override("fill", _fill(COR_MUSGO))
	_colocar(hp_label, 0, 0, 0, 0, 12, 28, 340, 48)
	_estilo(hp_label, 13, COR_TEXTO)
	_shield_label = _rotulo("", 11, COR_DIM)
	$Root.add_child(_shield_label)
	_colocar(_shield_label, 0, 0, 0, 0, 12, 50, 340, 68)
	_colocar(coins_label, 0, 0, 0, 0, 12, 72, 150, 90)
	_estilo(coins_label, 13, COR_MOSTARDA, true)
	_medkits_label = _rotulo("Medkit: 0 [H]", 12, COR_DIM, true)
	$Root.add_child(_medkits_label)
	_colocar(_medkits_label, 0, 0, 0, 0, 150, 72, 340, 90)
	_colocar(skills_label, 0, 0, 0, 0, 12, 94, 420, 112)
	_estilo(skills_label, 11, COR_DIM)
	_xp_label = _rotulo("NV 1", 10, COR_DIM)
	$Root.add_child(_xp_label)
	_colocar(_xp_label, 0, 0, 0, 0, 12, 116, 340, 132)
	_criar_placa_esquerda()
	_criar_ficha_arma()

	# centro: fase, barra+rotulo de onda, objetivo(+detalhe), chefe
	_center_plate = _placa($Root, 0.5, 0, 0.5, 0, -272, 6, 272, 122)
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
	_combo_label = _rotulo("", 13, COR_MOSTARDA, true)
	$Root.add_child(_combo_label)
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_colocar(_combo_label, 0, 0, 1, 0, 0, 86, 0, 104)
	_combo_label.visible = false
	_power_label = _rotulo("", 11, COR_PERIGO, true)
	$Root.add_child(_power_label)
	_power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_colocar(_power_label, 0, 0, 1, 0, 0, 104, 0, 120)
	_power_label.visible = false
	# Legenda de rádio (combate): uma linha no topo, fora do caminho do tiro.
	_radio_label = _rotulo("", 12, COR_TITULO, true)
	$Root.add_child(_radio_label)
	_radio_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_radio_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_colocar(_radio_label, 0.5, 0, 0.5, 0, -330, 152, 330, 178)
	_radio_label.visible = false
	# Prompt de interação com NPC: faixa centrada logo acima da caixa
	# de diálogo (topo dela em -120), visível só quando o nível chama.
	_prompt_label = _rotulo("", 13, COR_TITULO, true)
	$Root.add_child(_prompt_label)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_colocar(_prompt_label, 0.5, 1, 0.5, 1, -330, -150, 330, -126)
	_prompt_label.visible = false
	_criar_ficha_tab()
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

	# dialogo: chip do falante em faixa própria no topo (y 8-24) e texto
	# abaixo dela (y >= 30 com falante) — antes os dois se sobrepunham.
	dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker_chip = _rotulo("", 11, COR_MOSTARDA, true)
	dialogue_panel.add_child(_speaker_chip)
	_colocar(_speaker_chip, 0, 0, 0, 0, 84, 8, 200, 24)
	_speaker_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fundo_chip := StyleBoxFlat.new()
	fundo_chip.bg_color = Color(0.16, 0.14, 0.10, 0.85)
	fundo_chip.border_color = Color(0.784, 0.722, 0.565, 0.5)
	fundo_chip.set_border_width_all(1)
	fundo_chip.set_corner_radius_all(3)
	fundo_chip.content_margin_left = 8
	fundo_chip.content_margin_right = 8
	fundo_chip.content_margin_top = 2
	fundo_chip.content_margin_bottom = 2
	_speaker_chip.add_theme_stylebox_override("normal", fundo_chip)
	_speaker_chip.visible = false
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = TextureRect.TEXTURE_FILTER_NEAREST
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_panel.add_child(_portrait)
	_colocar(_portrait, 0, 0, 0, 0, 12, 22, 76, 86)
	_portrait.visible = false
	dialogue_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_estilo(dialogue_label, 14, COR_TEXTO)


func _fill(cor: Color) -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.bg_color = cor
	return f


func _estilo(l: Label, tamanho: int, cor: Color, bold: bool = false) -> void:
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	# leitura sobre o mundo sem placa: sombra dura 1px (receita do TS)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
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


func _estilo_botao(b: Button, selecionado: bool = false) -> void:
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", COR_TEXTO)
	for estado in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(1, 1, 1, 0.04 if estado == "normal" else 0.09 if estado == "hover" else 0.12)
		s.border_color = COR_TITULO if (selecionado or estado != "normal") else Color(1, 1, 1, 0.12)
		s.set_border_width_all(2 if selecionado else 1)
		s.set_corner_radius_all(3)
		b.add_theme_stylebox_override(estado, s)


func _estilizar_paineis() -> void:
	_estilo_painel(dialogue_panel)
	_estilo_painel(shop_panel)
	_estilo_painel(pause_panel)
	_estilo_painel(_sheet_panel)
	_selecionar_loja(_loja_idx)
	var sair_b := _botao_loja("ShopLeave")
	if sair_b != null:
		_estilo_botao(sair_b)


func _montar_pausa() -> void:
	_pause_dim = ColorRect.new()
	_pause_dim.color = Color(0, 0, 0, 0.45)
	_pause_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Root.add_child(_pause_dim)
	_colocar(_pause_dim, 0, 0, 1, 1, 0, 0, 0, 0)
	$Root.move_child(_pause_dim, pause_panel.get_index())
	_pause_dim.visible = false
	pause_panel.offset_top = -300
	pause_panel.offset_bottom = 300
	pause_panel.offset_left = -232
	pause_panel.offset_right = 232
	var caixa := VBoxContainer.new()
	caixa.set_anchors_preset(Control.PRESET_FULL_RECT)
	caixa.add_theme_constant_override("separation", 12)
	pause_panel.add_child(caixa)
	var titulo := _rotulo("PAUSADO", 16, COR_TITULO, true)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(titulo)
	var subtitulo := _rotulo("ESC continua", 10, COR_DIM)
	subtitulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(subtitulo)
	_criar_botao_pausa(caixa, "resume", "Continuar", func() -> void: toggle_pause())
	_criar_botao_pausa(caixa, "music", "Música", func() -> void: _alternar_flag_pausa("music_on", "set_music_enabled", "music"))
	_criar_botao_pausa(caixa, "sfx", "Efeitos", func() -> void: _alternar_flag_pausa("sfx_on", "set_sfx_enabled", "sfx"))
	_criar_slider_pausa(caixa, "Volume da música", "music_volume", "set_music_volume")
	_criar_slider_pausa(caixa, "Volume dos efeitos", "sfx_volume", "set_sfx_volume")
	_criar_botao_pausa(caixa, "menu", "Voltar ao menu", func() -> void:
		get_tree().paused = false
		var run := get_node_or_null("/root/RunState")
		if run != null:
			run.call("go_menu"))
	_criar_botao_pausa(caixa, "skin", "Skin: Padrão", func() -> void: _ciclar_skin())
	_criar_botao_pausa(caixa, "grain", "Granulação", func() -> void: _alternar_grain())
	_diary_label = _rotulo("", 10, COR_DIM)
	_diary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caixa.add_child(_diary_label)
	_records_label = _rotulo("", 10, COR_MOSTARDA, true)
	caixa.add_child(_records_label)
	for rotulo in [_diary_label, _records_label]:
		var fundo := StyleBoxFlat.new()
		fundo.bg_color = Color(1, 1, 1, 0.04)
		fundo.set_corner_radius_all(3)
		fundo.content_margin_left = 8
		fundo.content_margin_right = 8
		fundo.content_margin_top = 4
		fundo.content_margin_bottom = 4
		rotulo.add_theme_stylebox_override("normal", fundo)
	_atualizar_botoes_pausa()
	var rotulo_antigo := pause_panel.get_node_or_null("PauseLabel") as Label
	if rotulo_antigo != null:
		rotulo_antigo.visible = false


func _criar_botao_pausa(caixa: VBoxContainer, chave: String, texto: String, ao_clicar: Callable) -> void:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(0, 40)
	_estilo_botao(b)
	b.pressed.connect(ao_clicar)
	caixa.add_child(b)
	_pause_buttons[chave] = b


## Slider de volume da pausa: escreve no save e no bus do AudioServer.
func _criar_slider_pausa(caixa: VBoxContainer, rotulo: String, chave_save: String, metodo_audio: String) -> void:
	var save := get_node_or_null("/root/SaveSystem")
	var inicial := float(save.call(chave_save)) if save != null else 1.0
	caixa.add_child(_rotulo(rotulo, 10, COR_DIM))
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.value = inicial
	s.custom_minimum_size = Vector2(0, 22)
	s.focus_mode = Control.FOCUS_NONE
	var trilho := StyleBoxFlat.new()
	trilho.bg_color = Color(1, 1, 1, 0.10)
	trilho.set_corner_radius_all(2)
	trilho.content_margin_top = 3
	trilho.content_margin_bottom = 3
	var preench := StyleBoxFlat.new()
	preench.bg_color = COR_MOSTARDA
	preench.set_corner_radius_all(2)
	preench.content_margin_top = 3
	preench.content_margin_bottom = 3
	s.add_theme_stylebox_override("slider", trilho)
	s.add_theme_stylebox_override("grabber_area", preench)
	s.add_theme_stylebox_override("grabber_area_highlight", preench)
	s.value_changed.connect(func(v: float) -> void:
		if save != null:
			save.call("set_" + chave_save, v)
		var audio := get_node_or_null("/root/AudioDirector")
		if audio != null:
			audio.call(metodo_audio, v))
	caixa.add_child(s)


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


const SKIN_NOMES: Array[String] = ["Padrão", "Deserto", "Noturna"]


func _ciclar_skin() -> void:
	# Na pausa, cicla só skins já possuídas (comprar é na loja).
	var save := get_node_or_null("/root/SaveSystem")
	if save == null:
		return
	var possui: Array = save.call("owned_skins")
	if possui.is_empty():
		return
	var pos := possui.find(int(save.call("skin_idx")))
	var proximo: int = possui[(pos + 1) % possui.size()]
	skin_requested.emit(proximo)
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
	if _pause_buttons.has("skin"):
		(_pause_buttons["skin"] as Button).text = "Skin: %s" % SKIN_NOMES[int(save.call("skin_idx"))]
	if _pause_buttons.has("grain"):
		(_pause_buttons["grain"] as Button).text = "Granulação: %s" % (
			"LIGADA" if bool(save.call("grain_on")) else "DESLIGADA")
	if _diary_label != null:
		var entradas: Array = save.call("diary_entries")
		if entradas.is_empty():
			_diary_label.text = "Diário vazio — feche fases para registrar."
		else:
			var ultimas: Array = []
			for i in range(maxi(0, entradas.size() - 2), entradas.size()):
				ultimas.append(str((entradas[i] as Dictionary)["texto"]))
			_diary_label.text = "Diário: " + " · ".join(ultimas)
	if _records_label != null:
		_records_label.text = "Recorde: %d pts · Conquistas: %d/8" % [
			int(save.call("best_score")), (save.call("achievements") as Array).size()]


## Ficha TAB da arma: painel central com os stats das armas da run.
func _criar_ficha_tab() -> void:
	_sheet_panel = Panel.new()
	_sheet_panel.visible = false
	$Root.add_child(_sheet_panel)
	_colocar(_sheet_panel, 0.5, 0.5, 0.5, 0.5, -290, -240, 290, 240)
	var caixa := VBoxContainer.new()
	caixa.set_anchors_preset(Control.PRESET_FULL_RECT)
	caixa.offset_left = 16
	caixa.offset_right = -16
	caixa.offset_top = 12
	caixa.offset_bottom = -12
	caixa.add_theme_constant_override("separation", 6)
	_sheet_panel.add_child(caixa)
	var titulo := _rotulo("FICHA DA ARMA", 16, COR_TITULO, true)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(titulo)
	_sheet_rows = VBoxContainer.new()
	_sheet_rows.add_theme_constant_override("separation", 3)
	caixa.add_child(_sheet_rows)
	var titulo_m := _rotulo("MISSÕES", 13, COR_TITULO, true)
	titulo_m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(titulo_m)
	_missoes_rows = VBoxContainer.new()
	_missoes_rows.add_theme_constant_override("separation", 3)
	caixa.add_child(_missoes_rows)
	var dica := _rotulo("TAB fecha", 10, COR_DIM)
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(dica)


func set_weapon_sheet(itens: Array) -> void:
	for filho in _sheet_rows.get_children():
		_sheet_rows.remove_child(filho)
		filho.queue_free()
	for item in itens:
		var d: Dictionary = item
		var l := _rotulo("%s — dano %d · cad %.2fs · pente %d · recarga %.1fs · DPS %d%s" % [
			str(d["nome"]), int(d["dano"]), float(d["cad"]), int(d["pente"]),
			float(d["recarga"]), int(d["dps"]), str(d.get("extra", ""))], 12, COR_TEXTO)
		_sheet_rows.add_child(l)


## Página MISSÕES do TAB (V3): cadeia por flags do save, remontada a cada beat.
func set_missoes(itens: Array) -> void:
	if _missoes_rows == null:
		return
	for filho in _missoes_rows.get_children():
		_missoes_rows.remove_child(filho)
		filho.queue_free()
	for item in itens:
		var d: Dictionary = item
		var estado := str(d.get("estado", "futura"))
		var marca := "✓" if estado == "feita" else "▸" if estado == "atual" else "·"
		var cor := COR_DIM if estado != "atual" else COR_TITULO
		var l := _rotulo("%s %s — %s" % [marca, str(d["nome"]), estado], 12, cor,
			estado == "atual")
		_missoes_rows.add_child(l)


func set_jammed(value: bool) -> void:
	ammo_label.add_theme_color_override("font_color",
		COR_PERIGO if value else Color(0.91, 0.86, 0.75))
	if value and not ammo_label.text.contains("ENGASGADA"):
		ammo_label.text += " · ENGASGADA [R]"


## Nível derivado do score (500 pts por nível, como o XP do TS).
func set_xp(score: int) -> void:
	_xp_label.text = "NV %d · %d pts" % [score / 500 + 1, score]


## Power-up ativo agora (fúria) ou "" para esconder.
func set_powerup(texto: String) -> void:
	_power_label.text = texto
	_power_label.visible = texto != ""


func set_medkits(n: int) -> void:
	var save := get_node_or_null("/root/SaveSystem")
	var mochila := ""
	if save != null and save.has_method("backpack_stacks"):
		mochila = " · Mochila %d/8" % int(save.call("backpack_stacks"))
	_medkits_label.text = "Medkit: %d [H]%s" % [n, mochila]


## Combo de abates: sobe a cada kill e decai em 4s sem matar.
func registrar_abate() -> void:
	_combo += 1
	_combo_left = 4.0
	_combo_label.visible = _combo > 1
	_combo_label.text = "COMBO x%d" % _combo


## Marca o input como tratado se houver viewport (a cena pode estar
## sendo trocada/liberada quando a tecla chega — sem viewport, ignora).
func _marcar_input() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("sheet"):
		if not shop_panel.visible:
			_sheet_panel.visible = not _sheet_panel.visible
		_marcar_input()
		return
	if shop_panel.visible:
		# Loja aberta: W/S escolhe, ENTER compra, ESC sai (sem pausar junto).
		if event is InputEventKey and event.is_pressed() and not event.is_echo():
			match event.physical_keycode:
				KEY_W, KEY_UP:
					_selecionar_loja(_loja_idx - 1)
					_marcar_input()
				KEY_S, KEY_DOWN:
					_selecionar_loja(_loja_idx + 1)
					_marcar_input()
				KEY_ENTER, KEY_KP_ENTER:
					_comprar_selecionado()
					_marcar_input()
				KEY_ESCAPE:
					shop_left.emit()
					_marcar_input()
		return
	# Conversa com NPC: clique/ENTER completa a linha ou avança a fila.
	# Depois da loja (modalidade dela intacta) e só com a fila ativa —
	# fila vazia (intro/eventos) mantém o comportamento atual.
	if esta_falando() and not get_tree().paused:
		if event.is_action_pressed("advance") \
				or (event is InputEventMouseButton and event.is_pressed() \
				and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
			_avancar_fala()
			_marcar_input()
			return
	# Legenda de rádio em combate: clique/ENTER dispensa na hora.
	if _radio_label != null and _radio_label.visible and not get_tree().paused:
		if event.is_action_pressed("advance") \
				or (event is InputEventMouseButton and event.is_pressed() \
				and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
			_avancar_radio()
			_marcar_input()
			return
	if event.is_action_pressed("pause"):
		toggle_pause()


func toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	pause_panel.visible = get_tree().paused
	dialogue_panel.visible = not get_tree().paused and _dialogue_full != ""
	# Pausa esconde a caixa e o prompt juntos; ao despausar, a fila com
	# NPC continua onde estava (_fala_fila/_dialogue_full intactos).
	_atualizar_prompt()
	if _pause_dim != null:
		_pause_dim.visible = get_tree().paused
	if _hint_label != null:
		_hint_label.visible = not get_tree().paused and _hint_label.text != ""
	if get_tree().paused:
		_atualizar_botoes_pausa()
		if _pause_buttons.has("resume"):
			(_pause_buttons["resume"] as Button).grab_focus()
	else:
		var vp := get_viewport()
		if vp != null and vp.gui_get_focus_owner() != null:
			vp.gui_get_focus_owner().release_focus()


func _process(delta: float) -> void:
	if _combo_left > 0.0:
		_combo_left -= delta
		if _combo_left <= 0.0:
			_combo = 0
			_combo_label.visible = false
	# typewriter do dialogo (55 caracteres/s)
	if _dialogue_shown < _dialogue_full.length():
		_dialogue_shown = mini(_dialogue_full.length(), _dialogue_shown + int(55.0 * delta) + 1)
		dialogue_label.text = _dialogue_full.substr(0, _dialogue_shown)
	# Legenda de rádio some sozinha após a leitura.
	if _radio_left > 0.0:
		_radio_left -= delta
		if _radio_left <= 0.0 and _radio_label != null:
			_radio_label.visible = false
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


func set_ammo(current: int, magazine: int, weapon_name: String, reserva: int = -1) -> void:
	ammo_label.text = "%s — %d/%d" % [weapon_name, current, magazine] \
		+ (" · reserva %d" % reserva if reserva >= 0 else "")
	if _weapon_icon != null:
		var pose := str(WEAPON_POSE.get(weapon_name, "gun"))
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
	_boss_ativo = ativo
	_boss_bar.visible = ativo and not shop_panel.visible
	_boss_name.visible = ativo and not shop_panel.visible
	if _boss_plate != null:
		_boss_plate.visible = ativo and not shop_panel.visible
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


## Caixa grande de diálogo: só intro/eventos (avanço manual do nível).
## Fala de combate vai pra legenda de rádio (radio_line).
func set_dialogue(text: String) -> void:
	# Diálogo externo (intro/evento do nível, ou "" de teardown) assume
	# a caixa e cancela a conversa com NPC; a fila chama com _fala_interna.
	if not _fala_interna:
		_fala_fila.clear()
		_fala_falante = ""
	dialogue_panel.visible = text != "" and not shop_panel.visible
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
	var caminho := str(PORTRAITS.get(falante, ""))
	_portrait.visible = caminho != "" and ResourceLoader.exists(caminho)
	if _portrait.visible:
		_portrait.texture = load(caminho)
	var chip_x := 84.0 if _portrait.visible else 12.0
	dialogue_label.offset_left = chip_x
	_speaker_chip.offset_left = chip_x
	# Chip abraça o nome; texto desce pra faixa própria do falante.
	_speaker_chip.offset_right = chip_x + 18.0 + float(falante.length()) * 8.0
	dialogue_label.offset_top = 30.0 if falante != "" else 10.0


func is_typing() -> bool:
	return _dialogue_shown < _dialogue_full.length()


func complete_typing() -> void:
	_dialogue_shown = _dialogue_full.length()
	dialogue_label.text = _dialogue_full


## Prompt de interação ("E falar com Nivaldo") sobre a caixa de diálogo.
## O nível chama ao aproximar do NPC e esconde ao afastar (ou ao falar).
func mostrar_prompt(texto: String) -> void:
	_prompt_texto = texto
	if _prompt_label == null:
		return
	_prompt_label.text = texto
	_atualizar_prompt()


func esconder_prompt() -> void:
	_prompt_texto = ""
	if _prompt_label != null:
		_prompt_label.text = ""
		_prompt_label.visible = false


## Prompt some com a caixa na pausa/loja e volta com elas fechadas.
func _atualizar_prompt() -> void:
	if _prompt_label == null:
		return
	_prompt_label.visible = _prompt_texto != "" and not shop_panel.visible \
		and not get_tree().paused


## Conversa com NPC na caixa grande: chip/retrato do falante (PORTRAITS,
## tolerando sprite ainda inexistente) e typewriter da primeira linha.
## Nova chamada substitui a conversa; lista vazia não abre nada.
func falar_como(falante: String, linhas: Array) -> void:
	var limpas: Array = []
	for linha in linhas:
		var texto := str(linha)
		if texto != "":
			limpas.append(texto)
	if limpas.is_empty():
		return
	_fala_falante = falante
	_fala_fila = limpas
	esconder_prompt()
	_mostrar_linha_fala()


func _mostrar_linha_fala() -> void:
	if _fala_fila.is_empty():
		return
	var linha := str(_fala_fila[0])
	_fala_interna = true
	set_dialogue(linha if _fala_falante == "" else _fala_falante + ": " + linha)
	_fala_interna = false


## True enquanto houver conversa com NPC (linha atual ou próximas na
## fila) — inclusive com a caixa escondida pela pausa, que a fila
## sobrevive. Intro/eventos via set_dialogue direto não contam.
func esta_falando() -> bool:
	return not _fala_fila.is_empty()


## Clique/ENTER com a fila ativa: completa a linha; completa, avança
## para a próxima ou fecha a caixa (set_dialogue("") libera a ficha).
func _avancar_fala() -> void:
	if _fala_fila.is_empty():
		return
	if is_typing():
		complete_typing()
		return
	_fala_fila.pop_front()
	if _fala_fila.is_empty():
		_fala_falante = ""
		set_dialogue("")
	else:
		_mostrar_linha_fala()


## Legenda de rádio em combate: "Falante: corpo" vira uma linha só no
## topo ("VALE · corpo"), some sozinha ou no clique/ENTER. Sem caixa.
func radio_line(texto: String) -> void:
	if _radio_label == null:
		return
	var falante := ""
	var corpo := texto
	var corte := texto.find(": ")
	if corte > 0 and corte < 16 and not texto.substr(0, corte).contains(" "):
		falante = texto.substr(0, corte)
		corpo = texto.substr(corte + 2)
	_radio_label.text = (falante.to_upper() + " · " + corpo) if falante != "" else corpo
	_radio_label.visible = true
	_radio_left = minf(4.0, 2.0 + float(corpo.length()) * 0.02)
	var audio := get_node_or_null("/root/AudioDirector")
	if audio != null:
		audio.call("play_sfx", "radio_estatica")


func _avancar_radio() -> void:
	_radio_left = 0.0
	if _radio_label != null:
		_radio_label.visible = false


## Linhas de lembranças da loja (Travessia), reconstruidas a cada chamada:
## comprar posseia, clicar de novo equipa/desequipa (slots no nível).
func set_shop_lembrancas(itens: Array) -> void:
	for linha in _lembranca_rows:
		var b := (linha as Dictionary)["button"] as Button
		_loja_rows.erase(linha)
		if is_instance_valid(b):
			b.get_parent().remove_child(b)
			b.queue_free()
	_lembranca_rows.clear()
	for item in itens:
		var d: Dictionary = item
		var linha_item := {
			"nome": "Lembranca_" + str(d["id"]),
			"titulo": str(d["nome"]),
			"desc": str(d["desc"]),
			"preco": str(d["preco"]),
			"icone": str(d["icone"]),
			"kind": "lembranca",
			"lembranca_id": str(d["id"]),
			"nivel": ("equipada — clique tira" if bool(d.get("equipada", false))
				else "na mochila — clique equipa" if bool(d.get("owned", false))
				else "não comprada"),
		}
		if bool(d.get("owned", false)):
			linha_item["preco"] = "—"
		var b := _linha_loja(_coluna_lembrancas, _loja_rows.size(), linha_item)
		var capturado := str(d["id"])
		b.pressed.connect(func() -> void: lembranca_requested.emit(capturado))
		_lembranca_rows.append(_loja_rows[_loja_rows.size() - 1])
	_selecionar_loja(_loja_idx)


## Linhas de skins da loja (compradas ou equipadas), reconstruidas a cada chamada.
## Sem coluna de skins na loja atual: vira no-op (posse só na pausa).
func set_shop_skins(itens: Array) -> void:
	if _coluna_skins == null:
		return
	for linha in _skin_rows:
		var b := (linha as Dictionary)["button"] as Button
		_loja_rows.erase(linha)
		if is_instance_valid(b):
			b.get_parent().remove_child(b)
			b.queue_free()
	_skin_rows.clear()
	for item in itens:
		var d: Dictionary = item
		var linha_item := {
			"nome": "BuySkin%d" % int(d["index"]),
			"titulo": str(d["nome"]),
			"desc": "skin do personagem",
			"preco": str(d["preco"]),
			"icone": "res://assets/sprites/player/manBlue_stand.png",
			"tinta": d["tinta"],
			"kind": "skin",
			"skin_idx": int(d["index"]),
			"nivel": ("equipada" if bool(d["equipada"]) else "na mochila" if bool(d["owned"]) else "não comprada"),
		}
		if bool(d["owned"]):
			linha_item["preco"] = "—"
		var b := _linha_loja(_coluna_skins, _loja_rows.size(), linha_item)
		var capturado := int(d["index"])
		b.pressed.connect(func() -> void: skin_requested.emit(capturado))
		_skin_rows.append(_loja_rows[_loja_rows.size() - 1])
	_selecionar_loja(_loja_idx)


func _atualizar_diario_loja() -> void:
	var save := get_node_or_null("/root/SaveSystem")
	if save == null or _loja_diario == null:
		return
	var entradas: Array = save.call("diary_entries")
	if entradas.is_empty():
		_loja_diario.text = "Nenhuma entrada ainda — feche fases para registrar."
		return
	var ultimas: Array = []
	for i in range(maxi(0, entradas.size() - 3), entradas.size()):
		ultimas.append(str((entradas[i] as Dictionary)["texto"]))
	_loja_diario.text = " · ".join(ultimas)


func show_shop(value: bool) -> void:
	shop_panel.visible = value
	# Loja é modal: dim+painel sobem pra frente de TODO o HUD (rótulos,
	# diálogo e ficha desenhados depois não vazam por cima da loja).
	if value and _shop_dim != null:
		var raiz := $Root as Control
		raiz.move_child(_shop_dim, raiz.get_child_count() - 1)
		raiz.move_child(shop_panel, raiz.get_child_count() - 1)
	dialogue_panel.visible = not value and _dialogue_full != "" \
		and not get_tree().paused
	if _shop_dim != null:
		_shop_dim.visible = value
	if _minimap != null:
		_minimap.visible = not value
	# Chefe/combo não desenham sobre a loja aberta.
	_boss_bar.visible = _boss_ativo and not value
	_boss_name.visible = _boss_ativo and not value
	if _boss_plate != null:
		_boss_plate.visible = _boss_ativo and not value
	_combo_label.visible = not value and _combo > 1
	_hint_label.visible = not value and _hint_label.text != ""
	if value:
		# Abertura não é um corte seco: escurece e assenta o painel.
		_atualizar_diario_loja()
		if _shop_tween != null and _shop_tween.is_valid():
			_shop_tween.kill()
		shop_panel.pivot_offset = shop_panel.size / 2.0
		shop_panel.modulate.a = 0.0
		shop_panel.scale = Vector2(0.97, 0.97)
		if _shop_dim != null:
			_shop_dim.color.a = 0.0
		_shop_tween = create_tween()
		_shop_tween.set_parallel(true)
		_shop_tween.tween_property(shop_panel, "modulate:a", 1.0, 0.22)
		_shop_tween.tween_property(shop_panel, "scale", Vector2.ONE, 0.28) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if _shop_dim != null:
			_shop_tween.tween_property(_shop_dim, "color:a", 0.55, 0.22)
		_selecionar_loja(_loja_idx)


func set_skills(text: String) -> void:
	skills_label.text = text


func set_end(text: String) -> void:
	end_label.text = text
	end_label.visible = text != ""
