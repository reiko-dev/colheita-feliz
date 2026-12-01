# Colheita Feliz

Fazenda casual 3D com câmera isométrica, para Web e Android. Feita em Godot 4 com o renderer Compatibility.

## Como abrir

1. Instale o Godot 4.7 ou mais novo.
2. Abra a pasta do repositório no Godot. A primeira abertura importa os modelos.
3. Rode o projeto (F5). A cena principal hoje é o teste de crescimento do milho.

Pela linha de comando:

```sh
godot --headless --path . --import          # importa os assets uma vez
godot --path .                              # roda a cena de teste
godot --headless --path . -s tests/run_tests.gd   # testes das regras
godot --path . -- --demo                    # ciclo automático, sem mouse nem teclado (para gravar)
```

## O que já existe

- `game/testes/teste_crescimento.tscn`: cinco tiles conectados com milho que cresce em 15 segundos e passa por três fases. Um painel controla a animação: tocar, pausar, arrastar a linha do tempo, pular de fase, colher, velocidade, vento e a comparação entre o vento só nas folhas e o balanço antigo do pé inteiro. Atalhos: Espaço, setas, C e R.
- `game/crops/crop_plant.gd`: a planta. Um modelo por fase, crescimento contínuo dentro da fase, amassa e estica na troca, brilho quando madura.
- `core/crop_growth.gd`: regras puras de crescimento, sem nós nem cena. Recebe o instante do plantio e o instante atual.
- `shaders/planta_toon.gdshader`: luz em duas faixas, saturação e vento no vértice. O caule e as espigas ficam quase parados e só as folhas batem, guiadas por uma máscara gravada em cada modelo.
- `tools/gerar_mascara_vento.py`: grava essa máscara no GLB (precisa de Python com numpy e Pillow).
- `shaders/solo_e_grama.gdshader`: chão único com grama e terra. Os tiles ficam no nível do chão e se unem aos vizinhos, sem borda entre eles.
- `data/culturas.json`: tempo, fases, modelos e alturas de cada cultura.

## Estrutura

| Pasta | Conteúdo |
| --- | --- |
| `core/` | Regras do jogo sem dependência de cena |
| `game/` | Cenas e scripts de apresentação |
| `shaders/` | Shaders compartilhados |
| `data/` | Dados de balanceamento |
| `assets/` | Modelos e texturas, listados em `assets/MANIFESTO.md` |
| `tests/` | Testes que rodam sem janela |
| `tools/` | Scripts de preparo de assets, fora do jogo |
