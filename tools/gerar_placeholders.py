#!/usr/bin/env python3
"""Gera por código os modelos 3D provisórios (placeholders) do jogo.

Cada GLB segue o formato dos modelos do Tripo que o jogo já usa:
  - uma malha, um material `pbrMetallicRoughness` com `baseColorTexture`;
  - uma textura PNG embutida: uma paleta de cores chapadas (blocos de 8x8
    pixels), e os UVs de cada face apontam para o centro do bloco da cor;
  - atributos POSITION, NORMAL (normal por face: visual facetado), TEXCOORD_0
    e COLOR_0 (VEC4 float);
  - eixo Y para cima, base em y = 0, centro em x/z, altura total 1.0.

Nas culturas, COLOR_0 é a máscara de vento de `shaders/planta_toon.gdshader`:
  R = flexibilidade (0 no caule, no chão e no fruto; 1 na ponta da folha)
  G = fase da folha (um valor por folha)
  B = 1 nos frutos, espigas e grãos
Nos objetos, COLOR_0 = (0, 0, 0, 1).

Uso: python3 tools/gerar_placeholders.py
Só biblioteca padrão. Determinístico: a variação vem de um gerador com semente
fixa por modelo. Depois de rodar, reimporte o projeto no Godot.
"""

from __future__ import annotations

import json
import math
import random
import struct
import zlib
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
PASTA_MODELOS = RAIZ / "assets" / "models"

# --- Paleta ---------------------------------------------------------------
# Uma textura só para todos os modelos: grade de 8x8 cores, cada cor num
# bloco de 8x8 pixels (64x64 no total). Blocos grandes evitam que a
# compressão e os mipmaps misturem cores vizinhas.

PALETA = {
    "terra": (122, 78, 46),
    "terra_escura": (94, 58, 34),
    "verde": (92, 184, 58),
    "verde_claro": (150, 214, 82),
    "verde_escuro": (52, 128, 48),
    "verde_batata": (60, 140, 62),
    "verde_arroz": (156, 222, 92),
    "verde_palha": (190, 200, 84),
    "rabanete": (226, 58, 92),
    "rabanete_claro": (244, 112, 138),
    "batata": (214, 166, 104),
    "batata_escura": (184, 134, 80),
    "flor_branca": (250, 246, 255),
    "flor_lilas": (196, 150, 236),
    "miolo": (255, 210, 60),
    "trigo_haste": (216, 168, 70),
    "trigo_espiga": (240, 190, 72),
    "trigo_folha": (204, 176, 82),
    "palha_arroz": (242, 216, 130),
    "pedra": (170, 168, 178),
    "pedra_escura": (134, 132, 146),
    "madeira": (178, 120, 70),
    "madeira_clara": (204, 150, 96),
    "madeira_escura": (128, 84, 48),
    "telhado": (220, 72, 58),
    "telhado_escuro": (178, 56, 48),
    "agua": (74, 168, 224),
    "metal": (144, 156, 168),
    "corda": (214, 184, 128),
    "creme": (255, 242, 208),
    "coral": (255, 128, 106),
    "lanterna": (255, 214, 72),
    "escuro": (60, 46, 44),
    "branco": (250, 246, 236),
    "crista": (228, 58, 58),
    "bico": (245, 166, 35),
    "chapeu": (233, 196, 106),
    "camisa": (74, 128, 208),
    "camisa_clara": (110, 160, 230),
    "calca": (124, 92, 60),
    "saco": (222, 196, 150),
    "tomate": (230, 64, 52),
    "cenoura": (242, 138, 42),
    "alface": (120, 200, 70),
}
NOMES_CORES = list(PALETA)
assert len(NOMES_CORES) <= 64
BLOCO = 8
GRADE = 8


def uv_da_cor(nome: str) -> tuple[float, float]:
    i = NOMES_CORES.index(nome)
    return ((i % GRADE + 0.5) / GRADE, (i // GRADE + 0.5) / GRADE)


def png_da_paleta() -> bytes:
    lado = BLOCO * GRADE
    linhas = bytearray()
    for y in range(lado):
        linhas.append(0)  # filtro "nenhum"
        for x in range(lado):
            i = (y // BLOCO) * GRADE + x // BLOCO
            cor = PALETA[NOMES_CORES[i]] if i < len(NOMES_CORES) else (255, 0, 255)
            linhas.extend(cor)

    def pedaco(tipo: bytes, dados: bytes) -> bytes:
        return struct.pack(">I", len(dados)) + tipo + dados + struct.pack(">I", zlib.crc32(tipo + dados) & 0xFFFFFFFF)

    cabecalho = struct.pack(">IIBBBBB", lado, lado, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + pedaco(b"IHDR", cabecalho) + pedaco(b"IDAT", zlib.compress(bytes(linhas), 9)) + pedaco(b"IEND", b"")


# --- Vetores ----------------------------------------------------------------

def soma(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def esc(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def pv(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def pe(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def comprimento(a):
    return math.sqrt(pe(a, a))


def unit(a):
    c = comprimento(a)
    return (0.0, 1.0, 0.0) if c < 1e-12 else esc(a, 1.0 / c)


def rot_x(a):
    c, s = math.cos(a), math.sin(a)
    return ((1, 0, 0), (0, c, -s), (0, s, c))


def rot_y(a):
    c, s = math.cos(a), math.sin(a)
    return ((c, 0, s), (0, 1, 0), (-s, 0, c))


def rot_z(a):
    c, s = math.cos(a), math.sin(a)
    return ((c, -s, 0), (s, c, 0), (0, 0, 1))


def mat_mul(a, b):
    return tuple(tuple(sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)) for i in range(3))


def aplicar(m, v):
    return (pe(m[0], v), pe(m[1], v), pe(m[2], v))


def base_do_eixo(eixo):
    """Dois vetores perpendiculares ao eixo (unitário)."""
    ref = (1.0, 0.0, 0.0) if abs(eixo[0]) < 0.9 else (0.0, 0.0, 1.0)
    u = unit(pv(eixo, ref))
    v = pv(eixo, u)
    return u, v


def direcao(yaw, elev):
    """Direção com ângulo `yaw` em volta de y (0 = +x) e `elev` acima do horizonte."""
    return (math.cos(elev) * math.cos(yaw), math.sin(elev), math.cos(elev) * math.sin(yaw))


# --- Malha ------------------------------------------------------------------

M_NADA = (0.0, 0.0, 0.0, 1.0)
M_FRUTO = (0.0, 0.0, 1.0, 1.0)


class Malha:
    def __init__(self) -> None:
        self.tris = []  # (a, b, c, cor, (ma, mb, mc))

    def tri(self, a, b, c, cor, mascara=M_NADA, para=None):
        """Triângulo. `mascara` é uma máscara ou três (uma por vértice).
        `para`: direção para onde a face deve olhar (acerta a ordem dos vértices)."""
        if len(mascara) == 3 and isinstance(mascara[0], tuple):
            ma, mb, mc = mascara
        else:
            ma = mb = mc = mascara
        n = pv(sub(b, a), sub(c, a))
        if comprimento(n) < 1e-10:
            return
        if para is not None and pe(n, para) < 0:
            b, c, mb, mc = c, b, mc, mb
        self.tris.append((a, b, c, cor, (ma, mb, mc)))

    def quad(self, a, b, c, d, cor, mascara=M_NADA, para=None):
        if len(mascara) == 4 and isinstance(mascara[0], tuple):
            ma, mb, mc, md = mascara
        else:
            ma = mb = mc = md = mascara
        self.tri(a, b, c, cor, (ma, mb, mc), para)
        self.tri(a, c, d, cor, (ma, mc, md), para)

    def fora(self, pontos, centro, cor, mascara=M_NADA, dentro=False):
        """Polígono convexo (leque) virado para longe de `centro`."""
        g =(sum(p[0] for p in pontos) / len(pontos), sum(p[1] for p in pontos) / len(pontos), sum(p[2] for p in pontos) / len(pontos))
        para = sub(g, centro)
        if dentro:
            para = esc(para, -1)
        for i in range(1, len(pontos) - 1):
            self.tri(pontos[0], pontos[i], pontos[i + 1], cor, mascara, para)

    # --- Primitivas ---

    def caixa(self, centro, tamanho, cor, mascara=M_NADA, rot=None, cores=None):
        """Caixa com centro e tamanho (x, y, z); `rot` gira em volta do centro.
        `cores`: dict opcional por face ("cima", "baixo", "x+", "x-", "z+", "z-")."""
        hx, hy, hz = tamanho[0] / 2, tamanho[1] / 2, tamanho[2] / 2

        def p(x, y, z):
            v = (x * hx, y * hy, z * hz)
            if rot is not None:
                v = aplicar(rot, v)
            return soma(centro, v)

        faces = {
            "cima": [p(-1, 1, -1), p(1, 1, -1), p(1, 1, 1), p(-1, 1, 1)],
            "baixo": [p(-1, -1, -1), p(1, -1, -1), p(1, -1, 1), p(-1, -1, 1)],
            "x+": [p(1, -1, -1), p(1, 1, -1), p(1, 1, 1), p(1, -1, 1)],
            "x-": [p(-1, -1, -1), p(-1, 1, -1), p(-1, 1, 1), p(-1, -1, 1)],
            "z+": [p(-1, -1, 1), p(1, -1, 1), p(1, 1, 1), p(-1, 1, 1)],
            "z-": [p(-1, -1, -1), p(1, -1, -1), p(1, 1, -1), p(-1, 1, -1)],
        }
        for nome, pts in faces.items():
            c = (cores or {}).get(nome, cor)
            self.fora(pts, centro, c, mascara)

    def tubo(self, p0, p1, r0, r1, n, cor, mascara0=M_NADA, mascara1=None, tampa0=True, tampa1=True,
             fase=0.0, cores=None, dentro=False):
        """Tronco de cone de `p0` (raio r0) a `p1` (raio r1), com `n` lados."""
        mascara1 = mascara0 if mascara1 is None else mascara1
        eixo = unit(sub(p1, p0))
        u, v = base_do_eixo(eixo)
        anel0, anel1 = [], []
        for i in range(n):
            a = fase + 2 * math.pi * i / n
            d = soma(esc(u, math.cos(a)), esc(v, math.sin(a)))
            anel0.append(soma(p0, esc(d, r0)))
            anel1.append(soma(p1, esc(d, r1)))
        meio = esc(soma(p0, p1), 0.5)
        for i in range(n):
            j = (i + 1) % n
            c = cores[i % len(cores)] if cores else cor
            g = esc(soma(soma(anel0[i], anel0[j]), soma(anel1[i], anel1[j])), 0.25)
            # Normal radial (vale também para o cone).
            radial = sub(g, soma(p0, esc(eixo, pe(sub(g, p0), eixo))))
            if dentro:
                radial = esc(radial, -1)
            self.quad(anel0[i], anel0[j], anel1[j], anel1[i], c, (mascara0, mascara0, mascara1, mascara1), radial)
        if tampa0 and r0 > 0:
            self.fora(anel0, meio, cor, mascara0)
        if tampa1 and r1 > 0:
            self.fora(anel1, meio, cor, mascara1)

    def esfera(self, centro, raios, seg, aneis, cor, mascara=M_NADA, rot=None, cores_aneis=None, fase=0.0):
        """Esfera low-poly (pode ser achatada com `raios` diferentes)."""
        def ponto(i, j):
            th = math.pi * i / aneis
            ph = fase + 2 * math.pi * j / seg
            v = (raios[0] * math.sin(th) * math.cos(ph), raios[1] * math.cos(th), raios[2] * math.sin(th) * math.sin(ph))
            if rot is not None:
                v = aplicar(rot, v)
            return soma(centro, v)

        for i in range(aneis):
            c = cores_aneis[i] if cores_aneis else cor
            for j in range(seg):
                a, b = ponto(i, j), ponto(i, j + 1)
                cc, d = ponto(i + 1, j + 1), ponto(i + 1, j)
                g = esc(soma(soma(a, b), soma(cc, d)), 0.25)
                para = sub(g, centro)
                if i == 0:
                    self.tri(a, cc, d, c, mascara, para)
                elif i == aneis - 1:
                    self.tri(a, b, d, c, mascara, para)
                else:
                    self.quad(a, b, cc, d, c, mascara, para)

    def bipiramide(self, centro, eixo, comp, raio, n, cor, mascara=M_NADA, fase=0.0):
        """Grão: duas pirâmides unidas pela base (losango alongado)."""
        eixo = unit(eixo)
        u, v = base_do_eixo(eixo)
        topo = soma(centro, esc(eixo, comp / 2))
        fundo = soma(centro, esc(eixo, -comp / 2))
        anel = []
        for i in range(n):
            a = fase + 2 * math.pi * i / n
            anel.append(soma(centro, soma(esc(u, raio * math.cos(a)), esc(v, raio * math.sin(a)))))
        for i in range(n):
            j = (i + 1) % n
            self.fora([anel[i], anel[j], topo], centro, cor, mascara)
            self.fora([anel[i], anel[j], fundo], centro, cor, mascara)

    def extrusao(self, perfil, z0, z1, cor, mascara=M_NADA, rot=None, origem=(0, 0, 0), cores=None):
        """Polígono convexo no plano xy, puxado de z0 a z1 (depois gira e move)."""
        def p(x, y, z):
            q = (x, y, z)
            if rot is not None:
                q = aplicar(rot, q)
            return soma(origem, q)

        cx = sum(x for x, _ in perfil) / len(perfil)
        cy = sum(y for _, y in perfil) / len(perfil)
        centro = p(cx, cy, (z0 + z1) / 2)
        frente = [p(x, y, z1) for x, y in perfil]
        tras = [p(x, y, z0) for x, y in perfil]
        cores = cores or {}
        self.fora(frente, centro, cores.get("z+", cor), mascara)
        self.fora(tras, centro, cores.get("z-", cor), mascara)
        n = len(perfil)
        for i in range(n):
            j = (i + 1) % n
            self.fora([tras[i], tras[j], frente[j], frente[i]], centro, cores.get("lados", cor), mascara)

    def folha(self, base, yaw, comp, larg, elev, curva, cor, fase_folha, perfil="oval", segs=5,
              dobra=0.3, r0=0.0, r1=1.0, cor_peciolo=None, corte_peciolo=0.0, b=0.0):
        """Folha ao longo de uma nervura curva: sai de `base` na direção `yaw`
        com inclinação `elev` e vai dobrando para baixo `curva` radianos.
        As bordas ficam um pouco abaixo da nervura (dobra em V invertido).
        R vai de r0 na base a r1 na ponta; G = `fase_folha`."""
        lado = (-math.sin(yaw), 0.0, math.cos(yaw))
        linhas = []
        p = base
        passo = comp / segs
        for i in range(segs + 1):
            t = i / segs
            d = direcao(yaw, elev - curva * t)
            n = unit(pv(lado, d))
            if n[1] < 0:
                n = esc(n, -1)
            w = larg * 0.5 * PERFIS[perfil](t)
            q = (p[0], max(p[1], 0.004), p[2])
            esq = soma(q, soma(esc(lado, w), esc(n, -w * dobra)))
            dir_ = soma(q, soma(esc(lado, -w), esc(n, -w * dobra)))
            esq = (esq[0], max(esq[1], 0.004), esq[2])
            dir_ = (dir_[0], max(dir_[1], 0.004), dir_[2])
            m = (r0 + (r1 - r0) * t, fase_folha, b, 1.0)
            linhas.append((q, esq, dir_, m, n))
            p = soma(p, esc(d, passo))
        for i in range(segs):
            s0, e0, d0, m0, n0 = linhas[i]
            s1, e1, d1, m1, _ = linhas[i + 1]
            t_meio = (i + 0.5) / segs
            c = cor_peciolo if (cor_peciolo and t_meio < corte_peciolo) else cor
            self.quad(s0, e0, e1, s1, c, (m0, m0, m1, m1), n0)
            self.quad(s0, s1, d1, d0, c, (m0, m1, m1, m0), n0)
        return linhas[-1][0]

    def montinho(self, raio=0.22, altura=0.07, n=9, fase=0.0):
        """Montinho de terra (chão: máscara zerada)."""
        self.tubo((0, 0, 0), (0, altura, 0), raio, raio * 0.55, n, "terra", tampa0=False, fase=fase,
                  cores=["terra", "terra_escura", "terra", "terra", "terra_escura"])


def _perfil_oval(t):
    return max(math.sin(math.pi * t), 0.0) ** 0.75


def _perfil_peciolo(t):
    if t < 0.3:
        return 0.14
    return max(0.14 * (1 - (t - 0.3) * 3), max(math.sin(math.pi * (t - 0.3) / 0.7), 0.0) ** 0.7)


def _perfil_lobado(t):
    if t < 0.25:
        return 0.12
    s = (t - 0.25) / 0.75
    return max(0.12 * (1 - s * 4), max(math.sin(math.pi * s ** 0.8), 0.0) ** 0.6 * (0.78 + 0.22 * math.cos(s * 5 * math.pi)))


def _perfil_lamina(t):
    return max(1.0 - t, 0.0) ** 0.75


PERFIS = {"oval": _perfil_oval, "peciolo": _perfil_peciolo, "lobado": _perfil_lobado, "lamina": _perfil_lamina}


# --- GLB --------------------------------------------------------------------

def salvar_glb(malha: Malha, caminho: Path, nome: str, dupla_face: bool) -> int:
    tris = malha.tris
    # Base em y = 0, centro em x/z, altura 1.
    xs = [p[0] for t in tris for p in t[:3]]
    ys = [p[1] for t in tris for p in t[:3]]
    zs = [p[2] for t in tris for p in t[:3]]
    altura = max(ys) - min(ys)
    deslocamento = ((max(xs) + min(xs)) / 2, min(ys), (max(zs) + min(zs)) / 2)
    escala = 1.0 / altura

    pos, nor, uv, cor = bytearray(), bytearray(), bytearray(), bytearray()
    minimo = [1e9] * 3
    maximo = [-1e9] * 3
    for a, b, c, nome_cor, mascaras in tris:
        pts = [esc(sub(p, deslocamento), escala) for p in (a, b, c)]
        n = unit(pv(sub(pts[1], pts[0]), sub(pts[2], pts[0])))
        u, v = uv_da_cor(nome_cor)
        for p, m in zip(pts, mascaras):
            p = tuple(round(x, 6) for x in p)
            for k in range(3):
                minimo[k] = min(minimo[k], p[k])
                maximo[k] = max(maximo[k], p[k])
            pos += struct.pack("<3f", *p)
            nor += struct.pack("<3f", *n)
            uv += struct.pack("<2f", u, v)
            cor += struct.pack("<4f", *m)
    contagem = len(tris) * 3
    indice_tipo = 5123 if contagem < 65536 else 5125
    indices = struct.pack("<%d%s" % (contagem, "H" if indice_tipo == 5123 else "I"), *range(contagem))
    imagem = png_da_paleta()

    buffer = bytearray()
    vistas = []

    def anexar(dados, alvo=None):
        while len(buffer) % 4:
            buffer.append(0)
        vista = {"buffer": 0, "byteOffset": len(buffer), "byteLength": len(dados)}
        if alvo:
            vista["target"] = alvo
        buffer.extend(dados)
        vistas.append(vista)
        return len(vistas) - 1

    v_pos = anexar(pos, 34962)
    v_nor = anexar(nor, 34962)
    v_uv = anexar(uv, 34962)
    v_cor = anexar(cor, 34962)
    v_ind = anexar(indices, 34963)
    v_img = anexar(imagem)
    while len(buffer) % 4:
        buffer.append(0)

    gltf = {
        "asset": {"version": "2.0", "generator": "tools/gerar_placeholders.py"},
        "scene": 0,
        "scenes": [{"name": "Cena", "nodes": [0]}],
        "nodes": [{"mesh": 0, "name": nome}],
        "meshes": [{"name": nome, "primitives": [{
            "attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2, "COLOR_0": 3},
            "indices": 4, "material": 0}]}],
        "materials": [{
            "name": nome + "_material",
            "doubleSided": dupla_face,
            "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.9},
        }],
        "textures": [{"sampler": 0, "source": 0}],
        "images": [{"bufferView": v_img, "mimeType": "image/png", "name": "Cor"}],
        "samplers": [{"magFilter": 9729, "minFilter": 9987}],
        "accessors": [
            {"bufferView": v_pos, "componentType": 5126, "count": contagem, "type": "VEC3", "min": minimo, "max": maximo},
            {"bufferView": v_nor, "componentType": 5126, "count": contagem, "type": "VEC3"},
            {"bufferView": v_uv, "componentType": 5126, "count": contagem, "type": "VEC2"},
            {"bufferView": v_cor, "componentType": 5126, "count": contagem, "type": "VEC4"},
            {"bufferView": v_ind, "componentType": indice_tipo, "count": contagem, "type": "SCALAR"},
        ],
        "bufferViews": vistas,
        "buffers": [{"byteLength": len(buffer)}],
    }
    texto = json.dumps(gltf, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    while len(texto) % 4:
        texto += b" "
    total = 12 + 8 + len(texto) + 8 + len(buffer)
    saida = struct.pack("<4sII", b"glTF", 2, total)
    saida += struct.pack("<I4s", len(texto), b"JSON") + texto
    saida += struct.pack("<I4s", len(buffer), b"BIN\x00") + bytes(buffer)
    caminho.parent.mkdir(parents=True, exist_ok=True)
    caminho.write_bytes(saida)
    return len(tris)


# --- Culturas ---------------------------------------------------------------

def rabanete(fase: str) -> Malha:
    m = Malha()
    rng = random.Random("rabanete" + fase)
    if fase == "broto":
        m.montinho(0.2, 0.07)
        for i, yaw in enumerate([0.3, 0.3 + math.pi]):
            m.folha((0, 0.06, 0), yaw, 0.32, 0.2, math.radians(74), math.radians(75), "verde", 0.2 + 0.5 * i,
                    perfil="peciolo", segs=5, r0=0.05)
        m.folha((0, 0.06, 0), 0.3 + math.pi / 2, 0.22, 0.12, math.radians(75), math.radians(40), "verde_claro", 0.85,
                perfil="peciolo", segs=4, r0=0.05)
        return m
    n = 6
    comp = 0.55 if fase == "jovem" else 0.6
    base_y = 0.05
    if fase == "maduro":
        r = 0.2
        m.tubo((0, 0, 0), (0, 0.05, 0), 0.3, 0.22, 9, "terra", tampa0=False,
               cores=["terra", "terra_escura", "terra", "terra", "terra_escura"])
        m.esfera((0, r * 0.95, 0), (r, r, r), 9, 5, "rabanete", M_FRUTO,
                 cores_aneis=["rabanete_claro", "rabanete", "rabanete", "rabanete", "rabanete"])
        base_y = r * 1.85
    else:
        m.montinho(0.22, 0.06)
        m.tubo((0, 0.04, 0), (0, base_y + 0.03, 0), 0.05, 0.04, 5, "verde_claro")
        base_y += 0.03
    for i in range(n):
        yaw = 2 * math.pi * i / n + rng.uniform(-0.2, 0.2)
        elev = math.radians(rng.uniform(68, 82))
        m.folha((0, base_y, 0), yaw, comp * rng.uniform(0.85, 1.05), 0.24, elev, math.radians(rng.uniform(55, 75)),
                "verde" if i % 2 == 0 else "verde_escuro", (i * 0.37) % 1.0, perfil="lobado", segs=8,
                r0=0.05, cor_peciolo="rabanete_claro" if fase == "maduro" else "verde_claro", corte_peciolo=0.26)
    return m


def batata(fase: str) -> Malha:
    m = Malha()
    rng = random.Random("batata" + fase)
    if fase == "broto":
        m.montinho(0.21, 0.07)
        for i in range(3):
            yaw = 2 * math.pi * i / 3 + 0.4
            m.folha((0, 0.06, 0), yaw, 0.26, 0.18, math.radians(66), math.radians(60), "verde_batata", i / 3,
                    perfil="oval", segs=4, r0=0.05)
        return m
    ramos = 4 if fase == "jovem" else 5
    alto = 0.42 if fase == "jovem" else 0.5
    tam = 0.8 if fase == "jovem" else 1.0
    if fase == "maduro":
        m.tubo((0, 0, 0), (0, 0.05, 0), 0.38, 0.28, 9, "terra", tampa0=False,
               cores=["terra", "terra_escura", "terra", "terra", "terra_escura"])
        for i, ang in enumerate([0.5, 2.6, 4.4]):
            rx = 0.11 + 0.02 * i
            c = (math.cos(ang) * 0.3, 0.085, math.sin(ang) * 0.3)
            m.esfera(c, (rx, 0.085, 0.08), 7, 4, "batata", M_FRUTO, rot=rot_y(ang + 1.2),
                     cores_aneis=["batata", "batata", "batata_escura", "batata_escura"])
    else:
        m.montinho(0.24, 0.06)
    # Folha central para cima, para fechar a moita.
    m.folha((0, 0.05, 0), 0.0, alto * 0.9, 0.24, math.radians(84), math.radians(60), "verde_batata", 0.5,
            perfil="oval", segs=4, r0=0.1)
    pontas = []
    for i in range(ramos):
        yaw = 2 * math.pi * i / ramos + rng.uniform(-0.25, 0.25)
        dist = rng.uniform(0.18, 0.24) * tam
        h = alto * rng.uniform(0.6, 0.85)
        ponta = (math.cos(yaw) * dist, h, math.sin(yaw) * dist)
        pontas.append((ponta, yaw))
        fase_ramo = (i * 0.29) % 1.0
        m.tubo((0, 0.04, 0), ponta, 0.022, 0.014, 3, "verde_escuro", M_NADA, (0.3, fase_ramo, 0, 1), tampa0=False, tampa1=False)
        for k, desvio in enumerate([-0.75, 0.0, 0.75]):
            cor = "verde_batata" if k != 1 else "verde_escuro"
            m.folha(ponta, yaw + desvio, 0.3 * tam, 0.2 * tam, math.radians(25 if k != 1 else 35), math.radians(55), cor,
                    (fase_ramo + 0.1 * k) % 1.0, perfil="oval", segs=4, r0=0.3)
        meio = esc(ponta, 0.5)
        m.folha(meio, yaw + 1.6, 0.22 * tam, 0.15 * tam, math.radians(20), math.radians(40), "verde_batata",
                (fase_ramo + 0.5) % 1.0, perfil="oval", segs=3, r0=0.15)
    if fase == "maduro":
        for i, (ponta, yaw) in enumerate(pontas):
            cor = "flor_branca" if i % 2 == 0 else "flor_lilas"
            centro = soma(ponta, (math.cos(yaw) * 0.02, 0.12, math.sin(yaw) * 0.02))
            fase_flor = (i * 0.29) % 1.0
            mflor = (0.3, fase_flor, 0, 1)
            m.tubo(ponta, centro, 0.008, 0.008, 3, "verde_escuro", (0.3, fase_flor, 0, 1), mflor, tampa0=False, tampa1=False)
            for k in range(5):
                a = 2 * math.pi * k / 5 + i
                p1 = soma(centro, (math.cos(a) * 0.075, 0.015, math.sin(a) * 0.075))
                p2 = soma(centro, (math.cos(a + 0.55) * 0.05, 0.02, math.sin(a + 0.55) * 0.05))
                m.tri(centro, p1, p2, cor, mflor, (0, 1, 0))
            m.bipiramide(soma(centro, (0, 0.015, 0)), (0, 1, 0), 0.04, 0.022, 3, "miolo", mflor)
    return m


def trigo(fase: str) -> Malha:
    m = Malha()
    rng = random.Random("trigo" + fase)
    if fase == "broto":
        m.montinho(0.19, 0.07)
        for i in range(4):
            yaw = 2 * math.pi * i / 4 + 0.3
            m.folha((math.cos(yaw) * 0.02, 0.06, math.sin(yaw) * 0.02), yaw, rng.uniform(0.32, 0.42), 0.07,
                    math.radians(rng.uniform(72, 82)), math.radians(rng.uniform(25, 45)), "verde_claro" if i % 2 else "verde",
                    i * 0.27 % 1.0, perfil="lamina", segs=4, r0=0.05)
        return m
    if fase == "jovem":
        m.montinho(0.17, 0.04)
        for i in range(13):
            yaw = 2 * math.pi * i / 13 + rng.uniform(-0.2, 0.2)
            m.folha((math.cos(yaw) * 0.04, 0.03, math.sin(yaw) * 0.04), yaw, rng.uniform(0.7, 1.0), 0.075,
                    math.radians(rng.uniform(68, 84)), math.radians(rng.uniform(30, 60)),
                    ["verde", "verde_claro", "verde_escuro"][i % 3], (i * 0.31) % 1.0, perfil="lamina", segs=4, r0=0.05)
        return m
    # Maduro: hastes douradas com espiga na ponta e folhas secas na base.
    for i in range(6):
        yaw = 2 * math.pi * i / 6 + rng.uniform(-0.2, 0.2)
        m.folha((math.cos(yaw) * 0.04, 0.02, math.sin(yaw) * 0.04), yaw, rng.uniform(0.35, 0.45), 0.07,
                math.radians(rng.uniform(55, 70)), math.radians(rng.uniform(40, 70)), "trigo_folha", (i * 0.41) % 1.0,
                perfil="lamina", segs=3, r0=0.05)
    hastes = 7
    for i in range(hastes):
        if i == 0:
            pe_haste, yaw, incl = (0, 0, 0), 0.0, 0.0
        else:
            yaw = 2 * math.pi * (i - 1) / (hastes - 1) + rng.uniform(-0.2, 0.2)
            pe_haste = (math.cos(yaw) * 0.05, 0, math.sin(yaw) * 0.05)
            incl = math.radians(rng.uniform(8, 16))
        h = rng.uniform(0.62, 0.72)
        d = direcao(yaw, math.pi / 2 - incl)
        topo = soma(pe_haste, esc(d, h))
        fase_haste = (i * 0.37) % 1.0
        m.tubo(pe_haste, topo, 0.014, 0.011, 3, "trigo_haste", M_NADA, (0.15, fase_haste, 0, 1), tampa0=False, tampa1=False)
        # Espiga: grãos em pares alternados ao longo do eixo.
        eixo = d
        u, _ = base_do_eixo(eixo)
        lado = unit(pv(eixo, (0, 0, 1))) if abs(eixo[2]) < 0.9 else u
        frente = unit(pv(eixo, lado))
        m.tubo(topo, soma(topo, esc(eixo, 0.24)), 0.012, 0.004, 3, "trigo_espiga", M_FRUTO, tampa0=False)
        for k in range(5):
            centro = soma(topo, esc(eixo, 0.03 + k * 0.045))
            escala = 1.0 - k * 0.1
            for s, vet in ((1, lado), (-1, lado), (1, frente), (-1, frente)):
                if (k % 2 == 0) != (vet is lado):
                    continue
                ge = unit(soma(eixo, esc(vet, s * 0.6)))
                m.bipiramide(soma(centro, esc(vet, s * 0.022 * escala)), ge, 0.07 * escala, 0.024 * escala, 3,
                             "trigo_espiga", M_FRUTO)
        # Barbas da espiga.
        ponta = soma(topo, esc(eixo, 0.24))
        m.tri(ponta, soma(ponta, soma(esc(eixo, 0.09), esc(lado, 0.03))), soma(ponta, esc(lado, 0.006)), "trigo_haste", M_FRUTO)
        m.tri(ponta, soma(ponta, soma(esc(eixo, 0.08), esc(lado, -0.03))), soma(ponta, esc(lado, -0.006)), "trigo_haste", M_FRUTO)
    return m


def arroz(fase: str) -> Malha:
    m = Malha()
    rng = random.Random("arroz" + fase)
    if fase == "broto":
        m.montinho(0.19, 0.07)
        for i in range(4):
            yaw = 2 * math.pi * i / 4 + 0.7
            m.folha((0, 0.06, 0), yaw, rng.uniform(0.34, 0.42), 0.065, math.radians(rng.uniform(70, 80)),
                    math.radians(rng.uniform(55, 75)), "verde_arroz" if i % 2 else "verde_claro", i * 0.29 % 1.0,
                    perfil="lamina", segs=4, r0=0.05)
        return m
    folhas = 13 if fase == "jovem" else 10
    cor_folhas = ["verde_arroz", "verde_claro", "verde"] if fase == "jovem" else ["verde_palha", "verde_arroz", "verde_palha"]
    m.montinho(0.14, 0.04)
    for i in range(folhas):
        yaw = 2 * math.pi * i / folhas + rng.uniform(-0.2, 0.2)
        m.folha((math.cos(yaw) * 0.03, 0.03, math.sin(yaw) * 0.03), yaw, rng.uniform(0.8, 1.0), 0.075,
                math.radians(rng.uniform(72, 84)), math.radians(rng.uniform(65, 95) if fase == "jovem" else rng.uniform(80, 110)), cor_folhas[i % 3],
                (i * 0.33) % 1.0, perfil="lamina", segs=5, r0=0.05)
    if fase == "jovem":
        return m
    # Panículas: haste que sobe e verga, com grãos pendurados na metade de fora.
    for i in range(5):
        yaw = 2 * math.pi * i / 5 + 0.3 + rng.uniform(-0.15, 0.15)
        fase_pan = (i * 0.23 + 0.1) % 1.0
        p = (math.cos(yaw) * 0.02, 0.03, math.sin(yaw) * 0.02)
        segs = 6
        comp = rng.uniform(0.95, 1.1)
        elev0, curva = math.radians(84), math.radians(rng.uniform(140, 165))
        pontos = [p]
        for k in range(segs):
            t = k / segs
            d = direcao(yaw, elev0 - curva * t ** 1.6)
            p = soma(p, esc(d, comp / segs))
            pontos.append(p)
        for k in range(segs):
            t0, t1 = k / segs, (k + 1) / segs
            r_a = 0.0 if t0 < 0.5 else 0.12
            m.tubo(pontos[k], pontos[k + 1], 0.012, 0.009, 3, "palha_arroz" if t0 >= 0.5 else "verde_palha",
                   (r_a, fase_pan, 0, 1), (0.0 if t1 < 0.5 else 0.12, fase_pan, 0, 1), tampa0=False, tampa1=False)
            if t0 >= 0.4:
                eixo = unit(sub(pontos[k + 1], pontos[k]))
                lado = (-math.sin(yaw), 0, math.cos(yaw))
                centro = esc(soma(pontos[k], pontos[k + 1]), 0.5)
                for s in (1, -1):
                    pendente = unit(soma(esc(eixo, 0.6), (0, -0.8, 0)))
                    g = soma(centro, soma(esc(lado, s * 0.03), esc(pendente, 0.03)))
                    m.bipiramide(g, soma(pendente, esc(lado, s * 0.3)), 0.075, 0.026, 3, "palha_arroz", M_FRUTO)
    return m


# --- Objetos ----------------------------------------------------------------

def poco() -> Malha:
    m = Malha()
    n = 10
    r_fora, r_dentro, h = 0.42, 0.3, 0.38
    cores = ["pedra", "pedra_escura", "pedra", "pedra", "pedra_escura"]
    # Parede de pedra em duas fiadas, com as pedras desencontradas.
    m.tubo((0, 0, 0), (0, h / 2, 0), r_fora, r_fora, n, "pedra", tampa0=False, tampa1=False, cores=cores)
    m.tubo((0, h / 2, 0), (0, h, 0), r_fora, r_fora, n, "pedra", tampa0=False, tampa1=False, cores=cores[2:] + cores[:2],
           fase=math.pi / n)
    m.tubo((0, 0.2, 0), (0, h, 0), r_dentro, r_dentro, n, "pedra_escura", tampa0=False, tampa1=False, dentro=True)
    for i in range(n):
        a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        pts = [(math.cos(a0) * r_dentro, h, math.sin(a0) * r_dentro), (math.cos(a1) * r_dentro, h, math.sin(a1) * r_dentro),
               (math.cos(a1) * r_fora, h, math.sin(a1) * r_fora), (math.cos(a0) * r_fora, h, math.sin(a0) * r_fora)]
        m.quad(*pts, "pedra" if i % 2 else "pedra_escura", M_NADA, (0, 1, 0))
    agua = [(math.cos(2 * math.pi * i / n) * r_dentro, 0.24, math.sin(2 * math.pi * i / n) * r_dentro) for i in range(n)]
    m.fora(agua, (0, 0, 0), "agua")
    # Postes, rolo com manivela e corda.
    for x in (-0.37, 0.37):
        m.caixa((x, 0.72, 0), (0.08, 0.7, 0.08), "madeira")
    m.tubo((-0.4, 0.86, 0), (0.4, 0.86, 0), 0.045, 0.045, 6, "madeira_escura")
    m.caixa((0.47, 0.86, 0), (0.03, 0.03, 0.14), "madeira_escura")
    m.caixa((0.0, 0.62, 0.0), (0.018, 0.46, 0.018), "corda")
    # Telhadinho de duas águas (cumeeira em x).
    inclinacao = math.radians(32)
    for s in (1, -1):
        m.caixa((0, 1.12, s * 0.16), (0.98, 0.05, 0.38), "telhado", rot=rot_x(s * inclinacao),
                cores={"baixo": "telhado_escuro"})
    m.extrusao([(0, -0.06), (0.25, 0.1), (-0.25, 0.1)], -0.03, 0.03, "madeira", rot=rot_y(math.pi / 2),
               origem=(0.37, 1.02, 0))
    m.extrusao([(0, -0.06), (0.25, 0.1), (-0.25, 0.1)], -0.03, 0.03, "madeira", rot=rot_y(math.pi / 2),
               origem=(-0.37, 1.02, 0))
    # Balde na borda, de frente.
    m.tubo((0.18, h, 0.35), (0.18, h + 0.16, 0.35), 0.075, 0.095, 8, "madeira_clara",
           cores=["madeira_clara", "madeira"], tampa1=False)
    m.esfera((0.18, h + 0.13, 0.35), (0.085, 0.012, 0.085), 8, 2, "agua")
    m.tubo((0.09, h + 0.16, 0.35), (0.27, h + 0.16, 0.35), 0.01, 0.01, 3, "metal")
    return m


def galinheiro() -> Malha:
    m = Malha()
    larg, fundo = 1.5, 1.1
    piso, teto = 0.25, 0.95
    # Pés e corpo da casinha.
    for x in (-0.65, 0.65):
        for z in (-0.55, 0.35):
            m.caixa((x, piso / 2, z), (0.1, piso, 0.1), "madeira_escura")
    m.caixa((0, (piso + teto) / 2, 0 - 0.1), (larg, teto - piso, fundo), "madeira",
            cores={"z+": "madeira_clara"})
    # Ripas verticais nos cantos.
    for x in (-larg / 2, larg / 2):
        for z in (-0.1 - fundo / 2, -0.1 + fundo / 2):
            m.caixa((x, (piso + teto) / 2, z), (0.08, teto - piso + 0.02, 0.08), "madeira_escura")
    # Oitão (triângulo da frente e de trás) e telhado vermelho com cumeeira em z.
    alto = 0.45
    m.extrusao([(-larg / 2, 0), (larg / 2, 0), (0, alto)], -0.1 - fundo / 2, -0.1 + fundo / 2, "madeira",
               origem=(0, teto, 0), cores={"z+": "madeira_clara"})
    ang = math.atan2(alto, larg / 2)
    meia = math.hypot(larg / 2, alto)
    for s in (1, -1):
        cx = s * (larg / 4 + 0.03)
        m.caixa((cx, teto + alto / 2 + 0.05, -0.1), (meia + 0.2, 0.07, fundo + 0.24), "telhado",
                rot=rot_z(-s * ang), cores={"baixo": "telhado_escuro"})
    m.caixa((0, teto + alto + 0.07, -0.1), (0.1, 0.06, fundo + 0.26), "telhado_escuro")
    # Porta virada para +z, janelinha redonda no oitão e rampa com travessas.
    z_frente = -0.1 + fundo / 2
    m.caixa((0, piso + 0.24, z_frente + 0.01), (0.34, 0.42, 0.04), "escuro")
    m.caixa((0, piso + 0.47, z_frente + 0.02), (0.42, 0.05, 0.05), "madeira_escura")
    m.tubo((0, teto + 0.17, z_frente), (0, teto + 0.17, z_frente + 0.02), 0.09, 0.09, 8, "escuro")
    m.caixa((-larg / 2 - 0.01, 0.62, -0.1), (0.03, 0.22, 0.3), "escuro")
    ang_rampa = math.atan2(piso, 0.55)
    comp_rampa = math.hypot(piso, 0.55)
    centro_rampa = (0, piso / 2 + 0.02, z_frente + 0.55 / 2)
    giro = rot_x(ang_rampa)
    m.caixa(centro_rampa, (0.32, 0.04, comp_rampa), "madeira_clara", rot=giro)
    for k in range(4):
        t = (k + 0.5) / 4 - 0.5
        p = soma(centro_rampa, aplicar(giro, (0, 0.03, t * comp_rampa)))
        m.caixa(p, (0.32, 0.025, 0.03), "madeira_escura", rot=giro)
    # Galinha na frente, à direita (montada em escala 1 e aumentada por `k`).
    gx, gz, k = 0.5, 0.55, 1.45

    def g(x, y, z):
        return (gx + x * k, y * k, gz + z * k)

    m.esfera(g(0, 0.15, 0), (0.13 * k, 0.11 * k, 0.16 * k), 8, 5, "branco", rot=rot_y(0.5))
    cab = g(0.06, 0.3, 0.11)
    m.esfera(cab, (0.065 * k, 0.07 * k, 0.065 * k), 6, 4, "branco")
    m.caixa(soma(cab, esc((0, 0.075, 0), k)), (0.025 * k, 0.05 * k, 0.07 * k), "crista", rot=rot_y(0.5))
    m.tubo(soma(cab, esc((0.02, -0.005, 0.05), k)), soma(cab, esc((0.045, -0.015, 0.105), k)), 0.022 * k, 0.0, 4,
           "bico", tampa1=False)
    m.caixa(soma(cab, esc((0.02, -0.055, 0.05), k)), (0.025 * k, 0.04 * k, 0.02 * k), "crista")
    m.tubo(g(-0.07, 0.2, -0.12), g(-0.1, 0.31, -0.18), 0.06 * k, 0.02 * k, 4, "branco")
    for dx in (-0.04, 0.05):
        m.caixa(g(dx, 0.025, 0), (0.02 * k, 0.05 * k, 0.02 * k), "bico")
    return m


def banca() -> Malha:
    m = Malha()
    larg, fundo = 1.9, 0.75
    # Balcão de frente para +z.
    m.caixa((0, 0.3, 0.05), (larg - 0.1, 0.6, 0.6), "madeira", cores={"z+": "madeira_clara"})
    for k in range(3):
        m.caixa((0, 0.12 + k * 0.17, 0.36), (larg - 0.1, 0.03, 0.02), "madeira_escura")
    m.caixa((0, 0.62, 0.06), (larg, 0.05, 0.68), "madeira_escura")
    # Postes: os de trás mais altos, para o toldo cair para a frente.
    for x in (-larg / 2 + 0.06, larg / 2 - 0.06):
        m.caixa((x, 0.68, -0.3), (0.07, 1.36, 0.07), "madeira_escura")
        m.caixa((x, 0.65, 0.05), (0.07, 1.3, 0.07), "madeira_escura")
    # Toldo listrado creme e coral.
    z0, y0, z1, y1 = -0.4, 1.45, 0.08, 1.3
    ang = math.atan2(y0 - y1, z1 - z0)
    comp = math.hypot(z1 - z0, y0 - y1)
    listras = 8
    largura_listra = (larg + 0.1) / listras
    for k in range(listras):
        x = -(larg + 0.1) / 2 + (k + 0.5) * largura_listra
        cor = "coral" if k % 2 == 0 else "creme"
        m.caixa((x, (y0 + y1) / 2, (z0 + z1) / 2), (largura_listra, 0.04, comp), cor, rot=rot_x(ang))
        # Babado em ponta na frente.
        a = (x - largura_listra / 2, y1 - 0.02, z1 + 0.005)
        b = (x + largura_listra / 2, y1 - 0.02, z1 + 0.005)
        c = (x, y1 - 0.14, z1 + 0.005)
        m.tri(a, b, c, cor, M_NADA, (0, 0, 1))
        m.tri(a, b, c, cor, M_NADA, (0, 0, -1))
    # Caixotes com legumes no balcão.
    produtos = [("tomate", "esfera"), ("cenoura", "cone"), ("alface", "esfera"), ("batata", "esfera")]
    for i, (cor, forma) in enumerate(produtos):
        cx = -0.66 + i * 0.44
        cz = 0.2 if i % 2 == 0 else 0.13
        m.caixa((cx, 0.71, cz), (0.36, 0.13, 0.3), "madeira_clara", cores={"z+": "madeira", "x+": "madeira"})
        for j in range(3):
            px = cx + (j - 1) * 0.1
            for zz in (-0.06, 0.06):
                pz = cz + zz
                if forma == "esfera":
                    r = 0.06 if cor != "alface" else 0.075
                    m.esfera((px, 0.79, pz), (r, r * 0.85, r), 6, 3, cor)
                else:
                    m.tubo((px, 0.8, pz - 0.06), (px, 0.8, pz + 0.08), 0.03, 0.0, 4, cor, tampa1=False)
    # Plaquinha de preço.
    m.caixa((0.86, 0.75, 0.37), (0.16, 0.12, 0.025), "creme", rot=rot_x(-0.25))
    return m


def lamparina() -> Malha:
    m = Malha()
    # Pé em cruz, poste e lanterna no alto.
    m.caixa((0, 0.04, 0), (0.42, 0.08, 0.1), "madeira_escura")
    m.caixa((0, 0.04, 0), (0.1, 0.08, 0.42), "madeira_escura")
    m.caixa((0, 0.75, 0), (0.1, 1.4, 0.1), "madeira")
    m.caixa((0, 1.47, 0), (0.2, 0.04, 0.2), "escuro")
    m.caixa((0, 1.6, 0), (0.16, 0.22, 0.16), "lanterna")
    for x in (-0.08, 0.08):
        for z in (-0.08, 0.08):
            m.caixa((x, 1.6, z), (0.025, 0.24, 0.025), "escuro")
    m.tubo((0, 1.71, 0), (0, 1.84, 0), 0.15, 0.0, 4, "escuro", fase=math.pi / 4, tampa1=False)
    m.tubo((0, 1.84, 0), (0, 1.9, 0), 0.02, 0.02, 4, "escuro")
    return m


def banco() -> Malha:
    m = Malha()
    larg = 1.0
    # Assento de três ripas, frente para +z.
    for k, z in enumerate((-0.12, 0.0, 0.12)):
        m.caixa((0, 0.4, z), (larg, 0.045, 0.1), "madeira" if k % 2 == 0 else "madeira_clara")
    # Pés laterais e apoio de braço.
    for x in (-0.42, 0.42):
        m.caixa((x, 0.19, 0.12), (0.07, 0.38, 0.07), "madeira_escura")
        m.caixa((x, 0.4, -0.14), (0.07, 0.8, 0.07), "madeira_escura")
        m.caixa((x, 0.06, -0.01), (0.07, 0.05, 0.3), "madeira_escura")
        m.caixa((x, 0.6, 0.0), (0.08, 0.04, 0.34), "madeira_escura")
        m.caixa((x, 0.5, 0.13), (0.05, 0.2, 0.05), "madeira_escura")
    # Encosto inclinado.
    giro = rot_x(-0.18)
    for k, y in enumerate((0.58, 0.72)):
        m.caixa((0, y, -0.17), (larg, 0.09, 0.04), "madeira_clara" if k == 0 else "madeira", rot=giro)
    return m


def espantalho() -> Malha:
    m = Malha()
    # Estaca e travessa.
    m.caixa((0, 0.55, 0), (0.07, 1.1, 0.07), "madeira_escura")
    m.caixa((0, 0.98, -0.03), (1.0, 0.06, 0.06), "madeira_escura")
    # Camisa xadrez (blocos de duas cores) e calça curta.
    m.caixa((0, 0.92, 0), (0.36, 0.4, 0.22), "camisa", cores={"z+": "camisa_clara", "z-": "camisa_clara"})
    m.caixa((0, 1.0, 0.115), (0.08, 0.08, 0.01), "camisa")
    m.caixa((0.09, 0.86, 0.115), (0.08, 0.08, 0.01), "calca")
    m.caixa((0, 0.66, 0), (0.34, 0.16, 0.2), "calca")
    for x in (-0.09, 0.09):
        m.caixa((x, 0.5, 0), (0.13, 0.2, 0.16), "calca")
        m.tubo((x, 0.42, 0), (x, 0.3, 0), 0.05, 0.075, 5, "chapeu", tampa1=False)
    # Mangas abertas, com palha saindo dos punhos.
    for s in (1, -1):
        m.caixa((s * 0.33, 1.0, 0), (0.32, 0.13, 0.15), "camisa_clara", cores={"cima": "camisa"})
        m.tubo((s * 0.49, 1.0, 0), (s * 0.58, 1.0, 0), 0.05, 0.08, 5, "chapeu", tampa0=False)
    # Cabeça de saco com cara, e chapéu de palha.
    m.tubo((0, 1.12, 0), (0, 1.16, 0), 0.05, 0.05, 6, "corda")
    m.esfera((0, 1.27, 0), (0.15, 0.15, 0.14), 8, 5, "saco")
    for x in (-0.05, 0.05):
        m.caixa((x, 1.3, 0.132), (0.035, 0.035, 0.02), "escuro")
    m.tubo((0, 1.26, 0.13), (0, 1.25, 0.2), 0.025, 0.0, 4, "cenoura", tampa1=False)
    m.caixa((0, 1.2, 0.125), (0.1, 0.015, 0.02), "escuro")
    m.tubo((0, 1.37, -0.02), (0, 1.39, -0.02), 0.24, 0.24, 10, "chapeu")
    m.tubo((0, 1.39, -0.02), (0, 1.52, -0.02), 0.14, 0.1, 8, "chapeu")
    m.tubo((0, 1.4, -0.02), (0, 1.44, -0.02), 0.137, 0.131, 8, "telhado", tampa0=False, tampa1=False)
    return m


# --- Saída ------------------------------------------------------------------

def modelos():
    for cultura, gerador in (("rabanete", rabanete), ("batata", batata), ("trigo", trigo), ("arroz", arroz)):
        for fase, sufixo in (("broto", "_broto"), ("jovem", "_jovem"), ("maduro", "")):
            yield PASTA_MODELOS / cultura / f"{cultura}{sufixo}.glb", (lambda g=gerador, f=fase: g(f)), True
    for nome, gerador in (("poco", poco), ("galinheiro", galinheiro), ("banca", banca), ("lamparina", lamparina),
                          ("banco", banco), ("espantalho", espantalho)):
        yield PASTA_MODELOS / "objetos" / f"{nome}.glb", gerador, False


def main() -> None:
    for caminho, gerador, planta in modelos():
        malha = gerador()
        limite = 600 if planta else 1500
        triangulos = salvar_glb(malha, caminho, caminho.stem, dupla_face=planta)
        aviso = "" if triangulos <= limite else f"  ACIMA DO LIMITE DE {limite}"
        print(f"{caminho.relative_to(RAIZ)}: {triangulos} triângulos{aviso}")


if __name__ == "__main__":
    main()
