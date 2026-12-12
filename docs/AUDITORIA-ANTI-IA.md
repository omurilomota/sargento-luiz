# Auditoria Anti-IA — modo auditoria (não bloqueia)

Gerado por `tools/anti_ia_audit.mjs`. Portões nascem reportando; bloqueiam por área quando o dono aprova o conserto (docs/ANTI-IA.md).

## semChecklist (1)

- **godot/scripts/systems/run_state.gd** — 16 lugares sem pessoa/revela/custo declarados
  - conserto sugerido: Dono preenche os campos (conteúdo é dele); schema vira obrigatório quando ele aprovar.

## semSimetria (5)

- **godot/data/generated/migdog.json → espaco (Espaço)** — espelho vertical 0.877, horizontal 0.830 (máx 0.877 > 0.85; contagem de todas as células)
  - conserto sugerido: Quebrar o espelho movendo parede/prop de um lado; conferir o novo score nesta auditoria.
- **godot/data/generated/migdog.json → bunker (Bunker Central)** — espelho vertical 0.870, horizontal 0.763 (máx 0.870 > 0.85; contagem de todas as células)
  - conserto sugerido: Quebrar o espelho movendo parede/prop de um lado; conferir o novo score nesta auditoria.
- **godot/data/generated/migdog.json → rodovia (Rodovia)** — espelho vertical 0.927, horizontal 0.760 (máx 0.927 > 0.85; contagem de todas as células)
  - conserto sugerido: Quebrar o espelho movendo parede/prop de um lado; conferir o novo score nesta auditoria.
- **godot/data/generated/migdog.json → hospital (Hospital de Campanha)** — espelho vertical 0.963, horizontal 0.953 (máx 0.963 > 0.85; contagem de todas as células)
  - conserto sugerido: Quebrar o espelho movendo parede/prop de um lado; conferir o novo score nesta auditoria.
- **godot/data/generated/migdog.json → ponte (Ponte)** — espelho vertical 0.930, horizontal 0.893 (máx 0.930 > 0.85; contagem de todas as células)
  - conserto sugerido: Quebrar o espelho movendo parede/prop de um lado; conferir o novo score nesta auditoria.

## semIntacto (1)

- **godot/assets/sprites/tiles/{piso_,parede_}_*.png** — 14/20 tiles com salto borda->interior > 30 e > 2x o gradiente interno: parede_areia_00.png (56.8/27.9, máx 56.8), parede_concreto_fundo.png (30.3/15.4, máx 30.3), parede_hospital_00.png (62.5/127.0, máx 127.0), parede_predio_00.png (13.8/36.2, máx 36.2), parede_predio_01.png (14.8/33.7, máx 33.7), piso_areia_00.png (93.9/99.0, máx 99.0), piso_grama_00.png (38.0/39.2, máx 39.2), piso_hospital_00.png (65.5/72.4, máx 72.4), piso_madeira_00.png (47.5/51.2, máx 51.2), piso_metal_00.png (47.1/48.0, máx 48.0), piso_pedra2_00.png (50.7/60.4, máx 60.4), piso_pedra_00.png (34.6/9.0, máx 34.6), piso_terra2_00.png (50.6/40.6, máx 50.6), piso_terra_00.png (69.6/61.0, máx 69.6)
  - conserto sugerido: Remover a moldura de 1px dos tiles no normalize_art.py (não tratar a borda da imagem como vizinha de transparente), regenerar e re-medir; conferir a grade a cada 64px no visual.

## semSimetria — medições por mapa (godot/data/generated/migdog.json)

Fração de células iguais ao espelho vertical/horizontal contando todas as células (inclusive '.' de chão, que infla a base; o limiar 0.85 é sobre essa contagem). Acima do limiar vira achado acima, exceto a exceção declarada.

- **cidade (Cidade em Ruínas)** — vertical=0.653 horizontal=0.700 máx=0.700 — exceção declarada (praça do VIGIA); não vira alerta
- **floresta (Floresta)** — vertical=0.523 horizontal=0.543 máx=0.543
- **caverna (Caverna)** — vertical=0.720 horizontal=0.490 máx=0.720
- **fabrica (Fábrica)** — vertical=0.810 horizontal=0.743 máx=0.810
- **pantano (Pântano)** — vertical=0.727 horizontal=0.550 máx=0.727
- **castelo (Castelo)** — vertical=0.830 horizontal=0.830 máx=0.830
- **vulcao (Vulcão)** — vertical=0.783 horizontal=0.690 máx=0.783
- **espaco (Espaço)** — vertical=0.877 horizontal=0.830 máx=0.877 — ALERTA (> 0.85)
- **bunker (Bunker Central)** — vertical=0.870 horizontal=0.763 máx=0.870 — ALERTA (> 0.85)
- **rodovia (Rodovia)** — vertical=0.927 horizontal=0.760 máx=0.927 — ALERTA (> 0.85)
- **hospital (Hospital de Campanha)** — vertical=0.963 horizontal=0.953 máx=0.963 — ALERTA (> 0.85)
- **trens (Pátio de Trens)** — vertical=0.733 horizontal=0.580 máx=0.733
- **ponte (Ponte)** — vertical=0.930 horizontal=0.893 máx=0.930 — ALERTA (> 0.85)
- **refinaria (Refinaria)** — vertical=0.777 horizontal=0.787 máx=0.787
- **subestacao (Subestação)** — vertical=0.757 horizontal=0.683 máx=0.757
- **porto (Porto)** — vertical=0.717 horizontal=0.550 máx=0.717
