# Catálogo de assets — migração Godot

> Decisão de direção (Sprint 0): **perspectiva top-down pura**. Consequência
> imediata: o pack Screaming Brain (oblíquo, com altura assada) **não** entra
> como terreno final da slice — fica como referência histórica. Inventário
> completo de origem/licença está em `public/assets/CREDITS.md` (fonte de
> verdade); aqui fica o recorte para a migração, com lacunas.

## Packs existentes e destino

| ID | Pack | Licença | Uso no TS | Destino no Godot |
|---|---|---|---|---|
| A1 | Kenney Top-down Shooter | CC0 | 9 personagens × 6 poses, 524 tiles, armas de pose | **Manter** — corpos/poses; tiles chapados (453/520 medidos) só após curadoria |
| A2 | Screaming Brain Top Down Dungeon | CC0 | pisos/paredes 64px dos 16 biomas | **Referência** — perspectiva incompatível; reavaliar tile a tile |
| A3 | Kenney Particle Pack | CC0 | muzzle, faíscas, fumaça | Manter |
| A4 | Kenney Racing Pack | CC0 | carcaças de carro (props permanentes) | Manter |
| A5 | Kenney Tower Defense Top-Down | CC0 | a torreta da loja | Manter |
| A6 | Kenney Pirate Pack + LPC Birds | CC0 | barcos e garças do Porto | Manter (fase Porto) |
| A7 | SpriteAttack FreeArt Topdown Zombies | CC0 | corpos `free1/2/3` dos recusantes | Manter |
| A8 | isaiah658 50+ Monsters 2D | CC0 | silhuetas de 6 chefes | Manter (chefs) |
| A9 | Kay Lousberg 2D Guns | CC0 | ícones de armas/loja (perfil) | **Só ícones** — nunca na mão (perspectiva) |
| A10 | harrison-lord Top-down Dog | CC-BY 3.0 | cachorro de guarda | Manter; crédito obrigatório na tela |
| A11 | Michael J Pierce Saturn V Rocket | CC-BY 3.0 | foguete do Castelo | **Placeholder** — dono desenhará o próprio |
| A12 | Kenney Platformer Art Deluxe | CC0 | moeda e gemas de power-up | Manter |

Autorais do projeto (CC0, gerados por `tools/gen_assets_*.py`): asfalto e
faixas da Rodovia, casas da Cidade, piso/parede de hospital, armas na mão
(13), árvores, trilho/trem/galão, tochas/painel/berço. **Manter** — são
top-down e já resolvem lacunas reais (asfalto, hospital, mão).

## Áudio existente

- Música: 5 faixas de Eric Matyas (soundimage.org, atribuição obrigatória)
  + 3 faixas soundimage.org por família de bioma — ver
  `public/assets/music/CREDITS.md`. Manter com crédito na tela.
- SFX: 52 chaves em `assets/sfx/` (Kenney CC0, OpenGameArt CC0, tiros de
  Vincent Sevedge **CC-BY 3.0** — crédito obrigatório) + ambiências de campo
  (Tsorthan Grove CC-BY 4.0, qubodup CC0, bart CC0/CC-BY). Manter.
- Regra herdada: síntese procedural em `audio.ts` é só fallback atrás de
  arquivo; no Godot, nenhum som novo nasce por síntese.

## Lacunas para a vertical slice (caça licenciada no Sprint 1, antes da arte)

1. **Tiles de piso/parede top-down com textura** para a Cidade em Ruínas
   (o Kenney é chapado; o Screaming Brain é oblíquo). Critério de aceite:
   tile seamless medido por pixel (sem faixa escura assada), cobertura
   ≥85%, saturação abaixo da dos personagens.
2. **Props de identidade da Cidade**: fachada de loja, toldo, poste, saco
   de areia (lacuna P2 em `PENDENCIAS.md`).
3. Um corpo de inimigo atirador orgânico legível para o `spitter` da slice
   (hoje: manequim com tint).
4. Fonte limpa (monospace/sans) com licença livre para a UI do Godot —
   nenhuma fonte empacotada hoje; **não inventar origem**: licenciar e
   registrar antes de usar.

Nenhum asset entra em `godot/assets/` sem linha neste catálogo (id,
licença, caminho, uso) registrada no mesmo PR.
