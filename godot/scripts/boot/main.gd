extends Control
## Menu inicial — replica de drawMenu (src/systems/renderer.ts) em nos
## Control do editor: fundo de concreto do pack, modos (1-5), classes,
## rodape de comandos e ENTER para jogar. Os 5 modos tem sistema real
## no Godot (campanha/hardcore/bots/P2/travessia) — linha so com efeito.

const MODES: Array = [
	{"id": "campaign", "key": "1", "name": "CAMPANHA", "desc": "História com cutscenes", "color": Color(0.478, 0.604, 0.416), "enabled": true},
	{"id": "competitive", "key": "2", "name": "COMPETITIVO", "desc": "Contra bots de IA", "color": Color(0.376, 0.502, 0.565), "enabled": true},
	{"id": "local", "key": "3", "name": "LOCAL 2P", "desc": "Mesmo teclado", "color": Color(0.691, 0.439, 0.314), "enabled": true},
	{"id": "hardcore", "key": "4", "name": "HARDCORE", "desc": "Sem loja, sem cura", "color": Color(0.545, 0.251, 0.251), "enabled": true},
	{"id": "travessia", "key": "9", "name": "TRAVESSIA", "desc": "Ordem e perdas por run", "color": Color(0.784, 0.722, 0.565), "enabled": true},
]

const CLASS_IDS: Array[String] = ["soldado", "sobrevivente", "robo", "medico"]

var _mode_index: int = 0
var _class_index: int = 0
var _mode_rows: Array = []
var _class_rows: Array = []
var _dev_populado: bool = false

@onready var _preview: TextureRect = $ClassPreview
@onready var _enter_label: Label = $Footer/EnterLabel
@onready var _continue_label: Label = $Footer/ContinueLabel
@onready var _music_line: Label = $Footer/MusicLine
@onready var _status: Label = $StatusLabel
@onready var _settings_panel: PanelContainer = $SettingsPanel
@onready var _credits_panel: PanelContainer = $CreditsPanel


func _ready() -> void:
	_ler_save()
	_montar_linhas()
	_atualizar_rodape()
	_atualizar_preview()
	$SettingsPanel/VBox/MusicToggle.pressed.connect(func() -> void: _alternar_musica())
	$SettingsPanel/VBox/SfxToggle.pressed.connect(func() -> void: _alternar_sfx())
	_estilizar_botao_simples($SettingsPanel/VBox/MusicToggle)
	_estilizar_botao_simples($SettingsPanel/VBox/SfxToggle)
	_atualizar_toggles()
	_montar_sliders()
	_audio_call("play_music", "menu")


func _save() -> Node:
	return get_node_or_null("/root/SaveSystem")


func _run() -> Node:
	return get_node_or_null("/root/RunState")


func _audio_call(metodo: String, arg: Variant) -> void:
	var audio := get_node_or_null("/root/AudioDirector")
	if audio != null:
		audio.call(metodo, arg)


func _ler_save() -> void:
	var save := _save()
	if save == null:
		return
	var classe := str(save.call("selected_class"))
	var idx := CLASS_IDS.find(classe)
	if idx >= 0:
		_class_index = idx
	var modo := str(save.call("selected_mode"))
	for i in range(MODES.size()):
		if str(MODES[i]["id"]) == modo and bool(MODES[i]["enabled"]):
			_mode_index = i


# --- construcao das linhas (chrome de UI, como o roundRect do TS) ---

func _estilo_linha(bg_alpha: float, borda: Color, largura: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(1, 1, 1, bg_alpha)
	s.border_color = borda
	s.set_border_width_all(largura)
	s.set_corner_radius_all(3)
	return s


func _rotulo(texto: String, tamanho: int, cor: Color, bold: bool = false,
		alinhar_direita: bool = false) -> Label:
	var l := Label.new()
	l.text = texto
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if alinhar_direita:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	if bold:
		var fonte := SystemFont.new()
		fonte.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
		fonte.font_weight = 700
		l.add_theme_font_override("font", fonte)
	return l


## Linha de menu: Button com rotulos filhos (chave, nome, desc a direita),
## barra de acento e marcador ">" que a selecao liga/desliga.
func _montar_linha(indice: int, chave: String, nome: String, desc: String,
		cor: Color, nome_offset: float) -> Dictionary:
	var b := Button.new()
	b.custom_minimum_size = Vector2(340, 32)
	b.focus_mode = Control.FOCUS_NONE
	b.text = ""

	var acento := ColorRect.new()
	acento.color = cor
	acento.mouse_filter = Control.MOUSE_FILTER_IGNORE
	acento.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	acento.anchor_top = 0.0
	acento.anchor_bottom = 1.0
	acento.offset_left = 0
	acento.offset_right = 3
	acento.offset_top = 0
	acento.offset_bottom = 0
	acento.visible = false
	b.add_child(acento)

	var marcador := _rotulo(">", 11, cor)
	marcador.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	marcador.offset_left = 8
	marcador.offset_right = 22
	marcador.offset_top = -9
	marcador.offset_bottom = 9
	marcador.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	marcador.visible = false
	b.add_child(marcador)

	var rot_chave := _rotulo(chave, 13, cor, true)
	rot_chave.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	rot_chave.offset_left = 22
	rot_chave.offset_right = 44
	rot_chave.offset_top = -9
	rot_chave.offset_bottom = 9
	b.add_child(rot_chave)

	var rot_nome := _rotulo(nome, 12, cor)
	rot_nome.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	rot_nome.offset_left = nome_offset
	rot_nome.offset_right = nome_offset + 180
	rot_nome.offset_top = -9
	rot_nome.offset_bottom = 9
	b.add_child(rot_nome)

	var rot_desc := _rotulo(desc, 11, cor)
	rot_desc.set_anchors_preset(Control.PRESET_FULL_RECT)
	rot_desc.offset_left = 120
	rot_desc.offset_right = -10
	rot_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.add_child(rot_desc)

	return {"button": b, "accent": acento, "marker": marcador,
		"key": rot_chave, "name": rot_nome, "desc": rot_desc, "color": cor, "index": indice}


func _montar_linhas() -> void:
	var modos_box: VBoxContainer = $ModeRows
	for i in range(MODES.size()):
		var m: Dictionary = MODES[i]
		var desc := str(m["desc"]) if bool(m["enabled"]) else "%s · em breve" % str(m["desc"])
		var linha := _montar_linha(i, str(m["key"]), str(m["name"]), desc,
			m["color"], 42.0)
		var botao: Button = linha["button"]
		botao.disabled = not bool(m["enabled"])
		var capturado := i
		botao.pressed.connect(func() -> void: _clicar_modo(capturado))
		modos_box.add_child(botao)
		_mode_rows.append(linha)

	var classes_box: VBoxContainer = $ClassRows
	for i in range(CLASS_IDS.size()):
		var dados := load("res://data/classes/%s.tres" % CLASS_IDS[i]) as ClassData
		var linha := _montar_linha(i, "", dados.display_name, dados.desc, dados.color, 22.0)
		var botao: Button = linha["button"]
		var capturado := i
		botao.pressed.connect(func() -> void: _clicar_classe(capturado))
		classes_box.add_child(botao)
		_class_rows.append(linha)

	_refrescar_linhas()


func _clicar_modo(indice: int) -> void:
	if indice == _mode_index:
		_iniciar(false)
	else:
		_mode_index = indice
		_audio_call("play_sfx", "menuMove")
		_refrescar_linhas()


func _clicar_classe(indice: int) -> void:
	_selecionar_classe(indice)


func _selecionar_classe(indice: int) -> void:
	if indice < 0 or indice >= CLASS_IDS.size() or indice == _class_index:
		if indice == _class_index:
			_refrescar_linhas()
		return
	_class_index = indice
	_audio_call("play_sfx", "menuMove")
	var save := _save()
	if save != null:
		save.call("set_selected_class", CLASS_IDS[indice])
	_atualizar_preview()
	_refrescar_linhas()


func _refrescar_linhas() -> void:
	_pintar_linhas(_mode_rows, _mode_index)
	_pintar_linhas(_class_rows, _class_index)


func _pintar_linhas(linhas: Array, selecionado: int) -> void:
	for linha in linhas:
		var b: Button = linha["button"]
		var cor: Color = linha["color"]
		var sel: bool = int(linha["index"]) == selecionado and not b.disabled
		var normal := _estilo_linha(0.07 if sel else 0.02,
			cor if sel else Color(1, 1, 1, 0.06), 2 if sel else 1)
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", _estilo_linha(0.05 if not sel else 0.07,
			cor if sel else Color(1, 1, 1, 0.25), 2 if sel else 1))
		b.add_theme_stylebox_override("pressed", normal)
		b.add_theme_stylebox_override("focus", _estilo_linha(0.0, Color(1, 1, 1, 0), 0))
		b.add_theme_stylebox_override("disabled", _estilo_linha(0.02, Color(1, 1, 1, 0.06), 1))
		(linha["accent"] as ColorRect).visible = sel
		(linha["marker"] as Label).visible = sel
		var cor_nome := Color(0.8, 0.8, 0.8) if sel else cor
		if b.disabled:
			cor_nome = Color(0.267, 0.267, 0.267)
		(linha["name"] as Label).add_theme_color_override("font_color", cor_nome)
		(linha["key"] as Label).add_theme_color_override("font_color", cor_nome)
		(linha["desc"] as Label).add_theme_color_override("font_color",
			Color(0.4, 0.4, 0.4) if sel else Color(0.267, 0.267, 0.267))


func _estilizar_botao_simples(b: Button) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	b.add_theme_stylebox_override("normal", _estilo_linha(0.04, Color(1, 1, 1, 0.12), 1))
	b.add_theme_stylebox_override("hover", _estilo_linha(0.08, Color(1, 1, 1, 0.25), 1))
	b.add_theme_stylebox_override("pressed", _estilo_linha(0.1, Color(0.784, 0.722, 0.565), 1))


# --- acoes ---

func _iniciar(continuar: bool) -> void:
	var run := _run()
	if run == null:
		_mostrar_erro("RunState nao carregou — o jogo nao sai do menu.")
		return
	run.set("mode", str(MODES[_mode_index]["id"]))
	run.set("class_id", CLASS_IDS[_class_index])
	if not continuar:
		run.call("reset_upgrades")
	_audio_call("play_sfx", "menuSelect")
	var save := _save()
	var inicio := 0
	if str(run.get("mode")) == "travessia":
		# Run nova sempre remixa; continuar cai na primeira da ordem atual.
		run.set("travessia_seed", 0)
		run.call("preparar_travessia")
		inicio = int(run.call("travessia_primeira_fase"))
	elif continuar and save != null:
		inicio = int(save.call("last_phase_index"))
	var err: int = int(run.call("start_at", inicio))
	if err != OK:
		_mostrar_erro("Falha ao abrir %s (erro %d) — veja o Output." % [run.call("name_at", inicio), err])


func _mostrar_erro(texto: String) -> void:
	_status.text = texto
	push_error("SARGENTO LUIZ (menu): " + texto)


func _atualizar_preview() -> void:
	var dados := load("res://data/classes/%s.tres" % CLASS_IDS[_class_index]) as ClassData
	if dados == null:
		return
	var caminho := "res://assets/sprites/player/%s_hold.png" % dados.sprite_base
	if ResourceLoader.exists(caminho):
		_preview.texture = load(caminho)


## Sliders de volume + tela cheia no painel de configuracoes (valores
## persistidos no save; o AudioDirector aplica na hora).
func _montar_sliders() -> void:
	$SettingsPanel.offset_top = -155.0
	$SettingsPanel.offset_bottom = 155.0
	var caixa: VBoxContainer = $SettingsPanel/VBox
	var save := _save()
	var vol_musica := float(save.call("music_volume")) if save != null else 1.0
	var vol_sfx := float(save.call("sfx_volume")) if save != null else 1.0
	_criar_slider(caixa, "Volume da música", vol_musica, func(v: float) -> void:
		if save != null:
			save.call("set_music_volume", v)
		_audio_call("set_music_volume", v))
	_criar_slider(caixa, "Volume dos efeitos", vol_sfx, func(v: float) -> void:
		if save != null:
			save.call("set_sfx_volume", v)
		_audio_call("set_sfx_volume", v))
	var cheia := Button.new()
	cheia.custom_minimum_size = Vector2(0, 34)
	_estilizar_botao_simples(cheia)
	cheia.text = "Tela cheia: %s" % ("LIGADA" if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else "desligada")
	cheia.pressed.connect(func() -> void:
		var ligado := DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if ligado else DisplayServer.WINDOW_MODE_WINDOWED)
		cheia.text = "Tela cheia: %s" % ("LIGADA" if ligado else "desligada"))
	caixa.add_child(cheia)


func _criar_slider(caixa: VBoxContainer, rotulo: String, inicial: float, ao_mudar: Callable) -> void:
	caixa.add_child(_rotulo(rotulo, 11, Color(0.4, 0.4, 0.4)))
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.value = inicial
	s.custom_minimum_size = Vector2(0, 24)
	var trilho := StyleBoxFlat.new()
	trilho.bg_color = Color(1, 1, 1, 0.10)
	trilho.set_corner_radius_all(2)
	trilho.content_margin_top = 3
	trilho.content_margin_bottom = 3
	var preench := StyleBoxFlat.new()
	preench.bg_color = Color(0.627, 0.502, 0.314)
	preench.set_corner_radius_all(2)
	preench.content_margin_top = 3
	preench.content_margin_bottom = 3
	s.add_theme_stylebox_override("slider", trilho)
	s.add_theme_stylebox_override("grabber_area", preench)
	s.add_theme_stylebox_override("grabber_area_highlight", preench)
	s.value_changed.connect(ao_mudar)
	caixa.add_child(s)


func _atualizar_rodape() -> void:
	var save := _save()
	_continue_label.visible = save != null and bool(save.call("has_progress"))
	_atualizar_linha_musica()


func _atualizar_linha_musica() -> void:
	var save := _save()
	var ligada := save == null or bool(save.call("music_on"))
	_music_line.text = "M: Musica %s | S: Efeitos | O: Config | D: Dev (N: fase)" % (
		"LIGADA" if ligada else "DESLIGADA")


func _atualizar_toggles() -> void:
	var save := _save()
	var musica := save == null or bool(save.call("music_on"))
	var sfx := save == null or bool(save.call("sfx_on"))
	($SettingsPanel/VBox/MusicToggle as Button).text = "Música: %s" % ("LIGADA" if musica else "DESLIGADA")
	($SettingsPanel/VBox/SfxToggle as Button).text = "Efeitos: %s" % ("LIGADOS" if sfx else "DESLIGADOS")


func _alternar_musica() -> void:
	var save := _save()
	if save != null:
		save.call("set_music_on", not bool(save.call("music_on")))
		if get_node_or_null("/root/AudioDirector") != null:
			(get_node("/root/AudioDirector") as Node).call(
				"set_music_enabled", bool(save.call("music_on")))
	_atualizar_linha_musica()
	_atualizar_toggles()
	_audio_call("play_sfx", "menuMove")


func _alternar_sfx() -> void:
	var save := _save()
	if save != null:
		save.call("set_sfx_on", not bool(save.call("sfx_on")))
		if get_node_or_null("/root/AudioDirector") != null:
			(get_node("/root/AudioDirector") as Node).call(
				"set_sfx_enabled", bool(save.call("sfx_on")))
	_atualizar_toggles()


## Grade de fases atras da tecla D (dev, como o TS): fora de vista no menu
## do jogador, um clique pra abrir qualquer fase no teste.
func _alternar_dev() -> void:
	var grade: GridContainer = $DevGrid
	grade.visible = not grade.visible
	if grade.visible and not _dev_populado:
		_dev_populado = true
		var run := _run()
		var total: int = int(run.call("phase_count")) if run != null else 16
		for i in range(total):
			var b := Button.new()
			b.text = run.call("name_at", i) if run != null else str(i + 1)
			b.custom_minimum_size = Vector2(0, 34)
			_estilizar_botao_simples(b)
			var capturado := i
			b.pressed.connect(func() -> void:
				run.set("mode", str(MODES[_mode_index]["id"]))
				run.set("class_id", CLASS_IDS[_class_index])
				run.call("start_at", capturado))
			grade.add_child(b)


func _process(_delta: float) -> void:
	var pulso := 0.55 + 0.3 * sin(float(Time.get_ticks_msec()) / 600.0)
	_enter_label.modulate.a = pulso


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return
	match event.physical_keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if _credits_panel.visible:
				_credits_panel.visible = false
			elif _settings_panel.visible:
				_settings_panel.visible = false
			else:
				_iniciar(false)
		KEY_ESCAPE:
			_credits_panel.visible = false
			_settings_panel.visible = false
			$DevGrid.visible = false
		KEY_1, KEY_2, KEY_3, KEY_4:
			var i := int(event.physical_keycode - KEY_1)
			if bool(MODES[i]["enabled"]):
				_mode_index = i
				_audio_call("play_sfx", "menuMove")
				_refrescar_linhas()
		KEY_9:
			_mode_index = MODES.size() - 1
			_audio_call("play_sfx", "menuMove")
			_refrescar_linhas()
		KEY_5, KEY_6, KEY_7, KEY_8:
			_selecionar_classe(int(event.physical_keycode - KEY_5))
		KEY_C:
			var save := _save()
			if save != null and bool(save.call("has_progress")):
				_iniciar(true)
		KEY_V:
			_settings_panel.visible = false
			_credits_panel.visible = not _credits_panel.visible
		KEY_M:
			_alternar_musica()
		KEY_S:
			_alternar_sfx()
		KEY_O:
			_credits_panel.visible = false
			_settings_panel.visible = not _settings_panel.visible
		KEY_D:
			_alternar_dev()
