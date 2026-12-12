class_name PhaseLevel
extends Node2D
## Diretor de fase generico (parity): le PhaseData e roda qualquer uma
## das 16 fases — ondas do pool, um dos 6 objetivos, fila de chefes e a
## loja pos-chefe. A Cidade em Ruinas mantem cena/script proprios
## (slice aprovada); as outras 15 usam esta classe.
##
## Objetivos: clear (ondas → chefe) · survive (timer → chefe) ·
## destroy (ninhos) · protect (foguete/rocket, derrota se cair) ·
## reach (zona) · collect (combustivel por canal de proximidade).

const ENEMY_SCENE: PackedScene = preload("res://scenes/enemies/enemy.tscn")
const BOSS_SCENE: PackedScene = preload("res://scenes/bosses/boss.tscn")
const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const BOT_PATHS: Array[String] = [
	"res://data/bots/bot_easy.tres",
	"res://data/bots/bot_medium.tres",
	"res://data/bots/bot_hard.tres",
]
const BOT_COINS := {"bot_easy": 8, "bot_medium": 15, "bot_hard": 25}
const BOT_SCORE := {"bot_easy": 50, "bot_medium": 100, "bot_hard": 200} ## bots.ts

@export var phase: PhaseData
@export var breath_seconds: float = 2.5
@export var hazard_cells: Array[Vector2i] = []

var state: String = "intro" ## intro|combat|boss|shop|done|gameover
var coins: int = 0
var wave_index: int = -1

var _flow: FlowField
var _player_cell := Vector2i(-1, -1)
var _enemies_alive: int = 0
var _boss_queue: Array = []
var _boss_alive: bool = false
var _ending: bool = false
var _objective_done: bool = false
var _survive_left: float = 0.0
var _nests_left: int = 0
var _fuels_left: int = 0
var _channel_target: Node2D = null
var _channel_left: float = 0.0
var _player2: Node2D = null ## LOCAL 2P: P2 das setas (spawn ao lado do P1)
var _bot_timer: float = 0.0 ## COMPETITIVO: relogio do proximo bot (tempo, nao frame)
var _bot_next_in: float = 2.0
var _intro_lines: Array = [] ## falas de abertura (IntroLines, do story.ts)
var _intro_idx: int = 0
var _evento_intro_key: String = "" ## evento emendado na intro (medico/julio)
var _evento_linhas: Array = []
var _evento_idx: int = 0
var _evento_ativo: bool = false
var _evento_auto: float = 0.0
var _evento_congelar: bool = false
var _evento_ao_fim: Callable = Callable()
var _npc: Node2D = null
var _npc_nome: String = ""
var _combat_time: float = 0.0 ## tutorial contextual + dificuldade dinâmica
var _dyn_mult: float = 1.0
var _dyn_timer: float = 0.0
var _dyn_last_hp: float = 100.0
var _wave_total: int = 0 ## inimigos da onda atual (barra de progresso)
var _hud_timer: float = 0.0 ## throttle do minimapa/barra do chefe (0,25s)
var _minimap_walls: Array = [] ## celulas de parede do TileMapLayer
var _queda_left: float = 45.0 ## relogio da queda da ponte (M3 do TS)
var _queda_avisada: bool = false
var _shake_left: float = 0.0

@onready var walls: TileMapLayer = $Walls
@onready var player: Player = $Player
@onready var spawns: Node2D = $Spawns
@onready var boss_marker: Marker2D = $BossMarker
@onready var reach_zone: Marker2D = $ReachZone
@onready var hud: SliceHud = $HUD


func _sync_run_index() -> void:
	var run := get_node_or_null("/root/RunState")
	if run != null and phase != null:
		run.set("phase_index", int(run.call("index_of_map_key", phase.map_key)))


func _ready() -> void:
	add_to_group("level")
	var save_moch_p := get_node_or_null("/root/SaveSystem")
	if save_moch_p != null:
		save_moch_p.call("backpack_clear") ## entre fases você reempacota a mochila
	_sync_run_index()
	_montar_casa_floresta()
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
	# Fúria da Fábrica desbloqueia na morte do Rogério (gate de história).
	hud.heal_requested.connect(buy_heal)
	hud.refill_requested.connect(buy_refill)
	hud.shop_left.connect(_finish_phase)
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
	hud.set_phase_name(phase.phase_name)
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
	_setup_objective()
	player.set_physics_process(false)
	_spawn_p2()
	_intro_lines = (IntroLines.LINES.get(phase.map_key, []) as Array).duplicate()
	if _intro_lines.is_empty():
		_intro_lines = ["%s — %s" % [phase.phase_name, _objective_text()]]
	var chave_ev := str({"hospital": "medico", "castelo": "julio"}.get(phase.map_key, ""))
	if chave_ev != "" and not _flag_salva("ev_" + chave_ev):
		_intro_lines.append_array(IntroLines.EVENTS.get(chave_ev, []))
		_evento_intro_key = chave_ev
	_atualizar_hud(0.3)
	_show_intro_line()


## Fila de abertura: clique/ENTER avanca uma fala; movimento pula tudo.
func _show_intro_line() -> void:
	if _intro_idx >= _intro_lines.size():
		skip_intro()
		return
	hud.set_dialogue("%s [ENTER ou clique]" % str(_intro_lines[_intro_idx]))


func _setup_objective() -> void:
	_nests_left = 0
	_fuels_left = 0
	for p in get_tree().get_nodes_in_group("props"):
		var prop := p as Prop
		if prop == null:
			continue
		if prop.kind == "nest":
			_nests_left += 1
			prop.destroyed.connect(_on_nest_destroyed)
		elif prop.kind == "fuel":
			_fuels_left += 1
		elif prop.kind == "rocket":
			prop.add_to_group("objective_target")
			prop.destroyed.connect(_on_rocket_destroyed)
	if phase.objective == "survive":
		_survive_left = float(maxi(phase.objective_target, 1))
	elif phase.objective == "destroy":
		_nests_left = maxi(phase.objective_target, _nests_left)
	elif phase.objective == "collect":
		_fuels_left = maxi(phase.objective_target, _fuels_left)


func _objective_text() -> String:
	match phase.objective:
		"clear":
			return "limpe as ondas"
		"survive":
			return "sobreviva %ds" % phase.objective_target
		"destroy":
			return "destrua %d ninhos" % phase.objective_target
		"protect":
			return "proteja o foguete"
		"reach":
			return "chegue a zona de extracao"
		"collect":
			return "encha %d tambores de combustivel" % phase.objective_target
	return phase.objective


## Casa do Joe (Floresta, F4): bloco central escavado, porta ao sul pro
## retângulo livre — o interior que a intro narra (mesa, xícaras).
func _montar_casa_floresta() -> void:
	if phase == null or phase.map_key != "floresta":
		return
	for y in range(8, 10):
		for x in range(14, 16):
			walls.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)
	walls.set_cell(Vector2i(14, 10), 0, Vector2i.ZERO)
	var mesa: Node2D = (load("res://scenes/objects/prop.tscn") as PackedScene).instantiate()
	mesa.name = "Prop_crate_15_9"
	mesa.set("kind", "crate")
	mesa.global_position = Vector2(15.5 * 64.0, 9.5 * 64.0)
	get_node("Props").add_child(mesa)
	var save := get_node_or_null("/root/SaveSystem")
	if save != null and bool(save.call("has_flag", "vasculhado_floresta_14x8")):
		return
	var cache: Node2D = load("res://scripts/objects/loot_pickup.gd").new()
	cache.set("id_persistente", "vasculhado_floresta_14x8")
	cache.global_position = Vector2(14.5 * 64.0, 8.5 * 64.0)
	add_child(cache)
	cache.coletado.connect(func(pickup: Node2D) -> void:
		var sv := get_node_or_null("/root/SaveSystem")
		if sv != null:
			sv.call("add_flag", str(pickup.get("id_persistente")))
		player.controller.add_reserve("leve", 20)
		hud.toast("Cache da casa do Joe — munição leve +20"))


func _checar_casa_floresta(celula: Vector2i) -> void:
	if phase == null or phase.map_key != "floresta":
		return
	if not Rect2i(13, 7, 4, 4).has_point(celula):
		return
	var save := get_node_or_null("/root/SaveSystem")
	if save != null and not bool(save.call("has_flag", "dia_casa_joe")):
		save.call("add_flag", "dia_casa_joe")
		save.call("add_diary", "A casa do Joe ainda está de pé. A porta aberta, batendo devagar.")
		hud.radio_line("Vale: A casa do Joe. Duas xícaras na mesa — uma virada faz tempo.")


func _build_flow() -> void:
	_flow = FlowField.new()
	_flow.setup(30, 20, 64.0)
	for cell in walls.get_used_cells():
		if walls.get_cell_source_id(cell) == 1:
			_flow.set_blocked(cell, true)
	for cell in hazard_cells:
		_flow.set_hazard(cell, true)
	# Prop também bloqueia no campo (mesma razão da Cidade).
	for p in get_tree().get_nodes_in_group("props"):
		_flow.set_blocked(_flow.cell_of((p as Node2D).global_position), true)
	_flow.compute(_flow.cell_of(player.global_position))
	_player_cell = _flow.cell_of(player.global_position)
	_target_flow = FlowField.new()
	_target_flow.setup(30, 20, 64.0)
	_target_flow.blocked = _flow.blocked.duplicate()
	_target_flow.hazard = _flow.hazard.duplicate()


## Superfície sob os pés (som de passo por material, V3).
func superficie_em(_pos: Vector2) -> String:
	return "grama" if phase != null and phase.map_key == "floresta" else "azulejo"


func flow_direction(from_world: Vector2, _target_world: Vector2) -> Vector2:
	return _flow.direction_at(from_world)


func flow_direction_to(from_world: Vector2, target_world: Vector2) -> Vector2:
	# Campo secundario sob demanda (alvo do protect): recalcula so quando
	# o alvo muda de celula — o alvo e estatico na fase inteira.
	var celula := _flow.cell_of(target_world)
	if celula != _target_cell:
		_target_cell = celula
		_target_flow.compute(celula)
	return _target_flow.direction_at(from_world)


var _target_cell := Vector2i(-999, -999)
var _target_flow: FlowField


func _process(delta: float) -> void:
	if _evento_ativo:
		_evento_auto -= delta
		if _evento_auto <= 0.0:
			_avancar_evento()
	if state == "intro":
		if Input.is_action_just_pressed("advance"):
			if hud.is_typing():
				hud.complete_typing()
			else:
				_intro_idx += 1
				_show_intro_line()
		return
	if state == "gameover":
		if Input.is_action_just_pressed("advance"):
			_voltar_ao_menu()
		return
	if state == "done":
		return
	_manter_bots(delta)
	_tick_ponte(delta)
	_atualizar_hud(delta)
	var celula := _flow.cell_of(player.global_position)
	if celula != _player_cell:
		_player_cell = celula
		_flow.compute(celula)
		_checar_casa_floresta(celula)
	if phase.objective == "survive" and not _objective_done:
		_survive_left -= delta
		hud.set_wave("SOBREVIVA — %.0fs" % maxf(_survive_left, 0.0))
		if _survive_left <= 0.0:
			_objective_done = true
			_maybe_start_boss()
	elif phase.objective == "reach" and not _objective_done:
		if player.global_position.distance_to(reach_zone.global_position) <= 52.0:
			_objective_done = true
			hud.set_objective("Zona alcancada")
			_start_boss()
	elif phase.objective == "collect" and not _objective_done:
		_update_collect(delta)


## Intro em _input (antes da GUI) — ver CidadeRuinas._input.
func _input(event: InputEvent) -> void:
	if _evento_ativo:
		if (event is InputEventMouseButton and event.is_pressed() \
				and event.button_index == MOUSE_BUTTON_LEFT) \
				or event.is_action_pressed("advance"):
			_avancar_evento()
		return
	if state != "intro":
		return
	if event is InputEventMouseButton and event.is_pressed() \
			and event.button_index == MOUSE_BUTTON_LEFT:
		if hud.is_typing():
			hud.complete_typing()
		else:
			_intro_idx += 1
			_show_intro_line()
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		match event.physical_keycode:
			KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SPACE:
				skip_intro()


func _unhandled_input(event: InputEvent) -> void:
	if state == "shop" and event.is_action_pressed("advance"):
		_finish_phase()


func _voltar_ao_menu() -> void:
	var run := get_node_or_null("/root/RunState")
	if run != null and get_tree().current_scene == self:
		run.call("go_menu")
	else:
		get_tree().reload_current_scene()


## Ponte (M3): contagem no detalhe do objetivo; ao zerar, a ponte cai —
## dano, tremor de camera e o relogio rearma.
func _tick_ponte(delta: float) -> void:
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if _shake_left > 0.0:
		_shake_left -= delta
		if cam != null:
			cam.offset = Vector2(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)) \
				if _shake_left > 0.0 else Vector2.ZERO
	if phase.map_key != "ponte":
		return
	if state != "combat" and state != "boss":
		return
	_queda_left -= delta
	hud.set_objective_detail("A PONTE CAI EM %.0fs" % maxf(_queda_left, 0.0))
	if _queda_left <= 10.0 and not _queda_avisada:
		_queda_avisada = true
		hud.toast("A PONTE VAI CAIR")
		_audio("play_sfx", "explosion")
	if _queda_left <= 0.0:
		_queda_left = 45.0
		_queda_avisada = false
		_shake_left = 0.5
		hud.toast("A PONTE CAIU!")
		_audio("play_sfx", "explosion")
		player.take_damage(20.0, 2)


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
	if state == "combat" or state == "boss":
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
	if _wave_total > 0 and state == "combat":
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


func _flag_salva(chave: String) -> bool:
	var save := get_node_or_null("/root/SaveSystem")
	return bool(save.call("has_flag", chave)) if save != null else false


func _marcar_flag(chave: String) -> void:
	var save := get_node_or_null("/root/SaveSystem")
	if save != null:
		save.call("add_flag", chave)


## NPC de evento ao lado do jogador (doutor/julio/amigo seguem o P1).
func _criar_npc(nome: String, sprite_base: String) -> void:
	if _npc != null and is_instance_valid(_npc):
		return
	var npc := CharacterBody2D.new()
	npc.set_script(load("res://scripts/objects/npc.gd"))
	npc.collision_layer = 2
	npc.collision_mask = 1
	var spr := Sprite2D.new()
	spr.name = "Body"
	spr.texture = load("res://assets/sprites/player/%s.png" % sprite_base)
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
	npc.global_position = player.global_position + Vector2(60, 0)
	npc.set("ancora", player)
	npc.died.connect(_on_npc_morreu)
	_npc = npc
	_npc_nome = nome


func _spawn_npc_evento_intro() -> void:
	match phase.map_key:
		"hospital":
			_criar_npc("Doutor Fernando", "hitman1_hold")
		"castelo":
			_criar_npc("Júlio", "manBlue_hold")


func _on_npc_morreu(_npc_no: Node) -> void:
	if _npc_nome == "Júlio" and not _flag_salva("ev_julio_morre"):
		_marcar_flag("ev_julio_morre")
		_iniciar_evento(IntroLines.EVENTS.get("julio_morre", []), Callable(), false)


## Fila de evento de história sobre o diálogo do HUD. congelar=true
## trava player+inimigos (caixa do TS); false só exibe por cima.
func _iniciar_evento(linhas: Array, ao_fim: Callable = Callable(), congelar: bool = false) -> void:
	if linhas.is_empty():
		if ao_fim.is_valid():
			ao_fim.call()
		return
	_evento_linhas = linhas
	_evento_idx = 0
	_evento_ativo = true
	_evento_auto = 2.5
	_evento_congelar = congelar
	_evento_ao_fim = ao_fim
	if congelar:
		_congelar_mundo(true)
	hud.set_dialogue(str(_evento_linhas[0]) + " [ENTER ou clique]")


func _avancar_evento() -> void:
	_evento_auto = 2.5
	if hud.is_typing():
		hud.complete_typing()
		return
	_evento_idx += 1
	if _evento_idx >= _evento_linhas.size():
		_encerrar_evento()
	else:
		hud.set_dialogue(str(_evento_linhas[_evento_idx]) + " [ENTER ou clique]")


func _encerrar_evento() -> void:
	var cb := _evento_ao_fim
	_evento_ativo = false
	_evento_linhas = []
	_evento_ao_fim = Callable()
	hud.set_dialogue("")
	if _evento_congelar:
		_congelar_mundo(false)
		_evento_congelar = false
	if cb.is_valid():
		cb.call()


func _congelar_mundo(ativo: bool) -> void:
	player.set_physics_process(not ativo)
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.set_physics_process(not ativo)


func _evento_pos_missao_com_julio() -> void:
	_iniciar_evento(IntroLines.EVENTS.get("pos_missao_castelo_com_julio", []), Callable(), false)


func skip_intro() -> void:
	if state != "intro":
		return
	if _evento_intro_key != "":
		_marcar_flag("ev_" + _evento_intro_key)
		_spawn_npc_evento_intro()
		_evento_intro_key = ""
	_combat_time = 0.0
	var trilhas := {"fabrica": "combat_industrial", "refinaria": "combat_industrial",
		"subestacao": "combat_industrial", "espaco": "combat_terminal",
		"bunker": "combat_terminal", "castelo": "combat_longa"}
	_audio("play_music", str(trilhas.get(phase.map_key, "combat_longa")))
	hud.set_hint("")
	hud.set_dialogue("")
	state = "combat"
	player.set_physics_process(true)
	if _player2 != null:
		_player2.set_physics_process(true)
	_start_wave(0)


func _start_wave(index: int) -> void:
	wave_index = index
	if phase.objective != "survive":
		hud.set_wave("ONDA %d/%d" % [index + 1, phase.waves])
	hud.set_objective(_objective_text())
	var total := 3 + index * 2
	_wave_total = total
	hud.set_wave_progress(0.0)
	_audio("play_sfx", "waveStart")
	# Fábrica, onda 2: o amigo Rogério aparece e conta a cápsula (H2).
	if phase.map_key == "fabrica" and index == 1 and _modo_run() == "campaign" \
			and not _flag_salva("ev_amigo"):
		_criar_npc("Fernando", "manBrown_hold")
		_iniciar_evento(IntroLines.EVENTS.get("amigo", []),
			Callable(self, "_marcar_flag").bind("ev_amigo"), true)
	for i in range(total):
		var caminho: String = phase.enemy_pool[i % phase.enemy_pool.size()]
		_spawn_enemy(load(caminho))


func _spawn_enemy(data: EnemyData) -> Node2D:
	var e: Node2D = ENEMY_SCENE.instantiate()
	e.set("data", data)
	e.set("dmg_scale", _dyn_mult)
	e.set("speed_scale", _dyn_mult)
	e.global_position = _pick_spawn()
	add_child(e)
	_enemies_alive += 1
	e.connect("died", _on_enemy_died)
	return e


func _pick_spawn() -> Vector2:
	var opcoes: Array[Marker2D] = []
	for filho in spawns.get_children():
		var m := filho as Marker2D
		if m != null:
			opcoes.append(m)
	if opcoes.is_empty():
		return boss_marker.global_position
	var longe: Array[Marker2D] = []
	for m in opcoes:
		if m.global_position.distance_to(player.global_position) > 380.0:
			longe.append(m)
	var lista: Array = longe if not longe.is_empty() else opcoes
	return (lista[randi() % lista.size()] as Marker2D).global_position


func _maybe_start_boss() -> void:
	var objetivo_ok := _objective_done or phase.objective == "clear"
	if objetivo_ok and _enemies_alive <= 0 and not _boss_alive:
		_start_boss()


func _start_boss() -> void:
	if _boss_alive or state == "boss":
		return
	if phase.map_key == "ponte":
		# A Ponte não tem chefe: atravessar É o chefe. A simetria morre aqui.
		_win_phase()
		return
	state = "boss"
	_boss_queue = phase.boss_queue.duplicate()
	if _boss_queue.is_empty() and phase.boss_path != "":
		_boss_queue = [phase.boss_path]
	_spawn_next_boss()


func debug_spawn_boss() -> void:
	_start_boss()


## Atalho de teste: encerra o objetivo na hora (sem jogar as ondas).
func debug_complete_objective() -> void:
	_objective_done = true
	_start_boss()


## Wrapper: a conversa do Nando-01 abre sobre a invocação do cirurgião.
func _spawn_next_boss() -> void:
	if phase.map_key == "hospital" and not _flag_salva("ev_nando"):
		var proximo := ""
		if not _boss_queue.is_empty():
			proximo = str(_boss_queue[0])
		elif phase.boss_path != "":
			proximo = phase.boss_path
		if proximo.contains("cirurgiao"):
			_marcar_flag("ev_nando")
			_iniciar_evento(IntroLines.EVENTS.get("nando", []), Callable(), false)
	_spawn_next_boss_agora()


func _spawn_next_boss_agora() -> void:
	if _boss_queue.is_empty():
		_win_phase()
		return
	var caminho: String = _boss_queue.pop_front()
	_audio("play_music", "boss")
	var boss: Node2D = BOSS_SCENE.instantiate()
	boss.set("data", load(caminho))
	boss.set("dmg_scale", _dyn_mult)
	boss.set("speed_scale", _dyn_mult)
	boss.global_position = boss_marker.global_position
	add_child(boss)
	_boss_alive = true
	_enemies_alive += 1
	boss.connect("died", _on_enemy_died)
	boss.connect("telegraphed", func(texto: String) -> void: hud.set_boss(texto))
	hud.set_boss("%s — %s" % [phase.phase_name.to_upper(), _objective_text()])
	hud.set_objective("Derrube o chefe")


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
		var dados_boss := enemy.get("data") as EnemyData
		var nome_boss := dados_boss.display_name if dados_boss != null else ""
		if phase.map_key == "fabrica" and nome_boss == "sentinel" \
				and not _flag_salva("ev_virada"):
			_marcar_flag("ev_virada")
			_iniciar_evento(IntroLines.EVENTS.get("virada", []), Callable(), false)
			if _npc != null and is_instance_valid(_npc):
				_npc.queue_free()
				_npc = null
		elif phase.map_key == "fabrica" and nome_boss == "rogerioInf":
			player.unlock_fury()
			hud.toast("FÚRIA DESBLOQUEADA — TECLA F")
			_iniciar_evento(IntroLines.EVENTS.get("pos_morte", []), Callable(), false)
		elif phase.map_key == "hospital" and nome_boss == "cirurgiao" \
				and not _flag_salva("ev_pos_doutor"):
			_marcar_flag("ev_pos_doutor")
			_iniciar_evento(IntroLines.EVENTS.get("pos_doutor", []), Callable(), false)
			hud.toast("DIÁRIO: O PRONTUÁRIO")
		elif phase.map_key == "castelo" and nome_boss == "reiMutante":
			if _npc != null and is_instance_valid(_npc) and not bool(_npc.get("dead")):
				_iniciar_evento(IntroLines.EVENTS.get("julio_vive", []),
					Callable(self, "_evento_pos_missao_com_julio"), false)
			else:
				_iniciar_evento(IntroLines.EVENTS.get("pos_missao_castelo", []), Callable(), false)
		if not _boss_queue.is_empty():
			_spawn_next_boss()
		else:
			_win_phase()
		return
	_audio("play_sfx", "abate")
	_somar_score(10)
	if randf() < 0.35:
		var fam_drop := player.controller.familia_do_inimigo(
			enemy.get("data") as EnemyData if enemy != null else null)
		var qtd_drop := 12 if fam_drop == "leve" else 4 if fam_drop == "grossa" else 6
		player.controller.add_reserve(fam_drop, qtd_drop)
	if state == "combat" and _enemies_alive <= 0:
		if _objective_done or phase.objective == "clear":
			_start_boss()
		elif phase.objective == "protect":
			_objective_done = true
			_start_boss()
		elif phase.objective == "survive" and _survive_left > 0.0:
			_next_wave()
		elif wave_index + 1 < phase.waves:
			_next_wave()
		# destroy/reach/collect: o chefe nasce pelo objetivo,
		# nao pelo fim das ondas — o campo segue quente ate la.


func _next_wave() -> void:
	var proxima := wave_index + 1
	hud.set_wave("ONDA LIMPA — respire")
	hud.toast("Onda %d limpa" % (wave_index + 1))
	await get_tree().create_timer(breath_seconds).timeout
	if state == "combat" and _enemies_alive <= 0:
		_start_wave(proxima)


func _on_nest_destroyed(_prop: Node) -> void:
	_nests_left = max(0, _nests_left - 1)
	hud.set_objective("Ninhos restantes: %d" % _nests_left)
	if _nests_left <= 0 and not _objective_done:
		_objective_done = true
		_start_boss()


func _on_rocket_destroyed(_prop: Node) -> void:
	if state == "gameover" or state == "shop" or state == "done":
		return
	state = "gameover"
	_ending = true
	hud.set_end("O FOGUETE CAIU — ENTER volta ao menu.")


func _update_collect(delta: float) -> void:
	var perto: Node2D = null
	for p in get_tree().get_nodes_in_group("props"):
		var prop := p as Prop
		if prop != null and prop.kind == "fuel" and not prop._dead \
				and player.global_position.distance_to(prop.global_position) <= 64.0:
			perto = prop
			break
	if perto == null:
		_channel_target = null
		_channel_left = 0.0
		return
	if perto != _channel_target:
		_channel_target = perto
		_channel_left = 0.0
	_channel_left += delta
	hud.set_wave("ENCHENDO O TAMBOR… %.0f%%" % (_channel_left / 1.5 * 100.0))
	if _channel_left >= 1.5:
		perto._dead = true
		perto.queue_free()
		_fuels_left = max(0, _fuels_left - 1)
		_channel_target = null
		_channel_left = 0.0
		coins += 10
		hud.set_coins(coins)
		hud.set_objective("Tambores restantes: %d" % _fuels_left)
		if _fuels_left <= 0:
			_objective_done = true
			_start_boss()


func _win_phase() -> void:
	_ending = true
	state = "shop"
	var save_node := get_node_or_null("/root/SaveSystem")
	if save_node != null:
		save_node.call("record_phase_cleared", phase.map_key)
	var ach_f := get_node_or_null("/root/Achievements")
	if ach_f != null:
		ach_f.call("registrar_fase", phase.map_key, _eh_hardcore())
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	_enemies_alive = 0
	hud.set_boss("")
	var fim_texto := "A ponte foi atravessada" if phase.map_key == "ponte" else "Chefe abatido"
	if _eh_hardcore() or phase.map_key == "rodovia":
		# Rodovia é travessia curta (V3): sem loja, o pedágio abre a estrada.
		state = "done"
		hud.set_objective(fim_texto + " — sem loja no HARDCORE" if _eh_hardcore()
			else "O pedágio abriu — a estrada segue")
		var run_hc := get_node_or_null("/root/RunState")
		if run_hc != null and get_tree().current_scene == self:
			run_hc.set("coins", coins)
			run_hc.call("advance_after_phase")
		return
	hud.set_objective(fim_texto + " — a loja abre")
	_audio("play_music", "shop")
	hud.show_shop(true)


func _audio(metodo: String, arg: String) -> void:
	var audio := get_node_or_null("/root/AudioDirector")
	if audio != null:
		audio.call(metodo, arg)


func _modo_run() -> String:
	var run := get_node_or_null("/root/RunState")
	return str(run.get("mode")) if run != null else "campaign"


## COMPETITIVO (bots.ts): ate 3 bots no campo; bot morto paga moedas e
## nao conta como inimigo de onda/objetivo.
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
	bot.global_position = _pick_spawn()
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
## Lembranças (Travessia) — espelho da Cidade (mesma regra nos dois níveis).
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
	rng.seed = hash(phase.map_key) * 31 + possui.size() * 97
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


func _finish_phase() -> void:
	if state != "shop":
		return
	state = "done"
	hud.show_shop(false)
	hud.set_end("%s FECHADA." % phase.phase_name.to_upper())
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
