#!/usr/bin/env python3
"""Gera assets/texturas/ruido.png: quatro ruídos de valor independentes (um por
canal), que se repetem sem emenda. O chão no nível de qualidade baixo e médio
lê esta textura em vez de calcular o ruído em cada pixel (ver
shaders/solo_e_grama.gdshaderinc).

A grade tem CELULAS x CELULAS valores e cada célula ocupa TEXELS texels, com a
mesma curva suave (3t² - 2t³) do ruído calculado no shader.

Uso: python3 tools/gerar_ruido.py
"""
import random
from pathlib import Path

from PIL import Image

CELULAS = 64
TEXELS = 4
LADO = CELULAS * TEXELS
SEMENTE = 20261211


def canal(gerador: random.Random) -> list[float]:
    grade = [[gerador.random() for _ in range(CELULAS)] for _ in range(CELULAS)]
    valores = []
    for y in range(LADO):
        # O centro do texel (x + 0.5) cai na posição x / TEXELS da grade: com
        # o filtro linear, o valor exato da grade fica no meio de dois texels.
        fy = (y + 0.5) / TEXELS - 0.5
        iy = int(fy // 1)
        ty = fy - iy
        ty = ty * ty * (3 - 2 * ty)
        for x in range(LADO):
            fx = (x + 0.5) / TEXELS - 0.5
            ix = int(fx // 1)
            tx = fx - ix
            tx = tx * tx * (3 - 2 * tx)
            a = grade[iy % CELULAS][ix % CELULAS]
            b = grade[iy % CELULAS][(ix + 1) % CELULAS]
            c = grade[(iy + 1) % CELULAS][ix % CELULAS]
            d = grade[(iy + 1) % CELULAS][(ix + 1) % CELULAS]
            valores.append((a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty)
    return valores


def main() -> None:
    gerador = random.Random(SEMENTE)
    canais = [canal(gerador) for _ in range(4)]
    imagem = Image.new("RGBA", (LADO, LADO))
    imagem.putdata([tuple(round(c[i] * 255) for c in canais) for i in range(LADO * LADO)])
    destino = Path(__file__).resolve().parent.parent / "assets" / "texturas" / "ruido.png"
    destino.parent.mkdir(parents=True, exist_ok=True)
    imagem.save(destino)
    print(f"{destino} ({LADO} x {LADO})")


if __name__ == "__main__":
    main()
