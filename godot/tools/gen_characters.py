"""Elenco + inimigos comuns originais por script (64x64, top-down a leste).

Desenho do zero com formas PIL (cabeça, cabelo, torso trapézio rotacionado,
braços em segmentos, pernas/calça, acessório) — nada de recolor dos sprites
Kenney. Leitura igual à do pack atual: o personagem vira para leste (+x),
cabeça grande no centro, cabelo/costas a oeste, rosto a leste, ombros ao
norte/sul e o braço da frente (sul) projetado a leste na pose hold.

Contorno pelo truque do gen_dog.py: cada forma é desenhada primeiro 1px
maior na cor de contorno #2B241C e depois na cor final menor.
Paleta sóbria de docs/ESTILO.md (o normalize_art.py aplica o teto depois).

Saída:
  assets/sprites/characters/{nivaldo,celia,zuleica,tiago,rios}_{stand,hold}.png
  assets/sprites/enemies/gen2/{grunt,runner,spitter,tank,mutante,archer}_00.png
  tests/characters_sheet.png (folha-contato NEAREST 3x; temporária)

Uso (raiz do repo):  py -3 godot/tools/gen_characters.py
Só a folha (após o normalize):  py -3 godot/tools/gen_characters.py --folha
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

RAIZ = Path(__file__).resolve().parents[2]
SPRITES = RAIZ / "godot" / "assets" / "sprites"
SAIDA_CH = SPRITES / "characters"
SAIDA_EN = SPRITES / "enemies" / "gen2"
FOLHA = RAIZ / "godot" / "tests" / "characters_sheet.png"

CONTORNO = (0x2B, 0x24, 0x1C, 255)
TERRACOTA = (0xB0, 0x70, 0x50, 255)
MOSTARDA = (0xA0, 0x80, 0x50, 255)
AZUL_PEDRA = (0x60, 0x80, 0x90, 255)
PERIGO = (0x8B, 0x40, 0x40, 255)
AREIA = (0xC8, 0xB8, 0x90, 255)
MUSGO = (0x7A, 0x9A, 0x6A, 255)
OFFWHITE = (0xD8, 0xD0, 0xBC, 255)          # jaleco da Célia (areia clareado)
ESCURO = (0x76, 0x68, 0x56, 255)            # roupa escura da Zuleica (legível no fundo)
AZUL_ESCURO = (0x48, 0x5A, 0x68, 255)       # azul-pedra escurecido
CINZA_PLACA = (0x70, 0x80, 0x8A, 255)       # placa do tank (cinza-azulado)
CINZA_PLACA_ESCURA = (0x54, 0x62, 0x6C, 255)
FERRAMENTA_CABO = (0x6E, 0x46, 0x33, 255)
FERRAMENTA_CINZA = (0x8A, 0x84, 0x78, 255)
RADIO_MARROM = (0x7A, 0x5C, 0x3E, 255)
BOCA_ESCURA = (0x24, 0x12, 0x10, 255)


def _mistura(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3)) + (255,)


def mais_clara(cor, t=0.20):
    return _mistura(cor, (232, 224, 204), t)


def mais_escura(cor, t=0.22):
    return _mistura(cor, CONTORNO, t)


TERRACOTA_ESCURA = mais_escura(TERRACOTA, 0.20)
MUSGO_ESCURO = mais_escura(MUSGO, 0.28)
PERIGO_ESCURO = mais_escura(PERIGO, 0.25)
MOSTARDA_ESCURA = mais_escura(MOSTARDA, 0.18)
CAP_ESCURA = mais_escura(MOSTARDA, 0.38)    # pala do boné do Nivaldo


# ---- formas com contorno (grande em CONTORNO, depois a cor menor) ----

def forma_elipse(d, bbox, cor, halo=1):
    d.ellipse([bbox[0] - halo, bbox[1] - halo, bbox[2] + halo, bbox[3] + halo],
              fill=CONTORNO)
    d.ellipse(bbox, fill=cor)


def forma_ret(d, bbox, cor, halo=1, raio=0):
    externo = [bbox[0] - halo, bbox[1] - halo, bbox[2] + halo, bbox[3] + halo]
    if raio:
        d.rounded_rectangle(externo, radius=raio + halo, fill=CONTORNO)
        d.rounded_rectangle(bbox, radius=raio, fill=cor)
    else:
        d.rectangle(externo, fill=CONTORNO)
        d.rectangle(bbox, fill=cor)


def _encolher(pontos, dist):
    cx = sum(p[0] for p in pontos) / len(pontos)
    cy = sum(p[1] for p in pontos) / len(pontos)
    saida = []
    for x, y in pontos:
        h = math.hypot(x - cx, y - cy) or 1.0
        saida.append((x - (x - cx) / h * dist, y - (y - cy) / h * dist))
    return saida


def forma_poli(d, pontos, cor, halo=1.5):
    d.polygon(pontos, fill=CONTORNO)
    d.polygon(_encolher(pontos, halo), fill=cor)


def segmento(d, a, b, cor, larg=6):
    d.line([a, b], fill=CONTORNO, width=larg + 3, joint="curve")
    d.line([a, b], fill=cor, width=larg, joint="curve")


def cabelo_oeste(d, bbox, cor):
    """Cabelo/coroa a oeste: elipse deslocada, fronteira curva com o rosto leste."""
    r_x = (bbox[2] - bbox[0]) / 2.0
    forma_elipse(d, [bbox[0], bbox[1] + 1, bbox[2] - r_x / 2.0 - 3, bbox[3] - 1], cor)


def mao(d, centro, pele, r=3):
    forma_elipse(d, [centro[0] - r, centro[1] - r, centro[0] + r, centro[1] + r], pele)


def braco(d, ombro, cotovelo, ponta, manga, pele, larg=6):
    segmento(d, ombro, cotovelo, manga, larg)
    segmento(d, cotovelo, ponta, manga, larg - 1)
    mao(d, ponta, pele)


def interp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


# ---- corpo base (virando para leste) ----

def pernas(d, cfg):
    calca = cfg["calca"]
    sapato = cfg.get("sapato", (0x42, 0x30, 0x24, 255))
    tipo = cfg.get("pernas", "normal")
    hw = cfg.get("hw", 17)
    if tipo == "nenhuma":   # drone/ufo/ameba/rocha: corpo flutua ou é o corpo
        return
    if tipo in ("walk_a", "walk_b"):   # rios caminhando: passada alternada
        if tipo == "walk_a":
            segmento(d, (21, 19), (13, 9), calca, 7)
            segmento(d, (13, 9), (7, 12), calca, 6)
            forma_elipse(d, [4, 10, 10, 15], sapato)
            segmento(d, (22, 45), (30, 51), calca, 7)
            segmento(d, (30, 51), (36, 55), calca, 6)
            forma_elipse(d, [33, 52, 40, 57], sapato)
        else:
            segmento(d, (21, 19), (27, 12), calca, 7)
            segmento(d, (27, 12), (33, 16), calca, 6)
            forma_elipse(d, [30, 14, 37, 19], sapato)
            segmento(d, (22, 45), (14, 52), calca, 7)
            segmento(d, (14, 52), (8, 50), calca, 6)
            forma_elipse(d, [5, 48, 11, 53], sapato)
        return
    if tipo == "runner":   # pernas em passada: uma esticada a NW, outra plantada a SE
        segmento(d, (21, 20), (12, 14), calca, 7)
        segmento(d, (12, 14), (7, 10), calca, 6)
        forma_elipse(d, [4, 7, 10, 13], sapato)
        segmento(d, (22, 44), (32, 50), calca, 7)
        segmento(d, (32, 50), (38, 54), calca, 6)
        forma_elipse(d, [35, 51, 42, 57], sapato)
        return
    if tipo in ("passo_a", "passo_b", "passo_n"):
        # Passo top-down (inimigos gen2): sapatos espreitando N/S do
        # torso, um adiantado (leste) e outro atrasado (oeste) no
        # passo A, trocados no B, os dois juntos no neutro. A leitura
        # é "pé no chão a cada frame", não cunha de quadril girando
        # junto com o corpo.
        def _pe(cx, cy):
            segmento(d, (21, cy - (4 if cy < 32 else -4)), (cx, cy), calca, 6)
            forma_elipse(d, [cx - 7, cy - 4, cx + 7, cy + 4], sapato)
        yn = 32 - hw - 5
        ys = 32 + hw + 5
        if tipo == "passo_a":
            _pe(35, yn)
            _pe(4, ys)
        elif tipo == "passo_b":
            _pe(4, yn)
            _pe(35, ys)
        else:
            _pe(19, yn)
            _pe(19, ys)
        return
    yn = max(4, 32 - hw - 9)
    ys = 64 - yn
    forma_poli(d, [(11, yn), (25, yn + 2), (27, 32 - hw + 6), (12, 32 - hw + 5)], calca)
    forma_poli(d, [(11, ys), (25, ys - 2), (27, 32 + hw - 6), (12, 32 + hw - 5)], calca)


def torso_pontos(cfg):
    if "torso" in cfg:
        return cfg["torso"]
    hw = cfg.get("hw", 17)
    xo = cfg.get("xo", 38)      # ponta leste dos ombros
    xw = cfg.get("xw", 16)      # costas a oeste
    return [(xo, 32 - hw), (xw + 4, 32 - hw + 4), (xw, 32), (xw + 4, 32 + hw - 4),
            (xo, 32 + hw), (xo + 2, 32 + hw - 8), (xo + 2, 32 - hw + 8)]


def bracos(d, cfg, pose):
    """Braços grossos colados aos ombros N/S; devolve a mão da frente."""
    if cfg.get("sem_bracos"):
        return (40, 32)
    manga = cfg.get("manga", cfg["roupa"])
    pele = cfg["pele"]
    hw = cfg.get("hw", 17)
    larg = cfg.get("larg_braco", 8)
    on = (35, 32 - hw + 3)
    os_ = (35, 32 + hw - 3)
    if pose == "swing":      # runner: um braço à frente, outro varrido atrás
        braco(d, on, (44, 15), (50, 17), manga, pele, 7)
        braco(d, os_, (27, 52), (19, 53), manga, pele, 7)
        return (50, 17)
    if pose == "tank":
        braco(d, (35, 12), (42, 12), (47, 12), manga, pele, 9)
        braco(d, (35, 52), (42, 52), (47, 52), manga, pele, 9)
        return (47, 52)
    if pose == "mutante":
        braco(d, (34, 17), (42, 17), (47, 21), manga, pele, larg)
        braco(d, (35, 47), (43, 52), (49, 54), manga, pele, larg)
        return (49, 54)
    if pose == "bow":        # arqueiro: mão da frente vai ao centro do arco
        braco(d, on, (42, 32 - hw - 1), (47, 32 - hw + 1), manga, pele, larg)
        braco(d, os_, (45, 44), (54, 33), manga, pele, larg)
        return (54, 33)
    if pose in ("gun", "machine", "silencer", "reload"):
        # Duas mãos na arma à frente (leste); reload baixa a da frente.
        braco(d, on, (44, 32 - hw), (52, 30), manga, pele, larg)
        if pose == "reload":
            braco(d, os_, (44, 32 + hw), (48, 44), manga, pele, larg)
            return (48, 44)
        braco(d, os_, (44, 32 + hw), (52, 35), manga, pele, larg)
        return (52, 34)
    # norte: sempre ao lado, mão a nordeste da cabeça
    braco(d, on, (42, 32 - hw - 1), (47, 32 - hw + 1), manga, pele, larg)
    if pose == "hold":       # sul (frente) levantado para leste
        cotovelo = (44, 32 + hw - 1)
        ponta = (51, 41)
        braco(d, os_, cotovelo, ponta, manga, pele, larg)
        if cfg.get("faixa_braco"):   # tiago: faixa mostarda no antebraço da frente
            segmento(d, interp(cotovelo, ponta, 0.18), interp(cotovelo, ponta, 0.58),
                     MOSTARDA, larg)
        return ponta
    # stand: sul ao lado, mão a sudeste
    cotovelo = (42, 32 + hw + 1)
    ponta = (47, 32 + hw - 1)
    braco(d, os_, cotovelo, ponta, manga, pele, larg)
    if cfg.get("faixa_braco"):
        segmento(d, interp(cotovelo, ponta, 0.25), interp(cotovelo, ponta, 0.75),
                 MOSTARDA, larg)
    return ponta


def detalhe_torso(d, cfg):
    """Roupa/acessório de tronco, por personagem/tipo (antes dos braços)."""
    nome = cfg.get("detalhe", "nenhum")
    cxh, cyh = cfg.get("cab", (34, 32))
    if nome == "macacao":        # nivaldo: costura das costas + bolso
        segmento(d, (19, 24), (19, 40), TERRACOTA_ESCURA, 2)
        forma_ret(d, [25, 15, 30, 20], TERRACOTA_ESCURA)
    elif nome == "jaleco":       # célia: painéis off-white abertos sobre a camisa
        forma_poli(d, [(16, 20), (20, 14), (38, 14), (40, 22), (34, 26), (18, 26)], OFFWHITE)
        forma_poli(d, [(16, 44), (20, 50), (38, 50), (40, 42), (34, 38), (18, 38)], OFFWHITE)
        forma_ret(d, [20, 13, 24, 25], PERIGO)          # cruz grande no painel norte
        forma_ret(d, [16, 17, 28, 21], PERIGO)
    elif nome == "escuro":       # zuleica: faixa areia no ombro norte e bolso sul
        segmento(d, (24, 16), (34, 19), AREIA, 2)
        forma_ret(d, [26, 44, 31, 49], mais_escura(ESCURO, 0.3))
    elif nome == "uniforme":     # tiago: gola escura + botões areia no ombro norte
        forma_poli(d, [(24, 16), (34, 18), (30, 24)], AZUL_ESCURO)
        for by in (17, 21):
            d.rectangle([30, by, 32, by + 2], fill=AREIA)
    elif nome == "jaqueta":      # rios: alças da mochila sobre os ombros
        segmento(d, (25, 16), (34, 20), mais_escura(MUSGO, 0.35), 3)
        segmento(d, (25, 48), (34, 44), mais_escura(MUSGO, 0.35), 3)
        segmento(d, (20, 24), (20, 40), mais_escura(MUSGO, 0.35), 2)
    elif nome == "colete":       # grunt: colete perigo já é o torso; costura oeste
        segmento(d, (20, 24), (20, 40), PERIGO_ESCURO, 2)
    elif nome == "faixa":        # runner: faixa diagonal nas costas
        segmento(d, (20, 20), (29, 44), TERRACOTA_ESCURA, 3)
    elif nome == "barriga":      # spitter: barriga inchada moss à frente do torso
        forma_elipse(d, [21, 12, 47, 52], MUSGO)
        forma_elipse(d, [30, 16, 37, 21], mais_clara(MUSGO, 0.18), halo=0)
        forma_elipse(d, [30, 43, 37, 48], mais_clara(MUSGO, 0.18), halo=0)
    elif nome == "placas":       # tank: placas norte/sul + peito encouraçado
        forma_ret(d, [20, 4, 42, 17], CINZA_PLACA, raio=4)
        forma_ret(d, [20, 47, 42, 60], CINZA_PLACA, raio=4)
        forma_ret(d, [15, 23, 27, 41], CINZA_PLACA, raio=3)
        forma_ret(d, [16, 28, 23, 36], TERRACOTA)
        for rx, ry in [(38, 8), (38, 13), (38, 50), (38, 55), (18, 26), (18, 35)]:
            d.rectangle([rx, ry, rx + 2, ry + 2], fill=AREIA)
    elif nome == "corcunda":     # mutante: uma corcunda norte só, mancha moss no torso
        forma_elipse(d, [11, 3, 37, 21], TERRACOTA_ESCURA)
        forma_elipse(d, [19, 7, 26, 12], MUSGO_ESCURO, halo=0)
        forma_elipse(d, [17, 30, 23, 36], MUSGO_ESCURO, halo=0)
    elif nome == "cristais":     # crystal/mage-tipo: shards azul-pedra clara nos ombros
        for (x1, y1, x2, y2, x3, y3) in [(22, 14, 30, 2, 34, 14), (30, 50, 38, 62, 26, 52),
                                         (16, 22, 8, 12, 14, 30)]:
            forma_poli(d, [(x1, y1), (x2, y2), (x3, y3)], AREIA)
            forma_poli(d, [(x1 + 2, y1 + 2), (x2, y2 + 1), (x3 - 1, y3 - 1)], AZUL_PEDRA)
    elif nome == "chamas":       # elemental de fogo: línguas subindo dos ombros
        for (bx, by, topo) in [(22, 16, 2), (34, 14, -2), (24, 48, 62), (36, 50, 64)]:
            forma_poli(d, [(bx - 5, by), (bx + 5, by), (bx, topo)], TERRACOTA)
            forma_poli(d, [(bx - 2, by - 2), (bx + 2, by - 2), (bx, topo + 5)], MOSTARDA)
    elif nome == "asas":         # morcego/mosquito: membranas N/S a oeste
        forma_poli(d, [(24, 14), (4, 6), (10, 22), (22, 24)], CINZA_PLACA_ESCURA)
        forma_poli(d, [(24, 50), (4, 58), (10, 42), (22, 40)], CINZA_PLACA_ESCURA)
    elif nome == "rocha":        # asteroide/golem menor: rachaduras claras no torso
        segmento(d, (20, 20), (30, 32), AREIA, 2)
        segmento(d, (30, 32), (24, 44), AREIA, 2)
        segmento(d, (36, 24), (30, 32), CONTORNO, 2)
    elif nome == "lava":         # magma/slime de lava: fendas brilhantes no torso
        segmento(d, (20, 26), (32, 32), MOSTARDA, 3)
        segmento(d, (32, 32), (26, 42), TERRACOTA, 3)
        segmento(d, (36, 24), (32, 32), MOSTARDA, 2)
    elif nome == "armadura":     # knight: placas cheias + faixa perigo no peito
        forma_ret(d, [18, 6, 44, 18], CINZA_PLACA, raio=4)
        forma_ret(d, [18, 46, 44, 58], CINZA_PLACA, raio=4)
        forma_ret(d, [18, 27, 42, 37], PERIGO)
    elif nome == "pistons":      # biomaquina: pistões N/S + núcleo no peito
        segmento(d, (24, 14), (24, 26), FERRAMENTA_CINZA, 5)
        segmento(d, (24, 50), (24, 38), FERRAMENTA_CINZA, 5)
        forma_elipse(d, [26, 27, 38, 37], PERIGO)
        forma_elipse(d, [29, 30, 35, 34], MOSTARDA, halo=0)
    elif nome == "olhos_barriga":  # frog: barriga clara larga
        forma_elipse(d, [22, 14, 46, 50], AREIA)
        forma_elipse(d, [30, 24, 38, 36], MUSGO, halo=0)
    elif nome == "disco":        # ufo: disco largo + luzes na borda
        forma_elipse(d, [4, 20, 60, 44], CINZA_PLACA)
        forma_elipse(d, [16, 24, 48, 40], AZUL_PEDRA, halo=0)
        for lx in (18, 32, 46):
            forma_elipse(d, [lx - 3, 39, lx + 3, 45], MOSTARDA, halo=0)
    elif nome == "cinto":        # archer: tira-estojo terracota nas costas
        segmento(d, (20, 22), (20, 42), TERRACOTA_ESCURA, 3)


def ombreiras_grunt(d):
    """Grunt: ombreiras azul-pedra norte/sul com rebites de mostarda."""
    forma_elipse(d, [24, 8, 48, 21], AZUL_PEDRA)
    forma_elipse(d, [24, 43, 48, 56], AZUL_PEDRA)
    for rx, ry in [(43, 12), (43, 18), (43, 46), (43, 52)]:
        d.rectangle([rx, ry, rx + 2, ry + 2], fill=MOSTARDA)


def atras_corpo(d, cfg):
    """O que nasce nas costas (oeste), antes do torso: mochila, aljava."""
    nome = cfg.get("atras", "nenhum")
    if nome == "mochila":        # rios: volume da mochila espreitando a oeste
        forma_ret(d, [7, 21, 23, 43], (0x7A, 0x5A, 0x3E, 255), raio=5)
        forma_ret(d, [7, 21, 16, 28], MOSTARDA_ESCURA, raio=3)
        forma_ret(d, [8, 36, 15, 43], (0x8A, 0x6F, 0x4A, 255))
    elif nome == "aljava":       # archer: tubo a oeste com flechas apontando p/ fora
        forma_ret(d, [9, 14, 23, 34], FERRAMENTA_CABO, raio=4)
        for (ax, ay, bx, by) in [(11, 20, 4, 17), (11, 24, 3, 24), (11, 28, 4, 31)]:
            d.line([(ax, ay), (bx, by)], fill=AREIA, width=2)
            d.polygon([(bx, by), (bx + 3, by - 1), (bx + 1, by + 2)], fill=MOSTARDA)


def pre_cabeca(d, cfg):
    """Coque (noroeste), cabelo comprido (oeste) e rabos da bandana (a oeste)."""
    nome = cfg.get("cabeca", "curto")
    cxh, cyh = cfg.get("cab", (34, 32))
    if nome == "coque":          # célia: coque atrás (oeste) da cabeça, espreitando
        forma_elipse(d, [cxh - 21, cyh - 6, cxh - 9, cyh + 6], cfg["cabelo"])
    elif nome == "fone":         # zuleica: massa de cabelo comprido nas costas
        forma_poli(d, [(9, 17), (25, 19), (25, 45), (9, 47), (7, 32)], cfg["cabelo"])
    elif nome == "bandana":      # runner: pontas curtas esvoaçando para oeste
        forma_poli(d, [(30, 25), (16, 19), (24, 29)], TERRACOTA)
        forma_poli(d, [(30, 39), (16, 45), (24, 35)], TERRACOTA_ESCURA)


def cabeca(d, cfg):
    nome = cfg.get("cabeca", "curto")
    cabelo = cfg.get("cabelo", (0x3A, 0x2E, 0x24, 255))
    cxh, cyh = cfg.get("cab", (34, 32))
    r = cfg.get("cab_r", 12)
    bbox = [cxh - r, cyh - r, cxh + r, cyh + r]
    forma_elipse(d, bbox, cfg["pele"])
    if nome == "bone":           # nivaldo: coroa mostarda a oeste + pala escura a leste
        cabelo_oeste(d, bbox, MOSTARDA)
        forma_elipse(d, [cxh + 3, cyh - 7, cxh + 17, cyh + 7], CAP_ESCURA)
        forma_elipse(d, [cxh - r + 2, cyh + r - 8, cxh - r + 8, cyh + r - 3], cabelo, halo=0)
    elif nome == "tufos_boca":   # spitter: quase careca, tufos + boca aberta a leste
        for a, b in [((cxh - 9, cyh - 7), (cxh - 13, cyh - 10)),
                     ((cxh - 11, cyh - 2), (cxh - 15, cyh - 3)),
                     ((cxh - 10, cyh + 3), (cxh - 14, cyh + 5))]:
            d.line([a, b], fill=cabelo, width=2)
        forma_elipse(d, [cxh + 5, cyh - 13, cxh + 11, cyh - 8], mais_clara(MUSGO, 0.2), halo=0)
        forma_elipse(d, [cxh + 5, cyh + 8, cxh + 11, cyh + 13], mais_clara(MUSGO, 0.2), halo=0)
        forma_elipse(d, [cxh + 8, cyh - 8, cxh + 18, cyh + 8], BOCA_ESCURA)
        forma_elipse(d, [cxh + 12, cyh + 3, cxh + 16, cyh + 7], TERRACOTA, halo=0)
    elif nome == "capacete_tank":  # tank: elmo cinza a oeste + viseira leste larga
        cabelo_oeste(d, bbox, CINZA_PLACA_ESCURA)
        forma_ret(d, [cxh + 6, cyh - 8, cxh + 13, cyh + 8], CONTORNO, raio=2)
        d.line([(cxh + 8, cyh), (cxh + 12, cyh)], fill=AREIA, width=2)
    elif nome == "capacete_grunt":
        cabelo_oeste(d, bbox, AZUL_ESCURO)
    elif nome == "bandana":      # runner: faixa terracota abraçando a testa leste
        cabelo_oeste(d, bbox, cabelo)
        forma_ret(d, [cxh + 6, cyh - 11, cxh + 13, cyh + 11], TERRACOTA, raio=3)
    elif nome == "fone":         # zuleica: arco de fone sobre o cabelo + copos N/S
        cabelo_oeste(d, bbox, cabelo)
        arco = [(cxh + 2, cyh - 12), (cxh - 7, cyh - 8), (cxh - 11, cyh),
                (cxh - 7, cyh + 8), (cxh + 2, cyh + 12)]
        d.line(arco, fill=CONTORNO, width=6, joint="curve")
        d.line(arco, fill=AREIA, width=3, joint="curve")
        for cy_copo in (cyh - 12, cyh + 12):
            forma_elipse(d, [cxh - 3, cy_copo - 4, cxh + 5, cy_copo + 4],
                         mais_escura(ESCURO, 0.35))
            d.rectangle([cxh, cy_copo, cxh + 2, cy_copo + 2], fill=MOSTARDA)
    elif nome == "alien":        # cabeça alongada a leste + antenas
        forma_elipse(d, [cxh - r, cyh - r - 3, cxh + r + 8, cyh + r + 3], cfg["pele"])
        for (ax, ay) in [(cxh - 2, cyh - r - 2), (cxh - 8, cyh - r + 1)]:
            d.line([(ax, ay), (ax - 4, ay - 8)], fill=CONTORNO, width=3)
            forma_elipse(d, [ax - 6, ay - 12, ax - 2, ay - 8], MOSTARDA, halo=0)
        forma_elipse(d, [cxh + r + 2, cyh - 3, cxh + r + 6, cyh + 3], BOCA_ESCURA, halo=0)
    elif nome == "orelhas":      # morcego: orelhas pontudas no topo da cabeça
        cabelo_oeste(d, bbox, cabelo)
        forma_poli(d, [(cxh - 9, cyh - r + 2), (cxh - 7, cyh - r - 8), (cxh - 2, cyh - r + 2)], PERIGO)
        forma_poli(d, [(cxh + 4, cyh - r + 1), (cxh + 9, cyh - r - 7), (cxh + 10, cyh - r + 3)], PERIGO)
    elif nome == "cristal":      # shard crescendo da cabeça
        forma_poli(d, [(cxh - 4, cyh - r + 3), (cxh + 1, cyh - r - 11), (cxh + 6, cyh - r + 3)], AREIA)
        forma_poli(d, [(cxh - 9, cyh - r + 5), (cxh - 10, cyh - r - 5), (cxh - 5, cyh - r + 3)], AZUL_PEDRA)
    elif nome == "chifres":
        cabelo_oeste(d, bbox, cabelo)
        forma_poli(d, [(cxh - 9, cyh - r + 3), (cxh - 13, cyh - r - 5), (cxh - 4, cyh - r + 1)], AREIA)
        forma_poli(d, [(cxh + 6, cyh - r + 2), (cxh + 12, cyh - r - 3), (cxh + 10, cyh - r + 4)], AREIA)
    elif nome == "chapeu":       # mago: cone mostarda-escuro sobre a cabeça
        forma_poli(d, [(cxh - 10, cyh - r + 4), (cxh - 2, cyh - r - 14), (cxh + 10, cyh - r + 4)], MOSTARDA_ESCURA)
        forma_elipse(d, [cxh - 13, cyh - r + 1, cxh + 13, cyh - r + 7], MOSTARDA_ESCURA)
    elif nome == "visor":        # robô: faixa de visor areia a leste
        cabelo_oeste(d, bbox, CINZA_PLACA_ESCURA)
        forma_ret(d, [cxh + 5, cyh - 4, cxh + r, cyh + 4], AREIA, raio=2)
    elif nome == "olhos_topo":   # sapo: dois olhos no topo da cabeça
        cabelo_oeste(d, bbox, cabelo)
        for ox in (cxh - 7, cxh + 5):
            forma_elipse(d, [ox - 4, cyh - r - 3, ox + 4, cyh - r + 5], AREIA)
            d.ellipse([ox - 2, cyh - r - 1, ox + 2, cyh - r + 3], fill=BOCA_ESCURA)
    elif nome == "sensor":       # drone: olho único central + fresta
        forma_ret(d, [cxh + 3, cyh - 3, cxh + r, cyh + 3], PERIGO, raio=2)
    elif nome == "nenhuma":      # corpo é a cabeça (ameba/disco/rocha)
        pass
    else:                        # curto / coque / mutante: cabelo a oeste, rosto leste
        cabelo_oeste(d, bbox, cabelo)


def acessorio_mao(d, cfg, pose, mao_frente):
    nome = cfg.get("acessorio", "nenhum")
    mx, my = mao_frente
    if nome == "ferramenta":     # nivaldo (hold): chave de fenda apontando a leste
        d.line([(mx + 4, my - 2), (62, my - 8)], fill=CONTORNO, width=4)
        d.line([(mx + 4, my - 2), (62, my - 8)], fill=FERRAMENTA_CINZA, width=2)
        forma_poli(d, [(mx - 5, my + 3), (mx + 1, my - 4), (mx + 6, my - 1),
                       (mx, my + 6)], FERRAMENTA_CABO, halo=1.2)
    elif nome == "radio":        # zuleica (hold): caixa de rádio centrada na mão
        forma_ret(d, [mx - 7, my - 6, mx + 5, my + 5], RADIO_MARROM)
        d.rectangle([mx - 4, my - 3, mx - 1, my], fill=AREIA)
        d.rectangle([mx + 1, my - 4, mx + 3, my - 2], fill=MOSTARDA)
        d.line([(mx + 4, my - 5), (mx + 8, my - 12)], fill=FERRAMENTA_CINZA, width=2)
    elif nome == "arco":         # archer: arco curvado a leste + flecha engatilhada
        limbo = [(50, 14), (56, 21), (58, 32), (56, 43), (50, 50)]
        d.line(limbo, fill=CONTORNO, width=6, joint="curve")
        d.line(limbo, fill=FERRAMENTA_CABO, width=3, joint="curve")
        d.line([(50, 14), (50, 50)], fill=AREIA, width=1)
        d.line([(42, 34), (57, 33)], fill=AREIA, width=2)
        d.polygon([(42, 34), (36, 30), (38, 34), (36, 38)], fill=PERIGO)
        d.polygon([(62, 32), (57, 29), (57, 35)], fill=CONTORNO)
        mao(d, (54, 33), cfg["pele"], r=3)
    elif nome == "pistola":      # rios gun: pistola curta a leste da mão
        forma_ret(d, [mx - 2, my - 5, mx + 13, my - 1], CINZA_PLACA_ESCURA)
        forma_ret(d, [mx + 1, my - 1, mx + 5, my + 5], FERRAMENTA_CABO)
        d.line([(mx + 13, my - 3), (mx + 17, my - 3)], fill=CONTORNO, width=2)
    elif nome == "fuzil":        # rios machine: corpo longo + pente embaixo
        forma_ret(d, [mx - 4, my - 6, mx + 18, my - 2], CINZA_PLACA_ESCURA)
        forma_ret(d, [mx + 4, my - 2, mx + 8, my + 5], FERRAMENTA_CABO)
        forma_ret(d, [mx + 12, my - 4, mx + 16, my - 1], PERIGO_ESCURO)
    elif nome == "silenciada":   # rios silencer: tubo fino e comprido
        d.line([(mx, my - 3), (mx + 20, my - 3)], fill=CONTORNO, width=5)
        d.line([(mx, my - 3), (mx + 20, my - 3)], fill=CINZA_PLACA, width=3)
        forma_ret(d, [mx - 2, my - 1, mx + 4, my + 5], FERRAMENTA_CABO)
    elif nome == "carregador":   # rios reload: pente fora, mão baixa
        forma_ret(d, [mx - 3, my - 2, mx + 7, my + 7], MOSTARDA_ESCURA, raio=2)
        d.rectangle([mx, my + 1, mx + 4, my + 4], fill=AREIA)
    elif nome == "espada":       # knight: lâmina grande a leste
        forma_poli(d, [(mx + 2, my - 3), (mx + 20, my - 2), (mx + 22, my), (mx + 2, my + 2)], CINZA_PLACA)
        forma_ret(d, [mx - 3, my - 4, mx + 2, my + 3], MOSTARDA)
    elif nome == "cajado":       # mage: cajado vertical com orbe no topo
        d.line([(mx + 6, my - 16), (mx + 6, my + 14)], fill=FERRAMENTA_CABO, width=3)
        forma_elipse(d, [mx + 2, my - 22, mx + 10, my - 14], PERIGO)
        forma_elipse(d, [mx + 4, my - 20, mx + 8, my - 16], AREIA, halo=0)
    elif nome == "garra_extra":  # mutante: terceiro braço a noroeste, garra de osso
        braco(d, (24, 18), (17, 13), (13, 16), cfg.get("manga", cfg["roupa"]),
              cfg["pele"], 7)
        forma_poli(d, [(11, 13), (3, 8), (9, 17)], AREIA, halo=1.2)
        forma_poli(d, [(10, 16), (2, 15), (9, 19)], AREIA, halo=1.2)
        forma_poli(d, [(11, 19), (4, 24), (10, 21)], AREIA, halo=1.2)


def desenhar(cfg, pose):
    img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    pernas(d, cfg)
    atras_corpo(d, cfg)
    forma_poli(d, torso_pontos(cfg), cfg["roupa"])
    detalhe_torso(d, cfg)
    if cfg.get("detalhe") == "colete":
        ombreiras_grunt(d)
    mao_frente = bracos(d, cfg, pose)
    pre_cabeca(d, cfg)
    cabeca(d, cfg)
    if pose in ("hold", "bow", "gun", "machine", "silencer", "reload") \
            or cfg.get("acessorio") == "garra_extra":
        acessorio_mao(d, cfg, pose, mao_frente)
    return img


def folha_contato(itens):
    """Grade NEAREST 3x sobre o fundo da bíblia, com etiqueta por célula."""
    cel, rot = 64 * 3, 20
    cols = 4
    linhas = math.ceil(len(itens) / cols)
    folha = Image.new("RGBA", (cols * cel, linhas * (cel + rot)), (0x1C, 0x1A, 0x17, 255))
    d = ImageDraw.Draw(folha)
    try:
        fonte = ImageFont.load_default(size=13)
    except TypeError:
        fonte = ImageFont.load_default()
    for i, (nome, sprite) in enumerate(itens):
        cx, cy = (i % cols) * cel, (i // cols) * (cel + rot)
        grande = sprite.resize((cel, cel), Image.NEAREST)
        folha.paste(grande, (cx, cy), grande)
        d.rectangle([cx, cy, cx + cel - 1, cy + cel - 1], outline=CONTORNO)
        d.text((cx + 4, cy + cel + 3), nome, fill=(0xCC, 0xCC, 0xCC, 255), font=fonte)
    FOLHA.parent.mkdir(parents=True, exist_ok=True)
    folha.save(FOLHA)
    print(f"FOLHA OK: {FOLHA} ({folha.size[0]}x{folha.size[1]}, {len(itens)} celulas)")


PELE_NIVALDO = (0xC0, 0x9A, 0x78, 255)
PELE_CELIA = (0xDD, 0xBB, 0x99, 255)
PELE_ZULEICA = (0x9C, 0x6B, 0x4A, 255)
PELE_TIAGO = (0xC7, 0x9B, 0x74, 255)
PELE_RIOS = (0xB9, 0x8A, 0x62, 255)
CABELO_ESCURO = (0x36, 0x2A, 0x22, 255)

PERSONAGENS = [
    dict(nome="nivaldo", pele=PELE_NIVALDO, cabelo=(74, 54, 38, 255),
         roupa=TERRACOTA, calca=TERRACOTA_ESCURA, cabeca="bone",
         detalhe="macacao", acessorio="ferramenta"),
    dict(nome="celia", pele=PELE_CELIA, cabelo=CABELO_ESCURO,
         roupa=AZUL_ESCURO, manga=OFFWHITE, calca=AZUL_ESCURO,
         cabeca="coque", detalhe="jaleco"),
    dict(nome="zuleica", pele=PELE_ZULEICA, cabelo=(0x28, 0x20, 0x18, 255),
         roupa=ESCURO, calca=(0x54, 0x4A, 0x40, 255),
         cabeca="fone", detalhe="escuro", acessorio="radio"),
    dict(nome="tiago", pele=PELE_TIAGO, cabelo=(52, 40, 30, 255),
         roupa=AZUL_PEDRA, calca=AZUL_ESCURO, cabeca="curto",
         detalhe="uniforme", faixa_braco=True),
    dict(nome="rios", pele=PELE_RIOS, cabelo=(62, 46, 34, 255),
         roupa=MUSGO, calca=(0x7A, 0x66, 0x4A, 255), cabeca="curto",
         detalhe="jaqueta", atras="mochila"),
]

INIMIGOS = [
    dict(nome="grunt", pele=(0xBF, 0xA9, 0x8C, 255), cabelo=AZUL_ESCURO,
         roupa=PERIGO, manga=AZUL_PEDRA, calca=(0x46, 0x40, 0x38, 255),
         cabeca="capacete_grunt", detalhe="colete", hw=19),
    dict(nome="runner", pele=PELE_RIOS, cabelo=CABELO_ESCURO,
         roupa=MOSTARDA, calca=TERRACOTA_ESCURA, cabeca="bandana",
         detalhe="faixa", hw=16, cab=(38, 32), cab_r=11, xo=40, xw=11,
         pernas="runner"),
    dict(nome="spitter", pele=(0xBE, 0xB4, 0x96, 255), cabelo=CABELO_ESCURO,
         roupa=MUSGO_ESCURO, calca=(0x38, 0x34, 0x2C, 255),
         cabeca="tufos_boca", detalhe="barriga", hw=19, cab=(33, 32)),
    dict(nome="tank", pele=(0xB0, 0xA0, 0x90, 255), cabelo=CINZA_PLACA_ESCURA,
         roupa=CINZA_PLACA_ESCURA, calca=(0x42, 0x4A, 0x52, 255),
         cabeca="capacete_tank", detalhe="placas", hw=24, cab_r=10,
         larg_braco=9, pernas="tank"),
    dict(nome="mutante", pele=(0xA9, 0xA8, 0x7E, 255), cabelo=(58, 54, 40, 255),
         roupa=PERIGO_ESCURO, calca=(0x34, 0x30, 0x2A, 255), cabeca="curto",
         detalhe="corcunda", cab=(32, 34), cab_r=11,
         torso=[(38, 10), (20, 16), (15, 30), (22, 46), (38, 50), (39, 42), (40, 22)],
         acessorio="garra_extra"),
    dict(nome="archer", pele=PELE_NIVALDO, cabelo=(74, 54, 38, 255),
         roupa=MUSGO_ESCURO, calca=(0x60, 0x46, 0x32, 255), cabeca="curto",
         detalhe="cinto", atras="aljava", acessorio="arco"),
]


INIMIGOS2 = [
    dict(nome="alien", pele=(0x9E, 0xB8, 0x9E, 255), cabelo=CABELO_ESCURO,
         roupa=PERIGO_ESCURO, calca=(0x3A, 0x34, 0x30, 255), cabeca="alien", cab_r=11),
    dict(nome="asteroid", pele=(0x6B, 0x5A, 0x4A, 255), cabelo=CABELO_ESCURO,
         roupa=(0x6B, 0x5A, 0x4A, 255), calca=(0x6B, 0x5A, 0x4A, 255),
         cabeca="nenhuma", detalhe="rocha", sem_bracos=True, pernas="nenhuma",
         hw=20, torso=[(12, 22), (20, 8), (40, 6), (52, 20), (54, 40), (42, 56), (20, 56), (10, 40)]),
    dict(nome="bat", pele=(0x8A, 0x7A, 0x66, 255), cabelo=CABELO_ESCURO,
         roupa=ESCURO, calca=ESCURO, cabeca="orelhas", detalhe="asas", hw=14, cab_r=10),
    dict(nome="biomaquina", pele=(0xA8, 0x9A, 0x84, 255), cabelo=CINZA_PLACA_ESCURA,
         roupa=CINZA_PLACA_ESCURA, manga=CINZA_PLACA, calca=(0x42, 0x4A, 0x52, 255),
         cabeca="visor", detalhe="pistons", hw=18),
    dict(nome="crystal", pele=(0xBF, 0xD2, 0xDC, 255), cabelo=CABELO_ESCURO,
         roupa=(0x8F, 0xA8, 0xB8, 255), calca=AZUL_ESCURO, cabeca="cristal",
         detalhe="cristais", hw=16),
    dict(nome="drone", pele=CINZA_PLACA, cabelo=CINZA_PLACA_ESCURA,
         roupa=CINZA_PLACA, calca=CINZA_PLACA, cabeca="sensor",
         sem_bracos=True, pernas="nenhuma", hw=12, cab_r=9,
         torso=[(22, 22), (42, 22), (46, 32), (42, 42), (22, 42), (18, 32)]),
    dict(nome="fireElemental", pele=(0xD8, 0xA0, 0x62, 255), cabelo=(0xB0, 0x55, 0x30, 255),
         roupa=TERRACOTA_ESCURA, calca=(0x4A, 0x2E, 0x1E, 255), cabeca="chifres",
         detalhe="chamas", hw=18),
    dict(nome="frog", pele=(0x9E, 0xB8, 0x7A, 0xFF if False else 255), cabelo=CABELO_ESCURO,
         roupa=MUSGO, calca=MUSGO_ESCURO, cabeca="olhos_topo", detalhe="olhos_barriga", hw=22, cab_r=13),
    dict(nome="inferno", pele=(0xC9, 0x8A, 0x62, 255), cabelo=(0x8A, 0x3A, 0x1E, 255),
         roupa=PERIGO_ESCURO, calca=(0x3A, 0x24, 0x1E, 255), cabeca="chifres",
         detalhe="chamas", hw=20),
    dict(nome="knight", pele=(0xB0, 0xA0, 0x90, 255), cabelo=CINZA_PLACA_ESCURA,
         roupa=CINZA_PLACA, calca=CINZA_PLACA_ESCURA, cabeca="visor",
         detalhe="armadura", acessorio="espada", hw=19),
    dict(nome="lavaSlime", pele=(0xC9, 0x7A, 0x40, 255), cabelo=CABELO_ESCURO,
         roupa=(0x8A, 0x4A, 0x28, 255), calca=(0x8A, 0x4A, 0x28, 255),
         cabeca="nenhuma", detalhe="lava", sem_bracos=True, pernas="nenhuma", hw=21,
         torso=[(14, 26), (22, 12), (42, 10), (52, 24), (54, 42), (42, 54), (22, 54), (12, 42)]),
    dict(nome="mage", pele=PELE_CELIA, cabelo=(0x4A, 0x3A, 0x30, 255),
         roupa=AZUL_ESCURO, calca=AZUL_ESCURO, cabeca="chapeu", acessorio="cajado", hw=17),
    dict(nome="magmaGolem", pele=(0x9A, 0x7A, 0x5E, 255), cabelo=CINZA_PLACA_ESCURA,
         roupa=(0x5E, 0x54, 0x4E, 255), calca=(0x42, 0x3E, 0x38, 255),
         cabeca="capacete_tank", detalhe="lava", hw=25, cab_r=10, larg_braco=9),
    dict(nome="mosquito", pele=(0x8A, 0x84, 0x78, 255), cabelo=CABELO_ESCURO,
         roupa=ESCURO, calca=ESCURO, cabeca="sensor", detalhe="asas", hw=10, cab_r=8),
    dict(nome="robot", pele=(0xA8, 0xB0, 0xB4, 255), cabelo=CINZA_PLACA_ESCURA,
         roupa=CINZA_PLACA, manga=CINZA_PLACA, calca=CINZA_PLACA_ESCURA,
         cabeca="visor", detalhe="pistons", hw=18),
    dict(nome="slime", pele=(0x90, 0xB2, 0x7A, 255), cabelo=CABELO_ESCURO,
         roupa=(0x90, 0xB2, 0x7A, 255), calca=(0x90, 0xB2, 0x7A, 255),
         cabeca="nenhuma", sem_bracos=True, pernas="nenhuma", hw=20,
         torso=[(14, 28), (22, 14), (42, 12), (52, 26), (52, 44), (42, 54), (22, 54), (12, 44)]),
    dict(nome="ufo", pele=(0xB4, 0xBC, 0xC2, 255), cabelo=CABELO_ESCURO,
         roupa=CINZA_PLACA, calca=CINZA_PLACA, cabeca="nenhuma",
         detalhe="disco", sem_bracos=True, pernas="nenhuma", hw=14, cab_r=9),
]


def ligar_tres(nome: str) -> None:
    """Aponta o sprite do .tres do tipo para enemies/gen2/<nome>_00.png."""
    import re as _re
    arq = RAIZ / "godot" / "data" / "enemies" / f"{nome}.tres"
    if not arq.exists():
        return
    texto = arq.read_text(encoding="utf-8")
    novo = _re.sub(r'path="res://assets/sprites/enemies/[^"]+\.png"',
                   f'path="res://assets/sprites/enemies/gen2/{nome}_00.png"', texto, count=1)
    if novo != texto:
        arq.write_text(novo, encoding="utf-8")
        print(f"OK: tres {nome} -> gen2/{nome}_00.png")


def gerar():
    itens = []
    SAIDA_CH.mkdir(parents=True, exist_ok=True)
    SAIDA_EN.mkdir(parents=True, exist_ok=True)
    for cfg in PERSONAGENS:
        for pose in ("stand", "hold"):
            img = desenhar(cfg, pose)
            img.save(SAIDA_CH / f"{cfg['nome']}_{pose}.png")
            itens.append((f"{cfg['nome']}_{pose}", img))
            print(f"OK: characters/{cfg['nome']}_{pose}.png")
    # Rios: poses de arma + caminhada desenhadas, substituindo soldier1.
    cfg_rios = [c for c in PERSONAGENS if c["nome"] == "rios"][0]
    for pose, acess in [("gun", "pistola"), ("machine", "fuzil"),
                        ("silencer", "silenciada"), ("reload", "carregador")]:
        cfg_w = dict(cfg_rios, acessorio=acess)
        img = desenhar(cfg_w, pose)
        img.save(SAIDA_CH / f"rios_{pose}.png")
        img.save(SPRITES / "player" / f"soldier1_{pose}.png")
        print(f"OK: characters/rios_{pose}.png + player/soldier1_{pose}.png")
    for i, tipo_perna in enumerate(["walk_a", "stand", "walk_b", "stand"]):
        cfg_walk = dict(cfg_rios, pernas=tipo_perna)
        img = desenhar(cfg_walk, "stand")
        img.save(SAIDA_CH / f"rios_walk{i}.png")
        img.save(SPRITES / "player" / f"soldier1_walk{i}.png")
    print("OK: player/soldier1_walk0-3.png substituídos pelos walks do Rios")
    # stand/hold do Rios também viram o soldier1 (mesma identidade soldado).
    for pose in ("stand", "hold"):
        img = Image.open(SAIDA_CH / f"rios_{pose}.png").convert("RGBA")
        img.save(SPRITES / "player" / f"soldier1_{pose}.png")
    for cfg in INIMIGOS + INIMIGOS2:
        pose = {"runner": "swing", "tank": "tank", "mutante": "mutante",
                "archer": "bow", "knight": "hold", "mage": "hold"}.get(cfg["nome"], "stand")
        # Proporção nova dos bípedes: cabeça menor, ombros mais largos
        # (o desenho antigo era cabeça-elipse sobre trapézio = boneco
        # de neve). Flutuantes/amebas mantêm a silhueta própria.
        bipede = cfg.get("pernas", "normal") != "nenhuma"
        cfg_base = dict(cfg)
        if bipede:
            cfg_base["cab_r"] = max(8, int(cfg_base.get("cab_r", 12)) - 3)
            cfg_base["hw"] = int(cfg_base.get("hw", 17)) + 2
            cfg_base["larg_braco"] = min(int(cfg_base.get("larg_braco", 8)), 7)
            cfg_base["pernas"] = "passo_n"
        img = desenhar(cfg_base, pose)
        img.save(SAIDA_EN / f"{cfg['nome']}_00.png")
        itens.append((f"{cfg['nome']}_00", img))
        print(f"OK: enemies/gen2/{cfg['nome']}_00.png")
        if bipede:
            # Ciclo de caminhada do BodyAnim: passo A, neutro, B, neutro.
            for i, tipo_passo in enumerate(["passo_a", "passo_n", "passo_b", "passo_n"]):
                img_w = desenhar(dict(cfg_base, pernas=tipo_passo), pose)
                img_w.save(SAIDA_EN / f"{cfg['nome']}_walk{i}.png")
            print(f"OK: enemies/gen2/{cfg['nome']}_walk0-3.png")
        ligar_tres(cfg["nome"])
    folha_contato(itens)


def so_folha():
    itens = []
    for cfg in PERSONAGENS:
        for pose in ("stand", "hold"):
            itens.append((f"{cfg['nome']}_{pose}",
                          Image.open(SAIDA_CH / f"{cfg['nome']}_{pose}.png").convert("RGBA")))
    for cfg in INIMIGOS + INIMIGOS2:
        itens.append((f"{cfg['nome']}_00",
                      Image.open(SAIDA_EN / f"{cfg['nome']}_00.png").convert("RGBA")))
    folha_contato(itens)


if __name__ == "__main__":
    if "--folha" in sys.argv:
        so_folha()
    else:
        gerar()
