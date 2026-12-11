extends Node
## Registra as acoes do InputMap em tempo de boot. O projeto ainda nao
## tem o mapa desenhado no editor; concentrar aqui mantem um unico lugar
## para trocar tecla (a decisao de design do Sprint 1, nao do jogador).
## Apos a slice, estas acoes sao fixadas em project.godot pelo editor.


func _ready() -> void:
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("move_up", KEY_W)
	_add_key("move_down", KEY_S)
	# P2 (LOCAL 2P, como no TS): setas movem/miram, L atira.
	_add_key("p2_move_left", KEY_LEFT)
	_add_key("p2_move_right", KEY_RIGHT)
	_add_key("p2_move_up", KEY_UP)
	_add_key("p2_move_down", KEY_DOWN)
	_add_key("p2_shoot", KEY_L)
	_add_key("dash", KEY_SPACE)
	_add_key("shield", KEY_E)
	_add_key("fury", KEY_F)
	_add_key("reload", KEY_R)
	_add_key("weapon_prev", KEY_Q)
	_add_key("sheet", KEY_TAB)
	_add_key("medkit", KEY_H)
	_add_key("music", KEY_M)
	_add_key("sfx", KEY_S)
	_add_key("options", KEY_O)
	_add_key("pause", KEY_ESCAPE)
	for i in range(1, 10):
		_add_key("weapon_%d" % i, KEY_1 + (i - 1))
	_add_mouse("shoot", MOUSE_BUTTON_LEFT)
	_add_key("advance", KEY_ENTER)
	_add_key("advance", KEY_KP_ENTER)


func _add_key(action: StringName, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)


func _add_mouse(action: StringName, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)
