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

Como medir: `xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 -s tests/medir_desempenho.gd` (com `-- --sem-lote` para comparar).

| Cena (Fase 2, 2026-12-03) | Chamadas de desenho | Objetos |
| --- | --- | --- |
| Partida nova | 129 | 194 |
| Quintal cheio: 32 tiles de milho maduro (288 pés), em lote | 169 | 539 |
| O mesmo, com cada pé desenhado sozinho | 743 | 1.113 |

### Partida nova

Meta: menos de 150 chamadas de desenho na cena inicial. Resultado: 129, dentro da meta. Na Fase 1A eram 95; a diferença é o cenário, que agora cobre a terra à venda e vem em blocos de 16 m (um MultiMesh por modelo em cada bloco), para o motor deixar de fora o que não está no quadro. Flores, pedras e tocos deixam de ser desenhados a mais de 95 m da câmera.

### Fazenda cheia

As plantas paradas (crescendo dentro da mesma fase, ou maduras) são desenhadas em lote: um MultiMesh por modelo em cada bloco de 16 m (`game/crops/campo_de_plantas.gd`). A planta sai do lote só enquanto anima. Com o quintal inteiro plantado, as 288 plantas custam 1 lote, e a cena vai de 743 para 169 chamadas de desenho. O que sobra por tile é o selo de "pronto".

As casas em que nada está animando são atualizadas no máximo duas vezes por segundo, em vez de todo quadro.

O que continua pesado é a geometria: cada pé de milho tem cerca de 3.000 triângulos, então 288 pés são perto de 860 mil triângulos, mais a sombra. O lote não muda isso. Reduzir os modelos para 1.500 triângulos continua pendente (ver `assets/MANIFESTO.md`).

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

Com a Fase 2 e os 18 modelos novos do Tripo (2026-12-04), o `index.pck` passou de 8,5 MB para 12,1 MB (11,9 MB com gzip), o que leva o total com gzip para perto de 22 MB. Medido no contêiner com `--export-pack`; o número do build inteiro é o que o CI imprime.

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
