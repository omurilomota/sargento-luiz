"""Mede os tiles piso_*/parede_* do Godot para o portão semIntacto.

Por tile: desvio-padrão da luminância, saturação média HSV, costura
(coluna 0 vs W-1, linha 0 vs H-1 — as bordas que se encontram no wrap),
salto borda->interior (coluna 0 vs 1, linha 0 vs 1), gradiente interno
médio entre vizinhos e nº de cores únicas nas quatro bordas.

O salto borda->interior existe porque a costura sozinha é cega quando as
duas bordas opostas são a mesma moldura constante (hoje: 1px #2B241C do
contorno de godot/tools/normalize_art.py em volta de todo tile) — aí
costura dá 0,00, mas o degrau moldura->interior desenha uma grade a
cada tile repetido. Quem decide o que vira achado é
tools/anti_ia_audit.mjs; aqui só se mede.

Uso (raiz do repo): py -3 tools/intacto_probe.py
Saída: JSON em stdout e em tools/intacto_probe.json.
"""
import json
import statistics
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
ALVO = RAIZ / "godot" / "assets" / "sprites" / "tiles"
SAIDA = RAIZ / "tools" / "intacto_probe.json"


def diff_media(a, b):
    return sum(abs(a[i] - b[i]) for i in range(3)) / 3


def medir(caminho):
    img = Image.open(caminho).convert("RGB")
    w, h = img.size
    px = img.load()
    luminancia = [
        0.299 * px[x, y][0] + 0.587 * px[x, y][1] + 0.114 * px[x, y][2]
        for y in range(h)
        for x in range(w)
    ]
    hsv = img.convert("HSV").load()

    def media_diferenca(pares):
        pares = list(pares)
        return round(sum(diff_media(a, b) for a, b in pares) / len(pares), 2) if pares else 0.0

    gradiente = media_diferenca(
        [(px[x, y], px[x + 1, y]) for y in range(h) for x in range(w - 1)]
        + [(px[x, y], px[x, y + 1]) for y in range(h - 1) for x in range(w)]
    )
    bordas = (
        [px[0, y] for y in range(h)]
        + [px[w - 1, y] for y in range(h)]
        + [px[x, 0] for x in range(w)]
        + [px[x, h - 1] for x in range(w)]
    )
    return {
        "arquivo": caminho.name,
        "caminho": caminho.relative_to(RAIZ).as_posix(),
        "largura": w,
        "altura": h,
        "stddev_luminancia": round(statistics.pstdev(luminancia), 2),
        "luminancia_media": round(sum(luminancia) / len(luminancia), 2),
        "saturacao_media_hsv": round(
            sum(hsv[x, y][1] for y in range(h) for x in range(w)) / (w * h), 2
        ),
        "costura_x": media_diferenca((px[0, y], px[w - 1, y]) for y in range(h)),
        "costura_y": media_diferenca((px[x, 0], px[x, h - 1]) for x in range(w)),
        "salto_borda_x": media_diferenca((px[0, y], px[1, y]) for y in range(h)) if w > 1 else 0.0,
        "salto_borda_y": media_diferenca((px[x, 0], px[x, 1]) for x in range(w)) if h > 1 else 0.0,
        "gradiente_interno": gradiente,
        "cores_borda_unicas": len(set(bordas)),
    }


def main():
    arquivos = sorted(
        p for p in ALVO.glob("*.png") if p.name.startswith(("piso_", "parede_"))
    )
    dados = {
        "fonte": "godot/assets/sprites/tiles/piso_*.png,parede_*.png",
        "quantidade_tiles": len(arquivos),
        "tiles": [medir(p) for p in arquivos],
    }
    texto = json.dumps(dados, ensure_ascii=False, indent=2)
    SAIDA.write_text(texto + "\n", encoding="utf-8")
    print(texto)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
