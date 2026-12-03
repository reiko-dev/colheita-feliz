# Manifesto de assets

Cada asset do jogo entra aqui com origem, parâmetros e pendências. Sem linha no manifesto, o asset não entra no repositório.

## Modelos 3D

| Arquivo | O que é | Origem | Triângulos | Status | Observações |
| --- | --- | --- | --- | --- | --- |
| `assets/models/milho/milho_broto.glb` | Milho, fase broto | Imagem do Higgsfield (Seedream 4.5, geração `1689d5d0`) convertida no Tripo (tarefa `329aa852`) | 3.052 | final | Final na forma. Acima da meta de 1.500 triângulos |
| `assets/models/milho/milho_jovem.glb` | Milho, fase jovem | Higgsfield `7bbecee5`, Tripo `fbd27e6f` | 3.294 | final | Final na forma. Acima da meta de 1.500 triângulos |
| `assets/models/milho/milho_maduro.glb` | Milho maduro, pé alto com três espigas | Higgsfield `faa2c07f`, Tripo `89870eb3` | 2.753 | final | Final na forma. Acima da meta de 1.500 triângulos |
| `assets/models/cenoura/cenoura.glb` | Cenoura inteira com rama (as três fases usam o mesmo modelo, mais ou menos enterrado) | Higgsfield `29684525`, Tripo `9c889661` | 2.780 | final (madura); broto e jovem placeholder | Tripo v3.1 |
| `assets/models/alface/alface.glb` | Alface em roseta aberta | Higgsfield `59ce73d2`, Tripo `760a6837` | 2.930 | final (madura); broto e jovem placeholder | Tripo v3.1. Veio inclinado ~37°; a rotação do nó no GLB deixa o miolo para cima |
| `assets/models/tomate/tomate.glb` | Pé de tomate com tutor e três frutos | Higgsfield `137ceff4`, Tripo `6b446bcc` | 2.912 | final (madura); broto e jovem placeholder | Tripo v3.1 |
| `assets/models/morango/morango.glb` | Pé de morango com dois frutos | Higgsfield `9b8ba915`, Tripo `fe8ba4dd` | 2.896 | final (madura); broto e jovem placeholder | Tripo v3.1 |
| `assets/models/abobora/abobora.glb` | Abóbora com cabo e gavinha | Higgsfield `0cc49d95`, Tripo `8d4850b3` | 2.928 | final (madura); broto e jovem placeholder | Tripo v3.1 |

Status: "final" é o modelo que vale para o jogo. "placeholder" é o que vai ser trocado. Nas culturas novas o arquivo é um só: ele é final para a fase madura, e as fases broto e jovem são placeholder porque reaproveitam esse mesmo modelo, menor.

Parâmetros do Tripo: `face_limit=3000`, textura sim, PBR não. O milho usou o modelo P2 (110 créditos cada); as culturas novas usaram o v3.1 (30 créditos cada), com qualidade parecida no estilo low-poly.

As culturas novas só têm o modelo maduro. As fases broto e jovem reaproveitam o mesmo modelo menor, com dois campos de `data/culturas.json`: `enterrar` (fração do modelo abaixo do chão; o shader corta o que fica embaixo) e `fruto_verde` (pinta de verde o que a máscara marca como fruto).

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

Para as culturas novas, use `--fruto nao-verde`: tudo o que não é folha verde (raiz da cenoura, abóbora, tomate, morango) fica parado e marcado como fruto. Nenhuma delas tem segmentação do Tripo.

## Feitos por código (placeholders)

Não são arquivos de modelo: o código monta a malha. Todos são placeholders até os modelos de verdade chegarem.

| O que | Onde | Observações |
| --- | --- | --- |
| Personagem | `game/player/farmer.gd` | Tronco, cabeça, chapéu, braços e pernas de formas simples, sem esqueleto. Três ferramentas na mão: enxada, foice e semente. Animações por código |
| Cerca | `game/world/cerca.gd` | Postes e tábuas, em dois MultiMesh. Segue o contorno da área do jogador |
| Cenário | `game/world/cenario.gd` | Três MultiMesh (flores, peças facetadas e troncos), com semente fixa, só fora do mapa |
| Flores do cenário | `game/world/cenario.gd` | 44 manchas de 8 a 16 flores cada (as que caem dentro do mapa são descartadas) |
| Pedras do cenário | `game/world/cenario.gd` | 30 |
| Arbustos do cenário | `game/world/cenario.gd` | 34 |
| Árvores do cenário | `game/world/cenario.gd` | 9, cada uma com um tronco e três bolas de copa |
| Placas de terreno à venda | `game/testes/teste_inicio.gd` (`_atualizar_placas`) | Uma placa (ícone `placa` mais texto "À venda", moedas e nível) em cada terreno que dá para comprar |

## Ícones da interface

`assets/ui/icones/*.png`: 26 ícones de 128 x 128 px com fundo transparente (ponteiro, pá, plantar, mover, excluir, loja, moeda, semente, milho, estrela, relógio, cadeado, gema, mais, menos, fechar, girar para os dois lados, inclinar para cima e para baixo, tela cheia, centralizar, foice, deposito, vigor e placa). Desenho próprio, em vetor, na paleta da loja Feirinha: contorno marrom escuro `#4a2e1a` e traço marrom `#7a4a2a` nos ícones de um traço só.

- Arquivo de desenho: [Ícones e botões do jogo de fazenda](https://www.figma.com/design/NmlxujVq2xa6IXinZ6Jcs5), no Figma, com um componente `icone/<nome>` por ícone.
- Os 4 ícones novos (foice, deposito, vigor e placa) ainda não estão no arquivo do Figma. Existem só como SVG no repositório.
- Fonte no repositório: `assets/ui/icones/fonte/*.svg` (a pasta tem `.gdignore`, o Godot não importa). Os PNGs são esses SVGs renderizados a 2x.
- Os botões não são imagem: o fundo creme com lábio e o verde da ferramenta em uso são feitos no Godot, em `ui/estilo.gd` e `ui/botao_de_icone.gd`.

## Pendências

- Reduzir os três modelos do milho para até 1.500 triângulos antes do export para Android (hoje de 2.753 a 3.294; as culturas novas ficam perto de 2.900 e também estão acima da meta).
- Modelos próprios de broto e jovem para cenoura, alface, tomate, morango e abóbora. Depende de créditos e do ok do Vitor (ver `docs/PLANO-1A.md`).
- Trocar a textura embutida por um atlas compartilhado quando houver mais culturas.
- Passar os 4 ícones novos (foice, deposito, vigor e placa) para o arquivo do Figma.
- Trocar personagem, cerca e cenário por modelos de verdade.
- A interface usa a fonte padrão do Godot engrossada. O mockup da loja usa Fredoka e Nunito (licença OFL); para ficar igual, falta colocar os arquivos das fontes no repositório.
