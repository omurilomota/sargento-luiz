# Decisões da migração Godot

| # | Onde | Decisão | Motivo | Alternativa rejeitada |
|---|---|---|---|---|
| G1 | raiz do repo | Monorepo: projeto em `godot/`, TS intacto | preserva histórico, comparação e rollback; separar depois é barato | Repositório separado novo (perda de histórico e assets duplicados) |
| G2 | arte | Perspectiva top-down pura | o conflito medido em `docs/ASSETS.md` §6 (Kenney × Screaming Brain) é a raiz do visual "feito por IA" | Manter o oblíquo e trocar os personagens |
| G3 | plataforma | Desktop primeiro; Web/itch após o parity | export Web tem limites de threading não validados | Exigir paridade Web desde a slice |
| G4 | escopo | Vertical slice (Cidade em Ruínas) antes das 16 fases | validar feel/arte/arquitetura em 10 min jogáveis | Migrar a campanha inteira de uma vez |
| G5 | versão | Godot **4.7.2.stable** pinado no projeto e no CI — a versão instalada na máquina do dono (`Downloads\Godot_v4.7.2-stable_win64.exe`, pasta extraída com nome `.exe`) | reprodutibilidade local = CI na ferramenta real do dono | "Última estável" flutuante; 4.3 baixado no S0 antes de localizar a instalação do dono |
| G6 | IA de horda | Flow field próprio sobre o `TileMapLayer` | replica os contratos provados (custo de hazard, porta de 1 célula, campo-alvo); 600 células custam quase nada | `NavigationAgent2D` nativo (não garante custo de hazard nem o campo do alvo) |
| G7 | testes S0 | Smoke nativo headless agora; GUT pinado a partir do Sprint 1 | CI verde já no S0 sem vendorizar addon não verificado | Baixar GUT no CI sem pin/compatibilidade provada |
| G8 | branch | `feature/godot-s0-setup` de `origin/develop`, PR → `develop` | Gitflow do projeto; `main` só recebe release | Commitar em `main`/`develop` direto |
