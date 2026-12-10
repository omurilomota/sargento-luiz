# SARGENTO LUIZ — Godot 4

Reconstrução do jogo (hoje TypeScript + Vite + Canvas 2D em `../src`) em
**Godot 4.3.stable + GDScript**, no mesmo repositório (monorepo). O projeto
TypeScript continua sendo a referência comparável até a vertical slice ser
aprovada; nada em `../src` é alterado pela migração.

## Estado — Sprint 0 (2026-12-10)

Esqueleto + auditoria completa. Ainda não há gameplay: a cena inicial é um
marcador de esqueleto, não arte final. O plano por etapas está em
`docs/ARQUITETURA-GODOT.md`.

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
