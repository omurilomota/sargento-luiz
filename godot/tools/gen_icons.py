"""Ícones próprios 32x32 da UI (medkit, sucata, chave, bateria).

Desenhados por script a partir de formas simples com contorno #2B241C e
paleta da bíblia (docs/ESTILO.md) — mesma linhagem do gen_dog.py: asset
gerado uma vez, commitado, reproduzível. Determinístico (sem aleatório).
Gera também a folha-contato ampliada em godot/tests/icons_sheet.png
(prova visual da rodada, fundo escuro).
Uso (raiz do repo): py -3 godot/tools/gen_icons.py
"""
from pathlib import Path

from PIL import Image, ImageDraw

RAIZ = Path(__file__).resolve().parents[2]
SAIDA = RAIZ / "godot" / "assets" / "sprites" / "ui"
FOLHA = RAIZ / "godot" / "tests" / "icons_sheet.png"

CONTORNO = (0x2B, 0x24, 0x1C, 255)
BRANCO_SUJO = (0xD6, 0xCF, 0xC0, 255)
SOMBRA_CAIXA = (0xB8, 0xAE, 0x96, 255)
PERIGO = (0x8B, 0x40, 0x40, 255)          # cruz vermelha desbotada
CINZA = (0x8C, 0x8C, 0x8C, 255)
CINZA_ESC = (0x66, 0x66, 0x66, 255)
AREIA = (0xC8, 0xB8, 0x90, 255)
MOSTARDA = (0xA0, 0x80, 0x50, 255)         # dourado/mostarda da bíblia
AZUL_PEDRA = (0x60, 0x80, 0x90, 255)
AZUL_CLARO = (0x74, 0x93, 0xA5, 255)

# Sujeira fixa do medkit (determinística, sem RNG): (x, y) dentro da caixa.
SUJEIRA = [(6, 12), (7, 12), (24, 13), (25, 25), (6, 25), (23, 24), (9, 24)]


def _apagar(img: Image.Image, bbox) -> None:
    """Apaga (alfa 0) os pixels da elipse — furo da cabeça da chave."""
    px = img.load()
    x0, y0, x1, y1 = [int(v) for v in bbox]
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    rx, ry = (x1 - x0) / 2, (y1 - y0) / 2
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                px[x, y] = (0, 0, 0, 0)


def medkit() -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Alça
    d.rectangle([11, 5, 20, 10], fill=BRANCO_SUJO, outline=CONTORNO)
    d.rectangle([14, 7, 17, 9], fill=(0, 0, 0, 0))
    # Caixa
    d.rectangle([4, 10, 27, 27], fill=BRANCO_SUJO, outline=CONTORNO)
    d.rectangle([4, 23, 27, 27], fill=SOMBRA_CAIXA)      # base mais escura
    d.rectangle([4, 23, 27, 27], outline=CONTORNO)
    d.line([(4, 14), (27, 14)], fill=SOMBRA_CAIXA, width=1)  # linha da tampa
    # Cruz desbotada no centro
    d.rectangle([14, 16, 17, 25], fill=PERIGO)
    d.rectangle([11, 19, 20, 21], fill=PERIGO)
    for x, y in SUJEIRA:
        d.point((x, y), fill=CINZA_ESC)
    return img


def sucata() -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Engrenagem cinza (esquerda): barras de dentes atrás do corpo + miolo.
    cx, cy = 11, 14
    d.rectangle([cx - 8, cy - 2, cx + 8, cy + 2], fill=CINZA, outline=CONTORNO)
    d.rectangle([cx - 2, cy - 8, cx + 2, cy + 8], fill=CINZA, outline=CONTORNO)
    d.line([(cx - 6, cy - 6), (cx + 6, cy + 6)], fill=CINZA, width=4)
    d.line([(cx + 6, cy - 6), (cx - 6, cy + 6)], fill=CINZA, width=4)
    d.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], fill=CINZA, outline=CONTORNO)
    _apagar(img, (cx - 2, cy - 2, cx + 2, cy + 2))
    d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], outline=CONTORNO)
    # Parafuso vertical (direita): cabeça com fenda, haste com fio e ponta.
    d.ellipse([20, 3, 28, 11], fill=AREIA, outline=CONTORNO)
    d.line([(22, 7), (26, 7)], fill=CONTORNO, width=1)    # fenda da cabeça
    d.rectangle([22, 11, 26, 13], fill=AREIA, outline=CONTORNO)
    d.rectangle([23, 13, 25, 22], fill=AREIA, outline=CONTORNO)
    d.polygon([(23, 22), (25, 22), (24, 25)], fill=AREIA, outline=CONTORNO)
    for trav in (16, 19):
        d.line([(22, trav), (27, trav)], fill=CONTORNO, width=1)
    # Mola estilizada: zigue-zague mostarda grosso (miolo sobrevive à
    # normalização, que escurece só a borda de 1px).
    d.line([(3, 27), (8, 23), (13, 27), (18, 23), (23, 27), (27, 24)],
           fill=MOSTARDA, width=3)
    return img


def chave() -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Cabeça circular vazada (esquerda).
    d.ellipse([3, 10, 15, 22], fill=MOSTARDA, outline=CONTORNO)
    _apagar(img, (6, 12, 12, 20))
    d.ellipse([6, 12, 12, 20], outline=CONTORNO)
    # Haste horizontal com dentes para baixo.
    d.rectangle([14, 14, 28, 18], fill=MOSTARDA, outline=CONTORNO)
    d.rectangle([21, 18, 23, 22], fill=MOSTARDA, outline=CONTORNO)
    d.rectangle([25, 18, 27, 21], fill=MOSTARDA, outline=CONTORNO)
    # Brilho no topo (luz de cima-esquerda da bíblia).
    d.rectangle([4, 10, 14, 12], fill=AREIA)
    return img


def bateria() -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Terminais no topo (arena limpa, sem sinal miúdo ilegível a 32px).
    d.rectangle([8, 5, 13, 10], fill=AREIA, outline=CONTORNO)
    d.rectangle([19, 5, 24, 10], fill=AREIA, outline=CONTORNO)
    # Bloco azul-pedra.
    d.rectangle([5, 10, 26, 27], fill=AZUL_PEDRA, outline=CONTORNO)
    d.rectangle([5, 10, 8, 27], fill=AZUL_CLARO)          # face esquerda clara
    d.rectangle([5, 10, 8, 27], outline=CONTORNO)
    # Faixa mostarda.
    d.rectangle([9, 18, 26, 21], fill=MOSTARDA)
    d.rectangle([9, 18, 26, 21], outline=CONTORNO)
    return img


ICONES = {"medkit": medkit, "sucata": sucata, "chave": chave, "bateria": bateria}


def folha_contato(imagens: list[Image.Image]) -> None:
    escala = 6
    margem = 12
    fundo = (0x1C, 0x1A, 0x17, 255)
    larg = margem * 2 + len(imagens) * 32 * escala + (len(imagens) - 1) * margem
    folha = Image.new("RGBA", (larg, 32 * escala + margem * 2), fundo)
    for i, img in enumerate(imagens):
        amplo = img.resize((32 * escala, 32 * escala), Image.NEAREST)
        folha.alpha_composite(amplo, (margem + i * (32 * escala + margem), margem))
    FOLHA.parent.mkdir(parents=True, exist_ok=True)
    folha.save(FOLHA)


def main() -> None:
    SAIDA.mkdir(parents=True, exist_ok=True)
    imagens = []
    for nome, montar in ICONES.items():
        img = montar()
        caminho = SAIDA / f"{nome}_00.png"
        img.save(caminho)
        imagens.append(img)
        print(f"{nome}_00.png OK: {caminho} ({img.size[0]}x{img.size[1]})")
    folha_contato(imagens)
    print(f"folha-contato OK: {FOLHA}")


if __name__ == "__main__":
    main()
