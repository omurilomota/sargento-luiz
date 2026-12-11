extends Node
## Conquistas persistentes (achievements.ts do TS, lista enxuta do beta):
## eventos dos niveis chamam registrar_*; desbloqueio grava no save,
## toca o SFX e avisa o HUD via sinal (toast).

signal unlocked(id: String, nome: String)

const DEFS := {
	"first_kill": "Primeiro abate",
	"kills_100": "100 abates",
	"boss_kill": "Carrasco",
	"first_phase": "Primeira fase fechada",
	"campaign_clear": "Campanha completa",
	"hardcore_clear": "Hardcore limpo",
	"score_1000": "Mil pontos",
	"first_buy": "Primeira compra",
}


func _save() -> Node:
	return get_node_or_null("/root/SaveSystem")


func registrar_abate(pontos: int, foi_chefe: bool) -> void:
	var save := _save()
	if save == null:
		return
	var total := int(save.call("add_counter", "kills", 1))
	if total >= 1:
		_desbloquear("first_kill")
	if total >= 100:
		_desbloquear("kills_100")
	if foi_chefe:
		_desbloquear("boss_kill")
	var run := get_node_or_null("/root/RunState")
	var score_total := int(run.get("score")) if run != null else pontos
	if score_total >= 1000:
		_desbloquear("score_1000")


func registrar_fase(map_key: String, foi_hardcore: bool) -> void:
	var save := _save()
	if save == null:
		return
	var fechadas := int(save.call("cleared_count"))
	if fechadas >= 1:
		_desbloquear("first_phase")
	if fechadas >= 16:
		_desbloquear("campaign_clear")
	if foi_hardcore:
		_desbloquear("hardcore_clear")
	save.call("add_diary", "%s fechada" % map_key)


func registrar_compra() -> void:
	_desbloquear("first_buy")


func _desbloquear(id: String) -> void:
	var save := _save()
	if save == null or not bool(save.call("add_achievement", id)):
		return
	var nome := String(DEFS.get(id, id))
	unlocked.emit(id, nome)
	var audio := get_node_or_null("/root/AudioDirector")
	if audio != null:
		audio.call("play_sfx", "achievement")
