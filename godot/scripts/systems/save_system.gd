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
	if bruta == null or str(bruta) == "":
		return
	var parsed: Variant = JSON.parse_string(str(bruta))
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
		"grain_on": true,
		"music_vol": 1.0,
		"sfx_vol": 1.0,
		"achievements": [],
		"best_score": 0,
		"diary": [],
		"counters": {},
		"owned_weapons": [0],
		"owned_skins": [0],
		"pieces_owned": [],
		"lembrancas_owned": [],
		"lembrancas_equipped": [],
		"backpack": {},
		"story_flags": [],
		"skin_idx": 0,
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
	return cleared_count() > 0 or str(data.get("last_phase", "")) != ""


## --- escolhas do menu (persistidas como no TS: classe via saveClass) ---

func selected_class() -> String:
	return str(data.get("selected_class", "soldado"))


func set_selected_class(class_id: String) -> void:
	data["selected_class"] = class_id
	save_data()


func selected_mode() -> String:
	return str(data.get("selected_mode", "campaign"))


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


func grain_on() -> bool:
	return bool(data.get("grain_on", true))


func set_grain_on(value: bool) -> void:
	data["grain_on"] = value
	save_data()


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


func owned_weapons() -> Array:
	var lista: Array = data.get("owned_weapons", [0])
	var limpa: Array = []
	for i in lista:
		var idx := int(i)
		if idx >= 0 and idx <= 12 and not limpa.has(idx):
			limpa.append(idx)
	if limpa.is_empty():
		limpa = [0]
	limpa.sort()
	return limpa


func set_owned_weapons(lista: Array) -> void:
	data["owned_weapons"] = lista
	save_data()


func owned_skins() -> Array:
	var lista: Array = data.get("owned_skins", [0])
	var limpa: Array = []
	for i in lista:
		var idx := int(i)
		if idx >= 0 and idx <= 2 and not limpa.has(idx):
			limpa.append(idx)
	if limpa.is_empty():
		limpa = [0]
	limpa.sort()
	return limpa


func set_owned_skins(lista: Array) -> void:
	data["owned_skins"] = lista
	save_data()


func pieces_owned() -> Array:
	var lista: Array = data.get("pieces_owned", [])
	return lista if lista is Array else []


func set_pieces_owned(lista: Array) -> void:
	data["pieces_owned"] = lista
	save_data()


const LEMBRANCA_IDS: Array[String] = ["cracha_arthur", "radio_vale", "coleira_bala"]


func _lembrancas_filtradas(chave: String) -> Array:
	var lista: Array = data.get(chave, [])
	var limpa: Array = []
	if lista is Array:
		for item in lista:
			var id := str(item)
			if LEMBRANCA_IDS.has(id) and not limpa.has(id):
				limpa.append(id)
	return limpa


## Lembranças da Travessia: posse e equipamento (slots = 3, regra no nível).
func lembrancas_owned() -> Array:
	return _lembrancas_filtradas("lembrancas_owned")


func set_lembrancas_owned(lista: Array) -> void:
	data["lembrancas_owned"] = lista
	save_data()


func lembrancas_equipped() -> Array:
	return _lembrancas_filtradas("lembrancas_equipped")


func set_lembrancas_equipped(lista: Array) -> void:
	data["lembrancas_equipped"] = lista
	save_data()


const BACKPACK_MAX := 8


func backpack_stacks() -> int:
	var b: Dictionary = data.get("backpack", {})
	var total := 0
	for k in b.keys():
		total += int(b[k])
	return total


## Ocupa 1 slot da mochila (V3: 8 pilhas). False se cheia — o cache fica.
func backpack_add(kind: String) -> bool:
	if backpack_stacks() >= BACKPACK_MAX:
		return false
	var b: Dictionary = data.get("backpack", {})
	b[kind] = int(b.get(kind, 0)) + 1
	data["backpack"] = b
	save_data()
	return true


## Libera 1 pilha do tipo (ex.: medkit usado). False se não tem.
func backpack_remove(kind: String) -> bool:
	var b: Dictionary = data.get("backpack", {})
	var atual := int(b.get(kind, 0))
	if atual <= 0:
		return false
	if atual == 1:
		b.erase(kind)
	else:
		b[kind] = atual - 1
	data["backpack"] = b
	save_data()
	return true


## Morrer larga a mochila onde caiu: pilhas se perdem, o mundo fica com o resto.
func backpack_clear() -> void:
	data["backpack"] = {}
	save_data()


func has_flag(flag: String) -> bool:
	var flags: Array = data.get("story_flags", [])
	return flags.has(flag) if flags is Array else false


func add_flag(flag: String) -> void:
	var flags: Array = data.get("story_flags", [])
	if not (flags is Array):
		flags = []
	if not flags.has(flag):
		flags.append(flag)
		data["story_flags"] = flags
		save_data()


func skin_idx() -> int:
	return clampi(int(data.get("skin_idx", 0)), 0, 2)


func set_skin_idx(idx: int) -> void:
	data["skin_idx"] = clampi(idx, 0, 2)
	save_data()
