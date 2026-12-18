#!/usr/bin/env python3
"""Gera por código os três modelos do morango (broto, jovem e maduro).

Sem Tripo: as três fases são montadas com as mesmas peças (folha, haste,
flor, fruto e coroa), a mesma paleta e a mesma textura, então parecem a mesma
planta crescendo. Não há monte de terra: a planta nasce no chão do canteiro.

O alvo é o conceito gerado no GPT (conceito_fases.png): folhas largas,
arredondadas e serrilhadas, abauladas como almofada, hastes grossas que saem
ruivas da coroa e ficam verdes, frutos lisos e gordos pendurados na borda e
flores brancas de cinco pétalas. Com menos folhas e menos hastes do que o
conceito, para a forma ler bem de longe.

Qualidade:
  - normais suaves dentro de cada peça (folha, haste, fruto, pétala), em vez
    das faces chapadas da primeira versão, para o sombreado toon dar a volta
    redonda do conceito;
  - folha em grade 7 x 16 com dobra na nervura, bordas caídas e ponta curvada;
  - fruto com 12 lados e 10 anéis.

A textura é um atlas de 1024 px montado a partir das imagens do GPT (folha,
fruto maduro e fruto verde), mais faixas em degradê para as hastes e uma
grade de cores lisas. O shader planta_toon satura as cores em 1,3 e clareia
em 1,05; o atlas já sai com essa conta desfeita, para a cor final no jogo
ficar a do conceito e não verde-limão.

Cada GLB leva:
  - malha indexada com normais suaves por peça;
  - COLOR_0 com a máscara de vento de planta_toon (R flexibilidade,
    G fase da folha, B fruto), igual ao que tools/gerar_mascara_vento.py grava;
  - o atlas como arquivo ao lado (morango_atlas.jpg), compartilhado pelas fases.

Uso:
  python3 tools/modelos/gerar_morango.py --texturas <pasta com textura_folha.png,
      textura_fruto.png, textura_fruto_verde.png> --saida assets/models/morango
"""

from __future__ import annotations

import argparse
import json
import math
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

# ---------------------------------------------------------------- atlas

LADO_ATLAS = 1024
NOME_ATLAS = "morango_atlas.jpg"
# Conta do shader planta_toon (saturacao e ganho), desfeita no atlas.
SATURACAO_SHADER = 1.3
GANHO_SHADER = 1.05

# Regiões do atlas, em UV do glTF (u para a direita, v para baixo).
REG_FOLHA = (0.0, 0.0, 0.5, 0.5)
REG_FRUTO = (0.5, 0.0, 1.0, 0.5)
REG_FRUTO_VERDE = (0.5, 0.5, 1.0, 1.0)
# Faixas em degradê (v de cima para baixo = da base para a ponta da haste).
REG_HASTE = (0.0, 0.5, 0.0625, 1.0)
REG_PEDUNCULO = (0.0625, 0.5, 0.125, 1.0)
# Cores lisas numa grade 4 x 4 em (0.125, 0.5)-(0.5, 1).
CORES = {
	"coroa": (120, 72, 50),
	"sepala": (92, 156, 52),
	"sepala_clara": (132, 186, 70),
	"petala": (252, 250, 242),
	"petala_base": (236, 238, 214),
	"miolo": (248, 196, 40),
	"miolo_escuro": (226, 160, 30),
	"verso_folha": (140, 190, 90),
}
NOMES_CORES = list(CORES.keys())
# Degradês das hastes: (posição 0..1 da base à ponta, cor).
DEGRADE_HASTE = [(0.0, (128, 66, 48)), (0.22, (150, 92, 58)), (0.5, (120, 150, 62)), (1.0, (112, 170, 64))]
DEGRADE_PEDUNCULO = [(0.0, (120, 150, 64)), (1.0, (100, 160, 60))]


def uv_da_cor(nome: str) -> tuple[float, float]:
	i = NOMES_CORES.index(nome)
	col, lin = i % 4, i // 4
	lado = 0.375 / 4
	return (0.125 + (col + 0.5) * lado, 0.5 + (lin + 0.5) * 0.125)


def uv_degrade(regiao, s: float) -> tuple[float, float]:
	u0, v0, u1, v1 = regiao
	s = min(max(s, 0.0), 1.0)
	return ((u0 + u1) / 2, v0 + (0.02 + 0.96 * s) * (v1 - v0))


def _cor_degrade(pontos, s):
	for (s0, c0), (s1, c1) in zip(pontos, pontos[1:]):
		if s <= s1:
			k = (s - s0) / max(s1 - s0, 1e-6)
			return tuple(int(round(a + (b - a) * k)) for a, b in zip(c0, c1))
	return pontos[-1][1]


def desfazer_shader(img: Image.Image) -> Image.Image:
	"""Tira a saturação e o ganho que o shader vai pôr de volta."""
	a = np.asarray(img, np.float32) / 255.0
	a = a / GANHO_SHADER
	lum = (a * np.array([0.299, 0.587, 0.114], np.float32)).sum(axis=2, keepdims=True)
	a = lum + (a - lum) / SATURACAO_SHADER
	return Image.fromarray(np.clip(a * 255.0 + 0.5, 0, 255).astype(np.uint8))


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

	colar("textura_folha.png", REG_FOLHA, (100, 168, 52))
	colar("textura_fruto.png", REG_FRUTO, (222, 48, 50))
	colar("textura_fruto_verde.png", REG_FRUTO_VERDE, (196, 220, 150))
	desenho = ImageDraw.Draw(atlas)
	for regiao, pontos in ((REG_HASTE, DEGRADE_HASTE), (REG_PEDUNCULO, DEGRADE_PEDUNCULO)):
		x0, x1 = int(regiao[0] * LADO_ATLAS), int(regiao[2] * LADO_ATLAS) - 1
		y0, y1 = int(regiao[1] * LADO_ATLAS), int(regiao[3] * LADO_ATLAS)
		for y in range(y0, y1):
			s = ((y - y0) / (y1 - y0) - 0.02) / 0.96
			desenho.line([(x0, y), (x1, y)], fill=_cor_degrade(pontos, min(max(s, 0.0), 1.0)))
	lado = int(0.375 / 4 * LADO_ATLAS)
	alto = int(0.125 * LADO_ATLAS)
	for i, nome in enumerate(NOMES_CORES):
		col, lin = i % 4, i // 4
		x0, y0 = int(0.125 * LADO_ATLAS) + col * lado, meio + lin * alto
		desenho.rectangle([x0, y0, x0 + lado - 1, y0 + alto - 1], fill=CORES[nome])
	return desfazer_shader(atlas)


# ---------------------------------------------------------------- malha

class Malha:
	"""Malha indexada. Cada peça cria os próprios vértices, então as normais
	saem suaves dentro da peça e com quina entre peças diferentes."""

	def __init__(self):
		self.pos: list = []
		self.uv: list = []
		self.cor: list = []
		self.peca: list = []
		self.idx: list = []
		self._peca = 0

	def nova_peca(self):
		self._peca += 1

	def v(self, p, uv, cor) -> int:
		self.pos.append(np.asarray(p, float))
		self.uv.append(uv)
		self.cor.append(cor)
		self.peca.append(self._peca)
		return len(self.pos) - 1

	def tri(self, a, b, c):
		self.idx += [a, b, c]

	def quad(self, a, b, c, d):
		"""a-b em baixo, d-c em cima (sentido anti-horário visto de fora)."""
		self.tri(a, b, c)
		self.tri(a, c, d)

	def quantos(self) -> int:
		return len(self.idx) // 3

	def normais(self) -> np.ndarray:
		pos = np.asarray(self.pos)
		idx = np.asarray(self.idx).reshape(-1, 3)
		n = np.cross(pos[idx[:, 1]] - pos[idx[:, 0]], pos[idx[:, 2]] - pos[idx[:, 0]])
		acc = np.zeros_like(pos)
		for k in range(3):
			np.add.at(acc, idx[:, k], n)
		# Costuras de UV (mesma posição, mesma peça): mesma normal.
		chave = {}
		for i, p in enumerate(pos):
			chave.setdefault((self.peca[i], *np.round(p, 6)), []).append(i)
		for grupo in chave.values():
			if len(grupo) > 1:
				acc[grupo] = acc[grupo].sum(axis=0)
		comp = np.linalg.norm(acc, axis=1, keepdims=True)
		return acc / np.where(comp == 0, 1, comp)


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


def bezier(p0, p1, p2, p3, passos):
	"""Bézier cúbica."""
	p0, p1, p2, p3 = (np.asarray(p, float) for p in (p0, p1, p2, p3))
	return [((1 - t) ** 3) * p0 + 3 * ((1 - t) ** 2) * t * p1 + 3 * (1 - t) * t * t * p2 + (t ** 3) * p3
			for t in np.linspace(0.0, 1.0, passos)]


def tubo(m: Malha, pontos, raios, lados, regiao, flex, fase, fruto=0.0):
	"""Haste redonda e lisa por uma lista de pontos, com o degradê da região."""
	m.nova_peca()
	if m.nivel:
		# Conserva os encaixes e o arco do pedúnculo dos frutos.
		amostras = (4, 3, 3)[m.nivel - 1] if len(pontos) == 8 else (3, 2, 2)[m.nivel - 1]
		ids = np.linspace(0, len(pontos) - 1, amostras).round().astype(int)
		pontos, raios = [pontos[i] for i in ids], [raios[i] for i in ids]
		lados = 3
	n = len(pontos)
	# Quadro que gira pouco ao longo da curva (transporte paralelo).
	x, y, _ = base_ortonormal(np.asarray(pontos[1]) - np.asarray(pontos[0]))
	aneis = []
	for i, p in enumerate(pontos):
		if i == 0:
			d = np.asarray(pontos[1]) - np.asarray(pontos[0])
		elif i == n - 1:
			d = np.asarray(pontos[i]) - np.asarray(pontos[i - 1])
		else:
			d = np.asarray(pontos[i + 1]) - np.asarray(pontos[i - 1])
		d = d / np.linalg.norm(d)
		x = x - d * np.dot(x, d)
		x /= np.linalg.norm(x)
		y = np.cross(d, x)
		s = i / (n - 1)
		f = flex[0] + (flex[1] - flex[0]) * s
		uv = uv_degrade(regiao, s)
		aneis.append([m.v(np.asarray(p) + raios[i] * (math.cos(2 * math.pi * k / lados) * x + math.sin(2 * math.pi * k / lados) * y),
						  uv, (f, fase, fruto, 1.0)) for k in range(lados)])
	for i in range(n - 1):
		for k in range(lados):
			a, b = aneis[i][k], aneis[i][(k + 1) % lados]
			c, d = aneis[i + 1][(k + 1) % lados], aneis[i + 1][k]
			m.quad(a, b, c, d)


# ---------------------------------------------------------------- folha

DENTES = 7  # dentes de cada lado da folha


def largura_folha(t: float) -> float:
	"""Meia largura da folha (0..~0.5) ao longo da nervura, t de 0 (base) a 1
	(ponta). Ovalada, mais larga perto de 40 % do comprimento, como a textura."""
	if t <= 0.0 or t >= 1.0:
		return 0.0
	base = math.sin(math.pi * t ** 0.8) ** 0.55
	# Base arredondada (não em cunha): sobe rápido no começo.
	base *= min(1.0, 0.45 + 2.5 * t)
	return 0.5 * base


def serrilha(t: float) -> float:
	"""Fator da borda: dentes arredondados depois da base."""
	if t < 0.12:
		return 1.0
	fase = (t - 0.12) / 0.88 * DENTES
	dente = 1.0 - abs((fase % 1.0) * 2.0 - 1.0)  # 0 no vale, 1 na ponta
	return 0.93 + 0.07 * dente ** 1.6


def folha(m: Malha, origem, direcao, comprimento, largura, fase, flex_base=0.45,
		  abaulado=0.22, caida=0.18, torcao=0.0):
	"""Folha inteira (sem folíolos), abaulada: dobra para cima na nervura,
	bordas caídas como almofada e ponta curvada para baixo."""
	m.nova_peca()
	d = np.asarray(direcao, float)
	d /= np.linalg.norm(d)
	cima = np.array([0.0, 1.0, 0.0])
	lat = np.cross(cima, d)
	if np.linalg.norm(lat) < 1e-6:
		lat = np.array([1.0, 0.0, 0.0])
	lat /= np.linalg.norm(lat)
	n = np.cross(d, lat)
	# Torção leve em volta da nervura.
	lat, n = lat * math.cos(torcao) + n * math.sin(torcao), n * math.cos(torcao) - lat * math.sin(torcao)

	linhas = (16, 5, 3, 2)[m.nivel]  # ao longo da nervura (≈ 2 por dente)
	colunas = (3, 1, 1, 1)[m.nivel]  # de cada lado
	u0, v0, u1, v1 = REG_FOLHA
	grade = []
	for i in range(linhas + 1):
		t = i / linhas
		w = largura_folha(t) * serrilha(t)
		linha = []
		for j in range(-colunas, colunas + 1):
			s = j / colunas  # -1..1 de borda a borda
			# Altura: sobe da nervura (dobra em V suave), cai nas bordas
			# (almofada) e cai na ponta.
			h = (0.10 * abs(s) - abaulado * s * s) * w * 2.0 - caida * t * t
			p = np.asarray(origem) + comprimento * t * d + largura * s * w * lat + comprimento * h * n
			# UV: o contorno da textura (folha em pé, ponta em cima).
			uu = u0 + (0.5 + s * w * 0.74) * (u1 - u0)
			vv = v0 + (0.97 - t * 0.93) * (v1 - v0)
			f = min(1.0, flex_base + (1.0 - flex_base) * t * (0.7 + 0.3 * abs(s)))
			linha.append(m.v(p, (uu, vv), (f, fase, 0.0, 1.0)))
		grade.append(linha)
	for i in range(linhas):
		for j in range(2 * colunas):
			m.quad(grade[i][j], grade[i][j + 1], grade[i + 1][j + 1], grade[i + 1][j])


def folha_com_haste(m: Malha, angulo, alcance, altura, comprimento, inclinacao, fase, rng,
					raio_haste, origem_raio=0.012):
	"""Haste grossa saindo da coroa em arco e uma folha na ponta, aberta para
	fora e levantada `inclinacao` rad do chão."""
	direcao = rot_y(np.array([1.0, 0.0, 0.0]), angulo)
	cima = np.array([0.0, 1.0, 0.0])
	inicio = direcao * origem_raio
	fim = direcao * alcance + cima * altura
	# Sobe quase reta e só no fim abre para fora.
	pontos = bezier(inicio, inicio + cima * altura * 0.55, fim - direcao * alcance * 0.35 - cima * altura * 0.05, fim, 7)
	raios = [raio_haste * (1.25 - 0.45 * s) for s in np.linspace(0, 1, 7)]
	tubo(m, pontos, raios, 7, REG_HASTE, (0.0, 0.4), fase)
	d = direcao * math.cos(inclinacao) + cima * math.sin(inclinacao)
	largura = comprimento * rng.uniform(0.9, 1.0)
	folha(m, fim - d * comprimento * 0.02, d, comprimento, largura, fase,
		  abaulado=rng.uniform(0.18, 0.26), caida=rng.uniform(0.14, 0.24), torcao=rng.uniform(-0.12, 0.12))


# ---------------------------------------------------------------- fruto, flor, coroa

# Perfil do morango: (t do cálice à ponta, raio relativo ao comprimento).
PERFIL_FRUTO = [(0.0, 0.0), (0.015, 0.2), (0.06, 0.36), (0.16, 0.45), (0.3, 0.47),
				(0.46, 0.43), (0.62, 0.35), (0.78, 0.24), (0.91, 0.12), (1.0, 0.0)]


def fruto(m: Malha, topo, direcao, tamanho, maduro: bool, fase):
	"""Morango liso pendurado: anéis do cálice até a ponta + cálice em estrela."""
	m.nova_peca()
	x, y, d = base_ortonormal(direcao)
	lados = (12, 7, 5, 4)[m.nivel]
	u0, v0, u1, v1 = REG_FRUTO if maduro else REG_FRUTO_VERDE
	cor = (0.35, fase, 1.0, 1.0)
	aneis = []
	perfil = (range(10), (0, 2, 4, 6, 9), (0, 3, 5, 9), (0, 4, 9))[m.nivel]
	for indice in perfil:
		t, r = PERFIL_FRUTO[indice]
		vv = v0 + (0.04 + t * 0.92) * (v1 - v0)
		if r == 0.0:
			aneis.append([m.v(np.asarray(topo) + tamanho * t * d, ((u0 + u1) / 2, vv), cor)])
			continue
		anel = []
		for k in range(lados + 1):
			a = 2 * math.pi * k / lados
			p = np.asarray(topo) + tamanho * (t * d + r * (math.cos(a) * x + math.sin(a) * y))
			anel.append(m.v(p, (u0 + 0.04 * (u1 - u0) + (k / lados) * 0.92 * (u1 - u0), vv), cor))
		aneis.append(anel)
	for i in range(len(aneis) - 1):
		a_, b_ = aneis[i], aneis[i + 1]
		for k in range(lados):
			if len(a_) == 1:
				m.tri(a_[0], b_[k + 1], b_[k])
			elif len(b_) == 1:
				m.tri(a_[k], a_[k + 1], b_[0])
			else:
				m.quad(a_[k], a_[k + 1], b_[k + 1], b_[k])
	# Cálice: estrela de 7 sépalas deitadas sobre o ombro do fruto.
	n_sep = 7
	cor_c = (0.4, fase, 0.0, 1.0)
	base_c = np.asarray(topo) + tamanho * 0.02 * d
	for k in range(n_sep):
		m.nova_peca()
		a = 2 * math.pi * k / n_sep + 0.2
		radial = math.cos(a) * x + math.sin(a) * y
		lado_v = -math.sin(a) * x + math.cos(a) * y
		if m.nivel:
			uv = uv_da_cor("sepala_clara")
			meio = base_c + radial * tamanho * 0.08
			m.tri(m.v(meio - lado_v * tamanho * 0.12, uv, cor_c),
				  m.v(meio + lado_v * tamanho * 0.12, uv, cor_c),
				  m.v(base_c + radial * tamanho * 0.64, uv, cor_c))
			continue
		pts = []
		for i, (t, w) in enumerate(((0.0, 0.07), (0.3, 0.1), (0.62, 0.075), (0.88, 0.03))):
			# Sai do centro, encosta no ombro e a ponta levanta um pouco.
			alc = tamanho * (0.08 + t * 0.5)
			desce = tamanho * (0.02 + 0.13 * t - 0.16 * t ** 3)
			centro = base_c + radial * alc + d * desce
			uvc = uv_da_cor("sepala") if i < 2 else uv_da_cor("sepala_clara")
			pts.append((m.v(centro + lado_v * tamanho * w, uvc, cor_c),
						m.v(centro - d * tamanho * 0.025, uvc, cor_c),
						m.v(centro - lado_v * tamanho * w, uvc, cor_c)))
		ponta = m.v(base_c + radial * tamanho * 0.64, uv_da_cor("sepala_clara"), cor_c)
		for i in range(len(pts) - 1):
			(e0, c0, d0), (e1, c1, d1) = pts[i], pts[i + 1]
			m.quad(c0, e0, e1, c1)
			m.quad(d0, c0, c1, d1)
		e, c, dd = pts[-1]
		m.tri(c, e, ponta)
		m.tri(dd, c, ponta)


def flor(m: Malha, centro, normal, tamanho, fase):
	"""Cinco pétalas redondas um pouco em concha e o miolo amarelo em domo."""
	x, y, d = base_ortonormal(normal)
	cor = (0.6, fase, 0.0, 1.0)
	c = np.asarray(centro)
	for k in range(5):
		m.nova_peca()
		a = 2 * math.pi * k / 5
		r = math.cos(a) * x + math.sin(a) * y
		l = -math.sin(a) * x + math.cos(a) * y
		if m.nivel:
			uv = uv_da_cor("petala")
			m.tri(m.v(c, uv, cor), m.v(c + tamanho * (0.76 * r - 0.28 * l + 0.1 * d), uv, cor),
				  m.v(c + tamanho * (0.76 * r + 0.28 * l + 0.1 * d), uv, cor))
			continue
		base = m.v(c + tamanho * (0.1 * r - 0.02 * d), uv_da_cor("petala_base"), cor)
		borda = []
		for j in range(9):
			# Pétala quase redonda: centro a 0.52 do miolo, raio ~0.3.
			b = math.pi * (-0.62 + 1.24 * j / 8)
			px = 0.52 + 0.3 * math.cos(b)
			py = 0.33 * math.sin(b)
			# Concha: as bordas sobem.
			alt = 0.05 + 0.1 * (px - 0.2) + 0.09 * abs(math.sin(b))
			borda.append(m.v(c + tamanho * (px * r + py * l + alt * d), uv_da_cor("petala"), cor))
		meio = m.v(c + tamanho * (0.45 * r + 0.06 * d), uv_da_cor("petala"), cor)
		for j in range(8):
			m.tri(meio, borda[j], borda[j + 1])
		m.tri(base, borda[0], meio)
		m.tri(base, meio, borda[-1])
	if m.nivel:
		uv = uv_da_cor("miolo")
		m.quad(*(m.v(c + tamanho * (0.22 * eixo + 0.14 * d), uv, cor) for eixo in (x, y, -x, -y)))
		return
	# Miolo em domo.
	m.nova_peca()
	aneis = []
	for i, (rr, hh) in enumerate(((0.22, 0.02), (0.18, 0.1), (0.1, 0.15))):
		uvm = uv_da_cor("miolo_escuro") if i == 0 else uv_da_cor("miolo")
		aneis.append([m.v(c + tamanho * (rr * (math.cos(2 * math.pi * k / 10) * x + math.sin(2 * math.pi * k / 10) * y) + hh * d), uvm, cor)
					  for k in range(10)])
	topo = m.v(c + tamanho * 0.17 * d, uv_da_cor("miolo"), cor)
	for i in range(len(aneis) - 1):
		for k in range(10):
			m.quad(aneis[i][k], aneis[i][(k + 1) % 10], aneis[i + 1][(k + 1) % 10], aneis[i + 1][k])
	for k in range(10):
		m.tri(aneis[-1][k], aneis[-1][(k + 1) % 10], topo)


def coroa(m: Malha, raio, altura):
	"""Coroa ruiva em domo baixo, de onde saem as hastes."""
	m.nova_peca()
	uvc = uv_da_cor("coroa")
	cor = (0.0, 0.0, 0.0, 1.0)
	lados = 9
	aneis = []
	for rr, hh in ((1.0, -0.2), (0.95, 0.35), (0.6, 0.85)):
		aneis.append([m.v((math.cos(2 * math.pi * k / lados) * raio * rr, altura * hh, math.sin(2 * math.pi * k / lados) * raio * rr), uvc, cor)
					  for k in range(lados)])
	topo = m.v((0.0, altura, 0.0), uvc, cor)
	for i in range(len(aneis) - 1):
		for k in range(lados):
			a, b = aneis[i][k], aneis[i][(k + 1) % lados]
			m.quad(b, a, aneis[i + 1][k], aneis[i + 1][(k + 1) % lados])
	for k in range(lados):
		m.tri(aneis[-1][(k + 1) % lados], aneis[-1][k], topo)


# ---------------------------------------------------------------- fases

# Medidas em metros (a planta madura cabe na casa de 0,67 m de um canteiro
# 3 x 3; o jogo reescala pela altura de cada fase, então valem as proporções).
# Cada anel de folhas: (quantas, alcance da haste, altura da haste,
# comprimento da folha, inclinação da folha em rad).
FASES = {
	"broto": dict(
		aneis=[(2, 0.02, 0.04, 0.042, 0.3), (1, 0.004, 0.07, 0.046, 1.1)],
		raio_haste=0.0042, flores=0, verdes=0, maduros=0, fruto=0.0, coroa=(0.011, 0.009)),
	"jovem": dict(
		aneis=[(4, 0.04, 0.045, 0.095, 0.3), (2, 0.02, 0.085, 0.085, 0.8)],
		raio_haste=0.0058, flores=2, verdes=1, maduros=0, fruto=0.046, coroa=(0.02, 0.018)),
	"maduro": dict(
		aneis=[(4, 0.055, 0.06, 0.108, 0.3), (3, 0.026, 0.115, 0.093, 0.8)],
		raio_haste=0.0072, flores=1, verdes=0, maduros=4, fruto=0.084, coroa=(0.026, 0.022)),
}


def montar_fase(nome: str, semente: int = 5, nivel: int = 0) -> Malha:
	p = FASES[nome]
	rng = np.random.default_rng(semente)
	m = Malha()
	m.nivel = nivel
	if not nivel:
		coroa(m, *p["coroa"])
	giro = rng.uniform(0, math.tau)
	cima = np.array([0.0, 1.0, 0.0])
	for r, (quantas, alcance, altura, comp, inclinacao) in enumerate(p["aneis"]):
		deslocado = giro + (math.pi / quantas if r else 0.0)
		for i in range(quantas):
			ang = deslocado + math.tau * i / quantas + rng.uniform(-0.15, 0.15)
			folha_com_haste(m, ang, alcance * rng.uniform(0.92, 1.08), altura * rng.uniform(0.92, 1.08),
							comp * rng.uniform(0.94, 1.06), inclinacao + rng.uniform(-0.06, 0.06),
							rng.uniform(0, 1), rng, p["raio_haste"], p["coroa"][0] * 0.5)
	externo = p["aneis"][0]
	interno = p["aneis"][-1]
	# Flores saem do meio, acima das folhas de dentro, viradas para cima e
	# um pouco para fora (aparecem na câmera de cima).
	for j in range(p["flores"]):
		ang = giro + math.tau * (j + 0.25) / max(p["flores"], 1) + rng.uniform(-0.3, 0.3)
		direcao = rot_y(np.array([1.0, 0.0, 0.0]), ang)
		fase = rng.uniform(0, 1)
		alto = interno[2] + interno[3] * 0.55 * math.sin(interno[4]) + 0.012
		fim = direcao * externo[1] * (0.3 + 0.35 * j) + cima * alto
		pontos = bezier(direcao * 0.004, cima * alto * 0.5, fim - cima * alto * 0.2, fim, 6)
		raio = p["raio_haste"] * 0.7
		tubo(m, pontos, [raio * (1.1 - 0.3 * s) for s in np.linspace(0, 1, 6)], 6, REG_PEDUNCULO, (0.0, 0.6), fase)
		flor(m, fim, cima * 1.0 + direcao * 0.25, externo[3] * 0.4, fase)
	# Frutos pendem na borda de fora, entre as folhas do anel externo, numa
	# haste que sobe por dentro e desce em arco por cima das folhas.
	frutos = [False] * p["verdes"] + [True] * p["maduros"]
	for j, maduro in enumerate(frutos):
		# Mesmo o fruto verde solitário ocupa uma lacuna entre duas folhas.
		espaco = j + 0.5 if maduro else 1.5
		ang = giro + math.tau * espaco / externo[0] + rng.uniform(-0.15, 0.15)
		direcao = rot_y(np.array([1.0, 0.0, 0.0]), ang)
		fase = rng.uniform(0, 1)
		tam = p["fruto"] * rng.uniform(0.94, 1.06)
		alcance_folha = externo[1] + externo[3] * 0.85
		pende = direcao * 0.62 + np.array([0.0, -0.78, 0.0])
		pende /= np.linalg.norm(pende)
		raio_fim = alcance_folha * (0.88 if maduro else 0.85)
		altura_fim = max(externo[2] * 0.85, tam * 1.04)
		fim = direcao * raio_fim + cima * altura_fim
		pico = altura_fim + externo[2] * 0.45
		pontos = bezier(direcao * 0.006, cima * pico * 0.9 + direcao * raio_fim * 0.15,
						direcao * raio_fim * 0.8 + cima * pico, fim, 8)
		raio = p["raio_haste"] * 0.8
		tubo(m, pontos, [raio * (1.15 - 0.35 * s) for s in np.linspace(0, 1, 8)], 6, REG_HASTE, (0.0, 0.35), fase)
		fruto(m, fim, pende, tam, maduro, fase)
	return m


# ---------------------------------------------------------------- GLB

def escrever_glb(m: Malha, nome_atlas: str, caminho: Path, nome: str):
	pos = np.asarray(m.pos, np.float32)
	uv = np.asarray(m.uv, np.float32)
	cor = np.clip(np.asarray(m.cor, np.float32), 0.0, 1.0)
	normais = m.normais().astype(np.float32)
	indices = np.asarray(m.idx, dtype=np.uint16)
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
	a_idx = acessor(indices, 5123, "SCALAR", 34963)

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
	ap.add_argument("--semente", type=int, default=5)
	args = ap.parse_args()
	caminho = args.saida / NOME_ATLAS
	args.saida.mkdir(parents=True, exist_ok=True)
	# O atlas fica ao lado dos GLBs, num arquivo só que as três fases usam.
	if args.texturas or not caminho.exists():
		montar_atlas(args.texturas).save(caminho, "JPEG", quality=90)
	for nivel, faixa in enumerate(("perto", "intermediario", "distante"), 1):
		m = montar_fase("maduro", args.semente, nivel)
		nome = "morango_" + faixa
		escrever_glb(m, NOME_ATLAS, args.saida / (nome + ".glb"), nome)
		print(f"{nome}: {m.quantos()} tri")
	for fase, arquivo in (("broto", "morango_broto.glb"), ("jovem", "morango_jovem.glb"), ("maduro", "morango.glb")):
		m = montar_fase(fase, args.semente)
		escrever_glb(m, NOME_ATLAS, args.saida / arquivo, "morango_" + fase)
		p = np.asarray(m.pos); r = np.hypot(p[:, 0], p[:, 2]).max()
		print(f"{arquivo}: {m.quantos()} triângulos, {len(p)} vértices, altura {p[:, 1].max():.3f} m, raio {r:.3f} m, y mínimo {p[:, 1].min():.3f}")


if __name__ == "__main__":
	main()
