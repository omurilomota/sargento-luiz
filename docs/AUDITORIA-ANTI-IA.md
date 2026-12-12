# Auditoria Anti-IA — modo auditoria (não bloqueia)

Gerado por `tools/anti_ia_audit.mjs`. Portões nascem reportando; bloqueiam por área quando o dono aprova o conserto (docs/ANTI-IA.md).

## semChecklist (1)

- **godot/scripts/systems/run_state.gd** — 16 lugares sem pessoa/revela/custo declarados
  - conserto sugerido: Dono preenche os campos (conteúdo é dele); schema vira obrigatório quando ele aprovar.

## semSimetria (1)

- **—** — não medido ainda (score de espelhamento por pendurar)
  - conserto sugerido: Implementar com os distritos da V3; exceção declarada: praça do VIGIA.

## semIntacto (1)

- **—** — não medido ainda (variância/costura por pendurar)
  - conserto sugerido: Generalizar a prova do hospital (tiles.test T3) pro Godot no passe de desgaste.
