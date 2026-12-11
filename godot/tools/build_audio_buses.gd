extends SceneTree
## Gera assets/audio/default_bus_layout.tres com os buses Music e SFX
## (Master -> Music, Master -> SFX). Rodar uma vez / ao mudar os buses:
##   godot --headless --path godot --script res://tools/build_audio_buses.gd

func _init() -> void:
	for nome in ["Music", "SFX"]:
		var idx := AudioServer.get_bus_index(nome)
		while idx != -1:
			AudioServer.remove_bus(idx)
			idx = AudioServer.get_bus_index(nome)
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
	AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, "SFX")
	AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var layout := AudioServer.generate_bus_layout()
	var erro := ResourceSaver.save(layout, "res://assets/audio/default_bus_layout.tres")
	print("BUS LAYOUT: ", "OK" if erro == OK else "ERRO %d" % erro)
	quit(0 if erro == OK else 1)
