# Checklist completo — réplica Godot do Sargento Luiz

Fonte única de verdade do que falta. Formato por item:

`- [done|pendente|bloqueado] ID título | evidência: caminho#símbolo`

`done` exige evidência que o auditor (`node tools/verificar_tudo.mjs`)
confere: o caminho existe e o símbolo aparece nele. Item sem
evidência válida reprova na auditoria. Pedido novo do dono entra
aqui ANTES de executar. Nunca afirmar "falta X" fora desta lista.

## Base já provada (revalidar no gate final)

- [done] BASE-01 Menu fiel ao TS (modos/classes/rodapé) | evidência: godot/tests/menu_test.gd#MENU TEST GODOT OK
- [done] BASE-02 Campanha encadeada fase→loja→próxima→menu | evidência: godot/tests/menu_test.gd#Phase_rodovia
- [done] BASE-03 Intro destravada (clique/ENTER/movimento) e boneco anda | evidência: godot/tests/gameplay_test.gd#GAMEPLAY TEST GODOT OK
- [done] BASE-04 Classes como .tres aplicadas (dano/vel/recarga/cura) | evidência: godot/scripts/player/player.gd#apply_class
- [done] BASE-05 4 modos funcionais (campanha/hardcore/bots/P2) | evidência: godot/tests/modes_test.gd#MODES TEST GODOT OK
- [done] BASE-06 Áudio por buses Music/SFX com persistência | evidência: godot/tests/audio_test.gd#AUDIO TEST GODOT OK
- [done] BASE-07 Asfalto da Rodovia desenhado | evidência: godot/tests/gameplay_test.gd#Roads
- [done] BASE-08 Boca da arma sem deriva (filha do sprite) | evidência: godot/scripts/player/player.gd#_posicao_boca
- [done] BASE-09 HUD 3 colunas + minimapa + barra de chefe | evidência: godot/tests/hud_test.gd#HUD TEST GODOT OK
- [done] BASE-10 Animação corporal (passo/idle/dash fantasma) | evidência: godot/tests/anim_test.gd#ANIM TEST GODOT OK
- [done] BASE-11 Tint levantada e gosma dos zumbis | evidência: godot/scripts/enemies/enemy.gd#_gosma
- [done] BASE-12 Sprites e escala próprios dos 17 chefes | evidência: godot/scripts/resources/boss_data.gd#visual_scale
- [done] BASE-13 Gitflow+gitmoji: s4→develop e s5→develop mergeados | evidência: godot/docs/DECISIONS-GODOT.md#G15

## A1 Cutscenes

- [done] CUT-01 Falas de abertura completas das 16 fases (story.ts) | evidência: godot/scripts/systems/intro_lines.gd#cidade
- [done] CUT-02 Typewriter: 1º avanço completa, 2º avança; retrato do falante | evidência: godot/scripts/ui/slice_hud.gd#complete_typing
- [done] CUT-03 Sequências de evento da campanha (Amigo/Médico/Júlio/Nando/Virada/Pós-morte/Pós-doutor/fogete) com flags persistentes | evidência: godot/scripts/levels/phase_level.gd#_iniciar_evento
- [done] CUT-04 Epílogo jogável após o NÚCLEO (cena própria, não só linhas) | evidência: godot/scripts/ui/epilogue.gd#go_menu

## A2 Loja e economia

- [done] ECO-01 Medkit em estoque (H usa) + upgrades permanentes da run | evidência: godot/scripts/player/player.gd#usar_medkit
- [done] ECO-02 Score de abates e combo com decay no HUD | evidência: godot/scripts/ui/slice_hud.gd#registrar_abate
- [done] ECO-03 Comprar/equipar armas na loja com progressão de posse (começar só com a pistola) | evidência: godot/scripts/levels/phase_level.gd#buy_weapon
- [done] ECO-04 Condição/qualidade da arma, jam, peças equipáveis e combos de sinergia | evidência: godot/scripts/weapons/weapon_controller.gd#is_jammed
- [done] ECO-05 Perks em escada do TS (1 dos 3 casa com a build) + NPC de loja | evidência: godot/scripts/levels/phase_level.gd#buy_perk
- [done] SHOP-01 Loja em seções como a do TS (Armas/Consumo/Peças/Upgrades/Perk/Skins/Diário), sem atirar com ela aberta e abertura animada | evidência: godot/scripts/ui/slice_hud.gd#_secao_loja
- [done] PROP-01 Barril explosivo com cara de barril (tile_505 é braço de sofá do pack, não barril) | evidência: godot/assets/sprites/props/barril_00.png + godot/tools/gen_barrel.ps1
- [done] TRAV-01 Modo Travessia no menu: ordem de fases remixada por run (seed, Cidade sempre primeira) | evidência: godot/scripts/systems/run_state.gd#preparar_travessia
- [done] TRAV-02 Crachá roubável: agente registrado dropa, disfarce temporário faz os registrados pararem | evidência: godot/scripts/enemies/enemy.gd#registrado
- [done] TRAV-03 Lembranças equipáveis na loja (Crachá do Arthur, Rádio do Vale; slots e posse persistida) | evidência: godot/scripts/levels/cidade_ruinas.gd#alternar_lembranca
- [done] TRAV-04 Perda permanente na Cidade (Travessia): protegido morto grava flag no save, retry não desfaz | evidência: godot/scripts/levels/cidade_ruinas.gd#_ao_protegido_morrer
- [done] TRAV-05 Ritmo Travessia: spawn por orçamento (trickle) e arquétipo novo por onda na Cidade | evidência: godot/scripts/levels/cidade_ruinas.gd#_tick_spawn_travessia
- [done] DIA-01 Diálogo de combate transitório (crachá/rádio): avança com clique/ENTER e fecha sozinho; nome do falante sem sobrepor o texto | evidência: godot/scripts/ui/slice_hud.gd#radio_line
- [done] DESIA-01 Chefes com nome funcional (Dispersor, Porteiro, Fundidor…), sem PRIME/QUEEN/MOTHERSHIP na tela | evidência: godot/scripts/resources/enemy_data.gd#nome_mostrar
- [done] DESIA-02 Assinatura visual: grain+dither em tela cheia com toggle na pausa | evidência: godot/shaders/grain.gdshader
- [done] DESIA-03 Desgaste manual na Cidade (manchas de uso à mão, especificação do ladrilho do hospital) | evidência: godot/scripts/levels/cidade_ruinas.gd#_montar_desgaste_cidade
- [done] DESIA-04 Pool da Travessia só com lugares ancorados em alguém (ordem por seed dentro do pool) | evidência: godot/scripts/systems/run_state.gd#preparar_travessia
- [done] DESIA-05 Simetrias quebradas: Vigia volta como elite na onda 3 e a Ponte não tem chefe | evidência: godot/scripts/levels/cidade_ruinas.gd#_spawn_vigia_elite
- [done] DESIA-06 Sem marketing de contador no jogo (frase-cápsula no lugar de "16 fases/chefes") | evidência: godot/scripts/boot/main.gd
- [done] DOC-01 Consolidação documental: REGRAS-DO-PRODUTO.md curto; TODO/STATUS/PENDENCIAS/FUTURO/IDEIAS/DECISIONS/REVIEW congelados em docs/archive/ | evidência: docs/REGRAS-DO-PRODUTO.md
- [done] MEC-01 Scroll da loja: hover não rola (só teclado W/S e abertura) | evidência: godot/scripts/ui/slice_hud.gd#_selecionar_loja
- [done] MEC-02 Fala de combate vira legenda de rádio no topo (sem caixa grande) | evidência: godot/scripts/ui/slice_hud.gd#radio_line
- [done] MEC-03 Munição por calibre: reserva finita por família, drop por tipo de inimigo, loja por calibre | evidência: godot/scripts/weapons/weapon_controller.gd#add_reserve
- [done] HIST-01 História viva na Cidade: intro menor, beats de rádio no cenário/ondas e diário por evento | evidência: godot/scripts/levels/cidade_ruinas.gd#_beat_historia
- [done] LOJA-02 Estoque rotativo de 3 armas por visita com ícone da arma do pack; skins fora da prateleira | evidência: godot/scripts/ui/slice_hud.gd#set_shop_weapons
- [done] CARRO-01 Carro com HP finito: baleado demais vira sucata escura que fica na cena | evidência: godot/scripts/objects/prop.gd#_virar_sucata
- [done] INIM-01 Movimento inimigo: strafe com flow e inversão ao bater, anti-travamento com passo lateral | evidência: godot/scripts/enemies/enemy.gd#_anti_travamento
- [done] RUA-01 Avenidas de asfalto na Cidade em Ruínas (camada de ruas sobre o chão de terra) | evidência: godot/scripts/levels/cidade_ruinas.gd#_montar_ruas_cidade
- [done] CARRO-02 Carro HP 80 com fuligem progressiva conforme apanha | evidência: godot/scripts/objects/prop.gd#_cor_do_carro
- [done] INIM-02 Inimigo persegue sem travar no prop: desvio por percepção medido em playtest | evidência: godot/scripts/enemies/enemy.gd#_desvio_por_percepcao
- [done] HIST-02 Intro da Cidade restaurada (8 falas) + contexto do crachá na 1ª coleta + beat pós-Vigia | evidência: godot/scripts/levels/cidade_ruinas.gd#_ao_coletar_cracha
- [done] CASA-01 Três casas escavadas na Cidade (interior, porta, loot e beat de rádio por casa) | evidência: godot/scripts/levels/cidade_ruinas.gd#_montar_casas_e_parque
- [done] CASA-02 Parque no noroeste da Cidade (grama, árvores, beat de rádio) | evidência: godot/scripts/levels/cidade_ruinas.gd#_montar_casas_e_parque
- [done] F0-01 Documentos da V3 no repo (DIREÇÃO-V3, ANTI-IA, AGENT-OPS) + patches no AGENTS.md + CODEOWNERS | evidência: docs/DIREÇÃO-V3.md
- [done] F0-02 Auditoria anti-IA em modo auditoria (semEpico/semContador/semChecklist/semReset) com relatório | evidência: tools/anti_ia_audit.mjs
- [done] F1-01 TAB Missões na ficha (cadeia da Cidade por flags) | evidência: godot/scripts/ui/slice_hud.gd#set_missoes
- [done] F1-02 Vasculha com tempo e persistência (loot/cache/corpos, save round-trip) | evidência: godot/scripts/objects/loot_pickup.gd#tempo_busca
- [done] F1-03 Ruído de tiro acelera a pressão de horda na Cidade | evidência: godot/scripts/weapons/weapon_controller.gd#shot_fired
- [done] F1-04 Corpo do Tiago: saquear × enterrar com remorso no save | evidência: godot/scripts/levels/cidade_ruinas.gd#_ao_coletar_loot
- [done] F1-05 Nivaldo na garagem: primeira fala + missão da cancela no TAB | evidência: godot/scripts/levels/cidade_ruinas.gd#_spawn_nivaldo
- [done] F2-01 Bala no parque: encontro, late-alerta, morde, morre pra sempre e coleira vira lembrança | evidência: godot/scripts/objects/dog.gd#_alertar
- [done] F2-02 Barricada de móvel na porta das casas (toggle persistente) | evidência: godot/scripts/levels/cidade_ruinas.gd#_alternar_barricada
- [done] F2-03 Portão norte: crachá do Vigia + bateria do helicóptero abrem a saída pra Rodovia | evidência: godot/scripts/levels/cidade_ruinas.gd#_abrir_portao_norte
- [done] F3-01 Três casas novas (Zuleica, Recusa, Clínica da Célia) com loot e beat | evidência: godot/scripts/levels/cidade_ruinas.gd#_spawn_npc_cidade
- [done] F3-02 Sucata como moeda e troca diegética (Nivaldo/Célia) | evidência: godot/scripts/levels/cidade_ruinas.gd#_ao_coletar_loot
- [done] F3-03 Contador de registros/recusas e remorso ligando a fúria | evidência: godot/scripts/player/player.gd#_fator_remorso
- [done] F3-04 Rádio de notícias depois da Zuleica | evidência: godot/scripts/levels/cidade_ruinas.gd#_tick_radio_noticias
- [done] F4-01 Rodovia: beat das duas xícaras na intro | evidência: godot/scripts/systems/intro_lines.gd#rodovia
- [done] F4-03 Recarga com gesto: pose de reload enquanto recarrega | evidência: godot/scripts/player/player.gd#_update_pose
- [done] F4-02 Passo por material e cápsulas persistentes — sem arquivo de som de passo no repo (regra: som só de arquivo) | evidência: godot/scripts/player/player.gd#_passo_por_material
- [done] EXPLO-01 Cidade explorável sem ondas: zonas por missão, residentes por lugar, pressão por ruído | evidência: godot/scripts/levels/cidade_ruinas.gd#_spawn_ambiente
- [done] CHAR-01 Elenco nomeado desenhado do zero (Nivaldo, Célia, Zuleica, Tiago) com silhueta própria | evidência: godot/tools/gen_characters.py
- [done] CHAR-02 Inimigos comuns redesenhados do zero (grunt, runner, cuspidor, tanque, mutante, arqueiro) | evidência: godot/tools/gen_characters.py
- [done] NPC-01 Interação com NPC: prompt E, diálogo na caixa com avanço, troca por sucata no ato | evidência: godot/scripts/ui/slice_hud.gd#falar_como
- [done] CASA-03 Interiores se revelam só ao entrar; cadeiras sem explosão no lugar de barris-móveis | evidência: godot/scripts/levels/cidade_ruinas.gd#_checar_zonas_historia
- [done] GODOT47-01 Remover o Godot 4.7 do PC (sobra só a 4.8) | evidência: docs/REGRAS-DO-PRODUTO.md#Travessia
- [done] EXPLO-02 Densidade e nascimento com sentido: menos residentes, longe do jogador, fade-in | evidência: godot/scripts/levels/cidade_ruinas.gd#_spawn_ambiente
- [done] SPARK-01 Impacto com cor por material (laranja no carro, gosma no corpo, poeira na parede) | evidência: godot/scripts/projectiles/projectile.gd#_spawn_spark
- [done] CERCA-01 Borda da Cidade vira cerca gerada, não fachada de prédio | evidência: godot/tools/gen_fence.py
- [done] CHAR-03 Resto dos tipos de inimigo e poses do Rios desenhados do zero | evidência: godot/tools/gen_characters.py
- [done] PERNA-01 Caminhada por tipo: 4 frames gen2 fiados no BodyAnim, pernas de passo redesenhadas | evidência: godot/scripts/enemies/enemy.gd#walk_frames
- [done] ZONA-02 Residente por zona uma vez só: cruzar a borda não farma moradores | evidência: godot/scripts/levels/cidade_ruinas.gd#_zonas_povoadas
- [done] CUT-05 Abertura da Cidade com a história completa da fase (intro_lines) e beats de primeiro encontro | evidência: godot/scripts/levels/cidade_ruinas.gd#INTRO_LINES
- [done] PREDIO-01 Prédio visitável: porta → cena interior térreo → escada → 2º andar → volta à rua | evidência: godot/scenes/levels/predio_terreo.tscn
- [done] VISUAL-01 Matriz visual em jogo (inimigos andando/girando, fases e modos) conferida em captura e limpa | evidência: godot/tests/travessia_test.gd#TRAVESSIA TEST GODOT OK
- [done] ARTE-01 Bíblia de estilo + normalização de todos os sprites (paleta, contorno, saturação) | evidência: docs/ESTILO.md
- [done] ARTE-02 Pisos/paredes novos sob a bíblia (variantes com desgaste geradas, normalizadas) | evidência: godot/tools/gen_floors.py
- [done] PORTAO-01 Fluxo pós-Vigia: fechar a loja não avança — quem atravessa é o portão norte | evidência: godot/scripts/levels/cidade_ruinas.gd#_finish_slice
- [done] MOCH-01 Mochila de 8 slots persiste no save e é largada na morte | evidência: godot/scripts/systems/save_system.gd#backpack_add
- [done] PASSO-01 Som de passo por material (arquivos gerados) conforme a superfície | evidência: godot/scripts/player/player.gd#_passo_por_material
- [done] DOG-02 Sprite próprio do Bala gerado por script (sem importar o Pardal do TS) | evidência: godot/tools/gen_dog.py
- [done] ARTE-03 Elenco nomeado com sprite próprio gerado (Nivaldo, Célia, Zuleica, Tiago) | evidência: godot/tools/gen_npcs.py
- [done] ARTE-04 Ícones de loot próprios (medkit, sucata, chave, bateria) | evidência: godot/tools/gen_icons.py
- [done] ARTE-05 Sons de ação gerados (latido, vasculhar, porta, barricada, estática) | evidência: godot/tools/gen_sfx.py
- [done] ARTE-06 Silhuetas próprias pros inimigos mais usados + partículas por tipo | evidência: godot/tools/gen_enemies.py
- [done] ARTE-07 semSimetria/semIntacto medidos no auditor + créditos conferidos | evidência: tools/anti_ia_audit.mjs

## A3 Chefes e objetivos

- [done] BOS-01 Padrões base: leque por faixa de HP, investida telegrafada, enrage por dado | evidência: godot/scripts/enemies/boss.gd#enrage_below
- [done] BOS-02 Invocação de reforços nos marcos de 66%/33% do HP | evidência: godot/scripts/enemies/boss.gd#_invocar
- [done] BOS-03 Padrão único completo por chefe contra o pattern do TS (summons variados, fases, estruturas) | evidência: godot/scripts/enemies/boss.gd#_invocar
- [done] BOS-04 Relógio da queda da ponte (aviso, dano, tremor, rearme) | evidência: godot/scripts/levels/phase_level.gd#_tick_ponte
- [done] BOS-05 Os 6 objetivos fechando fase (parity das 16) | evidência: godot/tests/parity_test.gd#PARITY TEST GODOT OK

## A4 HUD restante

- [done] HUD-01 Ficha TAB da arma com stats | evidência: godot/scripts/ui/slice_hud.gd#set_weapon_sheet
- [done] HUD-02 Loja em tela cheia com detalhe do item | evidência: godot/scripts/ui/slice_hud.gd#_selecionar_loja
- [done] HUD-03 Inventário HudData do TS item a item (powerups ativos, avisos ambientais, countdown de fim de fase) | evidência: godot/scripts/ui/slice_hud.gd#set_xp

## A5 Meta-sistemas

- [done] META-01 Conquistas persistentes com toast e SFX (8 definições) | evidência: godot/scripts/systems/achievements.gd#registrar_abate
- [done] META-02 Recorde de score e contadores persistidos | evidência: godot/scripts/systems/save_system.gd#set_best_score
- [done] META-03 Diário gravado a cada fase fechada (dados) | evidência: godot/scripts/systems/save_system.gd#add_diary
- [done] META-04 Telas de diário, recordes/leaderboard e skins equipáveis | evidência: godot/scripts/ui/slice_hud.gd#_diary_label
- [done] META-05 Tutorial contextual completo do primeiro minuto e dificuldade dinâmica | evidência: godot/scripts/levels/phase_level.gd#_dyn_mult

## A6 Save e migração

- [done] SAVE-01 Save v2 com recuperação de corrupto e roundtrip | evidência: godot/tests/save_test.gd#SAVE TEST GODOT OK
- [done] SAVE-02 Migração do save TS web (luiz.save) quando não há progresso Godot | evidência: godot/scripts/systems/save_system.gd#_migrar_do_ts_web
- [bloqueado] SAVE-03 Prova em navegador real: persistência web (IDBFS) e migração ponta a ponta — exige build web, fora da rodada por instrução do dono | evidência: godot/scripts/systems/save_system.gd#_migrar_do_ts_web

## A7 Publicação (bloqueada por instrução vigente do dono)

- [bloqueado] PUB-01 Build/export novo (web/windows) — não fazer build nesta fase | evidência: godot/export_presets.cfg#Web
- [bloqueado] PUB-02 Publicação web/Steam — não postar; conta e loja são do dono | evidência: godot/export_presets.cfg#Windows
- [done] PUB-03 Push para o remoto — ordem explícita executada (`develop` publicada até aed4daf) | evidência: godot/docs/DECISIONS-GODOT.md#G9
