extends Node
## Estado da run entre cenas: modo, classe, indice da fase e moedas.
## Autoload justificado pelo primeiro consumidor real — o menu escolhe,
## as fases leem; sem ele a escolha nao atravessa change_scene.
## Ordem das fases = PHASES de src/config.ts (conferida na migracao).

const MENU_SCENE := "res://scenes/boot/main.tscn"
const EPILOGUE_SCENE := "res://scenes/ui/epilogue.tscn"

const PHASES: Array = [
	{"name": "Cidade em Ruínas", "map_key": "cidade", "scene": "res://scenes/levels/cidade_ruinas.tscn"},
	{"name": "Rodovia", "map_key": "rodovia", "scene": "res://scenes/levels/rodovia.tscn"},
	{"name": "Floresta", "map_key": "floresta", "scene": "res://scenes/levels/floresta.tscn"},
	{"name": "Hospital de Campanha", "map_key": "hospital", "scene": "res://scenes/levels/hospital.tscn"},
	{"name": "Caverna", "map_key": "caverna", "scene": "res://scenes/levels/caverna.tscn"},
	{"name": "Fábrica", "map_key": "fabrica", "scene": "res://scenes/levels/fabrica.tscn"},
	{"name": "Pátio de Trens", "map_key": "trens", "scene": "res://scenes/levels/trens.tscn"},
	{"name": "Ponte", "map_key": "ponte", "scene": "res://scenes/levels/ponte.tscn"},
	{"name": "Pântano", "map_key": "pantano", "scene": "res://scenes/levels/pantano.tscn"},
	{"name": "Refinaria", "map_key": "refinaria", "scene": "res://scenes/levels/refinaria.tscn"},
	{"name": "Subestação", "map_key": "subestacao", "scene": "res://scenes/levels/subestacao.tscn"},
	{"name": "Vulcão", "map_key": "vulcao", "scene": "res://scenes/levels/vulcao.tscn"},
	{"name": "Porto", "map_key": "porto", "scene": "res://scenes/levels/porto.tscn"},
	{"name": "Castelo", "map_key": "castelo", "scene": "res://scenes/levels/castelo.tscn"},
	{"name": "Espaço", "map_key": "espaco", "scene": "res://scenes/levels/espaco.tscn"},
	{"name": "NÚCLEO-CENTRAL", "map_key": "bunker", "scene": "res://scenes/levels/bunker.tscn"},
]

var mode: String = "campaign"
var class_id: String = "soldado"
var phase_index: int = 0
var coins: int = 0
var dev_mode: bool = false

## Upgrades de loja acumulados NA RUN (zeram a cada run nova do menu).
var up_damage: int = 0 ## +10% de dano por nivel
var up_speed: int = 0 ## +5% de velocidade por nivel
var up_hp: int = 0 ## +20 de vida maxima por nivel
var up_shield: int = 0 ## +1 de carga maxima de escudo por nivel
var score: int = 0 ## pontos de abates na run (HUD central)
var medkits: int = 0 ## estoque de medkits da run (tecla H)
var perk_level: int = 0 ## degrau atual da escada de perks da loja
var combo_shown: Array = [] ## sinergias ja anunciadas nesta run

## Travessia: só lugares ancorados em alguém entram no sorteio (Cidade,
## Hospital, Caverna do Arthur, Fábrica do Fernando, Refinaria, Castelo,
## Núcleo) — o resto da campanha segue campanha, sem virar tema de
## tileset. Começa sempre na Cidade; o resto remixa por seed a cada run.
var travessia_seed: int = 0
var travessia_order: Array = []
var travessia_pos: int = 0


func eh_travessia() -> bool:
	return mode == "travessia"


func preparar_travessia() -> void:
	if travessia_seed == 0:
		travessia_seed = randi()
	var rng := RandomNumberGenerator.new()
	rng.seed = travessia_seed
	var resto: Array = [3, 4, 5, 9, 13, 15] ## pool ancorado (sem a Cidade, sempre a primeira)
	for i in range(resto.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var troca: Variant = resto[i]
		resto[i] = resto[j]
		resto[j] = troca
	travessia_order = [0]
	travessia_order.append_array(resto)
	travessia_pos = 0


func travessia_primeira_fase() -> int:
	if travessia_order.is_empty():
		preparar_travessia()
	return int(travessia_order[0]) if not travessia_order.is_empty() else 0


func reset_upgrades() -> void:
	up_damage = 0
	up_speed = 0
	up_hp = 0
	up_shield = 0
	score = 0
	medkits = 0
	perk_level = 0
	combo_shown.clear()


func phase_count() -> int:
	return PHASES.size()


func index_of_map_key(map_key: String) -> int:
	for i in range(PHASES.size()):
		if str(PHASES[i]["map_key"]) == map_key:
			return i
	return 0


func scene_at(index: int) -> String:
	return str(PHASES[clampi(index, 0, PHASES.size() - 1)]["scene"])


func name_at(index: int) -> String:
	return str(PHASES[clampi(index, 0, PHASES.size() - 1)]["name"])


func start_at(index: int, p_coins: int = 0) -> Error:
	phase_index = clampi(index, 0, PHASES.size() - 1)
	coins = p_coins
	if eh_travessia():
		if travessia_order.is_empty():
			preparar_travessia()
		var pos := travessia_order.find(phase_index)
		if pos >= 0:
			travessia_pos = pos
	_sync_save()
	return get_tree().change_scene_to_file(scene_at(phase_index))


## Avanca apos a loja: proxima fase, ou o epilogo quando a campanha fecha.
## Na Travessia quem manda é a ordem remixada da run.
func advance_after_phase() -> Error:
	if eh_travessia():
		if travessia_order.is_empty():
			preparar_travessia()
		travessia_pos += 1
		if travessia_pos >= travessia_order.size():
			phase_index = PHASES.size() - 1
			return go_epilogue()
		return start_at(int(travessia_order[travessia_pos]), coins)
	if phase_index + 1 >= PHASES.size():
		phase_index = PHASES.size() - 1
		return go_epilogue()
	return start_at(phase_index + 1, coins)


func go_epilogue() -> Error:
	return get_tree().change_scene_to_file(EPILOGUE_SCENE)


func go_menu() -> Error:
	return get_tree().change_scene_to_file(MENU_SCENE)


func _sync_save() -> void:
	var save_node := get_node_or_null("/root/SaveSystem")
	if save_node != null:
		save_node.call("set_last_phase_index", phase_index)
		save_node.call("set_selected_class", class_id)
		save_node.call("set_selected_mode", mode)
