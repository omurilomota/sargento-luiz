"""Remove entradas [node] duplicadas (mesmo parent+name) dos .tscn.

Os builders packaram instâncias forçando owner dentro delas, então os
arquivos de cena gravaram filhos duas vezes (Body/CollisionShape2D de
prop em duplicidade). O loader do Godot 4.8 avisa "name clashes" ao
abrir a cena no editor; em runtime a dedup por _ready já cuidava.
Aqui a limpeza é no texto: fica a ÚLTIMA ocorrência de cada
(parent, name) — a snapshot que está na árvore (a primeira é o
fantasma fora da árvore, medido no diag da Rodovia).

Uso (raiz do repo):
  py -3 godot/tools/dedup_scenes.py --check   # só conta
  py -3 godot/tools/dedup_scenes.py           # aplica
"""
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
CENAS = RAIZ / "godot" / "scenes"
NODE_RE = re.compile(r'\[node name="([^"]+)"(?: type="[^"]+")?(?: parent="([^"]*)")?', re.M)


def processar(texto: str) -> tuple[str, int]:
    matchs = list(NODE_RE.finditer(texto))
    if not matchs:
        return texto, 0
    vistos: dict[tuple[str, str], int] = {}
    remover: set[int] = set()
    for i, m in enumerate(matchs):
        chave = (m.group(2) or "", m.group(1))
        if chave in vistos:
            remover.add(vistos[chave])  # a anterior é o fantasma
        vistos[chave] = i
        # Snapshot de filho de prop gravado na cena: briga com o filho
        # interno da instância (prop.tscn). O _ready do prop recompõe
        # textura/escala por kind, então a cópia da cena é só ruído.
        pai = m.group(2) or ""
        if re.match(r"Props/Prop_[^/]+(/.*)?$", pai):
            remover.add(i)
    if not remover:
        return texto, 0
    partes: list[str] = []
    cursor = 0
    for i, m in enumerate(matchs):
        fim = matchs[i + 1].start() if i + 1 < len(matchs) else len(texto)
        if i in remover:
            continue
        partes.append(texto[cursor:m.start()])
        partes.append(texto[m.start():fim])
        cursor = fim
    partes.append(texto[cursor:])
    return "".join(partes), len(remover)


def main() -> int:
    checar = "--check" in sys.argv
    total_removidos = 0
    total_arquivos = 0
    for arq in sorted(CENAS.rglob("*.tscn")):
        texto = arq.read_text(encoding="utf-8", errors="ignore")
        novo, removidos = processar(texto)
        if removidos:
            total_arquivos += 1
            total_removidos += removidos
            print(f"{'checaria' if checar else 'limpou'}: {arq.relative_to(RAIZ)} -> -{removidos} nós duplicados")
            if not checar:
                arq.write_text(novo, encoding="utf-8")
    print(f"DEDUP: {total_removidos} nós em {total_arquivos} cenas")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
