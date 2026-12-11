extends Node
## Sonda de performance (revisão): Fábrica em combate com chefe +
## reforços + 15 inimigos por 12s. Imprime FPS médio e monitores do
## Performance no fim. Rodar EM JANELA:
##   godot --resolution 1280x720 --path godot res://tests/perf_probe.tscn

var _fps_soma: float = 0.0
var _fps_n: int = 0
var _tempo: float = 0.0
var _alvo: Node


func _ready() -> void:
	await get_tree().process_frame
	var cena: PackedScene = load("res://scenes/levels/fabrica.tscn")
	_alvo = cena.instantiate()
	add_child(_alvo)
	await get_tree().physics_frame
	_alvo.call("skip_intro")
	await get_tree().physics_frame
	_alvo.call("debug_complete_objective")
	await get_tree().physics_frame
	var grunt: Resource = load("res://data/enemies/grunt.tres")
	for i in range(15):
		_alvo.call("_spawn_enemy", grunt)
	var bosses := get_tree().get_nodes_in_group("boss")
	if not bosses.is_empty():
		bosses[0].call("take_damage", 150.0, 1)
	Input.action_press("move_right")
	print("PERF_INICIO nos=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))


func _process(delta: float) -> void:
	_tempo += delta
	_fps_soma += float(Engine.get_frames_per_second())
	_fps_n += 1
	if _tempo >= 8.0:
		Input.action_release("move_right")
	if _tempo >= 12.0:
		var fps_medio := _fps_soma / maxf(float(_fps_n), 1.0)
		print("PERF_FPS_MEDIO=", snappedf(fps_medio, 0.1))
		print("PERF_NOS=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		print("PERF_ORFAOS=", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		print("PERF_DRAWS=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		print("PERF_FIM")
		get_tree().quit(0)
