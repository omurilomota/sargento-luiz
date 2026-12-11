extends SceneTree
## Builder da vertical slice: le o grid da Cidade em Ruinas (src/maps.ts,
## BIOMES.cidade.rows — transcrito abaixo com a legenda de
## tools/genmaps.py: # parede, . chao, , decor, c caixote, b barril,
## A carro, P jogador, E spawn, B chefe) e monta a cena editavel
## res://scenes/levels/cidade_ruinas.tscn + o TileSet em data/tilesets/.
## Rodar UMA vez por mudanca de layout:
##   godot --headless --path godot --script res://tools/build_cidade.gd
## Depois a cena se edita no editor; regerar sobrescreve o layout.

const ROWS: Array[String] = [
	"##############################",
	"#......E.,..........E........#",
	"#..####...####...####........#",
	"#..####...####...####.b####..#",
	"#..####...####...####..####..#",
	"#..####..........####..####.,#",
	"#...c,...........####,.####E.#",
	"#.....c.A............A.####..#",
	"#..####...###..#####.,,......#",
	"#..####...###..#####....E..,.#",
	"#,.####...###..#####..#####..#",
	"#..####...###..#####..#####..#",
	"#....b....###..Eb............#",
	"#b........A..b.c...##.A..##..#",
	"#..######......P.............#",
	"#..######.c#####......B......#",
	"#..######b.#####...##....##..#",
	"#..######..#####c............#",
	"#.......E....................#",
	"##############################",
]
const CELL := 64.0


func _init() -> void:
	var erro := _build()
	print("BUILD CIDADE: ", "OK" if erro == OK else "ERRO %d" % erro)
	quit(0 if erro == OK else 1)


func _tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(64, 64)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)

	var piso := TileSetAtlasSource.new()
	piso.texture = load("res://assets/sprites/tiles/piso_pedra2_00.png")
	piso.texture_region_size = Vector2i(64, 64)
	piso.create_tile(Vector2i.ZERO)
	ts.add_source(piso, 0)

	var parede := TileSetAtlasSource.new()
	parede.texture = load("res://assets/sprites/tiles/parede_predio_00.png")
	parede.texture_region_size = Vector2i(64, 64)
	parede.create_tile(Vector2i.ZERO)
	ts.add_source(parede, 1)
	# O poligono so existe depois que a fonte entra no TileSet (4.7).
	var dados := parede.get_tile_data(Vector2i.ZERO, 0)
	dados.add_collision_polygon(0)
	dados.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(-32, -32), Vector2(32, -32), Vector2(32, 32), Vector2(-32, 32)]))
	return ts


func _label(parent: Node, nome: String, texto: String, pos: Vector2) -> Label:
	var l := Label.new()
	l.name = nome
	l.position = pos
	l.size = Vector2(600, 18)
	l.text = texto
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _build_hud(root: Node2D, script_hud: GDScript) -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.layer = 10
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	hud.set_script(script_hud)
	root.add_child(hud)

	var raiz := Control.new()
	raiz.name = "Root"
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(raiz)

	var barra := ProgressBar.new()
	barra.name = "HPBar"
	barra.position = Vector2(16, 16)
	barra.custom_minimum_size = Vector2(240, 18)
	barra.size = Vector2(240, 18)
	barra.max_value = 100
	barra.value = 100
	barra.show_percentage = false
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(0.08, 0.07, 0.06, 0.85)
	fundo.border_color = Color(0.62, 0.5, 0.31)
	fundo.set_border_width_all(1)
	var preenchimento := StyleBoxFlat.new()
	preenchimento.bg_color = Color(0.48, 0.6, 0.42)
	barra.add_theme_stylebox_override("background", fundo)
	barra.add_theme_stylebox_override("fill", preenchimento)
	raiz.add_child(barra)

	_label(raiz, "HPLabel", "HP 100/100", Vector2(16, 40))
	_label(raiz, "AmmoLabel", "Pistola — 10/10", Vector2(16, 64))
	_label(raiz, "CoinsLabel", "Moedas: 0", Vector2(16, 88))
	_label(raiz, "WaveLabel", "", Vector2(16, 112))
	_label(raiz, "ObjectiveLabel", "", Vector2(16, 136))
	_label(raiz, "SkillLabel", "", Vector2(16, 160))

	var boss := _label(raiz, "BossLabel", "", Vector2.ZERO)
	boss.anchor_left = 0.5
	boss.anchor_right = 0.5
	boss.offset_left = -320
	boss.offset_right = 320
	boss.offset_top = 12
	boss.offset_bottom = 42
	boss.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var dialogo := Panel.new()
	dialogo.name = "DialoguePanel"
	dialogo.anchor_top = 1.0
	dialogo.anchor_right = 1.0
	dialogo.anchor_bottom = 1.0
	dialogo.offset_left = 16
	dialogo.offset_right = -16
	dialogo.offset_top = -120
	dialogo.offset_bottom = -16
	dialogo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(dialogo)
	var texto_dialogo := Label.new()
	texto_dialogo.name = "DialogueLabel"
	texto_dialogo.set_anchors_preset(Control.PRESET_FULL_RECT)
	texto_dialogo.offset_left = 12
	texto_dialogo.offset_right = -12
	texto_dialogo.offset_top = 10
	texto_dialogo.offset_bottom = -10
	texto_dialogo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto_dialogo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogo.add_child(texto_dialogo)

	var pausa := Panel.new()
	pausa.name = "PausePanel"
	pausa.anchor_left = 0.5
	pausa.anchor_right = 0.5
	pausa.anchor_top = 0.5
	pausa.anchor_bottom = 0.5
	pausa.offset_left = -170
	pausa.offset_right = 170
	pausa.offset_top = -55
	pausa.offset_bottom = 55
	pausa.visible = false
	raiz.add_child(pausa)
	var texto_pausa := Label.new()
	texto_pausa.name = "PauseLabel"
	texto_pausa.set_anchors_preset(Control.PRESET_FULL_RECT)
	texto_pausa.text = "PAUSADO — ESC continua"
	texto_pausa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto_pausa.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pausa.add_child(texto_pausa)

	var loja := Panel.new()
	loja.name = "ShopPanel"
	loja.anchor_left = 0.5
	loja.anchor_right = 0.5
	loja.anchor_top = 0.5
	loja.anchor_bottom = 0.5
	loja.offset_left = -230
	loja.offset_right = 230
	loja.offset_top = -170
	loja.offset_bottom = 170
	loja.visible = false
	raiz.add_child(loja)
	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 16
	vbox.offset_right = -16
	vbox.offset_top = 16
	vbox.offset_bottom = -16
	loja.add_child(vbox)
	var titulo := Label.new()
	titulo.text = "LOJA — fim da slice"
	vbox.add_child(titulo)
	var saldo := Label.new()
	saldo.name = "ShopCoinsLabel"
	saldo.text = "Saldo: 0 moedas"
	vbox.add_child(saldo)
	_botao(vbox, "BuyHeal", "Medkit +30 HP — 50 moedas")
	_botao(vbox, "BuyAmmo", "Completar pentes — 30 moedas")
	_botao(vbox, "ShopLeave", "Sair (fim da slice) — ENTER")

	var fim := _label(raiz, "EndLabel", "", Vector2.ZERO)
	fim.anchor_left = 0.5
	fim.anchor_right = 0.5
	fim.anchor_top = 0.55
	fim.anchor_bottom = 0.55
	fim.offset_left = -340
	fim.offset_right = 340
	fim.offset_top = -40
	fim.offset_bottom = 80
	fim.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fim.visible = false


func _botao(parent: Node, nome: String, texto: String) -> void:
	var b := Button.new()
	b.name = nome
	b.text = texto
	b.custom_minimum_size = Vector2(0, 38)
	parent.add_child(b)


## Reivindica só nós novos do builder. NÃO desce em subárvore de
## instância (owner já é o nó-raiz da instância): forçar owner=raiz ali
## fazia o pack gravar os filhos da instância duplicados no .tscn.
func _dono_recursivo(node: Node, root: Node) -> void:
	for filho in node.get_children():
		if filho.owner != null:
			continue
		filho.owner = root
		_dono_recursivo(filho, root)


func _build() -> Error:
	DirAccess.make_dir_recursive_absolute("res://data/tilesets")
	var ts := _tileset()
	var erro_ts := ResourceSaver.save(ts, "res://data/tilesets/cidade.tres")
	if erro_ts != OK:
		return erro_ts

	var root := Node2D.new()
	root.name = "CidadeRuinas"
	root.set_script(load("res://scripts/levels/cidade_ruinas.gd"))
	root.add_to_group("level", true)

	var walls := TileMapLayer.new()
	walls.name = "Walls"
	walls.tile_set = ts
	root.add_child(walls)

	var props := Node2D.new()
	props.name = "Props"
	root.add_child(props)
	var prop_scene: PackedScene = load("res://scenes/objects/prop.tscn")
	var tex_caixote: Texture2D = load("res://assets/sprites/tiles/tile_129.png")
	var tex_barril: Texture2D = load("res://assets/sprites/props/barril_00.png")
	var tex_carro: Texture2D = load("res://assets/sprites/props/carro_00.png")

	var spawns := Node2D.new()
	spawns.name = "Spawns"
	root.add_child(spawns)

	var player_scene: PackedScene = load("res://scenes/player/player.tscn")
	var pos_jogador := Vector2.ZERO
	var pos_boss := Vector2.ZERO

	for y in range(ROWS.size()):
		var linha := ROWS[y]
		for x in range(linha.length()):
			var ch := linha[x]
			var celula := Vector2i(x, y)
			var centro := Vector2((float(x) + 0.5) * CELL, (float(y) + 0.5) * CELL)
			if ch == "#":
				walls.set_cell(celula, 1, Vector2i.ZERO)
			else:
				walls.set_cell(celula, 0, Vector2i.ZERO)
			match ch:
				"c", "b", "A":
					var kind := "crate" if ch == "c" else ("barrel" if ch == "b" else "car")
					var prop: Node2D = prop_scene.instantiate()
					prop.name = "Prop_%s_%d_%d" % [kind, x, y]
					prop.set("kind", kind)
					prop.position = centro
					var sprite: Sprite2D = prop.get_node("Body")
					if kind == "crate":
						sprite.texture = tex_caixote
					elif kind == "barrel":
						sprite.texture = tex_barril
					else:
						sprite.texture = tex_carro
						sprite.scale = Vector2(0.45, 0.45)
					props.add_child(prop)
				"P":
					pos_jogador = centro
				"E":
					var m := Marker2D.new()
					m.name = "Spawn_%d_%d" % [x, y]
					m.position = centro
					spawns.add_child(m)
				"B":
					pos_boss = centro

	var player: Node2D = player_scene.instantiate()
	player.name = "Player"
	player.position = pos_jogador
	root.add_child(player)

	var boss_marker := Marker2D.new()
	boss_marker.name = "BossMarker"
	boss_marker.position = pos_boss
	root.add_child(boss_marker)

	_build_hud(root, load("res://scripts/ui/slice_hud.gd"))

	var packed := PackedScene.new()
	# Nos criados por codigo so entram no .tscn com owner explicito.
	_dono_recursivo(root, root)
	var erro_pack := packed.pack(root)
	if erro_pack != OK:
		return erro_pack
	DirAccess.make_dir_recursive_absolute("res://scenes/levels")
	var total_celulas := walls.get_used_cells().size()
	print("BUILD CIDADE: %d celulas, jogador em %s, chefe em %s" % [total_celulas, pos_jogador, pos_boss])
	return ResourceSaver.save(packed, "res://scenes/levels/cidade_ruinas.tscn")
