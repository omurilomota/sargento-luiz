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

@onready var walls: TileMapLayer = $Walls
@onready var player: Player = $Player
@onready var spawns: Node2D = $Spawns
@onready var boss_marker: Marker2D = $BossMarker
@onready var reach_zone: Marker2D = $ReachZone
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
	if phase.map_key == "fabrica":
		player.unlock_fury()
	hud.heal_requested.connect(buy_heal)
	hud.refill_requested.connect(buy_refill)
	hud.shop_left.connect(_finish_phase)
	hud.set_health(player.health, player.max_health)
	hud.set_coins(coins)
	_setup_objective()
	player.set_physics_process(false)
	hud.set_dialogue("[RADIO] %s — %s. [ENTER]" % [phase.phase_name, _objective_text()])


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


func _build_flow() -> void:
	_flow = FlowField.new()
	_flow.setup(30, 20, 64.0)
	for cell in walls.get_used_cells():
		if walls.get_cell_source_id(cell) == 1:
			_flow.set_blocked(cell, true)
	for cell in hazard_cells:
		_flow.set_hazard(cell, true)
	_flow.compute(_flow.cell_of(player.global_position))
	_player_cell = _flow.cell_of(player.global_position)
	_target_flow = FlowField.new()
	_target_flow.setup(30, 20, 64.0)
	_target_flow.blocked = _flow.blocked.duplicate()
	_target_flow.hazard = _flow.hazard.duplicate()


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
	if state == "intro":
		if Input.is_action_just_pressed("advance"):
			skip_intro()
		return
	if state == "done" or state == "gameover":
		if Input.is_action_just_pressed("advance"):
			get_tree().reload_current_scene()
		return
	var celula := _flow.cell_of(player.global_position)
	if celula != _player_cell:
		_player_cell = celula
		_flow.compute(celula)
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


func _unhandled_input(event: InputEvent) -> void:
	if state == "shop" and event.is_action_pressed("advance"):
		_finish_phase()


func skip_intro() -> void:
	if state != "intro":
		return
	hud.set_dialogue("")
	state = "combat"
	player.set_physics_process(true)
	_start_wave(0)


func _start_wave(index: int) -> void:
	wave_index = index
	if phase.objective != "survive":
		hud.set_wave("ONDA %d/%d" % [index + 1, phase.waves])
	hud.set_objective(_objective_text())
	var total := 3 + index * 2
	for i in range(total):
		var caminho: String = phase.enemy_pool[i % phase.enemy_pool.size()]
		_spawn_enemy(load(caminho))


func _spawn_enemy(data: EnemyData) -> Node2D:
	var e: Node2D = ENEMY_SCENE.instantiate()
	e.set("data", data)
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


func _spawn_next_boss() -> void:
	if _boss_queue.is_empty():
		_win_phase()
		return
	var caminho: String = _boss_queue.pop_front()
	var boss: Node2D = BOSS_SCENE.instantiate()
	boss.set("data", load(caminho))
	boss.global_position = boss_marker.global_position
	add_child(boss)
	_boss_alive = true
	_enemies_alive += 1
	boss.connect("died", _on_enemy_died)
	boss.connect("telegraphed", func(texto: String) -> void: hud.set_boss(texto))
	hud.set_boss("%s — %s" % [phase.phase_name.to_upper(), _objective_text()])
	hud.set_objective("Derrube o chefe")


func _on_enemy_died(enemy: Node) -> void:
	if _ending:
		return
	_enemies_alive = max(0, _enemies_alive - 1)
	coins += 3
	hud.set_coins(coins)
	if enemy != null and enemy.is_in_group("boss"):
		_boss_alive = false
		if not _boss_queue.is_empty():
			_spawn_next_boss()
		else:
			_win_phase()
		return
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
	hud.set_end("O FOGUETE CAIU — ENTER volta a fase.")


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
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	_enemies_alive = 0
	hud.set_boss("")
	hud.set_objective("Chefe abatido — a loja abre")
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


func _finish_phase() -> void:
	if state != "shop":
		return
	state = "done"
	hud.show_shop(false)
	hud.set_end("%s FECHADA — ENTER reinicia a cena." % phase.phase_name.to_upper())


func _on_player_died() -> void:
	if state == "gameover":
		return
	state = "gameover"
	hud.set_end("LUIZ CAIU — ENTER volta a fase.")


func active_enemy_count() -> int:
	return _enemies_alive
