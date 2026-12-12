"""Gera os 4 sons de passo por material (arquivos .wav em assets/audio/sfx/).

Síntese procedural própria (ruído filtrado + baque senoidal), na linhagem
do genmusic.py do TS: o AudioDirector tenta .ogg e cai pro .wav.
Uso (raiz do repo): py -3 godot/tools/gen_steps.py
"""
import math
import random
import struct
import wave
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
SAIDA = RAIZ / "godot" / "assets" / "audio" / "sfx"
SR = 22050


def gravar(nome: str, amostras: list[float]) -> None:
    SAIDA.mkdir(parents=True, exist_ok=True)
    caminho = SAIDA / f"passo_{nome}.wav"
    with wave.open(str(caminho), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, a)) * 32767 * 0.8))
            for a in amostras))
    print(f"passo_{nome}.wav: {len(amostras) / SR:.2f}s")


def suavizar(amostras: list[float], janela: int) -> list[float]:
    saida = []
    soma = 0.0
    for i, a in enumerate(amostras):
        soma += a
        if i >= janela:
            soma -= amostras[i - janela]
        saida.append(soma / min(i + 1, janela))
    return saida


def ruido(rng: random.Random, dur: float) -> list[float]:
    return [rng.uniform(-1, 1) for _ in range(int(SR * dur))]


def decair(amostras: list[float], tau: float) -> list[float]:
    return [a * math.exp(-i / (SR * tau)) for i, a in enumerate(amostras)]


def main() -> None:
    rng = random.Random(2087)
    # Asfalto: burst seco filtrado, curto.
    gravar("asfalto", decair(suavizar(ruido(rng, 0.09), 4), 0.025))
    # Madeira: baque senoidal descendente + clique inicial.
    baque = []
    for i in range(int(SR * 0.13)):
        t = i / SR
        f = 190 - 110 * (t / 0.13)
        baque.append(math.sin(2 * math.pi * f * t) * math.exp(-t / 0.04))
    clique = ruido(rng, 0.012)
    gravar("madeira", [baque[i] + (clique[i] * 0.6 if i < len(clique) else 0.0)
                       for i in range(len(baque))])
    # Grama: ruído longo e abafado, pico baixo.
    gravar("grama", [a * 0.5 for a in decair(suavizar(ruido(rng, 0.16), 14), 0.06)])
    # Azulejo: clique agudo e curto.
    tilintar = []
    for i in range(int(SR * 0.07)):
        t = i / SR
        tilintar.append(math.sin(2 * math.pi * 2400 * t) * math.exp(-t / 0.012)
                        + rng.uniform(-0.4, 0.4) * math.exp(-t / 0.008))
    gravar("azulejo", tilintar)


if __name__ == "__main__":
    main()
