extends Node
## AudioDirector: musica OGG com crossfade (2 players alternados) e pool
## de SFX de arquivo, roteados nos buses Music/SFX do AudioServer
## (layout em assets/audio/default_bus_layout.tres). Volume e toggles
## moram nos buses — sliders do menu e da pausa escrevem aqui e o
## AudioServer e a fonte unica, sem tween brigando com slider.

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
var _idx_music: int = -1
var _idx_sfx: int = -1
var music_enabled: bool = true
var sfx_enabled: bool = true
var music_vol: float = 1.0 ## slider das configuracoes (0..1)
var sfx_vol: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_idx_music = AudioServer.get_bus_index("Music")
	_idx_sfx = AudioServer.get_bus_index("SFX")
	_music_a = _novo_player("Music")
	_music_b = _novo_player("Music")
	_music_atual = _music_a
	for i in range(POOL_SIZE):
		_pool.append(_novo_player("SFX"))
	var save := get_node_or_null("/root/SaveSystem")
	if save != null:
		music_enabled = bool(save.call("music_on"))
		sfx_enabled = bool(save.call("sfx_on"))
		music_vol = float(save.call("music_volume"))
		sfx_vol = float(save.call("sfx_volume"))
	set_music_enabled(music_enabled)
	set_sfx_enabled(sfx_enabled)
	set_music_volume(music_vol)
	set_sfx_volume(sfx_vol)


func _novo_player(nome_bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = nome_bus if AudioServer.get_bus_index(nome_bus) >= 0 else "Master"
	add_child(p)
	return p


## Volume linear do slider -> dB do bus (-60 = silencio pratico em 0).
func _aplicar_volume(idx: int, vol: float) -> void:
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, -60.0 if vol <= 0.01 else linear_to_db(vol))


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
	_music_atual.volume_db = -24.0
	_music_atual.play()
	if saindo.playing:
		var tw := create_tween()
		tw.tween_property(saindo, "volume_db", -80.0, CROSSFADE_SECONDS)
		tw.tween_callback(saindo.stop)
	var tw2 := create_tween()
	tw2.tween_property(_music_atual, "volume_db", 0.0, CROSSFADE_SECONDS)


func play_sfx(nome: String) -> void:
	if not sfx_enabled:
		return
	var caminho := SFX_DIR + nome + ".ogg"
	if not ResourceLoader.exists(caminho):
		caminho = SFX_DIR + nome + ".wav" ## passos gerados (gen_steps.py)
	if not ResourceLoader.exists(caminho):
		return
	var p := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.volume_db = 0.0
	p.stream = load(caminho)
	p.pitch_scale = randf_range(0.96, 1.04)
	p.play()


func set_music_enabled(value: bool) -> void:
	music_enabled = value
	if _idx_music >= 0:
		AudioServer.set_bus_mute(_idx_music, not value)


func set_sfx_enabled(value: bool) -> void:
	sfx_enabled = value
	if _idx_sfx >= 0:
		AudioServer.set_bus_mute(_idx_sfx, not value)


func set_music_volume(value: float) -> void:
	music_vol = clampf(value, 0.0, 1.0)
	_aplicar_volume(_idx_music, music_vol)


func set_sfx_volume(value: float) -> void:
	sfx_vol = clampf(value, 0.0, 1.0)
	_aplicar_volume(_idx_sfx, sfx_vol)
