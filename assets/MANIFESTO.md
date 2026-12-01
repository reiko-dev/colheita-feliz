# Manifesto de assets

Cada asset do jogo entra aqui com origem, parâmetros e pendências. Sem linha no manifesto, o asset não entra no repositório.

## Modelos 3D

| Arquivo | O que é | Origem | Triângulos | Observações |
| --- | --- | --- | --- | --- |
| `assets/models/milho/milho_broto.glb` | Milho, fase broto | Imagem do Higgsfield (Seedream 4.5, geração `1689d5d0`) convertida no Tripo (tarefa `329aa852`) | 3.052 | Acima da meta de 1.500 |
| `assets/models/milho/milho_jovem.glb` | Milho, fase jovem | Higgsfield `7bbecee5`, Tripo `fbd27e6f` | 3.294 | Acima da meta de 1.500 |
| `assets/models/milho/milho_maduro.glb` | Milho maduro, pé alto com três espigas | Higgsfield `faa2c07f`, Tripo `89870eb3` | 2.753 | Acima da meta de 1.500 |

Parâmetros do Tripo em todos: modelo P2, `face_limit=3000`, textura sim, PBR não.

Ao importar, o Godot extrai a textura de cada GLB para um JPG ao lado dele (`*_Color_*.jpg`). Esses arquivos e os `.import` ficam no repositório.

Como os modelos chegam: malha única, um material, textura JPEG embutida, altura normalizada em 1,0 e origem no centro. O jogo não depende disso: `CropPlant` mede cada modelo ao carregar, leva a base do caule para a origem e aplica a altura definida em `data/culturas.json`.

## Máscara de vento

Cada GLB carrega uma cor de vértice (`COLOR_0`) que o shader das plantas usa para o vento: R é a flexibilidade (0 no caule e nas espigas, 1 na ponta das folhas), G é a fase de cada folha e B marca as espigas. Quem grava é `tools/gerar_mascara_vento.py`, a partir de duas fontes:

- Automática: distância de cada ponto até o eixo do caule, e a cor da textura para achar as espigas.
- Partes do Tripo: segmentação `mesh segment` v2.0 de cada modelo (tarefas `48116075` broto, `16249c0e` jovem, `115999e8` maduro). Cada parte vira caule, espiga ou folha, e cada folha ganha apoio e fase próprios.

Os GLBs segmentados não ficam no repositório. Para refazer a máscara:

```sh
python3 tools/gerar_mascara_vento.py assets/models/milho/milho_maduro.glb --partes milho_maduro_partes.glb --previa previa.png
```

Sem `--partes` vale só a automática. Um modelo sem máscara balança inteiro como se fosse folha.

## Ícones da interface

`assets/ui/icones/*.png`: 22 ícones de 128 x 128 px com fundo transparente (ponteiro, pá, plantar, mover, excluir, loja, moeda, semente, milho, estrela, relógio, cadeado, gema, mais, menos, fechar, girar para os dois lados, inclinar para cima e para baixo, tela cheia e centralizar). Desenho próprio, em vetor, na paleta da loja Feirinha: contorno marrom escuro `#4a2e1a` e traço marrom `#7a4a2a` nos ícones de um traço só.

- Arquivo de desenho: [Ícones e botões do jogo de fazenda](https://www.figma.com/design/NmlxujVq2xa6IXinZ6Jcs5), no Figma, com um componente `icone/<nome>` por ícone.
- Fonte no repositório: `assets/ui/icones/fonte/*.svg` (a pasta tem `.gdignore`, o Godot não importa). Os PNGs são esses SVGs renderizados a 2x.
- Os botões não são imagem: o fundo creme com lábio e o verde da ferramenta em uso são feitos no Godot, em `ui/estilo.gd` e `ui/botao_de_icone.gd`.

## Pendências

- Reduzir os três modelos para até 1.500 triângulos antes do export para Android.
- Trocar a textura embutida por um atlas compartilhado quando houver mais culturas.
- A interface usa a fonte padrão do Godot engrossada. O mockup da loja usa Fredoka e Nunito (licença OFL); para ficar igual, falta colocar os arquivos das fontes no repositório.
