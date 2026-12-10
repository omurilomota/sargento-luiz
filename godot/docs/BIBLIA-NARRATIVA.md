# Bíblia narrativa — v1 (migração Godot)

> Fonte central de verdade da história para a reconstrução. Classificação:
> **Confirmado** = está em `docs/PREMISSA-V2.md` e/ou em `story.ts`/`diary.ts`
> e/ou aprovado com registro (DECISIONS/STATUS). **Proposta** = desenhado,
> não aprovado para virar fato. **Pendente** = contradição ou lacuna que
> precisa de decisão do dono antes de texto novo entrar na slice.

## Confirmado

- **Premissa:** Luiz recebe de Vale a ordem de reagrupar no batalhão do
  norte, atravessa o país morto e descobre que o apocalipse é uma máquina,
  o **Núcleo**, que gera os inimigos até hoje. Ele não busca cura: busca
  chegar. Cada bioma é uma provação; o crachá do Arthur e a pasta do
  Fernandes são a conta da travessia.
- **A mão de obra:** a MegaCorp implantou trabalhadores (registro final:
  4.112 registrados, 217 recusas, contenção falhada; Arthur era o 23).
  Quem aceitou virou **agente de crachá** e ainda obedece ao chefe da fase.
  Quem recusou foi transformado à força, saiu do controle e é quem ataca.
  Os dois visualmente distintos: obedientes com pose armada, recusantes
  orgânicos que cospem gosma (sem arma de fogo na mão).
- **A máquina:** o Núcleo gera os dois tipos; a **MOTHERSHIP é o dispersor**
  que espalha pelo mundo o que o Núcleo gera; o cristal da Caverna é o
  mesmo sistema em escala pequena.
- **Os donos:** registrados como MegaCorp 2089, "aprovado sem parecer
  técnico" (testes em 2071), trilionários que fugiram para um planeta
  minimamente habitável. Nunca aparecem falando: só registro, placa e
  número de lote.
- **A nave:** existia uma nave para alcançá-los e está destruída. É o motor
  da Parte II.
- **Beats fixos da Parte I:** Cidade (acorda entre os corpos, ordem de
  Vale, cobre o rosto do mais novo); Fábrica (Fernando, cápsula/radiação,
  virada do Rogério; **fúria desbloqueia aqui**); Castelo (Cabo Fernandes
  morre segurando o portão em seis segundos; proteger o foguete, consertar
  e voar); fase 16 (traje de contenção + martelo tirado do coração da
  máquina, desfile de 4 chefes desde a entrada, biomaquina o tempo todo).
- **Voz:** o protagonista conta números e guarda objetos; a fala vem de
  detalhe concreto. Todo texto novo passa pelo portão anti-tic
  (`semIA`) — no Godot, verificado sobre os Resources de diálogo.
- **Continuação aprovada (Parte II — A Lista):** coordenadas seladas do
  painel do Núcleo; recuperar peça (acrescentar), combustível
  (Refinaria) e energia (Subestação) reentrando em biomas já atravessados;
  inimigos novos: os **cuidadores**, que não pararam de trabalhar; o
  chefão é a nave sendo montada. Partes III (o Portão) e IV (a Assinatura,
  3 finais espelhando os da Parte I) têm cenas-amostra escritas.

## Proposta (não é cânone)

- Arcos antigos PATENTEADO / COLÔNIA / MONTAGEM 2079 (`HISTORIA-II-IV.md`
  §§A–C): escritos sobre a premissa morta (pandemia, cura Genese, BioGen,
  estação EREBUS, Dra. Ferreira como eixo). Ficam como material de peças;
  escolher um deles hoje seria escolher contra a premissa aprovada.
- "Base de operações" evolutiva, missões opcionais e segredos atrás de
  muro rachado: ideias de `docs/IDEIAS.md`/`FUTURO.md`, sem aprovação.

## Pendente de decisão (bloqueia texto novo na slice, não o código)

| # | Problema | Evidência | Gravidade |
|---|---|---|---|
| N1 | Ordem das 16 fases diverge: `PREMISSA-V2.md` × `config.ts` (Hospital #6×#4, Pântano/Pátio/Ponte reordenados, Porto/Castelo/Espaço trocados) | tabelas das duas fontes | Alta — a ordem dos beats muda |
| N2 | Protagonista chamado "Rios" no texto e "Luiz" no título | `story.ts` × `PREMISSA-V2.md` | Média |
| N3 | Fernandes (cabo, morre no Castelo) × Fernando (foco da Fábrica): dois personagens, nomes quase iguais | `PREMISSA-V2.md` | Média |
| N4 | Papel atual da Dra. Ferreira na V2 (ela leu o registro do painel — cúmplice ou vítima?) | `HISTORIA-II-IV.md` §final | Média |
| N5 | O que há dentro da pasta do Fernandes | `HISTORIA-II-IV.md` §final | Média |

## Feature narrativas priorizadas para a slice

1. **Rádio militar** (P0): entradas por fase em Resource, evoluindo com a
   campanha; apresenta objetivo sem interromper o combate.
2. **Narrativa ambiental** (P0): 2–3 objetos de lore posicionados no
   editor na Cidade (corpos do esquadrão, crachá, placa).
3. **História dos chefes** (P0): telegrafia + fala de entrada/morte do
   VIGIA já são o gancho; contextualizar sem cutscene nova.
4. Sobreviventes além do roteiro, base de operações, missões opcionais e
   segredos: **depois** do parity de campanha (P2).
