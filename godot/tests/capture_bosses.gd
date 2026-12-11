extends Node
## Folha-contato dos 17 chefes com os sprites novos (conferencia visual).
## EM JANELA, --resolution 1280x720. Salva em user://bosses_capture.png.

const BOSS_SCENE: PackedScene = preload("res://scenes/bosses/boss.tscn")
const NOMES: Array[String] = [
	"vigia", "sentinel", "mothership", "nucleo", "transformador",
	"torre", "pedagiario", "maquinista", "capitao", "cirurgiao",
	"crystalQueen", "infernoPrime", "rogerioInf", "alphaWolf",
	"leviathan", "gargula", "reiMutante",
]


func _ready() -> void:
	await get_tree().process_frame
	for i in range(NOMES.size()):
		var b: Node2D = BOSS_SCENE.instantiate()
		b.set("data", load("res://data/bosses/%s.tres" % NOMES[i]))
		add_child(b)
		b.global_position = Vector2(150.0 + float(i % 5) * 240.0,
			130.0 + float(i / 5) * 200.0)
		b.set_physics_process(false)
	var cam := Camera2D.new()
	cam.position = Vector2(630, 430)
	cam.zoom = Vector2(0.62, 0.62)
	add_child(cam)
	cam.make_current()
	for i in range(30):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var erro := img.save_png("user://bosses_capture.png")
	print("CAPTURE BOSSES erro=", erro)
	get_tree().quit(0 if erro == OK else 1)
