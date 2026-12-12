"""Variantes de inimigo + partículas por script (PIL determinístico, sem RNG).

Deriva dos sprites existentes (Kenney CC0 já em assets/) com silhueta
distinguível por escala/esticão/inclinação + acessório de forma simples,
nas cores fechadas de docs/ESTILO.md. Saída 64x64 RGBA:
  enemies/gen/{grunt,runner,spitter,tank,mutante,archer}_00.png
  particles/{explosao_00,gosma_00,faisca_00}.png
e a folha-contato tests/enemies_sheet.png (6 variantes + 4 bases, NEAREST 3x).
Partículas moram NESTE script (não há gen_particles.py irmão): são a
mesma frente, mesma rodada, mesmo arquivo de proveniência.
Rodar normalize_art.py depois (contorno 1px + teto de saturação).
Uso (raiz do repo): py -3 godot/tools/gen_enemies.py
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

RAIZ = Path(__file__).resolve().parents[2]
SPRITES = RAIZ / "godot" / "assets" / "sprites"
SAIDA_EN = SPRITES / "enemies" / "gen"
SAIDA_PA = SPRITES / "particles"
FOLHA = RAIZ / "godot" / "tests" / "enemies_sheet.png"

CONTORNO = (0x2B, 0x24, 0x1C, 255)
MUSGO = (0x7A, 0x9A, 0x6A, 255)
TERRACOTA = (0xB0, 0x70, 0x50, 255)
MOSTARDA = (0xA0, 0x80, 0x50, 255)
AZUL_PEDRA = (0x60, 0x80, 0x90, 255)
PERIGO = (0x8B, 0x40, 0x40, 255)
AREIA = (0xC8, 0xB8, 0x90, 255)
CINZA = (0xCC, 0xCC, 0xCC, 255)
# Verdes-acinzentados da gosma: musgo dessaturado com cinza (derivados da paleta).
GOSMA_CORES = [(0x8B, 0xA0, 0x7A, 255), MUSGO, (0xA0, 0xA8, 0x8C, 255), (0x6A, 0x8A, 0x58, 255)]


def tela_base(caminho: Path, larg: int, alt: int) -> Image.Image:
    """Recorta ao bbox de alfa, redimensiona NEAREST e centra num 64x64."""
    src = Image.open(caminho).convert("RGBA")
    bbox = src.getbbox()
    if bbox is None:
        raise ValueError(f"base sem alfa: {caminho}")
    corpo = src.crop(bbox).resize((larg, alt), Image.NEAREST)
    tela = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    tela.paste(corpo, ((64 - larg) // 2, (64 - alt) // 2), corpo)
    return tela


def inclinar(img: Image.Image, fator: float) -> Image.Image:
    """Desloca cada linha horizontalmente (topo pra um lado): corpo inclinado."""
    saida = Image.new("RGBA", img.size, (0, 0, 0, 0))
    _, h = img.size
    for y in range(h):
        desloc = int(round((h / 2 - y) * fator))
        faixa = img.crop((0, y, img.size[0], y + 1))
        saida.paste(faixa, (desloc, y), faixa)
    return saida


def f_free1() -> Path:
    return SPRITES / "enemies" / "free1_stand.png"


def f(nome: str) -> Path:
    return SPRITES / nome


def grunt() -> Image.Image:
    img = tela_base(f_free1(), 45, 48)
    d = ImageDraw.Draw(img)
    # Ombreiras largas ligadas por uma faixa-yoke: silhueta larga em cima.
    d.rectangle([26, 23, 38, 31], fill=PERIGO, outline=CONTORNO, width=1)
    d.ellipse([7, 21, 29, 33], fill=AZUL_PEDRA, outline=CONTORNO, width=1)
    d.ellipse([35, 21, 57, 33], fill=AZUL_PEDRA, outline=CONTORNO, width=1)
    for cx in (13, 21, 43, 51):  # rebites de mostarda na borda das ombreiras
        d.rectangle([cx, 26, cx + 2, 28], fill=MOSTARDA)
    return img


def runner() -> Image.Image:
    img = tela_base(f_free1(), 52, 44)  # esticado horizontal
    d = ImageDraw.Draw(img)
    # Lenço/bandana esvoaçando pra trás (esquerda), desenhado pré-inclinação.
    d.polygon([(22, 12), (2, 16), (20, 21)], fill=TERRACOTA, outline=CONTORNO)
    d.polygon([(22, 19), (4, 27), (21, 26)], fill=MOSTARDA, outline=CONTORNO)
    return inclinar(img, 0.25)  # topo deslocado: corpo em corrida


def spitter() -> Image.Image:
    img = tela_base(f("enemies/zombie.png"), 37, 48)
    d = ImageDraw.Draw(img)
    # Barriga inchada: elipse larga sobre o torso, sangrando nas laterais.
    d.ellipse([15, 29, 49, 49], fill=MUSGO, outline=CONTORNO, width=1)
    # Boca aberta + bochechas inchadas + fio de gosma.
    d.ellipse([23, 13, 30, 20], fill=MUSGO, outline=CONTORNO, width=1)
    d.ellipse([34, 13, 41, 20], fill=MUSGO, outline=CONTORNO, width=1)
    d.ellipse([27, 14, 37, 24], fill=(0x3C, 0x14, 0x12, 255), outline=CONTORNO, width=1)
    d.ellipse([29, 24, 35, 29], fill=MUSGO)
    return img


def tank() -> Image.Image:
    img = tela_base(f("enemies/robot.png"), 43, 56)  # maior: 56px de altura
    d = ImageDraw.Draw(img)
    # Placas de ombro grandes, peito encouraçado e escapamentos laterais.
    d.rectangle([2, 15, 24, 30], fill=AZUL_PEDRA, outline=CONTORNO, width=1)
    d.rectangle([40, 15, 62, 30], fill=AZUL_PEDRA, outline=CONTORNO, width=1)
    d.rectangle([21, 25, 43, 45], fill=AZUL_PEDRA, outline=CONTORNO, width=1)
    d.rectangle([25, 29, 39, 41], fill=TERRACOTA, outline=CONTORNO, width=1)
    d.rectangle([4, 32, 11, 47], fill=TERRACOTA, outline=CONTORNO, width=1)
    d.rectangle([53, 32, 60, 47], fill=TERRACOTA, outline=CONTORNO, width=1)
    for rx, ry in [(6, 19), (19, 19), (45, 19), (58, 19), (25, 33), (36, 33)]:
        d.rectangle([rx, ry, rx + 2, ry + 2], fill=AREIA)  # rebites
    return img


def mutante() -> Image.Image:
    img = tela_base(f_free1(), 45, 48)
    d = ImageDraw.Draw(img)
    # Corcunda assimétrica num ombro só + tumor no topo da cabeça.
    d.ellipse([42, 11, 55, 21], fill=PERIGO, outline=CONTORNO, width=1)
    d.ellipse([37, 5, 47, 13], fill=TERRACOTA, outline=CONTORNO, width=1)
    # Terceiro braço saindo do torso esquerdo, com garra de 3 dedos.
    d.line([(18, 34), (8, 46)], fill=CONTORNO, width=9)
    d.line([(18, 34), (8, 46)], fill=MUSGO, width=5)
    for ponta in [(2, 53), (7, 55), (12, 53)]:
        d.line([(8, 46), ponta], fill=CONTORNO, width=3)
    return img


def archer() -> Image.Image:
    img = tela_base(f("player/manBlue_stand.png"), 37, 48)
    d = ImageDraw.Draw(img)
    # Aljava nas costas (esquerda) com pontas de flecha pra cima.
    d.rectangle([11, 20, 20, 39], fill=TERRACOTA, outline=CONTORNO, width=1)
    for ax in (13, 16):
        d.line([(ax, 21), (ax, 14)], fill=AREIA, width=2)
    # Arco curvado à direita: limbos em duas passadas (contorno, depois madeira).
    limbo = [(50, 10), (57, 18), (60, 27), (57, 36), (50, 44)]
    d.line(limbo, fill=CONTORNO, width=5, joint="curve")
    d.line(limbo, fill=TERRACOTA, width=3, joint="curve")
    d.line([(50, 10), (50, 44)], fill=AREIA, width=1)  # corda
    # Flecha engatilhada, apontando pra direita.
    d.line([(30, 27), (60, 27)], fill=AREIA, width=2)
    d.polygon([(63, 27), (56, 23), (56, 31)], fill=CONTORNO)
    d.polygon([(34, 27), (28, 22), (30, 27), (28, 32)], fill=PERIGO)  # penas
    return img


def estrela(escala: float = 1.0) -> list[tuple[float, float]]:
    """Estrela radial irregular determinística (raios fixos, sem RNG)."""
    externos = [27, 18, 24, 14, 26, 16, 22, 12, 25, 17, 23, 13, 26, 15]
    internos = [9, 11, 8, 10, 7, 11, 8, 10, 9, 7, 11, 8, 10, 9]
    pts = []
    n = len(externos)
    for i in range(n):
        for frac, raio in ((0.0, externos[i]), (0.5, internos[i])):
            ang = math.tau * (i + frac) / n - math.pi / 2
            r = raio * escala
            pts.append((32 + r * math.cos(ang), 32 + r * math.sin(ang)))
    return pts


def explosao() -> Image.Image:
    img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon(estrela(1.10), fill=CONTORNO)                       # halo
    d.polygon(estrela(1.0), fill=TERRACOTA)                       # laranja desbotado
    d.polygon(estrela(0.62), fill=MOSTARDA)
    d.ellipse([26, 26, 38, 38], fill=AREIA)
    return img


def gosma() -> Image.Image:
    img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    blocos = [  # (x0, y0, x1, y1) — aglomerado irregular de blocos
        (20, 20, 34, 32), (32, 28, 48, 40), (24, 36, 40, 50),
        (38, 18, 50, 28), (16, 32, 26, 44), (30, 14, 40, 22),
    ]
    for i, (x0, y0, x1, y1) in enumerate(blocos):
        d.rectangle([x0 - 2, y0 - 2, x1 + 2, y1 + 2], fill=CONTORNO)
        d.rectangle([x0, y0, x1, y1], fill=GOSMA_CORES[i % len(GOSMA_CORES)])
    return img


def faisca() -> Image.Image:
    img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.line([(12, 52), (52, 12)], fill=AREIA, width=4)             # traço principal
    d.line([(12, 52), (52, 12)], fill=CINZA, width=2)             # núcleo claro
    d.line([(36, 28), (49, 34)], fill=AREIA, width=2)             # bifurcação
    d.line([(30, 34), (40, 43)], fill=AREIA, width=2)
    d.ellipse([49, 9, 56, 16], fill=CINZA)                        # ponta
    return img


def folha_contato(itens: list[tuple[str, Image.Image]]) -> None:
    """Grade NEAREST 3x sobre fundo da bíblia, com etiqueta por célula."""
    cel, rot, escala = 64 * 3, 20, 3
    cols = 5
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
        d.rectangle([cx, cy, cx + cel - 1, cy + cel - 1], outline=(0x2B, 0x24, 0x1C, 255))
        d.text((cx + 4, cy + cel + 3), nome, fill=(0xCC, 0xCC, 0xCC, 255), font=fonte)
    folha.save(FOLHA)
    print(f"FOLHA OK: {FOLHA} ({folha.size[0]}x{folha.size[1]}, {len(itens)} celulas)")


def main() -> None:
    SAIDA_EN.mkdir(parents=True, exist_ok=True)
    SAIDA_PA.mkdir(parents=True, exist_ok=True)
    variantes = {
        "grunt_00": grunt(), "runner_00": runner(), "spitter_00": spitter(),
        "tank_00": tank(), "mutante_00": mutante(), "archer_00": archer(),
    }
    for nome, img in variantes.items():
        img.save(SAIDA_EN / f"{nome}.png")
        print(f"ENEMY OK: enemies/gen/{nome}.png ({img.size[0]}x{img.size[1]})")
    particulas = {"explosao_00": explosao(), "gosma_00": gosma(), "faisca_00": faisca()}
    for nome, img in particulas.items():
        img.save(SAIDA_PA / f"{nome}.png")
        print(f"PART OK: particles/{nome}.png ({img.size[0]}x{img.size[1]})")
    bases = {
        "base_free1": tela_base(f_free1(), 45, 48),
        "base_zombie": tela_base(f("enemies/zombie.png"), 37, 48),
        "base_robot": tela_base(f("enemies/robot.png"), 37, 48),
        "base_manBlue": tela_base(f("player/manBlue_stand.png"), 37, 48),
    }
    itens = list(variantes.items()) + list(bases.items())
    FOLHA.parent.mkdir(parents=True, exist_ok=True)
    folha_contato(itens)


if __name__ == "__main__":
    main()
