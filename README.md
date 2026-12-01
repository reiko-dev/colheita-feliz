# Colheita Feliz

Fazenda casual 3D com câmera isométrica, para Web e Android. Feita em Godot 4 com o renderer Compatibility.

## Como abrir

1. Instale o Godot 4.7 ou mais novo.
2. Abra a pasta do repositório no Godot. A primeira abertura importa os modelos.
3. Rode o projeto (F5). A cena principal hoje é o teste do início do jogo. Para abrir o teste de crescimento do milho, abra `game/testes/teste_crescimento.tscn` no editor e rode a cena (F6).

Pela linha de comando:

```sh
godot --headless --path . --import          # importa os assets uma vez
godot --path .                              # roda o teste do início do jogo
godot --headless --path . -s tests/run_tests.gd   # testes das regras
godot --path . -- --demo                    # demonstração sozinha, sem mouse nem teclado (para gravar)
godot --path . game/testes/teste_crescimento.tscn   # roda o teste de crescimento do milho
```

## O que já existe

- `game/testes/teste_inicio.tscn`: o primeiro plantio. A área jogável é uma grade de 6 x 6 casas vazias, cercada. Não existe lote pronto: em Colocar terra o jogador escolhe a casa de cada tile (o tile fantasma fica verde onde cabe e vermelho onde não cabe). Depois compra semente na loja, toca na terra para plantar, espera crescer e toca no milho para colher. Cada toque vira uma ordem na fila: o personagem anda até a casa e trabalha com um anel de carregamento acima da cabeça, e o efeito e o custo só valem quando o anel fecha. O painel Primeiros passos acompanha as cinco etapas.
- `core/farm.gd`: regras puras da fazenda: grade, colocação livre dos tiles, moedas, sementes, plantio e colheita. Cada ação tem uma consulta (`pode_...`) e uma aplicação, e a recusa vem com o motivo.
- `game/player/farmer.gd`: personagem provisório feito de formas simples, que anda em linha reta até o ponto de trabalho.
- `ui/action_indicator.gd` e `ui/farm_hud.gd`: o anel de carregamento da ação e a interface do teste (recursos, passos, botões, loja e avisos).
- `data/jogo.json`: tamanho da área jogável, moedas iniciais, preço dos tiles, duração de cada ação e velocidade do personagem.
- `game/testes/teste_crescimento.tscn`: cinco tiles conectados com milho que cresce em 15 segundos e passa por três fases. Um painel controla a animação: tocar, pausar, arrastar a linha do tempo, pular de fase, colher, velocidade, vento e a comparação entre o vento só nas folhas e o balanço antigo do pé inteiro. Atalhos: Espaço, setas, C e R.
- `game/crops/crop_plant.gd`: a planta. Um modelo por fase, crescimento contínuo dentro da fase, amassa e estica na troca, brilho quando madura.
- `core/crop_growth.gd`: regras puras de crescimento, sem nós nem cena. Recebe o instante do plantio e o instante atual.
- `shaders/planta_toon.gdshader`: luz em duas faixas, saturação e vento no vértice. O caule e as espigas ficam quase parados e só as folhas batem, guiadas por uma máscara gravada em cada modelo.
- `tools/gerar_mascara_vento.py`: grava essa máscara no GLB (precisa de Python com numpy e Pillow).
- `shaders/solo_e_grama.gdshader`: chão único com grama e terra. Os tiles ficam no nível do chão e se unem aos vizinhos, sem borda entre eles.
- `data/culturas.json`: tempo, fases, modelos, alturas, preço da semente e colheita por tile de cada cultura.

## Estrutura

| Pasta | Conteúdo |
| --- | --- |
| `core/` | Regras do jogo sem dependência de cena |
| `game/` | Cenas e scripts de apresentação |
| `ui/` | Interface |
| `shaders/` | Shaders compartilhados |
| `data/` | Dados de balanceamento |
| `assets/` | Modelos e texturas, listados em `assets/MANIFESTO.md` |
| `tests/` | Testes que rodam sem janela |
| `tools/` | Scripts de preparo de assets, fora do jogo |
