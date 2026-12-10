#!/usr/bin/env python3
"""Conserta a malha de um GLB sem passar pelo Blender nem pelo Tripo.

Mexe só nos triângulos e nos vértices da malha: textura, material, máscara de
vento (COLOR_0), esqueleto, pesos e animações saem iguais, byte a byte.

O que faz, nesta ordem (as contas usam os vértices soldados pela posição, como
o laboratório de modelos):
  1. tira triângulos degenerados (área zero) e cópias do mesmo triângulo;
  2. tira "abas": poucas faces penduradas numa aresta que já tem duas faces
     (é o que o laboratório mostra em amarelo, aresta com 3+ faces);
  3. tira farelos: pedaços soltos minúsculos que o gerador deixa pelo caminho;
     e onde a malha se embola (3 faces numa aresta, borda que não fecha),
     abre um buraco limpo em volta para a tampa fechar;
  4. fecha furinhos juntando a borda num ponto, e tapa os buracos maiores:
     cada laço de arestas de borda ganha uma tampa. Quando a textura ainda
     tem a pintura do lugar (buraco aberto depois da pintura), a tampa usa
     essa pintura. Senão usa vértices novos, todos com o mesmo UV, tirado da
     borda: sai de uma cor só, a cor mediana em volta do buraco, e não puxa
     pedaços aleatórios da textura. Beirada de folha e boca de casca (tampa
     grande perto do tamanho da peça) ficam como estão;
  5. joga fora os vértices que ficaram sem uso;
  6. com --desvirar, desvira as faces que mostram o avesso para fora. Serve
     para objeto, cenário, celeiro e personagem: neles o jogo não desenha o
     avesso, então cada face dessas é um furo por onde se vê através. Cultura
     não precisa (o shader da planta desenha os dois lados) e nem deve: folha
     de uma camada só encostada em outra peça engana a conta.

Uso:
  python3 tools/modelos/consertar_malha.py ENTRADA.glb [SAIDA.glb]
      [--max-buraco 48] [--farelo 0.03] [--furinho 0.006] [--sem-tampar]
      [--desvirar] [--so-medir] [--json]

Sem SAIDA, grava por cima da entrada. Depende de numpy e Pillow. Depois de
rodar, reimporte o projeto no Godot e confira no laboratório de modelos.
"""

from __future__ import annotations

import argparse
import io
import json
import os
import shutil
import struct
import sys
from collections import Counter, defaultdict

import numpy as np
from PIL import Image

TIPOS = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
COMPONENTES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
SOLDA = 1e5  # 0,01 mm, igual ao laboratório
ABA_MAX_FACES = 12  # aba maior que isto é parede de verdade: fica
ABA_MAX_AREA = 0.001  # ... ou com mais de 0,1% da área do modelo
ABA_MAX_TAMANHO = 0.06  # ... ou mais comprida que 6% da diagonal
# Pedaço com mais arestas de borda que 6% dos triângulos é aberto de
# propósito (folha, casca, pano): as bordas dele não são buraco.
ABERTO = 0.06
# Laço de borda é buraco quando a tampa dele é pequena perto do pedaço onde
# está (até 8% da área). Tampa maior que isso é boca de casca ou a folha inteira.
BURACO_MAX_AREA = 0.08


# --- GLB ---

def ler_glb(caminho: str):
    dados = open(caminho, "rb").read()
    if dados[:4] != b"glTF":
        raise SystemExit(f"{caminho} não é um GLB")
    pos, js, binario = 12, None, b""
    while pos < len(dados):
        tamanho, tipo = struct.unpack_from("<II", dados, pos)
        pos += 8
        if tipo == 0x4E4F534A:
            js = json.loads(dados[pos:pos + tamanho])
        elif tipo == 0x004E4942:
            binario = dados[pos:pos + tamanho]
        pos += tamanho
    return js, binario


def ler_acessor(js, binario, indice):
    a = js["accessors"][indice]
    bv = js["bufferViews"][a["bufferView"]]
    tipo = np.dtype(TIPOS[a["componentType"]])
    n = COMPONENTES[a["type"]]
    inicio = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    passo = bv.get("byteStride", 0)
    if passo and passo != tipo.itemsize * n:
        return np.ndarray((a["count"], n), tipo, binario, inicio, (passo, tipo.itemsize)).copy()
    return np.frombuffer(binario, tipo, a["count"] * n, inicio).reshape(a["count"], n).copy()


def escrever_glb(js, vistas: list[bytes], caminho: str) -> None:
    """Remonta o BIN com as vistas na ordem, alinhadas em 4 bytes."""
    binario = bytearray()
    for i, conteudo in enumerate(vistas):
        while len(binario) % 4:
            binario.append(0)
        js["bufferViews"][i]["byteOffset"] = len(binario)
        js["bufferViews"][i]["byteLength"] = len(conteudo)
        binario += conteudo
    while len(binario) % 4:
        binario.append(0)
    js["buffers"] = [{"byteLength": len(binario)}]
    texto = json.dumps(js, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    texto += b" " * (-len(texto) % 4)
    total = 12 + 8 + len(texto) + 8 + len(binario)
    with open(caminho, "wb") as saida:
        saida.write(struct.pack("<4sII", b"glTF", 2, total))
        saida.write(struct.pack("<II", len(texto), 0x4E4F534A) + texto)
        saida.write(struct.pack("<II", len(binario), 0x004E4942) + bytes(binario))


def gravar_primitiva(js, vistas: list, primitiva: dict, atributos: dict, faces: np.ndarray) -> None:
    """Troca os vértices e os triângulos de uma primitiva. Cada acessor mexido
    ganha uma vista só dele; o resto do arquivo (textura, material, ossos,
    animações) não é tocado."""
    total = len(atributos["POSITION"])
    for nome, i in list(primitiva["attributes"].items()) + [("_indices", primitiva["indices"])]:
        acessor = js["accessors"][i]
        if nome == "_indices":
            tipo = np.uint16 if total < 65536 else np.uint32
            valores = faces.astype(tipo).ravel()
            acessor["componentType"] = 5123 if tipo == np.uint16 else 5125
            alvo = 34963
        else:
            valores = atributos[nome]
            alvo = 34962
        acessor["count"] = int(len(valores) if nome == "_indices" else valores.shape[0])
        acessor.pop("byteOffset", None)
        if nome == "POSITION":
            acessor["min"] = [float(x) for x in valores.min(0)]
            acessor["max"] = [float(x) for x in valores.max(0)]
        elif "min" in acessor:
            acessor.pop("min")
            acessor.pop("max", None)
        compartilhada = sum(1 for a in js["accessors"] if a.get("bufferView") == acessor["bufferView"]) > 1
        if compartilhada:
            js["bufferViews"].append({"buffer": 0, "byteLength": 0, "target": alvo})
            vistas.append(b"")
            acessor["bufferView"] = len(vistas) - 1
        vista = js["bufferViews"][acessor["bufferView"]]
        vista.pop("byteStride", None)
        vistas[acessor["bufferView"]] = np.ascontiguousarray(valores).tobytes()


def abrir_vistas(caminho: str):
    js, binario = ler_glb(caminho)
    vistas = [binario[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]] for bv in js["bufferViews"]]
    return js, binario, vistas


# --- Topologia ---

def soldar(posicoes: np.ndarray) -> np.ndarray:
    chave = np.round(posicoes.astype(np.float64) * SOLDA).astype(np.int64)
    _, soldado = np.unique(chave, axis=0, return_inverse=True)
    return soldado.ravel()


def arestas_de(faces_soldadas: np.ndarray, vivas: np.ndarray) -> dict:
    """aresta (menor, maior) -> lista de faces vivas que a usam."""
    arestas = defaultdict(list)
    for f in np.flatnonzero(vivas):
        a, b, c = faces_soldadas[f]
        for x, y in ((a, b), (b, c), (c, a)):
            if x != y:
                arestas[(x, y) if x < y else (y, x)].append(f)
    return arestas


def medir(posicoes: np.ndarray, faces: np.ndarray) -> dict:
    soldado = soldar(posicoes)
    fs = soldado[faces]
    vivas = np.ones(len(faces), bool)
    arestas = arestas_de(fs, vivas)
    area = areas(posicoes, faces)
    degenerados = int(((fs[:, 0] == fs[:, 1]) | (fs[:, 1] == fs[:, 2]) | (fs[:, 0] == fs[:, 2]) | (area < 5e-13)).sum())
    pedacos = componentes(fs, vivas)
    return {
        "triangulos": len(faces),
        "vertices": len(posicoes),
        "borda": sum(1 for v in arestas.values() if len(v) == 1),
        "nao_manifold": sum(1 for v in arestas.values() if len(v) > 2),
        "degenerados": degenerados,
        "pedacos": len(set(pedacos[vivas].tolist())),
    }


def areas(posicoes: np.ndarray, faces: np.ndarray) -> np.ndarray:
    p = posicoes.astype(np.float64)
    return 0.5 * np.linalg.norm(np.cross(p[faces[:, 1]] - p[faces[:, 0]], p[faces[:, 2]] - p[faces[:, 0]]), axis=1)


def componentes(fs: np.ndarray, vivas: np.ndarray) -> np.ndarray:
    """Rótulo do pedaço solto de cada face (ligação pelos vértices soldados)."""
    pai = list(range(int(fs.max()) + 1))

    def achar(x):
        while pai[x] != x:
            pai[x] = pai[pai[x]]
            x = pai[x]
        return x

    for f in np.flatnonzero(vivas):
        a, b, c = fs[f]
        ra, rb = achar(a), achar(b)
        pai[ra] = rb
        rb, rc = achar(b), achar(c)
        pai[rb] = rc
    return np.array([achar(f[0]) for f in fs])


def retalhos(fs: np.ndarray, vivas: np.ndarray, arestas: dict) -> np.ndarray:
    """Rótulo de cada face, ligando só pelas arestas com exatamente 2 faces."""
    pai = list(range(len(fs)))

    def achar(x):
        while pai[x] != x:
            pai[x] = pai[pai[x]]
            x = pai[x]
        return x

    for usos in arestas.values():
        if len(usos) == 2:
            ra, rb = achar(usos[0]), achar(usos[1])
            pai[ra] = rb
    return np.array([achar(f) if vivas[f] else -1 for f in range(len(fs))])


def tirar_degenerados_e_copias(posicoes, faces, fs, vivas) -> dict:
    feito = {"degenerados": 0, "copias": 0}
    area = areas(posicoes, faces)
    ruins = (fs[:, 0] == fs[:, 1]) | (fs[:, 1] == fs[:, 2]) | (fs[:, 0] == fs[:, 2]) | (area < 5e-13)
    feito["degenerados"] = int((ruins & vivas).sum())
    vivas &= ~ruins
    # Cópias: mesmos 3 pontos e mesmo sentido. Fica uma.
    vistos = set()
    for f in np.flatnonzero(vivas):
        a, b, c = (int(x) for x in fs[f])
        menor = min(a, b, c)
        chave = (a, b, c) if a == menor else ((b, c, a) if b == menor else (c, a, b))
        if chave in vistos:
            vivas[f] = False
            feito["copias"] += 1
        else:
            vistos.add(chave)
    # Par de costas uma para a outra (mesmos 3 pontos, sentidos contrários):
    # fica a face que continua a superfície vizinha; se nenhuma continua, é
    # uma aba solta e saem as duas.
    dirigidas = defaultdict(list)
    grupos = defaultdict(list)
    for f in np.flatnonzero(vivas):
        a, b, c = (int(x) for x in fs[f])
        for x, y in ((a, b), (b, c), (c, a)):
            dirigidas[(x, y)].append(f)
        grupos[tuple(sorted((a, b, c)))].append(f)
    for grupo in grupos.values():
        if len(grupo) != 2:
            continue
        notas = []
        for f in grupo:
            a, b, c = (int(x) for x in fs[f])
            notas.append(sum(1 for x, y in ((a, b), (b, c), (c, a)) if any(g not in grupo and vivas[g] for g in dirigidas[(y, x)])))
        if notas[0] == notas[1] and notas[0] > 0:
            continue
        for f, nota in zip(grupo, notas):
            if nota < max(notas) or max(notas) == 0:
                vivas[f] = False
                feito["copias"] += 1
    return feito


def tirar_abas(posicoes, faces, fs, vivas) -> int:
    """Tira retalhos pequenos pendurados em arestas com 3+ faces, enquanto a
    retirada não abrir buraco (a aresta fica com 2 faces ou mais)."""
    tiradas = 0
    area = areas(posicoes, faces)
    area_total = float(area[vivas].sum())
    usados = posicoes[np.unique(faces[vivas])].astype(np.float64)
    diagonal = np.linalg.norm(usados.max(0) - usados.min(0))
    recusados = set()
    for _ in range(200):
        arestas = arestas_de(fs, vivas)
        estranhas = {a: u for a, u in arestas.items() if len(u) > 2}
        if not estranhas:
            break
        rotulo = retalhos(fs, vivas, arestas)
        tamanho = Counter(rotulo[vivas].tolist())
        candidatos = sorted({int(rotulo[f]) for usos in estranhas.values() for f in usos}, key=lambda r: tamanho[r])
        mudou = False
        for r in candidatos:
            if tamanho[r] > ABA_MAX_FACES:
                break
            do_retalho = np.flatnonzero((rotulo == r) & vivas)
            if len(do_retalho) == 0:
                continue
            assinatura = (len(do_retalho), int(do_retalho[0]))
            if assinatura in recusados:
                continue
            pontos = posicoes[faces[do_retalho].ravel()].astype(np.float64)
            if area[do_retalho].sum() > ABA_MAX_AREA * area_total or np.linalg.norm(pontos.max(0) - pontos.min(0)) > ABA_MAX_TAMANHO * diagonal:
                recusados.add(assinatura)
                continue
            conjunto = set(do_retalho.tolist())
            abre_buraco = False
            toca_estranha = False
            for f in do_retalho:
                a, b, c = fs[f]
                for x, y in ((a, b), (b, c), (c, a)):
                    usos = [u for u in arestas[(x, y) if x < y else (y, x)] if vivas[u]]
                    fora = [u for u in usos if u not in conjunto]
                    if len(usos) > 2:
                        toca_estranha = True
                        if len(fora) < 2:
                            abre_buraco = True
                    elif fora:
                        # Aresta normal dividida com outro retalho: não acontece
                        # (retalho é fechado por arestas de 2 faces), mas por via das dúvidas.
                        abre_buraco = True
            if toca_estranha and not abre_buraco:
                vivas[do_retalho] = False
                tiradas += len(do_retalho)
                mudou = True
                break  # refaz as contas
        if not mudou:
            break
    return tiradas


def pedacos_abertos(fs, vivas, arestas=None):
    """Rótulo do pedaço de cada face e o conjunto dos pedaços abertos de propósito."""
    if arestas is None:
        arestas = arestas_de(fs, vivas)
    rotulo = componentes(fs, vivas)
    tris = Counter(rotulo[vivas].tolist())
    borda = Counter(int(rotulo[u[0]]) for u in arestas.values() if len(u) == 1)
    return rotulo, {r for r in tris if borda[r] > ABERTO * tris[r]}


def tirar_farelos(posicoes, faces, fs, vivas, fracao: float) -> int:
    """Pedaço solto cuja caixa é menor que `fracao` da diagonal do modelo."""
    usados = posicoes[np.unique(faces[vivas])].astype(np.float64)
    diagonal = np.linalg.norm(usados.max(0) - usados.min(0))
    rotulo = componentes(fs, vivas)
    tirados = 0
    contagem = Counter(rotulo[vivas].tolist())
    maior = max(contagem.values())
    for r, n in contagem.items():
        if n == maior:
            continue
        do_pedaco = (rotulo == r) & vivas
        pontos = posicoes[faces[do_pedaco].ravel()].astype(np.float64)
        if np.linalg.norm(pontos.max(0) - pontos.min(0)) < fracao * diagonal:
            vivas[do_pedaco] = False
            tirados += 1
    return tirados


# --- Tampar buracos ---

def lacos_de_borda(faces, fs, vivas, arestas=None):
    """Laços de borda, cada um como lista de (soldado, vértice do GLB), no
    sentido contrário ao das faces vizinhas (o sentido certo para a tampa).

    Num vértice onde duas bordas se encontram (laço em 8), segue pela borda do
    mesmo leque de faces, girando em volta do vértice. Devolve também quantos
    laços ficaram de fora por passarem por aresta com 3+ faces, por faces com
    o sentido trocado ou por repetirem um vértice."""
    if arestas is None:
        arestas = arestas_de(fs, vivas)

    def terceiro(f, a, b):
        """Na face f, que tem a aresta dirigida a->b, o vértice que sobra e os
        índices do GLB de a, b e dele."""
        for i in range(3):
            if int(fs[f][i]) == a and int(fs[f][(i + 1) % 3]) == b:
                return int(fs[f][(i + 2) % 3]), int(faces[f][i]), int(faces[f][(i + 1) % 3])
        return None

    bordas = {}  # (a, b) dirigida como na face -> face
    for (x, y), usos in arestas.items():
        if len(usos) == 1:
            f = usos[0]
            if terceiro(f, x, y) is not None:
                bordas[(x, y)] = f
            else:
                bordas[(y, x)] = f
    lacos, complicados = [], []
    visitada = set()
    for inicio, f_inicio in bordas.items():
        if inicio in visitada:
            continue
        laco, ok = [], True
        (a, b), f = inicio, f_inicio
        while True:
            if (a, b) in visitada:
                ok = (a, b) == inicio and len(laco) > 0
                break
            visitada.add((a, b))
            x, glb_a, glb_b = terceiro(f, a, b)
            laco.append((b, glb_b))
            # Gira em volta de `a` até achar a próxima aresta de borda.
            achou = False
            for _ in range(200):
                usos = arestas[(x, a) if x < a else (a, x)]
                if len(usos) == 1:
                    b, a = a, x  # próxima aresta da face: x->a
                    achou = True
                    break
                if len(usos) != 2:
                    break
                g = usos[0] if usos[1] == f else usos[1]
                dado = terceiro(g, a, x)
                if dado is None:
                    break  # sentido trocado
                f, x = g, dado[0]
            if not achou:
                ok = False
                break
            f = bordas.get((a, b))
            if f is None:
                ok = False
                break
        if not ok:
            complicados.append({s for s, _ in laco} | {a, b})
            continue
        # Laço que passa duas vezes pelo mesmo ponto (em 8): separa as voltas.
        pilha, onde = [], {}
        for item in laco:
            if item[0] in onde:
                inicio_da_volta = onde[item[0]]
                volta = pilha[inicio_da_volta:]
                for s, _ in volta:
                    del onde[s]
                del pilha[inicio_da_volta:]
                if len(volta) >= 3:
                    lacos.append(volta)
            onde[item[0]] = len(pilha)
            pilha.append(item)
        if len(pilha) >= 3:
            lacos.append(pilha)
    return lacos, complicados


def abrir_nos(faces, fs, vivas) -> int:
    """Onde a malha se embola (aresta com 3 faces, ou com faces a mais num dos
    sentidos, ou borda que não fecha um laço limpo), tira as faces em volta.
    Fica um buraco limpo, que a tampa fecha depois. Aresta com 4 faces, duas
    em cada sentido, é só duas superfícies se encostando: fica."""
    arestas = arestas_de(fs, vivas)
    problema = set()
    for (x, y), usos in arestas.items():
        if len(usos) <= 2:
            continue
        a_favor = 0
        for f in usos:
            t = [int(k) for k in fs[f]]
            a_favor += 1 if t[(t.index(x) + 1) % 3] == y else 0
        if not (len(usos) == 4 and a_favor == 2):
            problema.update((x, y))
    _, complicados = lacos_de_borda(faces, fs, vivas, arestas)
    for conjunto in complicados:
        problema.update(conjunto)
    if not problema:
        return 0
    rotulo, abertos = pedacos_abertos(fs, vivas, arestas)
    tirar = np.isin(fs, list(problema)).any(axis=1) & vivas & ~np.isin(rotulo, list(abertos))
    vivas[tirar] = False
    return int(tirar.sum())


def triangular(pontos: np.ndarray) -> list[tuple[int, int, int]]:
    """Triangulação de menor área do polígono (programação dinâmica)."""
    n = len(pontos)
    if n == 3:
        return [(0, 1, 2)]
    custo = [[0.0] * n for _ in range(n)]
    corte = [[-1] * n for _ in range(n)]
    for salto in range(2, n):
        for i in range(n - salto):
            j = i + salto
            melhor, melhor_k = float("inf"), -1
            for k in range(i + 1, j):
                area = 0.5 * np.linalg.norm(np.cross(pontos[k] - pontos[i], pontos[j] - pontos[i]))
                c = custo[i][k] + custo[k][j] + area
                if c < melhor:
                    melhor, melhor_k = c, k
            custo[i][j], corte[i][j] = melhor, melhor_k
    resultado, pilha = [], [(0, n - 1)]
    while pilha:
        i, j = pilha.pop()
        if j - i < 2:
            continue
        k = corte[i][j]
        resultado.append((i, k, j))
        pilha += [(i, k), (k, j)]
    return resultado


def carregar_textura(js, vistas):
    try:
        imagem = js["images"][js["textures"][0].get("source", 0)]
        return np.asarray(Image.open(io.BytesIO(vistas[imagem["bufferView"]])).convert("RGB"), dtype=np.float64)
    except Exception:
        return None


def uv_da_cor_mediana(textura, uvs: np.ndarray) -> np.ndarray:
    """O UV da borda cuja cor fica mais perto da mediana das cores da borda."""
    if textura is None:
        return uvs[0]
    alto, largo = textura.shape[:2]
    x = np.clip((np.mod(uvs[:, 0], 1.0) * largo).astype(int), 0, largo - 1)
    y = np.clip((np.mod(uvs[:, 1], 1.0) * alto).astype(int), 0, alto - 1)
    cores = textura[y, x]
    mediana = np.median(cores, axis=0)
    return uvs[int(np.argmin(np.linalg.norm(cores - mediana, axis=1)))]


def area_da_tampa(pontos: np.ndarray, triangulos) -> float:
    return float(sum(0.5 * np.linalg.norm(np.cross(pontos[k] - pontos[i], pontos[j] - pontos[i])) for i, k, j in triangulos))


def area_por_pedaco(posicoes, faces, vivas, rotulo) -> dict:
    area = areas(posicoes, faces)
    soma = defaultdict(float)
    for f in np.flatnonzero(vivas):
        soma[int(rotulo[f])] += float(area[f])
    return soma


def colar_furinhos(atributos, faces, fs, vivas, limite: float) -> int:
    """Buraco minúsculo (menor que `limite` da diagonal): junta os pontos da
    borda no centro. As faces que achatam saem na rodada seguinte."""
    posicoes = atributos["POSITION"]
    usados = posicoes[np.unique(faces[vivas])].astype(np.float64)
    diagonal = np.linalg.norm(usados.max(0) - usados.min(0))
    soldado = soldar(posicoes)
    arestas = arestas_de(fs, vivas)
    lacos, _ = lacos_de_borda(faces, fs, vivas, arestas)
    rotulo = componentes(fs, vivas)
    area_do_pedaco = area_por_pedaco(posicoes, faces, vivas, rotulo)
    face_do_vertice = {}
    for f in np.flatnonzero(vivas):
        for g in faces[f]:
            face_do_vertice[int(g)] = f
    colados = 0
    for laco in lacos:
        pontos = posicoes[[g for _, g in laco]].astype(np.float64)
        if len(laco) > 40 or area_da_tampa(pontos, triangular(pontos)) > BURACO_MAX_AREA * area_do_pedaco[int(rotulo[face_do_vertice[laco[0][1]]])]:
            continue
        if np.linalg.norm(pontos.max(0) - pontos.min(0)) >= limite * diagonal:
            continue
        do_laco = np.isin(soldado, [s for s, _ in laco])
        posicoes[do_laco] = pontos.mean(0).astype(posicoes.dtype)
        colados += 1
    return colados


def uv_proprio_serve(textura, uvs: np.ndarray, pontos: np.ndarray) -> bool:
    """A tampa pode usar os UVs da própria borda quando a borda inteira está
    num pedaço só da textura (sem costura no meio) e a textura tem pintura
    parecida com a da borda ali dentro. É o caso do buraco aberto depois da
    pintura: a textura do miolo continua lá."""
    if textura is None:
        return False
    n = len(uvs)
    razoes = []
    for i in range(n):
        j = (i + 1) % n
        comprimento = np.linalg.norm(pontos[j] - pontos[i])
        if comprimento > 1e-9:
            razoes.append(np.linalg.norm(uvs[j] - uvs[i]) / comprimento)
    if len(razoes) < 3:
        return False
    mediana = float(np.median(razoes))
    if mediana <= 1e-9 or max(razoes) > 4.0 * mediana or min(razoes) < 0.2 * mediana:
        return False
    alto, largo = textura.shape[:2]

    def cor(uv):
        x = int(np.clip(np.mod(uv[0], 1.0) * largo, 0, largo - 1))
        y = int(np.clip(np.mod(uv[1], 1.0) * alto, 0, alto - 1))
        return textura[y, x]

    da_borda = np.array([cor(uv) for uv in uvs])
    meio = uvs.mean(axis=0)
    for uv in [meio] + [(meio + uv) * 0.5 for uv in uvs]:
        if np.linalg.norm(da_borda - cor(uv), axis=1).min() > 70.0:
            return False
    return True


def tampar_buracos(atributos, faces, fs, vivas, textura, max_arestas: int, relatorio: dict):
    """Devolve as faces novas (índices do GLB) e acrescenta os vértices das tampas."""
    posicoes = atributos["POSITION"].astype(np.float64)
    usados = posicoes[np.unique(faces[vivas])]
    centro_do_modelo = (usados.max(0) + usados.min(0)) * 0.5
    diagonal = np.linalg.norm(usados.max(0) - usados.min(0))
    arestas = arestas_de(fs, vivas)
    rotulo = componentes(fs, vivas)
    area_do_pedaco = area_por_pedaco(atributos["POSITION"], faces, vivas, rotulo)
    face_do_vertice = {}
    for f in np.flatnonzero(vivas):
        for g in faces[f]:
            face_do_vertice[int(g)] = f
    lacos, complicados = lacos_de_borda(faces, fs, vivas, arestas)
    relatorio["lacos_complicados"] = len(complicados)
    novas_faces = []
    novos = {nome: [] for nome in atributos}
    total = len(posicoes)
    for laco in sorted(lacos, key=len, reverse=True):
        glb = [g for _, g in laco]
        soldados = [s for s, _ in laco]
        pontos = posicoes[glb]
        n = len(laco)
        pedaco = int(rotulo[face_do_vertice[glb[0]]])
        triangulos = triangular(pontos) if n <= max(max_arestas, 40) else None
        folha = triangulos is None or area_da_tampa(pontos, triangulos) > BURACO_MAX_AREA * area_do_pedaco[pedaco]
        tamanho = float(np.linalg.norm(pontos.max(0) - pontos.min(0)) / diagonal)
        centro = pontos.mean(0)
        registro = {"arestas": n, "tamanho": round(tamanho, 3), "centro": [round(float(x), 5) for x in centro],
                    "raio": round(float(np.linalg.norm(pontos - centro, axis=1).max()), 5)}
        relatorio["lacos"].append(registro)
        if n > max_arestas or folha:
            registro["acao"] = "deixado: " + ("beirada de peça aberta (folha, casca)" if folha else "abertura grande")
            # Direção de onde olhar: para fora do modelo.
            registro["normal"] = [round(float(x), 4) for x in _unitario(centro - centro_do_modelo)]
            continue
        # A tampa não pode repetir aresta que a malha já tem (viraria aresta
        # com 3 faces) nem ter triângulo achatado: aí vira leque com centro novo.
        ruim = False
        for i, k, j in triangulos:
            if 0.5 * np.linalg.norm(np.cross(pontos[k] - pontos[i], pontos[j] - pontos[i])) < 1e-11:
                ruim = True
            for x, y in ((i, k), (k, j), (j, i)):
                if (y - x) % n in (1, n - 1):
                    continue
                sx, sy = soldados[x], soldados[y]
                if ((sx, sy) if sx < sy else (sy, sx)) in arestas:
                    ruim = True
        uv, uv_do_centro, pintada = None, None, False
        if "TEXCOORD_0" in atributos:
            uvs_da_borda = atributos["TEXCOORD_0"][glb].astype(np.float64)
            pintada = uv_proprio_serve(textura, uvs_da_borda, pontos)
            if pintada:
                uv_do_centro = uvs_da_borda.mean(axis=0)
            else:
                uv = uv_da_cor_mediana(textura, uvs_da_borda)
        base = total
        copiar = list(glb)
        if ruim:
            mais_perto = int(np.argmin(np.linalg.norm(pontos - centro, axis=1)))
            copiar.append(glb[mais_perto])  # o centro herda cor, ossos e pesos do vizinho
            triangulos = [(n, i, (i + 1) % n) for i in range(n)]
        normal_da_tampa = np.zeros(3)
        todos = np.vstack([pontos, centro[None, :]])
        for i, k, j in triangulos:
            normal_da_tampa += np.cross(todos[k] - todos[i], todos[j] - todos[i])
        for indice, g in enumerate(copiar):
            for nome, valores in atributos.items():
                linha = valores[g].copy()
                if nome == "TEXCOORD_0" and uv is not None:
                    linha = uv.astype(valores.dtype)
                if indice == n:
                    if nome == "POSITION":
                        linha = centro.astype(valores.dtype)
                    elif nome == "NORMAL":
                        linha = _unitario(normal_da_tampa).astype(valores.dtype)
                    elif nome == "TEXCOORD_0" and uv_do_centro is not None:
                        linha = uv_do_centro.astype(valores.dtype)
                novos[nome].append(linha)
            total += 1
        for i, k, j in triangulos:
            novas_faces.append((base + i, base + k, base + j))
        registro["acao"] = ("tampa em leque" if ruim else "tampa") + (" com a textura do lugar" if pintada else " de uma cor só")
        registro["normal"] = [round(float(x), 4) for x in _unitario(normal_da_tampa)]
    for nome in atributos:
        if novos[nome]:
            atributos[nome] = np.vstack([atributos[nome], np.array(novos[nome], dtype=atributos[nome].dtype)])
    return np.array(novas_faces, dtype=np.int64).reshape(-1, 3)


def raios_que_batem(origens: np.ndarray, direcoes: np.ndarray, a, b, c) -> np.ndarray:
    """Para cada raio, diz se ele bate em algum triângulo (Möller-Trumbore)."""
    e1, e2 = b - a, c - a
    bate = np.zeros(len(origens), bool)
    for i in range(0, len(origens), 256):
        o = origens[i:i + 256][:, None, :]
        d = direcoes[i:i + 256][:, None, :]
        h = np.cross(d, e2[None])
        det = np.einsum("rtk,tk->rt", h, e1)
        vale = np.abs(det) > 1e-14
        inverso = np.where(vale, 1.0 / np.where(vale, det, 1.0), 0.0)
        s = o - a[None]
        u = inverso * np.einsum("rtk,rtk->rt", s, h)
        q = np.cross(s, e1[None])
        v = inverso * np.einsum("rtk,rtk->rt", np.broadcast_to(d, q.shape), q)
        t = inverso * np.einsum("rtk,tk->rt", q, e2)
        bate[i:i + 256] = (vale & (u >= -1e-9) & (v >= -1e-9) & (u + v <= 1 + 1e-9) & (t > 1e-7)).any(axis=1)
    return bate


def desvirar(posicoes: np.ndarray, faces: np.ndarray) -> np.ndarray:
    """Faces que mostram o avesso para fora: de trás nada as cobre, e pela
    frente dão para dentro da peça. No jogo viram um furo, porque o avesso não
    é desenhado. A correção é inverter a ordem dos vértices. Peça aberta de
    propósito (folha, casca) fica de fora: ali os dois lados aparecem mesmo.
    Devolve as faces viradas (índices)."""
    p = posicoes.astype(np.float64)
    fs = soldar(posicoes)[faces]
    vivas = np.ones(len(faces), bool)
    rotulo, abertos = pedacos_abertos(fs, vivas)
    a, b, c = p[faces[:, 0]], p[faces[:, 1]], p[faces[:, 2]]
    normal = np.cross(b - a, c - a)
    tamanho = np.linalg.norm(normal, axis=1)
    candidatas = np.flatnonzero((tamanho > 1e-14) & ~np.isin(rotulo, list(abertos)))
    if len(candidatas) == 0:
        return candidatas
    normal = normal[candidatas] / tamanho[candidatas][:, None]
    meio = (a[candidatas] + b[candidatas] + c[candidatas]) / 3.0
    folga = float(np.linalg.norm(p.max(0) - p.min(0))) * 1e-5
    avesso_livre = ~raios_que_batem(meio - normal * folga, -normal, a, b, c)
    suspeitas = candidatas[avesso_livre]
    if len(suspeitas) == 0:
        return suspeitas
    frente_coberta = raios_que_batem(meio[avesso_livre] + normal[avesso_livre] * folga, normal[avesso_livre], a, b, c)
    viradas = suspeitas[frente_coberta]
    faces[viradas] = faces[viradas][:, [0, 2, 1]]
    return viradas


def _unitario(v: np.ndarray) -> np.ndarray:
    tamanho = np.linalg.norm(v)
    return v / tamanho if tamanho > 1e-12 else np.array([0.0, 1.0, 0.0])


def _unitarios(v: np.ndarray) -> np.ndarray:
    return v / np.maximum(np.linalg.norm(v, axis=1), 1e-20)[:, None]


# --- Principal ---

def consertar(entrada: str, saida: str, max_buraco: int = 48, farelo: float = 0.03, tampar: bool = True,
              so_medir: bool = False, furinho: float = 0.006, desvirar_faces: bool = False) -> dict:
    js, binario = ler_glb(entrada)
    vistas = [binario[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]] for bv in js["bufferViews"]]
    textura = carregar_textura(js, vistas)
    geral = {"arquivo": entrada, "malhas": []}
    mudou = False
    for malha in js["meshes"]:
        for primitiva in malha["primitives"]:
            if primitiva.get("mode", 4) != 4 or "indices" not in primitiva:
                continue
            atributos = {nome: ler_acessor(js, binario, i) for nome, i in primitiva["attributes"].items()}
            faces = ler_acessor(js, binario, primitiva["indices"]).reshape(-1, 3).astype(np.int64)
            faces_originais = faces.copy()
            antes = medir(atributos["POSITION"], faces)
            relatorio = {"antes": antes, "lacos": [], "lacos_complicados": 0}
            geral["malhas"].append(relatorio)
            if so_medir:
                continue

            posicoes = atributos["POSITION"]
            vivas = np.ones(len(faces), bool)
            for nome in ("degenerados", "copias", "abas", "farelos", "furinhos", "nos"):
                relatorio[nome] = 0
            motivo = np.zeros(len(faces), np.int8)  # 2 aba, 4 nó (para as fotos de perto)

            def contar(funcao, *args, marca=0):
                antes_ = vivas.copy()
                resultado = funcao(*args)
                if marca:
                    motivo[antes_ & ~vivas] = marca
                return resultado

            for rodada in range(8):
                fs = soldar(posicoes)[faces]
                feito = tirar_degenerados_e_copias(posicoes, faces, fs, vivas)
                relatorio["degenerados"] += feito["degenerados"]
                relatorio["copias"] += feito["copias"]
                relatorio["abas"] += contar(tirar_abas, posicoes, faces, fs, vivas, marca=2)
                relatorio["farelos"] += tirar_farelos(posicoes, faces, fs, vivas, farelo)
                # Tirar farelo pode deixar aba nova à mostra.
                relatorio["abas"] += contar(tirar_abas, posicoes, faces, fs, vivas, marca=2)
                if tampar and rodada < 4:
                    abertas = contar(abrir_nos, faces, fs, vivas, marca=4)
                    relatorio["nos"] += abertas
                    if abertas:
                        continue
                colados = colar_furinhos(atributos, faces, fs, vivas, furinho) if tampar else 0
                relatorio["furinhos"] += colados
                if colados == 0:
                    break
            # Onde saíram abas e nós, agrupado por vizinhança, para conferir de perto.
            p64 = atributos["POSITION"].astype(np.float64)
            meio = (p64.max(0) + p64.min(0)) * 0.5
            diagonal = float(np.linalg.norm(p64.max(0) - p64.min(0)))
            relatorio["retiradas"] = []
            for marca, nome in ((2, "aba"), (4, "nó")):
                centros = p64[faces[motivo == marca]].mean(axis=1) if (motivo == marca).any() else np.zeros((0, 3))
                grupos = []
                for c in centros:
                    for g in grupos:
                        if np.linalg.norm(g["soma"] / g["n"] - c) < 0.06 * diagonal:
                            g["soma"] += c
                            g["n"] += 1
                            g["pontos"].append(c)
                            break
                    else:
                        grupos.append({"soma": c.copy(), "n": 1, "pontos": [c]})
                for g in grupos:
                    centro = g["soma"] / g["n"]
                    relatorio["retiradas"].append({
                        "tipo": nome, "faces": g["n"], "centro": [round(float(x), 5) for x in centro],
                        "raio": round(float(max(np.linalg.norm(np.array(g["pontos"]) - centro, axis=1).max(), 0.01 * diagonal)), 5),
                        "normal": [round(float(x), 4) for x in _unitario(centro - meio)],
                    })
            tampas = np.zeros((0, 3), np.int64)
            if tampar:
                tampas = tampar_buracos(atributos, faces, fs, vivas, textura, max_buraco, relatorio)
            faces = np.vstack([faces[vivas], tampas])

            # Joga fora os vértices sem uso e renumera.
            usados = np.unique(faces)
            novo_indice = np.full(len(atributos["POSITION"]), -1, np.int64)
            novo_indice[usados] = np.arange(len(usados))
            faces = novo_indice[faces]
            for nome in atributos:
                atributos[nome] = atributos[nome][usados]
            viradas = desvirar(atributos["POSITION"], faces) if desvirar_faces else np.zeros(0, np.int64)
            relatorio["desviradas"] = int(len(viradas))
            if len(viradas):
                p64 = atributos["POSITION"].astype(np.float64)
                centros = p64[faces[viradas]].mean(axis=1)
                relatorio["retiradas"] += [{
                    "tipo": "face desvirada", "faces": 1, "centro": [round(float(x), 5) for x in centro],
                    "raio": round(0.02 * diagonal, 5), "normal": [round(float(x), 4) for x in _unitario(centro - meio)],
                } for centro in centros[:8]]
            relatorio["depois"] = medir(atributos["POSITION"], faces)

            relatorio["mudou"] = faces.shape != faces_originais.shape or not np.array_equal(faces, faces_originais)
            if relatorio["mudou"]:
                mudou = True
                gravar_primitiva(js, vistas, primitiva, atributos, faces)
    if so_medir:
        return geral
    if mudou:
        escrever_glb(js, vistas, saida)
    elif os.path.abspath(saida) != os.path.abspath(entrada):
        shutil.copyfile(entrada, saida)  # nada a consertar: o arquivo sai idêntico
    return geral


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("entrada")
    parser.add_argument("saida", nargs="?")
    parser.add_argument("--max-buraco", type=int, default=48, help="maior laço de borda (em arestas) que ganha tampa")
    parser.add_argument("--farelo", type=float, default=0.03, help="pedaço solto menor que esta fração do modelo é apagado")
    parser.add_argument("--furinho", type=float, default=0.006, help="buraco menor que esta fração do modelo é fechado juntando a borda")
    parser.add_argument("--sem-tampar", action="store_true")
    parser.add_argument("--desvirar", action="store_true", help="desvira faces que mostram o avesso para fora (objetos, não culturas)")
    parser.add_argument("--so-medir", action="store_true")
    parser.add_argument("--json", action="store_true", help="imprime o relatório em JSON")
    args = parser.parse_args()
    geral = consertar(args.entrada, args.saida or args.entrada, args.max_buraco, args.farelo, not args.sem_tampar, args.so_medir, args.furinho, args.desvirar)
    if args.json:
        print(json.dumps(geral, ensure_ascii=False))
        return
    for r in geral["malhas"]:
        a = r["antes"]
        print(f"{args.entrada}")
        print(f"  antes : {a['triangulos']} tri, {a['borda']} de borda, {a['nao_manifold']} com 3+ faces, {a['degenerados']} degenerados, {a['pedacos']} pedaços")
        if "depois" in r:
            d = r["depois"]
            print(f"  depois: {d['triangulos']} tri, {d['borda']} de borda, {d['nao_manifold']} com 3+ faces, {d['degenerados']} degenerados, {d['pedacos']} pedaços")
            tampas = [(l["arestas"], l["tamanho"]) for l in r["lacos"] if l["acao"].startswith("tampa")]
            deixados = [(l["arestas"], l["tamanho"], l["acao"][9:]) for l in r["lacos"] if l["acao"].startswith("deixado")]
            print(f"  tirou {r['degenerados']} degenerados, {r['copias']} cópias, {r['abas']} faces de aba, {r['farelos']} farelos, {r['nos']} faces emboladas; colou {r['furinhos']} furinhos; {len(tampas)} tampas {tampas}; desvirou {r['desviradas']} faces")
            if deixados or r["lacos_complicados"]:
                print(f"  bordas deixadas: {deixados}; laços complicados: {r['lacos_complicados']}")


if __name__ == "__main__":
    sys.exit(main())
