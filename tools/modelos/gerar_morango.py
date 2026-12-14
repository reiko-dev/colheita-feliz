#!/usr/bin/env python3
"""Gera por código os três modelos do morango (broto, jovem e maduro).

Sem Tripo: cada fase é montada com as mesmas peças (folha trifoliada, haste,
flor, fruto e coroa), a mesma paleta e a mesma textura, então as três fases
parecem a mesma planta crescendo. Não há monte de terra: a planta nasce no
chão do canteiro.

A textura é um atlas de 1024 px montado a partir das imagens geradas no GPT
(folha, fruto maduro e fruto verde) mais uma faixa de cores lisas. Sem as
imagens, o atlas sai só com cores lisas (bom para testar a forma).

Cada GLB leva:
  - malha low-poly com faces chapadas (vértices separados por face);
  - COLOR_0 com a máscara de vento de planta_toon (R flexibilidade,
    G fase da folha, B fruto), igual ao que tools/gerar_mascara_vento.py grava;
  - o atlas como arquivo ao lado (morango_atlas.jpg), compartilhado pelas fases.

Uso:
  python3 tools/modelos/gerar_morango.py --texturas <pasta com textura_folha.png,
      textura_fruto.png, textura_fruto_verde.png> --saida assets/models/morango
"""

from __future__ import annotations

import argparse
import io
import json
import math
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

# ---------------------------------------------------------------- paleta

LADO_ATLAS = 1024
NOME_ATLAS = "morango_atlas.jpg"
# Regiões do atlas, em UV do glTF (u para a direita, v para baixo).
REG_FOLHA = (0.0, 0.0, 0.5, 0.5)
REG_FRUTO = (0.5, 0.0, 1.0, 0.5)
REG_FRUTO_VERDE = (0.5, 0.5, 1.0, 1.0)
# Cores lisas numa grade 4 x 4 em (0, 0.5)-(0.5, 1).
CORES = {
	"haste": (104, 146, 60),
	"haste_ruiva": (116, 74, 54),
	"coroa": (110, 82, 50),
	"sepala": (70, 150, 52),
	"petala": (250, 246, 236),
	"miolo": (250, 200, 50),
	"verso_folha": (128, 186, 82),
	"folha_lisa": (88, 168, 58),
	"fruto_liso": (222, 48, 50),
	"fruto_verde_liso": (196, 220, 150),
}
NOMES_CORES = list(CORES.keys())


def uv_da_cor(nome: str) -> tuple[float, float]:
	i = NOMES_CORES.index(nome)
	col, lin = i % 4, i // 4
	return (0.0 + (col + 0.5) * 0.125, 0.5 + (lin + 0.5) * 0.125)


def montar_atlas(pasta: Path | None) -> Image.Image:
	atlas = Image.new("RGB", (LADO_ATLAS, LADO_ATLAS), (0, 0, 0))
	meio = LADO_ATLAS // 2

	def colar(nome: str, regiao, cor_lisa):
		x0, y0 = int(regiao[0] * LADO_ATLAS), int(regiao[1] * LADO_ATLAS)
		caminho = pasta / nome if pasta else None
		if caminho and caminho.exists():
			img = Image.open(caminho).convert("RGB").resize((meio, meio), Image.LANCZOS)
		else:
			img = Image.new("RGB", (meio, meio), cor_lisa)
		atlas.paste(img, (x0, y0))

	colar("textura_folha.png", REG_FOLHA, CORES["folha_lisa"])
	colar("textura_fruto.png", REG_FRUTO, CORES["fruto_liso"])
	colar("textura_fruto_verde.png", REG_FRUTO_VERDE, CORES["fruto_verde_liso"])
	desenho = ImageDraw.Draw(atlas)
	quadro = meio // 4
	for i, nome in enumerate(NOMES_CORES):
		col, lin = i % 4, i // 4
		x0, y0 = col * quadro, meio + lin * quadro
		desenho.rectangle([x0, y0, x0 + quadro - 1, y0 + quadro - 1], fill=CORES[nome])
	return atlas


# ---------------------------------------------------------------- malha

class Malha:
	"""Triângulos com faces chapadas: cada triângulo tem seus 3 vértices."""

	def __init__(self):
		self.pos: list = []
		self.uv: list = []
		self.cor: list = []

	def tri(self, a, b, c, uva, uvb, uvc, ca, cb, cc):
		self.pos += [a, b, c]
		self.uv += [uva, uvb, uvc]
		self.cor += [ca, cb, cc]

	def quantos(self) -> int:
		return len(self.pos) // 3


def rot_y(v, ang):
	c, s = math.cos(ang), math.sin(ang)
	return np.array([c * v[0] + s * v[2], v[1], -s * v[0] + c * v[2]])


def base_ortonormal(direcao):
	d = np.asarray(direcao, float)
	d = d / np.linalg.norm(d)
	ref = np.array([0.0, 1.0, 0.0]) if abs(d[1]) < 0.9 else np.array([1.0, 0.0, 0.0])
	x = np.cross(ref, d)
	x /= np.linalg.norm(x)
	y = np.cross(d, x)
	return x, y, d


def tubo(m: Malha, pontos, raios, lados, cor_uv, flex, fase, fruto=0.0):
	"""Haste: tubo afinando por uma lista de pontos. flex é (inicio, fim)."""
	aneis = []
	n = len(pontos)
	for i, p in enumerate(pontos):
		if i == n - 1:
			d = np.asarray(pontos[i]) - np.asarray(pontos[i - 1])
		else:
			d = np.asarray(pontos[i + 1]) - np.asarray(pontos[i])
		x, y, _ = base_ortonormal(d)
		anel = []
		for k in range(lados):
			a = 2 * math.pi * k / lados
			anel.append(np.asarray(p) + raios[i] * (math.cos(a) * x + math.sin(a) * y))
		aneis.append(anel)
	for i in range(n - 1):
		f0 = flex[0] + (flex[1] - flex[0]) * i / (n - 1)
		f1 = flex[0] + (flex[1] - flex[0]) * (i + 1) / (n - 1)
		c0, c1 = (f0, fase, fruto, 1.0), (f1, fase, fruto, 1.0)
		for k in range(lados):
			a, b = aneis[i][k], aneis[i][(k + 1) % lados]
			c, d = aneis[i + 1][k], aneis[i + 1][(k + 1) % lados]
			m.tri(a, c, b, cor_uv, cor_uv, cor_uv, c0, c1, c0)
			m.tri(b, c, d, cor_uv, cor_uv, cor_uv, c0, c1, c1)


def curva(p0, p1, p2, passos):
	"""Bézier quadrática."""
	p0, p1, p2 = (np.asarray(p, float) for p in (p0, p1, p2))
	return [((1 - t) ** 2) * p0 + 2 * (1 - t) * t * p1 + (t ** 2) * p2
			for t in np.linspace(0.0, 1.0, passos)]


def contorno_foliolo(dentes: int):
	"""Contorno do folíolo no plano (x lateral, y ao longo da nervura), de 0 a 1.

	Forma de gota invertida (mais larga perto da ponta), borda serrilhada.
	Devolve os pontos do lado direito, da base até a ponta.
	"""
	lado = []
	for i in range(dentes + 1):
		t = i / dentes
		y = 0.08 + 0.92 * t
		largura = 0.5 * math.sin(math.pi * (0.1 + 0.9 * t ** 0.8)) ** 0.7
		if 0 < i < dentes:
			largura *= 1.0 if i % 2 else 0.86
		lado.append((largura * 0.9, y))
	return lado


def foliolo(m: Malha, origem, direcao, normal_alvo, comprimento, fase, flex_base, rng, dentes=10):
	"""Um folíolo chapado com dobra em V na nervura e ponta caída."""
	d = np.asarray(direcao, float)
	d /= np.linalg.norm(d)
	n = np.asarray(normal_alvo, float)
	n = n - d * np.dot(n, d)
	n /= np.linalg.norm(n)
	lat = np.cross(d, n)
	lado = contorno_foliolo(dentes)
	dobra = 0.16 + rng.uniform(-0.04, 0.04)
	caida = 0.22 + rng.uniform(-0.06, 0.08)

	def ponto(x, y):
		# x em [-0.45, 0.45], y em [0, 1]; dobra sobe as bordas, a ponta cai.
		h = abs(x) * dobra - (y ** 2) * caida
		return np.asarray(origem) + comprimento * (y * d + x * lat + h * n)

	def uv(x, y):
		u0, v0, u1, v1 = REG_FOLHA
		u = u0 + (0.5 + x / 0.9 * 0.92) * (u1 - u0)
		v = v1 - (0.04 + y * 0.92) * (v1 - v0)
		return (u, v)

	def cor(y):
		return (min(1.0, flex_base + (1.0 - flex_base) * y), fase, 0.0, 1.0)

	nervura = [(0.0, y) for _, y in lado]
	for sinal in (1, -1):
		for i in range(len(lado) - 1):
			xa, ya = lado[i][0] * sinal, lado[i][1]
			xb, yb = lado[i + 1][0] * sinal, lado[i + 1][1]
			ma, mb = nervura[i], nervura[i + 1]
			pts = [(ma[0], ma[1]), (xa, ya), (xb, yb), (mb[0], mb[1])]
			if sinal < 0:
				pts = [pts[0], pts[3], pts[2], pts[1]]
			a, b, c, e = pts
			m.tri(ponto(*a), ponto(*b), ponto(*c), uv(*a), uv(*b), uv(*c), cor(a[1]), cor(b[1]), cor(c[1]))
			m.tri(ponto(*a), ponto(*c), ponto(*e), uv(*a), uv(*c), uv(*e), cor(a[1]), cor(c[1]), cor(e[1]))


def folha_trifoliada(m: Malha, angulo, abertura, alcance, altura, tam_foliolo, fase, rng, dentes=10):
	"""Haste saindo da coroa em arco e três folíolos na ponta."""
	direcao = rot_y(np.array([1.0, 0.0, 0.0]), angulo)
	inicio = np.array([0.0, 0.0, 0.0]) + direcao * 0.01
	meio = direcao * alcance * 0.35 + np.array([0, altura * 1.05, 0])
	fim = direcao * alcance + np.array([0, altura, 0])
	pontos = curva(inicio, meio, fim, 4)
	esp = tam_foliolo * 0.036
	tubo(m, pontos, [esp * 1.3, esp * 1.1, esp, esp * 0.9], 4, uv_da_cor("haste_ruiva"), (0.0, 0.45), fase)
	# Os três folíolos apontam para fora, inclinados para cima (abertura).
	cima = np.array([0.0, 1.0, 0.0])
	for k, desvio in enumerate((-0.95, 0.0, 0.95)):
		dir_h = rot_y(direcao, desvio)
		inclinacao = abertura + rng.uniform(-0.08, 0.08)
		d = dir_h * math.cos(inclinacao) + cima * math.sin(inclinacao)
		normal = cima - d * np.dot(cima, d)
		escala = 1.0 if k == 1 else 0.88
		foliolo(m, fim, d, normal, tam_foliolo * escala, fase, 0.45, rng, dentes)


def fruto(m: Malha, topo, direcao, tamanho, maduro: bool, fase):
	"""Morango facetado pendurado: anéis do cálice até a ponta + cálice em estrela."""
	x, y, d = base_ortonormal(direcao)
	t_aneis = [0.0, 0.18, 0.45, 0.72, 0.9]
	raios = [0.30, 0.42, 0.40, 0.27, 0.12]
	lados = 7
	reg = REG_FRUTO if maduro else REG_FRUTO_VERDE
	u0, v0, u1, v1 = reg
	aneis = []
	for t, r in zip(t_aneis, raios):
		anel = []
		for k in range(lados + 1):
			a = 2 * math.pi * k / lados
			p = np.asarray(topo) + tamanho * (t * d + r * (math.cos(a) * x + math.sin(a) * y))
			anel.append((p, (u0 + (k / lados) * (u1 - u0), v0 + (0.05 + t * 0.9) * (v1 - v0))))
		aneis.append(anel)
	ponta = np.asarray(topo) + tamanho * 1.02 * d
	cor = (0.35, fase, 1.0, 1.0)
	for i in range(len(aneis) - 1):
		for k in range(lados):
			(a, ua), (b, ub) = aneis[i][k], aneis[i][k + 1]
			(c, uc), (e, ue) = aneis[i + 1][k], aneis[i + 1][k + 1]
			m.tri(a, b, c, ua, ub, uc, cor, cor, cor)
			m.tri(b, e, c, ub, ue, uc, cor, cor, cor)
	for k in range(lados):
		(a, ua), (b, ub) = aneis[-1][k], aneis[-1][k + 1]
		up = ((ua[0] + ub[0]) / 2, v1 - 0.02 * (v1 - v0))
		m.tri(a, b, ponta, ua, ub, up, cor, cor, cor)
	# Tampa de cima, escondida pelo cálice.
	centro = np.asarray(topo)
	for k in range(lados):
		(a, ua), (b, ub) = aneis[0][k], aneis[0][k + 1]
		m.tri(centro, b, a, ua, ub, ua, cor, cor, cor)
	# Cálice: estrela de 5 sépalas abertas sobre o ombro do fruto.
	sep = uv_da_cor("sepala")
	cor_c = (0.35, fase, 0.0, 1.0)
	base_c = np.asarray(topo) + tamanho * 0.03 * d
	for k in range(5):
		a = 2 * math.pi * k / 5 + 0.3
		radial = math.cos(a) * x + math.sin(a) * y
		lado_v = -math.sin(a) * x + math.cos(a) * y
		pontinha = base_c + tamanho * (0.62 * radial + 0.12 * d)
		l1 = base_c + tamanho * (0.16 * radial + 0.13 * lado_v)
		l2 = base_c + tamanho * (0.16 * radial - 0.13 * lado_v)
		m.tri(base_c, l1, pontinha, sep, sep, sep, cor_c, cor_c, cor_c)
		m.tri(base_c, pontinha, l2, sep, sep, sep, cor_c, cor_c, cor_c)


def flor(m: Malha, centro, tamanho, fase):
	cima = np.array([0.0, 1.0, 0.0])
	x, y, d = base_ortonormal(cima + np.array([0.15, 0.0, 0.1]))
	pet, mio = uv_da_cor("petala"), uv_da_cor("miolo")
	cor = (0.6, fase, 0.0, 1.0)
	c = np.asarray(centro)
	for k in range(5):
		a = 2 * math.pi * k / 5
		r = math.cos(a) * x + math.sin(a) * y
		l = -math.sin(a) * x + math.cos(a) * y
		b0 = c + tamanho * 0.15 * r
		b1 = c + tamanho * (0.55 * r + 0.28 * l + 0.05 * d)
		b2 = c + tamanho * (0.75 * r + 0.06 * d)
		b3 = c + tamanho * (0.55 * r - 0.28 * l + 0.05 * d)
		m.tri(b0, b1, b2, pet, pet, pet, cor, cor, cor)
		m.tri(b0, b2, b3, pet, pet, pet, cor, cor, cor)
	topo = c + tamanho * 0.12 * d
	for k in range(5):
		a0, a1 = 2 * math.pi * k / 5, 2 * math.pi * (k + 1) / 5
		p0 = c + tamanho * 0.2 * (math.cos(a0) * x + math.sin(a0) * y)
		p1 = c + tamanho * 0.2 * (math.cos(a1) * x + math.sin(a1) * y)
		m.tri(topo, p0, p1, mio, mio, mio, cor, cor, cor)


def coroa(m: Malha, raio, altura):
	uvc = uv_da_cor("coroa")
	cor = (0.0, 0.0, 0.0, 1.0)
	lados = 6
	topo = np.array([0.0, altura, 0.0])
	for k in range(lados):
		a0, a1 = 2 * math.pi * k / lados, 2 * math.pi * (k + 1) / lados
		p0 = np.array([math.cos(a0) * raio, 0.0, math.sin(a0) * raio])
		p1 = np.array([math.cos(a1) * raio, 0.0, math.sin(a1) * raio])
		m.tri(topo, p1, p0, uvc, uvc, uvc, cor, cor, cor)


# ---------------------------------------------------------------- fases

# Medidas em metros (a planta madura cabe na casa de 0,67 m de um canteiro
# 3 x 3). Cada anel de folhas: (quantas, alcance da haste, altura da haste,
# tamanho do folíolo, inclinação do folíolo para cima em rad).
FASES = {
	"broto": dict(aneis=[(3, 0.022, 0.055, 0.036, 0.55)], flores=0, verdes=0, maduros=0,
				 fruto=0.0, dentes=8, coroa=(0.012, 0.012)),
	"jovem": dict(aneis=[(6, 0.085, 0.085, 0.085, 0.38), (3, 0.04, 0.14, 0.075, 0.62)],
				 flores=2, verdes=1, maduros=0, fruto=0.045, dentes=10, coroa=(0.02, 0.02)),
	"maduro": dict(aneis=[(7, 0.13, 0.11, 0.115, 0.32), (4, 0.06, 0.19, 0.1, 0.6)],
				  flores=1, verdes=0, maduros=5, fruto=0.1, dentes=10, coroa=(0.028, 0.026)),
}


def montar_fase(nome: str, semente: int = 11) -> Malha:
	p = FASES[nome]
	rng = np.random.default_rng(semente)
	m = Malha()
	coroa(m, *p["coroa"])
	giro = rng.uniform(0, math.tau)
	altura_topo = 0.0
	for r, (quantas, alcance, altura, tam, inclinacao) in enumerate(p["aneis"]):
		deslocado = giro + (math.pi / quantas if r else 0.0)
		for i in range(quantas):
			ang = deslocado + math.tau * i / quantas + rng.uniform(-0.18, 0.18)
			folha_trifoliada(m, ang, inclinacao + rng.uniform(-0.06, 0.06), alcance * rng.uniform(0.9, 1.1),
							 altura * rng.uniform(0.9, 1.1), tam * rng.uniform(0.92, 1.06), rng.uniform(0, 1), rng, p["dentes"])
		altura_topo = max(altura_topo, altura)
	externo = p["aneis"][0]
	# Flores saem do meio, um pouco acima das folhas de dentro.
	for j in range(p["flores"]):
		ang = giro + math.tau * (j + 0.3) / max(p["flores"], 1) + rng.uniform(-0.3, 0.3)
		direcao = rot_y(np.array([1.0, 0.0, 0.0]), ang)
		fase = rng.uniform(0, 1)
		fim = direcao * externo[1] * 0.35 + np.array([0, altura_topo * 1.12, 0])
		pontos = curva([0, 0, 0], np.array([0, altura_topo * 0.8, 0]), fim, 4)
		esp = externo[3] * 0.045
		tubo(m, pontos, [esp, esp * 0.9, esp * 0.8, esp * 0.7], 4, uv_da_cor("haste"), (0.0, 0.6), fase)
		flor(m, fim, externo[3] * 0.4, fase)
	# Frutos pendem na borda de fora, entre as folhas do anel externo.
	frutos = [False] * p["verdes"] + [True] * p["maduros"]
	for j, maduro in enumerate(frutos):
		ang = giro + math.tau * (j + 0.5) / len(frutos) + rng.uniform(-0.2, 0.2)
		direcao = rot_y(np.array([1.0, 0.0, 0.0]), ang)
		fase = rng.uniform(0, 1)
		tam = p["fruto"] * rng.uniform(0.92, 1.08)
		# A câmera do jogo olha de cima: o fruto fica por cima da borda das
		# folhas de fora, deitado para fora, para o vermelho aparecer.
		pende = direcao * 0.9 + np.array([0.0, -0.75, 0.0])
		pende /= np.linalg.norm(pende)
		altura_fruto = max(tam * 1.0 * -pende[1] + 0.01, externo[2] * 1.0)
		fim = direcao * (externo[1] + externo[3] * 0.45) + np.array([0, altura_fruto, 0])
		meio = direcao * externo[1] * 0.45 + np.array([0, altura_fruto + externo[2] * 0.6, 0])
		pontos = curva([0, 0, 0], meio, fim, 4)
		esp = externo[3] * 0.05
		tubo(m, pontos, [esp, esp * 0.9, esp * 0.8, esp * 0.75], 4, uv_da_cor("haste"), (0.0, 0.35), fase)
		fruto(m, fim, pende, tam, maduro, fase)
	return m


# ---------------------------------------------------------------- GLB

def escrever_glb(m: Malha, nome_atlas: str, caminho: Path, nome: str):
	pos = np.asarray(m.pos, np.float32)
	uv = np.asarray(m.uv, np.float32)
	cor = np.clip(np.asarray(m.cor, np.float32), 0.0, 1.0)
	# Normais chapadas por triângulo.
	tri = pos.reshape(-1, 3, 3)
	n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
	comp = np.linalg.norm(n, axis=1, keepdims=True)
	n = n / np.where(comp == 0, 1, comp)
	normais = np.repeat(n, 3, axis=0).astype(np.float32)
	indices = np.arange(len(pos), dtype=np.uint32)
	cor8 = np.round(cor * 255).astype(np.uint8)

	blocos = []
	visoes = []
	acessores = []

	def adicionar(dados: bytes, alvo=None):
		while sum(len(b) for b in blocos) % 4:
			blocos.append(b"\x00")
		inicio = sum(len(b) for b in blocos)
		blocos.append(dados)
		v = {"buffer": 0, "byteOffset": inicio, "byteLength": len(dados)}
		if alvo:
			v["target"] = alvo
		visoes.append(v)
		return len(visoes) - 1

	def acessor(arr, tipo_comp, tipo, alvo, normalizado=False, minmax=False):
		vi = adicionar(arr.tobytes(), alvo)
		a = {"bufferView": vi, "componentType": tipo_comp, "count": int(arr.shape[0]), "type": tipo}
		if normalizado:
			a["normalized"] = True
		if minmax:
			a["min"] = arr.min(axis=0).tolist()
			a["max"] = arr.max(axis=0).tolist()
		acessores.append(a)
		return len(acessores) - 1

	a_pos = acessor(pos, 5126, "VEC3", 34962, minmax=True)
	a_nor = acessor(normais, 5126, "VEC3", 34962)
	a_uv = acessor(uv, 5126, "VEC2", 34962)
	a_cor = acessor(cor8, 5121, "VEC4", 34962, normalizado=True)
	a_idx = acessor(indices, 5125, "SCALAR", 34963)

	doc = {
		"asset": {"version": "2.0", "generator": "tools/modelos/gerar_morango.py"},
		"scene": 0,
		"scenes": [{"nodes": [0]}],
		"nodes": [{"name": nome, "mesh": 0}],
		"meshes": [{"name": nome, "primitives": [{
			"attributes": {"POSITION": a_pos, "NORMAL": a_nor, "TEXCOORD_0": a_uv, "COLOR_0": a_cor},
			"indices": a_idx, "material": 0}]}],
		"materials": [{"name": "morango", "doubleSided": True,
					   "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 1.0}}],
		"textures": [{"source": 0, "sampler": 0}],
		"samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}],
		"images": [{"name": "morango_atlas", "uri": nome_atlas}],
		"buffers": [{"byteLength": 0}],
		"bufferViews": visoes,
		"accessors": acessores,
	}
	binario = b"".join(blocos)
	while len(binario) % 4:
		binario += b"\x00"
	doc["buffers"][0]["byteLength"] = len(binario)
	js = json.dumps(doc, separators=(",", ":")).encode()
	while len(js) % 4:
		js += b" "
	total = 12 + 8 + len(js) + 8 + len(binario)
	with open(caminho, "wb") as f:
		f.write(struct.pack("<4sII", b"glTF", 2, total))
		f.write(struct.pack("<I4s", len(js), b"JSON"))
		f.write(js)
		f.write(struct.pack("<I4s", len(binario), b"BIN\x00"))
		f.write(binario)


def main():
	ap = argparse.ArgumentParser()
	ap.add_argument("--texturas", type=Path, default=None)
	ap.add_argument("--saida", type=Path, required=True)
	args = ap.parse_args()
	atlas = montar_atlas(args.texturas)
	args.saida.mkdir(parents=True, exist_ok=True)
	# O atlas fica ao lado dos GLBs, num arquivo só que as três fases usam.
	atlas.save(args.saida / NOME_ATLAS, "JPEG", quality=90)
	for fase, arquivo in (("broto", "morango_broto.glb"), ("jovem", "morango_jovem.glb"), ("maduro", "morango.glb")):
		m = montar_fase(fase)
		escrever_glb(m, NOME_ATLAS, args.saida / arquivo, "morango_" + fase)
		p = np.asarray(m.pos); r = np.hypot(p[:, 0], p[:, 2]).max()
		print(f"{arquivo}: {m.quantos()} triângulos, altura {p[:, 1].max():.3f} m, raio {r:.3f} m, y mínimo {p[:, 1].min():.3f}")


if __name__ == "__main__":
	main()
