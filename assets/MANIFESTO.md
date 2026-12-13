# Manifesto de assets

Cada asset do jogo entra aqui com origem, parâmetros e pendências. Sem linha no manifesto, o asset não entra no repositório.

## Modelos 3D

| Arquivo | O que é | Origem | Triângulos | Status | Observações |
| --- | --- | --- | --- | --- | --- |
| `assets/models/milho/milho_broto.glb` | Milho, fase broto | Imagem do Higgsfield (Seedream 4.5, geração `1689d5d0`) convertida no Tripo (tarefa `329aa852`) | 3.052 | final | Final na forma. Acima da meta de 1.500 triângulos |
| `assets/models/milho/milho_jovem.glb` | Milho, fase jovem | Higgsfield `7bbecee5`, Tripo `fbd27e6f` | 3.294 | final | Final na forma. Acima da meta de 1.500 triângulos |
| `assets/models/milho/milho_maduro.glb` | Milho maduro, pé alto com três espigas | Higgsfield `faa2c07f`, Tripo `89870eb3` | 2.753 | final | Final na forma. Acima da meta de 1.500 triângulos |
| `assets/models/cenoura/cenoura.glb` | Cenoura inteira com rama (as três fases usam o mesmo modelo, mais ou menos enterrado) | Higgsfield `29684525`, Tripo `9c889661` | 2.780 | final (madura) | Tripo v3.1 |
| `assets/models/alface/alface.glb` | Alface em roseta aberta | Higgsfield `59ce73d2`, Tripo `760a6837` | 2.930 | final (madura) | Tripo v3.1. Veio inclinado ~37°; a rotação do nó no GLB deixa o miolo para cima |
| `assets/models/tomate/tomate.glb` | Pé de tomate com tutor e três frutos | Higgsfield `137ceff4`, Tripo `6b446bcc` | 2.912 | final (madura) | Tripo v3.1 |
| `assets/models/morango/morango.glb` | Pé de morango com dois frutos | Higgsfield `9b8ba915`, Tripo `fe8ba4dd` | 2.896 | final (madura) | Tripo v3.1 |
| `assets/models/abobora/abobora.glb` | Abóbora com cabo e gavinha | Higgsfield `0cc49d95`, Tripo `8d4850b3` | 2.928 | final (madura) | Tripo v3.1 |
| `assets/models/cenoura/cenoura_broto.glb` | Cenoura, fase broto | Tripo Studio, texto para modelo v3.1 (tarefa `01a23a42-58f4`), FBX convertido no Blender | 3.815 | final | Quads, `face_limit=1500`. Já vem com o montinho de terra |
| `assets/models/cenoura/cenoura_jovem.glb` | Cenoura, fase jovem | Tripo Studio, v3.1 (tarefa `01a23a42-b004`), FBX convertido no Blender | 4.463 | final | Quads, `face_limit=1500` |
| `assets/models/alface/alface_broto.glb` | Alface, fase broto | Tripo Studio, texto para modelo v3.1 (tarefa `01a23a42-b2c6`), FBX convertido no Blender | 3.144 | final | Quads, `face_limit=1500`. Já vem com o montinho de terra |
| `assets/models/alface/alface_jovem.glb` | Alface, fase jovem | Tripo Studio, v3.1 (tarefa `01a23a42-b55a`), FBX convertido no Blender | 3.220 | final | Quads, `face_limit=1500` |
| `assets/models/tomate/tomate_broto.glb` | Tomate, fase broto | Tripo Studio, texto para modelo v3.1 (tarefa `01a23a42-b804`), FBX convertido no Blender | 2.968 | final | Quads, `face_limit=1500`. Já vem com o montinho de terra |
| `assets/models/tomate/tomate_jovem.glb` | Tomate, fase jovem | Tripo Studio, v3.1 (tarefa `01a23a43-19fa`), FBX convertido no Blender | 3.600 | final | Quads, `face_limit=1500` |
| `assets/models/morango/morango_broto.glb` | Morango, fase broto | Tripo Studio, texto para modelo v3.1 (tarefa `01a23a43-1ca7`), FBX convertido no Blender | 4.455 | final | Quads, `face_limit=1500`. Já vem com o montinho de terra |
| `assets/models/morango/morango_jovem.glb` | Morango, fase jovem | Tripo Studio, v3.1 (tarefa `01a23a43-1f6f`), FBX convertido no Blender | 4.110 | final | Quads, `face_limit=1500` |
| `assets/models/abobora/abobora_broto.glb` | Abóbora, fase broto | Tripo Studio, texto para modelo v3.1 (tarefa `01a23a43-220f`), FBX convertido no Blender | 3.256 | final | Quads, `face_limit=1500`. Já vem com o montinho de terra |
| `assets/models/abobora/abobora_jovem.glb` | Abóbora, fase jovem | Tripo Studio, v3.1 (tarefa `01a23a46-a4b3`), FBX convertido no Blender | 3.579 | final | Quads, `face_limit=1500` |
| `assets/models/personagem/fazendeiro.glb` | Fazendeiro chibi v2 (2026-12-05): luvas arredondadas com polegar separado, braços curtos e grossos. Esqueleto mixamo (65 ossos, com dedos) e seis animações: `parado`, `andar`, `enxada`, `plantar`, `colher`, `carregar` | Tripo Studio, multivista (frente, lado, costas) de uma arte de conceito aprovada pelo Vitor: tarefa `01a24789-ce5f`, modelo `01a2478b-229d`, rig `01a2478c-a186`, animações por retarget dos presets idle, walk, dig, shovel, chop e lift_heavy. Juntado no Blender | 6.605 | final | Quads, `face_limit=3000`, textura 2048 (importada com 1024). O modelo olha para +x; `farmer.gd` gira para +z e tira o deslocamento do quadril. Substitui o v1 (texto para modelo `01a23a63-966c`), cujas mãos saíram deformadas. Pesos das mãos refeitos por `tools/pesos_das_maos.py` (a luva repartida por igual entre os 4 dedos; o rig do Tripo deixava o mindinho puxar quase tudo) |
| `assets/models/celeiro/celeiro_1.glb` | Celeiro pequeno (depósito nível 1) | Tripo Studio, v3.1 (tarefa `01a23a63-c1cd`) | 5.093 | final (buracos tapados em 2026-12-08 por `tools/modelos/tapar_buracos.py`; refazer recomendado) | Quads, `face_limit=2000`. Porta para +x no arquivo |
| `assets/models/celeiro/celeiro_2.glb` | Celeiro médio (níveis 2 e 3) | Tripo Studio, v3.1 (tarefa `01a23a63-c4d0`) | 5.455 | final (buracos tapados em 2026-12-08 por `tools/modelos/tapar_buracos.py`; refazer recomendado) | Idem |
| `assets/models/celeiro/celeiro_3.glb` | Celeiro grande com silo (nível 4 em diante) | Tripo Studio, v3.1 (tarefa `01a23a63-c746`) | 6.214 | final (buracos tapados em 2026-12-08 por `tools/modelos/tapar_buracos.py`; refazer recomendado) | Idem |
| `assets/models/cenario/arvore.glb` | Árvore de copa redonda | Tripo Studio, v3.1 (tarefa `01a23a63-c9d6`) | 1.420 | final | Quads, `face_limit=800` |
| `assets/models/cenario/pinheiro.glb` | Pinheiro | Tripo Studio, v3.1 (tarefa `01a23a63-fadb`) | 1.610 | final | Saiu amarelo e laranja, não verde: fica como pinheiro de outono |
| `assets/models/cenario/arbusto.glb` | Arbusto | Tripo Studio, v3.1 (tarefa `01a23a63-fd96`) | 1.268 | final | |
| `assets/models/cenario/pedra.glb` | Grupo de pedras | Tripo Studio, v3.1 (tarefa `01a23a64-0041`) | 1.686 | final | Três pedras, não duas |
| `assets/models/cenario/flores.glb` | Canteiro de flores | Tripo Studio, v3.1 (tarefa `01a23a64-0316`) | 2.596 | final | |
| `assets/models/cenario/toco.glb` | Toco com cogumelo | Tripo Studio, v3.1 (tarefa `01a23a64-05cf`) | 1.898 | final | |
| `assets/models/rabanete/rabanete_broto.glb` | Rabanete, fase broto | Tripo, texto para 3D (HD v3.1), tarefa `01a23e7e`; reduzido de 6 a 11 mil para 3.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 3.000 | final | Dois botões rosados no topo, não pedidos. Máscara de vento em COLOR_0 (`--fruto nao-verde`) |
| `assets/models/rabanete/rabanete_jovem.glb` | Rabanete, fase jovem (roseta de folhas) | Tripo, texto para 3D (HD v3.1), tarefa `01a23e7f-008f`; reduzido de 6 a 11 mil para 3.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 3.000 | final | Máscara de vento em COLOR_0 (`--fruto nao-verde`) |
| `assets/models/rabanete/rabanete.glb` | Rabanete maduro, raiz vermelha meio enterrada | Tripo, texto para 3D (HD v3.1), tarefa `01a23e7f-0461`; reduzido de 6 a 11 mil para 3.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 3.000 | final | Máscara de vento em COLOR_0 (`--fruto nao-verde`) |
| `assets/models/batata/batata_broto.glb` | Batata, fase broto | Tripo, texto para 3D (HD v3.1), tarefa `01a23e7f-0728`; reduzido de 6 a 11 mil para 3.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 3.000 | final | Monte verde em vez de marrom. Máscara de vento em COLOR_0 (`--fruto nao-verde`) |
| `assets/models/batata/batata_jovem.glb` | Batata, fase jovem | Tripo, texto para 3D (HD v3.1), tarefa `01a23e7f-8859`; reduzido de 6 a 11 mil para 3.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 3.000 | final | Parece uma arvorezinha. Máscara de vento em COLOR_0 (`--fruto nao-verde`) |
| `assets/models/batata/batata.glb` | Batata madura, moita com flores e batatas na base | Tripo, texto para 3D (HD v3.1), tarefa `01a23e81-5ac3`; reduzido de 6 a 11 mil para 3.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 3.000 | final | Máscara de vento em COLOR_0 (`--fruto nao-verde`) |
| `assets/models/trigo/trigo_broto.glb` | Trigo, fase broto | Tripo, texto para 3D (HD v3.1), tarefa `01a23e81-5d77`; reduzido de 6 a 11 mil para 3.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 3.000 | final | Máscara de vento em COLOR_0 (`--fruto nao-verde`) |
| `assets/models/trigo/trigo_jovem.glb` | Trigo, fase jovem | Tripo, texto para 3D (HD v3.1), tarefa `01a23e81-6001`; reduzido de 6 a 11 mil para 3.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 3.000 | final | Já tem espigas verdes. Máscara de vento em COLOR_0 (`--fruto nao-verde`) |
| `assets/models/trigo/trigo.glb` | Trigo maduro, espigas douradas | Tripo, texto para 3D (HD v3.1), tarefa `01a23e81-62c1`; reduzido de 6 a 11 mil para 3.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 3.000 | final | Cerca de 3 hastes. Máscara de vento em COLOR_0 (`--fruto nao-verde`) |
| `assets/models/arroz/arroz_broto.glb` | Arroz, fase broto | Tripo, texto para 3D (HD v3.1), tarefa `01a23e82-584d`; reduzido de 6 a 11 mil para 3.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 3.000 | final | Máscara de vento em COLOR_0 (`--fruto nao-verde`) |
| `assets/models/arroz/arroz_jovem.glb` | Arroz, fase jovem | Tripo, texto para 3D (HD v3.1), tarefa `01a23e82-5b01`; reduzido de 6 a 11 mil para 3.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 3.000 | final | Máscara de vento em COLOR_0 (`--fruto nao-verde`) |
| `assets/models/arroz/arroz.glb` | Arroz maduro, panículas pendentes | Tripo, texto para 3D (HD v3.1), tarefa `01a23e82-5dbf`; reduzido de 6 a 11 mil para 3.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 3.000 | final | 3 panículas, mais alaranjadas. Máscara de vento em COLOR_0 (`--fruto nao-verde`) |
| `assets/models/objetos/poco.glb` | Poço de pedra com telhadinho e balde | Tripo, texto para 3D (HD v3.1), tarefa `01a23e83-bb4a`; reduzido de 6 a 11 mil para 5.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 5.000 | final | Sem manivela nem corda. |
| `assets/models/objetos/galinheiro.glb` | Galinheiro de telhado vermelho com uma galinha | Tripo, texto para 3D (HD v3.1), tarefa `01a23e83-be04`; reduzido de 6 a 11 mil para 5.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 5.000 | final | Sem rampa. |
| `assets/models/objetos/banca.glb` | Banca de feira com toldo listrado e caixotes | Tripo, texto para 3D (HD v3.1), tarefa `01a23e83-c086`; reduzido de 6 a 11 mil para 5.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 5.000 | final |  |
| `assets/models/objetos/lamparina.glb` | Poste de madeira com lanterna | Tripo, texto para 3D (HD v3.1), tarefa `01a23e84-6aab`; reduzido de 6 a 11 mil para 5.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 5.000 | final |  |
| `assets/models/objetos/banco.glb` | Banco de jardim de madeira | Tripo, texto para 3D (HD v3.1), tarefa `01a23e84-6d2b`; reduzido de 6 a 11 mil para 5.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 5.000 | final |  |
| `assets/models/objetos/espantalho.glb` | Espantalho com chapéu de palha | Tripo, texto para 3D (HD v3.1), tarefa `01a23e84-7016`; reduzido de 6 a 11 mil para 5.000 triângulos no Blender (refeito em 2026-12-08 por `tools/modelos/reduzir_sem_rasgar.py`: a primeira redução rasgava a malha) | 5.000 | final |  |
| `assets/models/animais/cavalo_alazao.glb` | Cavalo alazão (2026-12-12). Esqueleto quadrúpede (24 ossos) e três animações: `parado`, `pastando`, `andando` | Tripo Studio, imagem para 3D Smart Mesh P1 (tarefa `01a26b07-b551`, modelo `01a26b08-4778`) a partir da arte de conceito C "Elegante cozy" aprovada pelo Vitor; rig quadrúpede (tarefa `01a26b08-e0cd`); `andando` por retarget do preset `preset:quadruped:walk` (tarefa `01a26b0b-4cc7`); `parado` e `pastando` feitas no Blender | 2.936 | final | `face_limit=3000`, textura 2048, sem PBR. Olha para +z. As quatro raças têm a mesma malha, as mesmas UVs, o mesmo rig e as mesmas animações; só muda a textura. O potro é este mesmo modelo escalado |
| `assets/models/animais/cavalo_tordilho.glb` | Cavalo tordilho: cinza claro com manchas cinza-escuro, crina prateada | Mesmo modelo do alazão; textura do Tripo por texto (tarefa `01a26b0d-0d09`) repintada por script (as manchas são procedurais) | 2.936 | final | |
| `assets/models/animais/cavalo_pampa.glb` | Cavalo pampa: manchas brancas e marrons | Mesmo modelo do alazão; textura do Tripo por texto (tarefa `01a26b0d-07ac`) | 2.936 | final | |
| `assets/models/animais/cavalo_garanhao.glb` | Garanhão negro com cascos dourados | Mesmo modelo do alazão; textura do Tripo por texto (tarefa `01a26b0d-0a7c`) repintada por script (saiu azul-ardósia com dourado na crina) | 2.936 | final | |

Status: "final" é o modelo que vale para o jogo. "placeholder" é o que vai ser trocado.

Parâmetros do Tripo: `face_limit=3000`, textura sim, PBR não. O milho usou o modelo P2 (110 créditos cada); as culturas novas usaram o v3.1 (30 créditos cada), com qualidade parecida no estilo low-poly.

As culturas novas têm um modelo por fase. Os campos `enterrar` (fração do modelo abaixo do chão) e `fruto_verde` (pinta de verde o que a máscara marca como fruto) de `data/culturas.json` continuam valendo, mas as fases broto e jovem não usam mais: os modelos próprios já vêm com o montinho de terra e o fruto da cor certa.

Os modelos em quads do Tripo Studio chegam em FBX. A conversão para GLB é feita no Blender sem interface (sem export pago do Tripo); os FBX originais ficam fora do repositório. Personagem, celeiros e cenário são desenhados com `shaders/toon_textura.gdshader` (a textura com a mesma luz em duas faixas), e `game/world/modelo_glb.gd` mede cada modelo ao carregar e leva a base para o chão.

Ao importar, o Godot extrai a textura de cada GLB para um JPG ao lado dele (`*_Color_*.jpg`). Esses arquivos e os `.import` ficam no repositório.

Como os modelos chegam: malha única, um material, textura JPEG embutida, altura normalizada em 1,0 e origem no centro. O jogo não depende disso: `CropPlant` mede cada modelo ao carregar, leva a base do caule para a origem e aplica a altura definida em `data/culturas.json`.

## Cavalos

Créditos do Tripo (valores da tabela de referência): imagem para 3D P1 com textura 45, rig 20, retarget do andar 10, quatro texturas por texto 40 (uma do tordilho descartada). Total de cerca de 115.

- Animações (24 fps): `parado` 3,0 s (respiração, cabeça e rabo), `pastando` 4,5 s (abaixa em 0,8 s, mordisca, levanta; começa e termina em pé), `andando` 2,5 s (no lugar, sem deslocar a raiz). O importador deixa as três sem loop: quem toca liga o loop.
- O rig do Tripo tinha pescoço e cabeça num osso só (`bone_8`). No Blender o pivô do pescoço desceu e recuou 7 cm, e a cabeça ganhou o osso `cabeca`, com os pesos repartidos por um plano na nuca. Assim o focinho chega a 6 cm do chão ao pastar.
- As patas da frente são filhas do osso do peito (`tripo::Head_0`). Não gire `Head_0` nem `tripo::Spine_1` por código.
- O `.blend` de montagem, os GLBs originais do Tripo e os scripts ficam fora do repositório (`~/tripo-out/colheita-feliz/cavalos/fonte/`).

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

O cenário usa os modelos acima, em blocos de 16 m com um MultiMesh por modelo em cada bloco, e semente fixa por estágio. As peças baixas cobrem a terra que não é do jogador; as árvores ficam fora do retângulo do próximo estágio. A quantidade de cada peça por 100 m² está em `game/world/cenario.gd` (`MISTURAS`).

| O que | Onde | Observações |
| --- | --- | --- |
| Ferramentas do personagem | `game/player/ferramentas_do_fazendeiro.gd` | Enxada (cabo com corda na pega, virola e lâmina em trapézio com fio claro), foice (lâmina em meia-lua), saquinho de sementes de juta e regador com água saindo do crivo. Presas ao osso da mão direita do modelo (`farmer.gd`). Finais, não placeholders |
| Golpe de enxada e pose de regar | `game/player/golpe_de_enxada.gd`, `game/player/pose_de_regar.gd` | Animações feitas no Godot por cima do clipe `parado` (SkeletonModifier3D que aponta os ossos dos braços e curva a coluna). O clipe `enxada` do Tripo continua sem uso |
| Cerca | `game/world/cerca.gd` | Postes e tábuas, em dois MultiMesh. Segue o contorno da área do jogador |
| Placas de terreno à venda | `game/testes/teste_inicio.gd` (`_atualizar_placas`) | Uma placa (ícone `placa` mais texto "À venda", moedas e nível) em cada terreno que dá para comprar |

## Ícones da interface

`assets/ui/icones/*.png`: 25 ícones de 128 x 128 px com fundo transparente (ponteiro, pá, plantar, mover, excluir, loja, moeda, semente, milho, estrela, relógio, cadeado, gema, mais, menos, fechar, girar para os dois lados, inclinar para cima e para baixo, tela cheia, centralizar, foice, deposito e placa). Desenho próprio, em vetor, na paleta da loja Feirinha: contorno marrom escuro `#4a2e1a` e traço marrom `#7a4a2a` nos ícones de um traço só.

- Arquivo de desenho: [Ícones e botões do jogo de fazenda](https://www.figma.com/design/NmlxujVq2xa6IXinZ6Jcs5), no Figma, com um componente `icone/<nome>` por ícone.
- Os 4 ícones novos (foice, deposito e placa) ainda não estão no arquivo do Figma. Existem só como SVG no repositório.
- Fase 3: 5 ícones novos (roleta, trofeu, passe, coroa e video), no mesmo traço. Existem só como SVG no repositório.
- Polimento: ícone `opcoes` (engrenagem amarela), no mesmo traço. Existe só como SVG no repositório.
- Fonte no repositório: `assets/ui/icones/fonte/*.svg` (a pasta tem `.gdignore`, o Godot não importa). Os PNGs são esses SVGs renderizados a 2x.
- Os botões não são imagem: o fundo creme com lábio e o verde da ferramenta em uso são feitos no Godot, em `ui/estilo.gd` e `ui/botao_de_icone.gd`.

## Som e música

Tudo gerado por código em `tools/gerar_sons.py` (senos, ruído e envelopes, com semente fixa): nada foi baixado nem gravado. São obra própria do projeto, liberados como CC0. Lista completa e licença em `assets/audio/LICENCAS.md`.

| Arquivo | O que é |
| --- | --- |
| `assets/audio/efeitos/*.wav` | 17 efeitos curtos (mono, 22.050 Hz): clique, abrir, fechar, enxada, plantar, colher, moedas, comprar, nível, tique e prêmio da roleta, erro, expansão, colocar, recompensa, dica do tutorial e regar |
| `assets/audio/musica/quintal.ogg` | Música do quintal: laço de 91 s em dó maior, 84 bpm, com pad, baixo, arpejo de marimba e melodia de kalimba |
| `assets/audio/musica/ambiente.ogg` | Sons do campo: laço de 48 s com vento leve e passarinhos |

Para mudar um som, mexa na função dele em `tools/gerar_sons.py`, rode o script e reimporte o projeto.

## Pendências

- Reduzir os três modelos do milho para até 1.500 triângulos antes do export para Android (hoje de 2.753 a 3.294; as culturas novas ficam perto de 2.900 e também estão acima da meta).
- Fases broto e jovem: conferir no jogo a altura de cada uma e os desvios do Tripo (morango jovem já com fruto vermelho, abóbora jovem já laranja e sem montinho, tomates grandes no tomate jovem, folhas grandes na alface broto).
- Cenário pesado para Android: reduzir os triângulos (flores e pedras primeiro) ou a quantidade de peças.
- Trocar a textura embutida por um atlas compartilhado quando houver mais culturas.
- Passar os 4 ícones novos (foice, deposito e placa) para o arquivo do Figma.
- Trocar a cerca por modelo de verdade.
- A interface usa a fonte padrão do Godot engrossada. O mockup da loja usa Fredoka e Nunito (licença OFL); para ficar igual, falta colocar os arquivos das fontes no repositório.

## Interface Modern Organic (2026-12-08)

Direção de arte em `docs/ui/COLHEITA_ART_DIRECTION_UI.md`, com a imagem de referência ao lado.

| Arquivo | O que é | Origem | Status |
| --- | --- | --- | --- |
| `assets/ui/fontes/Nunito.ttf` | Fonte da interface (variável, pesos 200 a 1000) | Google Fonts, The Nunito Project Authors. Licença SIL OFL 1.1 em `assets/ui/fontes/OFL.txt` | final |
| `assets/ui/icones3d/tool_*.png`, `currency_*.png`, `hud_*.png` | 12 ícones 3D da HUD (botas, pá, broto, foice, setas, lixeira, moeda com S em relevo, gema, celeiro, banca, missões, amigos), 256 px com transparência e sombra suave embutida | Gerados pelo Codex CLI (geração de imagem da OpenAI) no Mac do Vitor em 2026-12-08, com a imagem de referência como estilo. A sombra é aplicada no redimensionamento. Mestres de 1024 px fora do repositório | amostra para aprovação |
| `assets/ui/icones3d/crop_*.png` | 10 ícones de produto das culturas para a Feirinha (milho, alface, rabanete, cenoura, tomate, batata, morango, trigo, abóbora, arroz), 256 px com transparência e sombra | Mesma origem e data dos ícones da HUD | amostra para aprovação |
| `assets/ui/feirinha/*.png` | Artes da Feirinha: toldo listrado (`shop_awning`), palco do detalhe (`shop_stage_2`), ícones das categorias (`cat_*`), folhas e ramos (`leaf_*`) e ícones de crescimento, colheita e XP (`stat_*`) | Gerados pelo Codex CLI no Mac do Vitor em 2026-12-08, com as referências da Feirinha enviadas por ele como estilo. Mestres fora do repositório | amostra para aprovação |
| `ui/showcase/fundo_do_quintal.jpg` | Fundo da vitrine de componentes | Captura do próprio jogo no modo foto | final |

## Fotos prontas e ruído do chão (2026-12-11)

| Arquivo | O que é | Origem | Status |
| --- | --- | --- | --- |
| `assets/ui/fotos/culturas/<cultura>_<fase>.png` | Foto de cada fase de cada cultura (256 px, fundo transparente), usada na Feirinha, no cursor de plantio e nos selos de colheita | Tiradas dos próprios modelos 3D por `tools/gerar_fotos.gd`. Rodar de novo quando um modelo, uma altura de fase ou o shader das plantas mudar | final |
| `assets/ui/fotos/objetos/<tipo>.png` | Foto de cada construção e decoração | Mesma ferramenta | final |
| `assets/texturas/ruido.png` | Quatro ruídos que se repetem sem emenda, um por canal, lidos pelo chão nos níveis de qualidade baixo e médio | `tools/gerar_ruido.py` | final |

Cultura ou construção nova sem foto continua funcionando: o jogo fotografa na abertura, como antes. Rodar `tools/gerar_fotos.gd` tira esse custo.
