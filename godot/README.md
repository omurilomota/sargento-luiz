# SARGENTO LUIZ — Godot 4

Reconstrução do jogo (hoje TypeScript + Vite + Canvas 2D em `../src`) em
**Godot 4.7.2.stable + GDScript**, no mesmo repositório (monorepo). O projeto
TypeScript continua sendo a referência comparável até a vertical slice ser
aprovada; nada em `../src` é alterado pela migração.

## Estado — Sprint 10 (2026-12-11): revisão completa independente

Auditoria do projeto inteiro sem confiar nos relatos anteriores:
suíte reexecutada do zero (zero `SCRIPT ERROR`/`Node not found`),
diagnóstico de árvore em todas as cenas, capturas conferidas e
sonda de performance na Fábrica (FPS médio, draws, nós estáveis).
Correções: barril só detona ao zerar o HP (regra do TS — era o
"móvel que explode" com um tiro), pausa com fundo escurecido e
painel ajustado, filhos duplicados de pack fora do editor inertes
em vez de removidos (G16), e o gerador reproduzível de sprites de
chefes/frames de caminhada (`tools/gen_boss_sprites.ps1`).

## Estado anterior — Sprint 9 (2026-12-11): áudio por buses, loja tela cheia, balas/gosma e chefes

Volume e mute dos buses `Music`/`SFX` (layout versionado), com
sliders no menu e na pausa. Loja em tela cheia: escurece o mundo,
duas colunas (itens + detalhe com ícone/preço/nível), navegação
W/S/ENTER/ESC. Boca da arma filha do sprite — o tiro nasce sempre
onde a arma está, sem deriva de bob/recoil/tween. Projéteis com arte
de bala do pack, tinta por arma e clarão na boca; cuspe gosmento dos
tipos `goo_color`, borrifo no hit e decalque no chão na morte.
Tint dos inimigos levantada (zumbis legíveis) e os 17 chefes com
sprite e escala próprios das famílias Kenney já licenciadas.
Trabalho commitado em fluxo gitmoji/gitflow (s4 → develop, s5),
sem build/export novo e sem Steam nesta rodada.

## Estado anterior — Sprint 8 (2026-12-11): HUD/loja temáticos, asfalto da Rodovia, boca da arma

Placas com borda latão atrás dos clusters (esquerda, centro, chefe e
minimapa) e ficha da arma com ícone no canto inferior direito; loja
reconstruída no script compartilhado — cabeçalho, linhas com
ícone/título/descrição/preço e rodapé de atalhos do TS. Rodovia
ganhou o layer `Roads` de asfalto sobre as células de estrada do mapa
TS (builder; carros incluídos), acabando o visual de piso interno.
Boca da arma corrigida: o `Muzzle` gira com a mira a 24px do centro e
o projétil nasce 6px à frente do marcador (antes ficava fixo a leste).

## Estado anterior — Sprint 7 (2026-12-11): HUD 3 colunas, animação corporal, configurações

HUD refeito no script compartilhado: esquerda (HP, escudo em bolas,
munição + barra de recarga, moedas, skills), centro (nome da fase +
score, barra e rótulo de onda, objetivo/detalhe, barra de HP e
telegraph do chefe), direita (minimapa do mapa real e toasts), dica
contextual no rodapé; diálogo com typewriter (1º clique completa, 2º
avança), chip do falante e retrato do pack; pausa navegável
(continuar/música/efeitos/menu). Personagens ganharam corpo animado
via `BodyAnim`: balanço de passo por distância, respiração idle,
recuo de tiro, soco no hit, fantasma no dash e queda na morte —
valendo para player, P2, bots, inimigos e chefes. Configurações do
menu ganharam sliders de volume (música/efeitos, persistidos) e
toggle de tela cheia; loja ganhou o upgrade de escudo (+1 carga).
Sem build/export novo nesta sprint, a pedido do dono.

## Estado anterior — Sprint 6 (2026-12-11): gameplay destravado, modos, loja e falas

Correção do boneco estático: a caixa de diálogo das 16 fases estava com
largura zero (faltava `anchor_right` no `DialoguePanel` gerado) — a intro
ficava invisível e o player, com a física desligada até o fim da fala,
parecia travado. Intro agora avança por clique (em `_input`, antes da
GUI), ENTER ou tecla de movimento, com as falas de abertura de cada fase
extraídas das cutscenes do `story.ts` (`scripts/systems/intro_lines.gd`).
**Os 4 modos estão ligados:** COMPETITIVO com bots (`data/bots/*.tres`,
moedas por dificuldade, fora do contador de onda), LOCAL 2P com P2 de
setas+L (`is_p2` no Player, nasce ao lado do P1), HARDCORE sem loja/cura.
Loja pós-chefe ganhou upgrades permanentes da run (dano/velocidade/vida
no `RunState.up_*`, compostos com a classe). HUD dos níveis com labels
em tamanho real e munição/skills hidratados na entrada.

## Estado anterior — Sprint 5 (2026-12-11): menu, campanha, classes e áudio

Menu inicial refeito como réplica de `drawMenu` do TS em nós Control do
editor (modos 1–4, classes 5–8, rodapé de comandos, Config/Créditos,
grade de fases dev oculta atrás da tecla `D`); campanha encadeada
fase → loja → próxima até o NÚCLEO via `RunState`; classes como
`data/classes/*.tres` aplicadas no player (dano/velocidade/recarga/
cura por segundo do médico); HARDCORE ligado de ponta a ponta (sem
loja, sem cura); `AudioDirector` com músicas OGG em crossfade e SFX
de arquivo (música do menu, combate, chefe e loja). COMPETITIVO e
LOCAL aparecem desabilitados no menu até os sistemas existirem.
Alvo de publicação revisto (G9): **beta web primeiro** (preset
single-threaded), Steam depois no mesmo projeto.

## Estado anterior — Sprint 3 (2026-12-10)

Parity das 16 fases: dados extraídos de `../src/config.ts`/`maps.ts`
(23 inimigos, 17 chefes, 6 objetivos) em `data/*.tres` +
`data/generated/migdog.json`; cenas das 15 fases novas geradas por
`tools/build_levels.gd` e editáveis no editor; `tests/parity_test.tscn`
abre as 15, completa o objetivo, derruba a fila de chefes (desfile do
NÚCLEO incluso) e confere a loja. Pendente de refinamento por fase:
padrões únicos de chefe, arte final por bioma e balanceamento fino
no editor (os números vêm do TS como ponto de partida).

## Rodar / testar

```powershell
& <godot-4.3> --headless --path godot --import
& <godot-4.3> --headless --path godot --script res://tests/smoke_test.gd
```

CI: `.github/workflows/godot-ci.yml` (importação + smoke, versão pinada).

## Documentos

- `docs/AUDITORIA.md` — inventário verificado do projeto TS
- `docs/BIBLIA-NARRATIVA.md` — cânone confirmado × proposta × pendente
- `docs/ASSETS-CATALOGO.md` — packs, licenças e lacunas (top-down puro)
- `docs/ARQUITETURA-GODOT.md` — cena/script/objetivo da reconstrução
- `docs/TESTES.md` — estratégia e contratos a portar
- `docs/DECISIONS-GODOT.md` — decisões G1–G8
