class_name PredioInterior
extends Node2D
## Interior visitável de prédio (PREDIO-01): outra cena, outro mapa.
## Térreo e 2º andar são cenas próprias (predio_terreo.tscn /
## predio_andar1.tscn); a porta da rua fica no bloco maciço NE da
## Cidade (cidade_ruinas.gd#_entrar_predio). Por fora só se vê a
## porta na fachada sul do bloco; dentro, piso/parede do tileset da
## Cidade, moradores raros, loot vasculhável persistente e a escada
## pro andar de cima. Vida e posição de retorno viajam nos statics
## abaixo (a cena muda, o processo não).

static var retorno_pos: Vector2 = Vector2.ZERO ## volta pra rua (Cidade)
static var retorno_vida: float = 0.0
static var spawn_pos: Vector2 = Vector2.ZERO ## próximo andar/js interior
static var spawn_vida: float = 0.0


static func registrar_retorno(pos: Vector2, vida: float) -> void:
	retorno_pos = pos
	retorno_vida = vida


static func registrar_spawn(pos: Vector2, vida: float) -> void:
	spawn_pos = pos
	spawn_vida = vida


const ENEMY_SCENE: PackedScene = preload("res://scenes/enemies/enemy.tscn")
const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const LOOT_SCRIPT := "res://scripts/objects/loot_pickup.gd"
const CIDADE_CENA := "res://scenes/levels/cidade_ruinas.tscn"
const TERREO_CENA := "res://scenes/levels/predio_terreo.tscn"
const ANDAR1_CENA := "res://scenes/levels/predio_andar1.tscn"
const RUNNER_DATA := "res://data/enemies/runner.tres"
const GRUNT_DATA := "res://data/enemies/grunt.tres"
const SPITTER_DATA := "res://data/enemies/spitter.tres"
const W := 12
const H := 9
const CELL := 64.0

@export var andar: int = 0 ## 0 térreo, 1 segundo andar

var player: Player
var hud: CanvasLayer
var _flow: FlowField
var _player_cell := Vector2i(-1, -1)
var _moradores: int = 0
var _morador_nodes: Array = []
var _paredes_cached: Array = []
var _mini_left: float = 0.0

const PORTA_SAIDA := Vector2i(5, 8) ## anel sul do térreo (só andar 0)
const ESCADA := Vector2i(10, 1) ## escada no canto NE dos dois andares


func _paredes() -> Array:
	var paredes: Array = []
	for x in range(W):
		paredes.append(Vector2i(x, 0))
		paredes.append(Vector2i(x, H - 1))
	for y in range(1, H - 1):
		paredes.append(Vector2i(0, y))
		paredes.append(Vector2i(W - 1, y))
	if andar == 0:
		# Térreo: divisória vertical com porta ao meio, partido horizontal a leste.
		for y in range(1, 7):
			if y != 4:
				paredes.append(Vector2i(6, y))
		for x in range(6, 11):
			if x != 8:
				paredes.append(Vector2i(x, 6))
	else:
		# 2º andar: L invertido — quarto a oeste e corredor a leste.
		for y in range(2, 8):
			if y != 5:
				paredes.append(Vector2i(6, y))
		for x in range(1, 6):
			if x != 3:
				paredes.append(Vector2i(x, 3))
	return paredes


func _centro(celula: Vector2i) -> Vector2:
	return Vector2((float(celula.x) + 0.5) * CELL, (float(celula.y) + 0.5) * CELL)


func _ready() -> void:
	add_to_group("level")
	var paredes := _paredes()
	_paredes_cached = paredes
	var piso := TileMapLayer.new()
	piso.name = "Piso"
	piso.tile_set = load("res://data/tilesets/cidade.tres")
	piso.z_index = -2
	add_child(piso)
	for y in range(H):
		for x in range(W):
			var celula := Vector2i(x, y)
			piso.set_cell(celula, 1 if celula in paredes else 0, Vector2i.ZERO)
	# Jogador (cena própria, estado volta nos statics de vida).
	player = PLAYER_SCENE.instantiate()
	player.name = "Player"
	add_child(player)
	var entrada := Vector2i(10, 2) if andar == 1 else Vector2i(5, 7)
	if spawn_pos != Vector2.ZERO:
		player.global_position = spawn_pos
		spawn_pos = Vector2.ZERO
	else:
		player.global_position = _centro(entrada)
	if spawn_vida > 0.0:
		player.set("health", spawn_vida)
		spawn_vida = 0.0
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	if camera != null:
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = int(W * CELL)
		camera.limit_bottom = int(H * CELL)
	# HUD da slice: o SliceHud espera a subárvore da cena da Cidade
	# (Root/HPLabel e cia) — instancia-se a Cidade fora da árvore,
	# extrai o HUD pronto e descarta o resto (o _ready dela nao roda).
	var cidade_tmp: Node2D = (load(CIDADE_CENA) as PackedScene).instantiate()
	hud = cidade_tmp.get_node("HUD") as CanvasLayer
	cidade_tmp.remove_child(hud)
	cidade_tmp.free()
	hud.name = "HUD"
	add_child(hud)
	player.health_changed.connect(hud.set_health)
	player.controller.ammo_changed.connect(hud.set_ammo)
	player.skills_changed.connect(hud.set_skills)
	player.shield_changed.connect(hud.set_shield)
	player.medkits_changed.connect(hud.set_medkits)
	player.died.connect(_ao_morrer)
	hud.set_health(player.health, player.max_health)
	hud.set_phase_name("Prédio — térreo" if andar == 0 else "Prédio — 2º andar")
	hud.set_dialogue("") ## caixa de diálogo nasce escondida (sem intro aqui)
	hud.set_objective("Vasculhar o prédio" if andar == 0 else "Vasculhar o 2º andar")
	hud.set_hint("E usa a porta · WASD anda · mouse mira · ESC pausa")
	var arma0 = player.controller.current()
	if arma0 != null:
		hud.set_ammo(player.controller.ammo_of_current(), arma0.magazine_size,
			arma0.weapon_name, player.controller.reserva_da_atual())
	hud.set_shield(player.shield_charges, player.shield_max)
	var run0 := get_node_or_null("/root/RunState")
	if run0 != null:
		hud.set_medkits(int(run0.get("medkits")))
	_audio("play_music", "combat_ruinas")
	# Fluxo dos moradores (mesma API do nível da Cidade).
	_flow = FlowField.new()
	_flow.setup(W, H, CELL)
	for celula in paredes:
		_flow.set_blocked(celula, true)
	_player_cell = _flow.cell_of(player.global_position)
	_flow.compute(_player_cell)
	# Moradores raros por andar, longe da entrada.
	if andar == 0:
		_spawn_morador(RUNNER_DATA, Vector2i(10, 2))
		_spawn_morador(GRUNT_DATA, Vector2i(2, 2))
		_spawn_loot("medkit", Vector2i(2, 6))
		_spawn_loot("sucata", Vector2i(9, 5))
	else:
		_spawn_morador(SPITTER_DATA, Vector2i(2, 6))
		_spawn_morador(GRUNT_DATA, Vector2i(9, 6))
		_spawn_loot("energia", Vector2i(2, 2))
		_spawn_loot("sucata", Vector2i(10, 5))


## API que o Enemy usa (grupo "level").
func flow_direction(from_world: Vector2, _target_world: Vector2) -> Vector2:
	if _flow == null:
		return Vector2.ZERO
	return _flow.direction_at(from_world)


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var celula := _flow.cell_of(player.global_position)
	if celula != _player_cell:
		_player_cell = celula
		_flow.compute(celula)
	var inter := _interagivel()
	if inter.is_empty():
		hud.esconder_prompt()
	else:
		hud.mostrar_prompt(str(inter["rotulo"]))
	_mini_left -= _delta
	if _mini_left <= 0.0:
		_mini_left = 0.25
		var pos_inimigos: Array = []
		for m in _morador_nodes:
			if is_instance_valid(m):
				pos_inimigos.append((m as Node2D).global_position)
		hud.set_minimap(_paredes_cached, player.global_position,
			pos_inimigos, Vector2(-1, -1))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo() \
			and event.physical_keycode == KEY_E:
		var inter := _interagivel()
		if inter.is_empty():
			return
		var vida := float(player.get("health"))
		match str(inter["acao"]):
			"sair":
				registrar_retorno(Vector2(18.5 * 64.0, 7.5 * 64.0), vida)
				get_tree().change_scene_to_file(CIDADE_CENA)
			"subir":
				registrar_spawn(_centro(Vector2i(10, 2)), vida)
				get_tree().change_scene_to_file(ANDAR1_CENA)
			"descer":
				registrar_spawn(_centro(Vector2i(10, 2)), vida)
				get_tree().change_scene_to_file(TERREO_CENA)


## O que o E faz aqui, perto de quem está: porta da rua ou escada.
func _interagivel() -> Dictionary:
	if player == null:
		return {}
	var perto := func(celula: Vector2i) -> bool:
		return player.global_position.distance_to(_centro(celula)) <= 76.0
	if andar == 0 and perto.call(PORTA_SAIDA):
		return {"acao": "sair", "rotulo": "E — sair para a rua"}
	if perto.call(ESCADA):
		if andar == 0:
			return {"acao": "subir", "rotulo": "E — subir a escada"}
		return {"acao": "descer", "rotulo": "E — descer a escada"}
	return {}


func _spawn_morador(caminho: String, celula: Vector2i) -> void:
	var e: Node2D = ENEMY_SCENE.instantiate()
	e.set("data", load(caminho))
	e.global_position = _centro(celula)
	add_child(e)
	_moradores += 1
	_morador_nodes.append(e)
	e.connect("died", func(_m) -> void: _moradores = maxi(0, _moradores - 1))
	e.modulate = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.tween_property(e, "modulate:a", 1.0, 0.45)


func _spawn_loot(kind: String, celula: Vector2i) -> void:
	var idp := "vasculhado_predio%d_%s_%dx%d" % [andar, kind, celula.x, celula.y]
	var save := get_node_or_null("/root/SaveSystem")
	if save != null and bool(save.call("has_flag", idp)):
		return ## vasculhado fica vasculhado entre visitas
	var p: Node2D = load(LOOT_SCRIPT).new()
	p.set("id_persistente", idp)
	p.set("celula_origem", celula)
	if kind == "medkit":
		p.set("tex_path", "res://assets/sprites/ui/medkit_00.png")
		p.set("tinta", Color(1.1, 0.85, 0.75))
	elif kind == "sucata":
		p.set("tex_path", "res://assets/sprites/ui/sucata_00.png")
	else:
		p.set("tinta", Color(0.55, 0.7, 0.9))
	p.global_position = _centro(celula)
	add_child(p)
	p.coletado.connect(_ao_coletar_loot.bind(kind, celula))


func _ao_coletar_loot(pickup: Node2D, kind: String, celula: Vector2i) -> void:
	_audio("play_sfx", "vasculhar")
	var save := get_node_or_null("/root/SaveSystem")
	if kind in ["medkit", "energia"] and save != null \
			and not bool(save.call("backpack_add", kind)):
		hud.toast("Mochila cheia (8) — não coube")
		_spawn_loot(kind, celula)
		return
	var idp := str(pickup.get("id_persistente"))
	if save != null and idp != "":
		save.call("add_flag", idp)
	_audio("play_sfx", "powerup")
	match kind:
		"medkit":
			var run := get_node_or_null("/root/RunState")
			if run != null:
				run.set("medkits", int(run.get("medkits")) + 1)
				hud.set_medkits(int(run.get("medkits")))
			hud.toast("Medkit +1 — tecla H usa")
		"energia":
			player.controller.add_reserve("energia", 18)
			hud.toast("Munição de energia +18")
		"sucata":
			if save != null:
				save.call("add_counter", "sucata", 5)
			hud.toast("Sucata +5")


func _ao_morrer() -> void:
	var run := get_node_or_null("/root/RunState")
	if run != null:
		run.call("go_menu")


func _audio(metodo: String, nome: String) -> void:
	var audio := get_node_or_null("/root/AudioDirector")
	if audio != null:
		audio.call(metodo, nome)
