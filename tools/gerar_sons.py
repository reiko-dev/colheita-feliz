#!/usr/bin/env python3
"""Gera por código todos os sons do jogo: efeitos, música e ambiente.

Nada é baixado nem gravado: cada som sai de senos, ruído e envelopes, com
semente fixa. Por isso todos são obra própria do projeto, liberados como CC0
(ver assets/audio/LICENCAS.md).

Saída:
  assets/audio/efeitos/*.wav   mono, 22.050 Hz, 16 bits (curtos)
  assets/audio/musica/*.ogg    estéreo, 44.100 Hz, Vorbis (laços sem emenda)

Uso: python3 tools/gerar_sons.py [--so-efeitos] [--previa]
Precisa de numpy e do ffmpeg (com libvorbis) para os .ogg. `--previa` grava
também um .wav de cada música em /tmp para ouvir sem o jogo.
Depois de rodar, reimporte o projeto no Godot.
"""

from __future__ import annotations

import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

RAIZ = Path(__file__).resolve().parent.parent
PASTA_EFEITOS = RAIZ / "assets" / "audio" / "efeitos"
PASTA_MUSICA = RAIZ / "assets" / "audio" / "musica"

TAXA_EFEITOS = 22050
TAXA_MUSICA = 44100


# --- Blocos básicos ---------------------------------------------------------

def tempo(duracao: float, taxa: int) -> np.ndarray:
    return np.arange(int(duracao * taxa)) / taxa


def envelope(n: int, taxa: int, ataque: float, queda: float) -> np.ndarray:
    """Ataque linear curto e queda exponencial (tau = `queda` segundos)."""
    t = np.arange(n) / taxa
    env = np.exp(-np.maximum(t - ataque, 0.0) / queda)
    if ataque > 0:
        env *= np.clip(t / ataque, 0.0, 1.0)
    return env


def seno_com_glissando(f0: float, f1: float, duracao: float, taxa: int, curva: float = 1.0) -> np.ndarray:
    """Seno que vai de f0 a f1 (curva > 1 cai rápido no começo)."""
    n = int(duracao * taxa)
    x = np.linspace(0.0, 1.0, n, endpoint=False) ** (1.0 / curva)
    freq = f0 + (f1 - f0) * x
    fase = 2.0 * np.pi * np.cumsum(freq) / taxa
    return np.sin(fase)


def filtro(sinal: np.ndarray, taxa: int, baixo: float = 0.0, alto: float = 1e9, ordem: float = 2.0) -> np.ndarray:
    """Passa-faixa suave no domínio da frequência (Butterworth de mentira)."""
    n = len(sinal)
    espectro = np.fft.rfft(sinal, n=n)
    f = np.fft.rfftfreq(n, 1.0 / taxa)
    ganho = np.ones_like(f)
    if alto < taxa / 2:
        ganho *= 1.0 / np.sqrt(1.0 + (f / alto) ** (2 * ordem))
    if baixo > 0:
        with np.errstate(divide="ignore"):
            ganho *= 1.0 / np.sqrt(1.0 + (baixo / np.maximum(f, 1e-6)) ** (2 * ordem))
    return np.fft.irfft(espectro * ganho, n=n)


def ruido(n: int, gerador: np.random.Generator) -> np.ndarray:
    return gerador.uniform(-1.0, 1.0, n)


def misturar(base: np.ndarray, som: np.ndarray, inicio: int, ganho: float = 1.0) -> None:
    """Soma `som` em `base` a partir da amostra `inicio` (corta o que passa)."""
    if inicio >= len(base):
        return
    fim = min(len(base), inicio + len(som))
    base[inicio:fim] += som[: fim - inicio] * ganho


def misturar_em_laco(base: np.ndarray, som: np.ndarray, inicio: int, ganho: float = 1.0) -> None:
    """Como `misturar`, mas o que passa do fim volta no começo (laço sem emenda)."""
    n = len(base)
    posicoes = (inicio + np.arange(len(som))) % n
    np.add.at(base, posicoes, som * ganho)


def normalizar(sinal: np.ndarray, pico: float = 0.89) -> np.ndarray:
    maior = np.max(np.abs(sinal))
    return sinal if maior < 1e-9 else sinal * (pico / maior)


def suavizar_pontas(sinal: np.ndarray, taxa: int, entrada: float = 0.002, saida: float = 0.02) -> np.ndarray:
    n = len(sinal)
    a = min(n, int(entrada * taxa))
    b = min(n, int(saida * taxa))
    out = sinal.copy()
    if a > 0:
        out[:a] *= np.linspace(0.0, 1.0, a)
    if b > 0:
        out[-b:] *= np.linspace(1.0, 0.0, b)
    return out


def reverb(sinal: np.ndarray, taxa: int, duracao: float, mistura: float, gerador: np.random.Generator, em_laco: bool = False) -> np.ndarray:
    """Reverberação por convolução com ruído que decai. Em laço, a cauda dá a volta."""
    n_ir = int(duracao * taxa)
    ir = ruido(n_ir, gerador) * np.exp(-np.arange(n_ir) / (taxa * duracao / 5.0))
    ir = filtro(ir, taxa, 200.0, 5000.0)
    ir /= np.sqrt(np.sum(ir ** 2))
    if em_laco:
        n = len(sinal)
        tamanho = n
        molhado = np.fft.irfft(np.fft.rfft(sinal, tamanho) * np.fft.rfft(ir, tamanho), tamanho)
    else:
        tamanho = len(sinal) + n_ir
        molhado = np.fft.irfft(np.fft.rfft(sinal, tamanho) * np.fft.rfft(ir, tamanho), tamanho)[: len(sinal)]
    return sinal * (1.0 - mistura) + molhado * mistura


def nota(nome: str) -> float:
    """Frequência de 'C4', 'F#5', 'Bb3'..."""
    semitons = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
    letra = nome[0]
    resto = nome[1:]
    alteracao = 0
    while resto and resto[0] in "#b":
        alteracao += 1 if resto[0] == "#" else -1
        resto = resto[1:]
    oitava = int(resto)
    midi = 12 * (oitava + 1) + semitons[letra] + alteracao
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


# --- Timbres ----------------------------------------------------------------

def marimba(f: float, duracao: float, taxa: int, brilho: float = 1.0) -> np.ndarray:
    """Tecla de madeira: fundamental, parcial 4x que some rápido e um toque de ataque."""
    t = tempo(duracao, taxa)
    n = len(t)
    som = np.sin(2 * np.pi * f * t) * envelope(n, taxa, 0.002, 0.42)
    som += 0.30 * brilho * np.sin(2 * np.pi * f * 3.93 * t) * envelope(n, taxa, 0.001, 0.07)
    som += 0.10 * brilho * np.sin(2 * np.pi * f * 9.2 * t) * envelope(n, taxa, 0.0005, 0.02)
    return som


def kalimba(f: float, duracao: float, taxa: int) -> np.ndarray:
    t = tempo(duracao, taxa)
    n = len(t)
    som = np.sin(2 * np.pi * f * t) * envelope(n, taxa, 0.003, 0.65)
    som += 0.22 * np.sin(2 * np.pi * f * 5.95 * t) * envelope(n, taxa, 0.001, 0.05)
    som += 0.12 * np.sin(2 * np.pi * f * 2.0 * t) * envelope(n, taxa, 0.002, 0.25)
    return som


def sino(f: float, duracao: float, taxa: int, queda: float = 0.8) -> np.ndarray:
    """Sininho (glockenspiel): parciais inarmônicas."""
    t = tempo(duracao, taxa)
    n = len(t)
    som = np.zeros(n)
    for razao, amp, q in ((1.0, 1.0, queda), (2.76, 0.35, queda * 0.45), (5.40, 0.16, queda * 0.25), (8.93, 0.07, queda * 0.12)):
        som += amp * np.sin(2 * np.pi * f * razao * t) * envelope(n, taxa, 0.001, q)
    return som


def moeda(f: float, duracao: float, taxa: int) -> np.ndarray:
    """Tinido metálico de moeda."""
    t = tempo(duracao, taxa)
    n = len(t)
    som = np.zeros(n)
    for razao, amp, q in ((1.0, 1.0, 0.18), (1.51, 0.6, 0.12), (2.37, 0.4, 0.08), (3.1, 0.25, 0.05)):
        som += amp * np.sin(2 * np.pi * f * razao * t) * envelope(n, taxa, 0.0008, q)
    return som


def pad(f: float, duracao: float, taxa: int, gerador: np.random.Generator) -> np.ndarray:
    """Pad quente: três vozes levemente desafinadas, poucos harmônicos, entrada lenta."""
    t = tempo(duracao, taxa)
    n = len(t)
    som = np.zeros(n)
    for desvio in (-0.12, 0.0, 0.11):
        fv = f * 2.0 ** (desvio / 12.0)
        fase = gerador.uniform(0, 2 * np.pi)
        for h in range(1, 6):
            som += (0.5 ** (h - 1)) * np.sin(2 * np.pi * fv * h * t + fase * h)
    ataque = np.clip(t / 0.9, 0.0, 1.0)
    soltura = np.clip((duracao - t) / 0.9, 0.0, 1.0)
    return som * ataque * soltura / 3.0


def baixo(f: float, duracao: float, taxa: int) -> np.ndarray:
    t = tempo(duracao, taxa)
    n = len(t)
    som = np.sin(2 * np.pi * f * t) + 0.25 * np.sin(2 * np.pi * 2 * f * t)
    env = envelope(n, taxa, 0.01, 0.9) * np.clip((duracao - t) / 0.08, 0.0, 1.0)
    return som * env


# --- Efeitos ----------------------------------------------------------------

def efeito_clique(g: np.random.Generator) -> np.ndarray:
    taxa = TAXA_EFEITOS
    som = marimba(1046.5, 0.12, taxa, brilho=0.6)
    estalo = filtro(ruido(int(0.012 * taxa), g), taxa, 2000, 7000) * envelope(int(0.012 * taxa), taxa, 0.0, 0.003)
    misturar(som, estalo, 0, 0.4)
    return som


def efeito_abrir(g: np.random.Generator) -> np.ndarray:
    taxa = TAXA_EFEITOS
    som = np.zeros(int(0.35 * taxa))
    misturar(som, marimba(nota("G5"), 0.3, taxa), 0)
    misturar(som, marimba(nota("C6"), 0.3, taxa), int(0.06 * taxa), 0.9)
    return som


def efeito_fechar(g: np.random.Generator) -> np.ndarray:
    taxa = TAXA_EFEITOS
    som = np.zeros(int(0.35 * taxa))
    misturar(som, marimba(nota("C6"), 0.3, taxa), 0, 0.8)
    misturar(som, marimba(nota("G5"), 0.3, taxa), int(0.06 * taxa), 0.9)
    return som


def efeito_enxada(g: np.random.Generator) -> np.ndarray:
    """Golpe de enxada na terra: baque grave e terra espirrando."""
    taxa = TAXA_EFEITOS
    n = int(0.42 * taxa)
    baque = seno_com_glissando(150, 55, 0.42, taxa, curva=2.5) * envelope(n, taxa, 0.002, 0.07)
    terra = filtro(ruido(n, g), taxa, 300, 2600) * envelope(n, taxa, 0.004, 0.09)
    graos = np.zeros(n)
    for _ in range(14):
        inicio = int(g.uniform(0.03, 0.25) * taxa)
        k = int(0.012 * taxa)
        grao = filtro(ruido(k, g), taxa, 1500, 6000) * envelope(k, taxa, 0.0, 0.003)
        misturar(graos, grao, inicio, g.uniform(0.15, 0.4))
    return baque * 1.0 + terra * 0.55 + graos


def efeito_plantar(g: np.random.Generator) -> np.ndarray:
    """Semente entrando na terra: 'pop' que desce e um farfalhar curto."""
    taxa = TAXA_EFEITOS
    n = int(0.3 * taxa)
    pop = seno_com_glissando(720, 260, 0.3, taxa, curva=2.0) * envelope(n, taxa, 0.002, 0.045)
    terra = filtro(ruido(n, g), taxa, 800, 4000) * envelope(n, taxa, 0.02, 0.06)
    som = pop + terra * 0.3
    misturar(som, marimba(nota("E6"), 0.2, taxa, 0.4), int(0.05 * taxa), 0.25)
    return som


def efeito_colher(g: np.random.Generator) -> np.ndarray:
    """Folhas farfalhando e um 'plim' de dois tons subindo."""
    taxa = TAXA_EFEITOS
    n = int(0.6 * taxa)
    folhas = filtro(ruido(n, g), taxa, 1800, 7000) * envelope(n, taxa, 0.03, 0.08)
    som = folhas * 0.45
    misturar(som, kalimba(nota("E5"), 0.5, taxa), int(0.07 * taxa), 0.6)
    misturar(som, kalimba(nota("B5"), 0.5, taxa), int(0.15 * taxa), 0.6)
    return som


def efeito_moedas(g: np.random.Generator) -> np.ndarray:
    """Venda: punhado de moedas tilintando."""
    taxa = TAXA_EFEITOS
    som = np.zeros(int(0.7 * taxa))
    for i in range(6):
        f = g.uniform(2300, 3400)
        misturar(som, moeda(f, 0.35, taxa), int((i * 0.055 + g.uniform(0, 0.02)) * taxa), g.uniform(0.4, 0.8))
    misturar(som, sino(nota("E6"), 0.5, taxa, 0.4), int(0.02 * taxa), 0.35)
    return som


def efeito_comprar(g: np.random.Generator) -> np.ndarray:
    """Compra: duas moedas e um sininho de caixa."""
    taxa = TAXA_EFEITOS
    som = np.zeros(int(0.8 * taxa))
    misturar(som, moeda(2800, 0.3, taxa), 0, 0.6)
    misturar(som, moeda(3300, 0.3, taxa), int(0.05 * taxa), 0.5)
    misturar(som, sino(nota("C6"), 0.7, taxa, 0.5), int(0.1 * taxa), 0.6)
    misturar(som, sino(nota("G6"), 0.6, taxa, 0.4), int(0.18 * taxa), 0.45)
    return som


def efeito_nivel(g: np.random.Generator) -> np.ndarray:
    """Subiu de nível: arpejo de marimba e sininhos brilhando no fim."""
    taxa = TAXA_EFEITOS
    som = np.zeros(int(1.8 * taxa))
    for i, n_ in enumerate(("C5", "E5", "G5", "C6")):
        misturar(som, marimba(nota(n_), 0.9, taxa), int(i * 0.11 * taxa), 0.8)
    for n_ in ("C5", "E5", "G5", "C6"):
        misturar(som, marimba(nota(n_), 1.2, taxa), int(0.48 * taxa), 0.35)
    for i in range(8):
        f = nota(("C7", "E7", "G7", "D7")[i % 4])
        misturar(som, sino(f, 0.5, taxa, 0.3), int((0.55 + i * 0.07) * taxa), 0.18)
    return reverb(som, taxa, 0.9, 0.18, g)


def efeito_roleta_tique(g: np.random.Generator) -> np.ndarray:
    taxa = TAXA_EFEITOS
    n = int(0.05 * taxa)
    som = filtro(ruido(n, g), taxa, 2500, 8000) * envelope(n, taxa, 0.0, 0.004)
    misturar(som, marimba(1600, 0.05, taxa, 0.3), 0, 0.35)
    return som


def efeito_roleta_premio(g: np.random.Generator) -> np.ndarray:
    """Prêmio: escala de sininhos subindo e acorde final."""
    taxa = TAXA_EFEITOS
    som = np.zeros(int(1.9 * taxa))
    for i, n_ in enumerate(("G5", "A5", "C6", "D6", "E6", "G6")):
        misturar(som, sino(nota(n_), 0.6, taxa, 0.45), int(i * 0.06 * taxa), 0.5)
    for n_ in ("C5", "E5", "G5", "C6"):
        misturar(som, kalimba(nota(n_), 1.3, taxa), int(0.42 * taxa), 0.45)
    misturar(som, efeito_moedas(g), int(0.4 * taxa), 0.35)
    return reverb(som, taxa, 1.0, 0.2, g)


def efeito_erro(g: np.random.Generator) -> np.ndarray:
    """Recusa: 'bom-bom' grave e macio, sem bronca."""
    taxa = TAXA_EFEITOS
    som = np.zeros(int(0.4 * taxa))
    misturar(som, marimba(nota("E4"), 0.25, taxa, 0.3), 0, 0.7)
    misturar(som, marimba(nota("C4"), 0.3, taxa, 0.3), int(0.11 * taxa), 0.7)
    return som


def efeito_expansao(g: np.random.Generator) -> np.ndarray:
    """Terreno novo: sopro que sobe e acorde de sininhos."""
    taxa = TAXA_EFEITOS
    n = int(2.0 * taxa)
    sopro = ruido(n, g)
    sopro = filtro(sopro, taxa, 400, 3000) * np.sin(np.linspace(0, np.pi, n)) ** 2 * 0.25
    som = sopro.copy()
    for i, n_ in enumerate(("C5", "G5", "C6", "E6", "G6", "C7")):
        misturar(som, sino(nota(n_), 1.0, taxa, 0.6), int((0.5 + i * 0.09) * taxa), 0.4)
    return reverb(som, taxa, 1.2, 0.25, g)


def efeito_colocar(g: np.random.Generator) -> np.ndarray:
    """Objeto posto no chão: baque de madeira."""
    taxa = TAXA_EFEITOS
    n = int(0.3 * taxa)
    baque = seno_com_glissando(220, 110, 0.3, taxa, 2.0) * envelope(n, taxa, 0.001, 0.05)
    madeira = marimba(nota("A3"), 0.3, taxa, 0.8) * 0.5
    terra = filtro(ruido(n, g), taxa, 200, 1500) * envelope(n, taxa, 0.002, 0.04) * 0.3
    return baque + madeira + terra


def efeito_recompensa(g: np.random.Generator) -> np.ndarray:
    """Missão completa ou prêmio recebido: três sininhos."""
    taxa = TAXA_EFEITOS
    som = np.zeros(int(1.0 * taxa))
    for i, n_ in enumerate(("E6", "G6", "C7")):
        misturar(som, sino(nota(n_), 0.7, taxa, 0.5), int(i * 0.08 * taxa), 0.6)
    return reverb(som, taxa, 0.8, 0.2, g)


def efeito_dica(g: np.random.Generator) -> np.ndarray:
    """Passo novo do tutorial: dois toques suaves de kalimba."""
    taxa = TAXA_EFEITOS
    som = np.zeros(int(0.7 * taxa))
    misturar(som, kalimba(nota("A5"), 0.6, taxa), 0, 0.5)
    misturar(som, kalimba(nota("D6"), 0.6, taxa), int(0.09 * taxa), 0.5)
    return som


def efeito_regar(g: np.random.Generator) -> np.ndarray:
    """Água do regador caindo nas folhas."""
    taxa = TAXA_EFEITOS
    n = int(0.9 * taxa)
    agua = filtro(ruido(n, g), taxa, 1200, 6000)
    forma = np.clip(np.arange(n) / (0.08 * taxa), 0, 1) * np.clip((n - np.arange(n)) / (0.3 * taxa), 0, 1)
    som = agua * forma * 0.3
    for _ in range(22):
        inicio = int(g.uniform(0.02, 0.7) * taxa)
        f = g.uniform(900, 1900)
        k = int(0.04 * taxa)
        gota = seno_com_glissando(f, f * 1.6, 0.04, taxa) * envelope(k, taxa, 0.0, 0.01)
        misturar(som, gota, inicio, g.uniform(0.1, 0.3))
    return som


EFEITOS = {
    "clique": efeito_clique,
    "abrir": efeito_abrir,
    "fechar": efeito_fechar,
    "enxada": efeito_enxada,
    "plantar": efeito_plantar,
    "colher": efeito_colher,
    "moedas": efeito_moedas,
    "comprar": efeito_comprar,
    "nivel": efeito_nivel,
    "roleta_tique": efeito_roleta_tique,
    "roleta_premio": efeito_roleta_premio,
    "erro": efeito_erro,
    "expansao": efeito_expansao,
    "colocar": efeito_colocar,
    "recompensa": efeito_recompensa,
    "dica": efeito_dica,
    "regar": efeito_regar,
}


# --- Música -------------------------------------------------------------------

BPM = 84
TEMPO_DO_COMPASSO = 4 * 60.0 / BPM

# Acordes por compasso (raiz, terça, quinta[, sétima]) em C maior, com a
# segunda metade variando para não cansar.
PROGRESSAO = [
    ("C", ["C4", "E4", "G4"]), ("Am", ["A3", "C4", "E4"]), ("F", ["F3", "A3", "C4", "E4"]), ("G", ["G3", "B3", "D4"]),
    ("C", ["C4", "E4", "G4"]), ("Em", ["E3", "G3", "B3"]), ("F", ["F3", "A3", "C4"]), ("G", ["G3", "B3", "D4", "F4"]),
    ("F", ["F3", "A3", "C4", "E4"]), ("G", ["G3", "B3", "D4"]), ("Em", ["E3", "G3", "B3"]), ("Am", ["A3", "C4", "E4"]),
    ("Dm", ["D3", "F3", "A3", "C4"]), ("G", ["G3", "B3", "D4"]), ("C", ["C4", "E4", "G4"]), ("G", ["G3", "B3", "D4"]),
]
RAIZ_DO_BAIXO = {"C": "C2", "Am": "A1", "F": "F2", "G": "G2", "Em": "E2", "Dm": "D2"}
# Pentatônica de dó para a melodia (sem fá e si: nunca briga com os acordes).
ESCALA = ["C5", "D5", "E5", "G5", "A5", "C6", "D6", "E6"]
RITMOS = [
    [0.0, 1.0, 1.5, 2.0, 3.0],
    [0.0, 0.5, 1.0, 2.0, 2.5, 3.0],
    [0.0, 1.5, 2.0, 3.0],
    [0.0, 1.0, 2.0, 2.5, 3.5],
    [0.5, 1.0, 2.0, 3.0],
    [0.0, 2.0, 2.5, 3.0, 3.5],
]


def musica_do_quintal(g: np.random.Generator) -> np.ndarray:
    """Laço calmo: pad, baixo, arpejo de marimba e melodia de kalimba."""
    taxa = TAXA_MUSICA
    compassos = len(PROGRESSAO) * 2
    total = int(compassos * TEMPO_DO_COMPASSO * taxa)
    esquerda = np.zeros(total)
    direita = np.zeros(total)
    batida = TEMPO_DO_COMPASSO / 4.0

    def por(som: np.ndarray, quando: float, ganho: float, pan: float) -> None:
        inicio = int(quando * taxa)
        misturar_em_laco(esquerda, som, inicio, ganho * np.sqrt(0.5 * (1.0 - pan)))
        misturar_em_laco(direita, som, inicio, ganho * np.sqrt(0.5 * (1.0 + pan)))

    indice_da_nota = 2
    for c in range(compassos):
        nome, acorde = PROGRESSAO[c % len(PROGRESSAO)]
        inicio = c * TEMPO_DO_COMPASSO
        segunda_volta = c >= len(PROGRESSAO)
        # Pad: o acorde inteiro, de leve, um pouco além do compasso (cruza no seguinte).
        for n_ in acorde:
            por(pad(nota(n_), TEMPO_DO_COMPASSO + 0.6, taxa, g), inicio, 0.05, g.uniform(-0.3, 0.3))
        # Baixo: raiz no 1 e quinta no 3.
        raiz = nota(RAIZ_DO_BAIXO[nome])
        por(baixo(raiz, batida * 2.2, taxa), inicio, 0.26, 0.0)
        por(baixo(raiz * 1.5, batida * 1.6, taxa), inicio + 2 * batida, 0.18, 0.0)
        # Arpejo de marimba em colcheias, subindo e descendo pelo acorde.
        notas_do_arpejo = [nota(n_) * 2 for n_ in acorde]
        padrao = [0, 1, 2, 1, 0, 2, 1, 2] if not segunda_volta else [0, 2, 1, 2, 0, 1, 2, 1]
        for i, k in enumerate(padrao):
            f = notas_do_arpejo[k % len(notas_do_arpejo)]
            ganho = 0.11 if i % 2 == 0 else 0.075
            por(marimba(f, 0.6, taxa, brilho=0.5), inicio + i * batida / 2.0, ganho, -0.35)
        # Melodia de kalimba: passeio pela pentatônica, cai em nota do acorde no tempo 1.
        if c % 8 == 7:
            continue  # respiro no fim de cada frase
        ritmo = RITMOS[int(g.integers(len(RITMOS)))]
        nomes_do_acorde = {n_[:-1] for n_ in acorde}
        for j, quando in enumerate(ritmo):
            if j == 0:
                opcoes = [i for i, n_ in enumerate(ESCALA) if n_[:-1] in nomes_do_acorde]
                if opcoes:
                    indice_da_nota = min(opcoes, key=lambda i: abs(i - indice_da_nota))
            else:
                passo = int(g.choice([-2, -1, -1, 1, 1, 2, 0]))
                indice_da_nota = int(np.clip(indice_da_nota + passo, 0, len(ESCALA) - 1))
            f = nota(ESCALA[indice_da_nota])
            por(kalimba(f, 1.2, taxa), inicio + quando * batida, 0.16, 0.3)
    # Chocalho bem baixinho nos contratempos da segunda volta.
    for c in range(len(PROGRESSAO), compassos):
        for i in range(4):
            k = int(0.05 * taxa)
            chocalho = filtro(ruido(k, g), taxa, 5000, 11000) * envelope(k, taxa, 0.004, 0.012)
            por(chocalho, c * TEMPO_DO_COMPASSO + (i + 0.5) * batida, 0.05, 0.4)

    esquerda = reverb(esquerda, taxa, 2.2, 0.22, g, em_laco=True)
    direita = reverb(direita, taxa, 2.2, 0.22, g, em_laco=True)
    estereo = np.stack([esquerda, direita], axis=1)
    return normalizar(estereo, 0.8)


def ambiente_do_campo(g: np.random.Generator) -> np.ndarray:
    """Laço de ambiente: vento leve e passarinhos espaçados."""
    taxa = TAXA_MUSICA
    duracao = 48.0
    n = int(duracao * taxa)
    esquerda = np.zeros(n)
    direita = np.zeros(n)
    # Vento: ruído grave que respira devagar (ondas que fecham o laço).
    t = np.arange(n) / taxa
    for lado in (esquerda, direita):
        vento = filtro(ruido(n, g), taxa, 120, 900)
        forma = 0.6 + 0.4 * np.sin(2 * np.pi * t * 3 / duracao + g.uniform(0, 6.28)) * np.sin(2 * np.pi * t * 5 / duracao)
        lado += vento * forma * 0.35
    # Passarinhos: piados em frequência que desce e sobe, em grupos.
    quando = 1.5
    while quando < duracao - 0.5:
        f = g.uniform(2600, 4200)
        pan = g.uniform(-0.8, 0.8)
        for k in range(int(g.integers(2, 5))):
            d = g.uniform(0.06, 0.13)
            m = int(d * taxa)
            pio = seno_com_glissando(f * g.uniform(1.0, 1.25), f * g.uniform(0.7, 0.95), d, taxa, 1.5)
            pio *= np.sin(np.linspace(0, np.pi, m)) ** 2
            inicio = int((quando + k * g.uniform(0.12, 0.2)) * taxa)
            misturar_em_laco(esquerda, pio, inicio, 0.10 * np.sqrt(0.5 * (1 - pan)))
            misturar_em_laco(direita, pio, inicio, 0.10 * np.sqrt(0.5 * (1 + pan)))
        quando += g.uniform(3.0, 7.0)
    estereo = np.stack([esquerda, direita], axis=1)
    return normalizar(estereo, 0.5)


MUSICAS = {
    "quintal": musica_do_quintal,
    "ambiente": ambiente_do_campo,
}


# --- Gravação -----------------------------------------------------------------

def gravar_wav(caminho: Path, sinal: np.ndarray, taxa: int) -> None:
    caminho.parent.mkdir(parents=True, exist_ok=True)
    canais = 1 if sinal.ndim == 1 else sinal.shape[1]
    dados = (np.clip(sinal, -1.0, 1.0) * 32767).astype("<i2")
    with wave.open(str(caminho), "wb") as arquivo:
        arquivo.setnchannels(canais)
        arquivo.setsampwidth(2)
        arquivo.setframerate(taxa)
        arquivo.writeframes(dados.tobytes())


def gravar_ogg(caminho: Path, sinal: np.ndarray, taxa: int, previa: bool) -> None:
    caminho.parent.mkdir(parents=True, exist_ok=True)
    temporario = Path("/tmp") / (caminho.stem + "_previa.wav")
    gravar_wav(temporario, sinal, taxa)
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", str(temporario), "-c:a", "libvorbis", "-q:a", "3", "-map_metadata", "-1", str(caminho)],
        check=True,
    )
    if not previa:
        temporario.unlink()


def main() -> None:
    previa = "--previa" in sys.argv
    for i, (nome, funcao) in enumerate(EFEITOS.items()):
        gerador = np.random.default_rng(1000 + i)
        sinal = suavizar_pontas(normalizar(funcao(gerador), 0.85), TAXA_EFEITOS)
        gravar_wav(PASTA_EFEITOS / f"{nome}.wav", sinal, TAXA_EFEITOS)
        print(f"efeito {nome}: {len(sinal) / TAXA_EFEITOS:.2f} s")
    if "--so-efeitos" in sys.argv:
        return
    for i, (nome, funcao) in enumerate(MUSICAS.items()):
        gerador = np.random.default_rng(2000 + i)
        sinal = funcao(gerador)
        gravar_ogg(PASTA_MUSICA / f"{nome}.ogg", sinal, TAXA_MUSICA, previa)
        print(f"música {nome}: {len(sinal) / TAXA_MUSICA:.1f} s")


if __name__ == "__main__":
    main()
