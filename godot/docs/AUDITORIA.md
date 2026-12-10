# Auditoria — migração TypeScript/Canvas → Godot 4

> Sprint 0, 2026-12-10, branch `feature/godot-s0-setup` (de `origin/develop`
> `15191b4`). Base de código do TS: `main` @ `e73a324` (merge do PR #11).
> Método: leitura do código e dos docs vivos (`README.md`, `STATUS.md`,
> `docs/DESIGN.md`, `docs/PENDENCIAS.md`, `docs/PREMISSA-V2.md`,
> `docs/HISTORIA-II-IV.md`, `docs/ASSETS.md`, `docs/IDEIAS.md`,
> `docs/FUTURO.md`, `public/assets/CREDITS.md`). Nenhuma afirmação abaixo
> veio de resumo de sessão: contagens foram conferidas em `src/config.ts`
> e `src/maps.ts`.

## 1. Estado atual verificado

| Métrica | Valor no disco | Evidência |
|---|---|---|
| Fases | 16 | `PHASES` em `src/config.ts:15` |
| "Biomas" | 16 chaves em `BIOMES` (1:1 com as fases hoje); os 9 de `docs/DESIGN.md` §4 são o desenho original, superado | `src/maps.ts:90` |
| Armas | 13 | `WEAPONS` em `src/config.ts:438` |
| Chefes de fase | 16 (1 por fase) | campo `boss` de cada fase |
| Tipos boss no total | 17 (16 de fase + `rogerioInf` roteirizado na Fábrica) | `ENEMY_TYPES`, `SCRIPTED_TYPES` |
| Tipos de inimigo | 40 (23 comuns + 17 boss), sobre ~12 corpos-base com tint/escala | `ENEMY_TYPES` em `src/config.ts:171` |
| Final | `NUCLEO_RUSH`: desfile de 4 chefes + `biomaquina` contínua | `src/config.ts:149` |
| Objetivos | 6 kinds: `clear`, `survive`, `destroy`, `protect`, `reach`, `collect` | `src/types.ts`, `src/systems/objectives.ts` |
| Modos | campanha, competitivo (bots), local 2P, hardcore | `src/systems/gameModes.ts` |
| Arquivos `src/` | 137 | disco |
| Arquivos de teste | 71 (docs dizem 68–69: **remedir na baseline do S0**) | `src/__tests__/` |
| Assets em `public/assets/` | 925 arquivos | disco |

## 2. Arquitetura existente (o que preservar é a regra, não a forma)

- `src/main.ts` concentra menu, input, update, draw, loja e cutscene
  (tamanho divergente entre docs: 2.555 linhas em `FUTURO.md` §1.6,
  ~3.950 em `PENDENCIAS.md` P1-8 — remediar na baseline).
- Mundo 30×20 células de 64px = 1920×1280, maior que a tela; câmera com
  uma translação por frame; terreno pré-renderizado com tint por bioma.
- Colisão círculo-vs-grid com deslize por eixo; projétil com colisão
  swept (ponto–segmento); flow field Dijkstra a partir da célula do
  jogador (custo 60 ao entrar em hazard) + campo-alvo para `protect`;
  passoDeCelula alinha o corpo nas portas de 1 célula.
- Boss data-driven: `pattern` com faixas de HP, ações e telegrafia.
- Progressão: `core/stats.ts` (registro de stats com clamp), escada de
  24 perks + 4 especiais (`systems/perks.ts`), `systems/ameaca.ts`
  (teto de dano por acerto: 35% comum / 20% chefe, pisos 14/24; escala
  do mundo 0,5/0,8 com teto), combos data-driven, economia arbitrada
  por `economia.test.ts` (banda 2,5–4,5× a renda de uma run).
- Cinco portões anti-IA na suíte Vitest (`semIA`, `semDesenho`,
  `semProcedural`, `semAssetQuebrado`, `semOrfao`) — o equivalente no
  Godot está em `TESTES.md`.
- **Armadilha conhecida:** `tools/genmaps.py` não reproduz `maps.ts`
  (decor manual de Pântano/Porto). Fonte de verdade dos mapas é o
  `maps.ts`; o gerador não entra na migração.
- Balanceamento medido por harness (`tools/fases-medidas.json`): o bot
  é o *piso* (não usa dash/escudo/fúria, não lê hazard, mira com erro
  conhecido P1-12). Números de HP/onda do TS são ponto de partida, não
  régua para o feel em Godot.

## 3. Funcionalidades implementadas × planejadas

**Implementadas (paridade obrigatória):** campanha 16 fases com cutscenes
e diário; combate (mira, dash, escudo, fúria com gate de história na
Fábrica, medkit); 13 armas com munição por arma, recarga que viaja na
troca, encasquilamento por arma, qualidades, peças e combos; explosivos
com detonação única; props destrutíveis (caixote, barril em cadeia,
ninho, tambor `collect`); cobertura que segura tiro inimigo; hazards
por bioma e eventos ambientais (terremoto, raio, tempestade com poças,
tornado, cinzas, frio); 6 objetivos; loja (armas, perks em escada,
talentos, peças, skins, serviços: contratado/torreta/cachorro);
ameaça que escala com o preparo; bots, 2P local com revanche, hardcore;
música OGG por contexto/família com crossfade; SFX por arquivo (52
chaves); save local com migração de prefixos; conquistas; minimapa e
ficha TAB.

**Planejadas/não implementadas (não portar como se existissem):** moral
↔ sorte e eventos entre fases (Sprint 7 do TODO, não iniciado); mural
de conquistas e de personagens (P1-2/P1-3); armaduras e slots de skill
(P1-5); muros quebráveis (P1-6); editor de fases; i18n (P1-10); online
 (**decidido adiado** em 2026-10-10); Parte II–IV além do desenho
aprovado em `HISTORIA-II-IV.md`.
