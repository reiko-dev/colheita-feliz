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

from plantas_comum import (contorno_da_textura, quadros, CIMA, REG_FOLHA, REG_PELE, REG_PELE2, Atlas, Malha, bezier, dir_h, domo, esfera,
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

ATLAS_MILHO = Atlas(
	cores={"pendao": (232, 196, 92), "pendao_claro": (246, 220, 120), "cabelo": (226, 170, 84),
		   "botao": (150, 190, 70)},
	faixas={"caule": [(0.0, (120, 150, 60)), (0.3, (140, 182, 66)), (1.0, (160, 200, 80))],
			"pendao": [(0.0, (180, 170, 80)), (1.0, (246, 214, 110))]},
	pele=("textura_espiga.png", (246, 196, 40)), pele2=("textura_palha.png", (130, 180, 60)),
	folha_lisa=(120, 180, 60))


def milho_fase(fase: str, rng) -> Malha:
	"""v2: folhas largas da textura (contorno do GPT) arqueadas, alternadas em
	dois lados como no conceito; caule grosso com nós; espigas meio cobertas
	pela palha; pendão denso só no maduro."""
	a = ATLAS_MILHO
	m = Malha()
	cfg = {
		"broto": dict(caule=0.05, folhas=3, comp=0.15, raio=0.012, pendao=0, espigas=0),
		"jovem": dict(caule=0.5, folhas=6, comp=0.3, raio=0.022, pendao=1, espigas=0),
		"maduro": dict(caule=0.95, folhas=8, comp=0.42, raio=0.03, pendao=2, espigas=2),
	}[fase]
	h = cfg["caule"]
	passos = 16
	pontos = [np.array([0.003 * math.sin(i * 0.7), h * i / (passos - 1), 0.002 * math.cos(i * 0.5)]) for i in range(passos)]
	raios = []
	n_nos = max(2, cfg["folhas"] // 2 + 1)
	for i in range(passos):
		s = i / (passos - 1)
		no = 1.0 + 0.16 * max(0.0, math.cos(s * math.pi * 2 * n_nos)) ** 10
		raios.append(cfg["raio"] * (1.12 - 0.42 * s) * no)
	faixa = a.faixa("caule")
	tubo(m, pontos, raios, 10, lambda s: uv_degrade(faixa, s), (0.0, 0.3), 0.1, tampa=True)
	giro = rng.uniform(0, math.tau)
	n = cfg["folhas"]
	for i in range(n):
		s = (i + 0.5) / n
		if fase == "broto":
			y = h * (0.55 + 0.45 * s)
			ang = giro + i * (math.tau / 3)
			comp = cfg["comp"] * (0.75 + 0.35 * i / (n - 1))
			subida, caida, abre = 0.7, 0.55, 0.75
		else:
			y = h * (0.1 + 0.86 * s)
			# Dois lados (dístico), girando um pouco a cada par.
			ang = giro + (i % 2) * math.pi + (i // 2) * 0.45 + rng.uniform(-0.1, 0.1)
			comp = cfg["comp"] * (1.08 - 0.42 * s) * rng.uniform(0.95, 1.05)
			subida, caida, abre = 0.45 + 0.15 * s, 0.75 - 0.2 * s, 0.92
		d = dir_h(ang)
		inicio = np.array([0.0, y, 0.0]) + d * cfg["raio"] * 0.5
		c = caminho_arqueado(inicio, d, comp, subida, caida, passos=12, abre=abre)
		# Rolagem: a folha mostra a face para o lado (como no conceito) e não só a quina.
		rol = (0.55 if (i % 2 == 0) else -0.55) + rng.uniform(-0.1, 0.1)
		fita_da_textura(m, "milho", c, rng.uniform(0, 1), dobra=0.22, flex=(0.15, 1.0), colunas=3,
						torcao=rng.uniform(-0.12, 0.12), rolagem=rol, alarga=1.1)
	topo = np.array([0.0, h, 0.0])
	fp = a.faixa("pendao")
	if cfg["pendao"] == 1:
		# Botão do pendão: espiguinha verde-amarelada com 3 ramos fechados.
		for k in range(4):
			d = dir_h(giro + k * math.tau / 4)
			base = topo - CIMA * 0.01
			c = bezier(base, base + CIMA * 0.03 + d * 0.004, base + CIMA * 0.06 + d * 0.01, base + CIMA * (0.08 + 0.01 * (k == 0)) + d * 0.012 * (k > 0), 5)
			tubo(m, c, [0.014, 0.016, 0.013, 0.008, 0.001], 6, lambda s, k=k: (0.6 + 0.3 * s, 0.1 + 0.08 * k), (0.4, 0.8), 0.3)
	elif cfg["pendao"] == 2:
		eixo_top = topo + CIMA * 0.2
		tubo(m, [topo, topo + CIMA * 0.1, eixo_top], [0.011, 0.008, 0.002], 6, lambda s: uv_degrade(fp, 0.3 + 0.7 * s), (0.3, 0.7), 0.3)
		for k in range(11):
			d = dir_h(giro + k * 2.4)
			base = topo + CIMA * (0.03 + 0.014 * (k % 6))
			comp = 0.15 + 0.035 * (k % 3)
			c = bezier(base, base + CIMA * comp * 0.7 + d * comp * 0.15, base + d * comp * 0.6 + CIMA * comp * 0.9,
					   base + d * comp * 0.95 + CIMA * comp * 0.55, 7)
			# Ramos com a textura dos grãos (dourado granulado, como no conceito).
			tubo(m, c, [0.012, 0.015, 0.015, 0.014, 0.012, 0.008, 0.002], 6,
				 lambda s, k=k: (0.6 + 0.3 * s, 0.06 + 0.035 * k), (0.5, 1.0), 0.3 + 0.07 * k)
	for e in range(cfg["espigas"]):
		y = h * (0.42 + 0.17 * e)
		d = dir_h(giro + math.pi / 2 + e * math.pi + 0.25)
		eixo = norm(CIMA * 1.0 + d * 0.62)
		base = np.array([0.0, y, 0.0]) + d * cfg["raio"] * 0.8
		comp = 0.3
		raio_e = 0.21
		revolucao(m, base + eixo * comp * 0.1, eixo, comp,
				  [(0, 0), (0.03, 0.12), (0.12, 0.19), (0.4, raio_e), (0.7, 0.18), (0.88, 0.13), (0.97, 0.06), (1, 0)], 14,
				  REG_PELE, (0.25, 0.4, 1.0, 1.0))
		# Palha: quatro folhas largas abraçando a espiga até 2/3 e abrindo na ponta.
		x_ = norm(np.cross(eixo, CIMA))
		y_ = np.cross(eixo, x_)
		u0, v0, u1, v1 = REG_PELE2
		for k in range(4):
			ang = k * math.tau / 4 + 0.3
			radial = math.cos(ang) * x_ + math.sin(ang) * y_
			r0 = comp * raio_e * 0.95
			comp_p = comp * (0.62 + 0.12 * (k % 2))
			c = bezier(base, base + eixo * comp_p * 0.35 + radial * r0 * 1.15, base + eixo * comp_p * 0.75 + radial * r0 * 1.12,
					   base + eixo * comp_p + radial * r0 * 1.35, 8)
			fita(m, c, comp * 0.3, rng.uniform(0, 1),
				 largura_de=lambda t: (0.55 + 0.45 * math.sin(math.pi * min(t * 1.2, 1))) * (1 - t ** 4) * 0.5,
				 dobra=-0.5, uv_de=lambda t, s, u0=u0, v0=v0, u1=u1, v1=v1: (u0 + (0.5 + s * 0.4) * (u1 - u0), v0 + (0.05 + t * 0.9) * (v1 - v0)),
				 flex=(0.2, 0.4), colunas=3)
		ponta = base + eixo * comp * 1.08
		uc = a.cor("cabelo")
		for k in range(6):
			d2 = norm(eixo * 0.6 + 0.6 * dir_h(k * math.tau / 6))
			c = [ponta - eixo * 0.015, ponta + d2 * 0.025, ponta + d2 * 0.045 - CIMA * 0.012]
			tubo(m, c, [0.004, 0.003, 0.0015], 4, lambda s, uc=uc: uc, (0.4, 0.6), 0.5)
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

ATLAS_ABOBORA = Atlas(
	cores={"cabo": (110, 120, 50), "cabo_escuro": (90, 96, 44), "petala": (252, 200, 40),
		   "petala_base": (236, 160, 30), "miolo": (240, 150, 30), "miolo_escuro": (210, 120, 20),
		   "gavinha": (130, 170, 60)},
	faixas={"rama": [(0.0, (96, 140, 50)), (1.0, (130, 180, 64))],
			"cabo": [(0.0, (120, 130, 60)), (0.6, (110, 104, 52)), (1.0, (96, 84, 46))]},
	pele=("textura_fruto.png", (240, 120, 30)), pele2=("textura_fruto_verde.png", (100, 160, 50)),
	folha_lisa=(100, 168, 52), sulco=0.45)


def abobora_fruto(m, a, centro_chao, altura, maduro, fase):
	"""Abóbora achatada com gomos suaves, apoiada no chão, cabo grosso no topo."""
	perfil = [(0.0, 0.0), (0.015, 0.14), (0.05, 0.3), (0.1, 0.44), (0.17, 0.55), (0.26, 0.63), (0.38, 0.68), (0.5, 0.69),
			  (0.62, 0.67), (0.74, 0.61), (0.84, 0.51), (0.92, 0.37), (0.97, 0.2), (1.0, 0.0)]
	topo = np.asarray(centro_chao) + CIMA * altura
	revolucao(m, topo + CIMA * altura * 0.06, -CIMA, altura * 1.06, perfil, 48, REG_PELE if maduro else REG_PELE2,
			  (0.05, fase, 1.0, 1.0), gomos=8, fundo_gomo=0.14, uv_por_gomo=True)
	fc = a.faixa("cabo")
	lado = np.array([1.0, 0.0, 0.25])
	c = bezier(topo - CIMA * altura * 0.04, topo + CIMA * altura * 0.14, topo + CIMA * altura * 0.24 + lado * altura * 0.08,
			   topo + CIMA * altura * 0.27 + lado * altura * 0.2, 7)
	tubo(m, c, [altura * r for r in (0.11, 0.09, 0.08, 0.075, 0.072, 0.07, 0.07)], 8, lambda s: uv_degrade(fc, s), (0.05, 0.1), fase,
		 tampa=True)


def abobora_folha(m, a, base, ang, alcance, altura, comp, incl, fase, rng):
	"""Folha redonda de 5 lobos deitada, com pecíolo curto e curvo."""
	fr = a.faixa("rama")
	d = dir_h(ang)
	fim = base + d * alcance + CIMA * altura
	c = bezier(base, base + CIMA * altura * 0.8 + d * alcance * 0.1, fim - d * alcance * 0.3 + CIMA * altura * 0.1, fim, 6)
	tubo(m, c, [comp * r for r in (0.035, 0.032, 0.03, 0.028, 0.027, 0.026)], 6, lambda s: uv_degrade(fr, s), (0.05, 0.4), fase)
	dl = norm(d * math.cos(incl) + CIMA * math.sin(incl))
	folha_da_textura(m, "abobora", fim - dl * comp * 0.06, dl, comp, fase, abaulado=0.2, dobra=0.04, caida=0.1,
					 torcao=rng.uniform(-0.12, 0.12), flex_base=0.4, colunas=4)


def abobora_fase(fase: str, rng) -> Malha:
	"""v2: rama baixa no chão com folhas redondas deitadas em roseta (sem
	hastes em V), abóbora lisa de 8 gomos, broto maior."""
	a = ATLAS_ABOBORA
	m = Malha()
	giro = rng.uniform(0, math.tau)
	fr = a.faixa("rama")
	if fase == "broto":
		tubo(m, [np.zeros(3), CIMA * 0.04, CIMA * 0.06], [0.009, 0.008, 0.007], 6, lambda s: uv_degrade(fr, s), (0.0, 0.3), 0.1)
		topo = CIMA * 0.06
		for k in (0, 1):
			d = norm(dir_h(giro + k * math.pi) + CIMA * 0.35)
			folha(m, topo, d, 0.075, 0.06, 0.2 + k * 0.3, largura_de=lambda t: largura_ovalada(t, 0.5, 0.45), abaulado=0.18,
				  caida=0.06, linhas=10, colunas=3)
		abobora_folha(m, a, topo, giro + math.pi / 2, 0.015, 0.03, 0.09, 0.85, 0.6, rng)
		return m
	cfg = {"jovem": dict(folhas=5, comp=0.2, alcance=0.1, altura=0.05, fruto=0.09, maduro=False),
		   "maduro": dict(folhas=7, comp=0.22, alcance=0.13, altura=0.06, fruto=0.36, maduro=True)}[fase]
	frente = dir_h(giro)
	lado = np.cross(CIMA, frente)
	# Rama curva no chão, de um lado para o outro, passando atrás da abóbora.
	rama = []
	for i in range(13):
		t = i / 12
		ang = math.pi * (0.15 + 0.7 * t)
		rama.append(-frente * math.sin(ang) * cfg["alcance"] * 0.9 + lado * math.cos(ang) * cfg["alcance"] * 1.6 + CIMA * 0.012)
	tubo(m, rama, cfg["comp"] * 0.05, 7, lambda s: uv_degrade(fr, 0.3 + 0.4 * s), (0.0, 0.1), 0.1)
	n = cfg["folhas"]
	for i in range(n):
		u = (i + 0.5) / n
		base = rama[int(u * (len(rama) - 1))]
		meio = 1.0 - abs(u - 0.5) * 2
		# Para fora da curva da rama (para trás e para os lados).
		ang = giro + math.pi + (u - 0.5) * math.pi * 1.7 + rng.uniform(-0.2, 0.2)
		abobora_folha(m, a, base, ang, cfg["alcance"] * (0.3 + 0.25 * meio), cfg["altura"] * (0.8 + 0.8 * meio),
					  cfg["comp"] * rng.uniform(0.92, 1.08), 0.3 + 0.35 * meio, rng.uniform(0, 1), rng)
	# Duas folhas menores na frente, dos lados da abóbora.
	for sinal in (1, -1):
		abobora_folha(m, a, rama[0 if sinal > 0 else -1], giro + sinal * 1.2, cfg["alcance"] * 0.4, cfg["altura"] * 0.5,
					  cfg["comp"] * 0.75, 0.2, rng.uniform(0, 1), rng)
	ug = a.cor("gavinha")
	ini = rama[-3] + CIMA * 0.01
	esp = [ini + frente * 0.03 * t + CIMA * (0.06 * t) + 0.022 * (math.cos(t * 11) * frente + math.sin(t * 11) * lado) * (1 - t * 0.5)
		   for t in np.linspace(0, 1, 22)]
	tubo(m, esp, 0.0035, 4, lambda s: ug, (0.1, 0.7), 0.7)
	if cfg["maduro"]:
		abobora_fruto(m, a, frente * cfg["alcance"] * 0.35, cfg["fruto"] * 0.6, True, 0.0)
	else:
		abobora_fruto(m, a, frente * cfg["alcance"] * 0.3 + lado * 0.05, cfg["fruto"] * 0.62, False, 0.3)
		# Flor em trombeta, amarela, saindo da rama.
		base = rama[4]
		fim = base + frente * 0.06 + CIMA * 0.1
		tubo(m, bezier(base, base + CIMA * 0.07, fim - frente * 0.03, fim, 5), 0.006, 6, lambda s: uv_degrade(fr, 0.8), (0.1, 0.6), 0.5)
		normal = norm(CIMA + frente * 0.6)
		revolucao(m, fim - normal * 0.01, normal, 0.06, [(0, 0.05), (0.4, 0.12), (0.8, 0.35), (1.0, 0.6)], 10,
				  (a.cor("petala_base")[0] - 0.01, a.cor("petala_base")[1] - 0.01, a.cor("petala_base")[0] + 0.01, a.cor("petala_base")[1] + 0.01),
				  (0.5, 0.5, 0.0, 1.0))
		flor(m, fim + normal * 0.05, normal, 0.08, 0.5, a.cor("petala"), a.cor("petala_base"), a.cor("miolo"), a.cor("miolo_escuro"),
			 pontuda=True, miolo=0.12)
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
	cores={"arista": (232, 180, 70), "arista_verde": (150, 190, 70)},
	faixas={"colmo": [(0.0, (80, 140, 44)), (1.0, (120, 176, 56))], "colmo_ouro": [(0.0, (196, 136, 40)), (1.0, (236, 176, 60))],
			"folha_ouro": [(0.0, (200, 140, 42)), (1.0, (240, 184, 70))]},
	pele=("textura_espiga.png", (236, 180, 60)), folha_lisa=(110, 176, 60))


def trigo_fase(fase: str, rng) -> Malha:
	"""v2: tufo de folhas na base em todas as fases e espigas gordas em leque
	(verdes no jovem, douradas e um pouco curvadas no maduro)."""
	a = ATLAS_TRIGO
	m = Malha()
	giro = rng.uniform(0, math.tau)
	cfg = {"broto": dict(colmos=0, laminas=6, alt=0.12, tufo=0.12, ouro=False, espiga=0.0),
		   "jovem": dict(colmos=4, laminas=8, alt=0.42, tufo=0.3, ouro=False, espiga=0.17),
		   "maduro": dict(colmos=5, laminas=7, alt=0.6, tufo=0.3, ouro=True, espiga=0.22)}[fase]
	fo = a.faixa("folha_ouro")
	larg, _ = contorno("trigo")
	# Tufo da base: lâminas largas arqueando para fora.
	n = cfg["laminas"]
	for i in range(n):
		d = dir_h(giro + i * math.tau / n + rng.uniform(-0.2, 0.2))
		comp = cfg["tufo"] * rng.uniform(0.8, 1.1)
		subida = 0.95 if fase == "broto" else 0.75
		c = caminho_arqueado(d * 0.006, d, comp, subida, 0.35 + 0.2 * (i % 2), abre=0.45 + 0.15 * (i % 3))
		if cfg["ouro"]:
			fita(m, c, comp / 0.93 * 2.8, rng.uniform(0, 1), largura_de=larg, dobra=0.25,
				 uv_de=lambda t, s: uv_degrade(fo, t), flex=(0.1, 1.0), colunas=2, rolagem=rng.uniform(-0.3, 0.3))
		else:
			fita_da_textura(m, "trigo", c, rng.uniform(0, 1), alarga=2.8, dobra=0.25, flex=(0.1, 1.0), colunas=2,
							rolagem=rng.uniform(-0.3, 0.3))
	fc = a.faixa("colmo_ouro" if cfg["ouro"] else "colmo")
	nc = cfg["colmos"]
	for k in range(nc):
		# Leque: colmos abrindo para os lados, o do meio mais alto.
		u = (k + 0.5) / nc - 0.5
		lado = 0.0 if u >= 0 else math.pi
		d = dir_h(giro + lado + (0.5 if k % 2 else -0.5) * 0.6 + rng.uniform(-0.15, 0.15))
		alt = cfg["alt"] * (1.0 - 0.3 * abs(u)) * rng.uniform(0.95, 1.03)
		incl = 0.06 + 0.75 * abs(u)
		fim = d * alt * incl + CIMA * alt
		c = bezier(d * 0.006, d * 0.01 + CIMA * alt * 0.4, fim - CIMA * alt * 0.3 - d * alt * incl * 0.4, fim, 9)
		tubo(m, c, [r * 2.0 for r in (0.006, 0.0056, 0.0052, 0.005, 0.0047, 0.0044, 0.0042, 0.004, 0.0038)], 6,
			 lambda s: uv_degrade(fc, s), (0.0, 0.7), 0.2 * k)
		eixo = norm(c[-1] - c[-2] + d * (0.06 if cfg["ouro"] else 0.01))
		comp_e = cfg["espiga"] * (1.0 - 0.15 * abs(u))
		revolucao(m, fim - eixo * comp_e * 0.04, eixo, comp_e,
				  [(0, 0.0), (0.05, 0.12), (0.18, 0.2), (0.45, 0.23), (0.72, 0.2), (0.9, 0.13), (1.0, 0.0)], 10,
				  REG_PELE, (0.6, 0.2 * k, 1.0, 1.0), achatar=0.72)
		# Aristas curtas na ponta e nos lados.
		ua = a.cor("arista") if cfg["ouro"] else a.cor("arista_verde")
		x_ = norm(np.cross(eixo, CIMA if abs(eixo[1]) < 0.9 else np.array([1.0, 0, 0])))
		y_ = np.cross(eixo, x_)
		for j in range(7):
			t = 0.3 + 0.7 * j / 6
			ang = j * 2.2
			p0 = fim + eixo * comp_e * t + (math.cos(ang) * x_ + math.sin(ang) * y_ * 0.7) * comp_e * 0.15
			saida = norm(eixo * 1.6 + (math.cos(ang) * x_ + math.sin(ang) * y_))
			tubo(m, [p0, p0 + saida * comp_e * 0.35], [0.003, 0.0008], 3, lambda s, ua=ua: ua, (0.7, 0.8), 0.2 * k)
		# Uma lâmina no meio do colmo.
		d2 = dir_h(giro + k * 2.1 + 1.0)
		c2 = caminho_arqueado(c[3], d2, alt * 0.3, 0.5, 0.6, abre=0.7)
		if cfg["ouro"]:
			fita(m, c2, alt * 0.3 / 0.93 * 1.8, rng.uniform(0, 1), largura_de=larg, dobra=0.2,
				 uv_de=lambda t, s: uv_degrade(fo, t), flex=(0.3, 1.0))
		else:
			fita_da_textura(m, "trigo", c2, rng.uniform(0, 1), alarga=1.8, dobra=0.2, flex=(0.3, 1.0))
	return m


# ================================================================ arroz

ATLAS_ARROZ = Atlas(
	cores={"grao": (236, 186, 70)},
	faixas={"colmo": [(0.0, (130, 160, 56)), (1.0, (170, 200, 80))], "ramo": [(0.0, (190, 170, 70)), (1.0, (220, 180, 80))],
			"folha_ouro": [(0.0, (160, 180, 70)), (1.0, (214, 206, 100))]},
	pele=("textura_espiga.png", (236, 186, 70)), folha_lisa=(130, 186, 70))


def arroz_fase(fase: str, rng) -> Malha:
	"""v2: touceira de folhas largas em leque (contorno da textura) e cachos
	pendentes de grãos alongados bem juntos (verdes e eretos no jovem? não: o
	jovem é só a touceira, como no conceito)."""
	a = ATLAS_ARROZ
	m = Malha()
	giro = rng.uniform(0, math.tau)
	cfg = {"broto": dict(laminas=5, alt=0.11, paniculas=0),
		   "jovem": dict(laminas=8, alt=0.4, paniculas=0),
		   "maduro": dict(laminas=9, alt=0.52, paniculas=3)}[fase]
	fc = a.faixa("colmo")
	n = cfg["laminas"]
	for i in range(n):
		# Leque: abre mais para os dois lados, as do meio mais em pé.
		u = (i + 0.5) / n - 0.5
		d = dir_h(giro + (0.0 if u >= 0 else math.pi) + rng.uniform(-0.45, 0.45))
		comp = cfg["alt"] * (1.0 - 0.35 * abs(u)) * rng.uniform(0.9, 1.05)
		abre = 0.25 + 0.9 * abs(u)
		base = d * 0.008
		c = bezier(base, base + CIMA * comp * 0.55, base + CIMA * comp * 0.95 + d * comp * abre * 0.4,
				   base + CIMA * comp * (0.7 - 0.3 * abs(u)) + d * comp * abre * 0.95, 12)
		fita_da_textura(m, "arroz", c, rng.uniform(0, 1), alarga=0.5, dobra=0.3, flex=(0.05, 1.0), colunas=3,
						rolagem=(0.5 if u >= 0 else -0.5) + rng.uniform(-0.15, 0.15))
	ug = a.cor("grao")
	for k in range(cfg["paniculas"]):
		d = dir_h(giro + math.pi / 2 + (k - 1) * 0.55)
		alt = cfg["alt"] * (1.0 + 0.06 * (k == 1))
		topo = d * alt * 0.1 + CIMA * alt * 0.92
		colmo = bezier(d * 0.01, d * 0.02 + CIMA * alt * 0.5, topo - CIMA * alt * 0.15, topo, 7)
		tubo(m, colmo, [0.008, 0.0075, 0.007, 0.0065, 0.006, 0.0055, 0.005], 6, lambda s: uv_degrade(fc, s), (0.0, 0.6), 0.2 * k)
		comp_p = alt * 0.6
		ramo = bezier(topo, topo + d * comp_p * 0.4 + CIMA * comp_p * 0.15, topo + d * comp_p * 0.75,
					  topo + d * comp_p * 0.8 - CIMA * comp_p * 0.65, 14)
		fr = a.faixa("ramo")
		tubo(m, ramo, [0.006 * (1 - 0.6 * s) for s in np.linspace(0, 1, 14)], 5, lambda s: uv_degrade(fr, s), (0.6, 1.0), 0.2 * k)
		lado = norm(np.cross(CIMA, d))
		qs = quadros(ramo)
		for j in range(2, 14):
			p = ramo[j]
			t_ = qs[j][0]
			for sinal, giro_g in ((1, 0.0), (-1, 0.0), (0, 1.0)):
				if sinal == 0 and j % 2:
					continue
				# Grãos apontando para a frente e para baixo ao longo do cacho.
				eixo = norm(t_ * 0.9 - CIMA * 0.35 + lado * sinal * 0.55 + norm(np.cross(t_, lado)) * 0.3 * giro_g)
				tam = comp_p * 0.24 * (1.0 - 0.03 * j)
				revolucao(m, p, eixo, tam, [(0, 0), (0.12, 0.22), (0.45, 0.32), (0.8, 0.24), (1, 0)], 7,
						  REG_PELE, (0.8, 0.2 * k, 1.0, 1.0), achatar=0.75)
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
		c["atlas"].montar(args.texturas / nome if args.texturas else None).save(pasta / nome_atlas, "JPEG", quality=90)
		for fase, arquivo in c["arquivos"].items():
			rng = np.random.default_rng(args.semente)
			m = c["montar"](fase, rng)
			escrever_glb(m, nome_atlas, pasta / arquivo, f"{nome}_{fase}", GERADOR)
			p = np.asarray(m.pos)
			print(f"{nome}/{arquivo}: {m.quantos()} tri, altura {p[:, 1].max():.3f}, raio {np.hypot(p[:, 0], p[:, 2]).max():.3f}, y min {p[:, 1].min():.3f}")


if __name__ == "__main__":
	main()
