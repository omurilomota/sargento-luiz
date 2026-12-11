# Arquitetura Godot 4 — Sargento Luiz

> Godot **4.7.2.stable** pinado (G5). GDScript. **Web primeiro pro beta**
> (G9, revoga o desktop-primeiro do G3); Steam depois, mesmo projeto.
> Monorepo: este projeto vive em `godot/`; o TS em `src/` fica intacto
> até o gate da vertical slice.

## Princípios

1. **Dado em Resource, regra em script:** armas, inimigos, chefes, fases,
   perks e diálogos são `.tres` editáveis no Inspector (é o `config.ts`
   virando dado curado). Trocar número de balanceamento não é commit de
   código.
2. **Cena editável é a fonte da arte:** nível é `TileMapLayer` pintado no
   editor + `Marker2D`/props posicionados; script não desenha cenário.
3. **Contratos do TS portam como teste, não como código copiado:**
   flow field com custo de hazard, swept de projétil, ammo por arma,
   teto de dano da `ameaca.ts` — cada um nasce com o seu teste GUT/smoke.
4. **Autoload só com justificativa:** reservados `SaveSystem` e
   `AudioDirector`, e só entram quando o primeiro consumidor real existir
   (Sprint 1+). Nada de EventBus global.

## Estrutura

```
godot/
├── project.godot          # 1280×720, stretch canvas_items, GL Compatibility
├── scenes/
│   ├── boot/main.tscn     # menu inicial fiel ao drawMenu do TS (G10)
│   ├── player/  enemies/  bosses/  weapons/  projectiles/
│   ├── levels/  objects/  effects/  ui/
├── scripts/               # systems/, resources/, components/
├── data/                  # .tres (armas, inimigos, chefes, fases, perks)
├── assets/                # curadoria com licença — ver docs/ASSETS-CATALOGO.md
├── tests/                 # smoke hoje; GUT a partir do Sprint 1
└── docs/                  # auditoria, bíblia, catálogo, arquitetura, testes
```

## Camadas físicas (nomes em `project.godot`)

1 World · 2 Player · 3 Enemy · 4 PlayerProjectile · 5 EnemyProjectile ·
6 Props · 7 Pickups · 8 NPC. Paredes são tiles com colisão do
`TileMapLayer`; props bloqueantes são `StaticBody2D` com a forma editada
no editor.

## Sistemas centrais (Sprint 1, resumo)

- **Jogador:** `CharacterBody2D` + poses do Kenney trocadas por estado da
  arma (as 6 poses não são frames de animação); `Camera2D` com smoothing
  e limites do nível.
- **Armas:** `WeaponData` (Resource) + estado por instância (ammo por
  arma, recarga que viaja na troca, jam, qualidade, peças). Projétil:
  `Area2D` com varredura segmentada; explosivo detona uma única vez.
- **IA:** flow field em GDScript recomputado por célula do jogador —
  replica o contrato provado do TS (porta de 1 célula, custo de hazard,
  campo-alvo do `protect`). `NavigationAgent2D` nativo fica como
  alternativa rejeitada (ver `DECISIONS-GODOT.md`).
- **Chefões:** `BossData` com `pattern` (faixa de HP → ação + telegrafia),
  executor único — igual ao `boss.ts`, sem `if` por fase.
- **Objetivos:** diretor por fase com os 6 kinds (`clear`, `survive`,
  `destroy`, `protect`, `reach`, `collect`); fase nunca fecha com chefe
  vivo.
- **UI:** `CanvasLayer` + `Control` ancorado (HP, XP, arma/munição,
  skills, objetivo, minimapa desenhado das células, barra de chefe).
  Resolução 1280×720 com stretch `expand`.
- **Áudio:** buses Master/Music/SFX/Ambience; pool de players; música
  com crossfade por tweens; SFX somente de arquivo.
- **Save:** `user://`, schema versionado, migração documentada das
  chaves legadas do navegador.

## InputMap planejado (Sprint 1)

`move_*` (WASD), `dash` (Espaço), `shield` (E), `fury` (F, com gate de
história), `reload` (R), `weapon_1..9`/`weapon_prev` (Q), `sheet` (TAB),
`medkit` (H), `music` (M), `sfx` (S), `options` (O), `pause` (Esc) —
ações, nunca tecla solta no código. P2 (setas) entra no Sprint 4 com a
decisão de câmera compartilhada.
