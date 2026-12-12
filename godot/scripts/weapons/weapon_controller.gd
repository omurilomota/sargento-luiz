class_name WeaponController
extends Node2D
## Estado mutavel das armas: munição POR arma, recarga que viaja na troca
## e cadencia — os contratos que o TS corrigiu depois de bugs reais
## (weaponAmmo.test). WeaponData (Resource) e so o dado estatico.

signal ammo_changed(current: int, magazine: int, weapon_name: String, reserva: int)
signal shot_fired(ruido: float) ## ruído do disparo por família (V3: horda escuta)
signal reloading_changed(value: bool)

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectiles/projectile.tscn")
const BULLET_TEX: Texture2D = preload("res://assets/sprites/ui/large_bullet.png")
const FLASH_TEX: Texture2D = preload("res://assets/sprites/particles/flare_01.png")
const CASING_SCRIPT: GDScript = preload("res://scripts/objects/casing.gd")
const CASING_MAX := 60 ## teto de cápsulas vivas no grupo "casings"


## Clarao curto na boca da arma a cada disparo.
func _clarao(na_boca: Vector2, direcao: Vector2) -> void:
	var host := get_tree().current_scene
	if host == null:
		host = get_tree().root
	var f := Sprite2D.new()
	f.texture = FLASH_TEX
	f.scale = Vector2(0.55, 0.55)
	f.rotation = direcao.angle()
	f.modulate = Color(1.6, 1.3, 0.8, 0.9)
	host.add_child(f)
	f.global_position = na_boca
	var tw := create_tween()
	tw.tween_property(f, "modulate:a", 0.0, 0.05)
	tw.tween_callback(f.queue_free)


## Cápsula ejetada: 1 por disparo ranged, com offset perpendicular curto
## à direção a partir da boca. Fica no chão como filho da cena atual
## (some na troca de cena); acima do teto, libera a mais antiga.
func _capsula(from: Vector2, base: Vector2) -> void:
	var vivas := get_tree().get_nodes_in_group("casings")
	while vivas.size() >= CASING_MAX:
		var antiga := vivas[0] as Node
		vivas.remove_at(0)
		if antiga != null:
			antiga.remove_from_group("casings")
			antiga.queue_free()
	var casq: Node2D = CASING_SCRIPT.new()
	var host := get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(casq)
	casq.global_position = from + base.orthogonal() * randf_range(4.0, 9.0)


## weapon_name (WeaponData) -> slug do arquivo em assets/audio/sfx/
## (mesmos nomes de SFX_FILES em src/systems/audio.ts).
const SFX_ARMA := {
	"Pistola": "pistol", "Shotgun": "shotgun", "Metralhadora": "machinegun",
	"Sniper": "sniper", "Laser": "laser", "RPG": "rpg", "Raios": "raios",
	"Gel": "gel", "Granada": "granade", "Mina": "mina", "Destruidor": "destruidor",
}
const SFX_RECARGA := {
	"Pistola": "reload_pistola", "Shotgun": "reload_escopeta",
	"Metralhadora": "reload_metralhadora", "Sniper": "reload_precisao",
	"Laser": "reload_energia", "RPG": "reload_lancador", "Mina": "reload_mina",
}


func _sfx(slug: String) -> void:
	var audio := get_node_or_null("/root/AudioDirector")
	if audio != null:
		audio.call("play_sfx", slug)

var weapons: Array[WeaponData] = []
var current_index: int = 0
var damage_mult: float = 1.0 ## furia do jogador (x2); inimigo nao usa este controlador
var class_damage_mult: float = 1.0 ## classe (SOLDADO 1.15) — compoe com a furia, nao sobrescreve
var reload_mult: float = 1.0 ## classe (ROBO 0.8 encurta a recarga)
var mag_bonus: int = 0 ## peca CABO: +2 no pente efetivo
## Munição é recurso por calibre: pente por arma, reserva finita por
## família. Recarregar consome a reserva; sem reserva, seca a arma.
const FAMILIA_POR_ARMA := {
	"Pistola": "leve", "M. Quebrada": "leve", "Metralhadora": "leve",
	"Shotgun": "grossa", "Sniper": "grossa", "Destruidor": "grossa",
	"Laser": "energia", "Raios": "energia", "Gel": "energia", "BFG": "energia",
	"RPG": "explosiva", "Granada": "explosiva", "Mina": "explosiva",
}
const RESERVA_MAX := {"leve": 150, "grossa": 48, "energia": 72, "explosiva": 10}
var _reserva: Dictionary = {} ## familia -> tiros na reserva

var _ammo: Dictionary = {} ## chave: resource_path (ou nome) -> municao no pente
var _condition: Dictionary = {} ## chave -> desgaste 0..100 (condicao da arma)
var _jammed: Dictionary = {} ## chave -> engasgada (limpa na recarga)
var _shots: Dictionary = {} ## chave -> tiros desde a ultima recarga
var _cooldown: float = 0.0
var _reload_left: float = 0.0
var _reload_total: float = 0.0
var _reloading: bool = false
var _jam_sfx_left: float = 0.0


## Pente efetivo (base + peca CABO).
func effective_magazine(w: WeaponData) -> int:
	return w.magazine_size + mag_bonus


## Desgaste 0..100 da arma pela chave (100 = nova).
func condition_of(w: WeaponData) -> float:
	return float(_condition.get(_key(w), 100.0))


## Multiplicador de dano pela condicao: gasta x0.85, critica x0.7.
func _cond_mult(w: WeaponData) -> float:
	var c := condition_of(w)
	return 1.0 if c >= 35.0 else (0.85 if c >= 15.0 else 0.7)


func is_jammed() -> bool:
	var w := current()
	return w != null and bool(_jammed.get(_key(w), false))


## Desgasta a arma e (nas de fogo) pode engasgar apos muitos tiros.
func _registrar_tiro(w: WeaponData, pode_engasgar: bool) -> void:
	var chave := _key(w)
	_condition[chave] = maxf(0.0, condition_of(w) - 1.5)
	_shots[chave] = int(_shots.get(chave, 0)) + 1
	if pode_engasgar and int(_shots[chave]) >= 18 and randf() < 0.04:
		_jammed[chave] = true


func familia_de(w: WeaponData) -> String:
	return str(FAMILIA_POR_ARMA.get(w.weapon_name, "leve")) if w != null else "leve"


func reserva_de(fam: String) -> int:
	return int(_reserva.get(fam, 0))


func reserva_da_atual() -> int:
	return reserva_de(familia_de(current()))


## Drop de inimigo: atirador devolve energia, bruto devolve grossa,
## melee devolve leve. (Explosiva só de chefe/loja.)
func familia_do_inimigo(dados: EnemyData) -> String:
	if dados == null:
		return "leve"
	if dados.can_shoot:
		return "energia"
	return "grossa" if dados.health >= 70.0 else "leve"


func add_reserve(fam: String, qtd: int) -> void:
	var teto := int(RESERVA_MAX.get(fam, 0))
	_reserva[fam] = clampi(reserva_de(fam) + qtd, 0, teto)
	_emit_ammo()


func setup(p_weapons: Array) -> void:
	_reserva = RESERVA_MAX.duplicate()
	weapons.clear()
	for w in p_weapons:
		if w is WeaponData:
			weapons.append(w)
			_ammo[_key(w)] = effective_magazine(w)
	current_index = 0
	_cooldown = 0.0
	_reloading = false
	_emit_ammo()


func _key(weapon: WeaponData) -> String:
	return weapon.resource_path if weapon.resource_path != "" else weapon.weapon_name


func current() -> WeaponData:
	if weapons.is_empty():
		return null
	return weapons[clampi(current_index, 0, weapons.size() - 1)]


func is_reloading() -> bool:
	return _reloading


## 0..1 da recarga em curso; -1 quando nao esta recarregando (HUD).
func reload_progress() -> float:
	if not _reloading or _reload_total <= 0.0:
		return -1.0
	return clampf(1.0 - _reload_left / _reload_total, 0.0, 1.0)


func ammo_of_current() -> int:
	var w := current()
	return int(_ammo.get(_key(w), 0)) if w != null else 0


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_jam_sfx_left = maxf(0.0, _jam_sfx_left - delta)
	if _reloading:
		_reload_left -= delta
		if _reload_left <= 0.0:
			var w := current()
			# Recarregar consome a reserva do calibre (pode vir parcial).
			var fam := familia_de(w)
			var falta := effective_magazine(w) - ammo_of_current()
			var pega := mini(falta, reserva_de(fam))
			_reserva[fam] = reserva_de(fam) - pega
			_ammo[_key(w)] = ammo_of_current() + pega
			_jammed[_key(w)] = false
			_shots[_key(w)] = 0
			_reloading = false
			reloading_changed.emit(false)
			_emit_ammo()


## Dispara na direcao dada a partir da posicao dada. Retorna false sem
## efeito quando recarregando, em cooldown ou sem municao (recarrega
## sozinha nesse ultimo caso, como o jogo TS).
func try_shoot(direction: Vector2, from: Vector2) -> bool:
	var w := current()
	if w == null or _reloading or _cooldown > 0.0:
		return false
	if is_jammed():
		if _jam_sfx_left <= 0.0:
			_sfx("jammed")
			_jam_sfx_left = 0.4
		return false
	if w.melee:
		_cooldown = w.shoot_rate
		var base_melee := direction.normalized()
		for alvo in get_tree().get_nodes_in_group("enemies"):
			var e := alvo as Node2D
			if e == null:
				continue
			var para := e.global_position - from
			if para.length() <= w.melee_range and absf(base_melee.angle_to(para.normalized())) <= w.melee_arc * 0.5:
				if e.has_method("take_damage"):
					e.call("take_damage", w.damage * damage_mult * class_damage_mult * _cond_mult(w), 1)
		_registrar_tiro(w, false)
		_sfx(str(SFX_ARMA.get(w.weapon_name, "destruidor")))
		return true
	if ammo_of_current() <= 0:
		start_reload()
		return false
	_cooldown = w.shoot_rate
	_ammo[_key(w)] = ammo_of_current() - 1
	var base := direction.normalized()
	_clarao(from, base)
	for i in range(w.bullet_count):
		var offset := 0.0
		if w.spread > 0.0:
			if w.bullet_count == 1:
				offset = randf_range(-w.spread, w.spread)
			else:
				offset = lerpf(-w.spread, w.spread, float(i) / float(w.bullet_count - 1))
		var p: Projectile = PROJECTILE_SCENE.instantiate()
		p.setup(
			base.rotated(offset),
			w.bullet_speed,
			w.damage * damage_mult * class_damage_mult * _cond_mult(w),
			1,
			w.explosive,
			w.explosion_radius,
			w.pierce,
			BULLET_TEX,
			w.projectile_tint,
			w.projectile_scale)
		var host := get_tree().current_scene
		if host == null:
			host = get_tree().root
		host.add_child(p)
		p.global_position = from + base.rotated(offset) * 6.0
	_capsula(from, base)
	_registrar_tiro(w, true)
	_sfx(str(SFX_ARMA.get(w.weapon_name, "pistol")))
	var ruido_fam := {"leve": 0.3, "grossa": 0.55, "energia": 0.5, "explosiva": 1.0}
	shot_fired.emit(float(ruido_fam.get(familia_de(w), 0.3)))
	_emit_ammo()
	if ammo_of_current() == 0:
		start_reload()
	return true


func start_reload() -> void:
	var w := current()
	if w == null or _reloading or ammo_of_current() >= effective_magazine(w):
		return
	if reserva_da_atual() <= 0:
		# Calibre seco: clique seco, sem recarga fantasma.
		if _jam_sfx_left <= 0.0:
			_sfx("jammed")
			_jam_sfx_left = 0.4
		return
	_reloading = true
	_sfx(str(SFX_RECARGA.get(w.weapon_name, "reload_pistola")))
	_reload_left = w.reload_time * reload_mult
	_reload_total = _reload_left
	reloading_changed.emit(true)


func refill_all() -> void:
	_reserva = RESERVA_MAX.duplicate()
	for w in weapons:
		_ammo[_key(w)] = effective_magazine(w)
		_jammed[_key(w)] = false
		_shots[_key(w)] = 0
	_reloading = false
	_reload_left = 0.0
	reloading_changed.emit(false)
	_emit_ammo()


func switch_to(index: int) -> void:
	if index < 0 or index >= weapons.size() or index == current_index:
		return
	current_index = index
	_emit_ammo()


func cycle() -> void:
	if weapons.size() > 1:
		switch_to((current_index + 1) % weapons.size())


func _emit_ammo() -> void:
	var w := current()
	if w != null:
		ammo_changed.emit(ammo_of_current(), effective_magazine(w), w.weapon_name, reserva_da_atual())
