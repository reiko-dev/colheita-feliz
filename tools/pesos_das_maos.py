#!/usr/bin/env python3
"""Refaz os pesos das mãos do fazendeiro (GLB do Tripo).

A mão do modelo é uma luva inteiriça (dedos juntos), mas o rig automático do
Tripo pôs os cinco dedos do esqueleto mixamo e espalhou a luva entre eles de
um jeito torto: o mindinho puxa quase tudo e o médio quase nada. Ao fechar a
mão, a luva amassava num bloco torto.

Este script reparte de novo a parte da luva que os dedos movem:

- ao longo da mão (do pulso para a ponta) entre o osso da mão e as três
  falanges, com transição suave entre uma e outra;
- de lado (do indicador ao mindinho) entre os quatro dedos, misturando os
  dois mais próximos;
- o polegar e o antebraço ficam como estão.

Mexe só em JOINTS_0 e WEIGHTS_0, no lugar, sem tocar na malha nem nas
animações.

Uso: python3 tools/pesos_das_maos.py entrada.glb saida.glb
"""

import sys

import numpy as np
import pygltflib

DEDOS = ["Index", "Middle", "Ring", "Pinky"]


def ler(g, indice, tipo, colunas):
    acessor = g.accessors[indice]
    vista = g.bufferViews[acessor.bufferView]
    dados = g.binary_blob()
    inicio = (vista.byteOffset or 0) + (acessor.byteOffset or 0)
    tamanho = acessor.count * colunas * np.dtype(tipo).itemsize
    passo = vista.byteStride
    assert passo in (None, 0, colunas * np.dtype(tipo).itemsize), "dados intercalados não suportados"
    return np.frombuffer(dados[inicio:inicio + tamanho], dtype=tipo).reshape(acessor.count, colunas).copy(), inicio


def suave(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3.0 - 2.0 * x)


def refazer(entrada, saida):
    g = pygltflib.GLTF2().load(entrada)
    pele = g.skins[0]
    nomes = [g.nodes[j].name for j in pele.joints]
    indice = {n.replace("mixamorig:", "mixamorig_"): i for i, n in enumerate(nomes)}
    ibm, _ = ler(g, pele.inverseBindMatrices, np.float32, 16)
    # Posição de cada osso na pose de ligação, no espaço da malha.
    posicao = np.array([np.linalg.inv(m.reshape(4, 4).T)[:3, 3] for m in ibm])

    prim = g.meshes[0].primitives[0]
    pos, _ = ler(g, prim.attributes.POSITION, np.float32, 3)
    ossos, inicio_ossos = ler(g, prim.attributes.JOINTS_0, np.uint8, 4)
    pesos, inicio_pesos = ler(g, prim.attributes.WEIGHTS_0, np.float32, 4)

    alterados = 0
    for lado in ["Right", "Left"]:
        p = "mixamorig_%sHand" % lado
        mao = indice[p]
        falanges = [[indice["%s%s%d" % (p, d, k)] for k in (1, 2, 3)] for d in DEDOS]
        pontas = [indice["%s%s4" % (p, d)] for d in DEDOS]
        polegar = {indice["%sThumb%d" % (p, k)] for k in (1, 2, 3, 4)}
        dedos = {o for f in falanges for o in f} | set(pontas)

        pulso = posicao[mao]
        bases = np.array([posicao[f[0]] for f in falanges])
        eixo = bases.mean(axis=0) - pulso
        eixo /= np.linalg.norm(eixo)
        lado_v = bases[0] - bases[3]
        lado_v -= eixo * lado_v.dot(eixo)
        lado_v /= np.linalg.norm(lado_v)

        # Onde começa cada falange e onde termina o dedo, ao longo da mão.
        juntas = np.array([[(posicao[f[k]] - pulso).dot(eixo) for k in range(3)] for f in falanges]).mean(axis=0)
        ponta = np.mean([(posicao[o] - pulso).dot(eixo) for o in pontas])
        largura_dos_dedos = np.array([(b - pulso).dot(lado_v) for b in bases])

        for v in range(len(pos)):
            w = {int(ossos[v, k]): float(pesos[v, k]) for k in range(4) if pesos[v, k] > 0.0}
            na_mao = sum(peso for o, peso in w.items() if o == mao or o in dedos)
            no_polegar = sum(peso for o, peso in w.items() if o in polegar)
            if na_mao < 0.5 or no_polegar > 0.35:
                continue
            fora = {o: peso for o, peso in w.items() if o != mao and o not in dedos}
            resto = 1.0 - sum(fora.values())
            if resto <= 0.0:
                continue

            d = pos[v] - pulso
            t = d.dot(eixo)
            s = d.dot(lado_v)

            # Ao longo: mão -> falange 1 -> 2 -> 3, com transições suaves.
            transicao = (juntas[1] - juntas[0]) * 0.5
            a_mao = 1.0 - suave((t - (juntas[0] - transicao)) / (2 * transicao))
            longo = [0.0, 0.0, 0.0]
            for k in range(3):
                comeco = juntas[k]
                fim = juntas[k + 1] if k < 2 else ponta + 1.0
                entra = suave((t - (comeco - transicao)) / (2 * transicao))
                sai = 1.0 - suave((t - (fim - transicao)) / (2 * transicao)) if k < 2 else 1.0
                longo[k] = max(0.0, min(entra, sai))
            soma = a_mao + sum(longo)
            if soma <= 0.0:
                continue
            a_mao /= soma
            longo = [x / soma for x in longo]

            # De lado: os dois dedos mais próximos.
            lateral = [0.0] * 4
            ordem = np.argsort(-largura_dos_dedos)  # do indicador ao mindinho
            xs = largura_dos_dedos[ordem]
            if s >= xs[0]:
                lateral[ordem[0]] = 1.0
            elif s <= xs[-1]:
                lateral[ordem[-1]] = 1.0
            else:
                for i in range(3):
                    if xs[i] >= s >= xs[i + 1]:
                        f = (xs[i] - s) / max(xs[i] - xs[i + 1], 1e-6)
                        lateral[ordem[i]] = 1.0 - f
                        lateral[ordem[i + 1]] = f
                        break

            novo = dict(fora)
            novo[mao] = novo.get(mao, 0.0) + a_mao * resto
            for dedo in range(4):
                for k in range(3):
                    peso = lateral[dedo] * longo[k] * resto
                    if peso > 0.0:
                        o = falanges[dedo][k]
                        novo[o] = novo.get(o, 0.0) + peso
            maiores = sorted(novo.items(), key=lambda x: -x[1])[:4]
            total = sum(x[1] for x in maiores)
            ossos[v] = [o for o, _ in maiores] + [0] * (4 - len(maiores))
            pesos[v] = [x / total for _, x in maiores] + [0.0] * (4 - len(maiores))
            alterados += 1

    blob = bytearray(g.binary_blob())
    blob[inicio_ossos:inicio_ossos + ossos.nbytes] = ossos.tobytes()
    blob[inicio_pesos:inicio_pesos + pesos.nbytes] = pesos.astype(np.float32).tobytes()
    g.set_binary_blob(bytes(blob))
    g.save(saida)
    print("vértices refeitos: %d" % alterados)


if __name__ == "__main__":
    refazer(sys.argv[1], sys.argv[2])
