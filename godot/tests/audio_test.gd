extends Node
## Teste do audio por buses (headless): buses Music/SFX existem, os
## players estao roteados neles e o slider escreve volume/mute no bus.
##   godot --headless --path godot res://tests/audio_test.tscn

var _falhas: Array[String] = []


func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK   ", label)
	else:
		_falhas.append(label)
		print("FALHA ", label)


func _ready() -> void:
	await get_tree().process_frame
	var idx_music := AudioServer.get_bus_index("Music")
	var idx_sfx := AudioServer.get_bus_index("SFX")
	_check(idx_music >= 0, "bus Music existe no layout")
	_check(idx_sfx >= 0, "bus SFX existe no layout")
	var audio := get_node_or_null("/root/AudioDirector")
	_check(audio != null, "AudioDirector presente")
	if audio != null:
		var player_musica := audio.get("_music_a") as AudioStreamPlayer
		_check(player_musica != null and player_musica.bus == "Music",
			"player de musica roteado no bus Music")
		audio.call("set_music_volume", 0.5)
		_check(absf(AudioServer.get_bus_volume_db(idx_music) + 6.02) < 0.15,
			"slider de musica a 50% vira -6dB no bus")
		audio.call("set_sfx_volume", 0.25)
		_check(absf(AudioServer.get_bus_volume_db(idx_sfx) + 12.04) < 0.15,
			"slider de efeitos a 25% vira -12dB no bus")
		audio.call("set_music_volume", 0.0)
		_check(AudioServer.get_bus_volume_db(idx_music) <= -59.0,
			"volume zero silencia o bus de musica")
		audio.call("set_music_volume", 1.0)
		audio.call("set_sfx_volume", 1.0)

	if _falhas.is_empty():
		print("AUDIO TEST GODOT OK")
		get_tree().quit(0)
	else:
		push_error("AUDIO TEST GODOT FALHAS: %d" % _falhas.size())
		get_tree().quit(1)
