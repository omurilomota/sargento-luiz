extends Node
## AudioDirector: musica OGG com crossfade (2 players alternados) e pool
## de SFX de arquivo. Substitui o audio.ts do TS (arquivo primeiro,
## properties — o fallback procedural nao migra: som novo vem de arquivo).
## Toggles M/S moram no save; o menu avisa aqui via set_*_enabled.

const MUSIC_DIR := "res://assets/audio/music/"
const SFX_DIR := "res://assets/audio/sfx/"
const POOL_SIZE := 8
const CROSSFADE_SECONDS := 1.2

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_atual: AudioStreamPlayer
var _track_atual: String = ""
var _pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var music_enabled: bool = true
var sfx_enabled: bool = true
var music_vol: float = 1.0 ## slider das configuracoes (0..1)
var sfx_vol: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_a = _novo_player()
	_music_b = _novo_player()
	_music_atual = _music_a
	for i in range(POOL_SIZE):
		_pool.append(_novo_player())
	var save := get_node_or_null("/root/SaveSystem")
	if save != null:
		music_enabled = bool(save.call("music_on"))
		sfx_enabled = bool(save.call("sfx_on"))
		music_vol = float(save.call("music_volume"))
		sfx_vol = float(save.call("sfx_volume"))


func _music_db() -> float:
	return linear_to_db(maxf(music_vol, 0.001)) if music_enabled else -80.0


func _sfx_db() -> float:
	return linear_to_db(maxf(sfx_vol, 0.001))


func _novo_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	add_child(p)
	return p


func play_music(track: String) -> void:
	if track == _track_atual:
		return
	_track_atual = track
	var caminho := MUSIC_DIR + track + ".ogg"
	if not ResourceLoader.exists(caminho):
		push_warning("AudioDirector: faixa ausente " + caminho)
		return
	var stream := load(caminho) as AudioStreamOggVorbis
	if stream != null:
		stream.loop = true
	var saindo := _music_atual
	_music_atual = _music_b if _music_atual == _music_a else _music_a
	_music_atual.stream = stream
	_music_atual.volume_db = _music_db() - 24.0
	_music_atual.play()
	if saindo.playing:
		var tw := create_tween()
		tw.tween_property(saindo, "volume_db", -80.0, CROSSFADE_SECONDS)
		tw.tween_callback(saindo.stop)
	var tw2 := create_tween()
	tw2.tween_property(_music_atual, "volume_db", _music_db(), CROSSFADE_SECONDS)


func play_sfx(nome: String) -> void:
	if not sfx_enabled:
		return
	var caminho := SFX_DIR + nome + ".ogg"
	if not ResourceLoader.exists(caminho):
		return
	var p := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.volume_db = _sfx_db()
	p.stream = load(caminho)
	p.pitch_scale = randf_range(0.96, 1.04)
	p.play()


func set_music_enabled(value: bool) -> void:
	music_enabled = value
	if _music_atual != null and _music_atual.playing:
		_music_atual.volume_db = _music_db()


func set_sfx_enabled(value: bool) -> void:
	sfx_enabled = value


func set_music_volume(value: float) -> void:
	music_vol = clampf(value, 0.0, 1.0)
	if _music_atual != null and _music_atual.playing and music_enabled:
		_music_atual.volume_db = _music_db()


func set_sfx_volume(value: float) -> void:
	sfx_vol = clampf(value, 0.0, 1.0)
