extends Node
## Save persistente (user://) — substitui o localStorage do TS mantendo
## o contrato: fases fechadas e a ultima fase jogada sobrevivem ao
## restart. Schema versionado; formato invalido descarta limpo (nunca
## explode longe da causa, como os 5 guardas do saveSystem.ts).

const SAVE_PATH := "user://sargento_luiz_save.json"
const SAVE_VERSION := 2 ## v2: classe/modo escolhidos, ultima fase (indice) e toggles

var data: Dictionary = {}


func _ready() -> void:
	load_data()
	_migrar_do_ts_web()


## Migracao uma vez do save do TS web (localStorage 'luiz.save'):
## fase/score/moedas viram o progresso inicial do Godot. So na web e
## so quando ainda nao ha progresso nativo (nunca sobrescreve save Godot).
func _migrar_do_ts_web() -> void:
	if not OS.has_feature("web"):
		return
	var bruta: Variant = null
	var bridge := Engine.get_singleton("JavaScriptBridge")
	if bridge != null:
		bruta = bridge.call("eval", "localStorage.getItem('luiz.save')")
	if bruta == null or String(bruta) == "":
		return
	var parsed: Variant = JSON.parse_string(String(bruta))
	if not (parsed is Dictionary):
		return
	if has_progress():
		return
	var ts: Dictionary = parsed
	data["last_phase_index"] = clampi(int(ts.get("phase", 0)), 0, 15)
	data["last_phase"] = "migrado_ts"
	data["bank_coins"] = int(ts.get("coins", 0))
	data["best_score"] = int(ts.get("score", 0))
	save_data()


func _padrao() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"phases_cleared": [],
		"last_phase": "",
		"last_phase_index": 0,
		"bank_coins": 0,
		"selected_class": "soldado",
		"selected_mode": "campaign",
		"music_on": true,
		"sfx_on": true,
		"music_vol": 1.0,
		"sfx_vol": 1.0,
		"achievements": [],
		"best_score": 0,
		"diary": [],
		"counters": {},
	}


func load_data() -> void:
	data = _padrao()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var bruta := FileAccess.get_file_as_string(SAVE_PATH)
	if not bruta.strip_edges().begins_with("{\""):
		return
	var parsed: Variant = JSON.parse_string(bruta)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	if int(d.get("version", 0)) != SAVE_VERSION:
		return
	for chave in _padrao().keys():
		if d.has(chave):
			data[chave] = d[chave]
	if typeof(data["phases_cleared"]) != TYPE_ARRAY:
		data["phases_cleared"] = []


func save_data() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))


func record_phase_cleared(map_key: String) -> void:
	var lista: Array = data["phases_cleared"]
	if not lista.has(map_key):
		lista.append(map_key)
	data["last_phase"] = map_key
	save_data()


func cleared_count() -> int:
	return (data["phases_cleared"] as Array).size()


func has_progress() -> bool:
	return cleared_count() > 0 or String(data.get("last_phase", "")) != ""


## --- escolhas do menu (persistidas como no TS: classe via saveClass) ---

func selected_class() -> String:
	return String(data.get("selected_class", "soldado"))


func set_selected_class(class_id: String) -> void:
	data["selected_class"] = class_id
	save_data()


func selected_mode() -> String:
	return String(data.get("selected_mode", "campaign"))


func set_selected_mode(mode: String) -> void:
	data["selected_mode"] = mode
	save_data()


func last_phase_index() -> int:
	return clampi(int(data.get("last_phase_index", 0)), 0, 15)


func set_last_phase_index(index: int) -> void:
	data["last_phase_index"] = clampi(index, 0, 15)
	save_data()


func music_on() -> bool:
	return bool(data.get("music_on", true))


func set_music_on(value: bool) -> void:
	data["music_on"] = value
	save_data()


func sfx_on() -> bool:
	return bool(data.get("sfx_on", true))


func set_sfx_on(value: bool) -> void:
	data["sfx_on"] = value
	save_data()


func music_volume() -> float:
	return clampf(float(data.get("music_vol", 1.0)), 0.0, 1.0)


func set_music_volume(value: float) -> void:
	data["music_vol"] = clampf(value, 0.0, 1.0)
	save_data()


func sfx_volume() -> float:
	return clampf(float(data.get("sfx_vol", 1.0)), 0.0, 1.0)


func set_sfx_volume(value: float) -> void:
	data["sfx_vol"] = clampf(value, 0.0, 1.0)
	save_data()


## --- conquistas, recordes, diario e contadores (meta-sistemas) ---

func achievements() -> Array:
	var lista: Array = data.get("achievements", [])
	return lista if lista is Array else []


func add_achievement(id: String) -> bool:
	var lista := achievements()
	if lista.has(id):
		return false
	lista.append(id)
	data["achievements"] = lista
	save_data()
	return true


func best_score() -> int:
	return int(data.get("best_score", 0))


func set_best_score(value: int) -> void:
	if value > best_score():
		data["best_score"] = value
		save_data()


func add_counter(chave: String, n: int = 1) -> int:
	var contadores: Dictionary = data.get("counters", {})
	var total := int(contadores.get(chave, 0)) + n
	contadores[chave] = total
	data["counters"] = contadores
	save_data()
	return total


func get_counter(chave: String) -> int:
	var contadores: Dictionary = data.get("counters", {})
	return int(contadores.get(chave, 0))


func add_diary(texto: String) -> void:
	var diario: Array = data.get("diary", [])
	diario.append({"t": int(Time.get_unix_time_from_system()), "texto": texto})
	while diario.size() > 50:
		diario.remove_at(0)
	data["diary"] = diario
	save_data()


func diary_entries() -> Array:
	var diario: Array = data.get("diary", [])
	return diario if diario is Array else []
