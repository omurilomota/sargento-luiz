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
const BOSS_SCENE: PackedScene = preload("res://scenes/bosses/boss.tscn")
const GRUNT_DATA := "res://data/enemies/grunt.tres"
const SPITTER_DATA := "res://data/enemies/spitter.tres"
const VIGIA_DATA := "res://data/bosses/vigia.tres"
const BREATH_SECONDS := 3.0

const WAVES: Array = [
	{"grunt": 4, "spitter": 0},
	{"grunt": 5, "spitter": 2},
	{"grunt": 6, "spitter": 3},
]
const INTRO_LINES: Array[String] = [
	"Vale, no radio: reagrupar no batalhao do norte. So isso.",
	"O esquadrao nao esta mais aqui. Ninguem respondeu a chamada.",
	"Cobri o rosto do mais novo com a capa dele. Depois eu ando. [ENTER]",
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

@onready var walls: TileMapLayer = $Walls
@onready var player: Player = $Player
@onready var spawns: Node2D = $Spawns
@onready var boss_marker: Marker2D = $BossMarker
@onready var hud: SliceHud = $HUD


func _ready() -> void:
	add_to_group("level")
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
	hud.set_health(player.health, player.max_health)
	hud.set_coins(coins)
	player.set_physics_process(false)
	_show_line()


func _build_flow() -> void:
	_flow = FlowField.new()
	_flow.setup(30, 20, 64.0)
	for cell in walls.get_used_cells():
		if walls.get_cell_source_id(cell) == 1:
			_flow.set_blocked(cell, true)
	_flow.compute(_flow.cell_of(player.global_position))
	_player_cell = _flow.cell_of(player.global_position)


## API que o Enemy usa (grupo "level").
func flow_direction(from_world: Vector2, _target_world: Vector2) -> Vector2:
	return _flow.direction_at(from_world)


func _process(_delta: float) -> void:
	if state == "intro":
		if Input.is_action_just_pressed("advance"):
			_line_index += 1
			_show_line()
		return
	if state == "done" or state == "gameover":
		if Input.is_action_just_pressed("advance"):
			get_tree().reload_current_scene()
		return
	if state != "shop":
		var celula := _flow.cell_of(player.global_position)
		if celula != _player_cell:
			_player_cell = celula
			_flow.compute(celula)


func _unhandled_input(event: InputEvent) -> void:
	if state == "shop" and event.is_action_pressed("advance"):
		_finish_slice()


func _show_line() -> void:
	if _line_index >= INTRO_LINES.size():
		hud.set_dialogue("")
		_enter_combat()
		return
	hud.set_dialogue(INTRO_LINES[_line_index])


## Ponto usado pelo teste da slice (e pelo jogador, via ENTER).
func skip_intro() -> void:
	_line_index = INTRO_LINES.size()
	_show_line()


func _enter_combat() -> void:
	state = "wave"
	player.set_physics_process(true)
	_start_wave(0)


func _start_wave(index: int) -> void:
	wave_index = index
	var def: Dictionary = WAVES[index]
	hud.set_wave("ONDA %d/%d" % [index + 1, WAVES.size()])
	hud.set_objective("Limpe a onda — cobertura segura tiro: use os caixotes")
	for i in range(int(def["grunt"])):
		_spawn_enemy(load(GRUNT_DATA))
	for i in range(int(def["spitter"])):
		_spawn_enemy(load(SPITTER_DATA))


func _spawn_enemy(data: EnemyData) -> Node2D:
	var e: Node2D = ENEMY_SCENE.instantiate()
	e.set("data", data)
	e.global_position = _farthest_spawn()
	add_child(e)
	_enemies_alive += 1
	e.connect("died", _on_enemy_died)
	return e


func _spawn_boss() -> void:
	var boss: Node2D = BOSS_SCENE.instantiate()
	boss.set("data", load(VIGIA_DATA))
	boss.global_position = boss_marker.global_position
	add_child(boss)
	_boss_alive = true
	_enemies_alive += 1
	boss.connect("died", _on_enemy_died)
	boss.connect("telegraphed", func(texto: String) -> void: hud.set_boss(texto))
	hud.set_boss("VIGIA — observe o aviso e saia da linha da investida")
	hud.set_objective("Derrube o VIGIA")


## Debug/teste: forca o chefe sem jogar as 3 ondas.
func debug_spawn_boss() -> void:
	_spawn_boss()


func _farthest_spawn() -> Vector2:
	var melhor: Marker2D = null
	var maior := -1.0
	for filho in spawns.get_children():
		var m := filho as Marker2D
		if m == null:
			continue
		var d := m.global_position.distance_to(player.global_position)
		if d > maior:
			maior = d
			melhor = m
	return melhor.global_position if melhor != null else player.global_position + Vector2(600, 0)


func _on_enemy_died(enemy: Node) -> void:
	if _ending:
		return
	_enemies_alive = max(0, _enemies_alive - 1)
	coins += 3
	hud.set_coins(coins)
	if enemy != null and enemy.is_in_group("boss"):
		_boss_alive = false
		_win_slice()
		return
	if state == "wave" and _enemies_alive <= 0 and not _boss_alive:
		if wave_index + 1 < WAVES.size():
			state = "wave"
			hud.set_wave("ONDA LIMPA — respire")
			await get_tree().create_timer(BREATH_SECONDS).timeout
			if state == "wave" and _enemies_alive <= 0:
				_start_wave(wave_index + 1)
		else:
			state = "boss"
			_spawn_boss()


func _win_slice() -> void:
	_ending = true
	state = "shop"
	var save_node := get_node_or_null("/root/SaveSystem")
	if save_node != null:
		save_node.call("record_phase_cleared", "cidade")
	# A fase fecha na queda do chefe: o resto do campo cai junto.
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	_enemies_alive = 0
	hud.set_boss("")
	hud.set_objective("VIGIA abatido — a loja abre")
	hud.show_shop(true)


func buy_heal() -> void:
	if state != "shop":
		return
	if coins >= 50 and player.health < player.max_health:
		coins -= 50
		player.heal(30.0)
		hud.set_coins(coins)


func buy_refill() -> void:
	if state != "shop":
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
	hud.set_end("SLICE COMPLETA — Cidade em Ruinas fechada.\nENTER reinicia a cena.")


func _on_player_died() -> void:
	if state == "gameover":
		return
	state = "gameover"
	hud.set_end("LUIZ CAIU — ENTER volta a cena da Cidade.")


func active_enemy_count() -> int:
	return _enemies_alive
