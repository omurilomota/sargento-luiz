class_name SliceHud
extends CanvasLayer
## HUD da slice: vida, munição, moedas, onda/objetivo, fala de abertura,
## barra de aviso do chefe, pausa e loja mínima. process_mode ALWAYS:
## e a camada que segura a pausa (o resto do mundo congela de verdade —
## timers e spawns param junto, contrato do playtest de pausa do TS).

signal heal_requested
signal refill_requested
signal shop_left

@onready var hp_bar: ProgressBar = $Root/HPBar
@onready var hp_label: Label = $Root/HPLabel
@onready var ammo_label: Label = $Root/AmmoLabel
@onready var coins_label: Label = $Root/CoinsLabel
@onready var wave_label: Label = $Root/WaveLabel
@onready var objective_label: Label = $Root/ObjectiveLabel
@onready var boss_label: Label = $Root/BossLabel
@onready var dialogue_panel: Panel = $Root/DialoguePanel
@onready var dialogue_label: Label = $Root/DialoguePanel/DialogueLabel
@onready var pause_panel: Panel = $Root/PausePanel
@onready var shop_panel: Panel = $Root/ShopPanel
@onready var shop_coins_label: Label = $Root/ShopPanel/VBox/ShopCoinsLabel
@onready var end_label: Label = $Root/EndLabel
@onready var skills_label: Label = $Root/SkillLabel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	$Root/ShopPanel/VBox/BuyHeal.pressed.connect(func() -> void: heal_requested.emit())
	$Root/ShopPanel/VBox/BuyAmmo.pressed.connect(func() -> void: refill_requested.emit())
	$Root/ShopPanel/VBox/ShopLeave.pressed.connect(func() -> void: shop_left.emit())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		toggle_pause()


func toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	pause_panel.visible = get_tree().paused


func set_health(value: float, maximum: float) -> void:
	hp_bar.max_value = maximum
	hp_bar.value = value
	hp_label.text = "HP %d/%d" % [int(value), int(maximum)]


func set_ammo(current: int, magazine: int, weapon_name: String) -> void:
	ammo_label.text = "%s — %d/%d  [1-3/Q trocar · R recarrega]" % [weapon_name, current, magazine]


func set_coins(amount: int) -> void:
	coins_label.text = "Moedas: %d" % amount
	shop_coins_label.text = "Saldo: %d moedas" % amount


func set_wave(text: String) -> void:
	wave_label.text = text


func set_objective(text: String) -> void:
	objective_label.text = text


func set_boss(text: String) -> void:
	boss_label.text = text


func set_dialogue(text: String) -> void:
	dialogue_label.text = text
	dialogue_panel.visible = text != ""


func show_shop(value: bool) -> void:
	shop_panel.visible = value


func set_skills(text: String) -> void:
	skills_label.text = text


func set_end(text: String) -> void:
	end_label.text = text
	end_label.visible = text != ""
