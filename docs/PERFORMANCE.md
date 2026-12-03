# Performance

## Ambiente da medição

- Contêiner Linux, Godot 4.7.2.
- Renderizador Compatibility (OpenGL 3) em software (Mesa llvmpipe).
- Janela de 1280 x 720.
- Data: 2026-12-03.

Por ser renderização em software, **fps não foi medido** e não vale como referência.

| Meta | Resultado |
| --- | --- |
| 60 fps em Android médio | não medido, precisa de aparelho |
| 30 fps em Web mobile | não medido, precisa de aparelho |

## Medições

| Cena | Chamadas de desenho | Objetos | Primitivas por quadro | Memória de vídeo |
| --- | --- | --- | --- | --- |
| Partida nova (cena inicial), com os modelos do Tripo | 95 | 152 | 55.130 | 107,3 MB |
| 4 tiles de milho maduro (36 pés), antes dos modelos do Tripo | 185 | 303 | 319.657 | 181,9 MB |

### Partida nova

Meta: menos de 150 chamadas de desenho na cena inicial. Resultado: 95, dentro da meta.

### Com 4 tiles de milho maduro

185 chamadas de desenho, acima de 150. A meta do plano fala da cena inicial, então isso não reprova, mas é o ponto a melhorar.

- Causa: cada pé de planta é um `MeshInstance3D` com material próprio (9 por tile), e a sombra desenha de novo.
- Melhoria sugerida: um MultiMesh por tile ou por cultura, e modelos reduzidos para 1.500 triângulos (hoje cerca de 3.000, ver `assets/MANIFESTO.md`).

## Tamanho

| Item | Tamanho |
| --- | --- |
| Pasta `assets/models` | 12 MB |
| Projeto, sem `.git` e `.godot` | 13 MB |

## Build Web

Meta: 40 MB. Medido em 2026-12-03, export Web de release do Godot 4.7.2, sem threads.

| Arquivo | Sem compressão | Com gzip |
| --- | --- | --- |
| `index.wasm` (o motor) | 39,5 MB | 10,1 MB |
| `index.pck` (o jogo) | 8,0 MB | 7,5 MB |
| Pasta inteira | 46 MB | 17 MB |

O que o navegador baixa, com gzip, fica em 17 MB, dentro da meta. Sem compressão a pasta passa de 40 MB, e só o motor já ocupa 39,5 MB. Por isso o servidor que hospedar o jogo precisa entregar `.wasm` e `.pck` com gzip ou brotli. O CI confere o tamanho com gzip.

- As 28 texturas dos modelos são importadas com no máximo 1024 px e WebP com perda, qualidade 0,8 (`process/size_limit=1024` e `compress/mode=1` nos `.import`). Com os 2048 px originais e sem perda, o build passava de 70 MB com gzip.
- Para baixar mais: compilar um template de export sem os módulos que o jogo não usa (física 3D avançada, navegação, XR) e reduzir as texturas para 512 px.

## Build Android

APK de debug gerado em 2026-12-03 no Mac do Vitor (Godot 4.7.2, só arm64-v8a, sem Gradle): 39,9 MB. Ainda não foi instalado num aparelho, então não há medida de fps.

## Alvos de toque

Mínimo de 44 px. Em `ui/farm_hud.gd`:

| Botões | Tamanho |
| --- | --- |
| Barra de ferramentas, Depósito e Loja | 76 px |
| Câmera | 48 px |

Todos acima do mínimo.

## Como medir de novo

1. Abra a cena inicial (ou monte a situação a medir) e espere 3 s com a cena aberta.
2. Leia, com `Performance.get_monitor`:
   - `Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME`
   - `Performance.RENDER_TOTAL_OBJECTS_IN_FRAME`
   - `Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME`
   - `Performance.RENDER_VIDEO_MEM_USED`
3. Para fps, use um aparelho de verdade. Em renderização por software o número não serve.
