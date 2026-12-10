extends CPUParticles2D
## Fagulha de impacto: emite uma vez e se libera. Sem pool ainda — o
## pool entra quando a contagem de ondas do slice exigir (Sprint 2).


func _ready() -> void:
	emitting = true
	get_tree().create_timer(0.6).timeout.connect(queue_free)
