"""Gera as seis malhas usando o atlas de tomate versionado (#75)."""
import math
from pathlib import Path

import numpy as np
from plantas_comum import (CIMA, REG_PELE, REG_PELE2, Atlas, Malha, bezier, dir_h, esfera,
                           estrela, flor, folha, norm, revolucao, serrilha, tubo, uv_degrade, escrever_glb)

ATLAS_TOMATE = Atlas(
	cores={"sepala": (70, 140, 50), "sepala_clara": (110, 170, 60), "madeira": (150, 96, 56),
		   "madeira_clara": (178, 120, 70), "corda": (214, 178, 120), "petala": (252, 214, 40),
		   "petala_base": (240, 190, 30), "miolo": (236, 170, 30), "miolo_escuro": (200, 140, 30)},
	faixas={"caule": [(0.0, (92, 140, 50)), (1.0, (130, 180, 64))],
			"madeira": [(0.0, (130, 82, 48)), (1.0, (176, 116, 66))]},
	pele=("textura_fruto.png", (220, 40, 30)), pele2=("textura_fruto_verde.png", (130, 180, 60)),
	folha_lisa=(100, 168, 52))


def haste(m, inicio, fim, raio, uv, flex, fase):
	"""Fita para ramos menores que um pixel, vista de cima."""
	m.nova_peca()
	horizontal = np.cross(CIMA, fim - inicio)
	lado = norm(horizontal) * raio
	m.quad(*(m.v(p, uv, (f, fase, 0.0, 1.0)) for p, f in (
		(inicio - lado, flex[0]), (inicio + lado, flex[0]),
		(fim + lado, flex[1]), (fim - lado, flex[1]))))


def tomate_folha_composta(m, a, no, d, comp, tam, fase, rng, pares=1, nivel=0):
	"""Haste da folha (ráquis) com um folíolo na ponta e pares de laterais."""
	fc = a.faixa("caule")
	fim = no + d * comp + CIMA * comp * 0.25
	c = bezier(no, no + d * comp * 0.3 + CIMA * comp * 0.3, fim - d * comp * 0.2 + CIMA * 0.02, fim, 6)
	if nivel >= 2:
		haste(m, no, fim, tam * 0.06, uv_degrade(fc, 0.7), (0.2, 0.6), fase)
	elif nivel:
		tubo(m, [no, fim], tam * 0.05, 3, lambda s: uv_degrade(fc, 0.7), (0.2, 0.6), fase)
	else:
		tubo(m, c, [tam * 0.06, tam * 0.05, tam * 0.045, tam * 0.04, tam * 0.035, tam * 0.03], 6, lambda s: uv_degrade(fc, 0.5 + 0.5 * s), (0.2, 0.6), fase)
	borda = serrilha(6, 0.06)
	dd = norm(c[-1] - c[-2])
	folha(m, fim - dd * tam * 0.03, norm(dd + CIMA * 0.4), tam, tam * (1.2 if nivel >= 2 else 0.95), fase, borda=borda, linhas=(11, 4, 3, 2)[nivel], colunas=2 if not nivel else 1,
		  abaulado=0.25, caida=0.2, torcao=rng.uniform(-0.15, 0.15), flex_base=0.5)
	for p in range(pares):
		ponto = c[3 - p]
		lado = norm(np.cross(CIMA, dd))
		for sinal in (1, -1):
			dl = norm(lado * sinal + dd * 0.6 + CIMA * 0.35)
			folha(m, ponto, dl, tam * 0.78, tam * (1.0 if nivel >= 2 else 0.75), fase, borda=borda, linhas=(9, 3, 2, 2)[nivel], colunas=2 if not nivel else 1, abaulado=0.25, caida=0.18,
				  torcao=rng.uniform(-0.2, 0.2), flex_base=0.5)


def tomate_fruto(m, a, topo, diam, maduro, fase, nivel=0):
	reg = REG_PELE if maduro else REG_PELE2
	revolucao(m, topo, -CIMA, diam, esfera((0.5, 0.52, 0.56, 0.59)[nivel], (8, 4, 3, 3)[nivel]), (12, 7, 5, 4)[nivel], reg, (0.3, fase, 1.0, 1.0), gomos=5, fundo_gomo=0.04)
	if nivel:
		return
	estrela(m, topo + CIMA * diam * 0.03, -CIMA, diam * 0.75, 5, a.cor("sepala"), a.cor("sepala_clara"), fase,
			alcance=0.55, levanta=-0.05, largura=0.09)
	fc = a.faixa("caule")
	tubo(m, [topo, topo + CIMA * diam * 0.12], [diam * 0.05, diam * 0.04], 5, lambda s: uv_degrade(fc, 0.6), (0.3, 0.3), fase)


def tomate_fase(fase: str, rng, nivel=0) -> Malha:
	a = ATLAS_TOMATE
	m = Malha()
	cfg = {
		"broto": dict(h=0.13, nos=2, comp=0.07, tam=0.07, pares=0, estaca=False, flores=0, verdes=0, cachos=0),
		"jovem": dict(h=0.5, nos=5, comp=0.15, tam=0.145, pares=1, estaca=False, flores=3, verdes=2, cachos=0),
		"maduro": dict(h=0.82, nos=6, comp=0.195, tam=0.185, pares=1, estaca=True, flores=0, verdes=0, cachos=2),
	}[fase]
	h = cfg["h"]
	fc = a.faixa("caule")
	passos = 10
	caule = [np.array([0.012 * math.sin(i * 0.9), h * i / (passos - 1), 0.01 * math.sin(i * 0.6 + 1)]) for i in range(passos)]
	raio = 0.006 + 0.016 * h
	salto = (1, 3, 3, 9)[nivel]
	tubo(m, caule[::salto], [raio * (1.15 - 0.55 * i / (passos - 1)) for i in range(0, passos, salto)], 4 if nivel else 7, lambda s: uv_degrade(fc, s), (0.0, 0.35), 0.2)
	giro = rng.uniform(0, math.tau)
	if cfg["estaca"]:
		fm = a.faixa("madeira")
		pe = np.array([0.045, 0.0, -0.02])
		tubo(m, [pe + CIMA * y for y in np.linspace(-0.02, h, 2)], 0.014, 3 if nivel else 6, lambda s: uv_degrade(fm, s), (0.0, 0.0), 0.0)
		# Amarrilho: anel em volta do caule e da estaca.
		yc = h * 0.45
		centro = np.array([0.022, yc, -0.01])
		laco = [centro + np.array([math.cos(t) * 0.04, 0.004 * math.sin(2 * t), math.sin(t) * 0.022]) for t in np.linspace(0, math.tau, 13)]
		uc = a.cor("corda")
		if not nivel:
			tubo(m, laco, 0.005, 5, lambda s: uc, (0.0, 0.0), 0.0)
	nos = cfg["nos"]
	for i in range(nos):
		s = (i + 0.5) / nos
		y = h * (0.15 + 0.7 * s) if fase != "broto" else h * (0.55 + 0.4 * s)
		idx = min(int(y / h * (passos - 1)), passos - 1)
		no = caule[idx]
		# Alterna as folhas nos vãos entre os dois cachos.
		ang = giro + (2.05 + i * math.pi + 0.28 * (i // 2) if fase == "maduro" else i * 2.4)
		d = norm(dir_h(ang) + CIMA * 0.1)
		tam = cfg["tam"] * (1.1 - 0.3 * s)
		tomate_folha_composta(m, a, no, d, cfg["comp"] * (1.1 - 0.4 * s), tam, rng.uniform(0, 1), rng, cfg["pares"], nivel)
		if fase == "broto":
			tomate_folha_composta(m, a, no, norm(-dir_h(ang) + CIMA * 0.1), cfg["comp"] * (1.1 - 0.4 * s), tam, rng.uniform(0, 1), rng, 0)
	topo = caule[-1]
	# Broto do topo: folha composta pequena para cima.
	tomate_folha_composta(m, a, topo, norm(CIMA + dir_h(giro) * 0.3), cfg["comp"] * 0.5, cfg["tam"] * 0.75, 0.3, rng, 0, nivel)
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
		no = caule[int((0.56 + 0.23 * j) * (passos - 1))]
		ramo = no + d * 0.19 + CIMA * 0.01
		tubo(m, bezier(no, no + d * 0.07 + CIMA * 0.07, ramo + CIMA * 0.05, ramo, 2 if nivel else 5), 0.006, 3 if nivel else 6, lambda s: uv_degrade(fc, 0.7), (0.2, 0.4), 0.6)
		lado = norm(np.cross(CIMA, d))
		for k, (off_d, off_l, cai) in enumerate(((0.015, 0.0, 0.045), (0.105, 0.11, 0.1), (0.08, -0.11, 0.115))):
			topo_f = ramo + d * off_d + lado * off_l - CIMA * cai
			if nivel >= 2:
				haste(m, ramo, topo_f, 0.005, uv_degrade(fc, 0.8), (0.4, 0.4), 0.6)
			else:
				tubo(m, [ramo, topo_f + CIMA * 0.01], 0.004, 3, lambda s: uv_degrade(fc, 0.8), (0.4, 0.4), 0.6)
			tomate_fruto(m, a, topo_f, 0.17 * (1.0 - 0.06 * k), True, 0.6, nivel)
	return m



if __name__ == "__main__":
	pasta = Path("assets/models/tomate")
	for i, sufixo in enumerate(("_broto", "_jovem", "", "_perto", "_intermediario", "_distante")):
		fase = ("broto", "jovem", "maduro")[min(i, 2)]
		m = tomate_fase(fase, np.random.default_rng(5), max(i - 2, 0))
		p = np.array(m.pos)
		m.pos = (p - CIMA * p[:, 1].min()) * ((0.30, 0.623, 1.0)[min(i, 2)] / np.ptp(p[:, 1]))
		nome = "tomate" + sufixo
		escrever_glb(m, "tomate_atlas.jpg", pasta / (nome + ".glb"), nome, "tools/modelos/gerar_tomate.py")
		print(nome, m.quantos())
