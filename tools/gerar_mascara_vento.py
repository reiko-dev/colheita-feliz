#!/usr/bin/env python3
"""Grava no GLB de uma planta a máscara de vento, como cor de vértice (COLOR_0).

O shader `planta_toon.gdshader` lê essa cor:
  R = flexibilidade: 0 no caule e nas espigas, 1 na ponta das folhas
  G = fase da folha: folhas diferentes batem em momentos diferentes
  B = 1 onde o ponto pertence a uma espiga ou fruto (parte pesada)

Duas fontes, que se somam:
  1. Automática: distância de cada ponto até o eixo do caule, mais a cor da
     textura para achar as espigas (amarelo-ouro).
  2. Partes do Tripo (opcional, `--partes modelo_segmentado.glb`): cada parte
     vira caule, espiga ou folha. Folha ganha fase própria e ponto de apoio.

Uso:
  python3 tools/gerar_mascara_vento.py assets/models/milho/milho_maduro.glb \
      [--partes seg.glb] [--previa previa.png] [--saida outro.glb]

Depende de numpy e Pillow. Depois de rodar, reimporte o projeto no Godot.
"""

from __future__ import annotations

import argparse
import io
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

TIPOS = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
COMPONENTES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

# Parâmetros da máscara, em unidades do modelo normalizado (altura = 1).
FATIAS = 24
RAIO_DO_CAULE = 0.06
FLEX_INICIO = 0.035
FLEX_FIM = 0.22
RAIO_DA_ESPIGA = 0.05


# --- Leitura e escrita de GLB ---

def ler_glb(caminho: Path):
    dados = caminho.read_bytes()
    magia, versao, _total = struct.unpack_from("<4sII", dados, 0)
    if magia != b"glTF" or versao != 2:
        raise SystemExit(f"{caminho} não é um GLB 2.0")
    posicao = 12
    documento, binario = None, b""
    while posicao < len(dados):
        tamanho, tipo = struct.unpack_from("<I4s", dados, posicao)
        corpo = dados[posicao + 8 : posicao + 8 + tamanho]
        if tipo == b"JSON":
            documento = json.loads(corpo)
        elif tipo == b"BIN\x00":
            binario = bytes(corpo)
        posicao += 8 + tamanho
    return documento, binario


def escrever_glb(caminho: Path, documento: dict, binario: bytes) -> None:
    texto = json.dumps(documento, separators=(",", ":")).encode("utf-8")
    texto += b" " * (-len(texto) % 4)
    binario += b"\x00" * (-len(binario) % 4)
    total = 12 + 8 + len(texto) + 8 + len(binario)
    with caminho.open("wb") as arquivo:
        arquivo.write(struct.pack("<4sII", b"glTF", 2, total))
        arquivo.write(struct.pack("<I4s", len(texto), b"JSON"))
        arquivo.write(texto)
        arquivo.write(struct.pack("<I4s", len(binario), b"BIN\x00"))
        arquivo.write(binario)


def ler_acessor(documento: dict, binario: bytes, indice: int) -> np.ndarray:
    acessor = documento["accessors"][indice]
    vista = documento["bufferViews"][acessor["bufferView"]]
    tipo = np.dtype(TIPOS[acessor["componentType"]])
    componentes = COMPONENTES[acessor["type"]]
    inicio = vista.get("byteOffset", 0) + acessor.get("byteOffset", 0)
    passo = vista.get("byteStride", 0) or tipo.itemsize * componentes
    quantidade = acessor["count"]
    if passo == tipo.itemsize * componentes:
        matriz = np.frombuffer(binario, dtype=tipo, count=quantidade * componentes, offset=inicio)
        matriz = matriz.reshape(quantidade, componentes)
    else:
        matriz = np.zeros((quantidade, componentes), dtype=tipo)
        for i in range(quantidade):
            matriz[i] = np.frombuffer(binario, dtype=tipo, count=componentes, offset=inicio + i * passo)
    if acessor.get("normalized") and tipo.kind in "ui":
        matriz = matriz.astype(np.float32) / np.iinfo(tipo).max
    return matriz.copy()


def matriz_do_no(no: dict) -> np.ndarray:
    if "matrix" in no:
        return np.array(no["matrix"], dtype=np.float64).reshape(4, 4).T
    matriz = np.eye(4)
    if "scale" in no:
        matriz = np.diag(list(no["scale"]) + [1.0]) @ matriz
    if "rotation" in no:
        x, y, z, w = no["rotation"]
        rotacao = np.array([
            [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), 0],
            [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w), 0],
            [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y), 0],
            [0, 0, 0, 1],
        ])
        matriz = rotacao @ matriz
    if "translation" in no:
        deslocamento = np.eye(4)
        deslocamento[:3, 3] = no["translation"]
        matriz = deslocamento @ matriz
    return matriz


def primitivas_no_mundo(documento: dict, binario: bytes):
    """Devolve (nome_do_no, indice_malha, indice_primitiva, pontos_no_mundo) de cada primitiva."""
    saida = []

    def visitar(indice_no: int, acumulada: np.ndarray) -> None:
        no = documento["nodes"][indice_no]
        mundo = acumulada @ matriz_do_no(no)
        if "mesh" in no:
            malha = documento["meshes"][no["mesh"]]
            for indice_primitiva, primitiva in enumerate(malha["primitives"]):
                pontos = ler_acessor(documento, binario, primitiva["attributes"]["POSITION"]).astype(np.float64)
                homogeneos = np.c_[pontos, np.ones(len(pontos))] @ mundo.T
                nome = no.get("name") or malha.get("name") or f"parte_{len(saida)}"
                saida.append((nome, no["mesh"], indice_primitiva, homogeneos[:, :3]))
        for filho in no.get("children", []):
            visitar(filho, mundo)

    cena = documento["scenes"][documento.get("scene", 0)]
    for raiz in cena["nodes"]:
        visitar(raiz, np.eye(4))
    return saida


def textura_base(documento: dict, binario: bytes, primitiva: dict) -> Image.Image | None:
    try:
        material = documento["materials"][primitiva["material"]]
        indice_textura = material["pbrMetallicRoughness"]["baseColorTexture"]["index"]
        imagem = documento["images"][documento["textures"][indice_textura]["source"]]
        vista = documento["bufferViews"][imagem["bufferView"]]
    except (KeyError, IndexError):
        return None
    inicio = vista.get("byteOffset", 0)
    return Image.open(io.BytesIO(binario[inicio : inicio + vista["byteLength"]])).convert("RGB")


# --- Máscara ---

def degrau_suave(a: float, b: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def normalizar(pontos: np.ndarray):
    """Altura 1, base em y = 0, caule na origem. Mesma conta do CropPlant."""
    minimo, maximo = pontos[:, 1].min(), pontos[:, 1].max()
    altura = max(maximo - minimo, 1e-6)
    base = pontos[pontos[:, 1] <= minimo + altura * 0.04]
    centro = base[:, [0, 2]].mean(axis=0)
    normal = pontos.copy()
    normal[:, 0] -= centro[0]
    normal[:, 2] -= centro[1]
    normal[:, 1] -= minimo
    return normal / altura


def eixo_do_caule(pontos: np.ndarray) -> np.ndarray:
    """Segue o caule de baixo para cima, fatia por fatia. Devolve o centro (x, z) de cada fatia."""
    centros = np.zeros((FATIAS, 2))
    atual = np.zeros(2)
    fatia = np.clip((pontos[:, 1] * FATIAS).astype(int), 0, FATIAS - 1)
    for k in range(FATIAS):
        candidatos = pontos[fatia == k][:, [0, 2]]
        if len(candidatos):
            perto = candidatos[np.linalg.norm(candidatos - atual, axis=1) < RAIO_DO_CAULE]
            if len(perto) >= 3:
                # Anda só parte do caminho: folhas presas ao caule puxam a média.
                atual = atual * 0.5 + perto.mean(axis=0) * 0.5
        centros[k] = atual
    return centros


def distancia_ao_eixo(pontos: np.ndarray, centros: np.ndarray):
    posicao = np.clip(pontos[:, 1] * FATIAS - 0.5, 0, FATIAS - 1)
    abaixo = np.floor(posicao).astype(int)
    acima = np.minimum(abaixo + 1, FATIAS - 1)
    mistura = (posicao - abaixo)[:, None]
    centro = centros[abaixo] * (1 - mistura) + centros[acima] * mistura
    desvio = pontos[:, [0, 2]] - centro
    return np.linalg.norm(desvio, axis=1), np.arctan2(desvio[:, 1], desvio[:, 0])


def pontos_de_espiga(uvs: np.ndarray, textura: Image.Image | None, fruto: str = "ouro") -> np.ndarray:
    """Verdadeiro onde a textura tem a cor do fruto, não de folha.

    `fruto` escolhe a regra: "ouro" é o grão do milho (amarelo-ouro); "nao-verde"
    é tudo o que não é folha verde (raiz da cenoura, abóbora, tomate, morango).
    """
    if textura is None or uvs is None:
        return np.zeros(len(uvs) if uvs is not None else 0, dtype=bool)
    largura, altura = textura.size
    hsv = np.asarray(textura.convert("HSV"), dtype=np.float32) / 255.0
    x = np.clip((uvs[:, 0] % 1.0) * largura, 0, largura - 1).astype(int)
    y = np.clip((uvs[:, 1] % 1.0) * altura, 0, altura - 1).astype(int)
    matiz, saturacao, valor = hsv[y, x, 0], hsv[y, x, 1], hsv[y, x, 2]
    if fruto == "nao-verde":
        verde = (matiz > 0.15) & (matiz < 0.50)
        return ~verde & (saturacao > 0.35) & (valor > 0.25)
    return (matiz > 0.07) & (matiz < 0.155) & (saturacao > 0.5) & (valor > 0.55)


def menor_distancia(pontos: np.ndarray, alvos: np.ndarray) -> np.ndarray:
    if len(alvos) == 0:
        return np.full(len(pontos), np.inf)
    saida = np.empty(len(pontos))
    for inicio in range(0, len(pontos), 512):
        bloco = pontos[inicio : inicio + 512]
        saida[inicio : inicio + 512] = np.linalg.norm(bloco[:, None, :] - alvos[None, :, :], axis=2).min(axis=1)
    return saida


def mascara_automatica(pontos: np.ndarray, uvs: np.ndarray, textura: Image.Image | None, fruto: str = "ouro"):
    centros = eixo_do_caule(pontos)
    distancia, angulo = distancia_ao_eixo(pontos, centros)
    flex = degrau_suave(FLEX_INICIO, FLEX_FIM, distancia)
    if fruto != "ouro":
        # Planta baixa e larga (cenoura, alface, abóbora): a ponta da folha é o
        # que está mais longe do chão e do eixo; o pé fica parado.
        flex = np.maximum(flex, degrau_suave(0.25, 0.9, pontos[:, 1])) * degrau_suave(0.02, 0.15, pontos[:, 1])

    espiga = pontos_de_espiga(uvs, textura, fruto)
    # Só vale como espiga o que está perto do caule e em grupo: ponta de folha
    # amarelada não trava. Fruto de outra cultura pode estar longe do eixo.
    if fruto == "ouro":
        espiga &= distancia < 0.2
    if espiga.sum() < 30:
        espiga[:] = False
    perto_da_espiga = menor_distancia(pontos, pontos[espiga])
    peso_espiga = 1.0 - degrau_suave(RAIO_DA_ESPIGA * 0.5, RAIO_DA_ESPIGA * 1.6, perto_da_espiga)
    flex = flex * (1.0 - peso_espiga)

    fase = (angulo / (2 * np.pi) + pontos[:, 1] * 0.6) % 1.0
    return flex, fase, peso_espiga, centros


def aplicar_partes(pontos, flex, fase, peso_espiga, centros, partes, relatorio):
    """Refina a máscara com as partes do Tripo. `partes` é uma lista de (nome, pontos normalizados)."""
    todos = np.concatenate([p for _, p in partes])
    dono = np.concatenate([np.full(len(p), i) for i, (_, p) in enumerate(partes)])
    parte_do_ponto = np.empty(len(pontos), dtype=int)
    for inicio in range(0, len(pontos), 256):
        bloco = pontos[inicio : inicio + 256]
        mais_perto = np.linalg.norm(bloco[:, None, :] - todos[None, :, :], axis=2).argmin(axis=1)
        parte_do_ponto[inicio : inicio + 256] = dono[mais_perto]

    for indice, (nome, pontos_da_parte) in enumerate(partes):
        meus = parte_do_ponto == indice
        if not meus.any():
            continue
        distancia, angulo = distancia_ao_eixo(pontos[meus], centros)
        altura_da_parte = np.ptp(pontos[meus][:, 1])
        fracao_espiga = float(peso_espiga[meus].mean())
        tamanho_da_parte = float(np.ptp(pontos[meus], axis=0).max())
        largura_da_parte = float(np.ptp(pontos[meus][:, [0, 2]], axis=0).max())
        if altura_da_parte > 0.5 and largura_da_parte < 0.15:
            tipo = "caule"
        elif fracao_espiga > 0.45:
            tipo = "espiga"
        elif tamanho_da_parte < 0.12:
            # Pedaço pequeno (cabelo da espiga, ponta de palha): não se mexe sozinho.
            tipo = "detalhe"
        elif distancia.max() < FLEX_INICIO * 2.0:
            tipo = "caule"
        else:
            tipo = "folha"
        relatorio.append((nome, tipo, int(meus.sum())))

        if tipo == "folha":
            # A folha se apoia no ponto mais perto do caule e solta até a ponta.
            apoio = distancia.min()
            alcance = max(distancia.max() - apoio, 1e-4)
            solta = np.clip((distancia - apoio) / alcance, 0.0, 1.0)
            tamanho = float(np.clip(alcance / 0.25, 0.25, 1.0))
            flex[meus] = (solta ** 1.3) * tamanho
            # Fase única por folha, estável entre execuções.
            fase[meus] = ((indice * 0.61803398875) + solta * 0.15) % 1.0
            peso_espiga[meus] = 0.0
        elif tipo == "espiga":
            flex[meus] = 0.0
            peso_espiga[meus] = 1.0
        else:
            flex[meus] = 0.0
            peso_espiga[meus] = 0.0
    return parte_do_ponto


# --- Prévia ---

def desenhar_previa(caminho: Path, pontos: np.ndarray, triangulos: np.ndarray, flex, peso_espiga) -> None:
    lado = 640
    tela = Image.new("RGB", (lado * 2, lado), (38, 34, 32))
    desenho = ImageDraw.Draw(tela)
    cores = np.stack([
        40 + 215 * flex,
        60 + 120 * (1 - flex) * (1 - peso_espiga) + 150 * peso_espiga,
        230 * (1 - flex) * (1 - peso_espiga),
    ], axis=1).clip(0, 255).astype(int)
    for coluna, (eixo, profundidade) in enumerate(((0, 2), (2, 0))):
        ordem = np.argsort(pontos[triangulos][:, :, profundidade].mean(axis=1))
        for triangulo in triangulos[ordem]:
            vertices = pontos[triangulo]
            xy = [
                (coluna * lado + lado / 2 + v[eixo] * lado * 0.9, lado * 0.96 - v[1] * lado * 0.92)
                for v in vertices
            ]
            desenho.polygon(xy, fill=tuple(cores[triangulo].mean(axis=0).astype(int)))
    tela.save(caminho)


# --- Programa ---

def main() -> None:
    analise = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    analise.add_argument("modelo", type=Path)
    analise.add_argument("--partes", type=Path, help="GLB segmentado pelo Tripo")
    analise.add_argument("--previa", type=Path, help="PNG para conferir a máscara")
    analise.add_argument("--saida", type=Path, help="grava em outro arquivo em vez de sobrescrever")
    analise.add_argument("--fruto", choices=["ouro", "nao-verde"], default="ouro",
                         help="cor do que não balança: ouro (milho) ou nao-verde (demais culturas)")
    opcoes = analise.parse_args()

    documento, binario = ler_glb(opcoes.modelo)
    primitivas = primitivas_no_mundo(documento, binario)
    if len(primitivas) != 1:
        raise SystemExit(f"Esperava uma malha só em {opcoes.modelo}, achei {len(primitivas)}")
    _nome, indice_malha, indice_primitiva, mundo = primitivas[0]
    primitiva = documento["meshes"][indice_malha]["primitives"][indice_primitiva]

    pontos = normalizar(mundo)
    uvs = ler_acessor(documento, binario, primitiva["attributes"]["TEXCOORD_0"]).astype(np.float64) \
        if "TEXCOORD_0" in primitiva["attributes"] else None
    textura = textura_base(documento, binario, primitiva)
    flex, fase, peso_espiga, centros = mascara_automatica(pontos, uvs, textura, opcoes.fruto)

    relatorio: list[tuple[str, str, int]] = []
    if opcoes.partes:
        documento_partes, binario_partes = ler_glb(opcoes.partes)
        partes_mundo = primitivas_no_mundo(documento_partes, binario_partes)
        # O modelo segmentado pode vir em outra escala: encaixa pela caixa total.
        juntos = np.concatenate([p for _, _, _, p in partes_mundo])
        minimo, maximo = juntos.min(axis=0), juntos.max(axis=0)
        meu_minimo, meu_maximo = mundo.min(axis=0), mundo.max(axis=0)
        escala = (meu_maximo - meu_minimo) / np.maximum(maximo - minimo, 1e-9)
        partes = []
        base_mundo = normalizar(mundo)
        referencia = np.linalg.lstsq(np.c_[mundo, np.ones(len(mundo))], base_mundo, rcond=None)[0]
        for nome, _m, _p, pontos_da_parte in partes_mundo:
            encaixado = (pontos_da_parte - minimo) * escala + meu_minimo
            partes.append((nome, np.c_[encaixado, np.ones(len(encaixado))] @ referencia))
        aplicar_partes(pontos, flex, fase, peso_espiga, centros, partes, relatorio)

    cor = np.stack([flex, fase, peso_espiga, np.ones_like(flex)], axis=1).astype(np.float32)

    # Acrescenta (ou troca) o atributo COLOR_0. Se a máscara anterior é o último
    # bloco do arquivo, tira antes para o GLB não crescer a cada execução.
    anterior = primitiva["attributes"].pop("COLOR_0", None)
    if anterior is not None and anterior == len(documento["accessors"]) - 1:
        vista_anterior = documento["accessors"][anterior]["bufferView"]
        if vista_anterior == len(documento["bufferViews"]) - 1:
            binario = binario[: documento["bufferViews"][vista_anterior]["byteOffset"]]
            documento["bufferViews"].pop()
            documento["accessors"].pop()
    binario += b"\x00" * (-len(binario) % 4)
    documento["bufferViews"].append({"buffer": 0, "byteOffset": len(binario), "byteLength": cor.nbytes, "target": 34962})
    documento["accessors"].append({
        "bufferView": len(documento["bufferViews"]) - 1,
        "componentType": 5126,
        "count": len(cor),
        "type": "VEC4",
    })
    primitiva["attributes"]["COLOR_0"] = len(documento["accessors"]) - 1
    binario += cor.tobytes()
    documento["buffers"][0]["byteLength"] = len(binario) + (-len(binario) % 4)

    destino = opcoes.saida or opcoes.modelo
    escrever_glb(destino, documento, binario)

    if opcoes.previa:
        triangulos = ler_acessor(documento, binario, primitiva["indices"]).reshape(-1, 3).astype(int)
        desenhar_previa(opcoes.previa, pontos, triangulos, flex, peso_espiga)

    print(f"{destino}: {len(cor)} pontos")
    print(f"  parados (flex < 0,1): {int((flex < 0.1).sum())}   soltos (flex > 0,6): {int((flex > 0.6).sum())}")
    print(f"  em espiga: {int((peso_espiga > 0.5).sum())}")
    for nome, tipo, quantidade in relatorio:
        print(f"  parte {nome}: {tipo}, {quantidade} pontos")


if __name__ == "__main__":
    sys.exit(main())
