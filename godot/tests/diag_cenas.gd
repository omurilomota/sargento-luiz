extends Node
## Diagnóstico de cenas (revisão): instancia cada cena NA ÁRVORE (o
## _ready roda e deduplica) e reporta irmãos duplicados restantes e
## caminhos obrigatórios ausentes.
##   godot --headless --path godot res://tests/diag_cenas.tscn

const CAMINHOS_MENU := ["ClassPreview", "Footer/EnterLabel", "SettingsPanel", "CreditsPanel"]
const CAMINHOS_NIVEL := ["Walls", "Player", "Player/Body", "Player/BodyAnim", "HUD",
	"HUD/Root/HPBar", "HUD/Root/ShopPanel", "HUD/Root/DialoguePanel"]
const CAMINHOS_PLAYER := ["Body", "BodyAnim", "WeaponController", "Camera2D"]


func _varrer(no: Node, cena: String, caminho: String) -> void:
	var vistos := {}
	for filho in no.get_children():
		var chave := filho.name + "|" + filho.get_class()
		vistos[chave] = int(vistos.get(chave, 0)) + 1
		if vistos[chave] == 2:
			print("DUPLICADO ", cena, " ", caminho, " -> ", filho.name,
				" (", filho.get_class(), ")")
	for filho in no.get_children():
		_varrer(filho, cena, caminho + "/" + String(filho.name))


func _checar(caminho_cena: String, obrigatorios: Array) -> void:
	var packed: PackedScene = load(caminho_cena)
	if packed == null:
		print("FALTA-CENA ", caminho_cena)
		return
	var raiz := packed.instantiate()
	add_child(raiz)
	await get_tree().process_frame
	await get_tree().physics_frame
	for ob in obrigatorios:
		if raiz.get_node_or_null(String(ob)) == null:
			print("FALTA-NO ", caminho_cena, " -> ", String(ob))
	_varrer(raiz, caminho_cena, raiz.name)
	raiz.queue_free()
	await get_tree().process_frame


func _ready() -> void:
	await get_tree().process_frame
	await _checar("res://scenes/boot/main.tscn", CAMINHOS_MENU)
	await _checar("res://scenes/ui/epilogue.tscn", ["Portrait", "Body", "Chip"])
	await _checar("res://scenes/player/player.tscn", CAMINHOS_PLAYER)
	await _checar("res://scenes/enemies/enemy.tscn", ["Body", "BodyAnim", "CollisionShape2D"])
	await _checar("res://scenes/bosses/boss.tscn", ["Body", "BodyAnim", "CollisionShape2D"])
	await _checar("res://scenes/objects/prop.tscn", ["Body", "CollisionShape2D"])
	var niveis := ["cidade_ruinas", "rodovia", "floresta", "hospital", "caverna",
		"fabrica", "trens", "ponte", "pantano", "refinaria", "subestacao",
		"vulcao", "porto", "castelo", "espaco", "bunker"]
	for nome in niveis:
		await _checar("res://scenes/levels/%s.tscn" % nome, CAMINHOS_NIVEL)
	print("DIAG CENAS FIM")
	get_tree().quit(0)
