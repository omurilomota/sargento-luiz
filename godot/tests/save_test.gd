extends Node
## Teste do save (Sprint 4): grava uma fase de teste, recarrega do disco
## e confere; limpa a chave de teste ao fim. Formato invalido tambem e
## coberto: JSON quebrado volta ao padrao sem crashar.
##   godot --headless --path godot res://tests/save_test.tscn

var _falhas: Array[String] = []


func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK   ", label)
	else:
		_falhas.append(label)
		print("FALHA ", label)


func _ready() -> void:
	SaveSystem.record_phase_cleared("__teste_save__")
	SaveSystem.load_data()
	var lista: Array = SaveSystem.data["phases_cleared"]
	_check(lista.has("__teste_save__"), "fase gravada persiste apos reload do disco")
	_check(String(SaveSystem.data["last_phase"]) == "__teste_save__", "last_phase persiste")

	# Limpeza: remove a chave de teste e regrava o save limpo.
	lista.erase("__teste_save__")
	SaveSystem.data["last_phase"] = ""
	SaveSystem.save_data()

	# JSON invalido nao pode explodir (contrato dos guardas do TS).
	var f := FileAccess.open("user://sargento_luiz_save.json", FileAccess.WRITE)
	f.store_string("{isto nao e json")
	f = null
	SaveSystem.load_data()
	_check(int(SaveSystem.data["version"]) == 2, "save corrompido volta ao padrao limpo (v2)")
	_check(String(SaveSystem.data["selected_class"]) == "soldado", "padrao limpo traz a classe SOLDADO")

	if _falhas.is_empty():
		print("SAVE TEST GODOT OK")
		get_tree().quit(0)
	else:
		push_error("SAVE TEST GODOT FALHAS: %d" % _falhas.size())
		get_tree().quit(1)
