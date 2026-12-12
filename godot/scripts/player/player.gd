class_name Player
extends CharacterBody2D
## Jogador P1: move com WASD, mira com o mouse, dash da invulnerabilidade
## curta. A pose do corpo vem da familia da arma equipada (as 6 poses do
## Kenney nao sao frames de animacao — o corpo gira para a mira).

signal died
signal health_changed(value: float, maximum: float)
signal skills_changed(text: String)
signal shield_changed(charges: int, maximum: int)
signal medkits_changed(count: int)

const POSE_NAMES := ["stand", "hold", "gun", "machine", "silencer", "reload"]
const BASE_SPEED := 230.0
const SLICE_WEAPONS := [
	"res://data/weapons/pistola.tres",
	"res://data/weapons/shotgun.tres",
	"res://data/weapons/metralhadora.tres",
	"res://data/weapons/sniper.tres",
	"res://data/weapons/laser.tres",
	"res://data/weapons/rpg.tres",
	"res://data/weapons/raios.tres",
	"res://data/weapons/gel.tres",
	"res://data/weapons/granada.tres",
	"res://data/weapons/mina.tres",
	"res://data/weapons/bfg.tres",
	"res://data/weapons/mquebrada.tres",
	"res://data/weapons/destruidor.tres",
]

@export var speed: float = 230.0
@export var max_health: float = 100.0
## LOCAL 2P: instancia marcada como P2 usa setas + L (sem skills/troca de
## arma), mira para onde anda — como o P2 do TS (angle inicial PI).
@export var is_p2: bool = false

var health: float = 100.0
var dead: bool = false

var _invuln_left: float = 0.0
var _flash_left: float = 0.0
var _dash_left: float = 0.0
var _dash_cd_left: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _poses: Dictionary = {}
var class_data: ClassData = null ## classe aplicada (menu) — ver apply_class()
var _aim_dir: Vector2 = Vector2.LEFT ## mira persistida do P2 (ultima direcao)

# Skills: escudo com cargas (bloqueia 1 golpe por carga) e furia com gate
# de historia (desbloqueia na Fabrica — PhaseLevel chama unlock_fury()).
var shield_charges: int = 3
var shield_max: int = 3 ## 3 + upgrades de loja (RunState.up_shield)
var fury_unlocked: bool = false
var badge_left: float = 0.0 ## segundos de disfarce com o crachá roubado (Travessia)
var _shield_active_left: float = 0.0
var _shield_recharge_left: float = 0.0
var _passo_acum: float = 0.0 ## distância desde o último som de passo
var _fury_active_left: float = 0.0
var _fury_cd_left: float = 0.0

@onready var body: Sprite2D = $Body
var _corpo_mantido: Sprite2D = null ## Body sobrevivente da dedup (o que está na árvore)
var _ctrl_mantido: Node = null ## WeaponController sobrevivente da dedup
@onready var anim: BodyAnim = $BodyAnim
@onready var controller: WeaponController = $WeaponController
@onready var _hud: Node = get_node_or_null("../HUD")


## Loja aberta congela o jogador (estado shop do TS não atira nem anda).
func _loja_aberta() -> bool:
	if _hud == null:
		return false
	var painel = _hud.get("shop_panel")
	return painel != null and (painel as CanvasItem).visible

const SKIN_TINTS: Array[Color] = [Color.WHITE, Color(1.15, 0.95, 0.8), Color(0.8, 0.9, 1.2)]
var _skin_tint: Color = Color.WHITE


## Índices possuídos no save (meta persistente, como o TS).
func _armas_do_save() -> Array:
	var save := get_node_or_null("/root/SaveSystem")
	var possui: Array = save.call("owned_weapons") if save != null else [0]
	var armas: Array = []
	for i in range(SLICE_WEAPONS.size()):
		if possui.has(i):
			armas.append(load(SLICE_WEAPONS[i]))
	if armas.is_empty():
		armas.append(load(SLICE_WEAPONS[0]))
	return armas


## Reconstrói o arsenal só com as possuídas; equipa a recém-comprada.
func apply_owned_weapons(novo_idx: int = -1) -> void:
	controller.setup(_armas_do_save())
	if novo_idx >= 0:
		var save := get_node_or_null("/root/SaveSystem")
		var possui: Array = save.call("owned_weapons") if save != null else [0]
		var pos := possui.find(novo_idx)
		if pos >= 0:
			controller.switch_to(pos)
	body.texture = _poses.get(controller.current().pose, body.texture) \
		if controller.current() != null else body.texture


## Skin cosmética (tint persistida no save, trocada na pausa).
func apply_skin(idx: int) -> void:
	_skin_tint = SKIN_TINTS[clampi(idx, 0, 2)]
	body.modulate = _skin_tint
	var save := get_node_or_null("/root/SaveSystem")
	if save != null:
		save.call("set_skin_idx", clampi(idx, 0, 2))


## Cenas packadas fora do editor duplicam os filhos da instância
## (dois Body, dois WeaponController...). O loader pode listar o mesmo
## nó duas vezes e uma das cópias fica fora da árvore (fantasma):
## manter a primeira palavra cega escondia o jogador (playtest da
## Rodovia). A regra agora: por nome+classe, mantém o duplicado que
## ESTÁ na árvore; os demais viram inertes (nunca removidos — remover
## apagava o nó mantido junto).
func _deduplicar_filhos() -> void:
	var grupos := {}
	for f in get_children():
		var chave := f.name + "|" + f.get_class()
		if not grupos.has(chave):
			grupos[chave] = []
		(grupos[chave] as Array).append(f)
	for chave in grupos.keys():
		var unicos: Array = []
		for f in grupos[chave]:
			if not unicos.has(f):
				unicos.append(f)
		if unicos.size() <= 1:
			if unicos.size() == 1 and (unicos[0] is Sprite2D) \
					and String(unicos[0].name) == "Body":
				_corpo_mantido = unicos[0] as Sprite2D
			continue
		var mantido: Node = null
		for f in unicos:
			if (f as Node).is_inside_tree():
				mantido = f
				break
		if mantido == null:
			mantido = unicos[0]
		if mantido is Sprite2D and String(mantido.name) == "Body":
			_corpo_mantido = mantido as Sprite2D
		elif String(mantido.name) == "WeaponController":
			_ctrl_mantido = mantido
		for f in unicos:
			if f == mantido:
				continue
			if f is Sprite2D:
				(f as Sprite2D).visible = false
			elif f is CollisionShape2D:
				(f as CollisionShape2D).disabled = true
			elif f is Camera2D:
				(f as Camera2D).enabled = false
			else:
				(f as Node).process_mode = Node.PROCESS_MODE_DISABLED


func _ready() -> void:
	_deduplicar_filhos()
	# O get_node pode cair numa cópia fantasma; vale o Body da dedup.
	body = _corpo_mantido if _corpo_mantido != null \
		else get_node_or_null("Body") as Sprite2D
	if body != null:
		body.visible = true
		if anim != null and anim.sprite != body:
			# BodyAnim ligou na cópia errada antes da dedup — religa.
			anim.sprite = body
			anim._base_pos = body.position
			anim._base_scale = body.scale
			anim._base_tex = body.texture
	if anim == null:
		anim = get_node_or_null("BodyAnim") as BodyAnim
	if _ctrl_mantido != null:
		controller = _ctrl_mantido as WeaponController
	health = max_health
	apply_class_by_id(_classe_do_run())
	apply_run_upgrades()
	for key in POSE_NAMES:
		if not _poses.has(key):
			_poses[key] = load("res://assets/sprites/player/manBlue_%s.png" % key)
	controller.setup(_armas_do_save())
	body.texture = _poses.get("gun", body.texture)
	var save_skin := get_node_or_null("/root/SaveSystem")
	if save_skin != null:
		_skin_tint = SKIN_TINTS[clampi(int(save_skin.call("skin_idx")), 0, 2)]
	body.modulate = _skin_tint
	health_changed.emit(health, max_health)
	_emit_skills()


## Ponta da arma no mundo: local do sprite (27px na textura * escala do
## corpo) transformado pela pose atual — bob/sway/recoil incluidos, sem
## depender de caminho de no nas copias instanciadas das fases.
func _posicao_boca() -> Vector2:
	return body.to_global(Vector2(27, 0))


func _sfx(slug: String) -> void:
	var audio := get_node_or_null("/root/AudioDirector")
	if audio != null:
		audio.call("play_sfx", slug)


func _eh_hardcore() -> bool:
	var run := get_node_or_null("/root/RunState")
	return run != null and str(run.get("mode")) == "hardcore"


## Classe escolhida no menu (RunState), ou SOLDADO fora de uma run.
func _classe_do_run() -> String:
	var run := get_node_or_null("/root/RunState")
	if run != null:
		var id := str(run.get("class_id"))
		if id != "":
			return id
	return "soldado"


## Aplica a classe: multiplicadores, velocidade base e familia de sprites.
func apply_class(data: ClassData) -> void:
	if data == null:
		return
	class_data = data
	speed = BASE_SPEED * data.speed_mult
	controller.class_damage_mult = data.damage_mult
	controller.reload_mult = data.reload_mult
	_poses.clear()
	for pose in POSE_NAMES:
		var caminho := "res://assets/sprites/player/%s_%s.png" % [data.sprite_base, pose]
		if ResourceLoader.exists(caminho):
			_poses[pose] = load(caminho)
	if body != null and _poses.has("gun"):
		body.texture = _poses["gun"]
	anim.walk_frames = _carregar_walk(data.sprite_base)


var _hp_bonus: int = 0 ## vida maxima ja somada pelos upgrades de loja


## Recompoe os multiplicadores: classe (data/classes) x upgrades da run
## (RunState.up_*). Chamado na _ready e a cada compra na loja.
func apply_run_upgrades() -> void:
	var run := get_node_or_null("/root/RunState")
	var up_dmg := int(run.get("up_damage")) if run != null else 0
	var up_spd := int(run.get("up_speed")) if run != null else 0
	var up_hp := int(run.get("up_hp")) if run != null else 0
	var pecas: Array = []
	var save_p := get_node_or_null("/root/SaveSystem")
	if save_p != null:
		pecas = save_p.call("pieces_owned")
	if class_data != null:
		var fator_peca := 1.08 if pecas.has("mira") else 1.0
		# Lembranças equipadas (Travessia) entram na recomposição como as
		# peças: equipar/desequipar só muda o save, o efeito se recompõe.
		var lems: Array = save_p.call("lembrancas_equipped") if save_p != null else []
		var fator_lem_dano := 1.08 if lems.has("cracha_arthur") else 1.0
		var fator_lem_recarga := 0.88 if lems.has("radio_vale") else 1.0
		controller.class_damage_mult = class_data.damage_mult * pow(1.10, float(up_dmg)) * fator_peca * fator_lem_dano
		controller.reload_mult = class_data.reload_mult * (0.85 if pecas.has("mola") else 1.0) * fator_lem_recarga
		speed = BASE_SPEED * class_data.speed_mult * pow(1.05, float(up_spd))
	controller.mag_bonus = 2 if pecas.has("cabo") else 0
	var novo_bonus := 20 * up_hp
	if novo_bonus > _hp_bonus:
		max_health += float(novo_bonus - _hp_bonus)
		health = minf(max_health, health + float(novo_bonus - _hp_bonus))
		_hp_bonus = novo_bonus
	var up_escudo := int(run.get("up_shield")) if run != null else 0
	var novo_max_escudo := 3 + up_escudo
	if novo_max_escudo > shield_max:
		shield_charges += novo_max_escudo - shield_max
		shield_max = novo_max_escudo
		_emit_skills()


## Frames de caminhada da família (4 poses derivadas da pose gun).
func _carregar_walk(base: String) -> Array:
	var frames: Array = []
	for i in range(4):
		var caminho := "res://assets/sprites/player/%s_walk%d.png" % [base, i]
		if not ResourceLoader.exists(caminho):
			return []
		frames.append(load(caminho))
	return frames


func apply_class_by_id(class_id: String) -> void:
	var caminho := "res://data/classes/%s.tres" % class_id
	if ResourceLoader.exists(caminho):
		apply_class(load(caminho))


## Usa um medkit do estoque da run: +30 HP (tecla H, como no TS).
func usar_medkit() -> bool:
	if dead:
		return false
	var run := get_node_or_null("/root/RunState")
	if run == null:
		return false
	var n := int(run.get("medkits"))
	if n <= 0 or health >= max_health:
		return false
	run.set("medkits", n - 1)
	var save_m := get_node_or_null("/root/SaveSystem")
	if save_m != null and save_m.has_method("backpack_remove"):
		save_m.call("backpack_remove", "medkit")
	heal(30.0)
	_sfx("powerup")
	medkits_changed.emit(n - 1)
	return true


## Remorso (V3): saque de corpo conhecido ferve a fúria — até +25%.
func _fator_remorso() -> float:
	var save := get_node_or_null("/root/SaveSystem")
	if save == null:
		return 1.0
	var remorso := clampi(int(save.call("get_counter", "remorso")), 0, 5)
	return 1.0 + float(remorso) * 0.05


func unlock_fury() -> void:
	fury_unlocked = true
	_emit_skills()


## Crachá roubado recolhido (Travessia): disfarce temporário.
func receber_cracha(segundos: float = 25.0) -> void:
	badge_left = maxf(badge_left, segundos)
	_emit_skills()


func _emit_skills() -> void:
	var furia := "—"
	if fury_unlocked:
		furia = ("%.0fs" % _fury_active_left) if _fury_active_left > 0.0 else ("%.0fs" % _fury_cd_left if _fury_cd_left > 0.0 else "pronta [F]")
	var cracha := "   Crachá %.0fs" % badge_left if badge_left > 0.0 else ""
	skills_changed.emit("E Escudo x%d   F Furia: %s%s" % [shield_charges, furia, cracha])
	shield_changed.emit(shield_charges, shield_max)


func _physics_process(delta: float) -> void:
	if dead:
		velocity = Vector2.ZERO
		return
	if _loja_aberta():
		velocity = Vector2.ZERO
		return
	_invuln_left = maxf(0.0, _invuln_left - delta)
	_dash_cd_left = maxf(0.0, _dash_cd_left - delta)
	_dash_left = maxf(0.0, _dash_left - delta)
	if badge_left > 0.0:
		badge_left = maxf(0.0, badge_left - delta)
		if badge_left <= 0.0:
			_emit_skills()

	var move: Vector2
	var aim_dir: Vector2
	if is_p2:
		move = Input.get_vector("p2_move_left", "p2_move_right", "p2_move_up", "p2_move_down")
		if move != Vector2.ZERO:
			_aim_dir = move.normalized()
		aim_dir = _aim_dir
	else:
		move = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		var aim := get_global_mouse_position() - global_position
		if aim.length() > 1.0:
			_aim_dir = aim.normalized()
		aim_dir = _aim_dir
	# A boca da arma e filha do sprite: herda mira/bob/recoil/escala do
	# BodyAnim, entao o tiro nasce sempre onde a arma esta, sem deriva.

	if not is_p2 and Input.is_action_just_pressed("dash") and _dash_cd_left <= 0.0 and move != Vector2.ZERO:
		_sfx("dash")
		_dash_dir = move.normalized()
		_dash_left = 0.18
		_dash_cd_left = 0.9
		_invuln_left = maxf(_invuln_left, 0.25)

	if _dash_left > 0.0:
		anim.spawn_ghost()
		velocity = _dash_dir * speed * 2.6
	else:
		var fator := 1.25 if _fury_active_left > 0.0 else 1.0
		velocity = move * speed * fator
	move_and_slide()
	if not is_p2:
		_update_skills(delta)
	# MEDICO: HP/s em combate. A fisica fica desligada na intro das fases,
	# ento o tick so roda em jogo — como o healthPerSecond do TS.
	# HARDCORE corta a cura (sem loja, sem regen — getHardcore no TS).
	if class_data != null and class_data.health_per_second > 0.0 and not _eh_hardcore() \
			and health > 0.0 and health < max_health:
		health = minf(max_health, health + class_data.health_per_second * delta)
		health_changed.emit(health, max_health)

	if is_p2:
		if Input.is_action_pressed("p2_shoot"):
			if controller.try_shoot(aim_dir, _posicao_boca()):
				anim.recoil()
	else:
		if Input.is_action_pressed("shoot") and aim_dir != Vector2.ZERO:
			if controller.try_shoot(aim_dir, _posicao_boca()):
				anim.recoil()
		if Input.is_action_just_pressed("medkit"):
			usar_medkit()
		if Input.is_action_just_pressed("reload"):
			controller.start_reload()
		if Input.is_action_just_pressed("weapon_prev"):
			# ciclo reverso simples: volta uma casa
			var n := controller.weapons.size()
			if n > 0:
				controller.switch_to((controller.current_index - 1 + n) % n)
		for i in range(1, 10):
			if Input.is_action_just_pressed("weapon_%d" % i):
				controller.switch_to(i - 1)

	if velocity.length() > 30.0:
		_passo_acum += velocity.length() * delta
		if _passo_acum >= 95.0:
			_passo_acum = 0.0
			_passo_por_material()
	_update_pose()
	anim.update_anim(delta, velocity, aim_dir.angle())
	_update_flash(delta)


func _update_skills(delta: float) -> void:
	_shield_active_left = maxf(0.0, _shield_active_left - delta)
	if shield_charges < shield_max:
		_shield_recharge_left -= delta
		if _shield_recharge_left <= 0.0:
			shield_charges += 1
			_shield_recharge_left = 8.0
	if Input.is_action_just_pressed("shield") and shield_charges > 0 and _shield_active_left <= 0.0:
		_sfx("shield")
		shield_charges -= 1
		_shield_active_left = 2.5
		if _shield_recharge_left <= 0.0:
			_shield_recharge_left = 8.0
	_fury_cd_left = maxf(0.0, _fury_cd_left - delta)
	if _fury_active_left > 0.0:
		_fury_active_left -= delta
		if _fury_active_left <= 0.0:
			controller.damage_mult = 1.0
	if Input.is_action_just_pressed("fury") and fury_unlocked and _fury_cd_left <= 0.0 and _fury_active_left <= 0.0:
		_sfx("fury")
		_fury_active_left = 6.0
		_fury_cd_left = 14.0
		controller.damage_mult = 2.0 * _fator_remorso()
	_emit_skills()


## Som de passo conforme a superfície (arquivo em disco, nível responde).
func _passo_por_material() -> void:
	var level := get_tree().get_first_node_in_group("level")
	var sup := "azulejo"
	if level != null and level.has_method("superficie_em"):
		sup = str(level.call("superficie_em", global_position))
	_sfx("passo_" + sup)


func _update_pose() -> void:
	var w := controller.current()
	if w == null:
		return
	var pose := "reload" if controller.is_reloading() else w.pose
	if _poses.has(pose) and body.texture != _poses[pose]:
		body.texture = _poses[pose]
	anim.set_base_texture(body.texture)


func _update_flash(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			body.modulate = _skin_tint


## Dano de faccao 2 (inimigo/projetil dele). O i-frame vale para contato
## e projetil (contrato do TS: invencibilidade de 0,5s apos o golpe).
func take_damage(amount: float, from_faction: int = 0) -> void:
	if dead or _invuln_left > 0.0 or from_faction != 2:
		return
	if _shield_active_left > 0.0:
		_shield_active_left = 0.0
		_emit_skills()
		return
	health = maxf(0.0, health - amount)
	_sfx("playerHit")
	anim.punch()
	_invuln_left = 0.5
	_flash_left = 0.09
	body.modulate = Color(2.2, 0.7, 0.7)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		dead = true
		anim.play_death()
		died.emit()


func heal(amount: float) -> void:
	if dead:
		return
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)
