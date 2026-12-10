#!/usr/bin/env python3
"""Reduz os triângulos de um GLB até a meta sem rasgar a malha nem borrar a textura.

Não usa o Blender. O Decimate dele junta vértices por cima das costuras de UV
(a pintura de um canto da textura vaza para outro) e recalcula as normais do
modelo inteiro. Aqui a redução só faz um tipo de passo, o mais seguro:

  escolhe um vértice fora de borda e o encosta num vizinho, apagando os dois
  triângulos entre eles. Vértice de costura de UV ou de quina viva só anda ao
  longo da costura, nunca para fora dela. Nenhum vértice novo é criado e
  nenhum vértice que sobra muda de lugar, de normal, de UV, de máscara de
  vento ou de peso de osso.

A ordem dos passos é a do menor estrago: primeiro os vértices que, ao sumir,
menos afastam a superfície de onde ela estava. Um passo é recusado se vira
algum triângulo do avesso, dobra a textura ou deixa a malha com aresta de 3
faces.

Uso:
  python3 tools/modelos/reduzir_malha.py ENTRADA.glb SAIDA.glb ALVO_DE_TRIANGULOS

Depende só de numpy. Textura, material, esqueleto e animações saem iguais.
"""

from __future__ import annotations

import heapq
import os
import shutil
import sys
from collections import Counter

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import consertar_malha as cm  # noqa: E402

VIRADA_MAXIMA = 0.3  # cosseno mínimo entre a face antes e depois do passo


def reduzir_faces(atributos: dict, faces: np.ndarray, alvo: int) -> np.ndarray:
    posicoes = atributos["POSITION"].astype(np.float64)
    uvs = atributos["TEXCOORD_0"].astype(np.float64) if "TEXCOORD_0" in atributos else None
    soldado = cm.soldar(atributos["POSITION"])
    lista = [list(map(int, f)) for f in faces]
    viva = [True] * len(lista)
    do_vertice: dict[int, set] = {}
    for f, face in enumerate(lista):
        for g in face:
            do_vertice.setdefault(int(soldado[g]), set()).add(f)
    vivas = len(lista)
    diagonal = float(np.linalg.norm(posicoes.max(0) - posicoes.min(0)))
    minimo = (diagonal * 1e-6) ** 2

    def normal_de(a, b, c):
        return np.cross(posicoes[b] - posicoes[a], posicoes[c] - posicoes[a])

    def area_uv(a, b, c):
        d1, d2 = uvs[b] - uvs[a], uvs[c] - uvs[a]
        return d1[0] * d2[1] - d1[1] * d2[0]

    def avaliar(u: int):
        """Melhor vizinho para encostar o vértice soldado `u`: (custo, v, troca de índices)."""
        faces_u = do_vertice.get(u)
        if not faces_u or len(faces_u) < 3:
            return None
        vizinhos = Counter()
        # Para cada vizinho, os pares (índice de u, índice do vizinho) nas faces
        # que os ligam. Num ponto de costura ou de quina viva o arquivo tem um
        # vértice por lado, então u pode ter mais de um índice.
        pares: dict[int, list] = {}
        meus = set()
        for f in faces_u:
            face = lista[f]
            meu = next(g for g in face if int(soldado[g]) == u)
            meus.add(meu)
            for g in face:
                k = int(soldado[g])
                if k != u:
                    vizinhos[k] += 1
                    pares.setdefault(k, []).append((meu, g))
        # Leque fechado e único em volta de u: cada vizinho em 2 faces.
        if len(vizinhos) != len(faces_u) or any(n != 2 for n in vizinhos.values()):
            return None
        planos = []
        for f in faces_u:
            a, b, c = lista[f]
            n = normal_de(a, b, c)
            tamanho = float(np.linalg.norm(n))
            if tamanho < 1e-20:
                return None
            planos.append((f, n / tamanho, tamanho * 0.5))
        melhor = None
        aqui = posicoes[next(iter(meus))]
        for v, ligacoes in pares.items():
            # Cada lado de u vai para o vértice de v do mesmo lado. Só vale se a
            # aresta u-v leva junto todos os lados de u: fora de costura (u com
            # um lado só) ou escorregando ao longo dela (u com dois lados, um em
            # cada face da aresta). Senão a costura seria arrastada de lugar.
            troca = {}
            for meu, dele in ligacoes:
                if troca.setdefault(meu, dele) != dele:
                    troca = None
                    break
            if troca is None or set(troca) != meus:
                continue
            alvo_v = ligacoes[0][1]
            # Os vizinhos em comum têm de ser só os 2 das faces que somem.
            em_volta_de_v = {int(soldado[g]) for f in do_vertice[v] for g in lista[f]} - {v}
            if len(em_volta_de_v & set(vizinhos)) != 2:
                continue
            la = posicoes[alvo_v]
            custo, serve = 0.0, True
            for f, n, area in planos:
                face = lista[f]
                if any(int(soldado[g]) == v for g in face):
                    continue  # esta some
                nova = [troca.get(g, g) for g in face]
                n2 = normal_de(*nova)
                tamanho = float(np.linalg.norm(n2))
                if tamanho < minimo or float(n2 @ n) < VIRADA_MAXIMA * tamanho:
                    serve = False
                    break
                if uvs is not None:
                    antes, depois = area_uv(*face), area_uv(*nova)
                    if antes * depois <= 0.0 and abs(antes) > 1e-12:
                        serve = False
                        break
                custo += area * float(n @ (la - aqui)) ** 2
            if not serve:
                continue
            custo += 1e-9 * float(((la - aqui) ** 2).sum())
            if melhor is None or custo < melhor[0]:
                melhor = (custo, v, troca)
        return melhor

    carimbo = Counter()
    fila = []
    for u in list(do_vertice):
        achado = avaliar(u)
        if achado:
            heapq.heappush(fila, (achado[0], u, 0))
    while vivas > alvo and fila:
        custo, u, quando = heapq.heappop(fila)
        if carimbo[u] != quando or u not in do_vertice:
            continue
        achado = avaliar(u)
        if achado is None:
            continue
        if achado[0] > custo * 1.0001 + 1e-18:
            heapq.heappush(fila, (achado[0], u, quando))
            continue
        _, v, troca = achado
        mexidos = set()
        for f in list(do_vertice[u]):
            face = lista[f]
            if any(int(soldado[g]) == v for g in face):
                viva[f] = False
                vivas -= 1
                for g in face:
                    do_vertice[int(soldado[g])].discard(f)
            else:
                lista[f] = [troca.get(g, g) for g in face]
                do_vertice[v].add(f)
            mexidos.update(int(soldado[g]) for g in face)
        del do_vertice[u]
        mexidos.discard(u)
        for x in mexidos:
            carimbo[x] += 1
            novo = avaliar(x)
            if novo:
                heapq.heappush(fila, (novo[0], x, carimbo[x]))
    return np.array([lista[f] for f in range(len(lista)) if viva[f]], np.int64)


def reduzir(entrada: str, saida: str, alvo: int) -> dict:
    js, binario, vistas = cm.abrir_vistas(entrada)
    primitivas = [p for m in js["meshes"] for p in m["primitives"]]
    if len(primitivas) != 1:
        raise SystemExit(f"{entrada}: esperava uma primitiva só, achei {len(primitivas)}")
    primitiva = primitivas[0]
    atributos = {nome: cm.ler_acessor(js, binario, i) for nome, i in primitiva["attributes"].items()}
    faces = cm.ler_acessor(js, binario, primitiva["indices"]).reshape(-1, 3).astype(np.int64)
    antes = len(faces)
    if antes > alvo:
        faces = reduzir_faces(atributos, faces, alvo)
        usados = np.unique(faces)
        novo_indice = np.full(len(atributos["POSITION"]), -1, np.int64)
        novo_indice[usados] = np.arange(len(usados))
        faces = novo_indice[faces]
        atributos = {nome: valores[usados] for nome, valores in atributos.items()}
        cm.gravar_primitiva(js, vistas, primitiva, atributos, faces)
        cm.escrever_glb(js, vistas, saida)
    elif os.path.abspath(saida) != os.path.abspath(entrada):
        shutil.copyfile(entrada, saida)  # já está na meta: o arquivo sai idêntico
    return {"antes": antes, "depois": int(len(faces)), "medidas": cm.medir(atributos["POSITION"], faces)}


def main() -> None:
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    alvo = int(sys.argv[3])
    resultado = reduzir(sys.argv[1], sys.argv[2], alvo)
    m = resultado["medidas"]
    print(f"REDUZIDO {os.path.basename(sys.argv[1])}: {resultado['antes']} > {resultado['depois']} tri; "
          f"{m['borda']} de borda, {m['nao_manifold']} com 3+ faces, {m['degenerados']} degenerados, {m['pedacos']} pedaços")
    if resultado["depois"] > alvo:
        print(f"  AVISO: parou em {resultado['depois']}, acima da meta de {alvo}: não sobrou vértice livre para tirar sem estragar")


if __name__ == "__main__":
    main()
