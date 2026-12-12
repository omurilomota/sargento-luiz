# Regras do Produto — Sargento Luiz

Documento vivo e curto. Só entra aqui regra/decisão vigente; quando uma
decisão muda, troca-se a linha aqui (não o histórico). Tarefas vivem em
`docs/CHECKLIST-COMPLETO.md` (auditado por máquina); o resto é arquivo
em `docs/archive/` e não se atualiza.

## O jogo

- **Modo Travessia é o produto**: ordem de fases remixada por seed sobre
  mapas autorais (só lugares ancorados em alguém sorteiam), ondas e builds
  por run. Campanha linear continua existindo. Competitivo e 2P local
  congelados (código mantido, sem investimento).
- **Loop paga com custo e memória**: perda permanente grava no save e o
  retry não desfaz; lembranças equipáveis têm slots limitados (trocar
  loadout é escolher o que lembrar). Nada de reset gratuito.
- **Munição é recurso por calibre**: reserva finita por família
  (leve/grossa/energia/explosiva), inimigo dropa pela família dele, loja
  repõe por calibre. Recarga não é grátis nem infinita.

## História dentro do jogo

- Cutscene continua, menor. A história mora também **no cenário** (marco/
  objeto, uma linha curta no lugar), **nos inimigos** (nome, comportamento
  e drop contam a ficção — agente registrado é o modelo) e **nas entradas
  do diário** (beat vivido, não prêmio por fechar fase).
- Fala de combate é legenda curta de rádio no topo; caixa grande de
  diálogo só para intro/eventos. Mecânica se explica no HUD/toast; fala
  é de personagem, nunca tutorial.
- **Todo texto novo de diálogo passa pela aprovação do dono antes de entrar.**

## Como se trabalha

- Dono escolhe nomes, lugares, cortes e custos; a IA executa. Nada de
  completar catálogo sozinho (teste da substituição em toda decisão de
  conteúdo). Design sujeito a custo: cortar > adicionar.
- Visual vem de asset/arquivo gerado commitado, nunca desenho procedural
  em runtime; paleta sóbria pós-apocalíptica; chefes são cargos/funções
  da máquina, sem adjetivo épico em inglês.
- HUD sem placas bloqueando a visão; pausa/loja com respiro.
- Todo pedido vira item na checklist **antes** de executar; item só fecha
  com evidência conferível (a máquina audita). Documentação se atualiza
  quando a decisão muda — não a cada commit. Contador algum mora em prosa.
- Gitflow: branches curtas a partir de `develop`, um commit lógico por
  mudança (`tipo: descrição` PT com gitmoji), merge em `develop`.
- Travas do dono vigentes: **sem build/export novo, sem publicar
  (Steam/web).** Push pro remoto só com ordem explícita (liberado em
  2026-12-11: `develop` inteira publicada).
