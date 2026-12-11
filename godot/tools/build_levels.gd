extends SceneTree
## Builder do parity: monta as 15 cenas restantes (a Cidade em Ruinas e
## a slice de build_cidade.gd) em res://scenes/levels/<bioma>.tscn a
## partir de data/generated/migdog.json (extraido de src/maps.ts +
## src/config.ts). Cada cena sai editavel no editor: TileMapLayer com
## TileSet proprio, props, markers, jogador e HUD como nos da cena.
## Rodar: godot --headless --path godot --script res://tools/build_levels.gd

const CELL := 64.0
const KIND_POR_CHAR := {
	"c": "crate", "b": "barrel", "A": "car", "N": "nest",
	"F": "rocket", "T": "tree", "D": "tree", "G": "fuel",
}


func _init() -> void:
	var dados: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/generated/migdog.json"))
	var biomas: Dictionary = dados["biomes"]
	var falhas := 0
	for chave in biomas.keys():
		if chave == "cidade":
			continue
		var erro := _build_level(chave, biomas[chave])
		print("BUILD ", chave, ": ", "OK" if erro == OK else "ERRO %d" % erro)
		if erro != OK:
			falhas += 1
	quit(0 if falhas == 0 else 1)


func _textura(nome: String, fallback: String) -> Texture2D:
	var t: Texture2D = load("res://assets/sprites/tiles/%s_00.png" % nome)
	return t if t != null else load(fallback)


func _tileset(bioma: Dictionary) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(64, 64)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)
	var piso := TileSetAtlasSource.new()
	piso.texture = _textura(String(bioma.get("floor", "piso_pedra2")),
		"res://assets/sprites/tiles/piso_pedra2_00.png")
	piso.texture_region_size = Vector2i(64, 64)
	piso.create_tile(Vector2i.ZERO)
	ts.add_source(piso, 0)
	var parede := TileSetAtlasSource.new()
	parede.texture = _textura(String(bioma.get("wall", "parede_predio")),
		"res://assets/sprites/tiles/parede_predio_00.png")
	parede.texture_region_size = Vector2i(64, 64)
	parede.create_tile(Vector2i.ZERO)
	ts.add_source(parede, 1)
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


func _build_hud(root: Node2D) -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.layer = 10
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	hud.set_script(load("res://scripts/ui/slice_hud.gd"))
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
	_label(raiz, "AmmoLabel", "", Vector2(16, 64))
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
	titulo.text = "LOJA — fim da fase"
	vbox.add_child(titulo)
	var saldo := Label.new()
	saldo.name = "ShopCoinsLabel"
	saldo.text = "Saldo: 0 moedas"
	vbox.add_child(saldo)
	for nome_b in [["BuyHeal", "Medkit +30 HP — 50 moedas"], ["BuyAmmo", "Completar pentes — 30 moedas"], ["BuyDamage", "Dano +10% — 80 moedas"], ["BuySpeed", "Velocidade +5% — 60 moedas"], ["BuyMaxHp", "Vida maxima +20 — 70 moedas"], ["BuyShield", "Escudo +1 carga — 90 moedas"], ["ShopLeave", "Sair — ENTER"]]:
		var b := Button.new()
		b.name = nome_b[0]
		b.text = nome_b[1]
		b.custom_minimum_size = Vector2(0, 38)
		vbox.add_child(b)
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


## Reivindica só nós novos do builder. NÃO desce em subárvore de
## instância (owner já é o nó-raiz da instância): forçar owner=raiz ali
## fazia o pack gravar os filhos da instância duplicados no .tscn.
func _dono_recursivo(node: Node, root: Node) -> void:
	for filho in node.get_children():
		if filho.owner != null:
			continue
		filho.owner = root
		_dono_recursivo(filho, root)


func _build_level(chave: String, bioma: Dictionary) -> Error:
	var rows: Array = bioma["rows"]
	DirAccess.make_dir_recursive_absolute("res://data/tilesets")
	DirAccess.make_dir_recursive_absolute("res://scenes/levels")
	var ts := _tileset(bioma)
	var erro_ts := ResourceSaver.save(ts, "res://data/tilesets/%s.tres" % chave)
	if erro_ts != OK:
		return erro_ts

	var root := Node2D.new()
	root.name = "Phase_%s" % chave
	root.set_script(load("res://scripts/levels/phase_level.gd"))
	root.add_to_group("level", true)
	root.set("phase", load("res://data/phases/%s.tres" % chave))

	var walls := TileMapLayer.new()
	walls.name = "Walls"
	walls.tile_set = ts
	root.add_child(walls)

	# Rodovia: a estrada (= : - _) e asfalto por cima do piso, como no TS
	# (estrada autoral caminhavel) — sem isso o mapa inteiro vira chao de
	# pedra de interior. Layer visual, sem colisao, abaixo dos props.
	var roads: TileMapLayer = null
	if chave == "rodovia":
		var ts_estrada := TileSet.new()
		ts_estrada.tile_size = Vector2i(64, 64)
		var asfalto := TileSetAtlasSource.new()
		asfalto.texture = load("res://assets/sprites/tiles/piso_asfalto_00.png")
		asfalto.texture_region_size = Vector2i(64, 64)
		asfalto.create_tile(Vector2i.ZERO)
		ts_estrada.add_source(asfalto, 0)
		roads = TileMapLayer.new()
		roads.name = "Roads"
		roads.tile_set = ts_estrada
		roads.modulate = Color(1.75, 1.68, 1.55, 1)
		root.add_child(roads)

	var props := Node2D.new()
	props.name = "Props"
	root.add_child(props)
	var prop_scene: PackedScene = load("res://scenes/objects/prop.tscn")
	var tex_por_kind := {
		"crate": load("res://assets/sprites/tiles/tile_129.png"),
		"barrel": load("res://assets/sprites/props/barril_00.png"),
		"nest": load("res://assets/sprites/tiles/tile_181.png"),
		"rocket": load("res://assets/sprites/props/foguete.png"),
		"tree": load("res://assets/sprites/props/arvore_00.png"),
		"fuel": load("res://assets/sprites/props/combustivel_00.png"),
		"car": load("res://assets/sprites/props/carro_00.png"),
	}

	var spawns := Node2D.new()
	spawns.name = "Spawns"
	root.add_child(spawns)

	var pos_jogador := Vector2(96, 96)
	var pos_boss := Vector2(1728, 640)
	var pos_reach := Vector2.ZERO
	var hazard_cells: Array[Vector2i] = []

	for y in range(rows.size()):
		var linha: String = rows[y]
		for x in range(linha.length()):
			var ch := linha[x]
			var celula := Vector2i(x, y)
			var centro := Vector2((float(x) + 0.5) * CELL, (float(y) + 0.5) * CELL)
			walls.set_cell(celula, 1 if ch == "#" else 0, Vector2i.ZERO)
			if roads != null and (ch in ["=", ":", "-", "_"] or ch == "A"):
				roads.set_cell(celula, 0, Vector2i.ZERO)
			match ch:
				"^":
					hazard_cells.append(celula)
				"P":
					pos_jogador = centro
				"E":
					var m := Marker2D.new()
					m.name = "Spawn_%d_%d" % [x, y]
					m.position = centro
					spawns.add_child(m)
				"B":
					pos_boss = centro
				"R":
					pos_reach = centro
				"c", "b", "A", "N", "F", "T", "D", "G":
					var kind: String = KIND_POR_CHAR[ch]
					if ch == "D":
						kind = "tree"
					var prop: Node2D = prop_scene.instantiate()
					prop.name = "Prop_%s_%d_%d" % [kind, x, y]
					prop.set("kind", kind)
					prop.position = centro
					var sprite: Sprite2D = prop.get_node("Body")
					sprite.texture = tex_por_kind.get(kind)
					if kind == "rocket":
						sprite.scale = Vector2(0.14, 0.14)
					elif kind == "car":
						sprite.scale = Vector2(0.45, 0.45)
					elif kind == "tree":
						sprite.scale = Vector2(0.8, 0.8)
					else:
						sprite.scale = Vector2(0.8, 0.8)
					props.add_child(prop)

	root.set("hazard_cells", hazard_cells)

	var player: Node2D = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	player.name = "Player"
	player.position = pos_jogador
	root.add_child(player)

	var boss_marker := Marker2D.new()
	boss_marker.name = "BossMarker"
	boss_marker.position = pos_boss
	root.add_child(boss_marker)

	var reach := Marker2D.new()
	reach.name = "ReachZone"
	reach.position = pos_reach if pos_reach != Vector2.ZERO else pos_boss
	root.add_child(reach)

	_build_hud(root)

	_dono_recursivo(root, root)
	var packed := PackedScene.new()
	var erro_pack := packed.pack(root)
	if erro_pack != OK:
		return erro_pack
	return ResourceSaver.save(packed, "res://scenes/levels/%s.tscn" % chave)
