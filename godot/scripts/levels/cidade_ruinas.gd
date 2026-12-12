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
## Intro enxuta: o resto da história mora no mundo (beats de rádio por
## onda/chefe e entradas de diário — ver _beat_historia).
const INTRO_LINES: Array[String] = [
	"O quartel caiu de madrugada. Luiz acorda debaixo de uma viga, com o rádio chiando no bolso.",
	"Sete caras do esquadrão no pátio. Nenhum se mexe.",
	"Rádio: [ TRANSMISSÃO INTERCEPTADA — 12/03/2087 ]",
	"Vale: Alpha-1, aqui é Vale. Se você tá me ouvindo, você é o que sobrou.",
	"Luiz: Ouvi, comandante. Sete no meu pátio. Todos meus.",
	"Vale: O batalhão do norte ainda marca ponto no mapa. Atravessa o país, Luiz. É a única ordem que me resta.",
	"Luiz: E se não tiver ninguém lá?",
	"Vale: Aí você para. Me conta. Mas você vai. Vai por eles.",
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
var _protegido: Node2D = null ## mensageiro da Travessia (perda permanente)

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
	_montar_ruas_cidade()
	_montar_casas_e_parque()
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
	_show_line()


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
		"movel": Vector2i(18, 9), "movel_kind": "barrel", "loot_pos": Vector2i(20, 10),
		"loot": "energia",
		"beat": "Nivaldo: Portão elétrico, chefe. Sem bateria e sem o crachá do Turno 3, não abre nem com reza.",
		"flag": "dia_nivaldo", "diario": "O Nivaldo cuida da garagem. O portão norte é elétrico."},
	{"x1": 3, "y1": 2, "x2": 6, "y2": 5, "porta": Vector2i(5, 5),
		"movel": Vector2i(5, 4), "movel_kind": "crate", "loot_pos": Vector2i(4, 3),
		"loot": "medkit",
		"beat": "Vale: Tem um rádio aqui dentro. Morto. Como todos os outros.",
		"flag": "dia_casa_radio", "diario": "Um rádio morto na casa do fim da rua."},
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
		_spawn_prop_cidade(str(casa["movel_kind"]), casa["movel"])
		_spawn_loot_cidade(str(casa["loot"]), casa["loot_pos"])
	_spawn_corpo_tiago()
	_spawn_nivaldo()


## O mais novo do esquadrão, caído na rua do começo: corpo visível sempre,
## duas interações lado a lado — saquear (chave+balas, remorso sobe) ou
## enterrar (remorso desce). A escolha é o jogo em miniatura (V3).
func _spawn_corpo_tiago() -> void:
	var corpo := Node2D.new()
	corpo.name = "CorpoTiago"
	corpo.global_position = Vector2(12.5 * 64.0, 14.5 * 64.0)
	var spr := Sprite2D.new()
	spr.texture = load("res://assets/sprites/player/manBlue_stand.png")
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
	spr.texture = load("res://assets/sprites/player/survivor1_stand.png")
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


func _spawn_prop_cidade(kind: String, celula: Vector2i) -> void:
	var prop: Node2D = PROP_SCENE.instantiate()
	prop.name = "Prop_%s_%d_%d" % [kind, celula.x, celula.y]
	prop.set("kind", kind)
	prop.global_position = Vector2((float(celula.x) + 0.5) * 64.0, (float(celula.y) + 0.5) * 64.0)
	get_node("Props").add_child(prop)


func _spawn_loot_cidade(kind: String, celula: Vector2i, desloc := Vector2.ZERO) -> void:
	# Vasculhado fica vasculhado: o save guarda a flag por id e o cache
	# não renasce na próxima visita (persistência da V3, round-trip provado).
	var idp := "vasculhado_%s_%dx%d" % [kind, celula.x, celula.y]
	var save := get_node_or_null("/root/SaveSystem")
	if save != null and bool(save.call("has_flag", idp)):
		return
	var p: Node2D = load(LOOT_SCRIPT).new()
	p.set("id_persistente", idp)
	match kind:
		"medkit":
			p.set("tex_path", "res://assets/sprites/tiles/tile_129.png")
			p.set("tinta", Color(1.1, 0.85, 0.75))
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
	p.coletado.connect(_ao_coletar_loot.bind(kind))


func _ao_coletar_loot(pickup: Node2D, kind: String) -> void:
	var save := get_node_or_null("/root/SaveSystem")
	# Escolha é uma só: saqueado ou enterrado, o outro caminho fecha.
	if kind.begins_with("tiago_") and save != null:
		var ja_saque := bool(save.call("has_flag", "dia_tiago_saque"))
		var ja_enterro := bool(save.call("has_flag", "dia_tiago_enterro"))
		if (kind == "tiago_saque" and ja_enterro) or (kind == "tiago_enterro" and ja_saque):
			hud.toast("O Tiago já teve o que você escolheu pra ele")
			return
	var idp := str(pickup.get("id_persistente"))
	if save != null and idp != "":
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
		"medkit":
			var run := get_node_or_null("/root/RunState")
			if run != null:
				run.set("medkits", int(run.get("medkits")) + 1)
				hud.set_medkits(int(run.get("medkits")))
			hud.toast("Medkit +1 — tecla H usa")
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
	var nomes := ["Reagrupar", "O mais novo", "A cancela", "Turno 3"]
	var itens: Array = []
	for i in range(nomes.size()):
		var estado := "feita" if i < atual else "atual" if i == atual else "futura"
		itens.append({"nome": nomes[i], "estado": estado})
	return itens


func _atualizar_missoes() -> void:
	hud.set_missoes(_missoes_cidade())


## Primeira entrada num lugar dispara o beat dele (uma vez por save).
func _checar_zonas_historia(celula: Vector2i) -> void:
	var save := get_node_or_null("/root/SaveSystem")
	if save == null:
		return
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
	_ruido = maxf(0.0, _ruido - delta * 0.12)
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
	state = "wave"
	player.set_physics_process(true)
	if _player2 != null:
		_player2.set_physics_process(true)
	_spawn_protegido_travessia()
	_beat_historia("Vale: O pátio tá cheio deles. Não para de andar.",
		"dia_cidade_patio", "O pátio do quartel. Sete caras, nenhum se mexe.")
	_start_wave(0)


## Beat de história no mundo: fala curta de rádio no lugar onde acontece
## + entrada de diário uma única vez (flag no save).
func _beat_historia(texto: String, flag: String, diario: String) -> void:
	hud.radio_line(texto)
	_registrar_diario(flag, diario)
	_atualizar_missoes()


func _registrar_diario(flag: String, texto: String) -> void:
	if texto == "":
		return
	var save := get_node_or_null("/root/SaveSystem")
	if save != null and not bool(save.call("has_flag", flag)):
		save.call("add_flag", flag)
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
	if _ruido >= 0.99 and not _fila_spawn.is_empty() and _enemies_alive < 12:
		_ruido = 0.55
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
	if not _eh_hardcore():
		# Beat pós-Vigia na legenda de rádio antes da loja abrir (sem pausar
		# a árvore: timer com callback guardado sobrevive à troca de cena).
		hud.radio_line("Vale: O Vigia caiu. Abre com o ferragista — ele cobra em moeda do mundo novo.")
		get_tree().create_timer(2.6).timeout.connect(_abrir_loja_apos_beat)
		return
	if _eh_hardcore():
		# HARDCORE: sem loja — a campanha avanca direto apos o chefe.
		state = "done"
		hud.set_objective("VIGIA abatido — sem loja no HARDCORE")
		var run_hc := get_node_or_null("/root/RunState")
		if run_hc != null and get_tree().current_scene == self:
			run_hc.set("coins", coins)
			run_hc.call("advance_after_phase")
		return


func _abrir_loja_apos_beat() -> void:
	if not is_inside_tree():
		return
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
	state = "done"
	hud.show_shop(false)
	hud.set_end("Cidade em Ruinas fechada.")
	# Campanha: sair da loja encadeia a proxima fase (ou o menu, no fim).
	var run := get_node_or_null("/root/RunState")
	if run != null and get_tree().current_scene == self:
		run.set("coins", coins)
		run.call("advance_after_phase")


func _on_player_died() -> void:
	if state == "gameover":
		return
	state = "gameover"
	_audio("play_sfx", "gameOver")
	if _modo_run() == "local":
		hud.set_end("P2 VENCE — ENTER volta ao menu.")
	else:
		hud.set_end("LUIZ CAIU — ENTER volta ao menu.")


func active_enemy_count() -> int:
	return _enemies_alive
