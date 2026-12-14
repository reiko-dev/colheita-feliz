"""Peças comuns para modelar plantas por código (sem Tripo nem Blender).

Usado por tools/modelos/gerar_culturas.py (e no mesmo espírito de
gerar_morango.py). Tudo em numpy; o GLB sai escrito à mão.

Ideias que valem para todas as culturas:
  - malha indexada; cada peça tem os próprios vértices, então as normais
    saem suaves dentro da peça e com quina entre peças;
  - COLOR_0 é a máscara de vento do shader planta_toon (R flexibilidade,
    G fase da folha, B fruto);
  - um atlas de 1024 px por cultura: folha do GPT em (0,0)-(.5,.5), duas
    peles do GPT (fruto, raiz, espiga...) nos outros quadrantes de cima e
    de baixo à direita, faixas de degradê para hastes e uma grade de cores
    lisas; o atlas já desfaz a saturação 1,3 e o ganho 1,05 do shader.
"""

from __future__ import annotations

import json
import math
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

LADO_ATLAS = 1024
SATURACAO_SHADER = 1.3
GANHO_SHADER = 1.05

REG_FOLHA = (0.0, 0.0, 0.5, 0.5)
REG_PELE = (0.5, 0.0, 1.0, 0.5)
REG_PELE2 = (0.5, 0.5, 1.0, 1.0)
# Quatro faixas de degradê em (0, .5)-(.125, 1), cada uma com 1/32 de largura.
LARGURA_FAIXA = 0.125 / 4


def reg_faixa(i: int):
	return (i * LARGURA_FAIXA, 0.5, (i + 1) * LARGURA_FAIXA, 1.0)


class Atlas:
	"""Monta o atlas e diz onde cada coisa está.

	cores: nome -> (r, g, b), até 16, numa grade 4 x 4 em (.125,.5)-(.5,1).
	faixas: nome -> [(posição 0..1, (r, g, b)), ...], até 4.
	peles: arquivo do GPT para REG_PELE e REG_PELE2 (ou None) e a cor lisa
	de reserva.
	"""

	def __init__(self, cores: dict, faixas: dict, pele=None, pele2=None, folha_lisa=(100, 168, 52), sulco=0.0, pele_sat=1.0, pele_luz=1.0, folha_img=None, pele2_img=None, fundo_cores=None):
		assert len(cores) <= 16 and len(faixas) <= 4
		self.cores = dict(cores)
		self.nomes_cores = list(cores)
		self.faixas = dict(faixas)
		self.nomes_faixas = list(faixas)
		# Cor do fundo da grade de cores (casas sem cor): sem ela o fundo é
		# preto e, de longe (mipmap), vaza na faixa de degradê vizinha.
		self.fundo_cores = fundo_cores
		self.pele = pele  # (arquivo, cor lisa)
		self.pele2 = pele2
		self.folha_lisa = folha_lisa
		# sulco: escurece as beiradas esquerda e direita das peles (gomos da
		# abóbora mapeados um por um com uv_por_gomo).
		self.sulco = sulco
		# Ajuste da primeira pele (saturação e brilho), para casar a cor do GPT
		# com o conceito depois do shader.
		self.pele_sat, self.pele_luz = pele_sat, pele_luz
		# folha_img: função que devolve a imagem da folha feita por código
		# (ocupa a região toda, sem fundo para preencher).
		self.folha_img = folha_img
		self.pele2_img = pele2_img

	def cor(self, nome: str):
		i = self.nomes_cores.index(nome)
		col, lin = i % 4, i // 4
		return (0.125 + (col + 0.5) * 0.375 / 4, 0.5 + (lin + 0.5) * 0.125)

	def faixa(self, nome: str):
		return reg_faixa(self.nomes_faixas.index(nome))

	def montar(self, pasta: Path | None, arquivo_folha="textura_folha.png") -> Image.Image:
		atlas = Image.new("RGB", (LADO_ATLAS, LADO_ATLAS), (0, 0, 0))
		meio = LADO_ATLAS // 2

		def colar(nome, regiao, cor_lisa):
			x0, y0 = int(regiao[0] * LADO_ATLAS), int(regiao[1] * LADO_ATLAS)
			caminho = pasta / nome if (pasta and nome) else None
			if caminho and caminho.exists():
				img = Image.open(caminho).convert("RGB").resize((meio, meio), Image.LANCZOS)
			else:
				img = Image.new("RGB", (meio, meio), cor_lisa)
			atlas.paste(img, (x0, y0))

		if self.folha_img:
			atlas.paste(self.folha_img(meio).convert("RGB").resize((meio, meio), Image.LANCZOS), (0, 0))
		else:
			colar(arquivo_folha, REG_FOLHA, self.folha_lisa)
			# Fundo da folha (verde escuro) vira a cor da folha ao redor: assim o
			# recorte da malha pode passar um pouco do contorno (lóbulos) sem
			# mostrar manchas escuras.
			x1 = int(REG_FOLHA[2] * LADO_ATLAS)
			atlas.paste(preencher_fundo(atlas.crop((0, 0, x1, x1))), (0, 0))
		for reg, pele in ((REG_PELE, self.pele), (REG_PELE2, self.pele2)):
			if reg == REG_PELE2 and self.pele2_img:
				atlas.paste(self.pele2_img(meio).convert("RGB").resize((meio, meio), Image.LANCZOS),
							(int(reg[0] * LADO_ATLAS), int(reg[1] * LADO_ATLAS)))
				continue
			if pele:
				colar(pele[0], reg, pele[1])
				if reg == REG_PELE and (self.pele_sat != 1.0 or self.pele_luz != 1.0):
					x0, y0 = int(reg[0] * LADO_ATLAS), int(reg[1] * LADO_ATLAS)
					bloco = np.asarray(atlas.crop((x0, y0, x0 + meio, y0 + meio)), np.float32)
					lum = (bloco * np.array([0.299, 0.587, 0.114], np.float32)).sum(axis=2, keepdims=True)
					bloco = (lum + (bloco - lum) * self.pele_sat) * self.pele_luz
					atlas.paste(Image.fromarray(np.clip(bloco, 0, 255).astype(np.uint8)), (x0, y0))
				if self.sulco:
					x0, y0 = int(reg[0] * LADO_ATLAS), int(reg[1] * LADO_ATLAS)
					bloco = np.asarray(atlas.crop((x0, y0, x0 + meio, y0 + meio)), np.float32)
					xs = (np.arange(meio) + 0.5) / meio
					fator = 1.0 - self.sulco * (1.0 - np.sin(np.pi * xs)) ** 2.5
					bloco *= fator[None, :, None]
					atlas.paste(Image.fromarray(np.clip(bloco, 0, 255).astype(np.uint8)), (x0, y0))
		desenho = ImageDraw.Draw(atlas)
		if self.fundo_cores:
			desenho.rectangle([int(0.125 * LADO_ATLAS), meio, meio - 1, LADO_ATLAS - 1], fill=self.fundo_cores)
		for i, nome in enumerate(self.nomes_faixas):
			pontos = self.faixas[nome]
			r = reg_faixa(i)
			x0, x1 = int(r[0] * LADO_ATLAS), int(r[2] * LADO_ATLAS) - 1
			y0, y1 = int(r[1] * LADO_ATLAS), int(r[3] * LADO_ATLAS)
			for y in range(y0, y1):
				s = min(max(((y - y0) / (y1 - y0) - 0.02) / 0.96, 0.0), 1.0)
				desenho.line([(x0, y), (x1, y)], fill=_cor_degrade(pontos, s))
		lado = int(0.375 / 4 * LADO_ATLAS)
		alto = int(0.125 * LADO_ATLAS)
		for i, nome in enumerate(self.nomes_cores):
			col, lin = i % 4, i // 4
			x0, y0 = int(0.125 * LADO_ATLAS) + col * lado, meio + lin * alto
			desenho.rectangle([x0, y0, x0 + lado - 1, y0 + alto - 1], fill=self.cores[nome])
		return desfazer_shader(atlas)


def preencher_fundo(img: Image.Image) -> Image.Image:
	from PIL import ImageFilter
	a = np.asarray(img, np.float32)
	fundo = np.median(np.concatenate([a[:8, :8].reshape(-1, 3), a[:8, -8:].reshape(-1, 3)]), axis=0)
	folha_m = (np.linalg.norm(a - fundo, axis=2) > 38).astype(np.float32)
	pesos = Image.fromarray((folha_m * 255).astype(np.uint8))
	cor = Image.fromarray(np.clip(a * folha_m[..., None], 0, 255).astype(np.uint8))
	soma_c = np.zeros_like(a)
	soma_p = np.zeros(folha_m.shape, np.float32)
	for raio in (4, 12, 32, 80):
		c = np.asarray(cor.filter(ImageFilter.GaussianBlur(raio)), np.float32)
		p = np.asarray(pesos.filter(ImageFilter.GaussianBlur(raio)), np.float32) / 255.0
		falta = (soma_p < 0.05) & (p > 0.02)
		soma_c[falta] = c[falta] / p[falta, None] * 1.0
		soma_p[falta] = 1.0
	saida = np.where(folha_m[..., None] > 0.5, a, np.where(soma_p[..., None] > 0, soma_c * 0.9, a))
	return Image.fromarray(np.clip(saida, 0, 255).astype(np.uint8))


def uv_degrade(regiao, s: float):
	u0, v0, u1, v1 = regiao
	s = min(max(s, 0.0), 1.0)
	return ((u0 + u1) / 2, v0 + (0.02 + 0.96 * s) * (v1 - v0))


def _cor_degrade(pontos, s):
	if len(pontos) == 1:
		return pontos[0][1]
	for (s0, c0), (s1, c1) in zip(pontos, pontos[1:]):
		if s <= s1:
			k = (s - s0) / max(s1 - s0, 1e-6)
			return tuple(int(round(a + (b - a) * k)) for a, b in zip(c0, c1))
	return pontos[-1][1]


def desfazer_shader(img: Image.Image) -> Image.Image:
	a = np.asarray(img, np.float32) / 255.0
	a = a / GANHO_SHADER
	lum = (a * np.array([0.299, 0.587, 0.114], np.float32)).sum(axis=2, keepdims=True)
	a = lum + (a - lum) / SATURACAO_SHADER
	return Image.fromarray(np.clip(a * 255.0 + 0.5, 0, 255).astype(np.uint8))


# ---------------------------------------------------------------- malha

class Malha:
	def __init__(self):
		self.pos, self.uv, self.cor, self.peca, self.idx = [], [], [], [], []
		self._peca = 0

	def nova_peca(self):
		self._peca += 1

	def v(self, p, uv, cor) -> int:
		self.pos.append(np.asarray(p, float))
		self.uv.append(tuple(uv))
		self.cor.append(tuple(cor))
		self.peca.append(self._peca)
		return len(self.pos) - 1

	def tri(self, a, b, c):
		self.idx += [a, b, c]

	def quad(self, a, b, c, d):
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
		chave = {}
		for i, p in enumerate(pos):
			chave.setdefault((self.peca[i], *np.round(p, 6)), []).append(i)
		for grupo in chave.values():
			if len(grupo) > 1:
				acc[grupo] = acc[grupo].sum(axis=0)
		comp = np.linalg.norm(acc, axis=1, keepdims=True)
		return acc / np.where(comp == 0, 1, comp)


CIMA = np.array([0.0, 1.0, 0.0])


def rot_y(v, ang):
	c, s = math.cos(ang), math.sin(ang)
	return np.array([c * v[0] + s * v[2], v[1], -s * v[0] + c * v[2]])


def dir_h(ang):
	return rot_y(np.array([1.0, 0.0, 0.0]), ang)


def norm(v):
	v = np.asarray(v, float)
	return v / np.linalg.norm(v)


def base_ortonormal(direcao):
	d = norm(direcao)
	ref = CIMA if abs(d[1]) < 0.9 else np.array([1.0, 0.0, 0.0])
	x = norm(np.cross(ref, d))
	return x, np.cross(d, x), d


def bezier(p0, p1, p2, p3, passos):
	p0, p1, p2, p3 = (np.asarray(p, float) for p in (p0, p1, p2, p3))
	return [((1 - t) ** 3) * p0 + 3 * ((1 - t) ** 2) * t * p1 + 3 * (1 - t) * t * t * p2 + (t ** 3) * p3
			for t in np.linspace(0.0, 1.0, passos)]


def quadros(pontos):
	"""Tangente e quadro por transporte paralelo ao longo de uma curva."""
	n = len(pontos)
	x, _, _ = base_ortonormal(np.asarray(pontos[1]) - np.asarray(pontos[0]))
	saida = []
	for i in range(n):
		if i == 0:
			d = np.asarray(pontos[1]) - np.asarray(pontos[0])
		elif i == n - 1:
			d = np.asarray(pontos[i]) - np.asarray(pontos[i - 1])
		else:
			d = np.asarray(pontos[i + 1]) - np.asarray(pontos[i - 1])
		d = norm(d)
		x = norm(x - d * np.dot(x, d))
		saida.append((d, x, np.cross(d, x)))
	return saida


def tubo(m: Malha, pontos, raios, lados, uv_de, flex, fase, fruto=0.0, tampa=False):
	"""Tubo liso por uma curva. uv_de(s) devolve a UV na posição s (0..1)."""
	m.nova_peca()
	n = len(pontos)
	if np.isscalar(raios):
		raios = [raios] * n
	aneis = []
	for i, (p, (d, x, y)) in enumerate(zip(pontos, quadros(pontos))):
		s = i / (n - 1)
		f = flex[0] + (flex[1] - flex[0]) * s
		aneis.append([m.v(np.asarray(p) + raios[i] * (math.cos(math.tau * k / lados) * x + math.sin(math.tau * k / lados) * y),
						  uv_de(s), (f, fase, fruto, 1.0)) for k in range(lados)])
	for i in range(n - 1):
		for k in range(lados):
			m.quad(aneis[i][k], aneis[i][(k + 1) % lados], aneis[i + 1][(k + 1) % lados], aneis[i + 1][k])
	if tampa:
		ponta = m.v(pontos[-1], uv_de(1.0), (flex[1], fase, fruto, 1.0))
		for k in range(lados):
			m.tri(aneis[-1][k], aneis[-1][(k + 1) % lados], ponta)


# ---------------------------------------------------------------- folhas

def largura_ovalada(t, pico=0.4, redonda=0.55):
	"""Meia largura (0..0.5) de uma folha ovalada; t 0 na base e 1 na ponta."""
	if t <= 0.0 or t >= 1.0:
		return 0.0
	p = math.log(0.5) / math.log(pico)
	return 0.5 * math.sin(math.pi * t ** p) ** redonda * min(1.0, 0.45 + 2.5 * t)


def serrilha(dentes, fundo=0.07, desde=0.12):
	def f(t):
		if t < desde:
			return 1.0
		fase = (t - desde) / (1.0 - desde) * dentes
		dente = 1.0 - abs((fase % 1.0) * 2.0 - 1.0)
		return 1.0 - fundo + fundo * dente ** 1.6
	return f


def folha(m: Malha, origem, direcao, comprimento, largura, fase, *, largura_de=largura_ovalada,
		  borda=None, linhas=16, colunas=3, abaulado=0.22, dobra=0.10, caida=0.18, torcao=0.0,
		  babado=0.0, n_babado=6, flex_base=0.45, reg=REG_FOLHA, uv_escala=0.74, curva_lateral=0.0):
	"""Folha inteira em grade: dobra em V na nervura, bordas caídas (almofada),
	ponta caída, babado (ondas na borda, para alface) e torção.

	largura_de(t) dá a meia largura 0..0.5; borda(t) multiplica (dentes)."""
	m.nova_peca()
	d = norm(direcao)
	lat = np.cross(CIMA, d)
	lat = norm(lat) if np.linalg.norm(lat) > 1e-6 else np.array([1.0, 0.0, 0.0])
	n = np.cross(d, lat)
	lat, n = lat * math.cos(torcao) + n * math.sin(torcao), n * math.cos(torcao) - lat * math.sin(torcao)
	u0, v0, u1, v1 = reg
	grade = []
	for i in range(linhas + 1):
		t = i / linhas
		w = largura_de(t) * (borda(t) if borda else 1.0)
		linha = []
		for j in range(-colunas, colunas + 1):
			s = j / colunas
			h = (dobra * abs(s) - abaulado * s * s) * w * 2.0 - caida * t * t
			if babado:
				h += babado * abs(s) ** 2 * math.sin(n_babado * math.pi * t + (1.3 if s > 0 else 0.0)) * w * 2
			lado = curva_lateral * t * t
			p = np.asarray(origem) + comprimento * t * d + largura * (s * w + lado) * lat + comprimento * h * n
			uu = u0 + (0.5 + s * w * uv_escala) * (u1 - u0)
			vv = v0 + (0.97 - t * 0.93) * (v1 - v0)
			f = min(1.0, flex_base + (1.0 - flex_base) * t * (0.7 + 0.3 * abs(s)))
			linha.append(m.v(p, (uu, vv), (f, fase, 0.0, 1.0)))
		grade.append(linha)
	for i in range(linhas):
		for j in range(2 * colunas):
			m.quad(grade[i][j], grade[i][j + 1], grade[i + 1][j + 1], grade[i + 1][j])


def fita(m: Malha, pontos, largura, fase, *, largura_de=None, dobra=0.25, uv_de=None, flex=(0.2, 1.0),
		 colunas=2, torcao=0.0, rolagem=0.0):
	"""Folha em fita (milho, trigo, arroz) seguindo uma curva: a largura fica
	no plano horizontal da curva e a fita dobra em V na nervura."""
	m.nova_peca()
	n = len(pontos)
	if largura_de is None:
		largura_de = lambda t: (min(1.0, t * 6 + 0.35)) * (1.0 - t ** 2.2) * 0.5
	grade = []
	for i, p in enumerate(pontos):
		t = i / (n - 1)
		if i == 0:
			d = np.asarray(pontos[1]) - np.asarray(pontos[0])
		elif i == n - 1:
			d = np.asarray(pontos[i]) - np.asarray(pontos[i - 1])
		else:
			d = np.asarray(pontos[i + 1]) - np.asarray(pontos[i - 1])
		d = norm(d)
		lat = np.cross(CIMA, d)
		lat = norm(lat) if np.linalg.norm(lat) > 1e-6 else np.array([1.0, 0.0, 0.0])
		up = np.cross(d, lat)
		a = rolagem + torcao * t
		lat, up = lat * math.cos(a) + up * math.sin(a), up * math.cos(a) - lat * math.sin(a)
		w = largura * largura_de(t)
		linha = []
		for j in range(-colunas, colunas + 1):
			s = j / colunas
			q = np.asarray(p) + lat * s * w + up * dobra * abs(s) * w
			if uv_de:
				uv = uv_de(t, s)
			else:
				u0, v0, u1, v1 = REG_FOLHA
				uv = (u0 + (0.5 + s * 0.3) * (u1 - u0), v0 + (0.97 - t * 0.93) * (v1 - v0))
			f = flex[0] + (flex[1] - flex[0]) * t
			linha.append(m.v(q, uv, (f, fase, 0.0, 1.0)))
		grade.append(linha)
	for i in range(n - 1):
		for j in range(2 * colunas):
			m.quad(grade[i][j], grade[i][j + 1], grade[i + 1][j + 1], grade[i + 1][j])


# ---------------------------------------------------------------- volumes

def revolucao(m: Malha, topo, direcao, tamanho, perfil, lados, reg, cor, *, gomos=0, fundo_gomo=0.0,
			  achatar=1.0, uv_vertical=(0.04, 0.96), uv_por_gomo=False):
	"""Sólido de revolução (fruto, raiz, espiga): perfil [(t, raio)], t de 0
	(topo) a 1 (ponta), raio relativo a `tamanho`. gomos faz os sulcos da
	abóbora. reg é a região da textura (enrolada em volta)."""
	m.nova_peca()
	x, y, d = base_ortonormal(direcao)
	u0, v0, u1, v1 = reg
	aneis = []
	for t, r in perfil:
		vv = v0 + (uv_vertical[0] + t * (uv_vertical[1] - uv_vertical[0])) * (v1 - v0)
		c = np.asarray(topo) + tamanho * t * d
		if r == 0.0:
			aneis.append([m.v(c, ((u0 + u1) / 2, vv), cor)])
			continue
		anel = []
		por = lados // gomos if (uv_por_gomo and gomos) else 0
		for k in range(lados + 1):
			# Com uv_por_gomo cada gomo usa a largura toda da textura (a costura
			# fica no sulco); os vértices da costura são duplicados.
			reps = [k] if not por or k % por or k in (0, lados) else [k, k]
			for rep, kk in enumerate(reps):
				a = math.tau * kk / lados
				rr = r
				if gomos:
					rr *= 1.0 - fundo_gomo * (0.5 - 0.5 * math.cos(gomos * a)) ** 0.6
				p = c + tamanho * rr * (math.cos(a) * x + math.sin(a) * y * achatar)
				if por:
					local = (kk % por) / por if not (rep == 0 and len(reps) == 2) else 1.0
					if kk == lados:
						local = 1.0
					uu = u0 + (0.04 + 0.92 * local) * (u1 - u0)
				else:
					uu = u0 + (0.04 + 0.92 * kk / lados) * (u1 - u0)
				anel.append(m.v(p, (uu, vv), cor))
		aneis.append(anel)
	for i in range(len(aneis) - 1):
		a_, b_ = aneis[i], aneis[i + 1]
		if len(a_) == 1 or len(b_) == 1:
			anel = b_ if len(a_) == 1 else a_
			pares = _pares_anel(anel, lados, gomos if uv_por_gomo else 0)
			for k0, k1 in pares:
				if len(a_) == 1:
					m.tri(a_[0], b_[k1], b_[k0])
				else:
					m.tri(a_[k0], a_[k1], b_[0])
		else:
			for k0, k1 in _pares_anel(a_, lados, gomos if uv_por_gomo else 0):
				m.quad(a_[k0], a_[k1], b_[k1], b_[k0])


def _pares_anel(anel, lados, gomos):
	"""Índices (k, k+1) dos segmentos de um anel, pulando a costura duplicada."""
	if not gomos or len(anel) == lados + 1:
		return [(k, k + 1) for k in range(lados)]
	por = lados // gomos
	pares = []
	idx = 0
	for k in range(lados):
		pares.append((idx, idx + 1))
		idx += 1
		if (k + 1) % por == 0 and (k + 1) < lados:
			idx += 1  # pula o vértice duplicado da costura
	return pares


def esfera(raio_meio=0.5, aneis=7, achatado=1.0):
	"""Perfil de esfera (t 0..1, raio) para revolucao com tamanho = diâmetro."""
	perfil = []
	for i in range(aneis + 1):
		a = math.pi * i / aneis
		perfil.append(((1 - math.cos(a)) / 2, round(math.sin(a) * raio_meio * achatado, 6) if 0 < i < aneis else 0.0))
	return perfil


def estrela(m: Malha, centro, direcao, tamanho, pontas, uv_base, uv_ponta, fase, *, alcance=0.6,
			levanta=0.1, largura=0.1, giro=0.0, cor_r=0.4):
	"""Cálice / sépalas em estrela deitadas sobre o ombro do fruto."""
	x, y, d = base_ortonormal(direcao)
	cor = (cor_r, fase, 0.0, 1.0)
	for k in range(pontas):
		m.nova_peca()
		a = math.tau * k / pontas + giro
		radial = math.cos(a) * x + math.sin(a) * y
		lado = -math.sin(a) * x + math.cos(a) * y
		pts = []
		for i, (t, w) in enumerate(((0.0, 0.7), (0.4, 1.0), (0.75, 0.6))):
			c = np.asarray(centro) + tamanho * (radial * (0.08 + t * alcance) + d * (0.12 * t - levanta * t ** 3) * 1.0)
			uv = uv_base if i < 2 else uv_ponta
			pts.append((m.v(c + lado * tamanho * largura * w, uv, cor), m.v(c - d * tamanho * 0.02, uv, cor),
						m.v(c - lado * tamanho * largura * w, uv, cor)))
		ponta = m.v(np.asarray(centro) + tamanho * (radial * (0.08 + alcance * 1.05) - d * levanta * 0.6), uv_ponta, cor)
		for i in range(len(pts) - 1):
			(e0, c0, d0), (e1, c1, d1) = pts[i], pts[i + 1]
			m.quad(c0, e0, e1, c1)
			m.quad(d0, c0, c1, d1)
		e, c, dd = pts[-1]
		m.tri(c, e, ponta)
		m.tri(dd, c, ponta)


def flor(m: Malha, centro, normal, tamanho, fase, uv_petala, uv_base, uv_miolo, uv_miolo_escuro,
		 petalas=5, pontuda=False, miolo=0.22):
	"""Flor de pétalas redondas (ou pontudas) em concha e miolo em domo."""
	x, y, d = base_ortonormal(normal)
	cor = (0.6, fase, 0.0, 1.0)
	c = np.asarray(centro)
	for k in range(petalas):
		m.nova_peca()
		a = math.tau * k / petalas
		r = math.cos(a) * x + math.sin(a) * y
		l = -math.sin(a) * x + math.cos(a) * y
		base = m.v(c + tamanho * (0.1 * r - 0.02 * d), uv_base, cor)
		borda = []
		for j in range(9):
			b = math.pi * (-0.62 + 1.24 * j / 8)
			if pontuda:
				px = 0.25 + 0.6 * abs(math.cos(b)) ** 0.6 * (1 if math.cos(b) >= 0 else -1)
				py = 0.22 * math.sin(b) * (1 - 0.5 * abs(math.sin(b)))
			else:
				px = 0.52 + 0.3 * math.cos(b)
				py = 0.33 * math.sin(b) * 5 / petalas
			alt = 0.05 + 0.1 * (px - 0.2) + 0.09 * abs(math.sin(b))
			borda.append(m.v(c + tamanho * (px * r + py * l + alt * d), uv_petala, cor))
		meio = m.v(c + tamanho * (0.45 * r + 0.06 * d), uv_petala, cor)
		for j in range(8):
			m.tri(meio, borda[j], borda[j + 1])
		m.tri(base, borda[0], meio)
		m.tri(base, meio, borda[-1])
	m.nova_peca()
	aneis = []
	for i, (rr, hh) in enumerate(((miolo, 0.02), (miolo * 0.82, 0.1), (miolo * 0.45, 0.15))):
		uv = uv_miolo_escuro if i == 0 else uv_miolo
		aneis.append([m.v(c + tamanho * (rr * (math.cos(math.tau * k / 10) * x + math.sin(math.tau * k / 10) * y) + hh * d), uv, cor)
					  for k in range(10)])
	topo = m.v(c + tamanho * 0.17 * d, uv_miolo, cor)
	for i in range(len(aneis) - 1):
		for k in range(10):
			m.quad(aneis[i][k], aneis[i][(k + 1) % 10], aneis[i + 1][(k + 1) % 10], aneis[i + 1][k])
	for k in range(10):
		m.tri(aneis[-1][k], aneis[-1][(k + 1) % 10], topo)


def domo(m: Malha, raio, altura, uv, lados=9, cor=(0.0, 0.0, 0.0, 1.0), centro=(0.0, 0.0, 0.0)):
	"""Coroa / base em domo baixo."""
	m.nova_peca()
	c = np.asarray(centro, float)
	aneis = []
	for rr, hh in ((1.0, -0.2), (0.95, 0.35), (0.6, 0.85)):
		aneis.append([m.v(c + (math.cos(math.tau * k / lados) * raio * rr, altura * hh, math.sin(math.tau * k / lados) * raio * rr), uv, cor)
					  for k in range(lados)])
	topo = m.v(c + (0.0, altura, 0.0), uv, cor)
	for i in range(len(aneis) - 1):
		for k in range(lados):
			a, b = aneis[i][k], aneis[i][(k + 1) % lados]
			m.quad(b, a, aneis[i + 1][k], aneis[i + 1][(k + 1) % lados])
	for k in range(lados):
		m.tri(aneis[-1][(k + 1) % lados], aneis[-1][k], topo)


# ---------------------------------------------------------------- GLB

def escrever_glb(m: Malha, nome_atlas: str, caminho: Path, nome: str, gerador: str):
	pos = np.asarray(m.pos, np.float32)
	uv = np.asarray(m.uv, np.float32)
	cor8 = np.round(np.clip(np.asarray(m.cor, np.float32), 0.0, 1.0) * 255).astype(np.uint8)
	normais = m.normais().astype(np.float32)
	indices = np.asarray(m.idx, dtype=np.uint32)
	blocos, visoes, acessores = [], [], []

	def acessor(arr, tipo_comp, tipo, alvo, normalizado=False, minmax=False):
		while sum(len(b) for b in blocos) % 4:
			blocos.append(b"\x00")
		inicio = sum(len(b) for b in blocos)
		dados = arr.tobytes()
		blocos.append(dados)
		visoes.append({"buffer": 0, "byteOffset": inicio, "byteLength": len(dados), "target": alvo})
		a = {"bufferView": len(visoes) - 1, "componentType": tipo_comp, "count": int(arr.shape[0]), "type": tipo}
		if normalizado:
			a["normalized"] = True
		if minmax:
			a["min"] = arr.min(axis=0).tolist()
			a["max"] = arr.max(axis=0).tolist()
		acessores.append(a)
		return len(acessores) - 1

	attrs = {"POSITION": acessor(pos, 5126, "VEC3", 34962, minmax=True),
			 "NORMAL": acessor(normais, 5126, "VEC3", 34962),
			 "TEXCOORD_0": acessor(uv, 5126, "VEC2", 34962),
			 "COLOR_0": acessor(cor8, 5121, "VEC4", 34962, normalizado=True)}
	a_idx = acessor(indices, 5125, "SCALAR", 34963)
	doc = {
		"asset": {"version": "2.0", "generator": gerador},
		"scene": 0, "scenes": [{"nodes": [0]}],
		"nodes": [{"name": nome, "mesh": 0}],
		"meshes": [{"name": nome, "primitives": [{"attributes": attrs, "indices": a_idx, "material": 0}]}],
		"materials": [{"name": nome.split("_")[0], "doubleSided": True,
					   "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 1.0}}],
		"textures": [{"source": 0, "sampler": 0}],
		"samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}],
		"images": [{"name": Path(nome_atlas).stem, "uri": nome_atlas}],
		"buffers": [{"byteLength": 0}], "bufferViews": visoes, "accessors": acessores,
	}
	binario = b"".join(blocos)
	while len(binario) % 4:
		binario += b"\x00"
	doc["buffers"][0]["byteLength"] = len(binario)
	js = json.dumps(doc, separators=(",", ":")).encode()
	while len(js) % 4:
		js += b" "
	with open(caminho, "wb") as f:
		f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(binario)))
		f.write(struct.pack("<I4s", len(js), b"JSON"))
		f.write(js)
		f.write(struct.pack("<I4s", len(binario), b"BIN\x00"))
		f.write(binario)


def contorno_da_textura(caminho: Path, recuo=0.03, linhas=96):
	"""Lê o contorno da folha desenhada na textura (folha em pé, fundo verde
	escuro liso) e devolve largura_de(t): a meia largura da folha na linha da
	textura que a UV de `folha` usa (v = 0.97 - 0.93 t). Com uv_escala=1 e
	largura = comprimento / 0.93, a malha segue o recorte da textura (lóbulos
	da abóbora, folha recortada da cenoura) sem mostrar o fundo."""
	img = np.asarray(Image.open(caminho).convert("RGB").resize((256, 256)), np.float32)
	fundo = np.median(np.concatenate([img[:6, :6].reshape(-1, 3), img[:6, -6:].reshape(-1, 3)]), axis=0)
	mascara = np.linalg.norm(img - fundo, axis=2) > 38
	larguras = []
	for i in range(linhas + 1):
		t = i / linhas
		v = 0.97 - 0.93 * t
		lin = mascara[min(int(v * 256), 255)]
		xs = np.nonzero(lin)[0]
		if len(xs) == 0:
			larguras.append(0.0)
			continue
		esq, dir_ = 0.5 - xs.min() / 256, xs.max() / 256 - 0.5
		larguras.append(max(0.0, min(esq, dir_) - recuo))
	larguras = np.convolve(np.pad(larguras, 1, mode="edge"), [0.25, 0.5, 0.25], mode="valid")

	def largura_de(t):
		if t <= 0.0 or t >= 1.0:
			return 0.0
		x = t * linhas
		i = int(x)
		k = x - i
		return float(larguras[i] * (1 - k) + larguras[min(i + 1, linhas)] * k)
	return largura_de
