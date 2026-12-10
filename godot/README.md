# SARGENTO LUIZ — Godot 4

Reconstrução do jogo (hoje TypeScript + Vite + Canvas 2D em `../src`) em
**Godot 4.3.stable + GDScript**, no mesmo repositório (monorepo). O projeto
TypeScript continua sendo a referência comparável até a vertical slice ser
aprovada; nada em `../src` é alterado pela migração.

## Estado — Sprint 2 (2026-12-10)

Vertical slice jogável: menu → Cidade em Ruínas (intro no rádio, 3 ondas
com respiro, VIGIA, loja mínima, pausa, game over) gerada por
`tools/build_cidade.gd` a partir do grid de `../src/maps.ts` e depois
editável no editor. Loop provado headless por `tests/slice_test.tscn`
(17 verificações) + captura de tela conferida (`tests/capture_slice.tscn`).
Arte de nível ainda é partida de trabalho: pisos/paredes do pack e do
projeto autoral, HUD funcional sem tema final.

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
