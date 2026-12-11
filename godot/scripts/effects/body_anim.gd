class_name BodyAnim
extends Node2D
## Animacao corporal dos personagens a partir do sprite estatico do pack
## (o Kenney nao tem frames de caminhada — como no TS: o balanco vem da
## fase do passo, que avanca com a distancia e para quando o corpo para).
## No do lado do Body (irmão): gira/desloca o sprite em espaco local —
## o "bob" sai perpendicular a mira, igual ao drawPlayer do TS.

var sprite: Sprite2D = null
var step_phase: float = 0.0
var moving: bool = false
var walk_frames: Array = [] ## 4 texturas do ciclo de caminhada (opcional)
var _base_tex: Texture2D = null ## pose atual do dono (restaura ao parar)

var _base_pos: Vector2 = Vector2.ZERO
var _base_scale: Vector2 = Vector2.ONE
var _recoil: float = 0.0
var _tempo: float = 0.0
var _morto: bool = false
var _punch_tween: Tween = null
var _escala_capturada: bool = false


func _ready() -> void:
	var pai := get_parent()
	if pai != null:
		sprite = pai.get_node_or_null("Body") as Sprite2D
	if sprite != null:
		_base_pos = sprite.position
		_base_scale = sprite.scale


## Chamado pelo dono a cada frame de fisica, com a velocidade real.
func update_anim(delta: float, velocidade: Vector2, angulo_mira: float) -> void:
	if sprite == null or _morto:
		return
	if not _escala_capturada:
		# captura depois do _ready do dono (escala por chefe aplicada la)
		_base_scale = sprite.scale
		_base_pos = sprite.position
		_base_tex = sprite.texture
		_escala_capturada = true
	# ciclo de caminhada: troca a pose pelo frame do passo; parado volta a pose
	if walk_frames.size() == 4:
		if moving:
			sprite.texture = walk_frames[int(step_phase * 0.6366) % 4]
		elif _base_tex != null and sprite.texture != _base_tex:
			sprite.texture = _base_tex
	_tempo += delta
	var rapidez := velocidade.length()
	moving = rapidez > 24.0
	if moving:
		# fase do passo avanca com a distancia (TS: +0.3/frame andando)
		step_phase += delta * rapidez * 0.055
	_recoil = lerpf(_recoil, 0.0, clampf(delta * 14.0, 0.0, 1.0))

	var bob := 0.0
	var balanco := 0.0
	if moving:
		bob = -absf(sin(step_phase)) * 2.4
		balanco = sin(step_phase) * 0.07
	else:
		bob = sin(_tempo * 1.9) * 0.5
		balanco = sin(_tempo * 1.9) * 0.015
	var desloc := Vector2(-_recoil, bob).rotated(angulo_mira)
	sprite.position = _base_pos + desloc
	sprite.rotation = angulo_mira + balanco
	if not moving:
		var respira := 1.0 + sin(_tempo * 1.9) * 0.012
		sprite.scale = _base_scale * respira
	elif sprite.scale != _base_scale:
		sprite.scale = _base_scale


## O dono chama quando troca a pose (arma/classe) para o ciclo restaurar a certa.
func set_base_texture(tex: Texture2D) -> void:
	_base_tex = tex
	if sprite != null and not moving:
		sprite.texture = tex


## Recuo curto do tiro (some no proximo update_anim).
func recoil(forca: float = 3.0) -> void:
	_recoil = maxf(_recoil, forca)


## Soco de escala no hit — mata o tween anterior para a escala nunca
## ficar brigando entre tweens sobrepostos (era a deriva visual).
func punch(forca: float = 1.16) -> void:
	if sprite == null or _morto:
		return
	if _punch_tween != null and _punch_tween.is_valid():
		_punch_tween.kill()
	sprite.scale = _base_scale
	_punch_tween = create_tween()
	_punch_tween.tween_property(sprite, "scale", _base_scale * forca, 0.05)
	_punch_tween.tween_property(sprite, "scale", _base_scale, 0.12)


## Fantasma do dash: copia do sprite apagando (RastroDash do TS, 220ms).
func spawn_ghost() -> void:
	if sprite == null or sprite.texture == null:
		return
	var host := get_tree().current_scene
	if host == null:
		host = get_tree().root
	var g := Sprite2D.new()
	g.texture = sprite.texture
	g.scale = sprite.scale
	g.global_position = sprite.global_position
	g.rotation = sprite.rotation
	g.modulate = Color(1, 1, 1, 0.45)
	host.add_child(g)
	var tw := create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.22)
	tw.tween_callback(g.queue_free)


## Queda na morte: gira e esmaece (deathTimer do TS) — o dono chama na
## derrota e libera o corpo depois; aqui so o visual.
func play_death() -> void:
	if sprite == null or _morto:
		return
	_morto = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(sprite, "rotation", sprite.rotation + 1.35, 0.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(sprite, "modulate:a", 0.35, 0.6)
	tw.tween_property(sprite, "position:y", sprite.position.y + 4.0, 0.6)
