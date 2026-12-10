extends Node
## Save persistente (user://) — substitui o localStorage do TS mantendo
## o contrato: fases fechadas e a ultima fase jogada sobrevivem ao
## restart. Schema versionado; formato invalido descarta limpo (nunca
## explode longe da causa, como os 5 guardas do saveSystem.ts).

const SAVE_PATH := "user://sargento_luiz_save.json"
const SAVE_VERSION := 1

var data: Dictionary = {}


func _ready() -> void:
	load_data()


func _padrao() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"phases_cleared": [],
		"last_phase": "",
		"bank_coins": 0,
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
