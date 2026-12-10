# SARGENTO LUIZ — Godot 4

Reconstrução do jogo (hoje TypeScript + Vite + Canvas 2D em `../src`) em
**Godot 4.3.stable + GDScript**, no mesmo repositório (monorepo). O projeto
TypeScript continua sendo a referência comparável até a vertical slice ser
aprovada; nada em `../src` é alterado pela migração.

## Estado — Sprint 3 (2026-12-10)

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
