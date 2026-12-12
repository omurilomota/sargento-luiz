"""Gera os SFX de ação da rodada de assets (.wav em assets/audio/sfx/).

Síntese procedural própria (senos com fase integrada + ruído filtrado), na
linhagem do gen_steps.py: o AudioDirector tenta .ogg e cai pro .wav.
Determinístico: seeds fixas por som. SR 22050, 16-bit mono.
Uso (raiz do repo): py -3 godot/tools/gen_sfx.py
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
    caminho = SAIDA / f"{nome}.wav"
    with wave.open(str(caminho), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, a)) * 32767 * 0.8))
            for a in amostras))
    print(f"{nome}.wav: {len(amostras) / SR:.2f}s")


def suavizar(amostras: list[float], janela: int) -> list[float]:
    saida = []
    soma = 0.0
    for i, a in enumerate(amostras):
        soma += a
        if i >= janela:
            soma -= amostras[i - janela]
        saida.append(soma / min(i + 1, janela))
    return saida


def envelope(t: float, inicio: float, fim: float) -> float:
    """Sobe e desce dentro de [inicio, fim] (ataque/decaimento curtos)."""
    if t < inicio or t > fim:
        return 0.0
    ataque = min(1.0, (t - inicio) / 0.012)
    decaimento = min(1.0, (fim - t) / 0.03)
    return ataque * decaimento


def latido_bala(rng: random.Random) -> list[float]:
    """Dois 'au' curtos: rajada senoidal 700->300 Hz com harmônico + ruído."""
    total = int(SR * 0.35)
    saida = [0.0] * total
    fase = 0.0
    for inicio, fim in [(0.02, 0.14), (0.20, 0.32)]:
        for i in range(total):
            t = i / SR
            env = envelope(t, inicio, fim)
            if env == 0.0:
                continue
            frac = (t - inicio) / (fim - inicio)
            freq = 700 - 400 * frac
            fase += 2 * math.pi * freq / SR
            # Harmônico oitava acima a 35% + resíduo de ruído filtrado.
            saida[i] += env * (math.sin(fase) + 0.35 * math.sin(2 * fase)
                               + 0.18 * rng.uniform(-1, 1))
    return saida


def vasculhar(rng: random.Random) -> list[float]:
    """Ruído filtrado com pausas (papel/pano), 0.5s."""
    total = int(SR * 0.5)
    bruto = suavizar([rng.uniform(-1, 1) for _ in range(total)], 5)
    # (inicio, fim, ganho) das rajadas — silêncio entre elas.
    rajadas = [(0.00, 0.09, 0.9), (0.13, 0.24, 0.65), (0.29, 0.36, 0.8),
               (0.41, 0.50, 0.55)]
    saida = []
    for i in range(total):
        t = i / SR
        ganho = 0.0
        for inicio, fim, g in rajadas:
            ganho += g * envelope(t, inicio, fim)
        saida.append(bruto[i] * ganho)
    return saida


def porta() -> list[float]:
    """Rangido: seno 300->520 Hz com vibrato, 0.35s, volume baixo."""
    total = int(SR * 0.35)
    saida = []
    fase = 0.0
    for i in range(total):
        t = i / SR
        freq = 300 + 220 * (t / 0.35) + 25 * math.sin(2 * math.pi * 22 * t)
        fase += 2 * math.pi * freq / SR
        fade_in = min(1.0, t / 0.05)
        fade_out = min(1.0, (0.35 - t) / 0.08)
        saida.append(0.55 * fade_in * fade_out * math.sin(fase))
    return saida


def barricada(rng: random.Random) -> list[float]:
    """Baque de madeira: seno 140->70 Hz + ruído curto, 0.2s."""
    total = int(SR * 0.2)
    ruido = suavizar([rng.uniform(-1, 1) for _ in range(int(SR * 0.05))], 3)
    saida = []
    fase = 0.0
    for i in range(total):
        t = i / SR
        freq = 140 - 70 * (t / 0.2)
        fase += 2 * math.pi * freq / SR
        baque = math.sin(fase) * math.exp(-t / 0.055)
        clique = ruido[i] if i < len(ruido) else 0.0
        saida.append(baque + 0.45 * clique * math.exp(-t / 0.02))
    return saida


def radio_estatica(rng: random.Random) -> list[float]:
    """Rajada de ruído branco 0.4s com um mergulho (dip) no meio."""
    total = int(SR * 0.4)
    saida = []
    for i in range(total):
        t = i / SR
        # Dip entre 0.16s e 0.24s: ganho cai a 25% e volta.
        if 0.16 <= t <= 0.24:
            ganho = 0.25
        elif 0.12 <= t < 0.16:
            ganho = 1.0 - 0.75 * ((t - 0.12) / 0.04)
        elif 0.24 < t <= 0.28:
            ganho = 0.25 + 0.75 * ((t - 0.24) / 0.04)
        else:
            ganho = 1.0
        fade_out = min(1.0, (0.4 - t) / 0.04)
        saida.append(0.55 * ganho * fade_out * rng.uniform(-1, 1))
    return saida


def main() -> None:
    gravar("latido_bala", latido_bala(random.Random(3101)))
    gravar("vasculhar", vasculhar(random.Random(3102)))
    gravar("porta", porta())
    gravar("barricada", barricada(random.Random(3104)))
    gravar("radio_estatica", radio_estatica(random.Random(3105)))


if __name__ == "__main__":
    main()
