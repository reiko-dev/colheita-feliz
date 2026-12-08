#!/usr/bin/env python3
"""Desenha a tela de abertura (boot splash) com a versão do jogo.

O Godot mostra essa imagem enquanto carrega, no navegador e no Android. Ela
é um PNG fixo dentro do pacote, então a versão tem de estar desenhada nela:
tools/configurar_build.py chama `desenhar` a cada build.

A arte é tools/abertura/fundo.png (16:9, escolhida pelo Vitor em 08/12/2026,
nome provisório "Coleta Feliz"); a versão vai numa etiqueta na grama, embaixo.
Para trocar a arte, substitua o fundo: a faixa de baixo (~15%) deve ficar
livre. A cor das bordas (application/boot_splash/bg_color no project.godot)
é o verde escuro da grama, para telas que não são 16:9.

Precisa do Pillow (pip install pillow). A fonte é a Nunito (SIL OFL 1.1, em
tools/fontes/). As pastas têm .gdignore para o Godot não importar.

    python3 tools/abertura.py saida.png 0.1.412 412 dev

A imagem do repositório (sem build, para quem roda pelo editor) sai com
`python3 tools/abertura.py assets/ui/abertura.png 0.1 - local`.
"""

import sys
from pathlib import Path

PASTA = Path(__file__).resolve().parent
FUNDO = PASTA / "abertura" / "fundo.png"
FONTE = PASTA / "fontes" / "Nunito_800ExtraBold.ttf"
CREME = (251, 246, 234)
ETIQUETA = (42, 30, 12, 150)


def texto_da_versao(versao, build, ambiente):
    """Mesmo texto de VersaoDoJogo.texto() no jogo."""
    if build is None:
        return f"Versão {versao} · local"
    texto = f"Versão {versao} · build {build}"
    if ambiente == "dev":
        texto += " · prévia"
    return texto


def desenhar(saida, versao, build, ambiente):
    try:
        from PIL import Image, ImageDraw, ImageFont
    except ImportError as erro:
        raise SystemExit("ERRO: a tela de abertura precisa do Pillow (pip install pillow).") from erro

    imagem = Image.open(FUNDO).convert("RGBA")
    largura, altura = imagem.size
    fonte = ImageFont.truetype(str(FONTE), round(altura * 0.034))
    texto = texto_da_versao(versao, build, ambiente)

    camada = Image.new("RGBA", imagem.size, (0, 0, 0, 0))
    desenho = ImageDraw.Draw(camada)
    caixa = desenho.textbbox((0, 0), texto, font=fonte)
    w, h = caixa[2] - caixa[0], caixa[3] - caixa[1]
    folga_x, folga_y = h * 0.9, h * 0.5
    cx, cy = largura / 2, altura * 0.925
    desenho.rounded_rectangle(
        (cx - w / 2 - folga_x, cy - h / 2 - folga_y, cx + w / 2 + folga_x, cy + h / 2 + folga_y),
        radius=h, fill=ETIQUETA)
    desenho.text((cx - w / 2 - caixa[0], cy - h / 2 - caixa[1]), texto, font=fonte, fill=CREME)
    imagem = Image.alpha_composite(imagem, camada).convert("RGB")

    saida = Path(saida)
    saida.parent.mkdir(parents=True, exist_ok=True)
    imagem.save(saida, optimize=True)
    print(f"Tela de abertura: {saida}")


if __name__ == "__main__":
    if len(sys.argv) != 5:
        print("uso: tools/abertura.py <saida.png> <versao> <build ou -> <ambiente>", file=sys.stderr)
        sys.exit(2)
    desenhar(sys.argv[1], sys.argv[2], None if sys.argv[3] == "-" else int(sys.argv[3]), sys.argv[4])
