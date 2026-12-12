"""Desgaste gerado nos pisos/paredes sob a bíblia (ARTE-02).

Sobre cada piso_*/parede_* de godot/assets/sprites/tiles/: rachaduras
(políneas escuras semeadas pelo nome), manchas de uso (elipses suaves
claras/escuras) e escurecimento de borda. Determinístico por arquivo;
rodar de novo reaplica sobre a base já gasta (preferir rodar uma vez —
a normalização de saturação/contorno continua em normalize_art.py).
Uso (raiz do repo): py -3 godot/tools/gen_floors.py
"""
import hashlib
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

RAIZ = Path(__file__).resolve().parents[2]
TILES = RAIZ / "godot" / "assets" / "sprites" / "tiles"


def desgastar(caminho: Path) -> None:
    img = Image.open(caminho).convert("RGBA")
    w, h = img.size
    rng = random.Random(int.from_bytes(
        hashlib.sha256(caminho.name.encode()).digest()[:4], "little"))
    camada = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(camada)
    # Manchas de uso: elipses suaves claras/escuras.
    for _ in range(rng.randint(8, 14)):
        cx, cy = rng.uniform(0, w), rng.uniform(0, h)
        rx, ry = rng.uniform(8, 26), rng.uniform(6, 18)
        escura = rng.random() < 0.6
        tom = (30, 24, 16) if escura else (210, 190, 150)
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry],
                  fill=tom + (rng.randint(18, 42),))
    camada = camada.filter(ImageFilter.GaussianBlur(3))
    img = Image.alpha_composite(img, camada)
    d = ImageDraw.Draw(img)
    # Rachaduras: passeios aleatórios escuros de 1-2px.
    for _ in range(rng.randint(2, 4)):
        x, y = rng.uniform(4, w - 4), rng.uniform(4, h - 4)
        ang = rng.uniform(0, 6.28)
        for _passo in range(rng.randint(8, 20)):
            ang += rng.uniform(-0.6, 0.6)
            nx = min(max(x + 3 * math.cos(ang), 1), w - 1)
            ny = min(max(y + 3 * math.sin(ang), 1), h - 1)
            d.line([x, y, nx, ny], fill=(28, 22, 15, 200), width=1)
            x, y = nx, ny
    # Borda levemente mais escura (assenta o tile no conjunto).
    px = img.load()
    for x in range(w):
        for y in range(h):
            borda = min(x, y, w - 1 - x, h - 1 - y)
            if borda < 3:
                r, g, b, a = px[x, y]
                f = 0.92
                px[x, y] = (int(r * f), int(g * f), int(b * f), a)
    img.save(caminho)


def main() -> None:
    arquivos = sorted(p for p in TILES.glob("*.png")
                      if p.name.startswith(("piso_", "parede_")))
    for arq in arquivos:
        desgastar(arq)
    print(f"PISOS OK: {len(arquivos)} tiles desgastados sob a bíblia")


if __name__ == "__main__":
    main()
