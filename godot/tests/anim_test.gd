extends Node
## Teste da animacao corporal (headless): andando, o balanco do passo
## oscila e a fase avanca; parado, a fase congela (so respira); dash
## deixa fantasmas que somem em ~0,22s.
##   godot --headless --path godot res://tests/anim_test.tscn

var _falhas: Array[String] = []


func _check(cond: bool, label: String) -> void:
	if cond:
		print("OK   ", label)
	else:
		_falhas.append(label)
		print("FALHA ", label)


func _ready() -> void:
	await get_tree().process_frame
	var cena: PackedScene = load("res://scenes/levels/cidade_ruinas.tscn")
	var nivel: Node2D = cena.instantiate()
	add_child(nivel)
	await get_tree().physics_frame
	nivel.call("skip_intro")
	await get_tree().physics_frame
	var player := nivel.get_node("Player") as Node2D
	var anim: Node = player.get_node("BodyAnim")
	var corpo := player.get_node("Body") as Sprite2D
	_check(anim != null and corpo != null, "BodyAnim presente no player")

	var fase0 := float(anim.get("step_phase"))
	var maior_desvio := 0.0
	Input.action_press("move_right")
	for i in range(40):
		await get_tree().physics_frame
		maior_desvio = maxf(maior_desvio, corpo.position.length())
	Input.action_release("move_right")
	_check(float(anim.get("step_phase")) > fase0 + 1.0, "fase do passo avanca andando")
	_check(maior_desvio > 0.8, "corpo balanca andando (desvio %.2f)" % maior_desvio)
	_check(bool(anim.get("moving")), "anim registra movimento")

	for i in range(15):
		await get_tree().physics_frame
	var fase_parada := float(anim.get("step_phase"))
	for i in range(20):
		await get_tree().physics_frame
	_check(not bool(anim.get("moving")), "anim registra parada")
	_check(absf(float(anim.get("step_phase")) - fase_parada) < 0.001,
		"fase do passo congela parado")

	# Dash: fantasmas aparecem durante o dash e somem depois.
	var filhos_antes := get_child_count()
	Input.action_press("move_right")
	Input.action_press("dash")
	for i in range(16):
		await get_tree().physics_frame
	Input.action_release("dash")
	Input.action_release("move_right")
	_check(get_child_count() > filhos_antes, "dash deixa fantasmas no mundo")
	await get_tree().create_timer(0.6).timeout
	_check(get_child_count() <= filhos_antes + 1, "fantasmas somem apos o dash")

	# Boca da arma: o marcador gira com a mira e fica a 24px na direcao dela.
	var muzzle := player.get_node("Muzzle") as Marker2D
	var esperado := (player.get_global_mouse_position() - player.global_position).normalized()
	var obtido := (muzzle.global_position - player.global_position).normalized()
	_check(esperado.length() > 0.5 and obtido.angle_to(esperado) < 0.09,
		"boca da arma aponta para a mira")
	_check(absf(muzzle.global_position.distance_to(player.global_position) - 24.0) < 2.0,
		"boca da arma a 24px do centro")

	if _falhas.is_empty():
		print("ANIM TEST GODOT OK")
		get_tree().quit(0)
	else:
		push_error("ANIM TEST GODOT FALHAS: %d" % _falhas.size())
		get_tree().quit(1)
