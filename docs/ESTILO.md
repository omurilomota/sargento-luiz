# ESTILO — bíblia visual do Sargento Luiz

Documento vivo e curto. Toda arte nova (gerada ou caçada) entra por esta
bíblia; a normalização (`godot/tools/normalize_art.py`) aplica o molde
ao que já existe. Desvio = decisão do dono registrada aqui.

## Grade e escala

- Tile base: **64×64 px**. Personagem/prop ocupam a célula sem sangrar
  (silhueta dentro de ~52×52, salvo chefes com escala própria no dado).
- Vista: top-down com leve inclinação de fachada (o padrão do pack
  Kenney atual) — não vira perspectiva nova no meio do jogo.

## Paleta fechada (hex; fora daqui só por exceção registrada)

| Uso | Cor |
|---|---|
| Sombra/contorno | `#2B241C` |
| Fundo principal | `#1C1A17` |
| Areia velha (título) | `#C8B890` |
| Texto principal | `#CCCCCC` |
| Texto secundário | `#8C8C8C` |
| Verde-musgo (acento) | `#7A9A6A` |
| Terracota | `#B07050` |
| Mostarda | `#A08050` |
| Azul-pedra | `#608090` |
| Perigo desbotado | `#8B4040` |

- **Teto de saturação: 0.55** em HSV para todo sprite (normalização aplica).
- Hierarquia: terreno < props < personagens em saturação/contraste.
- Inimigos/personagens nunca neon; feedback usa a cor do alvo.

## Contorno e luz

- **Contorno único de 1px** em `#2B241C` em toda silhueta opaca
  (a normalização desenha a partir do canal alfa existente).
- Luz vinda de cima-esquerda: metade superior-esquerda um toque mais
  clara, inferior um toque mais escura — aplicado só em sprite novo;
  existir não se redesenha na normalização.

## Piso e parede

- Textura com **desgaste visível**: variação de luminância por célula,
  rachadura/mancha por uso, rejunte onde o material pede (especificação:
  o ladrilho do hospital). Piso intacto e uniforme reprova no olho.
- Costura de tile não pode aparecer como grade perfeita em área grande;
  a normalização soma microvariação determinística por arquivo.

## Processo (veto do dono)

- Arte nova entra categoria por categoria (pisos → elenco → inimigos →
  props → chefes), sempre com **folha-contato** aberta e aprovada antes
  de substituir os arquivos em uso.
- Asset gerado por script é derivado: o ASSETS.md registra a base e o
  script. Nada de fonte externa nova sem proveniência escrita.
- Sprites de elenco nomeado (Nivaldo, Célia, Zuleica, Tiago, Bala):
  silhueta distinguível em 2s de tela, sem depender da etiqueta.
