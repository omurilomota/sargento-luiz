"""Elenco da Cidade: recolor dos 4 NPCs do pack Kenney (stand+hold = 8 PNGs).

Recolor só da roupa, por histograma: luminância dos pixels de roupa é
normalizada pelos percentis 5-95 da própria imagem e mapeada numa rampa
de 3 stops da cor do personagem — o sombreamento original é preservado,
só a matiz muda. Pele, cabelo, contorno e pixels escuros ficam intactos.
Sobre isso, o acessório de cada um (ferramenta, cruz, rádio+fone, faixa
no braço), desenhado ancorado na mão de verdade do sprite hold
(cluster de pele a leste) e, no stand, na extremidade sudeste do corpo.

Determinístico: seed fixa, sem relógio nem aleatoriedade de sistema.
Uso (raiz do repo):  py -3 godot/tools/gen_npcs.py
"""
import colorsys
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageOps

RAIZ = Path(__file__).resolve().parents[2]
FONTE = RAIZ / "godot" / "assets" / "sprites" / "player"
SAIDA = RAIZ / "godot" / "assets" / "sprites" / "npcs"
SEED = 20261013

CONTORNO = (0x2B, 0x24, 0x1C, 255)
CINZA_FERRAMENTA = (0x8A, 0x84, 0x78, 255)
CABO_FERRAMENTA = (0x6E, 0x46, 0x33, 255)
CRUZ_VERMELHA = (0x8F, 0x4A, 0x44, 255)  # vermelho desbotado
RADIO_MARROM = (0x7A, 0x5C, 0x3E, 255)
RADIO_BOTAO = (0xB0, 0x96, 0x5C, 255)
FONE_ESCURO = (0x3E, 0x30, 0x26, 255)
FAIXA_MOSTARDA = (0xA0, 0x80, 0x50, 255)

# Rampas (sombra, meio, luz) por personagem — paleta sóbria da bíblia.
RAMPA_NIVALDO = ((94, 60, 44), (150, 98, 68), (182, 132, 96))  # laranja-terracota
RAMPA_CELIA = ((100, 104, 96), (178, 172, 158), (218, 212, 194))  # jaleco off-white
RAMPA_TIAGO = ((52, 68, 82), (84, 106, 122), (118, 140, 152))  # azul-pedra escuro


def _hsv(r: int, g: int, b: int) -> tuple[float, float, float]:
    return colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)


def eh_pele_ou_cabelo(r: int, g: int, b: int) -> bool:
    """Tons de pele/cabelo do pack: matiz quente, claros o bastante."""
    if r < 70:
        return False
    h, s, _v = _hsv(r, g, b)
    return s >= 0.12 and 0.02 <= h <= 0.14 and r > b


def eh_roupa(r: int, g: int, b: int) -> bool:
    """Roupa = saturada e não-pele (o terno cinza do hitman fica de fora)."""
    _h, s, v = _hsv(r, g, b)
    return v * 255 >= 55 and s >= 0.16 and not eh_pele_ou_cabelo(r, g, b)


def _luminancia(r: int, g: int, b: int) -> float:
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def _na_rampa(t: float, rampa) -> tuple[int, int, int]:
    sombra, meio, luz = rampa
    a, b2 = (sombra, meio) if t < 0.5 else (meio, luz)
    f = t * 2.0 if t < 0.5 else (t - 0.5) * 2.0
    return tuple(int(round(a[i] + (b2[i] - a[i]) * f)) for i in range(3))


def recolorir_roupa(img: Image.Image, rampa) -> Image.Image:
    """Mapeia luminância da roupa (percentis 5-95) para a rampa da cor."""
    rgba = img.convert("RGBA")
    px = rgba.load()
    w, h = rgba.size
    lums = sorted(
        _luminancia(px[x, y][0], px[x, y][1], px[x, y][2])
        for y in range(h) for x in range(w)
        if px[x, y][3] > 10 and eh_roupa(px[x, y][0], px[x, y][1], px[x, y][2])
    )
    if len(lums) < 20:
        return rgba
    lo = lums[int(0.05 * (len(lums) - 1))]
    hi = lums[int(0.95 * (len(lums) - 1))]
    if hi <= lo:
        hi = lo + 1.0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 10 and eh_roupa(r, g, b):
                t = (_luminancia(r, g, b) - lo) / (hi - lo)
                nr, ng, nb = _na_rampa(min(1.0, max(0.0, t)), rampa)
                px[x, y] = (nr, ng, nb, a)
    return rgba


def _centroide(pontos: list[tuple[int, int]], fallback) -> tuple[float, float]:
    if not pontos:
        return fallback
    return (sum(p[0] for p in pontos) / len(pontos),
            sum(p[1] for p in pontos) / len(pontos))


def bbox_opaco(img: Image.Image):
    w, h = img.size
    px = img.convert("RGBA").load()
    pts = [(x, y) for y in range(h) for x in range(w) if px[x, y][3] > 10]
    if not pts:
        return (0, 0, w - 1, h - 1)
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    return (min(xs), min(ys), max(xs), max(ys))


def mao_superior(img: Image.Image, pose: str) -> tuple[float, float]:
    """Mão do hold: cluster de pele a leste, metade de cima. No stand
    (sem mão projetada) a mão é a ponta sudeste do corpo opaco."""
    w, h = img.size
    if pose == "stand":
        x0, y0, x1, y1 = bbox_opaco(img)
        return (x1 - 0.16 * (x1 - x0), y1 - 0.18 * (y1 - y0))
    px = img.convert("RGBA").load()
    pontos = [(x, y) for y in range(h) for x in range(w)
              if px[x, y][3] > 10 and x >= 0.6 * w and y < 0.35 * h
              and eh_pele_ou_cabelo(px[x, y][0], px[x, y][1], px[x, y][2])]
    return _centroide(pontos, (0.88 * w, 0.13 * h))


def caixa_cabeca(img: Image.Image):
    """BBox de pele/cabelo no centro (a cabeça); mãos ficam de fora."""
    w, h = img.size
    px = img.convert("RGBA").load()
    pontos = [(x, y) for y in range(h) for x in range(w)
              if x < 0.68 * w and px[x, y][3] > 10
              and eh_pele_ou_cabelo(px[x, y][0], px[x, y][1], px[x, y][2])]
    if not pontos:
        return (0.3 * w, 0.35 * h, 0.62 * w, 0.68 * h)
    xs = [p[0] for p in pontos]
    ys = [p[1] for p in pontos]
    return (min(xs), min(ys), max(xs), max(ys))


def ferramenta(d: ImageDraw.ImageDraw, mao, rng: random.Random) -> None:
    """Chave de fenda: cabo terracota na mão, haste cinza a nordeste."""
    mx, my = mao
    d.line([(mx - 1, my + 1), (mx + 9, my - 7)], fill=CINZA_FERRAMENTA, width=2)
    d.polygon([(mx - 4, my + 3), (mx - 1, my + 6),
               (mx + 2, my + 2), (mx - 1, my - 2)], fill=CABO_FERRAMENTA)


def cruz_no_peito(img: Image.Image) -> None:
    """Cruz vermelha desbotada sobre o lobo norte (peito) da Célia."""
    w, h = img.size
    px = img.load()
    # Centro do peito: vertical do corpo opaco, roupa acima da cabeça.
    _bx0, y0, bx1, _by1 = bbox_opaco(img)
    cx = (_bx0 + bx1) / 2.0
    cy = max(4.0, y0 / 2.0)
    # Só pinta onde já havia corpo: a cruz não flutua no transparente.
    icx, icy = int(round(cx)), int(round(cy))
    for y in range(icy - 3, icy + 4):
        for x in range(icx - 3, icx + 4):
            if 0 <= x < w and 0 <= y < h and px[x, y][3] > 10:
                if abs(x - icx) <= 1 or abs(y - icy) <= 1:
                    px[x, y] = (CRUZ_VERMELHA[0], CRUZ_VERMELHA[1],
                                CRUZ_VERMELHA[2], px[x, y][3])


def radio_na_mao(d: ImageDraw.ImageDraw, mao) -> None:
    """Caixa de rádio marrom com botão, segurada na mão a leste."""
    mx, my = mao
    x0, y0 = mx - 5, my - 4
    d.rectangle([x0, y0, x0 + 10, y0 + 8], fill=RADIO_MARROM, outline=CONTORNO)
    d.rectangle([x0 + 6, y0 + 2, x0 + 8, y0 + 4], fill=RADIO_BOTAO)
    d.line([(x0 + 8, y0), (x0 + 13, y0 - 6)], fill=CINZA_FERRAMENTA, width=1)


def fone_na_cabeca(d: ImageDraw.ImageDraw, img: Image.Image) -> None:
    """Arco de fone sobre a cabeça + copos laterais."""
    x0, y0, x1, y1 = caixa_cabeca(img)
    cx, cy = (x0 + x1) / 2.0, (y0 + y1) / 2.0
    rx = (x1 - x0) / 2.0 + 2
    ry = (y1 - y0) / 2.0 + 3
    d.arc([cx - rx, cy - ry, cx + rx, cy + ry], start=180, end=360,
          fill=FONE_ESCURO, width=2)
    d.rectangle([cx - rx - 1, cy - 2, cx - rx + 2, cy + 3], fill=FONE_ESCURO)
    d.rectangle([cx + rx - 2, cy - 2, cx + rx + 1, cy + 3], fill=FONE_ESCURO)


def faixa_no_braco(img: Image.Image, mao, ombro) -> None:
    """Faixa mostarda: recolore a roupa num trecho do braço mão↔ombro."""
    w, h = img.size
    px = img.load()
    (ax, ay), (bx, by) = ombro, mao
    dx, dy = bx - ax, by - ay
    comp = math.hypot(dx, dy) or 1.0
    ux, uy = dx / comp, dy / comp
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a <= 10 or not eh_roupa(r, g, b):
                continue
            t = ((x - ax) * ux + (y - ay) * uy) / comp
            dist = abs(-(x - ax) * uy + (y - ay) * ux)
            if 0.22 <= t <= 0.52 and dist <= 3.5:
                lum = _luminancia(r, g, b) / 255.0
                nr, ng, nb = _na_rampa(0.35 + 0.4 * lum, ((110, 88, 54), (*FAIXA_MOSTARDA[:3],), (196, 172, 116)))
                px[x, y] = (nr, ng, nb, a)


def escala(img: Image.Image, fator: float) -> Image.Image:
    if fator == 1.0:
        return img
    nw = max(1, round(img.width * fator))
    nh = max(1, round(img.height * fator))
    return img.resize((nw, nh), Image.NEAREST)


def gerar(nome_saida: str, base: str, pose: str, rampa, acessorio,
          fator_escala: float = 1.0) -> None:
    rng = random.Random(SEED)  # mesma semente para os 8: saída reproduzível
    img = Image.open(FONTE / f"{base}_{pose}.png").convert("RGBA")
    if rampa is not None:
        img = recolorir_roupa(img, rampa)
    img = escala(img, fator_escala)
    if acessorio in ("ferramenta", "radio_fone"):
        # Margem transparente a leste/norte: ferramenta e rádio não clipam.
        img = ImageOps.expand(img, border=(0, 3, 10, 2))
    mao = mao_superior(img, pose)
    if acessorio == "ferramenta":
        ferramenta(ImageDraw.Draw(img), mao, rng)
    elif acessorio == "cruz":
        cruz_no_peito(img)
    elif acessorio == "radio_fone":
        d = ImageDraw.Draw(img)
        fone_na_cabeca(d, img)
        radio_na_mao(d, mao)
    elif acessorio == "faixa":
        w, h = img.size
        if pose == "hold":
            ombro = (0.55 * w, 0.18 * h)
        else:  # braço nordeste do stand: ombro → ponta da manga
            ombro = (0.60 * w, 0.20 * h)
            mao = (0.82 * w, 0.30 * h)
        faixa_no_braco(img, mao, ombro)
    SAIDA.mkdir(parents=True, exist_ok=True)
    img.save(SAIDA / f"{nome_saida}_{pose}.png")
    print(f"{nome_saida}_{pose}: {img.size[0]}x{img.size[1]}")


def main() -> None:
    gerar("nivaldo", "survivor1", "stand", RAMPA_NIVALDO, "ferramenta", 1.05)
    gerar("nivaldo", "survivor1", "hold", RAMPA_NIVALDO, "ferramenta", 1.05)
    gerar("celia", "womanGreen", "stand", RAMPA_CELIA, "cruz")
    gerar("celia", "womanGreen", "hold", RAMPA_CELIA, "cruz")
    gerar("zuleica", "hitman1", "stand", None, "radio_fone")
    gerar("zuleica", "hitman1", "hold", None, "radio_fone")
    gerar("tiago", "manBlue", "stand", RAMPA_TIAGO, "faixa")
    gerar("tiago", "manBlue", "hold", RAMPA_TIAGO, "faixa")


if __name__ == "__main__":
    main()
