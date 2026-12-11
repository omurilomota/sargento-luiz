# Preferências do dono — o que gosta, o que não gosta, como trabalhar

> Fonte: conversa do projeto (2026-12) + `AGENTS.md` (anti-padrões).
> Vale para qualquer sessão/agente. Pedido novo do dono entra primeiro
> em `docs/CHECKLIST-COMPLETO.md`; isto aqui é o gosto permanente.

## Gosta

- **Réplica fiel do TS no Godot**, sistema por sistema — não "quase igual".
- Menu/HUD com **tema de verdade**: placas escuras com borda latão,
  ícones de sprite do pack, ficha da arma com arte, minimapa emoldurado.
- **Loja em tela cheia**, com detalhe do item, preços e atalhos do TS.
- Chão coerente com o bioma (asfalto na Rodovia, não pedra de interior).
- Tiro nascendo **exatamente da boca da arma**, sem deriva com o tempo.
- Animação corporal real (passo, respiração, recuo, fantasma no dash) —
  personagem se movendo, não deslizando como foto colada.
- **Sprites específicos por chefe** a partir das famílias licenciadas do pack.
- Balas com arte do pack, clarão na boca, gosma verde nos zumbis.
- Controle real de volume de música e efeitos (sliders + buses).
- **Gitflow com gitmoji**: commits lógicos por frente, merge feature→develop.
- Prova por teste + captura aberta no olho; sistema de checklist/auditor
  pra nenhum pedido se perder entre sessões.
- Execução contínua quando manda ("termina tudo", "faz o máximo"):
  não parar no meio pra relatar metade.

## Não gosta

- HUD de **texto puro** sem tema, sem placas, sem ícones.
- Loja pequena/centralizada que não cobre a tela, cara de template.
- Chão de interior em fase externa; qualquer visual genérico padrão de editor.
- Tiro deslocado da arma ou que piora com o tempo de jogo.
- Zumbis escurecidos pelo multiplicador de cor; chefes todos iguais
  (mesmo sprite com tint diferente).
- Som genérico ou síntese procedural como visual pretendido: **som vem de
  arquivo, arte vem de asset** (procedural só como fallback declarado).
- Cores neon/saturadas, `shadowBlur` em tudo, gradiente em tudo, sparkle —
  paleta é sóbria: terracota, cinza, mostarda, verde-oliva, quase-preto.
- Opção de menu **sem sistema por trás** (botão morto) — modo desabilitado
  sinalizado vale; botão que finge funcionar, não.
- Parar no meio e devolver "falta X" solto: pendência só existe dentro da
  checklist, com ID e evidência esperada.
- Prometer "pronto" sem teste/screenshot conferido (regra 16 do AGENTS).
- Build/export, postagem na Steam e push sem ordem explícita vigente.
- Commit gigante misturando tudo: um commit = uma mudança lógica.

## Como trabalhar com ele

- Português direto, sem enrolação. Resumo do que foi feito com prova
  (teste verde, captura, hash), não com adjetivo.
- Quando ele manda executar, executar até o gate da frente fechar —
  pergunta só em bloqueio real ou decisão irreversível.
- Toda frente nova: item na checklist → código → teste → captura aberta
  (se mexe em render) → commit gitmoji → merge conforme o Gitflow.
- Nunca dizer "falta X" fora de `docs/CHECKLIST-COMPLETO.md`.
- Respeitar as travas vigentes dele: sem build/export novo, sem Steam,
  sem push, até ele liberar.
