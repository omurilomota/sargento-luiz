# DIREÇÃO V3 — A TRAVESSIA

> Substitui o rótulo "roguelite de ondas". O jogo passa a ser: **sobrevivência top-down com mundo persistente**. Você atravessa o país que a MegaCorp matou, entra nas casas de quem não saiu, e o mundo lembra de tudo que você fez. A campanha é a run. O save é a memória.

## 1. O país em partes (reclassificação, beats da PREMISSA intactos)

Simetria morta: nem todo lugar é arena de ondas. Cada lugar tem um tipo e um tamanho diferente.

| # | Lugar | Tipo | O que é |
|---|---|---|---|
| 1 | Cidade em Ruínas | **HUB grande** | 3 distritos, 6 casas, 3 NPCs, o cão, o VIGIA. O molde. |
| 2 | Rodovia | Travessia curta | O caminhão do Vale, as duas xícaras. Sem loja, sem hub. |
| 3 | Floresta | Hub pequeno | Casa do Joe, o balanço, a cabana da bruxa (verbatim). |
| 4 | Caverna | Dungeon | Escuridão/lanterna, o Arthur morto, o crachá. |
| 5 | Fábrica | Hub | Fernando, a cápsula, o Rogério mid-boss. **A fúria abre aqui.** |
| 6 | Hospital | Hub | Braçadeiras com número. A irmã da Célia está aqui. |
| 7 | Pântano | **Opcional** | Desvio da Floresta. Guarda uma lembrança. Risco = escolha. |
| 8 | Pátio de Trens | Travessia | O trem era o plano. Dorme no banco. |
| 9 | Castelo | Setpiece | O Fernandes, os seis segundos, o foguete. |
| 10 | Ponte | **Opcional** | Desvio. Loot raro, os dois lados querem a ponte. |
| 11 | Vulcão | **Opcional** | A travessia mais arriscada. Fala da irmã, do pai. |
| 12 | Refinaria + Subestação | Travessia (fundidas) | Um lugar só: combustível e energia. "Alguém paga a conta." |
| 13 | Porto | Hub | A nave esteve aqui. A Parte II volta pra cá. |
| 14 | Espaço | Setpiece | O **DISPERSOR** (renomeado, épico proibido). |
| 15 | Núcleo-Central | Finale | O rush, o martelo, o registro 4.112/217. |

6 hubs, 4 travessias, 2 setpieces, 3 opcionais, 1 dungeon, 1 finale. Lugares opcionais não são checklist — são apostas que o jogador escolhe pagar.

## 2. A Cidade em Ruínas — especificação fechada

**Distritos:** **VILA SUL** (residencial, começo) → **PARQUE MERIDIANO** (centro aberto) → **POSTO NORTE** (comércio + portão pra Rodovia). Interiores = mapas autorais separados com transição por porta (respeita `genmaps.py`). Telhado recortado fica pro Godot.

**As 6 casas — cada uma revela UMA coisa e ensina UM sistema:**

| Casa | Revela / ensina | Loot |
|---|---|---|
| **A casa do jantar** (Rua 12) | Só desgaste: prato posto, cadeira caída, TV estática. Zero texto. | Despensa: curativo + sucata. Ensina vasculhar. |
| **A casa da recusa** | O 217: carta "compareça ao turno 3", número raspado do braço. | Shotgun + 2 cartuchos. Primeiro combate em interior. |
| **A garagem do Nivaldo** | Peças, combustível, o motor meio montado. | Bancada, armário trancado (pé de cabra). |
| **O quarto do Tiago** | O mais novo do esquadrão, 19 anos. Mala meio feita, foto do esquadrão. | **Lembrança: foto do esquadrão.** A chave dele está no corpo dele na rua. |
| **A clínica da Célia** | Safehouse: save + baú + troca de curativos. | A missão da bolsa médica. |
| **O apartamento da Zuleica** | Rádio-amadora, 3º andar. As notícias dos outros campos. | Desbloqueia o rádio de notícias. |

**As pessoas (nomes fechados):**
- **Tiago**, 19, o mais novo. Morto na rua do começo. O corpo é vasculhável (a chave + 10 balas) **ou enterrável**. Essa escolha é o jogo inteiro em miniatura.
- **Nivaldo**, mecânico, garagem. Prático, conta peças. Sabe que o portão norte é elétrico.
- **Célia**, enfermeira, clínica = safehouse. A irmã trabalha no Hospital de Campanha (gancho pro lugar 6).
- **Zuleica**, rádio-amadora. Retransmite notícias depois da missão dela.
- **Bala**, o cão. Achado no parque perto do helicóptero, mancando. Custa 1 curativo pra salvar. Late pra zumbi fora da visão. **Pode morrer pra sempre.** Se morrer, a coleira vira lembrança.
- **O VIGIA** — Supervisor de Turno 3, comandante registrado do distrito. A praça dele (4 blocos de cobertura) já existe. O crachá dele abre o portão norte. A carta da casa da recusa diz "turno 3". Rima.

**Cadeia de missões (alimenta o TAB MISSÕES que já existe):**
1. **"Reagrupar"** — ordem do Vale: chegar ao portão norte.
2. **"O mais novo"** — cobrir o rosto do Tiago (tutorial de interagir). Saquear ou enterrar.
3. **"A cancela"** — Nivaldo: portão elétrico precisa de bateria **e** do crachá do comandante.
4. **"O helicóptero"** — parque: bateria + peça de rádio + pé de cabra (ferramenta permanente, abre trancados no jogo todo). Esquadrão registrado guarda o local — ensina stealth/melee.
5. **"As notícias"** — Zuleica: com a peça + bateria, ela transmite. Rádio ligado.
6. **"Turno 3"** — derrotar o VIGIA, tomar o crachá, abrir o portão → handoff pra Rodovia, xícaras intactas.
- Secundárias: a bolsa médica da Célia (ambulância no parque), o armário do Nivaldo, o manifesto do caminhão da vala (4.112/217 no diário), o Bala.

## 3. Sistemas da travessia (regras fechadas)

**Vasculhar & ruído & horda.** Container = 2–4s de busca, ruído baixo. Tiro = ruído alto, melee = quase zero. Horda a cada ~90s + convergência por ruído, entrando da borda do mapa — exatamente o truque do Union City [[13]]. Dentro de casa: o ruído atrai pra porta; **arrastar móvel contra a porta = barricada** (10s de compra, reusa colisão de props; é o Darkwood traduzido).

**Loot & economia.** Mochila de 8 slots + 4 de arma + **3 de lembrança**. Munição em 4 famílias (9mm, 12, 7.62, célula) — vasculhar importa porque bala não nasce do nada. **Sucata** é a moeda de troca com Nivaldo/Célia. Junk existe (o Searching do TLS:UC [[3]]), mas sem skill nova: junk = sucata. O `economia.test.ts` declara a renda da vasculha no modelo; o `ameaca.ts` continua arbitrando o teto.

**Crachá.** Registrados (uniforme, número) andam em formação e obedecem o comandante; recusados são fera. Crachá roubado = **1 disfarce**: registrados não atacam por 10s ou até você atirar; depois o crachá queima. O do VIGIA é chave permanente + 1 disfarce. Cada registrado que você mata incrementa o **seu contador pessoal**; o fim de distrito mostra "REGISTRADOS: n · RECUSAS: n" do seu lado do número. A MegaCorp conta eles. O jogo conta você.

**Enterrar × saquear + remorso.** Todo corpo humano: saquear (loot) ou enterrar (5s, diário, sem loot). Saquear os seus sobe **remorso**; enterrar acalma. Remorso alto = fúria mais forte e tela mais vermelha, NPCs mudam falas, epílogo muda. É o P1-4 (moral↔sorte) reinterpretado e ligado ao que já existe.

**Lembranças (6 da Parte I, 3 equipáveis):** foto do esquadrão (+15% XP), crachá do Arthur (registrados hesitam 0,5s), rádio do Vale (telegrafia 0,5s mais cedo), coleira do Bala (o radar sonoro fica sem o cão), pasta do Fernandes (+20% HP em alvos de protect), a segunda xícara (curativos +25%). Keepsakes do Hades, com a sua história [[10]].

**Persistência & morte.** Vasculhado fica vasculhado, porta arrombada fica arrombada, cova fica cavada, NPC morto fica morto — no save que já migra 3 prefixos. Morrer = acordar na clínica da Célia, **a mochila cai onde você morreu** (recuperável ou perdida). Sem permadeath do Rios na campanha — perda permanente é dos outros, do loot e das escolhas. Hardcore continua sendo o modo sem nada.

**Rádio de notícias.** Depois da Zuleica, fragmentos tocam durante o gameplay (notícias dos outros campos, estática). O beat de "notícias" da PREMISSA sai da cutscene e entra no ouvido.

## 4. Barra de qualidade — "eu quero tudo", com ordem

A casa do jantar + a rua do começo a 100% definem o padrão; depois propaga. Lista fechada do que "tudo" significa:
- **Recarga por família com gesto**: pistola (pente cai, ferrolho), shotgun (cartucho a cartucho), fuzil (coronha), célula (troca de pack).
- **Passo por material**: asfalto, madeira, grama, azulejo — 4 SFX + variação de poeira (já existe poeira de passo).
- **Cápsula que fica no chão** até sair do mapa. Desgaste que você causa.
- Porta com rangido + luz do interior acende; interruptor nas casas (casa escura = lanterna importa).
- Gesto de vasculhar (ajoelha, revira), TV estática (asset + som), Bala com 4 estados (senta, coça, late, manca).
- **Sprites próprios**: Nivaldo, Célia, Zuleica, Bala, Tiago — 2 poses + fala cada, sem recolor de Kenney. Esta é a gargala do dono: a lista exata de sheets está aqui pra você desenhar ou caçar CC0 com silhueta específica.

## 5. Cenas-alvo (o sonho, de graça)

- Você volta à Cidade na Parte II. A cova do Tiago continua lá. A casa do jantar continua com o prato posto — e a despensa vazia, porque foi você que saqueou, 20 horas atrás.
- O Bala morre na Fábrica. Você equipa a coleira. O latido continua no jogo, sem o cão.
- O letreiro do Posto Norte: REGISTRADOS 4.112. O seu contador: 31. Você entende o número.
- Você enterra o Tiago sem saquear. Dez fases depois, a fúria vermelha não sobe tão rápido. O jogo lembra que você foi gente.

## 6. Ordem de execução

- **F0** — este doc no repo + pitch novo no site quando a fatia provar.
- **F1 (M0)** — rua + 2 casas + vasculha + persistência + 1 NPC + TAB. Prova `npm run cidade0`. ~2 semanas.
- **F2 (M1)** — parque + Bala + ruído/horda + barricada + VIGIA/crachá + portão.
- **F3 (M2)** — cidade completa: 6 casas, 3 NPCs, loot/4 famílias de bala, enterrar×saquear + remorso + contador, rádio, barra de qualidade.
- **F4** — Rodovia (xícaras) + Floresta hub pequeno: prova que o molde viaja.
- **F5+** — demais lugares da tabela; opcionais por último; Parte II só depois da Parte I publicada (regra do `IDEIAS.md`).

Regras carregadas de tudo que já decidimos: conteúdo específico > checklist, desgaste em todo mapa, nomes funcionais, nada de simetria 1:1, portões anti-IA (`semIA` nos textos, `semOrfao` em tudo), assets em `public/`, HUD canvas, geometria única, economia/ameaca como árbitros, sem procgen. Competitivo e 2P congelados. Godot depois, com este doc como especificação do vertical slice.
