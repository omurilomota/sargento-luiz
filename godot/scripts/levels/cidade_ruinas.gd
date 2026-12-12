class_name CidadeRuinas
extends Node2D
## Nivel da vertical slice: Cidade em Ruinas (fase 1 do TS — mapa, hazard
## debris, objetivo clear, chefe VIGIA). A cena e montada no editor a
## partir do grid de src/maps.ts (builder em tools/build_cidade.gd) e
## permanece editavel: TileMapLayer, props, markers e HUD sao nos da cena.
##
## Loop da slice: intro (radio) → 3 ondas → respiro → VIGIA → loja →
## fim. A fase nunca fecha com chefe vivo (contrato do TS).

const ENEMY_SCENE: PackedScene = preload("res://scenes/enemies/enemy.tscn")
const PROP_SCENE: PackedScene = preload("res://scenes/objects/prop.tscn")
const LOOT_SCRIPT := "res://scripts/objects/loot_pickup.gd"
const BOSS_SCENE: PackedScene = preload("res://scenes/bosses/boss.tscn")
const GRUNT_DATA := "res://data/enemies/grunt.tres"
const SPITTER_DATA := "res://data/enemies/spitter.tres"
const RUNNER_DATA := "res://data/enemies/runner.tres"
const AGENTE_DATA := "res://data/enemies/agente.tres"
const VIGIA_DATA := "res://data/bosses/vigia.tres"
const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const BOT_PATHS: Array[String] = [
	"res://data/bots/bot_easy.tres",
	"res://data/bots/bot_medium.tres",
	"res://data/bots/bot_hard.tres",
]
const BOT_COINS := {"bot_easy": 8, "bot_medium": 15, "bot_hard": 25}
const PREDIO_CENA := "res://scenes/levels/predio_terreo.tscn"
const PORTA_PREDIO := Vector2i(18, 6) ## porta na fachada sul do bloco NE (x17-20, y2-6)
const FORA_PREDIO := Vector2i(18, 7) ## rua onde se encosta pra entrar (PREDIO-01)
const BOT_SCORE := {"bot_easy": 50, "bot_medium": 100, "bot_hard": 200} ## bots.ts
const BREATH_SECONDS := 3.0

## Ritmo Travessia: cada onda apresenta um arquétipo novo (agente na 1ª,
## cuspidor na 2ª, corredor na 3ª) e nasce por orçamento — lote inicial
## na hora, resto em gotejamento (ver _tick_spawn_travessia).
const WAVES: Array = [
	{"grunt": 5, "spitter": 0, "runner": 0, "agente": 1},
	{"grunt": 5, "spitter": 2, "runner": 0, "agente": 1},
	{"grunt": 6, "spitter": 3, "runner": 3, "agente": 2},
]
## Abertura com a história completa da fase (mesma versão de
## intro_lines.gd#cidade): o jogador aprende quem é o Vale, o que
## sobrou do esquadrão e por que atravessar o país antes do 1º tiro.
## O resto mora no mundo (beats de rádio por lugar e diário).
const INTRO_LINES: Array[String] = [
	"O quartel caiu de madrugada. Luiz acorda debaixo de uma viga, com o rádio chiando no bolso.",
	"Sete caras do esquadrão no pátio. Nenhum se mexe. O cheiro vem antes da luz.",
	"Rádio: [ TRANSMISSÃO INTERCEPTADA — 12/03/2087 ]",
	"Vale: Alpha-1, aqui é Vale. Se você tá me ouvindo, você é o que sobrou.",
	"Luiz: Ouvi, comandante. Sete no pátio. Todos meus.",
	"Vale: ...Porra. Luiz, escuta. O batalhão do norte ainda marca ponto no mapa.",
	"Luiz: O norte. Isso é atravessar o país inteiro.",
	"Vale: Atravessa. É a única ordem que me resta. Chegue no outro batalhão, Luiz.",
	"Luiz: E se não tiver ninguém lá?",
	"Vale: Aí você para. Me conta. Mas você vai. Vai por eles.",
	"Ele cobre o rosto do mais novo com a própria farda antes de sair. A farda fica pesada de terra.",
	"Luiz: Nunca mais vai ser a mesma coisa. Cidade que sempre amei.",
	"Luiz: Isso aqui parece uma série cara. Não é possível que eu tenho de passar por isso.",
	"No horizonte, o céu fecha pesado do lado do mar. Um vento quente empurra a poeira contra as pernas dele.",
	"Luiz: Esse vento não promete nada. Melhor andar logo.",
]

var state: String = "intro" ## intro | wave | boss | shop | done | gameover
var coins: int = 0
var wave_index: int = -1

var _flow: FlowField
var _player_cell := Vector2i(-1, -1)
var _line_index: int = 0
var _enemies_alive: int = 0
var _boss_alive: bool = false
var _ending: bool = false
var _player2: Node2D = null ## LOCAL 2P: P2 das setas (spawn ao lado do P1)
var _wave_total: int = 0 ## inimigos da onda atual (barra de progresso)
var _combat_time: float = 0.0 ## tutorial contextual + dificuldade dinâmica
var _dyn_mult: float = 1.0
var _dyn_timer: float = 0.0
var _dyn_last_hp: float = 100.0
var _hud_timer: float = 0.0 ## throttle do minimapa/barra do chefe (0,25s)
var _minimap_walls: Array = [] ## celulas de parede do TileMapLayer
var _bot_timer: float = 0.0 ## COMPETITIVO: relogio do proximo bot (tempo, nao frame)
var _bot_next_in: float = 2.0
var _fila_spawn: Array = [] ## caminhos de EnemyData aguardando o gotejamento
var _spawn_timer: float = 0.0
var _ruido: float = 0.0 ## 0..1: tiro alto e vasculha chamam a horda (V3)
var _surge_left: float = 0.0 ## cooldown entre chamadas de horda por ruído
var _zona_atual: String = ""
var _zonas_povoadas: Array = [] ## zona já povoada nesta visita: cruzar a borda não farma morador
var _ambiente_left: float = 0.0
var _interior_nodes: Array = [] ## loot/móveis/corpo visíveis só com o jogador dentro
var _jogador_em_casa: bool = false
var _protegido: Node2D = null ## mensageiro da Travessia (perda permanente)
var _bala: Node2D = null
var _bala_morto: bool = false
var _barricadas: Dictionary = {} ## indice da casa -> prop da barricada
var _portao_decor: Node2D = null
var _retorno_pos: Vector2 = Vector2.ZERO ## volta do interior do prédio (PREDIO-01)
var _retorno_vida: float = 0.0
var _news_left: float = 20.0
var _news_idx: int = 0

@onready var walls: TileMapLayer = $Walls
@onready var player: Player = $Player
@onready var spawns: Node2D = $Spawns
@onready var boss_marker: Marker2D = $BossMarker
@onready var hud: SliceHud = $HUD


## Indice desta fase na campanha (RunState.PHASES) — sincroniza o run
## quando a cena e aberta direto (editor/teste).
func _sync_run_index() -> void:
	var run := get_node_or_null("/root/RunState")
	if run == null:
		return
	run.set("phase_index", int(run.call("index_of_map_key", "cidade")))


func _ready() -> void:
	add_to_group("level")
	var save_moch := get_node_or_null("/root/SaveSystem")
	if save_moch != null:
		save_moch.call("backpack_clear") ## entre fases você reempacota a mochila
	_montar_ruas_cidade()
	_montar_casas_e_parque()
	_montar_cerca_borda()
	_montar_porta_predio()
	_sync_run_index()
	_build_flow()
	var camera: Camera2D = player.get_node("Camera2D")
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = 30 * 64
	camera.limit_bottom = 20 * 64

	player.died.connect(_on_player_died)
	player.health_changed.connect(hud.set_health)
	player.skills_changed.connect(hud.set_skills)
	player.controller.ammo_changed.connect(hud.set_ammo)
	hud.heal_requested.connect(buy_heal)
	hud.refill_requested.connect(buy_refill)
	hud.shop_left.connect(_finish_slice)
	hud.upgrade_requested.connect(buy_upgrade)
	hud.set_health(player.health, player.max_health)
	hud.set_coins(coins)
	# Sinais de ammo/skills emitiram no _ready do Player, antes desta
	# conexao — hidrata o HUD ja na entrada (nao espera o 1o tiro).
	var arma0 := player.controller.current()
	if arma0 != null:
		hud.set_ammo(player.controller.ammo_of_current(), arma0.magazine_size, arma0.weapon_name, player.controller.reserva_da_atual())
	hud.set_skills("E Escudo x%d   F Furia: %s" % [player.shield_charges,
		"pronta [F]" if player.fury_unlocked else "bloqueada"])
	hud.set_phase_name("Cidade em Ruínas")
	var run0 := get_node_or_null("/root/RunState")
	if run0 != null:
		hud.set_score(int(run0.get("score")))
	var ficha: Array = []
	for w in player.controller.weapons:
		ficha.append({"nome": w.weapon_name,
			"dano": int(round(w.damage * player.controller.class_damage_mult)),
			"cad": w.shoot_rate, "pente": w.magazine_size,
			"recarga": w.reload_time * player.controller.reload_mult,
			"dps": int(round(w.damage / w.shoot_rate)),
			"extra": " · PERFURA" if w.pierce else (" · EXPLOSIVO" if w.explosive else "")})
	hud.set_weapon_sheet(ficha)
	hud.weapon_requested.connect(buy_weapon)
	hud.perk_requested.connect(buy_perk)
	hud.set_shop_weapons(_itens_loja_armas())
	hud.set_shop_perk(_proximo_perk_item())
	hud.lembranca_requested.connect(alternar_lembranca)
	hud.set_shop_lembrancas(_itens_loja_lembrancas())
	player.controller.shot_fired.connect(func(v: float) -> void:
		_ruido = minf(1.0, _ruido + v))
	_atualizar_missoes()
	hud.set_hint("ENTER/clique avança a fala · WASD anda · mouse mira · ESC pausa")
	player.shield_changed.connect(hud.set_shield)
	hud.set_shield(player.shield_charges, player.shield_max)
	player.medkits_changed.connect(hud.set_medkits)
	var run_med := get_node_or_null("/root/RunState")
	if run_med != null:
		hud.set_medkits(int(run_med.get("medkits")))
	var ach0 := get_node_or_null("/root/Achievements")
	if ach0 != null:
		ach0.unlocked.connect(func(_id: String, nome: String) -> void: hud.toast("Conquista: " + nome))
	hud.skin_requested.connect(_ao_pedir_skin)
	for cell in walls.get_used_cells():
		if walls.get_cell_source_id(cell) == 1:
			_minimap_walls.append(cell)
	_montar_desgaste_cidade()
	player.set_physics_process(false)
	_spawn_p2()
	_atualizar_hud(0.3)
	if PredioInterior.retorno_pos != Vector2.ZERO:
		# Voltando do interior do prédio: sem intro, na porta, com a vida guardada.
		_retorno_pos = PredioInterior.retorno_pos
		_retorno_vida = PredioInterior.retorno_vida
		PredioInterior.retorno_pos = Vector2.ZERO
		PredioInterior.retorno_vida = 0.0
		_line_index = INTRO_LINES.size()
	_show_line()


## Cerca na borda (CERCA-01): o anel externo era fachada de prédio
## dos quatro lados — a cidade parecia cercada por outros prédios.
## Camada de cerca gerada (gen_fence.py) desenhada sobre o anel de
## parede no lugar da fachada; a colisão segue sendo a da parede
## embaixo. As células do portão norte ficam de fora (decor delas).
func _montar_cerca_borda() -> void:
	var atlas := TileSetAtlasSource.new()
	atlas.texture = load("res://assets/sprites/tiles/cerca_00.png")
	atlas.texture_region_size = Vector2i(64, 64)
	atlas.create_tile(Vector2i(0, 0))
	atlas.create_tile(Vector2i(1, 0))
	atlas.create_tile(Vector2i(2, 0))
	var conjunto := TileSet.new()
	conjunto.tile_size = Vector2i(64, 64)
	conjunto.add_source(atlas, 0)
	var cerca := TileMapLayer.new()
	cerca.name = "Cerca"
	cerca.tile_set = conjunto
	cerca.z_index = -1
	add_child(cerca)
	cerca.position = walls.position
	var portao := [Vector2i(15, 0), Vector2i(16, 0)]
	for y in range(20):
		for x in range(30):
			var celula := Vector2i(x, y)
			if celula in portao:
				continue
			var no_anel := x == 0 or y == 0 or x == 29 or y == 19
			if not no_anel or walls.get_cell_source_id(celula) != 1:
				continue
			var ladrilho := Vector2i(0, 0)
			if x == 0 or x == 29:
				ladrilho = Vector2i(1, 0)
			if (x == 0 or x == 29) and (y == 0 or y == 19):
				ladrilho = Vector2i(2, 0)
			cerca.set_cell(celula, 0, ladrilho)


## Porta do prédio visitável (PREDIO-01): por fora só a folha da
## porta na fachada sul do bloco NE; entrar carrega a cena do
## interior (térreo), a escada dela leva ao 2º andar.
func _montar_porta_predio() -> void:
	var decor := Node2D.new()
	decor.name = "PortaPredio"
	var folha := Sprite2D.new()
	folha.texture = load("res://assets/sprites/tiles/tile_181.png")
	folha.position = Vector2((float(PORTA_PREDIO.x) + 0.5) * 64.0,
		(float(PORTA_PREDIO.y) + 0.5) * 64.0)
	folha.scale = Vector2(0.55, 0.95)
	folha.modulate = Color(0.35, 0.28, 0.2)
	decor.add_child(folha)
	var rot := Label.new()
	rot.text = "PRÉDIO"
	rot.position = Vector2(float(PORTA_PREDIO.x) * 64.0,
		(float(PORTA_PREDIO.y) - 0.9) * 64.0)
	rot.add_theme_font_size_override("font_size", 12)
	rot.add_theme_color_override("font_color", Color(0.784, 0.722, 0.565))
	decor.add_child(rot)
	add_child(decor)


func _porta_predio_perto() -> bool:
	if state != "explore":
		return false
	var centro := Vector2((float(PORTA_PREDIO.x) + 0.5) * 64.0,
		(float(PORTA_PREDIO.y) + 0.5) * 64.0)
	return player.global_position.distance_to(centro) <= 80.0


func _entrar_predio() -> bool:
	if _boss_alive:
		hud.toast("O Vigia tá na praça — agora não.")
		return false
	PredioInterior.registrar_retorno(
		Vector2((float(FORA_PREDIO.x) + 0.5) * 64.0,
			(float(FORA_PREDIO.y) + 0.5) * 64.0),
		float(player.get("health")))
	get_tree().change_scene_to_file(PREDIO_CENA)
	return true


## Desgaste colocado à mão (especificação do ladrilho do hospital):
## mancha de uso sob cada prop conforme o que ele é — fuligem sob
## barril, óleo sob carro, pisoteio sob caixote — mais os pontos de
## passagem do spawn. Lugar vivido, não scatter aleatório.
func _montar_desgaste_cidade() -> void:
	var tex: Texture2D = load("res://assets/sprites/particles/flare_01.png")
	var camada := Node2D.new()
	camada.name = "Desgaste"
	camada.z_index = -5
	add_child(camada)
	var i := 0
	for p in get_tree().get_nodes_in_group("props"):
		var s := Sprite2D.new()
		s.texture = tex
		s.global_position = (p as Node2D).global_position
		s.rotation = float((i * 53) % 360) * PI / 180.0
		match str(p.get("kind")):
			"barrel":
				s.modulate = Color(0.08, 0.06, 0.05, 0.38)
				s.scale = Vector2(1.7, 1.2)
			"car":
				s.modulate = Color(0.08, 0.08, 0.09, 0.32)
				s.scale = Vector2(2.4, 1.3)
			_:
				s.modulate = Color(0.35, 0.28, 0.18, 0.20)
				s.scale = Vector2(1.3, 1.0)
		camada.add_child(s)
		i += 1
	for pos in [Vector2(1056, 928), Vector2(928, 992), Vector2(1120, 864),
			Vector2(864, 800), Vector2(1344, 1056)]:
		var s2 := Sprite2D.new()
		s2.texture = tex
		s2.global_position = pos
		s2.rotation = float((i * 71) % 360) * PI / 180.0
		s2.modulate = Color(0.32, 0.26, 0.16, 0.16)
		s2.scale = Vector2(2.2, 1.4)
		camada.add_child(s2)
		i += 1


## Avenidas de asfalto sobre o chão de terra: a Cidade tinha rua no nome
## e terra em tudo. Camada própria logo acima do piso (z -1; paredes em
## -2), cruzando nas linhas/colunas do miolo e pulando célula de parede.
func _montar_ruas_cidade() -> void:
	var atlas := TileSetAtlasSource.new()
	atlas.texture = load("res://assets/sprites/tiles/piso_asfalto_00.png")
	atlas.texture_region_size = Vector2i(64, 64)
	atlas.create_tile(Vector2i.ZERO)
	var conjunto := TileSet.new()
	conjunto.tile_size = Vector2i(64, 64)
	conjunto.add_source(atlas, 0)
	var ruas := TileMapLayer.new()
	ruas.name = "Ruas"
	ruas.tile_set = conjunto
	ruas.z_index = -1
	walls.z_index = -2
	add_child(ruas)
	ruas.position = walls.position
	for y in range(20):
		for x in range(30):
			var celula := Vector2i(x, y)
			if walls.get_cell_source_id(celula) == 1:
				continue
			if y in [9, 10] or x in [15, 16]:
				ruas.set_cell(celula, 0, Vector2i.ZERO)


## Casas escavadas dos blocos maciços do mapa (perímetro fica, miolo vira
## cômodo, porta de 1 célula ao sul) + parque no noroeste. Exploração com
## recompensa e beat de história por lugar; a onda continua no timer.
const CASAS: Array = [
	{"x1": 3, "y1": 14, "x2": 8, "y2": 17, "porta": Vector2i(5, 17),
		"movel": Vector2i(7, 16), "movel_kind": "crate", "loot_pos": Vector2i(6, 15),
		"loot": "leve",
		"beat": "Vale: Essa era a casa do sargento Almeida. A porta dele nunca trancava.",
		"flag": "dia_casa_almeida", "diario": "A casa do Almeida. A porta nunca trancava."},
	{"x1": 17, "y1": 8, "x2": 21, "y2": 11, "porta": Vector2i(19, 11),
		"movel": Vector2i(18, 9), "movel_kind": "crate", "loot_pos": Vector2i(20, 10),
		"loot": "energia",
		"beat": "Nivaldo: Portão elétrico, chefe. Sem bateria e sem o crachá do Turno 3, não abre nem com reza.",
		"flag": "dia_nivaldo", "diario": "O Nivaldo cuida da garagem. O portão norte é elétrico."},
	{"x1": 3, "y1": 2, "x2": 6, "y2": 5, "porta": Vector2i(5, 5),
		"movel": Vector2i(5, 4), "movel_kind": "crate", "loot_pos": Vector2i(4, 3),
		"loot": "medkit",
		"beat": "Vale: Tem um rádio aqui dentro. Morto. Como todos os outros.",
		"flag": "dia_casa_radio", "diario": "Um rádio morto na casa do fim da rua."},
	{"x1": 10, "y1": 2, "x2": 13, "y2": 4, "porta": Vector2i(11, 4),
		"movel": Vector2i(12, 3), "movel_kind": "", "loot_pos": Vector2i(11, 3),
		"loot": "zuleica_radio",
		"beat": "Zuleica: Terceiro andar é meu, o resto é do silêncio. Senta que eu conto o mundo.",
		"flag": "dia_zuleica", "diario": "A Zuleica escuta o mundo de um quarto sem luz."},
	{"x1": 3, "y1": 8, "x2": 6, "y2": 11, "porta": Vector2i(5, 11),
		"movel": Vector2i(4, 9), "movel_kind": "crate", "loot_pos": Vector2i(5, 10),
		"loot": "shotgun_recusa",
		"beat": "Vale: Carta na mesa. Compareça ao turno 3. O número raspado do braço.",
		"flag": "dia_recusa", "diario": "A casa da recusa. O número raspado do braço."},
	{"x1": 10, "y1": 8, "x2": 12, "y2": 12, "porta": Vector2i(11, 12),
		"movel": Vector2i(11, 10), "movel_kind": "crate", "loot_pos": Vector2i(11, 11),
		"loot": "celia_curativo",
		"beat": "Célia: Se tá vivo, deita. Se tá morto, deita também — mais fácil de carregar.",
		"flag": "dia_celia", "diario": "A clínica da Célia. Curativo por sucata."},
]
const PARQUE_RECT := Rect2i(1, 1, 9, 7)
const PARQUE_ARVORES: Array = [Vector2i(1, 5), Vector2i(8, 5), Vector2i(2, 7), Vector2i(8, 1)]


func _celula_de(pos: Vector2) -> Vector2i:
	return Vector2i(clampi(int(pos.x / 64.0), 0, 29), clampi(int(pos.y / 64.0), 0, 19))


func _montar_casas_e_parque() -> void:
	# Props da cena dentro das casas (ou na frente da porta) saem: o cômodo
	# é nosso, com a mobília escolhida.
	for casa in CASAS:
		var ret := Rect2i(int(casa["x1"]), int(casa["y1"]),
			int(casa["x2"]) - int(casa["x1"]) + 1, int(casa["y2"]) - int(casa["y1"]) + 1)
		var porta := casa["porta"] as Vector2i
		for p in get_tree().get_nodes_in_group("props"):
			var cel := _celula_de((p as Node2D).global_position)
			if ret.has_point(cel) or cel == porta + Vector2i(0, 1):
				p.queue_free()
	# Parque: grama sobre o chão livre do retângulo (nunca dentro de casa).
	var atlas_g := TileSetAtlasSource.new()
	atlas_g.texture = load("res://assets/sprites/tiles/piso_grama_00.png")
	atlas_g.texture_region_size = Vector2i(64, 64)
	atlas_g.create_tile(Vector2i.ZERO)
	var conjunto_g := TileSet.new()
	conjunto_g.tile_size = Vector2i(64, 64)
	conjunto_g.add_source(atlas_g, 0)
	var grama := TileMapLayer.new()
	grama.name = "Parque"
	grama.tile_set = conjunto_g
	grama.z_index = -1
	add_child(grama)
	grama.position = walls.position
	for y in range(PARQUE_RECT.position.y, PARQUE_RECT.position.y + PARQUE_RECT.size.y):
		for x in range(PARQUE_RECT.position.x, PARQUE_RECT.position.x + PARQUE_RECT.size.x):
			var celula := Vector2i(x, y)
			if walls.get_cell_source_id(celula) == 1:
				continue
			var dentro_de_casa := false
			for casa in CASAS:
				if x >= int(casa["x1"]) and x <= int(casa["x2"]) \
						and y >= int(casa["y1"]) and y <= int(casa["y2"]):
					dentro_de_casa = true
			if not dentro_de_casa:
				grama.set_cell(celula, 0, Vector2i.ZERO)
	for celula in PARQUE_ARVORES:
		_spawn_prop_cidade("tree", celula)
	# Escavação: miolo vira piso, porta abre pro sul.
	for casa in CASAS:
		for y in range(int(casa["y1"]) + 1, int(casa["y2"])):
			for x in range(int(casa["x1"]) + 1, int(casa["x2"])):
				walls.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)
		walls.set_cell(casa["porta"], 0, Vector2i.ZERO)
		if str(casa["movel_kind"]) != "":
			var movel_novo := _spawn_prop_cidade(str(casa["movel_kind"]), casa["movel"])
			_interior_nodes.append(movel_novo)
			movel_novo.visible = false
		_spawn_loot_cidade(str(casa["loot"]), casa["loot_pos"])
	# Barricada inicial: porta com móvel encostado (persistente por contador).
	for i in range(CASAS.size()):
		var save_b := get_node_or_null("/root/SaveSystem")
		var porta_b: Vector2i = CASAS[i]["porta"]
		if save_b != null and int(save_b.call("get_counter", "barricada_%d" % i)) > 0:
			_barricadas[i] = _spawn_prop_cidade("crate", porta_b)
		_spawn_loot_cidade("barricada_%d" % i, porta_b, Vector2(0, -18))
	_spawn_corpo_tiago()
	_spawn_nivaldo()
	_spawn_npc_cidade("Célia", "characters/celia_stand", Vector2i(11, 9))
	_spawn_npc_cidade("Zuleica", "characters/zuleica_stand", Vector2i(12, 3))
	_spawn_loot_cidade("troca_nivaldo", Vector2i(18, 10))
	_spawn_loot_cidade("troca_celia", Vector2i(11, 12), Vector2(0, -18))
	_spawn_bala()
	_spawn_helicoptero()
	_montar_portao_norte()


## NPC parado da Cidade (nome na cabeça, sem seguir ninguém).
func _spawn_npc_cidade(nome: String, sprite_base: String, celula: Vector2i) -> void:
	var npc := CharacterBody2D.new()
	npc.name = nome
	npc.set_script(load("res://scripts/objects/npc.gd"))
	npc.collision_layer = 2
	npc.collision_mask = 1
	var spr := Sprite2D.new()
	spr.name = "Body"
	# "characters/..." = sprite desenhado do zero (gen_characters.py); resto = pack.
	var caminho_spr := ("res://assets/sprites/%s.png" % sprite_base) \
		if sprite_base.contains("/") \
		else ("res://assets/sprites/player/%s.png" % sprite_base)
	spr.texture = load(caminho_spr)
	spr.scale = Vector2(0.9, 0.9)
	npc.add_child(spr)
	var forma := CollisionShape2D.new()
	forma.name = "CollisionShape2D"
	var circ := CircleShape2D.new()
	circ.radius = 16.0
	forma.shape = circ
	npc.add_child(forma)
	var rot := Label.new()
	rot.text = nome
	rot.position = Vector2(-40, -36)
	rot.add_theme_font_size_override("font_size", 11)
	rot.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	npc.add_child(rot)
	add_child(npc)
	npc.global_position = Vector2((float(celula.x) + 0.5) * 64.0, (float(celula.y) + 0.5) * 64.0)


func _spawn_bala() -> void:
	var cao: Node2D = load("res://scripts/objects/dog.gd").new()
	cao.name = "Bala"
	add_child(cao)
	cao.global_position = Vector2(8.5 * 64.0, 5.5 * 64.0)
	cao.set("ancora", player)
	cao.latido.connect(func() -> void:
		_audio("play_sfx", "latido_bala")
		hud.toast("Bala latiu — zumbi por perto"))
	cao.morreu.connect(_ao_bala_morreu)
	_bala = cao
	_spawn_loot_cidade("bala_tratar", Vector2i(8, 5), Vector2(38, 0))


func _ao_bala_morreu(_cao: Node2D) -> void:
	_bala_morto = true
	_beat_historia("Vale: O Bala.", "dia_bala_morte",
		"O Bala morreu. A coleira ficou comigo.")
	var save := get_node_or_null("/root/SaveSystem")
	if save != null:
		var possui: Array = save.call("lembrancas_owned")
		if not possui.has("coleira_bala"):
			possui.append("coleira_bala")
			save.call("set_lembrancas_owned", possui)
		var equip: Array = save.call("lembrancas_equipped")
		if not equip.has("coleira_bala") and equip.size() < 3:
			equip.append("coleira_bala")
			save.call("set_lembrancas_equipped", equip)


func _spawn_helicoptero() -> void:
	var corpo := Node2D.new()
	corpo.name = "Helicoptero"
	corpo.global_position = Vector2(7.5 * 64.0, 3.5 * 64.0)
	var spr := Sprite2D.new()
	# Carcaça de carro virada: sucata de veículo, não foguete no parque.
	spr.texture = load("res://assets/sprites/props/carro_00.png")
	spr.modulate = Color(0.35, 0.33, 0.3)
	spr.rotation = 0.4
	spr.scale = Vector2(0.8, 0.8)
	corpo.add_child(spr)
	add_child(corpo)
	_spawn_loot_cidade("helicoptero", Vector2i(7, 3), Vector2(30, 12))


## Portão norte (saída pra Rodovia): decorado e trancado até crachá+bateria.
func _montar_portao_norte() -> void:
	var save := get_node_or_null("/root/SaveSystem")
	if save != null and bool(save.call("has_flag", "portao_aberto")):
		walls.set_cell(Vector2i(15, 0), 0, Vector2i.ZERO)
		walls.set_cell(Vector2i(16, 0), 0, Vector2i.ZERO)
		return
	var decor := Node2D.new()
	decor.name = "PortaoNorte"
	for cx in [15, 16]:
		var post := Sprite2D.new()
		post.texture = load("res://assets/sprites/tiles/tile_181.png")
		post.position = Vector2((float(cx) + 0.5) * 64.0, 32.0)
		post.scale = Vector2(0.8, 0.8)
		decor.add_child(post)
	var rot := Label.new()
	rot.text = "PORTÃO NORTE"
	rot.position = Vector2(15.0 * 64.0, 6.0)
	rot.add_theme_font_size_override("font_size", 12)
	rot.add_theme_color_override("font_color", Color(0.784, 0.722, 0.565))
	decor.add_child(rot)
	add_child(decor)
	_portao_decor = decor


func _tentar_abrir_portao() -> void:
	var save := get_node_or_null("/root/SaveSystem")
	if save == null or bool(save.call("has_flag", "portao_aberto")):
		return
	if bool(save.call("has_flag", "cracha_vigia")) and bool(save.call("has_flag", "item_bateria")):
		_abrir_portao_norte()


func _abrir_portao_norte() -> void:
	var save := get_node_or_null("/root/SaveSystem")
	if save != null:
		save.call("add_flag", "portao_aberto")
	walls.set_cell(Vector2i(15, 0), 0, Vector2i.ZERO)
	walls.set_cell(Vector2i(16, 0), 0, Vector2i.ZERO)
	if _portao_decor != null and is_instance_valid(_portao_decor):
		_portao_decor.queue_free()
	_portao_decor = null
	var regs := 0
	var recs := 0
	if save != null:
		regs = int(save.call("get_counter", "registrados"))
		recs = int(save.call("get_counter", "recusados"))
	hud.set_objective("Registrados: %d · Recusas: %d — o portão abriu" % [regs, recs])
	hud.toast("Portão norte aberto")


func _sair_pelo_portao() -> void:
	if state == "done":
		return
	state = "done"
	hud.set_end("A cancela abriu. A estrada espera.")
	var run := get_node_or_null("/root/RunState")
	if run != null and get_tree().current_scene == self:
		run.set("coins", coins)
		run.call("advance_after_phase")


## Barricada: móvel encostado por dentro da porta (toggle persistente por
## contador). Ninguém abre de fora — quem está dentro destrava.
func _alternar_barricada(kind: String) -> void:
	var idx := int(kind.get_slice("_", 1))
	var chave := "barricada_%d" % idx
	var save := get_node_or_null("/root/SaveSystem")
	if save == null:
		return
	var porta: Vector2i = CASAS[idx]["porta"]
	if int(save.call("get_counter", chave)) == 0:
		_barricadas[idx] = _spawn_prop_cidade("crate", porta)
		save.call("add_counter", chave, 1)
		_audio("play_sfx", "barricada")
		hud.toast("Barricada na porta")
	else:
		var prop := _barricadas.get(idx) as Node
		if prop != null and is_instance_valid(prop):
			prop.queue_free()
		_barricadas.erase(idx)
		save.call("add_counter", chave, -1)
		_audio("play_sfx", "porta")
		hud.toast("Barricada retirada")
	_spawn_loot_cidade(kind, porta, Vector2(0, -18))


## O mais novo do esquadrão, caído na rua do começo: corpo visível sempre,
## duas interações lado a lado — saquear (chave+balas, remorso sobe) ou
## enterrar (remorso desce). A escolha é o jogo em miniatura (V3).
func _spawn_corpo_tiago() -> void:
	var corpo := Node2D.new()
	corpo.name = "CorpoTiago"
	corpo.global_position = Vector2(12.5 * 64.0, 14.5 * 64.0)
	var spr := Sprite2D.new()
	spr.texture = load("res://assets/sprites/characters/tiago_stand.png")
	spr.modulate = Color(0.45, 0.42, 0.38)
	spr.rotation = 1.45
	spr.scale = Vector2(0.9, 0.9)
	corpo.add_child(spr)
	add_child(corpo)
	_spawn_loot_cidade("tiago_saque", Vector2i(12, 14), Vector2(36, 0))
	_spawn_loot_cidade("tiago_enterro", Vector2i(12, 14), Vector2(-36, 0))


## Nivaldo na garagem (casa do leste): parado no posto, a fala dele avança
## a missão da cancela no TAB na primeira entrada.
func _spawn_nivaldo() -> void:
	var npc := CharacterBody2D.new()
	npc.name = "Nivaldo"
	npc.set_script(load("res://scripts/objects/npc.gd"))
	npc.collision_layer = 2
	npc.collision_mask = 1
	var spr := Sprite2D.new()
	spr.name = "Body"
	spr.texture = load("res://assets/sprites/characters/nivaldo_stand.png")
	spr.scale = Vector2(0.9, 0.9)
	npc.add_child(spr)
	var forma := CollisionShape2D.new()
	forma.name = "CollisionShape2D"
	var circ := CircleShape2D.new()
	circ.radius = 16.0
	forma.shape = circ
	npc.add_child(forma)
	var rot := Label.new()
	rot.text = "Nivaldo"
	rot.position = Vector2(-40, -36)
	rot.add_theme_font_size_override("font_size", 11)
	rot.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	npc.add_child(rot)
	add_child(npc)
	npc.global_position = Vector2(20.5 * 64.0, 9.5 * 64.0)


func _spawn_prop_cidade(kind: String, celula: Vector2i) -> Node2D:
	var prop: Node2D = PROP_SCENE.instantiate()
	prop.name = "Prop_%s_%d_%d" % [kind, celula.x, celula.y]
	prop.set("kind", kind)
	prop.global_position = Vector2((float(celula.x) + 0.5) * 64.0, (float(celula.y) + 0.5) * 64.0)
	get_node("Props").add_child(prop)
	return prop


func _kind_persistente(kind: String) -> bool:
	return not kind.begins_with("barricada_") \
		and kind not in ["bala_tratar", "troca_nivaldo", "troca_celia"]


func _spawn_loot_cidade(kind: String, celula: Vector2i, desloc := Vector2.ZERO) -> void:
	# Vasculhado fica vasculhado: o save guarda a flag por id e o cache
	# não renasce na próxima visita (persistência da V3, round-trip provado).
	# Trocas e barricada são repetíveis: não persistem como consumidos.
	var idp := "vasculhado_%s_%dx%d" % [kind, celula.x, celula.y]
	var save := get_node_or_null("/root/SaveSystem")
	if _kind_persistente(kind) and save != null and bool(save.call("has_flag", idp)):
		return
	var p: Node2D = load(LOOT_SCRIPT).new()
	p.set("id_persistente", idp)
	p.set("celula_origem", celula)
	p.set("desloc_origem", desloc)
	if kind.begins_with("barricada_"):
		p.set("tex_path", "res://assets/sprites/tiles/tile_129.png")
		p.set("tinta", Color(0.85, 0.7, 0.55))
		p.set("tempo_busca", 1.5)
	elif kind in ["troca_nivaldo", "troca_celia"]:
		p.set("tex_path", "res://assets/sprites/ui/coinGold.png")
		p.set("tempo_busca", 1.0)
	else:
		match kind:
			"medkit", "celia_curativo", "bala_tratar":
				p.set("tex_path", "res://assets/sprites/ui/medkit_00.png")
				p.set("tinta", Color(1.1, 0.85, 0.75))
			"sucata":
				p.set("tex_path", "res://assets/sprites/ui/sucata_00.png")
			"tiago_saque":
				p.set("tex_path", "res://assets/sprites/ui/chave_00.png")
			"helicoptero":
				p.set("tex_path", "res://assets/sprites/ui/bateria_00.png")
			"energia":
				p.set("tinta", Color(0.55, 0.7, 0.9))
			"tiago_enterro":
				p.set("tex_path", "res://assets/sprites/tiles/tile_181.png")
				p.set("tinta", Color(0.55, 0.45, 0.35))
				p.set("tempo_busca", 3.0)
			_:
				p.set("tinta", Color(1.0, 0.9, 0.7))
	p.global_position = Vector2((float(celula.x) + 0.5) * 64.0, (float(celula.y) + 0.5) * 64.0) + desloc
	add_child(p)
	for casa_l in CASAS:
		var ret_l := Rect2i(int(casa_l["x1"]), int(casa_l["y1"]),
			int(casa_l["x2"]) - int(casa_l["x1"]) + 1, int(casa_l["y2"]) - int(casa_l["y1"]) + 1)
		if ret_l.has_point(celula):
			_interior_nodes.append(p)
			p.visible = _jogador_em_casa
			break
	p.coletado.connect(_ao_coletar_loot.bind(kind))


func _ao_coletar_loot(pickup: Node2D, kind: String) -> void:
	_audio("play_sfx", "vasculhar")
	var save := get_node_or_null("/root/SaveSystem")
	if kind.begins_with("barricada_"):
		_alternar_barricada(kind)
		return
	# Escolha é uma só: saqueado ou enterrado, o outro caminho fecha.
	if kind.begins_with("tiago_") and save != null:
		var ja_saque := bool(save.call("has_flag", "dia_tiago_saque"))
		var ja_enterro := bool(save.call("has_flag", "dia_tiago_enterro"))
		if (kind == "tiago_saque" and ja_enterro) or (kind == "tiago_enterro" and ja_saque):
			hud.toast("O Tiago já teve o que você escolheu pra ele")
			return
	# Mochila de 8 pilhas: consumível sem espaço não entra nem marca no save.
	if kind in ["leve", "energia", "medkit", "celia_curativo", "shotgun_recusa", "tiago_saque"] \
			and save != null and not bool(save.call("backpack_add", kind)):
		hud.toast("Mochila cheia (8) — não coube")
		_spawn_loot_cidade(kind, pickup.get("celula_origem"), pickup.get("desloc_origem"))
		return
	var idp := str(pickup.get("id_persistente"))
	if save != null and idp != "" and _kind_persistente(kind):
		save.call("add_flag", idp)
	_ruido = minf(1.0, _ruido + 0.15) ## vasculhar faz barulho baixo
	_audio("play_sfx", "powerup")
	match kind:
		"leve":
			player.controller.add_reserve("leve", 30)
			hud.toast("Munição leve +30")
		"energia":
			player.controller.add_reserve("energia", 18)
			hud.toast("Munição de energia +18")
		"medkit", "celia_curativo":
			var run := get_node_or_null("/root/RunState")
			if run != null:
				run.set("medkits", int(run.get("medkits")) + 1)
				hud.set_medkits(int(run.get("medkits")))
			hud.toast("Medkit +1 — tecla H usa")
		"sucata":
			if save != null:
				save.call("add_counter", "sucata", 5)
			hud.toast("Sucata +5")
		"shotgun_recusa":
			var save_w := get_node_or_null("/root/SaveSystem")
			if save_w != null:
				var possui_w: Array = save_w.call("owned_weapons")
				for wi in range(Player.SLICE_WEAPONS.size()):
					var wd: WeaponData = load(Player.SLICE_WEAPONS[wi])
					if wd.weapon_name == "Shotgun" and not possui_w.has(wi):
						possui_w.append(wi)
						possui_w.sort()
						save_w.call("set_owned_weapons", possui_w)
						player.apply_owned_weapons(wi)
			player.controller.add_reserve("grossa", 2)
			hud.toast("Shotgun da recusa — fica com ela")
		"zuleica_radio":
			_beat_historia("Zuleica: Pronto. O mundo volta a falar — chiado junto.",
				"dia_radio_ligada", "A Zuleica ligou o rádio do mundo.")
		"helicoptero":
			if save != null:
				save.call("add_flag", "item_bateria")
			_beat_historia("Vale: Bateria e peça de rádio, no meio do helicóptero. O Nivaldo guarda o resto do portão.",
				"dia_helicoptero", "Bateria e peça de rádio no helicóptero do parque.")
			_tentar_abrir_portao()
		"bala_tratar":
			var run_b := get_node_or_null("/root/RunState")
			if run_b != null and int(run_b.get("medkits")) >= 1:
				run_b.set("medkits", int(run_b.get("medkits")) - 1)
				hud.set_medkits(int(run_b.get("medkits")))
				if _bala != null and is_instance_valid(_bala):
					_bala.set("curado", true)
				_beat_historia("Vale: Ele mancou até você. Agora segue.",
					"dia_bala", "O Bala mancava no parque. Tratei a pata e ele ficou.")
			else:
				hud.toast("Tratar o Bala custa 1 medkit")
				_spawn_loot_cidade(kind, pickup.get("celula_origem"), pickup.get("desloc_origem"))
		"troca_nivaldo":
			if save != null and int(save.call("get_counter", "sucata")) >= 3:
				save.call("add_counter", "sucata", -3)
				player.controller.add_reserve("grossa", 12)
				hud.toast("Nivaldo trocou 3 de sucata por calibre grosso")
			else:
				hud.toast("Nivaldo: 3 de sucata por 12 de calibre grosso. Traz sucata.")
			_spawn_loot_cidade(kind, pickup.get("celula_origem"), pickup.get("desloc_origem"))
		"troca_celia":
			var run_c := get_node_or_null("/root/RunState")
			if save != null and int(save.call("get_counter", "sucata")) >= 2 and run_c != null:
				save.call("add_counter", "sucata", -2)
				run_c.set("medkits", int(run_c.get("medkits")) + 1)
				hud.set_medkits(int(run_c.get("medkits")))
				hud.toast("Célia trocou 2 de sucata por um curativo")
			else:
				hud.toast("Célia: 2 de sucata por um curativo. Sem sucata, sem curativo.")
			_spawn_loot_cidade(kind, pickup.get("celula_origem"), pickup.get("desloc_origem"))
		"tiago_saque":
			player.controller.add_reserve("leve", 10)
			if save != null:
				save.call("add_counter", "remorso", 1)
			_beat_historia("Vale: Você abre o bolso dele. A chave, dez balas. E olha pro lado pra não olhar pra cara dele.",
				"dia_tiago_saque", "Vasculhei o Tiago. A chave estava no bolso; dez balas. Não olhei pra cara dele.")
		"tiago_enterro":
			if save != null and int(save.call("get_counter", "remorso")) > 0:
				save.call("add_counter", "remorso", -1)
			_beat_historia("Vale: Você cobre o rosto dele. O esquadrão fazia assim.",
				"dia_tiago_enterro", "Enterrei o Tiago do jeito que o esquadrão faria.")
	_atualizar_missoes()


## Cadeia da Cidade no TAB por flags (V3): Reagrupar → O mais novo →
## A cancela → Turno 3. O ponteiro avança quando o beat grava.
func _missoes_cidade() -> Array:
	var save := get_node_or_null("/root/SaveSystem")
	var tiago := save != null and (bool(save.call("has_flag", "dia_tiago_saque"))
		or bool(save.call("has_flag", "dia_tiago_enterro")))
	var cancela := save != null and bool(save.call("has_flag", "dia_nivaldo"))
	var atual := 3
	if not tiago:
		atual = 1
	elif not cancela:
		atual = 2
	if save != null and bool(save.call("has_flag", "portao_aberto")):
		atual = 4
	var nomes := ["Reagrupar", "O mais novo", "A cancela", "Turno 3"]
	var itens: Array = []
	for i in range(nomes.size()):
		var estado := "feita" if i < atual else "atual" if i == atual else "futura"
		itens.append({"nome": nomes[i], "estado": estado})
	return itens


func _atualizar_missoes() -> void:
	hud.set_missoes(_missoes_cidade())


const NEWS_LINES: Array[String] = [
	"Zuleica: Campo do porto respondeu. Falam em comboio — eu digo que é mentira, por enquanto.",
	"Zuleica: O sinal da clínica sumiu por dois dias. Voltou chiado. Gente viva chiando junto.",
	"Zuleica: Se alguém ouve: o Turno 3 continua escalando. Registrado andando sozinho não é registrado — é aviso.",
	"Zuleica: Anotei mais um nome na lista. Se você sabe soletrar, vem ver.",
]


var _coleira_left: float = 6.0


## Coleira do Bala equipada (sem o cão): o estalido vira direção de zumbi.
func _tick_coleira(delta: float) -> void:
	if not _bala_morto:
		return
	var save := get_node_or_null("/root/SaveSystem")
	if save == null or not (save.call("lembrancas_equipped") as Array).has("coleira_bala"):
		return
	_coleira_left -= delta
	if _coleira_left > 0.0:
		return
	_coleira_left = 6.0
	var melhor: Node2D = null
	var melhor_d := 320.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Node2D
		if en != null and is_instance_valid(en) and not bool((en as Node).get("dead")):
			var d := player.global_position.distance_to(en.global_position)
			if d < melhor_d:
				melhor_d = d
				melhor = en
	if melhor != null:
		var setores := ["ao norte", "a nordeste", "a leste", "a sudeste",
			"ao sul", "a sudoeste", "a oeste", "a noroeste"]
		var ang := (melhor.global_position - player.global_position).angle()
		var idx := int(floor(ang / PI * 4.0 + 4.5)) % 8
		hud.toast("A coleira estala — zumbi %s" % setores[idx])


## Notícias do rádio depois da Zuleica: fragmento a cada ~45s no ouvido.
func _tick_radio_noticias(delta: float) -> void:
	var save := get_node_or_null("/root/SaveSystem")
	if save == null or not bool(save.call("has_flag", "dia_radio_ligada")):
		return
	_news_left -= delta
	if _news_left <= 0.0:
		hud.radio_line(NEWS_LINES[_news_idx % NEWS_LINES.size()])
		_news_idx += 1
		_news_left = 45.0


## Primeira entrada num lugar dispara o beat dele (uma vez por save).
func _checar_zonas_historia(celula: Vector2i) -> void:
	var save := get_node_or_null("/root/SaveSystem")
	if save == null:
		return
	# Portão norte: trancado avisa ao encostar do lado de dentro; aberto, sair avança.
	if celula.y == 0 and celula.x in [15, 16]:
		if bool(save.call("has_flag", "portao_aberto")):
			_sair_pelo_portao()
		elif not bool(save.call("has_flag", "dia_portao_hint")):
			_beat_historia("Vale: Portão norte trancado. O crachá do Turno 3 abre — e a bateria dele tá no helicóptero do parque.",
				"dia_portao_hint", "")
		return
	if celula.y == 1 and celula.x in [15, 16] \
			and not bool(save.call("has_flag", "portao_aberto")) \
			and not bool(save.call("has_flag", "dia_portao_hint")):
		_beat_historia("Vale: Portão norte trancado. O crachá do Turno 3 abre — e a bateria dele tá no helicóptero do parque.",
			"dia_portao_hint", "")
	# Interior só se revela com o jogador dentro do retângulo da casa.
	var dentro_casa := false
	for casa in CASAS:
		var ret_c := Rect2i(int(casa["x1"]), int(casa["y1"]),
			int(casa["x2"]) - int(casa["x1"]) + 1, int(casa["y2"]) - int(casa["y1"]) + 1)
		if ret_c.has_point(celula):
			dentro_casa = true
			break
	_jogador_em_casa = dentro_casa
	for n_interior in _interior_nodes:
		if is_instance_valid(n_interior):
			(n_interior as CanvasItem).visible = dentro_casa
	# Zona nova: residentes do lugar acordam; posto norte com bateria chama o Vigia.
	var zona_now := _zona_de(celula)
	if zona_now != _zona_atual and zona_now != "":
		_zona_atual = zona_now
		_spawn_ambiente(celula)
		if zona_now == "posto_norte" and not _boss_alive \
				and bool(save.call("has_flag", "item_bateria")) \
				and not bool(save.call("has_flag", "dia_vigia_desceu")):
			save.call("add_flag", "dia_vigia_desceu")
			hud.radio_line("Vale: A praça do Vigia. Ele desce quando ouve o crachá — atrás de cobertura.")
			_spawn_boss()
	for casa in CASAS:
		var ret := Rect2i(int(casa["x1"]), int(casa["y1"]),
			int(casa["x2"]) - int(casa["x1"]) + 1, int(casa["y2"]) - int(casa["y1"]) + 1)
		if ret.has_point(celula) and not bool(save.call("has_flag", str(casa["flag"]))):
			_beat_historia(str(casa["beat"]), str(casa["flag"]), str(casa["diario"]))
			return
	if PARQUE_RECT.has_point(celula) and not bool(save.call("has_flag", "dia_parque")):
		_beat_historia("Vale: O parque do quartel. A molecada jogava bola aqui até o céu ficar cinza.",
			"dia_parque", "O parque do quartel, antes do céu ficar cinza.")


func _build_flow() -> void:
	_flow = FlowField.new()
	_flow.setup(30, 20, 64.0)
	for cell in walls.get_used_cells():
		if walls.get_cell_source_id(cell) == 1:
			_flow.set_blocked(cell, true)
	# Prop também bloqueia no campo: sem isso o flow manda o inimigo
	# através do caixote/carro e ele fica empurrando o prop pra sempre.
	for p in get_tree().get_nodes_in_group("props"):
		_flow.set_blocked(_flow.cell_of((p as Node2D).global_position), true)
	_flow.compute(_flow.cell_of(player.global_position))
	_player_cell = _flow.cell_of(player.global_position)


## API que o Enemy usa (grupo "level").
func flow_direction(from_world: Vector2, _target_world: Vector2) -> Vector2:
	return _flow.direction_at(from_world)


func _process(delta: float) -> void:
	if state == "intro":
		if Input.is_action_just_pressed("advance"):
			if hud.is_typing():
				hud.complete_typing()
			else:
				_line_index += 1
				_show_line()
		return
	if state == "gameover":
		if Input.is_action_just_pressed("advance"):
			_voltar_ao_menu()
		return
	if state == "done":
		return
	_manter_bots(delta)
	_ruido = maxf(0.0, _ruido - delta * 0.22)
	_surge_left = maxf(0.0, _surge_left - delta)
	_tick_radio_noticias(delta)
	_tick_coleira(delta)
	if state == "explore":
		_ambiente_left -= delta
		if _ambiente_left <= 0.0:
			_ambiente_left = 1.0
			if _ruido > 0.8 and _enemies_alive < 10 and _surge_left <= 0.0:
				_ruido = 0.55
				_surge_left = 4.0
				_spawn_enemy(load(GRUNT_DATA))
				hud.toast("O barulho chamou eles")
		var npc_perto := _npc_mais_perto()
		if _porta_predio_perto():
			hud.mostrar_prompt("E — entrar no prédio")
		elif npc_perto != null:
			hud.mostrar_prompt("E — falar com " + npc_perto.name)
		else:
			hud.esconder_prompt()
	if state == "wave":
		_tick_spawn_travessia(delta)
	_atualizar_hud(delta)
	if state != "shop":
		var celula := _flow.cell_of(player.global_position)
		if celula != _player_cell:
			_player_cell = celula
			_flow.compute(celula)
			_checar_zonas_historia(celula)


## Intro em _input (antes da GUI): clique avanca a fala e tecla de
## movimento pula direto pro combate. Em _unhandled_input o clique podia
## ser engolido por um Control e o boneco ficava estatico na intro.
func _input(event: InputEvent) -> void:
	if state != "intro":
		# E perto de NPC: conversa na caixa grande (fila do slice_hud).
		if state in ["explore", "wave", "boss"] and event is InputEventKey \
				and event.is_pressed() and not event.is_echo() \
				and event.physical_keycode == KEY_E:
			if _porta_predio_perto():
				_entrar_predio()
			else:
				var npc_e := _npc_mais_perto()
				if npc_e != null:
					_interagir_npc(npc_e)
		return
	if event is InputEventMouseButton and event.is_pressed() \
			and event.button_index == MOUSE_BUTTON_LEFT:
		if hud.is_typing():
			hud.complete_typing()
		else:
			_line_index += 1
			_show_line()
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		match event.physical_keycode:
			KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SPACE:
				_line_index = INTRO_LINES.size()
				_show_line()


func _unhandled_input(event: InputEvent) -> void:
	if state == "shop" and event.is_action_pressed("advance"):
		_finish_slice()


## Game over volta ao menu (fluxo do TS). Fora da cena atual (teste que
## instancia o nivel como filho), recarrega — o teste nao e o jogo.
func _voltar_ao_menu() -> void:
	var run := get_node_or_null("/root/RunState")
	if run != null and get_tree().current_scene == self:
		run.call("go_menu")
	else:
		get_tree().reload_current_scene()


func _show_line() -> void:
	if _line_index >= INTRO_LINES.size():
		hud.set_dialogue("")
		_enter_combat()
		return
	hud.set_dialogue(INTRO_LINES[_line_index] + " [ENTER ou clique]")


## Ponto usado pelo teste da slice (e pelo jogador, via ENTER).
func skip_intro() -> void:
	_line_index = INTRO_LINES.size()
	_show_line()


func _atualizar_hud(delta: float) -> void:
	hud.set_reload_progress(player.controller.reload_progress())
	hud.set_jammed(player.controller.is_jammed())
	var hp_agora := float(player.get("health"))
	if hp_agora < _dyn_last_hp - 15.0:
		_dyn_mult = minf(1.2, _dyn_mult + 0.05)
		_dyn_timer = 0.0
	if hp_agora > _dyn_last_hp:
		_dyn_last_hp = hp_agora
	_dyn_timer += delta
	if _dyn_timer >= 30.0:
		_dyn_mult = maxf(0.85, _dyn_mult - 0.05)
		_dyn_timer = 0.0
	_dyn_last_hp = hp_agora
	if state == "wave" or state == "boss":
		_combat_time += delta
		if state == "boss":
			hud.set_hint("Chefe: saia da linha do telegraph")
		elif _combat_time < 6.0:
			hud.set_hint("R recarrega · E escudo · H medkit · TAB ficha")
		elif _combat_time < 14.0:
			hud.set_hint("Espaço dash · F fúria quando liberada")
		else:
			hud.set_hint("")
	var furia_ativa := float(player.get("_fury_active_left"))
	hud.set_powerup("FÚRIA %.0fs" % furia_ativa if furia_ativa > 0.0 else "")
	if _wave_total > 0 and state == "wave":
		hud.set_wave_progress(1.0 - float(_enemies_alive) / float(_wave_total))
	_hud_timer += delta
	if _hud_timer < 0.25:
		return
	_hud_timer = 0.0
	var inimigos: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if inimigos.size() >= 60:
			break
		inimigos.append((e as Node2D).global_position)
	var boss := get_tree().get_first_node_in_group("boss")
	var boss_pos := Vector2(-1, -1)
	if boss != null:
		boss_pos = (boss as Node2D).global_position
		var dados := boss.get("data") as EnemyData
		var cl = boss.get("_charge_left")
		var telegraph := cl is float and float(cl) > 0.0
		if dados != null:
			hud.set_boss_health(float(boss.get("health")), dados.health,
				dados.nome_mostrar().to_upper(), telegraph)
	else:
		hud.set_boss_health(0.0, 1.0, "")
	var extra := _player2.global_position if _player2 != null else Vector2(-1, -1)
	hud.set_minimap(_minimap_walls, player.global_position, inimigos, boss_pos, extra)


const FLAG_MENSAGEIRO: String = "cidade_mensageiro_morreu"
const CRACHA_PICKUP_SCRIPT := "res://scripts/objects/cracha_pickup.gd"


func _enter_combat() -> void:
	_audio("play_music", "combat_ruinas")
	_combat_time = 0.0
	hud.set_hint("")
	# Exploração (V3): sem onda obrigatória — zumbi mora no lugar e acorda
	# com ruído; a missão é a espinha, não o timer.
	state = "explore"
	hud.set_objective("Reagrupar — a cidade é o caminho até o portão norte")
	player.set_physics_process(true)
	if _player2 != null:
		_player2.set_physics_process(true)
	_spawn_protegido_travessia()
	_beat_historia("Vale: O pátio tá cheio deles. Não para de andar.",
		"dia_cidade_patio", "O pátio do quartel. Sete caras, nenhum se mexe.")
	var cel_ini := _celula_de(player.global_position)
	_zona_atual = _zona_de(cel_ini)
	_spawn_ambiente(cel_ini)
	if _retorno_pos != Vector2.ZERO:
		player.global_position = _retorno_pos
		if _retorno_vida > 0.0:
			player.set("health", _retorno_vida)
		_retorno_pos = Vector2.ZERO
		_retorno_vida = 0.0


## Zona da cidade explorável (V3): sul residencial, parque, posto norte.
func _zona_de(celula: Vector2i) -> String:
	if PARQUE_RECT.has_point(celula):
		return "parque"
	if celula.y <= 7 and celula.x >= 12:
		return "posto_norte"
	return "vila_sul"


## Residentes do lugar: entram pela borda da zona quando você chega —
## zumbi mora onde mora, não nasce em fila de onda. Poucos por lugar
## (vila sul calma pra andar e conversar primeiro), nunca a menos de
## 260px do jogador e sempre com fade-in: ninguém pipoca na sua frente.
func _spawn_ambiente(celula: Vector2i) -> void:
	var zona := _zona_de(celula)
	if zona in _zonas_povoadas:
		return ## a zona já acordou nesta visita; voltar nela não soma moradores
	_zonas_povoadas.append(zona)
	var tipos := {
		"vila_sul": [GRUNT_DATA, GRUNT_DATA],
		"parque": [RUNNER_DATA, SPITTER_DATA, GRUNT_DATA],
		"posto_norte": [AGENTE_DATA, GRUNT_DATA, SPITTER_DATA],
	}
	var ret := Rect2i(1, 1, 28, 18) if zona == "vila_sul" \
		else PARQUE_RECT if zona == "parque" else Rect2i(12, 0, 18, 8)
	# Perímetro da zona primeiro (entra pela borda, como quem vem da rua
	# ou da porta); miolo só se o perímetro inteiro falhar.
	var perimetro: Array = []
	for x in range(ret.position.x, ret.position.x + ret.size.x):
		perimetro.append(Vector2i(x, ret.position.y))
		perimetro.append(Vector2i(x, ret.position.y + ret.size.y - 1))
	for y in range(ret.position.y + 1, ret.position.y + ret.size.y - 1):
		perimetro.append(Vector2i(ret.position.x, y))
		perimetro.append(Vector2i(ret.position.x + ret.size.x - 1, y))
	perimetro.shuffle()
	for caminho in tipos.get(zona, []):
		if _enemies_alive >= 10:
			return
		var alvo := Vector2i(-1, -1)
		var achou := false
		for candidata in perimetro:
			var c := candidata as Vector2i
			if _celula_livre_para_residente(c):
				alvo = c
				achou = true
				break
		if not achou:
			for _tentativa in range(10):
				var c2 := Vector2i(randi_range(ret.position.x, ret.position.x + ret.size.x - 1),
					randi_range(ret.position.y, ret.position.y + ret.size.y - 1))
				if _celula_livre_para_residente(c2):
					alvo = c2
					achou = true
					break
		if not achou:
			continue ## sem célula longe na zona: esse morador não vem
		var e := _spawn_enemy(load(str(caminho)))
		e.global_position = Vector2((float(alvo.x) + 0.5) * 64.0, (float(alvo.y) + 0.5) * 64.0)
		e.modulate = Color(1, 1, 1, 0)
		var tw := create_tween()
		tw.tween_property(e, "modulate:a", 1.0, 0.45)
		_beat_primeiro_encontro(str(caminho))


## Primeiro encontro com o arquétipo: o Vale nomeia o bicho e o
## jeito de lidar, uma vez por save (a versão da exploração dos
## beats de onda da Travessia).
func _beat_primeiro_encontro(caminho: String) -> void:
	var save := get_node_or_null("/root/SaveSystem")
	if save == null:
		return
	if caminho == SPITTER_DATA and not bool(save.call("has_flag", "dia_cidade_cuspidor")):
		_beat_historia("Vale: Cuspidor. A barriga dele é o tanque — fica atrás de qualquer coisa.",
			"dia_cidade_cuspidor", "")
	elif caminho == RUNNER_DATA and not bool(save.call("has_flag", "dia_cidade_rapidos")):
		_beat_historia("Vale: Rápido vindo aí. Ele cansa — deixa ele errar o caminho.",
			"dia_cidade_rapidos", "")
	elif caminho == AGENTE_DATA and not bool(save.call("has_flag", "dia_cidade_agente")):
		_beat_historia("Vale: Agente do registro. Com o crachá do Turno 3 no peito ele baixa a arma. Sem ele, atira.",
			"dia_cidade_agente", "")


## Célula de residente: sem parede e longe do jogador (260px ≈ fora do
## susto imediato; com o fade-in ele já nasce entrando, não surgindo).
func _celula_livre_para_residente(celula: Vector2i) -> bool:
	if celula.x < 0 or celula.y < 0 or celula.x >= 30 or celula.y >= 20:
		return false
	if walls.get_cell_source_id(celula) == 1:
		return false
	var centro := Vector2((float(celula.x) + 0.5) * 64.0, (float(celula.y) + 0.5) * 64.0)
	return centro.distance_to(player.global_position) >= 260.0


## Interação com NPC (tecla E perto): fala na caixa com retrato; a primeira
## conversa do Nivaldo avança a missão da cancela no TAB.
func _interagir_npc(npc: Node2D) -> bool:
	if npc == null or not is_instance_valid(npc) \
			or player.global_position.distance_to(npc.global_position) > 56.0:
		return false
	var linhas: Array = []
	match npc.name:
		"Nivaldo":
			linhas = ["Portão elétrico, chefe. Bateria e o crachá do Turno 3 — sem os dois, nem reza abre.",
				"Sucata eu troco por calibre grosso. Três por doze, sem choro."]
		"Célia":
			linhas = ["Se tá vivo, deita. Essa maca é minha desde antes do céu cair.",
				"Curativo custa 2 de sucata. Não é preço — é material contado."]
		"Zuleica":
			linhas = ["Ouve. O mundo ainda fala, só fala baixo.",
				"Quando eu ligar o que falta, você ouve os outros campos também."]
		_:
			return false
	hud.falar_como(npc.name, linhas)
	return true


func _npc_mais_perto() -> Node2D:
	var melhor: Node2D = null
	var melhor_d := 56.0
	for nome in ["Nivaldo", "Célia", "Zuleica"]:
		var n := get_node_or_null(nome) as Node2D
		if n != null and is_instance_valid(n):
			var d := player.global_position.distance_to(n.global_position)
			if d < melhor_d:
				melhor_d = d
				melhor = n
	return melhor


## Beat de história no mundo: fala curta de rádio no lugar onde acontece
## + entrada de diário uma única vez (flag no save).
func _beat_historia(texto: String, flag: String, diario: String) -> void:
	hud.radio_line(texto)
	_registrar_diario(flag, diario)
	_atualizar_missoes()


func _registrar_diario(flag: String, texto: String) -> void:
	var save := get_node_or_null("/root/SaveSystem")
	if save != null and not bool(save.call("has_flag", flag)):
		save.call("add_flag", flag) ## flag grava mesmo sem texto de diário
		if texto != "":
			save.call("add_diary", texto)


## Mensageiro do batalhão do norte (só Travessia): acompanha o jogador e
## morre por fogo inimigo. Se a flag já está no save, ele nem vem — a
## perda é permanente e o retry não a desfaz.
func _spawn_protegido_travessia() -> void:
	var run := get_node_or_null("/root/RunState")
	if run == null or not bool(run.call("eh_travessia")):
		return
	var save := get_node_or_null("/root/SaveSystem")
	if save != null and bool(save.call("has_flag", FLAG_MENSAGEIRO)):
		hud.toast("O mensageiro não voltou desta travessia")
		return
	var npc := CharacterBody2D.new()
	npc.set_script(load("res://scripts/objects/npc.gd"))
	npc.collision_layer = 2
	npc.collision_mask = 1
	var spr := Sprite2D.new()
	spr.name = "Body"
	spr.texture = load("res://assets/sprites/player/manBrown_stand.png")
	spr.scale = Vector2(0.9, 0.9)
	npc.add_child(spr)
	var forma := CollisionShape2D.new()
	forma.name = "CollisionShape2D"
	var circ := CircleShape2D.new()
	circ.radius = 16.0
	forma.shape = circ
	npc.add_child(forma)
	var rot := Label.new()
	rot.text = "Mensageiro"
	rot.position = Vector2(-40, -36)
	rot.add_theme_font_size_override("font_size", 11)
	rot.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	npc.add_child(rot)
	add_child(npc)
	npc.global_position = player.global_position + Vector2(60, 0)
	npc.set("ancora", player)
	npc.set("health", 40.0)
	npc.add_to_group("objective_target")
	npc.died.connect(_ao_protegido_morrer)
	_protegido = npc


func _ao_protegido_morrer(_npc: Node) -> void:
	_protegido.remove_from_group("objective_target")
	_protegido = null
	var save := get_node_or_null("/root/SaveSystem")
	if save != null:
		save.call("add_flag", FLAG_MENSAGEIRO)
	hud.radio_line("Vale: O mensageiro caiu. Sem volta, Luiz. Segue.")
	hud.toast("Mensageiro morto — perda permanente")


func _start_wave(index: int) -> void:
	wave_index = index
	var def: Dictionary = WAVES[index]
	_wave_total = int(def["grunt"]) + int(def["spitter"]) \
		+ int(def.get("runner", 0)) + int(def.get("agente", 0))
	hud.set_wave_progress(0.0)
	_audio("play_sfx", "waveStart")
	hud.set_wave("ONDA %d/%d" % [index + 1, WAVES.size()])
	hud.set_objective("Limpe a onda — cobertura segura tiro: use os caixotes")
	# Orçamento da onda: fila embaralhada; lote inicial já nasce e o resto
	# entra em gotejamento (sem despejar o mapa inteiro de uma vez).
	_fila_spawn.clear()
	for i in range(int(def["grunt"])):
		_fila_spawn.append(GRUNT_DATA)
	for i in range(int(def["spitter"])):
		_fila_spawn.append(SPITTER_DATA)
	for i in range(int(def.get("runner", 0))):
		_fila_spawn.append(RUNNER_DATA)
	for i in range(int(def.get("agente", 0))):
		_fila_spawn.append(AGENTE_DATA)
	# Simetria quebrada (Travessia): o Vigia volta como tropa de choque.
	var run_tw := get_node_or_null("/root/RunState")
	if index == 2 and run_tw != null and bool(run_tw.call("eh_travessia")):
		_fila_spawn.append("vigia_elite")
		_wave_total += 1
	_fila_spawn.shuffle()
	_spawn_timer = 0.0
	for i in range(mini(4, _fila_spawn.size())):
		_spawn_da_fila(str(_fila_spawn.pop_front()))
	# O inimigo novo entra pela voz de quem já viu o pátio.
	if index == 1:
		_beat_historia("Vale: Cuspidor no pátio. Cobertura segura o cuspe.",
			"dia_cidade_cuspidor", "")
	elif index == 2:
		_beat_historia("Vale: Tão vindo os rápidos. Não deixa fechar o cerco.",
			"dia_cidade_rapidos", "")


func _spawn_da_fila(caminho: String) -> Node2D:
	if caminho == "vigia_elite":
		return _spawn_vigia_elite()
	return _spawn_enemy(load(caminho))


## O chefe da fase 1 volta como elite comum na onda 3 da Travessia:
## menor, com HP de tropa — chefe que a travessia cobra duas vezes.
func _spawn_vigia_elite() -> Node2D:
	var e := _spawn_enemy(load(VIGIA_DATA))
	var corpo := e.get_node_or_null("Body") as Sprite2D
	if corpo != null:
		corpo.scale *= 0.55
	e.set("health", 90.0)
	hud.toast("O Vigia voltou como tropa de choque")
	return e


## Gotejamento da onda: um inimigo a cada 0,85s até a fila esvaziar
## (teto de 12 vivos — o resto espera a vez, como orçamento).
func _tick_spawn_travessia(delta: float) -> void:
	if _fila_spawn.is_empty():
		return
	_spawn_timer -= delta
	if _spawn_timer > 0.0 or _enemies_alive >= 12:
		return
	# Ruído manda no ritmo: quieto espaça, barulho chama (surge imediato).
	_spawn_timer = lerpf(1.35, 0.35, _ruido)
	_spawn_da_fila(str(_fila_spawn.pop_front()))
	if _ruido >= 0.99 and not _fila_spawn.is_empty() and _enemies_alive < 12 \
			and _surge_left <= 0.0:
		_ruido = 0.55
		_surge_left = 4.0
		_spawn_da_fila(str(_fila_spawn.pop_front()))
		hud.toast("O barulho chamou eles")


func _spawn_enemy(data: EnemyData) -> Node2D:
	var e: Node2D = ENEMY_SCENE.instantiate()
	e.set("data", data)
	e.set("dmg_scale", _dyn_mult)
	e.set("speed_scale", _dyn_mult)
	e.global_position = _farthest_spawn()
	add_child(e)
	_enemies_alive += 1
	e.connect("died", _on_enemy_died)
	return e


## Crachá roubado no chão onde o agente caiu.
func _spawn_cracha(pos: Vector2) -> void:
	var p: Node2D = load(CRACHA_PICKUP_SCRIPT).new()
	p.global_position = pos
	add_child(p)
	p.coletado.connect(_ao_coletar_cracha)


func _ao_coletar_cracha(_pickup: Node2D) -> void:
	player.receber_cracha(25.0)
	_registrar_diario("dia_cracha_roubado",
		"Peguei o crachá de um deles. Com ele no peito, os registrados baixam a arma.")
	_audio("play_sfx", "piece")
	hud.toast("Crachá roubado — registrados param por 25s")
	var save_c := get_node_or_null("/root/SaveSystem")
	if save_c != null and not bool(save_c.call("has_flag", "dia_cracha_contexto")):
		save_c.call("add_flag", "dia_cracha_contexto")
		hud.radio_line("Vale: Crachá de agente. Quem aceitou o registro obedece quem carrega um. Os recusados nem ligam.")
	else:
		hud.radio_line("Vale: Crachá na mão. Eles baixam a arma — aproveita.")


func _spawn_boss() -> void:
	_audio("play_music", "boss")
	var boss: Node2D = BOSS_SCENE.instantiate()
	boss.set("data", load(VIGIA_DATA))
	boss.set("dmg_scale", _dyn_mult)
	boss.set("speed_scale", _dyn_mult)
	boss.global_position = boss_marker.global_position
	add_child(boss)
	_boss_alive = true
	_enemies_alive += 1
	boss.connect("died", _on_enemy_died)
	boss.connect("telegraphed", func(texto: String) -> void: hud.set_boss(texto))
	_beat_historia("Vale: O Vigia subiu na marquise. Sai da linha dele.",
		"dia_cidade_vigia", "")
	hud.set_boss("VIGIA — observe o aviso e saia da linha da investida")
	hud.set_objective("Derrube o VIGIA")


## Debug/teste: forca o chefe sem jogar as 3 ondas.
func debug_spawn_boss() -> void:
	_spawn_boss()


func _farthest_spawn() -> Vector2:
	# Longe do jogador, mas sorteado entre os pontos distantes: o campo
	# não nasce sempre do mesmo canto do mapa.
	var distantes: Array = []
	var melhor: Marker2D = null
	var maior := -1.0
	for filho in spawns.get_children():
		var m := filho as Marker2D
		if m == null:
			continue
		var d := m.global_position.distance_to(player.global_position)
		if d > 480.0:
			distantes.append(m.global_position)
		if d > maior:
			maior = d
			melhor = m
	if not distantes.is_empty():
		return distantes[randi() % distantes.size()]
	return melhor.global_position if melhor != null else player.global_position + Vector2(600, 0)


func _somar_score(n: int, foi_chefe: bool = false) -> void:
	var run := get_node_or_null("/root/RunState")
	if run != null and n != 0:
		run.set("score", int(run.get("score")) + n)
		hud.set_score(int(run.get("score")))
		hud.set_xp(int(run.get("score")))
		hud.registrar_abate()
		var save_node := get_node_or_null("/root/SaveSystem")
		if save_node != null:
			save_node.call("set_best_score", int(run.get("score")))
		var ach := get_node_or_null("/root/Achievements")
		if ach != null:
			ach.call("registrar_abate", n, foi_chefe)


func _on_enemy_died(enemy: Node) -> void:
	if _ending:
		return
	_enemies_alive = max(0, _enemies_alive - 1)
	coins += 3
	hud.set_coins(coins)
	if enemy != null and enemy.is_in_group("boss"):
		_audio("play_sfx", "bossDeath")
		_somar_score(500, true)
		player.controller.add_reserve("explosiva", 2)
		_boss_alive = false
		_win_slice()
		return
	_audio("play_sfx", "abate")
	_somar_score(10)
	# Agente registrado morto derruba o crachá: recolher = disfarce.
	var dados_morto := enemy.get("data") as EnemyData if enemy != null else null
	if dados_morto != null:
		# O seu lado do número (V3): a MegaCorp conta 4.112; o jogo conta você.
		var save_k := get_node_or_null("/root/SaveSystem")
		if save_k != null:
			save_k.call("add_counter", "registrados" if dados_morto.registrado else "recusados", 1)
			if randf() < 0.25:
				save_k.call("add_counter", "sucata", 1)
	if dados_morto != null and dados_morto.registrado:
		_spawn_cracha((enemy as Node2D).global_position)
	# Munição do calibre do morto, direto pra reserva (sem item no chão).
	if randf() < 0.35:
		var fam := player.controller.familia_do_inimigo(dados_morto)
		var qtd := 12 if fam == "leve" else 4 if fam == "grossa" else 6
		player.controller.add_reserve(fam, qtd)
	if state == "wave" and _enemies_alive <= 0 and not _boss_alive \
			and _fila_spawn.is_empty():
		if wave_index + 1 < WAVES.size():
			state = "wave"
			hud.set_wave("ONDA LIMPA — respire")
			hud.toast("Onda %d limpa" % (wave_index + 1))
			await get_tree().create_timer(BREATH_SECONDS).timeout
			if state == "wave" and _enemies_alive <= 0:
				_start_wave(wave_index + 1)
		else:
			state = "boss"
			_spawn_boss()


func _win_slice() -> void:
	_registrar_diario("dia_cidade_vigia_caiu", "O Vigia caiu no pátio do quartel.")
	_ending = true
	state = "shop"
	var save_node := get_node_or_null("/root/SaveSystem")
	if save_node != null:
		save_node.call("record_phase_cleared", "cidade")
	var ach_f := get_node_or_null("/root/Achievements")
	if ach_f != null:
		ach_f.call("registrar_fase", "cidade", _eh_hardcore())
	# A fase fecha na queda do chefe: o resto do campo cai junto.
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	_enemies_alive = 0
	hud.set_boss("")
	var save_w := get_node_or_null("/root/SaveSystem")
	if save_w != null:
		save_w.call("add_flag", "cracha_vigia")
	if not _eh_hardcore():
		# Beat pós-Vigia na legenda de rádio antes da loja abrir (sem pausar
		# a árvore: timer com callback guardado sobrevive à troca de cena).
		hud.radio_line("Vale: O Vigia caiu. Abre com o ferragista — ele cobra em moeda do mundo novo.")
		get_tree().create_timer(2.6).timeout.connect(_abrir_loja_apos_beat)
		return
	# HARDCORE: sem loja — o portão norte é a saída, com ou sem bateria.
	state = "wave"
	hud.set_objective("VIGIA abatido — o portão norte é a saída")
	_tentar_abrir_portao()
	return


func _abrir_loja_apos_beat() -> void:
	if not is_inside_tree():
		return
	_tentar_abrir_portao()
	hud.set_objective("VIGIA abatido — a loja abre")
	_audio("play_music", "shop")
	hud.show_shop(true)


func _audio(metodo: String, arg: String) -> void:
	var audio := get_node_or_null("/root/AudioDirector")
	if audio != null:
		audio.call(metodo, arg)


func _modo_run() -> String:
	var run := get_node_or_null("/root/RunState")
	return str(run.get("mode")) if run != null else "campaign"


## COMPETITIVO (bots.ts): mantem ate 3 bots no campo; bot morto paga
## moedas e NAO conta como inimigo de onda (o chefe continua o gate).
func _manter_bots(delta: float) -> void:
	if _modo_run() != "competitive":
		return
	if state == "intro" or state == "shop" or state == "done" or state == "gameover":
		return
	_bot_timer += delta
	if _bot_timer < _bot_next_in:
		return
	if get_tree().get_nodes_in_group("bots").size() >= 3:
		return
	_bot_timer = 0.0
	_bot_next_in = randf_range(2.0, 4.0)
	var bot: Node2D = ENEMY_SCENE.instantiate()
	bot.set("data", load(BOT_PATHS[randi() % BOT_PATHS.size()]))
	bot.set("dmg_scale", _dyn_mult)
	bot.set("speed_scale", _dyn_mult)
	bot.global_position = _farthest_spawn()
	add_child(bot)
	bot.add_to_group("bots")
	bot.connect("died", _on_bot_died.bind(bot))


func _on_bot_died(_enemy: Node, bot: Node) -> void:
	var dados: EnemyData = bot.get("data")
	coins += int(BOT_COINS.get(dados.display_name, 8)) if dados != null else 0
	hud.set_coins(coins)
	_somar_score(int(BOT_SCORE.get(dados.display_name, 50)) if dados != null else 0)
	_audio("play_sfx", "bossDeath")


## LOCAL 2P: P2 nasce a 70px do P1 (nascerP2 do TS), sem camera propria.
func _spawn_p2() -> void:
	if _modo_run() != "local":
		return
	_player2 = PLAYER_SCENE.instantiate()
	_player2.set("is_p2", true)
	add_child(_player2)
	_player2.global_position = player.global_position + Vector2(-70, -35)
	_player2.add_to_group("player2")
	var cam := _player2.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.enabled = false
	_player2.died.connect(_on_p2_died)
	_player2.set_physics_process(false)


func _on_p2_died() -> void:
	hud.set_objective("P2 caiu — P1 vence o duelo")
	_audio("play_sfx", "abate")


func _eh_hardcore() -> bool:
	var run := get_node_or_null("/root/RunState")
	return run != null and str(run.get("mode")) == "hardcore"


const UPGRADE_PRICES := {"damage": 80, "speed": 60, "hp": 70, "shield": 90}
const PIECE_PRICES := {"mira": 100, "mola": 80, "cabo": 90}
const PERKS: Array = [
	{"nome": "Mira da tropa", "desc": "Dano +10%", "kind": "damage", "preco": 60},
	{"nome": "Colete reforçado", "desc": "Vida máxima +20", "kind": "hp", "preco": 70},
	{"nome": "Botas de campanha", "desc": "Velocidade +5%", "kind": "speed", "preco": 60},
	{"nome": "Placa de escudo", "desc": "Escudo +1 carga", "kind": "shield", "preco": 90},
	{"nome": "Mira da tropa II", "desc": "Dano +10%", "kind": "damage", "preco": 90},
	{"nome": "Fôlego de trincheira", "desc": "Velocidade +5%", "kind": "speed", "preco": 90},
]
const SKINS: Array = [
	{"nome": "Padrão", "preco": 0, "tinta": Color.WHITE},
	{"nome": "Deserto", "preco": 200, "tinta": Color(1.15, 0.95, 0.8)},
	{"nome": "Noturna", "preco": 350, "tinta": Color(0.8, 0.9, 1.2)},
]
## Lembranças (Travessia): objeto da história vira item equipável com
## efeito passivo. O efeito se recompõe em Player.apply_run_upgrades a
## partir do save — aqui só posse/equipamento/slots (máx. 3).
const LEMBRANCAS: Array = [
	{"id": "cracha_arthur", "nome": "Crachá do Arthur",
		"desc": "dano +8% — o Arthur aceitou o implante e virou agente",
		"preco": 150, "icone": "res://assets/sprites/ui/coinGold.png"},
	{"id": "radio_vale", "nome": "Rádio do Vale",
		"desc": "recarga 12% mais rápida — a voz dela guia a sintonia",
		"preco": 150, "icone": "res://assets/sprites/player/soldier1_hold.png"},
]
const LEMBRANCA_SLOTS := 3


## Loja: upgrade permanente da run (RunState.up_*), aplicado no player.
## Estoque da visita: 3 armas sorteadas entre as não possuídas (seed da
## fase + tamanho da posse) — a prateleira enxuta do TS, não as 13 juntas.
func _itens_loja_armas() -> Array:
	var save := get_node_or_null("/root/SaveSystem")
	var possui: Array = save.call("owned_weapons") if save != null else [0]
	var candidatas: Array = []
	for i in range(Player.SLICE_WEAPONS.size()):
		# Preço zero é arma de história (Destruidor): não entra na prateleira.
		if not possui.has(i) and (load(Player.SLICE_WEAPONS[i]) as WeaponData).price > 0:
			candidatas.append(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("cidade") * 31 + possui.size() * 97
	for i in range(candidatas.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var troca: Variant = candidatas[i]
		candidatas[i] = candidatas[j]
		candidatas[j] = troca
	var escolhidas := candidatas.slice(0, mini(3, candidatas.size()))
	escolhidas.sort()
	var itens: Array = []
	for i in escolhidas:
		var w: WeaponData = load(Player.SLICE_WEAPONS[int(i)])
		itens.append({"index": int(i), "nome": w.weapon_name, "preco": w.price,
			"owned": false, "tinta": w.projectile_tint,
			"dano": int(round(w.damage * player.controller.class_damage_mult)),
			"cad": w.shoot_rate, "pente": player.controller.effective_magazine(w)})
	return itens


func _proximo_perk_item() -> Dictionary:
	var run := get_node_or_null("/root/RunState")
	var nivel := int(run.get("perk_level")) if run != null else 0
	if nivel >= PERKS.size():
		return {}
	var def: Dictionary = PERKS[nivel]
	return {"nome": "BuyPerk", "titulo": str(def["nome"]), "desc": str(def["desc"]),
		"preco": str(int(def["preco"]) + nivel * 10),
		"icone": "res://assets/sprites/ui/coinGold.png", "kind": "perk",
		"nivel": "degrau %d/%d" % [nivel + 1, PERKS.size()]}


## Sinergias anunciadas uma vez por run (dano+velocidade, peças, tanque).
func _verificar_combos() -> void:
	var run := get_node_or_null("/root/RunState")
	var save := get_node_or_null("/root/SaveSystem")
	if run == null:
		return
	var mostrados: Array = run.get("combo_shown")
	var pecas: Array = save.call("pieces_owned") if save != null else []
	var candidatas: Array = []
	if int(run.get("up_damage")) >= 2 and int(run.get("up_speed")) >= 2:
		candidatas.append(["sinergia", "SINERGIA: dano + velocidade"])
	if pecas.has("mira") and pecas.has("mola"):
		candidatas.append(["montada", "ARMA MONTADA: mira + mola"])
	if pecas.has("cabo") and int(run.get("up_shield")) >= 1:
		candidatas.append(["tanque", "TANQUE: cabo + escudo"])
	for par in candidatas:
		if not mostrados.has(par[0]):
			mostrados.append(par[0])
			run.set("combo_shown", mostrados)
			hud.toast(str(par[1]))


func _itens_loja_skins() -> Array:
	var save := get_node_or_null("/root/SaveSystem")
	var possui: Array = save.call("owned_skins") if save != null else [0]
	var atual := int(save.call("skin_idx")) if save != null else 0
	var itens: Array = []
	for i in range(SKINS.size()):
		itens.append({"index": i, "nome": String(SKINS[i]["nome"]),
			"preco": int(SKINS[i]["preco"]), "tinta": SKINS[i]["tinta"],
			"owned": possui.has(i), "equipada": i == atual})
	return itens


## Skin pedida (pausa cicla só possuídas; loja compra as demais).
func _ao_pedir_skin(idx: int) -> void:
	if idx < 0 or idx >= SKINS.size():
		return
	var save := get_node_or_null("/root/SaveSystem")
	if save == null:
		return
	var possui: Array = save.call("owned_skins")
	if not possui.has(idx):
		var preco := int(SKINS[idx]["preco"])
		if state != "shop" or coins < preco:
			_audio("play_sfx", "error")
			return
		coins -= preco
		hud.set_coins(coins)
		_audio("play_sfx", "buy")
		possui.append(idx)
		possui.sort()
		save.call("set_owned_skins", possui)
	player.apply_skin(idx)
	hud.refresh_detalhe()


func _lembranca_def(id: String) -> Dictionary:
	for d in LEMBRANCAS:
		if str((d as Dictionary)["id"]) == id:
			return d
	return {}


func _itens_loja_lembrancas() -> Array:
	var save := get_node_or_null("/root/SaveSystem")
	var possui: Array = save.call("lembrancas_owned") if save != null else []
	var equip: Array = save.call("lembrancas_equipped") if save != null else []
	var itens: Array = []
	for d in LEMBRANCAS:
		var def := d as Dictionary
		var id := str(def["id"])
		itens.append({"id": id, "nome": str(def["nome"]), "desc": str(def["desc"]),
			"preco": int(def["preco"]), "icone": str(def["icone"]),
			"owned": possui.has(id), "equipada": equip.has(id)})
	return itens


## Clique na loja: sem posse compra e equipa; com posse alterna o
## equipamento (slots limitados). Equipar o rádio dispara a memória.
func alternar_lembranca(id: String) -> void:
	if state != "shop" or _eh_hardcore():
		return
	var def := _lembranca_def(id)
	var save := get_node_or_null("/root/SaveSystem")
	if def.is_empty() or save == null:
		return
	var possui: Array = save.call("lembrancas_owned")
	var equip: Array = save.call("lembrancas_equipped")
	if not possui.has(id):
		var preco := int(def["preco"])
		if coins < preco or equip.size() >= LEMBRANCA_SLOTS:
			_audio("play_sfx", "error")
			return
		coins -= preco
		hud.set_coins(coins)
		_audio("play_sfx", "buy")
		possui.append(id)
		save.call("set_lembrancas_owned", possui)
		equip.append(id)
	else:
		if equip.has(id):
			equip.erase(id)
		elif equip.size() < LEMBRANCA_SLOTS:
			equip.append(id)
		else:
			_audio("play_sfx", "error")
			return
	save.call("set_lembrancas_equipped", equip)
	player.apply_run_upgrades()
	hud.set_shop_lembrancas(_itens_loja_lembrancas())
	hud.refresh_detalhe()
	if equip.has(id):
		_audio("play_sfx", "piece")
		if id == "radio_vale":
			hud.radio_line("Vale: Alpha-1, segue vivo. O chiado some por um segundo.")


## Compra arma da loja: entra na posse persistida e ja equipa.
func buy_weapon(index: int) -> void:
	if state != "shop" or _eh_hardcore():
		return
	var save := get_node_or_null("/root/SaveSystem")
	if save == null:
		return
	var possui: Array = save.call("owned_weapons")
	if possui.has(index):
		_audio("play_sfx", "error")
		return
	var w: WeaponData = load(Player.SLICE_WEAPONS[index])
	if coins < w.price:
		_audio("play_sfx", "error")
		return
	coins -= w.price
	hud.set_coins(coins)
	_audio("play_sfx", "buy")
	possui.append(index)
	possui.sort()
	save.call("set_owned_weapons", possui)
	player.apply_owned_weapons(index)
	hud.set_shop_weapons(_itens_loja_armas())
	hud.refresh_detalhe()
	var ach := get_node_or_null("/root/Achievements")
	if ach != null:
		ach.call("registrar_compra")
	_verificar_combos()


## Compra o próximo degrau da escada de perks (efeito = up_* correspondente).
func buy_perk() -> void:
	if state != "shop" or _eh_hardcore():
		return
	var run := get_node_or_null("/root/RunState")
	if run == null:
		return
	var nivel := int(run.get("perk_level"))
	if nivel >= PERKS.size():
		return
	var def: Dictionary = PERKS[nivel]
	var preco := int(def["preco"]) + nivel * 10
	if coins < preco:
		_audio("play_sfx", "error")
		return
	coins -= preco
	hud.set_coins(coins)
	_audio("play_sfx", "buy")
	run.set("perk_level", nivel + 1)
	var chave := "up_" + str(def["kind"])
	run.set(chave, int(run.get(chave)) + 1)
	player.apply_run_upgrades()
	hud.set_health(player.health, player.max_health)
	hud.set_shop_perk(_proximo_perk_item())
	hud.refresh_detalhe()
	var ach := get_node_or_null("/root/Achievements")
	if ach != null:
		ach.call("registrar_compra")
	_verificar_combos()


func buy_upgrade(kind: String) -> void:
	if state != "shop" or _eh_hardcore():
		return
	if kind.begins_with("piece:"):
		var pid := kind.substr(6)
		var preco_p := int(PIECE_PRICES.get(pid, 0))
		var save_p := get_node_or_null("/root/SaveSystem")
		if save_p == null:
			return
		var pecas: Array = save_p.call("pieces_owned")
		if pecas.has(pid) or coins < preco_p:
			_audio("play_sfx", "error")
			return
		coins -= preco_p
		hud.set_coins(coins)
		_audio("play_sfx", "buy")
		pecas.append(pid)
		save_p.call("set_pieces_owned", pecas)
		player.apply_run_upgrades()
		hud.refresh_detalhe()
		var ach_p := get_node_or_null("/root/Achievements")
		if ach_p != null:
			ach_p.call("registrar_compra")
		_verificar_combos()
		return
	if not UPGRADE_PRICES.has(kind):
		return
	var preco := int(UPGRADE_PRICES[kind])
	if coins < preco:
		_audio("play_sfx", "error")
		return
	coins -= preco
	hud.set_coins(coins)
	_audio("play_sfx", "buy")
	var ach_u := get_node_or_null("/root/Achievements")
	if ach_u != null:
		ach_u.call("registrar_compra")
	_verificar_combos()
	var run := get_node_or_null("/root/RunState")
	if run != null:
		var chave := "up_" + kind
		run.set(chave, int(run.get(chave)) + 1)
	player.apply_run_upgrades()
	hud.set_health(player.health, player.max_health)


func buy_heal() -> void:
	if state != "shop" or _eh_hardcore():
		return
	if coins >= 50:
		coins -= 50
		hud.set_coins(coins)
		_audio("play_sfx", "buy")
		var run := get_node_or_null("/root/RunState")
		if run != null:
			run.set("medkits", int(run.get("medkits")) + 1)
			hud.set_medkits(int(run.get("medkits")))
		var ach := get_node_or_null("/root/Achievements")
		if ach != null:
			ach.call("registrar_compra")


func buy_refill() -> void:
	if state != "shop" or _eh_hardcore():
		return
	if coins >= 30:
		coins -= 30
		player.controller.refill_all()
		hud.set_coins(coins)


func _finish_slice() -> void:
	if state != "shop":
		return
	hud.show_shop(false)
	# Com o portão norte aberto, fechar a loja devolve o campo: quem
	# atravessa pra Rodovia é o portão, não o botão sair (V3).
	var save_f := get_node_or_null("/root/SaveSystem")
	if save_f != null and bool(save_f.call("has_flag", "portao_aberto")):
		state = "wave"
		hud.set_objective("O portão norte abriu — atravessa quando quiser")
		return
	state = "done"
	hud.set_end("Cidade em Ruinas fechada.")
	# Campanha: sair da loja encadeia a proxima fase (ou o menu, no fim).
	var run := get_node_or_null("/root/RunState")
	if run != null and get_tree().current_scene == self:
		run.set("coins", coins)
		run.call("advance_after_phase")


## Superfície sob os pés (som de passo por material, V3).
func superficie_em(pos: Vector2) -> String:
	var cel := _celula_de(pos)
	if PARQUE_RECT.has_point(cel):
		return "grama"
	for casa in CASAS:
		var ret := Rect2i(int(casa["x1"]), int(casa["y1"]),
			int(casa["x2"]) - int(casa["x1"]) + 1, int(casa["y2"]) - int(casa["y1"]) + 1)
		if ret.has_point(cel):
			return "madeira"
	if cel.y in [9, 10] or cel.x in [15, 16]:
		return "asfalto"
	return "azulejo"


func _on_player_died() -> void:
	if state == "gameover":
		return
	state = "gameover"
	var save_m := get_node_or_null("/root/SaveSystem")
	if save_m != null:
		save_m.call("backpack_clear") ## a mochila fica onde caiu
	_audio("play_sfx", "gameOver")
	if _modo_run() == "local":
		hud.set_end("P2 VENCE — ENTER volta ao menu.")
	else:
		hud.set_end("LUIZ CAIU — ENTER volta ao menu.")


func active_enemy_count() -> int:
	return _enemies_alive
