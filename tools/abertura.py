#!/usr/bin/env python3
"""Desenha a tela de abertura (boot splash) com a versão do jogo.

O Godot mostra essa imagem enquanto carrega, no navegador e no Android. Ela
é um PNG fixo dentro do pacote, então a versão tem de estar desenhada nela:
tools/configurar_build.py chama `desenhar` a cada build. A cor de fundo é a
mesma de application/boot_splash/bg_color no project.godot, para a imagem
emendar com as bordas em qualquer proporção de tela.

Precisa do Pillow (pip install pillow). A fonte é a Nunito (SIL OFL 1.1, em
tools/fontes/, com .gdignore para o Godot não importar).

    python3 tools/abertura.py saida.png 0.1.412 412 dev

A imagem do repositório (sem build, para quem roda pelo editor) sai com
`python3 tools/abertura.py assets/ui/abertura.png 0.1 - local`.
"""

import sys
from pathlib import Path

LARGURA, ALTURA = 1920, 1080
FUNDO = (251, 246, 234)          # Estilo.CREME (fbf6ea)
MARROM_ESCURO = (74, 46, 26)     # Estilo.MARROM_ESCURO
CINZA = (107, 96, 74)            # Estilo.CINZA
VERDE = (63, 138, 36)            # Estilo.VERDE
VERDE_ESCURO = (42, 94, 23)
SOL = (246, 194, 68)             # Estilo.SOL
GRAMA = (191, 227, 160)          # Estilo.GRAMA


def texto_da_versao(versao, build, ambiente):
    """Mesmo texto de VersaoDoJogo.texto() no jogo."""
    if build is None:
        return f"Versão {versao} · local"
    texto = f"Versão {versao} · build {build}"
    if ambiente == "dev":
        texto += " · prévia"
    return texto


FONTES = Path(__file__).resolve().parent / "fontes"


def _fonte(arquivo, tamanho):
    from PIL import ImageFont

    return ImageFont.truetype(str(FONTES / arquivo), tamanho)


def _centralizado(desenho, y, texto, fonte, cor):
    caixa = desenho.textbbox((0, 0), texto, font=fonte)
    x = (LARGURA - (caixa[2] - caixa[0])) / 2 - caixa[0]
    desenho.text((x, y), texto, font=fonte, fill=cor)


def desenhar(saida, versao, build, ambiente):
    try:
        from PIL import Image, ImageDraw
    except ImportError as erro:
        raise SystemExit("ERRO: a tela de abertura precisa do Pillow (pip install pillow).") from erro

    imagem = Image.new("RGB", (LARGURA, ALTURA), FUNDO)
    desenho = ImageDraw.Draw(imagem)
    cx = LARGURA / 2

    # Sol nascendo atrás de um morrinho de grama, com um broto no alto.
    desenho.ellipse((cx - 170, 250, cx + 170, 590), fill=SOL)
    desenho.ellipse((cx - 440, 440, cx + 440, 760), fill=GRAMA)
    desenho.rectangle((cx - 450, 560, cx + 450, 770), fill=FUNDO)
    desenho.line((cx, 450, cx, 370), fill=VERDE_ESCURO, width=14)
    desenho.ellipse((cx - 100, 335, cx - 4, 390), fill=VERDE)
    desenho.ellipse((cx + 4, 315, cx + 100, 370), fill=VERDE)

    _centralizado(desenho, 600, "Colheita Feliz", _fonte("Nunito_800ExtraBold.ttf", 132), MARROM_ESCURO)
    _centralizado(desenho, 790, texto_da_versao(versao, build, ambiente), _fonte("Nunito_700Bold.ttf", 46), CINZA)

    saida = Path(saida)
    saida.parent.mkdir(parents=True, exist_ok=True)
    imagem.save(saida, optimize=True)
    print(f"Tela de abertura: {saida}")


if __name__ == "__main__":
    if len(sys.argv) != 5:
        print("uso: tools/abertura.py <saida.png> <versao> <build ou -> <ambiente>", file=sys.stderr)
        sys.exit(2)
    desenhar(sys.argv[1], sys.argv[2], None if sys.argv[3] == "-" else int(sys.argv[3]), sys.argv[4])
