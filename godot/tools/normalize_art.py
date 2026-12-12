"""Normalização de arte pela bíblia (docs/ESTILO.md) — Passo 1 da unificação.

Aplica sobre todo PNG de godot/assets/sprites (exceto particles/):
- teto de saturação 0.55 (HSV), mantendo matiz e valor;
- contorno de 1px em #2B241C nos pixels opacos vizinhos de transparente
  (só em imagens com min. 32px num dos lados — ícone de arma fica de fora).

Variação de piso NÃO entra aqui: multiplicar luminância a cada rodada
acumula deriva. Piso novo/variação é geração pontual (categoria pisos),
não normalização.

Uso (raiz do repo):  py -3 godot/tools/normalize_art.py [--check]
--check só conta quantos mudariam. Idempotente: rodar de novo não suja
(overlay de contorno sobre contorno é o mesmo pixel; saturação idempotente).
"""
import colorsys
import sys
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parents[2]
ALVO = RAIZ / "godot" / "assets" / "sprites"
CONTORNO = (0x2B, 0x24, 0x1C)
TETO_SAT = 0.55


def limitar_saturacao(img: Image.Image) -> Image.Image:
    rgba = img.convert("RGBA")
    px = rgba.load()
    w, h = rgba.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            hh, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if s > TETO_SAT:
                s = TETO_SAT
                nr, ng, nb = [int(c * 255) for c in colorsys.hsv_to_rgb(hh, s, v)]
                px[x, y] = (nr, ng, nb, a)
    return rgba


def desenhar_contorno(img: Image.Image) -> Image.Image:
    w, h = img.size
    if min(w, h) < 10 and max(w, h) < 32:
        return img
    px = img.load()
    saida = img.copy()
    spx = saida.load()
    alfa = [[px[x, y][3] for x in range(w)] for y in range(h)]
    for y in range(h):
        for x in range(w):
            if alfa[y][x] == 0:
                continue
            # Borda da imagem NÃO é vizinha transparente: tile é retângulo
            # cheio e moldurá-lo cria a costura medida pelo semIntacto.
            vizinho_transparente = (
                (y > 0 and alfa[y - 1][x] == 0)
                or (y < h - 1 and alfa[y + 1][x] == 0)
                or (x > 0 and alfa[y][x - 1] == 0)
                or (x < w - 1 and alfa[y][x + 1] == 0)
            )
            if vizinho_transparente:
                a = alfa[y][x]
                spx[x, y] = (CONTORNO[0], CONTORNO[1], CONTORNO[2], a)
    return saida


def normalizar(caminho: Path) -> bool:
    original = Image.open(caminho).convert("RGBA")
    img = limitar_saturacao(original)
    # Tile é retângulo cheio: contorno de silhueta não se aplica (virou moldura).
    if "tiles" not in caminho.parts:
        img = desenhar_contorno(img)
    antes = original.tobytes()
    depois = img.tobytes()
    if antes == depois and original.size == img.size:
        return False
    img.save(caminho)
    return True


def main() -> int:
    checar = "--check" in sys.argv
    arquivos = sorted(p for p in ALVO.rglob("*.png") if "particles" not in p.parts)
    mudaram = 0
    for arq in arquivos:
        img = Image.open(arq).convert("RGBA")
        tmp = limitar_saturacao(img)
        if "tiles" not in arq.parts:
            tmp = desenhar_contorno(tmp)
        mudou = tmp.tobytes() != img.tobytes()
        if mudou:
            mudaram += 1
            if not checar:
                tmp.save(arq)
    print(f"NORMALIZE: {mudaram}/{len(arquivos)} arquivos {'mudariam' if checar else 'normalizados'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
