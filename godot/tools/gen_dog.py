"""Sprite próprio do Bala (cão top-down 64x64, paleta da bíblia de estilo).

Desenhado por script a partir de formas simples (corpo, cabeça, orelhas,
cauda, patas) com contorno #2B241C — na linhagem do gerador do barril e
dos chefes: asset gerado uma vez, commitado, reproduzível.
Substitui o Pardal importado do TS (proveniência não documentada).
Uso (raiz do repo): py -3 godot/tools/gen_dog.py
"""
from pathlib import Path

from PIL import Image, ImageDraw

RAIZ = Path(__file__).resolve().parents[2]
SAIDA = RAIZ / "godot" / "assets" / "sprites" / "enemies" / "bala_00.png"

CONTORNO = (0x2B, 0x24, 0x1C, 255)
PELAGEM = (0x96, 0x71, 0x4C, 255)      # marrom quente (terracota dessaturada)
ESCURA = (0x5F, 0x45, 0x2F, 255)
FOCO = (0xC9, 0xB1, 0x8C, 255)         # focinho claro


def formas(d: ImageDraw.ImageDraw, cor, escala: float = 1.0) -> None:
    cx, cy = 32.0, 32.0

    def el(bbox, **kw):
        d.ellipse([cx + (bbox[0] - cx) * escala, cy + (bbox[1] - cy) * escala,
                   cx + (bbox[2] - cx) * escala, cy + (bbox[3] - cy) * escala], **kw)

    # Cauda (esquerda, levantada).
    d.line([cx - 16 * escala, cy - 2 * escala, cx - 26 * escala, cy - 12 * escala],
           fill=cor, width=max(2, int(4 * escala)))
    # Patas (quatro cantos do tronco).
    for px, py in [(20, 24), (20, 40), (42, 24), (42, 40)]:
        el([px - 4, py - 3, px + 4, py + 3], fill=cor)
    # Tronco.
    el([14, 21, 46, 43], fill=cor)
    # Cabeça (direita, direção do focinho em +x).
    el([40, 20, 60, 44], fill=cor)
    # Orelhas.
    d.polygon([(44, 22), (52, 14), (54, 24)], fill=cor)
    d.polygon([(44, 42), (52, 50), (54, 40)], fill=cor)


def main() -> None:
    img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    formas(d, CONTORNO, 1.12)          # halo de contorno
    formas(d, PELAGEM, 1.0)
    # Focinho claro + nariz.
    d.ellipse([52, 28, 62, 38], fill=FOCO)
    d.ellipse([58, 30, 62, 34], fill=ESCURA)
    # Mancha escura no lombo.
    d.ellipse([24, 25, 36, 33], fill=ESCURA)
    SAIDA.parent.mkdir(parents=True, exist_ok=True)
    img.save(SAIDA)
    print(f"BALA OK: {SAIDA} ({img.size[0]}x{img.size[1]})")


if __name__ == "__main__":
    main()
