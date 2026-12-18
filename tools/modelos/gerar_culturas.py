#!/usr/bin/env python3
"""Gera por código as três fases (broto, jovem e maduro) das culturas.

Mesmo método do morango (tools/modelos/gerar_morango.py), com as peças de
tools/modelos/plantas_comum.py: a mesma planta nas três fases, sem monte de
terra, normais suaves, poucas folhas grandes, e um atlas por cultura com as
texturas geradas no GPT (conceito e texturas em
/mnt/project-files/culturas-crescimento/culturas-v3/<cultura>/).

Uso:
  python3 tools/modelos/gerar_culturas.py --texturas <pasta com uma pasta por cultura> \
      --saida assets/models [--so milho,tomate]
"""

from __future__ import annotations

import argparse
import math
from pathlib import Path

import numpy as np

from PIL import Image

from plantas_comum import (base_ortonormal, contorno_da_textura, quadros, CIMA, REG_FOLHA, REG_PELE, REG_PELE2, Atlas, Malha, bezier, dir_h, domo, esfera,
						   estrela, fita, flor, folha, largura_ovalada, norm, revolucao, rot_y, serrilha,
						   tubo, uv_degrade, escrever_glb)

GERADOR = "tools/modelos/gerar_culturas.py"
TEXTURAS: Path | None = None


def contorno(cultura, arquivo="textura_folha.png", reserva=largura_ovalada):
	"""Contorno da folha tirado da textura do GPT (ou oval, sem textura)."""
	if TEXTURAS and (TEXTURAS / cultura / arquivo).exists():
		return contorno_da_textura(TEXTURAS / cultura / arquivo), 1.0
	return reserva, 0.74


def folha_da_textura(m, cultura, origem, direcao, comprimento, fase, **kw):
	larg, esc = contorno(cultura)
	kw.setdefault("linhas", 20)
	folha(m, origem, direcao, comprimento, comprimento / 0.93 * kw.pop("alarga", 1.0), fase,
		  largura_de=larg, uv_escala=esc, **kw)


def uv_fita(reg=REG_FOLHA, largura_textura=0.075, larg_de=None):
	"""UV de uma fita na textura de folha estreita (folha em pé no meio)."""
	u0, v0, u1, v1 = reg

	def f(t, s):
		w = larg_de(t) * 2 if larg_de else 1.0
		return (u0 + (0.5 + s * w * largura_textura) * (u1 - u0), v0 + (0.96 - t * 0.92) * (v1 - v0))
	return f


def fita_da_textura(m, cultura, pontos, fase, *, alarga=1.0, reg=REG_FOLHA, arquivo="textura_folha.png", **kw):
	"""Fita (folha de capim: milho, trigo, arroz) com o contorno e a UV da
	folha desenhada na textura: a largura sai na proporção do desenho."""
	larg, _ = contorno(cultura, arquivo, reserva=lambda t: 0.12 * math.sin(math.pi * t ** 0.8) ** 0.7)
	comp = float(sum(np.linalg.norm(np.asarray(b) - np.asarray(a)) for a, b in zip(pontos, pontos[1:])))
	u0, v0, u1, v1 = reg
	uv = lambda t, s: (u0 + (0.5 + s * larg(t)) * (u1 - u0), v0 + (0.97 - 0.93 * t) * (v1 - v0))
	kw.setdefault("dobra", 0.2)
	fita(m, pontos, comp / 0.93 * alarga, fase, largura_de=larg, uv_de=uv, **kw)


def caminho_arqueado(inicio, direcao, comprimento, subida, caida, passos=9, abre=0.95):
	"""Curva de folha que sai subindo, abre para fora e cai na ponta."""
	d = norm(direcao)
	p0 = np.asarray(inicio, float)
	p1 = p0 + CIMA * subida * comprimento * 0.6 + d * comprimento * 0.12
	p2 = p0 + d * comprimento * 0.55 + CIMA * subida * comprimento
	p3 = p0 + d * comprimento * abre + CIMA * (subida - caida) * comprimento
	return bezier(p0, p1, p2, p3, passos)


# ================================================================ milho

def textura_folha_capim(lado, *, claro, meio, borda, ponta, bainha, nervura, nervuras=6, semente=3):
	"""Folha de capim (milho) feita por código, ocupando a região toda: a
	largura da textura acompanha a largura da folha (u 0..1 de uma beirada à
	outra) e v vai da ponta (alto) à bainha (baixo). Centro claro, beiradas
	mais escuras (dá o volume da folha abaulada do conceito), nervura central
	clara, nervuras paralelas finas e a ponta um pouco mais escura."""
	ys, xs = np.mgrid[0:lado, 0:lado].astype(np.float32)
	u = (xs + 0.5) / lado
	t = 1.0 - (ys + 0.5) / lado  # 0 na bainha, 1 na ponta
	x = np.abs(u - 0.5) * 2.0
	c = lambda cor: np.array(cor, np.float32)[None, None, :]
	k = (x ** 1.15)[..., None]
	img = c(claro) * (1 - k) + c(meio) * k
	kb = np.clip((x - 0.62) / 0.38, 0, 1)[..., None] ** 1.6
	img = img * (1 - kb) + c(borda) * kb
	kn = np.exp(-(x / 0.035) ** 2)[..., None] * 0.75
	img = img * (1 - kn) + c(nervura) * kn
	for i in range(1, nervuras + 1):
		pos = i / (nervuras + 0.6)
		kv = np.exp(-((x - pos) / 0.012) ** 2)[..., None] * 0.22
		img = img * (1 - kv) + c(nervura) * kv
	kp = np.clip((t - 0.72) / 0.28, 0, 1)[..., None] ** 1.4 * 0.55
	img = img * (1 - kp) + c(ponta) * kp
	kh = np.clip((0.16 - t) / 0.16, 0, 1)[..., None] ** 1.2 * 0.7
	img = img * (1 - kh) + c(bainha) * kh
	rng = np.random.default_rng(semente)
	ruido = rng.normal(0, 1, (lado // 16, lado // 16)).astype(np.float32)
	ruido = np.asarray(Image.fromarray(((ruido * 20) + 128).clip(0, 255).astype(np.uint8)).resize((lado, lado), Image.BICUBIC), np.float32)
	img *= (1.0 + (ruido - 128.0) / 128.0 * 0.05)[..., None]
	return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))


ATLAS_MILHO = Atlas(
	cores={"cabelo": (246, 196, 70), "cabelo_escuro": (214, 150, 40), "botao": (176, 200, 40),
		   "botao_ponta": (236, 206, 60), "no": (128, 150, 10)},
	faixas={"caule": [(0.0, (112, 134, 10)), (0.15, (126, 148, 12)), (1.0, (146, 168, 26))],
			"grao": [(0.0, (168, 106, 6)), (0.45, (210, 144, 14)), (1.0, (232, 182, 50))],
			"haste": [(0.0, (136, 152, 24)), (1.0, (186, 168, 44))],
			"cabelo": [(0.0, (218, 170, 64)), (1.0, (184, 122, 36))]},
	pele=("textura_espiga.png", (246, 196, 40)), pele2=("textura_palha.png", (150, 186, 30)),
	folha_lisa=(166, 191, 9),
	# Palha da espiga: lisa como no conceito (a textura listrada do GPT ficava
	# com riscos amarelos fortes).
	pele2_img=lambda lado: textura_folha_capim(
		lado, claro=(178, 204, 52), meio=(134, 168, 14), borda=(96, 130, 6), ponta=(150, 170, 20),
		bainha=(120, 150, 10), nervura=(200, 216, 96), nervuras=8, semente=4).transpose(Image.FLIP_TOP_BOTTOM),
	folha_img=lambda lado: textura_folha_capim(
		lado, claro=(190, 208, 40), meio=(140, 170, 8), borda=(82, 116, 2), ponta=(86, 120, 2),
		bainha=(134, 156, 10), nervura=(212, 224, 92)))


def _secao_arco(hw, phi):
	"""Deslocamentos (lateral, normal) de uma seção em arco com comprimento
	2*hw e abertura phi (rad, com sinal: + curva para o lado da normal)."""
	if abs(phi) < 1e-3:
		return lambda s: (hw * s, 0.0)
	r = 2.0 * hw / abs(phi)
	sinal = 1.0 if phi > 0 else -1.0
	return lambda s: (r * math.sin(s * abs(phi) / 2), sinal * r * (1 - math.cos(s * abs(phi) / 2)))


# Direção (no chão) de onde a câmera da foto da loja olha (crop_snapshot.gd).
FRENTE_DA_FOTO = norm(np.array([0.55, 0.0, 1.0]))


def folha_capim(m, no, ang, raio_caule, comp, larg, fase, *, theta0, theta1, curva=1.5, bainha=0.0,
				linhas=16, colunas=3, convexo=1.1, torcao=0.0, rolagem=0.0, ponta_redonda=0.6,
				reg=REG_FOLHA, flex=(0.05, 1.0), mostrar=0.0, afina_desde=0.66, abre_inicio=None, concentra=1.3, segmentos_bainha=3):
	"""mostrar: gira a lâmina em volta do próprio eixo (rad) para a face de
	cima ficar de frente para a câmera da foto, como no desenho do conceito."""
	"""Folha de milho: a bainha abraça o caule (seção em C em volta dele),
	a lâmina sai num ângulo theta0 (a partir da vertical), arqueia e cai
	até theta1 na ponta. Seção da lâmina em arco convexo (bordas para baixo),
	o que dá o volume de folha "gordinha" do conceito com as normais suaves."""
	m.nova_peca()
	o = dir_h(ang)
	lat = dir_h(ang + math.pi / 2)
	if mostrar:
		rolagem += -math.copysign(mostrar, float(np.dot(lat, FRENTE_DA_FOTO))) * min(1.0, abs(float(np.dot(lat, FRENTE_DA_FOTO))) * 1.6)
	p0 = np.asarray(no, float) + o * raio_caule
	pts, ts = [], []
	n_b = segmentos_bainha if bainha > 0 else 0
	total = bainha + comp
	for i in range(n_b):
		pts.append(p0 + CIMA * bainha * i / n_b)
		ts.append(bainha * i / n_b / total)
	p = p0 + CIMA * bainha
	passos = linhas
	# Passos mais curtos perto da base: a passagem da bainha para a lâmina
	# fica lisa (sem quina serrilhada).
	# (concentra = 1: passos iguais, melhor para folhas que dobram na ponta).
	marcas = [comp * (i / passos) ** concentra for i in range(passos + 1)]
	for i in range(passos + 1):
		pts.append(p.copy())
		ts.append((bainha + marcas[i]) / total)
		if i < passos:
			u = (marcas[i] + marcas[i + 1]) / 2 / comp
			th = theta0 + (theta1 - theta0) * u ** curva
			p = p + (marcas[i + 1] - marcas[i]) * (math.cos(th) * CIMA + math.sin(th) * o)
	u0, v0, u1, v1 = reg
	frac_b = bainha / total
	hw_b = min(larg * 0.4, raio_caule * 1.9)
	phi_b = min(2 * hw_b / (raio_caule * 1.08), 4.4) if raio_caule > 0 else 0.0
	grade = []
	for i, (pt, t) in enumerate(zip(pts, ts)):
		if i == 0:
			d = pts[1] - pts[0]
		elif i == len(pts) - 1:
			d = pts[i] - pts[i - 1]
		else:
			d = pts[i + 1] - pts[i - 1]
		d = norm(d)
		la = norm(lat - d * np.dot(lat, d))
		nn = np.cross(d, la)
		tb = (t - frac_b) / max(1e-6, 1 - frac_b)  # 0..1 na lâmina
		a = rolagem * min(1.0, max(0.0, tb / 0.3)) + torcao * max(0.0, tb)
		la, nn = la * math.cos(a) + nn * math.sin(a), nn * math.cos(a) - la * math.sin(a)
		if bainha > 0 and i < n_b:
			hw, phi = hw_b, phi_b
		else:
			# Lâmina: estreita na lígula, larga logo depois, ponta arredondada.
			a0 = abre_inicio if abre_inicio is not None else (0.4 if bainha > 0 else 0.3)
			abre = a0 + (1 - a0) * math.sin(min(1.0, tb / 0.2) * math.pi / 2)
			fim = 1.0 if tb < afina_desde else max(0.0, 1 - ((tb - afina_desde) / (1 - afina_desde)) ** 2) ** ponta_redonda
			hw = larg / 2 * abre * fim
			phi = -convexo * (0.55 + 0.45 * min(1.0, tb / 0.2))
			if bainha > 0 and tb < 0.12:
				k = tb / 0.12
				k = k * k * (3 - 2 * k)
				hw = hw_b * (1 - k) + hw * k
				phi = phi_b * (1 - k) + phi * k
		sec = _secao_arco(hw, phi)
		linha = []
		for j in range(-colunas, colunas + 1):
			s = j / colunas
			lx, ny = sec(s)
			q = pt + la * lx + nn * ny
			uv = (u0 + (0.5 + 0.48 * s) * (u1 - u0), v0 + (0.985 - 0.97 * t) * (v1 - v0))
			f = 0.0 if t < frac_b else flex[0] + (flex[1] - flex[0]) * tb ** 1.2
			linha.append(m.v(q, uv, (f, fase, 0.0, 1.0)))
		grade.append(linha)
	for i in range(len(grade) - 1):
		for j in range(2 * colunas):
			m.quad(grade[i][j], grade[i][j + 1], grade[i + 1][j + 1], grade[i + 1][j])


def _caule_milho(m, a, h, raio, nos, lados=10, passos=22):
	"""Caule com base alargada, afinando para o topo, e um anel em cada nó."""
	pontos, raios = [], []
	for i in range(passos + 1):
		s = i / passos
		y = h * s
		r = raio * (1.0 - 0.28 * s) * (1.0 + 0.3 * max(0.0, 1 - s / 0.06) ** 2)
		for yn in nos:
			r *= 1.0 + 0.1 * math.exp(-((y - yn) / (0.012 + 0.01 * h)) ** 2)
		pontos.append(np.array([0.0, y, 0.0]))
		raios.append(r)
	faixa = a.faixa("caule")
	tubo(m, pontos, raios, lados, lambda s: uv_degrade(faixa, s), (0.0, 0.12), 0.1, tampa=True)


def _grao(m, centro, d, comp, raio, uv_de, fase, lados=4, giro=0.0):
	m.nova_peca()
	x, y, d = base_ortonormal(d)
	x, y = x * math.cos(giro) + y * math.sin(giro), y * math.cos(giro) - x * math.sin(giro)
	base = np.asarray(centro) - d * comp * 0.5
	perfil = [(0.0, 0.0), (0.3, 0.95), (0.7, 0.85), (1.0, 0.0)]
	aneis = []
	for t, r in perfil:
		c = base + d * comp * t
		if r == 0:
			aneis.append([m.v(c, uv_de(t), (0.6, fase, 0.0, 1.0))])
		else:
			aneis.append([m.v(c + raio * r * (math.cos(math.tau * k / lados) * x + math.sin(math.tau * k / lados) * y),
							  uv_de(t), (0.6, fase, 0.0, 1.0)) for k in range(lados)])
	for k in range(lados):
		m.tri(aneis[0][0], aneis[1][(k + 1) % lados], aneis[1][k])
		m.quad(aneis[1][k], aneis[1][(k + 1) % lados], aneis[2][(k + 1) % lados], aneis[2][k])
		m.tri(aneis[2][k], aneis[2][(k + 1) % lados], aneis[3][0])


def _ramo_pendao(m, a, base, direcao, comp, curva_desce, graos, tam, rng, fase, haste=0.28, nivel=0):
	"""Ramo do pendão: hastezinha e espiguetas em duas fileiras alternadas
	(como as espiguinhas douradas do conceito)."""
	d = norm(direcao)
	lado = norm(np.cross(d, CIMA)) if abs(d[1]) < 0.98 else np.array([1.0, 0.0, 0.0])
	baixo = norm(np.cross(lado, d))
	pts = bezier(base, base + d * comp * 0.4, base + d * comp * 0.75 - baixo * comp * curva_desce * 0.3,
				 base + d * comp - baixo * comp * curva_desce, 10)
	if nivel:
		# Uma haste dourada por ramo. Consome os giros dos grãos para que
		# os próximos ramos mantenham a mesma posição em todas as faixas.
		rng.uniform(size=graos)
		pontos, raios = [pts[0], pts[5], pts[-1]], [0.006, 0.019, 0.005]
		if nivel >= 2:
			pontos, raios = [pts[0], pts[-1]], [0.013, 0.009]
		tubo(m, pontos, raios, 3, lambda t: uv_degrade(a.faixa("grao"), t), (0.4, 0.9), fase)
		return
	fh = a.faixa("haste")
	tubo(m, pts, [tam * 0.16 * (1 - 0.5 * i / 9) for i in range(10)], 4, lambda s: uv_degrade(fh, s), (0.4, 0.9), fase)
	fg = a.faixa("grao")
	uv_g = lambda t: uv_degrade(fg, t)
	for k in range(graos):
		t = haste + (1 - haste) * (k + 0.5) / graos
		i = t * 9
		i0 = min(int(i), 8)
		p = pts[i0] * (1 - (i - i0)) + pts[i0 + 1] * (i - i0)
		tg = norm(pts[i0 + 1] - pts[i0])
		ld = norm(np.cross(tg, CIMA)) if abs(tg[1]) < 0.98 else lado
		up = np.cross(ld, tg)
		sinal = 1 if k % 2 == 0 else -1
		escala = 1.0 - 0.35 * max(0.0, (t - 0.8) / 0.2)
		dg = norm(tg * 1.0 + ld * sinal * 0.5 + up * 0.25)
		centro = p + (ld * sinal * 0.35 + up * 0.2) * tam * 0.35 * escala + dg * tam * 0.4 * escala
		_grao(m, centro, dg, tam * escala, tam * 0.4 * escala, uv_g, fase, giro=rng.uniform(0, 1))
	# Grão da ponta
	tg = norm(pts[-1] - pts[-2])
	_grao(m, pts[-1] + tg * tam * 0.35, tg, tam * 0.75, tam * 0.24, uv_g, fase)


def _pendao(m, a, topo, altura, giro, rng, nivel):
	"""Pendão: eixo central em pé e ramos abrindo em leque para cima."""
	tam = altura * 0.13
	_ramo_pendao(m, a, topo - CIMA * altura * 0.05, CIMA, altura * 1.05, 0.0, 13, tam, rng, 0.2, haste=0.3, nivel=nivel)
	ramos = 7
	for k in range(ramos):
		az = giro + k * math.tau / ramos + rng.uniform(-0.2, 0.2)
		inc = math.radians(36 + 16 * (k % 2) + rng.uniform(-4, 4))
		base = topo + CIMA * altura * (0.12 + 0.05 * (k % 3))
		d = math.cos(inc) * CIMA + math.sin(inc) * dir_h(az)
		comp = altura * (0.8 + 0.08 * rng.uniform(-1, 1))
		_ramo_pendao(m, a, base, d, comp, 0.15, 9, tam * 0.95, rng, 0.3 + 0.08 * k, nivel=nivel)


def _espiga(m, a, no, raio_caule, ang, comp, diam, incl, fase, rng, nivel):
	"""Espiga de grãos (textura do GPT espelhada para os grãos ficarem do
	tamanho do conceito), palha larga abraçando por trás e pelos lados,
	cabelo dourado na ponta e o pedúnculo saindo do nó."""
	o = dir_h(ang)
	eixo = norm(math.cos(incl) * CIMA + math.sin(incl) * o)
	base = np.asarray(no, float) + o * (raio_caule + diam * 0.5) + CIMA * diam * 0.3
	# Pedúnculo
	fc = a.faixa("caule")
	tubo(m, [np.asarray(no, float) + o * raio_caule * 0.5, base - eixo * diam * 0.05, base + eixo * comp * 0.06],
		 [diam * 0.2, diam * 0.24, diam * 0.26], 3 if nivel else 8, lambda s: uv_degrade(fc, 0.6 + 0.3 * s), (0.0, 0.1), fase)
	# Espiga
	m.nova_peca()
	x_, y_, _ = base_ortonormal(eixo)
	u0, v0, u1, v1 = REG_PELE
	perfil = [(0.0, 0.0), (0.015, 0.3), (0.06, 0.44), (0.18, 0.5), (0.45, 0.5), (0.7, 0.45), (0.86, 0.36),
			  (0.95, 0.22), (1.0, 0.0)]
	if nivel:
		perfil = [perfil[i] for i in ([0, 2, 4, 6, 8] if nivel == 1 else [0, 3, 5, 8])]
	lados = (16, 6, 4, 4)[nivel]
	aneis = []
	for t, r in perfil:
		c = base + eixo * comp * t
		vv = 1 - abs(2 * (0.02 + 0.96 * t) - 1)
		vv = v0 + (0.03 + 0.94 * vv) * (v1 - v0)
		if r == 0:
			aneis.append([m.v(c, ((u0 + u1) / 2, vv), (0.08, fase, 1.0, 1.0))])
			continue
		anel = []
		for k in range(lados + 1):
			al = math.tau * k / lados
			loc = 1 - abs(2 * k / lados - 1)
			anel.append(m.v(c + diam * r * (math.cos(al) * x_ + math.sin(al) * y_),
							(u0 + (0.03 + 0.94 * loc) * (u1 - u0), vv), (0.08, fase, 1.0, 1.0)))
		aneis.append(anel)
	for i in range(len(aneis) - 1):
		A, B = aneis[i], aneis[i + 1]
		for k in range(lados):
			if len(A) == 1:
				m.tri(A[0], B[k + 1], B[k])
			elif len(B) == 1:
				m.tri(A[k], A[k + 1], B[0])
			else:
				m.quad(A[k], A[k + 1], B[k + 1], B[k])

	def raio_espiga(t):
		t = min(max(t, 0.0), 1.0)
		for (t0, r0), (t1, r1) in zip(perfil, perfil[1:]):
			if t <= t1:
				return diam * (r0 + (r1 - r0) * (t - t0) / max(t1 - t0, 1e-6))
		return 0.0
	# Palha: três folhas largas; a de trás (lado do caule) passa da ponta.
	pu0, pv0, pu1, pv1 = REG_PELE2
	dentro = norm(-o - eixo * np.dot(-o, eixo))
	ang_dentro = math.atan2(np.dot(dentro, y_), np.dot(dentro, x_))
	for k, (desvio, alcance, meia) in enumerate(((0.0, 1.12, 1.45), (2.2, 0.72, 0.95), (-2.2, 0.66, 0.95))):
		m.nova_peca()
		if nivel >= 2 and k > 0:
			break
		ac = ang_dentro + desvio
		grade = []
		linhas, colunas = (3, 1) if nivel else (10, 4)
		for i in range(linhas + 1):
			tt = i / linhas
			t = alcance * tt
			r = max(raio_espiga(min(t, 0.82)), diam * 0.18) * 1.07 + diam * 0.5 * tt ** 2.2
			beta = meia * (1 - tt ** 2.2) ** 0.75 + 0.02
			linha = []
			for j in range(-colunas, colunas + 1):
				s = j / colunas
				al = ac + beta * s
				q = base + eixo * comp * (t - 0.01) + r * (math.cos(al) * x_ + math.sin(al) * y_)
				uv = (pu0 + (0.5 + 0.45 * s) * (pu1 - pu0), pv0 + (0.04 + 0.92 * tt) * (pv1 - pv0))
				linha.append(m.v(q, uv, (0.1 + 0.3 * tt, fase, 0.0, 1.0)))
			grade.append(linha)
		for i in range(linhas):
			for j in range(2 * colunas):
				m.quad(grade[i][j], grade[i][j + 1], grade[i + 1][j + 1], grade[i + 1][j])
	# Cabelo
	ponta = base + eixo * comp * 0.97
	fcab = a.faixa("cabelo")
	fora = norm(np.cross(eixo, x_))
	if nivel:
		return
	for k in range(7):
		az = k * math.tau / 7 + rng.uniform(-0.2, 0.2)
		rad = math.cos(az) * x_ + math.sin(az) * y_
		L = comp * rng.uniform(0.18, 0.26)
		c = bezier(ponta - eixo * comp * 0.03, ponta + eixo * L * 0.5 + rad * L * 0.15,
				   ponta + eixo * L * 0.6 + rad * L * 0.6, ponta + eixo * L * 0.3 + rad * L * 0.95 - CIMA * L * 0.25, 6)
		tubo(m, c, [diam * 0.055, diam * 0.05, diam * 0.045, diam * 0.035, diam * 0.022, diam * 0.006], 3,
			 lambda s: uv_degrade(fcab, s), (0.3, 0.7), fase + 0.05 * k)


def _botao_milho(m, a, topo, tam, giro, rng):
	"""Botão do pendão (jovem): espiguinha verde fechada com a ponta amarela,
	entre duas folhinhas novas."""
	m.nova_peca()
	perfil = [(0.0, 0.0), (0.1, 0.18), (0.3, 0.24), (0.55, 0.23), (0.78, 0.17), (0.93, 0.08), (1.0, 0.0)]
	ub, up = a.cor("botao"), a.cor("botao_ponta")
	base = topo - CIMA * tam * 0.15
	lados = 8
	aneis = []
	for t, r in perfil:
		uv = up if t > 0.7 else ub
		c = base + CIMA * tam * t
		if r == 0:
			aneis.append([m.v(c, uv, (0.3, 0.2, 0.0, 1.0))])
		else:
			aneis.append([m.v(c + tam * r * dir_h(math.tau * k / lados), uv, (0.3, 0.2, 0.0, 1.0)) for k in range(lados)])
	for i in range(len(aneis) - 1):
		A, B = aneis[i], aneis[i + 1]
		for k in range(lados):
			k1 = (k + 1) % lados
			if len(A) == 1:
				m.tri(A[0], B[k1], B[k])
			elif len(B) == 1:
				m.tri(A[k], A[k1], B[0])
			else:
				m.quad(A[k], A[k1], B[k1], B[k])
	for k in range(2):
		ang = giro + k * math.pi + 0.4
		folha_capim(m, topo - CIMA * tam * 0.3, ang, tam * 0.18, tam * 0.9, tam * 0.34, rng.uniform(0, 1),
					theta0=math.radians(10), theta1=math.radians(75), curva=1.4, linhas=8, colunas=2, convexo=0.8)


def milho_fase(fase: str, rng, *, nivel=0) -> Malha:
	"""v4 (uma cultura por vez): folhas de capim largas que sobem, arqueiam e
	caem como no conceito, em pares que giram de nó em nó; bainha abraçando o
	caule; caule grosso com anéis; espigas grandes com palha e cabelo;
	pendão de espiguetas douradas no maduro e botão no jovem."""
	a = ATLAS_MILHO
	m = Malha()
	# Plano principal das folhas virado para a câmera da foto da loja (de
	# frente para quem olha); no canteiro cada pé gira ao acaso.
	giro = 0.5 + rng.uniform(-0.05, 0.05)
	if fase == "broto":
		# Como no conceito: caulezinho, duas folhas curtas que sobem, abrem
		# para os lados e caem, e a folha nova saindo do meio, em pé e curvando.
		h, raio = 0.03, 0.005
		y_no = 0.022
		_caule_milho(m, a, h, raio, [y_no], lados=10)
		no = np.array([0.0, y_no, 0.0])
		for k, ang in enumerate((giro, giro + math.pi)):
			folha_capim(m, no, ang + rng.uniform(-0.15, 0.15), raio, 0.062, 0.022, rng.uniform(0, 1),
						theta0=math.radians(26), theta1=math.radians(160), curva=1.1, bainha=0.008, linhas=12,
						colunas=3, convexo=0.8, mostrar=0.6)
		folha_capim(m, no + CIMA * 0.004, giro + 0.35, raio * 0.85, 0.072, 0.021, rng.uniform(0, 1),
					theta0=math.radians(3), theta1=math.radians(112), curva=1.7, bainha=0.012, linhas=12, colunas=3,
					convexo=0.8, mostrar=0.5)
		folha_capim(m, no + CIMA * 0.008, giro + math.pi + 0.6, raio * 0.6, 0.03, 0.013, rng.uniform(0, 1),
					theta0=math.radians(2), theta1=math.radians(40), curva=1.2, bainha=0.008, linhas=6, colunas=2,
					convexo=1.0)
		return m
	if fase == "jovem":
		h, raio = 0.44, 0.021
		nos = [0.2, 0.5, 0.78]
		folhas = [(0.32, 0.088), (0.3, 0.084), (0.24, 0.074)]
	else:
		h, raio = 0.82, 0.025
		nos = [0.16, 0.38, 0.6, 0.8]
		folhas = [(0.44, 0.10), (0.42, 0.096), (0.39, 0.09), (0.32, 0.08)]
	ys = [h * f for f in nos]
	_caule_milho(m, a, h, raio, ys, lados=(10, 6, 4, 3)[nivel], passos=(22, 4, 2, 1)[nivel])
	desvios = [0.0, 0.5, -0.45, 0.35]
	for k, (y, (comp, larg)) in enumerate(zip(ys, folhas)):
		ang0 = giro + desvios[k]
		r_no = raio * (1.0 - 0.28 * y / h)
		for lado in (0, 1):
			# Uma folha por nó central, no lado oposto à espiga. Mantém
			# os sorteios para preservar o pendão e a orientação das demais.
			if fase == "maduro" and (k, lado) in ((1, 1), (2, 0)):
				rng.uniform(size=6)
				continue
			ang = ang0 + lado * math.pi + rng.uniform(-0.12, 0.12)
			alto = k / max(1, len(ys) - 1)
			folha_capim(m, np.array([0.0, y, 0.0]), ang, r_no * (1.0 + 0.06 * lado), comp * rng.uniform(0.95, 1.05),
						larg, rng.uniform(0, 1), theta0=math.radians(34 - 8 * alto + rng.uniform(-4, 4)),
						theta1=math.radians(168 - 22 * alto), curva=1.2, bainha=h * 0.07, linhas=(16, 9, 6, 4)[nivel],
						colunas=1 if nivel else 3, segmentos_bainha=1 if nivel else 3,
						convexo=0.85, rolagem=rng.uniform(-0.1, 0.1), torcao=rng.uniform(-0.1, 0.1), mostrar=0.6)
	topo = np.array([0.0, h, 0.0])
	if fase == "jovem":
		_botao_milho(m, a, topo, 0.07, giro, rng)
		return m
	_pendao(m, a, topo, 0.27, giro, rng, nivel)
	for e, (frac, lado) in enumerate(((0.47, 0.5), (0.67, -0.5))):
		y = h * frac
		# Espigas nos dois lados do plano das folhas, um pouco viradas para a frente.
		ang = giro + (math.pi if e == 0 else 0.0) + (0.75 if e == 0 else -0.7)
		_espiga(m, a, np.array([0.0, y, 0.0]), raio * (1 - 0.28 * frac), ang, 0.28, 0.112, math.radians(34), 0.5 + 0.2 * e, rng, nivel)
	return m


# ================================================================ tomate

ATLAS_TOMATE = Atlas(
	cores={"sepala": (70, 140, 50), "sepala_clara": (110, 170, 60), "madeira": (150, 96, 56),
		   "madeira_clara": (178, 120, 70), "corda": (214, 178, 120), "petala": (252, 214, 40),
		   "petala_base": (240, 190, 30), "miolo": (236, 170, 30), "miolo_escuro": (200, 140, 30)},
	faixas={"caule": [(0.0, (92, 140, 50)), (1.0, (130, 180, 64))],
			"madeira": [(0.0, (130, 82, 48)), (1.0, (176, 116, 66))]},
	pele=("textura_fruto.png", (220, 40, 30)), pele2=("textura_fruto_verde.png", (130, 180, 60)),
	folha_lisa=(100, 168, 52))


def tomate_folha_composta(m, a, no, d, comp, tam, fase, rng, pares=1):
	"""Haste da folha (ráquis) com um folíolo na ponta e pares de laterais."""
	fc = a.faixa("caule")
	fim = no + d * comp + CIMA * comp * 0.25
	c = bezier(no, no + d * comp * 0.3 + CIMA * comp * 0.3, fim - d * comp * 0.2 + CIMA * 0.02, fim, 6)
	tubo(m, c, [tam * 0.06, tam * 0.05, tam * 0.045, tam * 0.04, tam * 0.035, tam * 0.03], 6, lambda s: uv_degrade(fc, 0.5 + 0.5 * s), (0.2, 0.6), fase)
	borda = serrilha(6, 0.06)
	dd = norm(c[-1] - c[-2])
	folha(m, fim - dd * tam * 0.03, norm(dd + CIMA * 0.4), tam, tam * 0.95, fase, borda=borda, linhas=11, colunas=2,
		  abaulado=0.25, caida=0.2, torcao=rng.uniform(-0.15, 0.15), flex_base=0.5)
	for p in range(pares):
		ponto = c[3 - p]
		lado = norm(np.cross(CIMA, dd))
		for sinal in (1, -1):
			dl = norm(lado * sinal + dd * 0.6 + CIMA * 0.35)
			folha(m, ponto, dl, tam * 0.78, tam * 0.75, fase, borda=borda, linhas=9, colunas=2, abaulado=0.25, caida=0.18,
				  torcao=rng.uniform(-0.2, 0.2), flex_base=0.5)


def tomate_fruto(m, a, topo, diam, maduro, fase):
	reg = REG_PELE if maduro else REG_PELE2
	revolucao(m, topo, -CIMA, diam, esfera(0.5, 8, 1.0), 12, reg, (0.3, fase, 1.0, 1.0), gomos=5, fundo_gomo=0.04)
	estrela(m, topo + CIMA * diam * 0.03, -CIMA, diam * 0.75, 5, a.cor("sepala"), a.cor("sepala_clara"), fase,
			alcance=0.55, levanta=-0.05, largura=0.09)
	fc = a.faixa("caule")
	tubo(m, [topo, topo + CIMA * diam * 0.12], [diam * 0.05, diam * 0.04], 5, lambda s: uv_degrade(fc, 0.6), (0.3, 0.3), fase)


def tomate_fase(fase: str, rng) -> Malha:
	a = ATLAS_TOMATE
	m = Malha()
	cfg = {
		"broto": dict(h=0.13, nos=2, comp=0.07, tam=0.07, pares=0, estaca=False, flores=0, verdes=0, cachos=0),
		"jovem": dict(h=0.5, nos=5, comp=0.17, tam=0.16, pares=1, estaca=False, flores=3, verdes=2, cachos=0),
		"maduro": dict(h=0.82, nos=7, comp=0.24, tam=0.21, pares=2, estaca=True, flores=0, verdes=0, cachos=2),
	}[fase]
	h = cfg["h"]
	fc = a.faixa("caule")
	passos = 10
	caule = [np.array([0.012 * math.sin(i * 0.9), h * i / (passos - 1), 0.01 * math.sin(i * 0.6 + 1)]) for i in range(passos)]
	raio = 0.006 + 0.016 * h
	tubo(m, caule, [raio * (1.15 - 0.55 * i / (passos - 1)) for i in range(passos)], 7, lambda s: uv_degrade(fc, s), (0.0, 0.35), 0.2)
	giro = rng.uniform(0, math.tau)
	if cfg["estaca"]:
		fm = a.faixa("madeira")
		pe = np.array([0.045, 0.0, -0.02])
		tubo(m, [pe + CIMA * y for y in np.linspace(-0.02, h * 1.0, 4)], 0.014, 6, lambda s: uv_degrade(fm, s), (0.0, 0.0), 0.0)
		# Amarrilho: anel em volta do caule e da estaca.
		yc = h * 0.45
		centro = np.array([0.022, yc, -0.01])
		laco = [centro + np.array([math.cos(t) * 0.04, 0.004 * math.sin(2 * t), math.sin(t) * 0.022]) for t in np.linspace(0, math.tau, 13)]
		uc = a.cor("corda")
		tubo(m, laco, 0.005, 5, lambda s: uc, (0.0, 0.0), 0.0)
	nos = cfg["nos"]
	for i in range(nos):
		s = (i + 0.5) / nos
		y = h * (0.15 + 0.7 * s) if fase != "broto" else h * (0.55 + 0.4 * s)
		idx = min(int(y / h * (passos - 1)), passos - 1)
		no = caule[idx]
		ang = giro + i * 2.4
		d = norm(dir_h(ang) + CIMA * 0.1)
		tam = cfg["tam"] * (1.1 - 0.3 * s)
		tomate_folha_composta(m, a, no, d, cfg["comp"] * (1.1 - 0.4 * s), tam, rng.uniform(0, 1), rng, cfg["pares"])
		if fase == "broto":
			tomate_folha_composta(m, a, no, norm(-dir_h(ang) + CIMA * 0.1), cfg["comp"] * (1.1 - 0.4 * s), tam, rng.uniform(0, 1), rng, 0)
	topo = caule[-1]
	# Broto do topo: folha composta pequena para cima.
	tomate_folha_composta(m, a, topo, norm(CIMA + dir_h(giro) * 0.3), cfg["comp"] * 0.5, cfg["tam"] * 0.75, 0.3, rng, 0)
	# Flores amarelas e frutos verdes (jovem).
	for j in range(cfg["flores"]):
		ang = giro + 1.0 + j * 2.1
		d = dir_h(ang)
		no = caule[int((0.5 + 0.12 * j) * (passos - 1))]
		fim = no + d * 0.14 + CIMA * 0.07
		tubo(m, bezier(no, no + d * 0.05 + CIMA * 0.05, fim - d * 0.03, fim, 4), 0.005, 5, lambda s: uv_degrade(fc, 0.8), (0.3, 0.7), 0.4)
		flor(m, fim, norm(CIMA * 0.6 + d), 0.07, 0.4, a.cor("petala"), a.cor("petala_base"), a.cor("miolo"), a.cor("miolo_escuro"),
			 pontuda=True, miolo=0.15)
	for j in range(cfg["verdes"]):
		d = dir_h(giro + 2.6 + j * 0.5)
		no = caule[int(0.4 * (passos - 1))]
		fim = no + d * (0.12 + 0.04 * j) + CIMA * (0.0 - 0.03 * j)
		tubo(m, bezier(no, no + d * 0.04 + CIMA * 0.03, fim + CIMA * 0.04, fim, 4), 0.004, 5, lambda s: uv_degrade(fc, 0.8), (0.3, 0.4), 0.5)
		tomate_fruto(m, a, fim, 0.075, False, 0.5)
	# Cachos de 3 tomates vermelhos, por fora da planta.
	for j in range(cfg["cachos"]):
		d = dir_h(giro + 0.8 + j * math.pi * 0.9)
		no = caule[int((0.42 + 0.25 * j) * (passos - 1))]
		ramo = no + d * 0.17 + CIMA * 0.01
		tubo(m, bezier(no, no + d * 0.07 + CIMA * 0.07, ramo + CIMA * 0.05, ramo, 5), 0.006, 6, lambda s: uv_degrade(fc, 0.7), (0.2, 0.4), 0.6)
		lado = norm(np.cross(CIMA, d))
		for k, (off_d, off_l, cai) in enumerate(((0.0, 0.0, 0.06), (0.08, 0.085, 0.1), (0.07, -0.09, 0.115))):
			topo_f = ramo + d * off_d + lado * off_l - CIMA * cai
			tubo(m, [ramo, topo_f + CIMA * 0.01], 0.003, 4, lambda s: uv_degrade(fc, 0.8), (0.4, 0.4), 0.6)
			tomate_fruto(m, a, topo_f, 0.145 * (1.0 - 0.06 * k), True, 0.6 + 0.1 * k)
	return m


# ================================================================ abóbora

def _folha_abobora_img(lado):
	"""Folha do GPT com o fundo preenchido e o verde puxado para o do
	conceito (o close saía verde-limão: mediana G 204 contra 155)."""
	from plantas_comum import preencher_fundo
	caminho = TEXTURAS / "abobora" / "textura_folha.png" if TEXTURAS else None
	if not (caminho and caminho.exists()):
		return Image.new("RGB", (lado, lado), (90, 140, 40))
	img = preencher_fundo(Image.open(caminho).convert("RGB").resize((lado, lado), Image.LANCZOS))
	a = np.asarray(img, np.float32) * np.array([0.9, 0.8, 0.85], np.float32)
	return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


ATLAS_ABOBORA = Atlas(
	cores={"cabo_ponta": (214, 196, 140), "cabo_ponta_escura": (176, 150, 96), "miolo": (232, 130, 20),
		   "miolo_escuro": (200, 96, 14), "gavinha": (120, 160, 40), "calice": (96, 136, 40),
		   "cotiledone": (96, 150, 36), "cotiledone_borda": (84, 136, 32)},
	# Faixas vizinhas com cores parecidas (lição do atlas: de longe o mipmap
	# mistura a faixa do lado).
	faixas={"rama": [(0.0, (80, 112, 38)), (0.5, (100, 140, 46)), (1.0, (118, 156, 52))],
			"peciolo": [(0.0, (90, 124, 42)), (1.0, (124, 160, 54))],
			"cabo": [(0.0, (84, 100, 40)), (0.45, (110, 106, 50)), (0.8, (140, 116, 64)), (1.0, (190, 164, 108))],
			"petala": [(0.0, (226, 116, 14)), (0.35, (242, 160, 22)), (1.0, (250, 204, 40))]},
	pele=("textura_fruto.png", (240, 120, 30)), pele2=("textura_fruto_verde.png", (100, 160, 50)),
	folha_lisa=(100, 168, 52), sulco=0.45, pele_sat=1.3, pele_luz=0.9, fundo_cores=(100, 130, 46),
	folha_img=lambda lado: _folha_abobora_img(lado))

# Ponto da textura da folha onde as nervuras se juntam (base do limbo).
BASE_FOLHA_ABOBORA = (0.5, 0.875)
# Contorno polar medido no anel externo da folha do broto (#77).
# Conserva as nervuras no atlas mesmo sem o PNG de origem.
_RAIOS_ABOBORA = (
	0.00000, 0.00000, 0.00000, 0.00000, 0.00000, 0.00000, 0.00000, 0.00000, 0.00000,
	0.00000, 0.00000, 0.00000, 0.00000, 0.01740, 0.05400, 0.12900, 0.24540, 0.33580,
	0.39440, 0.43180, 0.44500, 0.45100, 0.45820, 0.47080, 0.50000, 0.55280, 0.60600,
	0.65000, 0.67960, 0.68840, 0.68980, 0.68940, 0.69900, 0.73140, 0.76800, 0.79720,
	0.81080, 0.79640, 0.76620, 0.72840, 0.69600, 0.68580, 0.68540, 0.68320, 0.67300,
	0.64260, 0.59820, 0.54480, 0.49200, 0.46280, 0.45020, 0.44320, 0.43780, 0.42580,
	0.40640, 0.36580, 0.30860, 0.22480, 0.11800, 0.04940, 0.01600, 0.00000, 0.00000,
	0.00000, 0.00000, 0.00000, 0.00000, 0.00000, 0.00000, 0.00000, 0.00000, 0.00000,
)


def folha_lobada(m, base, frente, normal, comp, fase, *, concha=0.12, caida=0.12, ondas=0.035, aneis=5, flex_base=0.35, nivel=0):
	"""Folha redonda de 5 lóbulos em leque polar a partir da base: o recorte
	segue a textura (lóbulos e recortes de verdade), a UV é a projeção plana
	da textura. concha levanta as bordas, caida baixa a ponta e ondas faz o
	ondulado entre as nervuras."""
	m.nova_peca()
	passo = (2, 4, 6, 9)[nivel]
	angs = np.linspace(-math.pi, math.pi, 72, endpoint=False)[::passo]
	raios = _RAIOS_ABOBORA[::passo]
	aneis = min(aneis, (4, 2, 1, 1)[nivel])
	r_ponta = float(raios[np.argmin(np.abs(angs))])
	esc = comp / r_ponta
	n = norm(normal)
	f = norm(np.asarray(frente) - n * np.dot(frente, n))
	lat = np.cross(n, f)
	u0, v0, u1, v1 = REG_FOLHA
	bx, by = BASE_FOLHA_ABOBORA
	centro = m.v(base, (u0 + bx * (u1 - u0), v0 + by * (v1 - v0)), (flex_base, fase, 0.0, 1.0))
	grade = []
	for k in range(1, aneis + 1):
		rho = (k / aneis) ** 0.85
		anel = []
		for a, r in zip(angs, raios):
			rr = rho * r
			x, y = math.sin(a) * rr, math.cos(a) * rr  # y para a ponta, x para o lado
			p = np.asarray(base) + esc * (y * f + x * lat)
			alt = concha * (rr / r_ponta) ** 2 - caida * max(0.0, y / r_ponta) ** 2.2
			alt += ondas * (rr / r_ponta) ** 1.5 * math.cos(5 * a)
			p = p + esc * r_ponta * alt * n
			uv = (u0 + (bx + x) * (u1 - u0), v0 + (by - y) * (v1 - v0))
			fl = min(1.0, flex_base + (1.0 - flex_base) * rr / r_ponta)
			anel.append(m.v(p, uv, (fl, fase, 0.0, 1.0)))
		grade.append(anel)
	nn = len(angs)
	for j in range(nn):
		m.tri(centro, grade[0][j], grade[0][(j + 1) % nn])
	for k in range(aneis - 1):
		for j in range(nn):
			j2 = (j + 1) % nn
			m.quad(grade[k][j], grade[k + 1][j], grade[k + 1][j2], grade[k][j2])


def _gavinha(m, a, ini, direcao, comp, voltas, raio, fase, grossura=0.0055):
	"""Gavinha: sobe arqueada e termina num caracol que fecha."""
	d = norm(direcao)
	x, y, _ = base_ortonormal(d)
	pts = []
	n = 34
	for i in range(n):
		t = i / (n - 1)
		eixo = np.asarray(ini) + d * comp * (t ** 0.8)
		enrola = max(0.0, (t - 0.45) / 0.55)
		ang = enrola * voltas * math.tau
		r = raio * enrola ** 0.5 * (1.0 - 0.55 * enrola)
		pts.append(eixo - d * comp * 0.35 * enrola ** 1.4 + r * (math.cos(ang) * x + math.sin(ang) * y) - r * x)
	tubo(m, pts, [grossura * (1.0 - 0.55 * i / (n - 1)) for i in range(n)], 5, lambda s: a.cor("gavinha"), (0.3, 0.9), fase)


def _cabo_abobora(m, a, topo, altura, giro, fase, grosso=1.0, nivel=0):
	"""Cabo grosso de 5 quinas, alargado na base, curvo, com o corte claro."""
	lados = (16, 7, 5, 4)[nivel]
	fc = a.faixa("cabo")
	lado = dir_h(giro)
	c = bezier(topo - CIMA * altura * 0.06, topo + CIMA * altura * 0.2, topo + CIMA * altura * 0.36 + lado * altura * 0.05,
			   topo + CIMA * altura * 0.42 + lado * altura * 0.16, 8)
	raios = [altura * grosso * r for r in (0.15, 0.11, 0.085, 0.075, 0.07, 0.068, 0.068, 0.07)]
	indices = (range(8), (0, 2, 5, 7), (0, 3, 7), (0, 7))[nivel]
	c, raios = [c[i] for i in indices], [raios[i] for i in indices]
	n = len(c)
	m.nova_peca()
	aneis = []
	for i, (p, (d, x, y)) in enumerate(zip(c, quadros(c))):
		s = i / (n - 1)
		anel = []
		for k in range(lados):
			ang = math.tau * k / lados
			r = raios[i] * (1.0 - 0.16 * (0.5 - 0.5 * math.cos(5 * ang)) ** 0.7)
			anel.append(m.v(np.asarray(p) + r * (math.cos(ang) * x + math.sin(ang) * y), uv_degrade(fc, s * 0.85), (0.05, fase, 1.0, 1.0)))
		aneis.append(anel)
	for i in range(n - 1):
		for k in range(lados):
			m.quad(aneis[i][k], aneis[i][(k + 1) % lados], aneis[i + 1][(k + 1) % lados], aneis[i + 1][k])
	# Corte do cabo: tampa clara, um pouco afundada.
	d, x, y = quadros(c)[-1]
	meio = m.v(c[-1] - d * raios[-1] * 0.15, a.cor("cabo_ponta"), (0.05, fase, 1.0, 1.0))
	borda = [m.v(m.pos[v], a.cor("cabo_ponta_escura"), (0.05, fase, 1.0, 1.0)) for v in aneis[-1]]
	for k in range(lados):
		m.tri(borda[k], borda[(k + 1) % lados], meio)


def abobora_fruto(m, a, centro_chao, diam, maduro, fase, giro=0.0, gomos=10, achatar=0.8, fundo=0.11, nivel=0):
	"""Abóbora redonda e larga, gomos abaulados (meia-lua) com sulco estreito
	e vincado (cada gomo é uma peça: normais lisas no gomo, quina no sulco),
	topo afundado onde nasce o cabo e fundo apoiado no chão. A textura cobre
	cada gomo de lado a lado (o atlas escurece as beiradas = sulco)."""
	altura = diam * achatar
	perfil = [(0.0, 0.04), (0.025, 0.14), (0.06, 0.25), (0.11, 0.35), (0.18, 0.43), (0.27, 0.48), (0.38, 0.505), (0.5, 0.512),
			  (0.62, 0.5), (0.73, 0.465), (0.83, 0.4), (0.91, 0.3), (0.965, 0.17), (1.0, 0.03)]
	por_gomo = (6, 3, 2, 2)[nivel]
	indices = (range(14), (0, 2, 4, 7, 9, 11, 13), (0, 3, 7, 10, 13), (0, 4, 9, 13))[nivel]
	perfil = [perfil[i] for i in indices]
	reg = REG_PELE if maduro else REG_PELE2
	u0, v0, u1, v1 = reg
	topo = np.asarray(centro_chao) + CIMA * altura
	h = altura * 1.02
	cor = (0.05, fase, 1.0, 1.0)
	for g in range(gomos):
		m.nova_peca()
		aneis = []
		for t, r in perfil:
			y = topo[1] + altura * 0.02 - h * t
			vv = v0 + (0.04 + 0.92 * t) * (v1 - v0)
			# Perto dos polos o gomo afina (o sulco fecha no cabo e no fundo).
			polo = min(1.0, min(t, 1.0 - t) / 0.12)
			anel = []
			for k in range(por_gomo + 1):
				u = k / por_gomo
				ang = giro + math.tau * (g + u) / gomos
				bojo = math.sqrt(max(0.0, 1.0 - (2 * u - 1) ** 2))
				rr = r / achatar * h * (1.0 - fundo * polo + fundo * polo * bojo ** 0.6)
				p = np.array([topo[0] + math.cos(ang) * rr, y, topo[2] + math.sin(ang) * rr])
				anel.append(m.v(p, (u0 + (0.04 + 0.92 * u) * (u1 - u0), vv), cor))
			aneis.append(anel)
		for i in range(len(aneis) - 1):
			for k in range(por_gomo):
				m.quad(aneis[i][k], aneis[i][k + 1], aneis[i + 1][k + 1], aneis[i + 1][k])
		# Tampas dos polos (pequenas, escondidas pelo cabo e pelo chão).
		for anel, yy, sentido in ((aneis[0], topo[1] + altura * 0.02, 1), (aneis[-1], topo[1] + altura * 0.02 - h, -1)):
			c = m.v(np.array([topo[0], yy - sentido * altura * 0.04, topo[2]]), (u0 + 0.5 * (u1 - u0), v0 + (0.02 if sentido > 0 else 0.98) * (v1 - v0)), cor)
			for k in range(por_gomo):
				if sentido > 0:
					m.tri(anel[k + 1], anel[k], c)
				else:
					m.tri(anel[k], anel[k + 1], c)
	_cabo_abobora(m, a, topo - CIMA * altura * 0.03, altura * (1.0 if maduro else 1.15), giro, fase, nivel=nivel, grosso=1.0 if maduro else 0.8)
	return topo


def _flor_abobora(m, a, base, eixo, tam, fase):
	"""Flor em trombeta de 5 pétalas pontudas que abrem e viram para fora,
	laranja no fundo e amarela na borda, com estigma e cálice verde."""
	m.nova_peca()
	d = norm(eixo)
	x, y, _ = base_ortonormal(d)
	fp = a.faixa("petala")
	lados = 50
	perfil = [(0.0, 0.07), (0.15, 0.1), (0.32, 0.15), (0.5, 0.21), (0.64, 0.29), (0.76, 0.4), (0.86, 0.52), (0.94, 0.62), (1.0, 0.68)]
	aneis = []
	for i, (t, r) in enumerate(perfil):
		anel = []
		w = max(0.0, (t - 0.45) / 0.55)
		for k in range(lados):
			ang = math.tau * k / lados
			lobo = abs(math.cos(2.5 * ang)) ** 0.8  # 5 pontas
			rr = r * (1.0 - 0.45 * w * (1.0 - lobo)) * (1.0 + 0.5 * w * w * lobo)
			hh = t - 0.25 * w ** 2 * lobo  # a ponta da pétala vira para fora e cai
			p = np.asarray(base) + tam * (d * hh + rr * (math.cos(ang) * x + math.sin(ang) * y))
			anel.append(m.v(p, uv_degrade(fp, 0.1 + 0.9 * t), (0.6, fase, 0.0, 1.0)))
		aneis.append(anel)
	for i in range(len(aneis) - 1):
		for k in range(lados):
			m.quad(aneis[i][k], aneis[i][(k + 1) % lados], aneis[i + 1][(k + 1) % lados], aneis[i + 1][k])
	fundo = m.v(np.asarray(base), uv_degrade(fp, 0.0), (0.6, fase, 0.0, 1.0))
	for k in range(lados):
		m.tri(aneis[0][(k + 1) % lados], aneis[0][k], fundo)
	tubo(m, [np.asarray(base) + d * tam * 0.05, np.asarray(base) + d * tam * 0.42, np.asarray(base) + d * tam * 0.5],
		 [tam * 0.07, tam * 0.06, tam * 0.1], 6, lambda s: a.cor("miolo_escuro") if s < 0.5 else a.cor("miolo"), (0.6, 0.6), fase, tampa=True)
	# Bojo verde (ovário) e cálice.
	revolucao(m, np.asarray(base) - d * tam * 0.16, d, tam * 0.2, esfera(0.42, 6), 8, (a.cor("calice")[0] - 0.001, a.cor("calice")[1] - 0.001,
			  a.cor("calice")[0] + 0.001, a.cor("calice")[1] + 0.001), (0.5, fase, 0.0, 1.0))
	estrela(m, np.asarray(base) + d * tam * 0.02, d, tam * 0.5, 5, a.cor("calice"), a.cor("calice"), fase, alcance=0.6,
			levanta=-0.25, largura=0.06, giro=0.3, cor_r=0.6)


def _rama(m, a, pontos, raio, fase, fim_raio=None):
	fr = a.faixa("rama")
	n = len(pontos)
	raios = [raio * (1.0 - (1.0 - (fim_raio or raio) / raio) * i / (n - 1)) for i in range(n)]
	tubo(m, pontos, raios, 7, lambda s: uv_degrade(fr, 0.25 + 0.6 * s), (0.0, 0.15), fase)
	# Nós: anéis um pouco mais grossos de tanto em tanto.
	for i in range(2, n - 1, 3):
		p0, p1 = pontos[i - 1], pontos[i + 1]
		dd = norm(np.asarray(p1) - np.asarray(p0))
		tubo(m, [np.asarray(pontos[i]) - dd * raios[i] * 0.8, np.asarray(pontos[i]), np.asarray(pontos[i]) + dd * raios[i] * 0.8],
			 [raios[i] * 1.05, raios[i] * 1.3, raios[i] * 1.05], 7, lambda s: uv_degrade(fr, 0.2), (0.0, 0.0), fase)


def _arco_rama(raio, alto, voltas=0.85, n=21, giro=0.0):
	"""Rama rasteira em espiral em volta do centro, subindo um pouco no meio
	do caminho."""
	pts = []
	for i in range(n):
		t = i / (n - 1)
		ang = giro + math.tau * voltas * t
		r = raio * (0.75 + 0.35 * t)
		pts.append(np.array([math.sin(ang) * r, 0.018 + alto * math.sin(math.pi * t) ** 1.5, math.cos(ang) * r]))
	return pts


def _coroa_abobora(m, a, rng, pts, folhas, nivel, fase0=0.0):
	"""Folhas em volta do centro, como uma tigela: cada uma num pecíolo que
	sai do ponto mais perto da rama, a ponta para fora e a face para o meio.
	folhas: (ângulo a partir da frente em graus, raio, altura, comprimento,
	inclinação em graus)."""
	for i, (ang_g, raio, alt, comp, incl_g) in enumerate(folhas):
		ang = math.radians(ang_g)
		d = np.array([math.sin(ang), 0.0, math.cos(ang)])
		alvo = d * raio + CIMA * alt
		no = min(pts, key=lambda p: np.linalg.norm((p - alvo) * np.array([1, 0, 1])))
		if nivel >= 2:
			# Sem a rama, prolongar o pecíolo até a superfície do fruto.
			no = d * 0.125 + CIMA * 0.1
		_peciolo_ate(m, a, no, alvo, d, comp * rng.uniform(0.95, 1.05), math.radians(incl_g + 10 + rng.uniform(-4, 4)), fase0 + 0.13 * i, rng, nivel)


def _peciolo_ate(m, a, no, fim, d, comp, incl, fase, rng, nivel):
	fr = a.faixa("peciolo")
	no = np.asarray(no)
	fim = np.asarray(fim)
	alt = fim[1] - no[1]
	c = bezier(no, no + CIMA * alt * 0.35 + (fim - no) * np.array([0.4, 0, 0.4]), fim - d * comp * 0.1 - CIMA * alt * 0.1, fim, 7)
	indices = (range(7), (0, 3, 6), (0, 6), (0, 6))[nivel]
	raios = (0.055, 0.05, 0.045, 0.042, 0.04, 0.04, 0.042)
	tubo(m, [c[i] for i in indices], [comp * raios[i] for i in indices], (6, 4, 3, 3)[nivel], lambda s: uv_degrade(fr, s), (0.05, 0.45), fase)
	lat = np.cross(CIMA, d)
	# A face olha para cima e um pouco para o meio (a câmera do jogo gira em
	# volta, então a planta tem de ler bem de qualquer lado).
	dn = d
	frente = norm(d * math.cos(incl) + CIMA * math.sin(incl) + lat * rng.uniform(-0.12, 0.12))
	normal = norm(CIMA * math.cos(incl) - dn * math.sin(incl))
	folha_lobada(m, fim - frente * comp * 0.04, frente, normal, comp, fase, concha=rng.uniform(0.08, 0.12), caida=rng.uniform(0.34, 0.42),
				 nivel=nivel, ondas=rng.uniform(0.025, 0.04))


def abobora_fase(fase: str, rng, *, nivel=0) -> Malha:
	"""v5 (conceito culturas-v3/abobora): broto com 2 cotilédones e a primeira
	folha lobada; jovem com rama em arco, 5 folhas redondas de 5 lóbulos em
	pecíolos, flor em sino e abóbora verde pequena; pronta com rama em arco
	atrás de uma abóbora grande de 10 gomos fundos e cabo grosso, folhas em
	tigela em volta e gavinhas em caracol. A frente da planta é +Z (o jogo
	gira cada pé)."""
	a = ATLAS_ABOBORA
	m = Malha()
	frente = np.array([0.0, 0.0, 1.0])
	lado = np.array([1.0, 0.0, 0.0])
	if fase == "broto":
		fr = a.faixa("rama")
		haste = [np.zeros(3), CIMA * 0.045 + frente * 0.005, CIMA * 0.08]
		tubo(m, haste, [0.015, 0.014, 0.012], 7, lambda s: uv_degrade(fr, 0.5 + 0.4 * s), (0.0, 0.3), 0.1)
		topo = haste[-1]
		# Cotilédones ovais e gordinhos, quase deitados, com a textura do miolo
		# da folha (nervura central clara).
		u0, v0, u1, v1 = REG_FOLHA
		reg_cot = (u0 + 0.3 * (u1 - u0), v0 + 0.12 * (v1 - v0), u0 + 0.7 * (u1 - u0), v0 + 0.62 * (v1 - v0))
		for k, sinal in enumerate((1, -1)):
			d = norm(lado * sinal + CIMA * 0.18 + frente * 0.08)
			folha(m, topo, d, 0.135, 0.095, 0.2 + k * 0.3, largura_de=lambda t: largura_ovalada(t, 0.52, 0.38), abaulado=0.35,
				  dobra=0.05, caida=0.08, linhas=10, colunas=3, reg=reg_cot, uv_escala=0.9)
		fp = a.faixa("peciolo")
		c = bezier(topo, topo + CIMA * 0.015, topo + CIMA * 0.025 - frente * 0.004, topo + CIMA * 0.03 - frente * 0.008, 5)
		tubo(m, c, 0.0055, 5, lambda s: uv_degrade(fp, s), (0.3, 0.6), 0.5)
		folha_lobada(m, c[-1], norm(CIMA + frente * 0.25), norm(frente * 1.0 + CIMA * 0.25), 0.06, 0.5, concha=0.18, caida=0.06,
					 ondas=0.03, aneis=4)
		return m
	if fase == "jovem":
		pts = _arco_rama(0.09, 0.03, voltas=0.8, giro=0.9)
		_rama(m, a, pts, 0.014, 0.1, 0.009)
		_coroa_abobora(m, a, rng, pts, [(45, 0.18, 0.09, 0.2, 32), (105, 0.19, 0.15, 0.21, 40), (165, 0.16, 0.2, 0.22, 46),
										 (225, 0.19, 0.16, 0.21, 40), (290, 0.18, 0.1, 0.2, 34)], nivel=1)
		# Abóbora verde pequena num cabinho curvo, para a frente.
		no = pts[3]
		pos = frente * 0.06 + lado * 0.03
		cb = bezier(no, no + CIMA * 0.04, pos + CIMA * 0.12, pos + CIMA * 0.085, 6)
		tubo(m, cb, 0.006, 5, lambda s: uv_degrade(a.faixa("rama"), 0.7), (0.1, 0.3), 0.3)
		abobora_fruto(m, a, pos, 0.11, False, 0.3, giro=2.0, gomos=8, achatar=0.82, nivel=1)
		# Flor em trombeta num pedúnculo alto, no meio da planta.
		no = pts[10]
		eixo = norm(CIMA + frente * 0.45 - lado * 0.2)
		fim = -frente * 0.02 - lado * 0.04 + CIMA * 0.24
		tubo(m, bezier(no, no + CIMA * 0.12, fim - eixo * 0.06, fim, 7), 0.0055, 5, lambda s: uv_degrade(a.faixa("peciolo"), s), (0.1, 0.7), 0.5)
		_flor_abobora(m, a, fim, eixo, 0.1, 0.5)
		_gavinha(m, a, pts[15] + CIMA * 0.005, norm(CIMA + lado * 0.3 - frente * 0.2), 0.16, 1.6, 0.025, 0.7)
		return m
	pts = _arco_rama(0.2, 0.06, voltas=0.9, giro=0.6)
	if nivel == 0:
		_rama(m, a, pts, 0.022, 0.1, 0.014)
	elif nivel == 1:
		tubo(m, pts[::2], 0.018, 4, lambda s: uv_degrade(a.faixa("rama"), s), (0.0, 0.15), 0.1)
	abobora_fruto(m, a, np.zeros(3), 0.46, True, 0.0, giro=2.4, nivel=nivel)
	# Abertura frontal e folhas baixas deixam os gomos livres em qualquer giro.
	_coroa_abobora(m, a, rng, pts, [
		(36, 0.25, 0.075, 0.205, 22), (100, 0.25, 0.105, 0.22, 30),
		(169, 0.25, 0.13, 0.235, 34), (242, 0.25, 0.11, 0.22, 32),
		(309, 0.25, 0.08, 0.21, 24)], nivel)
	if nivel == 0:
		_gavinha(m, a, pts[4] + CIMA * 0.01, norm(CIMA + pts[4] * np.array([1.2, 0, 1.2])), 0.26, 1.6, 0.036, 0.7)
	return m


# ================================================================ alface

ATLAS_ALFACE = Atlas(cores={"coracao": (176, 214, 104)}, faixas={"talo": [(0.0, (220, 236, 180)), (1.0, (170, 210, 100))]},
					 folha_lisa=(150, 200, 80))


def LARGURA_ALFACE(t):
	"""Folha de alface: estreita na base e larga e redonda na ponta."""
	return largura_ovalada(t, 0.62, 0.45)


def alface_concha(m, raio, ang, meia, theta_base, theta_ponta, abre, fase, larg, babado=0.04, cair=0.0):
	"""Folha de alface como um pedaço de casca de esfera (taça): base embaixo,
	ponta para cima; `abre` empurra a ponta para fora e `cair` a faz tombar.
	O recorte (borda ondulada) e a UV vêm do contorno da folha do GPT."""
	m.nova_peca()
	u0, v0, u1, v1 = REG_FOLHA
	linhas, colunas = 14, 6
	maior = max(larg(i / 40) for i in range(1, 40)) or 0.5
	centro = CIMA * raio * 0.97
	grade = []
	for i in range(linhas + 1):
		t = i / linhas
		th = theta_base + (theta_ponta - theta_base) * t
		w = larg(min(max(t, 0.02), 0.98)) / maior
		linha = []
		for j in range(-colunas, colunas + 1):
			s = j / colunas
			phi = ang + s * meia * max(w, 0.0) ** 0.55
			rr = raio * (1.0 + abre * t ** 2 + babado * t ** 3 * math.sin(9 * s + 3 * t))
			p = centro + rr * np.array([math.sin(th) * math.cos(phi), math.cos(th), math.sin(th) * math.sin(phi)])
			p = p - CIMA * cair * raio * t ** 3
			uv = (u0 + (0.5 + s * larg(min(max(t, 0.02), 0.98)) * 0.97) * (u1 - u0), v0 + (0.97 - 0.93 * t) * (v1 - v0))
			f = min(1.0, 0.25 + 0.75 * t)
			linha.append(m.v(p, uv, (f, fase, 0.0, 1.0)))
		grade.append(linha)
	for i in range(linhas):
		for j in range(2 * colunas):
			m.quad(grade[i][j], grade[i][j + 1], grade[i + 1][j + 1], grade[i + 1][j])


def alface_fase(fase: str, rng) -> Malha:
	"""v2: cabeça de alface em camadas de taça (pedaços de esfera) em volta de
	um miolo fechado e redondo; borda ondulada pelo contorno da textura."""
	m = Malha()
	giro = rng.uniform(0, math.tau)
	larg, _ = contorno("alface")
	R = math.radians
	# (quantas, raio, meia largura, theta base, theta ponta, abre, cair)
	cfg = {"broto": dict(camadas=[(4, 0.035, R(40), R(172), R(55), 0.45, 0.1)], miolo=0.0),
		   "jovem": dict(camadas=[(5, 0.06, R(42), R(170), R(58), 0.45, 0.12), (4, 0.048, R(45), R(172), R(35), 0.15, 0.0)], miolo=0.0),
		   "maduro": dict(camadas=[(6, 0.085, R(42), R(168), R(62), 0.32, 0.12), (5, 0.07, R(46), R(170), R(40), 0.12, 0.0),
								   (4, 0.056, R(52), R(172), R(18), 0.0, 0.0)], miolo=0.045)}[fase]
	if cfg["miolo"]:
		u0, v0, u1, v1 = REG_FOLHA
		reg_miolo = (u0 + 0.4 * (u1 - u0), v0 + 0.6 * (v1 - v0), u0 + 0.6 * (u1 - u0), v0 + 0.85 * (v1 - v0))
		d = cfg["miolo"] * 2
		revolucao(m, CIMA * d * 1.05, -CIMA, d, esfera(0.5, 9, 1.0), 16, reg_miolo, (0.1, 0.0, 0.0, 1.0))
	for r, (n, raio, meia, tb, tp, abre, cair) in enumerate(cfg["camadas"]):
		for i in range(n):
			ang = giro + (i + 0.5 * r) * math.tau / n + rng.uniform(-0.1, 0.1)
			alface_concha(m, raio * rng.uniform(0.95, 1.05), ang, meia, tb, tp * rng.uniform(0.92, 1.08), abre, rng.uniform(0, 1),
						  larg, cair=cair)
	return m


# ================================================================ cenoura

ATLAS_CENOURA = Atlas(cores={"ombro": (226, 120, 30)}, faixas={"talo": [(0.0, (120, 160, 60)), (1.0, (130, 186, 70))]},
					  pele=("textura_raiz.png", (240, 130, 40)), folha_lisa=(110, 176, 60))


def raiz(m, topo_y, comp, raio, perfil=None, reg=REG_PELE, fase=0.0):
	perfil = perfil or [(0.0, 0.0), (0.02, 0.7), (0.07, 0.97), (0.16, 0.97), (0.38, 0.74), (0.62, 0.45), (0.84, 0.18), (1.0, 0.0)]
	# Só o que fica acima do chão (mais um dedo): o shader corta o resto, e
	# assim a base do modelo é o chão, sem precisar de "enterrar".
	corte = min(1.0, (topo_y + 0.012) / comp)
	pts = [(t, r) for t, r in perfil if t < corte]
	r_corte = np.interp(corte, [t for t, _ in perfil], [r for _, r in perfil])
	pts += [(corte, r_corte), (corte + 1e-4, 0.0)]
	revolucao(m, CIMA * topo_y, -CIMA, comp, [(t, r * raio / comp) for t, r in pts], 12, reg, (0.0, fase, 1.0, 1.0),
			  uv_vertical=(0.04, 0.96))


def cenoura_fase(fase: str, rng) -> Malha:
	a = ATLAS_CENOURA
	m = Malha()
	giro = rng.uniform(0, math.tau)
	cfg = {"broto": dict(folhas=3, alt=0.05, comp=0.05, raiz=None),
		   "jovem": dict(folhas=5, alt=0.12, comp=0.11, raiz=(0.02, 0.09, 0.022)),
		   "maduro": dict(folhas=7, alt=0.2, comp=0.17, raiz=(0.2, 0.34, 0.052))}[fase]
	ft = a.faixa("talo")
	topo = 0.0
	if cfg["raiz"]:
		acima, comp, raio = cfg["raiz"]
		raiz(m, acima, comp, raio)
		topo = acima
	n = cfg["folhas"]
	for i in range(n):
		u = (i + 0.5) / n
		ang = giro + i * 2.4
		d = dir_h(ang)
		abre = 0.25 + 0.45 * abs(math.sin(i * 1.7))
		alt = cfg["alt"] * rng.uniform(0.85, 1.1)
		base = CIMA * topo * 0.95 + d * 0.004
		fim = base + d * alt * abre + CIMA * alt
		c = bezier(base, base + CIMA * alt * 0.5, fim - CIMA * alt * 0.15, fim, 6)
		tubo(m, c, [cfg["comp"] * r for r in (0.05, 0.045, 0.04, 0.035, 0.03, 0.028)], 5, lambda s: uv_degrade(ft, s), (0.1, 0.5), u)
		dl = norm(d * abre + CIMA * 1.2)
		folha_da_textura(m, "cenoura", fim - dl * 0.004, dl, cfg["comp"] * rng.uniform(0.9, 1.1), u, abaulado=0.12, caida=0.25,
						 torcao=rng.uniform(-0.3, 0.3), flex_base=0.5)
	return m


# ================================================================ rabanete

ATLAS_RABANETE = Atlas(cores={"raiz_ponta": (240, 230, 220)},
					   faixas={"talo": [(0.0, (210, 80, 110)), (0.4, (200, 110, 120)), (1.0, (120, 170, 70))]},
					   pele=("textura_raiz.png", (220, 40, 80)), folha_lisa=(110, 176, 60))


def rabanete_fase(fase: str, rng) -> Malha:
	a = ATLAS_RABANETE
	m = Malha()
	giro = rng.uniform(0, math.tau)
	cfg = {"broto": dict(folhas=3, alt=0.04, comp=0.05, bulbo=None),
		   "jovem": dict(folhas=5, alt=0.08, comp=0.11, bulbo=(0.035, 0.045)),
		   "maduro": dict(folhas=6, alt=0.12, comp=0.15, bulbo=(0.1, 0.11))}[fase]
	ft = a.faixa("talo")
	topo = 0.0
	if cfg["bulbo"]:
		acima, diam = cfg["bulbo"]
		perfil = [(0.0, 0.0), (0.03, 0.42), (0.1, 0.78), (0.25, 0.98), (0.42, 1.0), (0.6, 0.86), (0.74, 0.55), (0.82, 0.22), (0.9, 0.07), (1.0, 0.0)]
		raiz(m, acima, diam * 1.3, diam * 0.5, perfil)
		topo = acima
	n = cfg["folhas"]
	for i in range(n):
		u = (i + 0.5) / n
		ang = giro + i * math.tau / n + rng.uniform(-0.2, 0.2)
		d = dir_h(ang)
		abre = 0.45 + 0.3 * abs(math.sin(i * 1.3))
		alt = cfg["alt"] * rng.uniform(0.85, 1.1)
		base = CIMA * topo * 0.95 + d * 0.004
		fim = base + d * alt * abre + CIMA * alt
		c = bezier(base, base + CIMA * alt * 0.6, fim - CIMA * alt * 0.1, fim, 6)
		tubo(m, c, [cfg["comp"] * r for r in (0.05, 0.045, 0.04, 0.036, 0.032, 0.03)], 6, lambda s: uv_degrade(ft, s), (0.1, 0.5), u)
		dl = norm(d * (abre + 0.3) + CIMA * 0.9)
		folha_da_textura(m, "rabanete", fim - dl * 0.004, dl, cfg["comp"] * rng.uniform(0.9, 1.1), u, abaulado=0.18, caida=0.22,
						 torcao=rng.uniform(-0.2, 0.2), flex_base=0.45)
	return m


# ================================================================ trigo e arroz

ATLAS_TRIGO = Atlas(
	cores={"verde": (96, 152, 8)}, fundo_cores=(96, 152, 8),
	# Ordem das faixas: cada grão ao lado do colmo da mesma cor (no mipmap
	# a faixa vizinha vaza e pintava manchas verdes no grão dourado).
	faixas={"grao_ouro": [(0.0, (112, 48, 2)), (0.2, (176, 96, 4)), (0.45, (210, 132, 8)), (0.64, (232, 168, 36)), (1.0, (218, 146, 20))],
			"colmo_ouro": [(0.0, (184, 104, 4)), (0.5, (206, 136, 10)), (1.0, (222, 158, 24))],
			"colmo_verde": [(0.0, (62, 112, 4)), (0.5, (82, 134, 6)), (1.0, (104, 154, 14))],
			"grao_verde": [(0.0, (52, 92, 2)), (0.2, (96, 140, 6)), (0.45, (130, 170, 14)), (0.64, (172, 202, 62)), (1.0, (148, 184, 34))]},
	folha_lisa=(113, 164, 5),
	folha_img=lambda lado: textura_folha_capim(
		lado, claro=(150, 196, 40), meio=(96, 150, 6), borda=(60, 108, 2), ponta=(80, 130, 4),
		bainha=(84, 136, 4), nervura=(176, 214, 80), nervuras=5, semente=5),
	pele2_img=lambda lado: textura_folha_capim(
		lado, claro=(220, 150, 30), meio=(192, 110, 6), borda=(150, 74, 2), ponta=(180, 100, 4),
		bainha=(172, 94, 4), nervura=(234, 178, 66), nervuras=5, semente=6))


def _espigueta(m, base, d, comp, faixa, fase, gordura=1.0, lados=8):
	"""Grão gordo do trigo, em gota (gordura < 1: grão ainda magro, do jovem)."""
	perfil = [(t, r * gordura) for t, r in ((0.0, 0.0), (0.12, 0.3), (0.4, 0.37), (0.72, 0.22), (1.0, 0.0))]
	revolucao(m, base, d, comp, perfil, lados, faixa, (0.55, fase, 0.0, 1.0), uv_vertical=(0.02, 0.98))


def _arista(m, base, d, comp, faixa, fase):
	"""Bigode fino e reto que sai da ponta do grão."""
	pts = [base, base + d * comp * 0.5, base + d * comp]
	tubo(m, pts, [0.0034, 0.0019, 0.0003], 3, lambda s: uv_degrade(faixa, 0.62 + 0.3 * s), (0.7, 1.0), fase)


def _espiga_trigo(m, base, eixo, comp, niveis, faixa, fase, lado_ref, gordura=1.0, faixa_raquis=None, leve=False, perto=False):
	"""Espiga do conceito v5 (espiga_perto.png): grãos grandes em espinha de
	peixe, alternando esquerda e direita ao longo do ráquis, cada um com
	um bigode reto apontando para cima, e o grão da ponta em pé com o bigode
	mais longo. Cada nível sai um pouco para a frente ou para trás (zigue-
	zague), o que dá volume visto de lado sem uma terceira fileira."""
	eixo = norm(eixo)
	lado = norm(lado_ref - eixo * np.dot(lado_ref, eixo))
	frente = np.cross(eixo, lado)
	ls = comp * 0.36
	passo = 0.68 / niveis
	def grao(p, d, tamanho, direcao, comprimento, topo=False, exposto=True):
		ponta = p + d * tamanho * (0.925 if topo else 0.9)
		if not leve:
			_espigueta(m, p, d, tamanho, faixa, fase, gordura)
			_arista(m, ponta, direcao, comprimento, faixa, fase)
			return
		# Um anel triangular por grão mantém o volume dos dois lados.
		cor = (0.55, fase, 0.0, 1.0)
		if perto:
			revolucao(m, p, d, tamanho, [(0, 0), (0.41, 0.5), (1, 0)], 3, faixa, cor)
		else:
			# Mesmos grãos do modelo próximo, cada um com duas faces.
			# Intercala o plano para manter a espiga visível de lado.
			m.nova_peca()
			normal = norm(lado + frente * (0.75 if np.dot(d, lado) > 0 else -0.75))
			meio = p + d * tamanho * 0.41
			raio = normal * tamanho * 0.49
			m.quad(m.v(p, uv_degrade(faixa, 0.14), cor),
				   m.v(meio + raio, uv_degrade(faixa, 0.50), cor),
				   m.v(p + d * tamanho, uv_degrade(faixa, 0.94), cor),
				   m.v(meio - raio, uv_degrade(faixa, 0.62), cor))
		if not exposto:
			return
		m.nova_peca()
		m.tri(m.v(ponta - lado * 0.0034, uv_degrade(faixa, 0.62), cor),
			  m.v(ponta + lado * 0.0034, uv_degrade(faixa, 0.62), cor),
			  m.v(ponta + direcao * comprimento, uv_degrade(faixa, 0.92), cor))

	if faixa_raquis is not None and not leve:
		tubo(m, [base - eixo * comp * 0.02, base + eixo * comp * 0.7], [0.0075, 0.005], 5,
			 lambda s: uv_degrade(faixa_raquis, 0.9), (0.75, 0.8), fase)
	for k in range(niveis):
		u = k / max(1, niveis - 1)
		# Envelope: grãos de baixo e de cima menores, os do meio maiores.
		esc = 0.84 + 0.2 * math.sin(math.pi * (0.2 + 0.6 * u)) - 0.14 * u
		z = 0.38 if k % 2 == 0 else -0.38
		for sinal in (1, -1):
			t = 0.03 + passo * k + (passo * 0.5 if sinal < 0 else 0.0)
			tilt = math.radians(24 - 7 * u)
			fora = norm(lado * sinal * math.cos(z) + frente * sinal * math.sin(z))
			p = base + eixo * comp * t + fora * comp * 0.014
			d = norm(eixo * math.cos(tilt) + fora * math.sin(tilt))
			a = tilt * 0.35
			da = norm(eixo * math.cos(a) + fora * math.sin(a))
			grao(p, d, ls * esc, da, comp * (0.3 + 0.14 * u), exposto=k >= niveis - 2)
	topo = base + eixo * comp * (0.03 + passo * niveis)
	grao(topo, eixo, ls * 0.8, eixo, comp * 0.5, topo=True)


def _colmo_reto(m, base, d, comp, raio, faixa, fase, nos=(0.42, 0.64)):
	"""Colmo reto com dois nós (anel mais grosso), afinando para o topo."""
	ss = [0.0]
	for n in nos:
		ss += [n - 0.03, n, n + 0.03]
	ss += [1.0]
	pts = [base + d * comp * s for s in ss]
	raios = [raio * (1.0 - 0.3 * s) * (1.3 if any(abs(s - n) < 1e-6 for n in nos) else 1.0) for s in ss]
	tubo(m, pts, raios, 6, lambda s: uv_degrade(faixa, s), (0.0, 0.75), fase)


def _colmo_distante(m, base, d, altura, comp, direita, fc, fg, fase):
	"""Mesma base, eixo e comprimento da espiga próxima, inclusive a arista."""
	espiga = base + d * altura
	cor = (0.55, fase, 0.0, 1.0)
	lado = norm(direita - d * np.dot(direita, d))
	for eixo in (lado, np.cross(d, lado)):
		m.nova_peca()
		larg = eixo * 0.012
		m.quad(m.v(base - larg, uv_degrade(fc, 0), cor), m.v(base + larg, uv_degrade(fc, 0), cor),
			   m.v(espiga + larg, uv_degrade(fc, 1), cor), m.v(espiga - larg, uv_degrade(fc, 1), cor))
		m.nova_peca()
		meio = espiga + d * comp * 0.43
		raio = eixo * comp * 0.245
		m.quad(m.v(espiga, uv_degrade(fg, 0.14), cor),
			   m.v(meio + raio, uv_degrade(fg, 0.5), cor),
			   m.v(espiga + d * comp, uv_degrade(fg, 0.94), cor),
			   m.v(meio - raio, uv_degrade(fg, 0.62), cor))
	m.nova_peca()
	topo = espiga + d * comp * 0.86
	m.tri(m.v(topo - lado * 0.012, uv_degrade(fg, 0.62), cor),
		  m.v(topo + lado * 0.012, uv_degrade(fg, 0.62), cor),
		  m.v(espiga + d * comp * 1.47, uv_degrade(fg, 0.92), cor))


def trigo_fase(fase: str, rng, *, leve=False, distante=False, perto=False) -> Malha:
	"""v5 (conceito refeito com hastes retas, culturas-v3/trigo-v5/A): broto em
	tufo de lâminas; jovem e pronto como um feixe de 7 colmos retos que só
	abrem um pouco desde a base, com nós, uma folha saindo de alguns colmos,
	saia de lâminas longas na base e espigas de grãos em espinha de peixe com
	bigodes retos para cima (verdes e magras no jovem, douradas no pronto)."""
	a = ATLAS_TRIGO
	m = Malha()
	giro = 0.5 + rng.uniform(-0.05, 0.05)
	direita = dir_h(giro)  # direita na foto da loja
	frente_foto = norm(np.cross(direita, CIMA))
	if fase == "broto":
		n = 9
		for i in range(n):
			u = (i + 0.5) / n - 0.5  # -0.5 (esquerda) .. 0.5 (direita)
			ang = giro + (math.pi if u < 0 else 0.0) + rng.uniform(-0.7, 0.7)
			comp = 0.11 * (1.0 - 0.45 * abs(u) * 2 * 0.5) * rng.uniform(0.85, 1.05)
			folha_capim(m, dir_h(ang) * 0.004, ang, 0.0, comp, 0.024, rng.uniform(0, 1),
						theta0=math.radians(4 + 40 * abs(u)), theta1=math.radians(12 + 80 * abs(u)), curva=1.4,
						linhas=9, colunas=2, convexo=0.9, ponta_redonda=1.1, afina_desde=0.45, abre_inicio=0.75,
						mostrar=0.4)
		return m
	maduro = fase == "maduro"
	reg_folha = REG_PELE2 if maduro else REG_FOLHA
	fg = a.faixa("grao_ouro" if maduro else "grao_verde")
	fc = a.faixa("colmo_ouro" if maduro else "colmo_verde")
	# Colmos: (inclinação para o lado da foto, inclinação para frente/trás, altura do topo da espiga).
	colmos = [(-21, 5, 0.76), (-13.5, -8, 0.86), (-6.5, 9, 0.93), (0, -3, 1.0), (7, 8, 0.92), (14, -7, 0.87), (21, 4, 0.77)]
	comp_e = 0.28 if maduro else 0.2
	esc_h = 1.0 if maduro else 0.7
	raio = 0.0105 if maduro else 0.009
	for k, (lat, prof, h) in enumerate(colmos):
		lat, prof = math.radians(lat + rng.uniform(-1.5, 1.5)), math.radians(prof)
		d = norm(CIMA + direita * math.tan(lat) + frente_foto * math.tan(prof))
		base = direita * 0.035 * math.sin(lat) * 4 + frente_foto * 0.03 * math.sin(prof) * 4
		h = h * esc_h * rng.uniform(0.97, 1.02)
		comp_c = (h - comp_e) / d[1]
		comprimento = comp_e * rng.uniform(0.95, 1.04)
		if distante:
			_colmo_distante(m, base, d, comp_c, comprimento, direita, fc, fg, 0.15 * k)
		else:
			if leve:
				tubo(m, [base, base + d * comp_c], [raio * 1.2, raio * 0.85], 3,
					 lambda s: uv_degrade(fc, s), (0.0, 0.75), 0.15 * k)
			else:
				_colmo_reto(m, base, d, comp_c, raio, fc, 0.15 * k)
			_espiga_trigo(m, base + d * comp_c, d, comprimento, 5 if maduro else 4, fg, 0.15 * k,
						  direita, 1.0 if maduro else 0.72, faixa_raquis=fc, leve=leve, perto=perto)
		# Folha que sai do nó de baixo de alguns colmos, para fora do feixe.
		if k in (0, 2, 4, 6) or (not maduro and k == 3):
			lado_f = math.copysign(1.0, lat) if abs(lat) > 1e-3 else (1.0 if k % 2 else -1.0)
			ang = giro + (0.0 if lado_f > 0 else math.pi) + rng.uniform(-0.35, 0.35)
			no = base + d * comp_c * 0.42
			tamanho = (0.3 if maduro else 0.24) * rng.uniform(0.9, 1.05)
			fase_folha = rng.uniform(0, 1)
			if distante:
				continue
			folha_capim(m, no, ang, raio * 1.1, tamanho, 0.050 if leve else 0.046, fase_folha,
						theta0=math.radians(14), theta1=math.radians(52), curva=1.6, bainha=0 if leve else 0.035,
						linhas=2 if leve else 10, colunas=1 if leve else 2, convexo=0.9, ponta_redonda=1.1, afina_desde=0.45,
						reg=reg_folha, mostrar=0.5)
	# Saia de lâminas longas em volta da base.
	n = 13
	for i in range(n):
		ang = giro + math.tau * i / n + rng.uniform(-0.2, 0.2)
		lateral = abs(math.cos(ang - giro))  # 1 nos lados da foto, 0 na frente e atrás
		comp = (0.4 + 0.13 * lateral) * (1.0 if maduro else 0.95) * rng.uniform(0.85, 1.05)
		if distante:
			m.nova_peca()
			cor = (0.3, rng.uniform(0, 1), 0.0, 1.0)
			lado = dir_h(ang + math.pi / 2) * 0.042
			ponta = (dir_h(ang) * 0.65 + CIMA * 0.68) * comp
			m.tri(m.v(-lado, uv_degrade(fc, 0), cor), m.v(lado, uv_degrade(fc, 0), cor),
				  m.v(ponta, uv_degrade(fc, 0.65), cor))
			continue
		folha_capim(m, dir_h(ang) * 0.006, ang, 0.0, comp, 0.070 if leve else (0.064 if maduro else 0.056), rng.uniform(0, 1),
					theta0=math.radians(6 + 10 * (i % 2) + 6 * lateral), theta1=math.radians((48 if maduro else 44) + 40 * lateral),
					curva=1.7, linhas=2 if leve else 10, colunas=1 if leve else 2, convexo=0.9, ponta_redonda=1.1, afina_desde=0.45,
					abre_inicio=0.7, reg=reg_folha, mostrar=0.5)
	return m


# ================================================================ arroz

def textura_grao_arroz(lado, *, claro, meio, escuro, sulcos=2, semente=7):
	"""Casca do grão de arroz (conceito arroz-v5/A, cacho_perto.png): dourada,
	com um risco fino ao comprido de cada lado (u dá a volta no grão) e as pontas mais
	escuras (v vai da base, em cima, à ponta, embaixo)."""
	ys, xs = np.mgrid[0:lado, 0:lado].astype(np.float32)
	u = (xs + 0.5) / lado
	t = (ys + 0.5) / lado
	c = lambda cor: np.array(cor, np.float32)[None, None, :]
	img = c(claro) * np.ones((lado, lado, 1), np.float32)
	ks = ((0.5 + 0.5 * np.cos(u * math.tau * sulcos)) ** 30)[..., None] * 0.35
	img = img * (1 - ks) + c(meio) * ks
	kp = ((np.abs(t - 0.5) * 2) ** 2.5)[..., None] * 0.65
	img = img * (1 - kp) + c(escuro) * kp
	rng = np.random.default_rng(semente)
	ruido = rng.normal(0, 1, (lado // 16, lado // 16)).astype(np.float32)
	ruido = np.asarray(Image.fromarray(((ruido * 20) + 128).clip(0, 255).astype(np.uint8)).resize((lado, lado), Image.BICUBIC), np.float32)
	img *= (1.0 + (ruido - 128.0) / 128.0 * 0.04)[..., None]
	return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))


ATLAS_ARROZ = Atlas(
	cores={"verde": (128, 166, 12)}, fundo_cores=(128, 166, 12),
	# Ordem das faixas: o ráquis amarelo encosta (pela borda do atlas) na casca
	# dourada, e o grão verde encosta no fundo verde da grade de cores.
	faixas={"ramo": [(0.0, (184, 160, 10)), (1.0, (214, 184, 24))],
			"colmo": [(0.0, (120, 148, 6)), (0.6, (156, 172, 12)), (1.0, (186, 186, 22))],
			"colmo_verde": [(0.0, (96, 136, 4)), (0.6, (128, 162, 8)), (1.0, (150, 180, 18))],
			"grao_verde": [(0.0, (84, 124, 2)), (0.25, (120, 156, 6)), (0.6, (164, 194, 30)), (1.0, (130, 166, 12))]},
	pele=(None, (226, 168, 14)),
	folha_lisa=(140, 170, 10),
	folha_img=lambda lado: textura_folha_capim(
		lado, claro=(128, 160, 20), meio=(82, 118, 4), borda=(52, 82, 2), ponta=(144, 140, 8),
		bainha=(92, 122, 6), nervura=(160, 184, 60), nervuras=5, semente=8),
	pele2_img=lambda lado: textura_grao_arroz(lado, claro=(228, 152, 16), meio=(184, 104, 6), escuro=(154, 80, 2)))

PERFIL_GRAO_ARROZ = [(0.0, 0.0), (0.12, 0.2), (0.42, 0.3), (0.78, 0.25), (1.0, 0.0)]
PERFIL_GRAO_ARROZ_VERDE = [(0.0, 0.0), (0.14, 0.16), (0.45, 0.21), (0.8, 0.15), (1.0, 0.0)]


def _grao_arroz(m, base, d, comp, reg, fase, lados=7):
	revolucao(m, base, d, comp, PERFIL_GRAO_ARROZ, lados, reg, (0.8, fase, 0.0, 1.0), achatar=0.82)


def _cacho_arroz(m, a, fora, alt_pico, inclina, comp, nos, grao, fase, rng):
	"""Haste + cacho pendente do conceito (cacho_perto.png): a haste sobe
	quase reta, o ráquis vira por cima num arco e cai, e os grãos gordos se
	agrupam em volta dele (3 por nó, girando 60 graus a cada nó), apontando
	para a ponta do cacho. fora: direção (no chão) para onde o cacho cai."""
	lateral = norm(np.cross(CIMA, fora))
	direcao = lambda th: math.cos(th) * CIMA + math.sin(th) * fora
	# Ráquis relativo ao topo da haste: vira num arco (na primeira metade do
	# comprimento) e depois pende, sem se afastar muito do meio da planta.
	n_r = 14
	th0, th1 = inclina, math.radians(170)
	passo = comp / n_r
	rel = [np.zeros(3)]
	for i in range(n_r):
		u = (i + 0.5) / n_r
		k_ = min(1.0, u / 0.55)
		th = th0 + (th1 - th0) * (1 - (1 - k_) ** 2)
		rel.append(rel[-1] + passo * direcao(th))
	sobe = max(float(q[1]) for q in rel)
	h_haste = alt_pico - sobe
	topo = fora * 0.006 + direcao(inclina) * (h_haste / math.cos(inclina))
	base = fora * 0.006
	haste = [base + (topo - base) * s for s in np.linspace(0, 1, 6)]
	fc = a.faixa("colmo")
	tubo(m, haste, [0.0075 - 0.0025 * s for s in np.linspace(0, 1, 6)], 5, lambda s: uv_degrade(fc, s), (0.0, 0.55), fase)
	raquis = [topo + q for q in rel]
	fr = a.faixa("ramo")
	tubo(m, raquis, [0.005 - 0.0025 * s for s in np.linspace(0, 1, n_r + 1)], 4, lambda s: uv_degrade(fr, s), (0.55, 1.0), fase)
	qs = quadros(raquis)
	for k in range(nos):
		u = 0.1 + 0.86 * k / max(1, nos - 1)
		x = u * n_r
		i = min(n_r - 1, int(x))
		f = x - i
		p = raquis[i] * (1 - f) + raquis[i + 1] * f
		t_ = norm(qs[i][0] * (1 - f) + qs[i + 1][0] * f)
		y_ = norm(np.cross(t_, lateral))
		x_ = norm(np.cross(y_, t_))
		esc = 0.72 + 0.34 * math.sin(math.pi * min(1.0, u * 1.1)) - 0.06 * u
		phi0 = k * math.pi / 3 + rng.uniform(-0.2, 0.2)
		for j in range(3):
			phi = phi0 + j * math.tau / 3
			radial = math.cos(phi) * y_ + math.sin(phi) * x_
			tilt = math.radians(17 + rng.uniform(-3, 3))
			d = norm(t_ * math.cos(tilt) + radial * math.sin(tilt))
			_grao_arroz(m, p + radial * 0.013, d, grao * esc * rng.uniform(0.94, 1.04), REG_PELE2, fase)
	_grao_arroz(m, raquis[-1] - qs[-1][0] * grao * 0.25, qs[-1][0], grao * 0.86, REG_PELE2, fase)


def _cacho_arroz_jovem(m, a, base, d, comp_haste, comp, nos, grao, fase, rng):
	"""Cacho ainda verde do jovem: em pé, fino, grãos colados ao eixo em duas
	fileiras alternadas, com a ponta levemente curvada."""
	fc = a.faixa("colmo_verde")
	topo = base + d * comp_haste
	tubo(m, [base + d * comp_haste * s for s in np.linspace(0, 1, 6)], [0.0065 - 0.002 * s for s in np.linspace(0, 1, 6)], 5,
		 lambda s: uv_degrade(fc, s), (0.0, 0.6), fase)
	lado = norm(np.cross(CIMA, d))
	if np.linalg.norm(lado) < 1e-6:
		lado = np.array([1.0, 0.0, 0.0])
	frente = norm(np.cross(d, lado))
	eixo_fim = norm(d + frente * 0.2)
	eixo = [topo + (d * (1 - s) + eixo_fim * s) * comp * s for s in np.linspace(0, 1, 5)]
	tubo(m, eixo, [0.0045, 0.004, 0.0035, 0.003, 0.002], 4, lambda s: uv_degrade(fc, 1.0), (0.6, 1.0), fase)
	fg = a.faixa("grao_verde")
	for k in range(nos):
		u = 0.05 + 0.78 * k / max(1, nos - 1)
		ax = norm(d * (1 - u) + eixo_fim * u)
		p = topo + (d * (1 - u) + eixo_fim * u) * comp * u
		esc = 0.85 + 0.2 * math.sin(math.pi * u) - 0.15 * u
		for sinal in (1, -1):
			giro = math.radians(55 if k % 2 == 0 else 125) * sinal
			radial = math.cos(giro) * lado + math.sin(giro) * frente
			dd = norm(ax * math.cos(math.radians(11)) + radial * math.sin(math.radians(11)))
			revolucao(m, p + radial * 0.004, dd, grao * esc * rng.uniform(0.94, 1.04), PERFIL_GRAO_ARROZ_VERDE, 5, fg,
					  (0.7, fase, 0.0, 1.0), achatar=0.82, uv_vertical=(0.05, 0.95))
	pt = topo + eixo_fim * comp * 0.88
	revolucao(m, pt, eixo_fim, grao * 0.8, PERFIL_GRAO_ARROZ_VERDE, 5, fg, (0.8, fase, 0.0, 1.0), achatar=0.82, uv_vertical=(0.05, 0.95))


def _touceira_arroz(m, rng, escala, aneis):
	"""Leque de lâminas longas e arqueadas do conceito: as de dentro sobem
	quase retas e só a ponta cai; as de fora abrem e despencam para os lados."""
	giro = rng.uniform(0, math.tau)
	for r, (n, comp, th0, th1, curva, largura) in enumerate(aneis):
		desloc = rng.uniform(0, math.tau)
		for i in range(n):
			ang = giro + desloc + math.tau * (i + 0.5 * (r % 2)) / n + rng.uniform(-0.18, 0.18)
			folha_capim(m, dir_h(ang) * 0.006 * (1 + r), ang, 0.0, comp * escala * rng.uniform(0.9, 1.06), largura * rng.uniform(0.92, 1.05),
						rng.uniform(0, 1), theta0=math.radians(th0 + rng.uniform(-3, 3)), theta1=math.radians(th1 + rng.uniform(-8, 8)),
						curva=curva, linhas=11, colunas=1, convexo=0.9, ponta_redonda=0.9, afina_desde=0.55, abre_inicio=0.3,
						concentra=1.05,
						flex=(0.05, 1.0))


def arroz_fase(fase: str, rng) -> Malha:
	"""v5 (conceito novo, culturas-v3/arroz-v5/A): broto em tufo de lâminas
	finas; jovem em touceira cheia de lâminas arqueadas com 4 cachos verdes
	em pé; pronto em touceira maior com 6 cachos dourados que sobem, viram
	por cima e caem em volta da planta, cheios de grãos gordos."""
	a = ATLAS_ARROZ
	m = Malha()
	if fase == "broto":
		n = 9
		giro = rng.uniform(0, math.tau)
		for i in range(n):
			dentro = i < 3
			ang = giro + math.tau * i / (3 if dentro else 6) + rng.uniform(-0.3, 0.3)
			comp = (0.25 if dentro else 0.2) * rng.uniform(0.9, 1.05)
			folha_capim(m, dir_h(ang) * 0.004, ang, 0.0, comp, 0.036, rng.uniform(0, 1),
						theta0=math.radians(3 if dentro else 14), theta1=math.radians(16 if dentro else 52), curva=1.5,
						linhas=9, colunas=2, convexo=0.9, ponta_redonda=1.0, afina_desde=0.45, abre_inicio=0.7)
		return m
	if fase == "jovem":
		_touceira_arroz(m, rng, 0.7, [(4, 0.92, 2, 44, 1.8, 0.048), (8, 0.92, 3, 100, 2.6, 0.085), (8, 0.85, 6, 135, 2.6, 0.085),
									   (7, 0.74, 10, 155, 2.3, 0.08), (5, 0.6, 18, 165, 2.0, 0.075)])
		giro = rng.uniform(0, math.tau)
		for k in range(4):
			ang = giro + math.tau * k / 4 + rng.uniform(-0.25, 0.25)
			lean = math.radians(7 + 3 * (k % 2))
			d = norm(CIMA * math.cos(lean) + dir_h(ang) * math.sin(lean))
			alt = (0.78 if k % 2 == 0 else 0.72) * rng.uniform(0.97, 1.02)
			comp = 0.19
			_cacho_arroz_jovem(m, a, dir_h(ang) * 0.01, d, (alt - comp) / d[1], comp, 7, 0.056, 0.25 * k, rng)
		return m
	_touceira_arroz(m, rng, 1.0, [(5, 0.92, 2, 48, 1.8, 0.052), (9, 0.92, 3, 100, 2.6, 0.095), (9, 0.85, 6, 135, 2.6, 0.095),
								  (8, 0.74, 10, 155, 2.3, 0.09), (6, 0.6, 18, 165, 2.0, 0.085)])
	giro = rng.uniform(0, math.tau)
	picos = [0.98, 0.82, 0.94, 0.76, 0.9, 0.84]
	for k, pico in enumerate(picos):
		ang = giro + math.tau * k / 6 + rng.uniform(-0.2, 0.2)
		inclina = math.radians(4 + 3 * (k % 2) + rng.uniform(-1.5, 1.5))
		_cacho_arroz(m, a, dir_h(ang), pico * rng.uniform(0.98, 1.02), inclina, 0.42 * rng.uniform(0.95, 1.05), 7, 0.088,
					 0.17 * k, rng)
	return m


# ================================================================ batata

ATLAS_BATATA = Atlas(
	cores={"petala": (250, 248, 240), "petala_base": (236, 236, 220), "miolo": (248, 200, 40), "miolo_escuro": (230, 170, 30),
		   "botao": (150, 190, 90)},
	faixas={"caule": [(0.0, (92, 140, 50)), (1.0, (130, 180, 64))]},
	pele=("textura_batata.png", (210, 160, 90)), folha_lisa=(100, 168, 52), pele_sat=0.62, pele_luz=0.92)


def batata_folha_composta(m, a, no, d, comp, tam, fase, rng, pares=1):
	fc = a.faixa("caule")
	fim = no + d * comp + CIMA * comp * 0.3
	c = bezier(no, no + d * comp * 0.3 + CIMA * comp * 0.35, fim - d * comp * 0.2 + CIMA * 0.02, fim, 6)
	tubo(m, c, [tam * r for r in (0.06, 0.05, 0.045, 0.04, 0.035, 0.03)], 6, lambda s: uv_degrade(fc, 0.5 + 0.5 * s), (0.2, 0.6), fase)
	dd = norm(c[-1] - c[-2])
	folha_da_textura(m, "batata", fim - dd * tam * 0.03, norm(dd + CIMA * 0.4), tam, fase, linhas=12, colunas=2,
					 abaulado=0.25, caida=0.18, torcao=rng.choice([-1, 1]) * rng.uniform(0.35, 0.6), flex_base=0.5, alarga=1.15)
	lado = norm(np.cross(CIMA, dd))
	for p in range(pares):
		ponto = c[3 - p]
		for sinal in (1, -1):
			dl = norm(lado * sinal + dd * 0.6 + CIMA * 0.35)
			folha_da_textura(m, "batata", ponto, dl, tam * 0.75, fase, linhas=10, colunas=2, abaulado=0.25, caida=0.15,
							 torcao=sinal * rng.uniform(0.3, 0.55), flex_base=0.5, alarga=1.15)


def batata_fase(fase: str, rng) -> Malha:
	a = ATLAS_BATATA
	m = Malha()
	giro = rng.uniform(0, math.tau)
	cfg = {"broto": dict(h=0.08, nos=2, comp=0.06, tam=0.11, pares=0, flores=0, batatas=0),
		   "jovem": dict(h=0.3, nos=6, comp=0.1, tam=0.15, pares=1, flores=3, batatas=0),
		   "maduro": dict(h=0.4, nos=8, comp=0.12, tam=0.18, pares=2, flores=5, batatas=3)}[fase]
	h = cfg["h"]
	fc = a.faixa("caule")
	passos = 8
	caule = [np.array([0.006 * math.sin(i * 0.9), h * i / (passos - 1), 0.005 * math.sin(i * 0.6 + 1)]) for i in range(passos)]
	tubo(m, caule, [(0.004 + 0.016 * h) * (1.15 - 0.5 * i / (passos - 1)) for i in range(passos)], 7, lambda s: uv_degrade(fc, s), (0.0, 0.4), 0.2)
	for i in range(cfg["nos"]):
		s = (i + 0.5) / cfg["nos"]
		no = caule[min(int((0.08 + 0.8 * s) * (passos - 1)), passos - 1)]
		ang = giro + i * 2.4
		tam = cfg["tam"] * (1.15 - 0.35 * s)
		# As de baixo mais deitadas e compridas: cobrem o chão.
		d = norm(dir_h(ang) + CIMA * (0.25 + 0.5 * s))
		batata_folha_composta(m, a, no, d, cfg["comp"] * (1.25 - 0.55 * s), tam, rng.uniform(0, 1), rng,
							  cfg["pares"] if s < 0.7 else 1 if cfg["pares"] else 0)
		if fase == "broto":
			batata_folha_composta(m, a, no, norm(-dir_h(ang) + CIMA * 0.1), cfg["comp"], tam, rng.uniform(0, 1), rng, 0)
	topo = caule[-1]
	batata_folha_composta(m, a, topo, norm(CIMA + dir_h(giro) * 0.3), cfg["comp"] * 0.5, cfg["tam"] * 0.8, 0.3, rng, 0)
	# Flores brancas em buquê no alto.
	for j in range(cfg["flores"]):
		d = dir_h(giro + 0.8 + j * math.tau / max(cfg["flores"], 1))
		fim = topo + d * 0.045 + CIMA * (0.06 + 0.012 * (j % 2))
		tubo(m, bezier(topo, topo + CIMA * 0.03, fim - d * 0.01, fim, 4), 0.003, 5, lambda s: uv_degrade(fc, 0.9), (0.4, 0.8), 0.6)
		flor(m, fim, norm(CIMA + d * 0.6), 0.045, 0.6, a.cor("petala"), a.cor("petala_base"), a.cor("miolo"), a.cor("miolo_escuro"),
			 pontuda=False, miolo=0.2)
	# Batatas na base, por fora, meio desenterradas.
	for j in range(cfg["batatas"]):
		# Inteiras, deitadas no chão na frente da planta.
		d = dir_h(giro + math.pi + (j - 1) * 0.75)
		comp = 0.2 * (1.0 - 0.08 * j)
		centro = d * (0.1 + 0.03 * (j % 2)) + CIMA * comp * 0.38
		eixo = norm(dir_h(giro + j * 1.9 + 0.6) + CIMA * 0.08)
		revolucao(m, centro - eixo * comp * 0.5, eixo, comp, [(0, 0), (0.06, 0.25), (0.2, 0.4), (0.5, 0.44), (0.8, 0.38), (0.94, 0.22), (1, 0)],
				  12, REG_PELE, (0.0, 0.0, 1.0, 1.0), achatar=0.82)
	return m


# ================================================================ registro

CULTURAS = {
	"milho": dict(atlas=ATLAS_MILHO, montar=milho_fase,
				  arquivos={"broto": "milho_broto.glb", "jovem": "milho_jovem.glb", "maduro": "milho_maduro.glb"}),
	"tomate": dict(atlas=ATLAS_TOMATE, montar=tomate_fase,
				   arquivos={"broto": "tomate_broto.glb", "jovem": "tomate_jovem.glb", "maduro": "tomate.glb"}),
	"abobora": dict(atlas=ATLAS_ABOBORA, montar=abobora_fase,
					arquivos={"broto": "abobora_broto.glb", "jovem": "abobora_jovem.glb", "maduro": "abobora.glb"}),
	"alface": dict(atlas=ATLAS_ALFACE, montar=alface_fase,
				   arquivos={"broto": "alface_broto.glb", "jovem": "alface_jovem.glb", "maduro": "alface.glb"}),
	"cenoura": dict(atlas=ATLAS_CENOURA, montar=cenoura_fase,
					arquivos={"broto": "cenoura_broto.glb", "jovem": "cenoura_jovem.glb", "maduro": "cenoura.glb"}),
	"rabanete": dict(atlas=ATLAS_RABANETE, montar=rabanete_fase,
					 arquivos={"broto": "rabanete_broto.glb", "jovem": "rabanete_jovem.glb", "maduro": "rabanete.glb"}),
	"trigo": dict(atlas=ATLAS_TRIGO, montar=trigo_fase,
				  arquivos={"broto": "trigo_broto.glb", "jovem": "trigo_jovem.glb", "maduro": "trigo.glb"}),
	"arroz": dict(atlas=ATLAS_ARROZ, montar=arroz_fase,
				  arquivos={"broto": "arroz_broto.glb", "jovem": "arroz_jovem.glb", "maduro": "arroz.glb"}),
	"batata": dict(atlas=ATLAS_BATATA, montar=batata_fase,
				   arquivos={"broto": "batata_broto.glb", "jovem": "batata_jovem.glb", "maduro": "batata.glb"}),
}


def gerar_trigo_intermediario(pasta, semente):
	m = trigo_fase("maduro", np.random.default_rng(semente), leve=True)
	escrever_glb(m, "trigo_atlas.jpg", pasta / "trigo_intermediario.glb", "trigo_intermediario", GERADOR)
	m = trigo_fase("maduro", np.random.default_rng(semente), distante=True)
	escrever_glb(m, "trigo_atlas.jpg", pasta / "trigo_distante.glb", "trigo_distante", GERADOR)
	m = trigo_fase("maduro", np.random.default_rng(semente), leve=True, perto=True)
	escrever_glb(m, "trigo_atlas.jpg", pasta / "trigo_perto.glb", "trigo_perto", GERADOR)


def main():
	ap = argparse.ArgumentParser()
	ap.add_argument("--texturas", type=Path, default=None)
	ap.add_argument("--saida", type=Path, required=True)
	ap.add_argument("--so", default="")
	ap.add_argument("--semente", type=int, default=5)
	args = ap.parse_args()
	global TEXTURAS
	TEXTURAS = args.texturas
	escolhidas = [c for c in args.so.split(",") if c] or list(CULTURAS)
	for nome in escolhidas:
		c = CULTURAS[nome]
		pasta = args.saida / nome
		pasta.mkdir(parents=True, exist_ok=True)
		nome_atlas = f"{nome}_atlas.jpg"
		if nome != "abobora" or args.texturas or not (pasta / nome_atlas).exists():
			c["atlas"].montar(args.texturas / nome if args.texturas else None).save(pasta / nome_atlas, "JPEG", quality=90)
		if nome == "abobora":
			for nivel, faixa in enumerate(("perto", "intermediario", "distante"), 1):
				m = abobora_fase("maduro", np.random.default_rng(args.semente), nivel=nivel)
				escrever_glb(m, nome_atlas, pasta / f"abobora_{faixa}.glb", f"abobora_{faixa}", GERADOR)
				print(f"abobora/{faixa}: {m.quantos()} tri")
		if nome == "milho":
			for nivel, faixa in enumerate(("perto", "intermediario", "distante"), 1):
				m = milho_fase("maduro", np.random.default_rng(args.semente), nivel=nivel)
				escrever_glb(m, nome_atlas, pasta / f"milho_{faixa}.glb", f"milho_{faixa}", GERADOR)
				print(f"milho/{faixa}: {m.quantos()} tri")
		if nome == "trigo":
			gerar_trigo_intermediario(pasta, args.semente)
		for fase, arquivo in c["arquivos"].items():
			rng = np.random.default_rng(args.semente)
			m = c["montar"](fase, rng)
			escrever_glb(m, nome_atlas, pasta / arquivo, f"{nome}_{fase}", GERADOR)
			p = np.asarray(m.pos)
			print(f"{nome}/{arquivo}: {m.quantos()} tri, altura {p[:, 1].max():.3f}, raio {np.hypot(p[:, 0], p[:, 2]).max():.3f}, y min {p[:, 1].min():.3f}")


if __name__ == "__main__":
	main()
