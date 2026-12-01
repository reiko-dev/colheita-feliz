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

## Pendências

- Reduzir os três modelos para até 1.500 triângulos antes do export para Android.
- Trocar a textura embutida por um atlas compartilhado quando houver mais culturas.
