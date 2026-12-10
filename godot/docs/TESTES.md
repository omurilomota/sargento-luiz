# Testes — estratégia Godot

> Sprint 0 entrega o smoke test nativo (`tests/smoke_test.gd`, roda
> headless e no CI). A partir do Sprint 1, suíte de sistemas com **GUT**
> pinado (versão registrada em `addons/gut` quando vendorizada — só entra
> com compatibilidade provada no 4.3, nunca download solto em CI).

## Como rodar

```powershell
# importar uma vez (gera .godot/)
& <godot> --headless --path godot --import
# smoke (S0)
& <godot> --headless --path godot --script res://tests/smoke_test.gd
```

No CI (`.github/workflows/godot-ci.yml`): download do Godot pinado,
`--import`, smoke. O workflow TS existente não muda.

## Contratos a portar (do Vitest do TS)

| Contrato | Origem TS |
|---|---|
| Movimento e deslize sem penetrar parede | `collision.test`, `presoNaParede.test` |
| Dano por fonte: contato ≠ projétil ≠ hazard; i-frames separados | `immortality.test`, `npcDamage.test` |
| Projétil não atravessa parede/inimigo (swept) | `collision.test`, `tools/bullet-proof.mjs` |
| Ammo por arma; recarga pausada na troca; jam só com recarga | `weaponAmmo.test`, `reload.capacity.test` |
| Explosivo detona 1×; dano por projétil com teto de chefe | `explosivos.test` |
| Flow field chega ao jogador e ao alvo `protect`; porta de 1 célula; custo de hazard | `flowAlvo.test`, `flowHazard.test`, `cacadorPorta.test` |
| Spawn de chefe/inimigo/NPC sempre em célula livre | `bossSpawn.test`, `botsSpawn.test` |
| Fase começa na onda 1; nunca fecha com chefe vivo; loja só após objetivo | `entradaDeFase.test`, `phaseEnd.test`, `objectives.test` |
| Perks sequenciais; 1 dos 3 da loja casa com a build | `perkLadder.test`, `gear.test` |
| Economia: escada custa 2,5–4,5× a renda/run; resgate ≤25% | `economia.test` |
| Teto de dano e escala da ameaça (sem preparo = 1,0) | `ameaca.test`, `balance.test` |
| Save roundtrip + migração de formato antigo sem crashar | `saveSystem.test` |
| Pausa congela timers e spawns | `tools/*proof` de pausa (comportamento novo no Godot) |
| Mapa válido: largura 30, borda fechada, BFS alcança tudo | `mapValidation.test` |
| Portão de assets: arquivo existe, licença registrada, sem recurso órfão | `semAssetQuebrado`, `semOrfao`, `sfxAssets` |

## Regra de verificação visual

Teste automatizado não prova tela legível. Mudança de render no Godot
exige captura (editor ou export) **aberta e conferida** antes do merge —
é o equivalente à regra 16 do projeto TS, registrada em `DECISIONS-GODOT.md`.
