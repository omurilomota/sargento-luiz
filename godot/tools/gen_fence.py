"""Cerca da borda da Cidade desenhada por script (CERCA-01).

Atlas 192x64 em assets/sprites/tiles/cerca_00.png: ladrilho
horizontal (0,0), vertical (1,0) girado do horizontal e canto
(2,0) com mourão central. Fundo de terra seca, mourões nas
bordas (costuram entre ladrilhos), dois sarrafos e arame fino
com farpas. Paleta sóbria da bíblia; contorno #2B241C nos
mourões. A camada Cerca (cidade_ruinas.gd#_montar_cerca_borda)
desenha sobre o anel externo no lugar da fachada de prédio —
a colisão continua sendo a da parede embaixo.

Uso (raiz do repo):  py -3 godot/tools/gen_fence.py
"""
import random
from pathlib import Path

from PIL import Image, ImageDraw

RAIZ = Path(__file__).resolve().parents[2]
SAIDA = RAIZ / "godot" / "assets" / "sprites" / "tiles" / "cerca_00.png"

CONTORNO = (43, 36, 28, 255)
TERRA = (118, 102, 80, 255)
POSTE = (96, 78, 56, 255)
POSTE_CLARO = (126, 106, 76, 255)
SARRAFO = (112, 94, 68, 255)
SARRAFO_CLARO = (140, 120, 90, 255)
SOMBRA = (76, 64, 48, 255)
ARAME = (84, 74, 58, 255)


def fundo(rng):
    img = Image.new("RGBA", (64, 64), TERRA)
    d = ImageDraw.Draw(img)
    cores = [(100, 84, 62, 255), (134, 116, 92, 255), (88, 74, 56, 255)]
    for _ in range(240):
        x, y = rng.randrange(64), rng.randrange(64)
        cor = rng.choice(cores)
        tam = rng.choice([1, 2, 2, 3])
        for dx in (-64, 0, 64):
            for dy in (-64, 0, 64):
                d.rectangle([x + dx, y + dy, x + dx + tam - 1, y + dy + tam - 1], fill=cor)
    return img


def ladrilho_horizontal(rng):
    img = fundo(rng)
    d = ImageDraw.Draw(img)
    # Sarrafos horizontais (o anel norte/sul corre assim).
    for y in (22, 37):
        d.rectangle([0, y, 63, y + 5], fill=SARRAFO)
        d.line([(0, y), (63, y)], fill=SARRAFO_CLARO, width=1)
        d.line([(0, y + 6), (63, y + 6)], fill=SOMBRA, width=1)
    # Arame fino entre os sarrafos, tracejado.
    for x in range(0, 64, 6):
        d.line([(x, 32), (x + 3, 32)], fill=ARAME, width=1)
    # Farpas inclinadas acima do sarrafo de cima.
    for x in range(4, 64, 12):
        d.line([(x, 22), (x + 4, 15)], fill=SOMBRA, width=2)
    # Mourões nas bordas: costuram com o ladrilho vizinho.
    for x0 in (0, 56):
        d.rectangle([x0, 0, x0 + 7, 63], fill=POSTE)
        d.rectangle([x0, 0, x0 + 7, 3], fill=POSTE_CLARO)
        borda = x0 + 8 if x0 == 0 else x0 - 1
        d.line([(borda, 0), (borda, 63)], fill=CONTORNO, width=1)
    return img


def ladrilho_canto(rng):
    img = fundo(rng)
    d = ImageDraw.Draw(img)
    # Cruz de sarrafos dos dois sentidos, mourão grande no centro.
    for y in (22, 37):
        d.rectangle([0, y, 63, y + 5], fill=SARRAFO)
    for x in (22, 37):
        d.rectangle([x, 0, x + 5, 63], fill=SARRAFO)
    d.rectangle([24, 24, 39, 39], fill=POSTE, outline=CONTORNO, width=1)
    d.rectangle([24, 24, 39, 28], fill=POSTE_CLARO)
    return img


def main() -> None:
    rng = random.Random(2026)
    horizontal = ladrilho_horizontal(rng)
    vertical = horizontal.rotate(-90, expand=True)
    canto = ladrilho_canto(rng)
    atlas = Image.new("RGBA", (192, 64), (0, 0, 0, 0))
    atlas.paste(horizontal, (0, 0))
    atlas.paste(vertical, (64, 0))
    atlas.paste(canto, (128, 0))
    SAIDA.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(SAIDA)
    print(f"CERCA OK: {SAIDA} (192x64, H/V/canto)")


if __name__ == "__main__":
    main()
