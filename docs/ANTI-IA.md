# `docs/ANTI-IA.md` — o padrão

> Princípio: a cara de IA é ausência de custo e de prioridade. Tudo presente, nada necessário, nada caro, nada gasto, tudo resetável. Este padrão existe para manter o humano nos pontos de decisão e tornar os tells estruturais caros de cometer.

## Camada 1 — Portões novos (medição, com mordida)

Cada portão nasce com uma **mordida provada**: um fixture que viola e reprova, do jeito que o `bunker` provou a mordida. Portão que nunca morde em 3 rodadas é auditado — ou protege algo real, ou é teatro.

| Portão | Pega | Como mede | Protege na V3 |
|---|---|---|---|
| **`semEpico`** | Nome épico-genérico e língua misturada | Lint nos nomes de `config.ts`: proíbe PRIME/QUEEN/KING/LORD/MASTER/ULTRA/ALPHA/OMEGA/MOTHERSHIP/SENTINEL e tokens em inglês fora da allowlist da ficção (MegaCorp). | Os nomes fechados (Nivaldo, Célia, Bala, Dispersor) não viram "INFERNO PRIME" de novo. |
| **`semSimetria`** | Mapa espelhado e scatter uniforme | Score de espelhamento do grid (esq/dir, cima/baixo) acima do teto reprova; exceção declarada (praça do VIGIA). Variância de vizinhança dos props: distribuição uniforme = flag. | As 6 casas e os distritos não saem como grade simétrica de manual. |
| **`semIntacto`** | Superfície sem uso, costura, saturação invertida | Generaliza a prova do hospital: variância de luminância/mancha por patch de piso + detecção de costura de tile + hierarquia de saturação (terreno < props < personagens). É o `tiles.test.ts` (T3) que já estava planejado, alargado. | O passe de desgaste é obrigatório, não promessa de doc. |
| **`semChecklist`** | Conteúdo sem intenção | Schema: toda fase/lugar/casa/arma/NPC declara `pessoa` (de quem é a vida ali), `revela` (o que ensina/mostra) e `custo` (o que cobra do jogador). Campo vazio = reprova. | A IA não consegue adicionar bioma/casa/arma sem responder "de quem é isso e o que custa". |
| **`semContador`** | Marketing de matriz de features | Scan do `site/` e do pitch do README: contadores de fases/armas/chefes/perks em seção de venda reprovam (changelog/créditos liberados). | O site vende a xícara e o crachá, não "16 fases". |
| **`semReset`** | Consequência que apaga | Contrato de persistência: todo estado interativo novo (container, porta, cova, NPC, contador) faz round-trip no save e sobrevive a sair/entrar no mapa. Sistema novo sem persistência reprova. | "O mundo lembra" é contrato, não intenção. A coleira do Bala continua. |

Os 5 atuais continuam (`semIA`, `semDesenho`, `semProcedural`, `semAssetQuebrado`, `semOrfao`). Teto: **12 portões**. Portão novo só entra fundindo/aposentando outro, e sempre com mordida.

## Camada 2 — Checkpoints do dono (o que não dá pra medir)

**Conteúdo é do dono, sempre.** Nomes, lugares, beats, cortes, custos, regras de sistema: o agente **propõe**, você **decide**, o agente **executa**. Formato obrigatório da proposta:

```
PROPOSTA: <o que>
SUBSTITUIÇÃO: <troca pelo de qualquer outro jogo pós-apoc; quebra algo?>
CUSTO: <o que cobra do jogador>
CORTE: <o que sai ou funde pra isso entrar>
PROVA: <qual portão/harness mede>
```

Sem os cinco campos, a proposta não existe. Mecanicamente: **CODEOWNERS** em `story.ts`, `diary.ts`, `maps.ts` e nos campos de nome do `config.ts` → review seu obrigatório, merge sem você não passa.

**Checklist de review por PR (5 testes):**
1. **Substituição** — troca o nome/lugar pelo de qualquer outro jogo; nada quebra? Corta ou reescreve.
2. **Custo** — o sistema responde "o que cobra do jogador"? Sistema que só dá é cara de IA.
3. **Desgaste** — o lugar mostra a vida que acabou ali? Superfície intacta reprova.
4. **Um entra, um sai** — conteúdo novo corta ou funde algo. Escopo humano é finito.
5. **GIF de 5s** — o que isso mostra num clipe? Se a resposta é "atira em zumbi", não está pronto.

**Portão do playtest (o único que mede alma).** Nenhum milestone fecha só com CI verde. Toda entrega M0/M1/M2/F4+ anexa no `STATUS.md` a transcrição de 1 playtest humano com duas perguntas: *"o que você sentiu quando X?"* e *"o que você mostraria num clipe?"*. Resposta que cita objeto/nome sem indução = o diferencial existe. **Gates verdes, jogo cinza** é o modo de falha que este portão existe pra impedir.

**Comportamentos proibidos (os tells, como ordem):**
- Completar lista de gênero (bioma/hazard/clima porque "o gênero tem").
- Mapeamento 1:1 (um chefe por fase, um hazard por bioma) e grade redonda (4×5, 3×2).
- Nome épico, língua misturada, adjetivo no lugar de cargo.
- Diferenciar bioma só por tint; superfície intacta; prop scatter uniforme.
- Contador de features como venda; doc que afirma regra sem medição ("aspiracional").
- Consequência que reseta; sistema que só adiciona.
- **Rodada só de processo/docs/CI sem delta jogável.** Auditoria que não vira conserto é teatro.

**Rollout:** portão nasce em **modo auditoria** (reporta, não bloqueia) → dono escolhe ordem de conserto → vira **bloqueante** por área conforme limpa. O CI do `develop` não quebra de uma vez; a dívida fica visível e nomeada.

---

# Anexo A — Patch no `AGENTS.md` (anexar)

```
PADRÃO ANTI-IA: docs/ANTI-IA.md vale integralmente. Antes de qualquer tarefa de
conteúdo, leia DIREÇÃO-V3 + ANTI-IA. Conteúdo (nomes, lugares, beats, cortes,
custos) é decisão do dono: proponha no formato PROPOSTA/SUBSTITUIÇÃO/CUSTO/
CORTE/PROVA e aguarde aprovação. CODEOWNERS exige review do dono em story.ts,
diary.ts, maps.ts e nomes do config.ts. Portões novos nascem com mordida provada
e em modo auditoria; bloqueio só após conserto aprovado. Nenhum milestone fecha
sem transcrição de playtest humano no STATUS.md. Rodada sem delta jogável é
proibida. Teto de 12 portões; portão que nunca morde em 3 rodadas é auditado.
```

---

# Anexo B — Prompt pro agente implementar o padrão

```
OBJETIVO: implantar docs/ANTI-IA.md no repo. NÃO corrigir conteúdo nesta frente —
nomes/beats/lugares são decisão do dono. Esta entrega é instrumentação + auditoria.

LEIA: AGENTS.md, docs/ANTI-IA.md, docs/DIREÇÃO-V3.md, docs/ASSETS.md,
docs/PENDENCIAS.md, STATUS.md.

FASE 1 — portões em modo auditoria:
- Implementar semEpico, semSimetria, semIntacto, semChecklist, semContador,
  semReset como testes Vitest em src/__tests__/, cada um com fixture de mordida
  (violação reprova, conformidade passa). semIntacto absorve o tiles.test.ts (T3)
  planejado; não duplicar.
- Modo auditoria: reportam violações com arquivo/linha/medição, não bloqueiam CI.
- schema semChecklist: campos pessoa/revela/custo opcionais no tipo agora,
  obrigatórios quando o dono aprovar o bloqueio.

FASE 2 — auditoria do disco:
- Rodar os 6 portões + os 5 atuais contra o repo inteiro.
- Gerar docs/AUDITORIA-ANTI-IA.md: toda violação com medição, agrupada por
  portão, com sugestão de conserto e prioridade proposta. Nada de conserto
  automático de conteúdo.

FASE 3 — adoção gradual:
- Dono escolhe a ordem; cada área limpa vira bloqueante por decisão registrada.
- CODEOWNERS: story.ts, diary.ts, maps.ts, campos de nome do config.ts.
- Atualizar STATUS.md e PENDENCIAS.md com data/hora/hash.

GATES: tsc limpo, npm test (os novos inclusos, em auditoria), build ok,
npm run visual se render mudou. Os portões novos também passam semOrfao.
Entregas por feature branch, PR pra develop, uma fase por PR.
```

---

# Anexo C — O que vai ficar vermelho hoje (a prova de que o padrão morde)

- **`semEpico`**: INFERNO PRIME, CRYSTAL QUEEN, MOTHERSHIP, SENTINEL, PALE CROCODILE.
- **`semIntacto`**: o piso de papel quadriculado, a costura de 2px, a saturação invertida — tudo já medido no `ASSETS.md`; a Rodovia byte-idêntica à Cidade.
- **`semContador`**: os contadores do site que o commit de nov/2026 "consertou pra dizer a verdade" — a verdade não era o problema, contar era.
- **`semChecklist`**: as 16 fases sem `pessoa/revela/custo` declarados; o mapa 1:1 de 16 chefes e a grade 4×5 da escada.
- **`semReset`**: o `protect` que reinicia a fase e apaga a consequência (a V3 já manda mudar).
- **`semSimetria`**: os mapas que saírem espelhados quando o agente desenhar os distritos — o portão pega antes de você ver.

Isso é o padrão passando no projeto: não é um doc bonito, é uma fila de consertos nomeada, com o seu veto em cada decisão de conteúdo.

Uma última, e é a importante: nenhum portão mede alma. Eles só tornam a cara de IA cara de cometer. O único teste que diz se o jogo tem gente dentro continua sendo o playtest com as duas perguntas — e esse é seu, intransferível. O resto é a cerca em volta dele. Pode mandar a IA anotar tudo.
