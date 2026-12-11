# Performance

## Web e celulares fracos (2026-12-11)

O jogo estava quase injogável na Web. O que foi achado, em ordem de peso, e o que mudou:

| Causa | O que mudou |
| --- | --- |
| No celular o navegador entrega a tela na resolução cheia do aparelho (um aparelho de 412 x 915 pontos vira 1.081 x 2.401 pixels, medido no export Web), e o 3D era desenhado nela inteira, com suavização 4x e sombra de 4.096 px. | `game/world/qualidade.gd`: três níveis (baixa, média, alta) que limitam os pixels do 3D, a suavização e a sombra. A interface continua na resolução cheia. |
| Não havia ajuste por aparelho. | O nível inicial sai da placa de vídeo, dos núcleos e da memória. Depois a resolução do 3D desce quando o jogo fica abaixo de 45 quadros por segundo e sobe quando sobra folga; se nem no mínimo anda, o nível desce e fica guardado no aparelho. |
| Na abertura o jogo montava um palco 3D para fotografar cada fase de cada cultura e cada construção: cerca de 27 s de trabalho extra, com leitura da tela a cada foto e todos os modelos na memória de vídeo. | As 50 fotos vêm prontas em `assets/ui/fotos/` (`tools/gerar_fotos.gd`). Memória de vídeo na partida nova: de 158 MB para 114 MB no nível alto e 91 MB no baixo. |
| No celular, na Web, o jogo perguntava a altura do teclado a cada quadro e o motor escrevia dois avisos no console do navegador por quadro. | `ui/ajuste_do_teclado.gd` não pergunta na Web. |
| Cada canteiro maduro tinha um selo próprio: uma chamada de desenho e um `_process` por selo. | `game/world/selos_de_colheita.gd`: um MultiMesh por cultura, balanço no shader. Com 140 canteiros prontos, de 447 para 340 chamadas. |
| Cada pé tinha um emissor de partículas parado (1.386 numa fazenda de 140 canteiros). | O emissor só é criado quando a planta solta partículas. |
| O chão calcula 8 ruídos por pixel da tela inteira (32 senos). | Nos níveis baixo e médio o ruído vem de uma textura (`shaders/solo_e_grama_leve.gdshader`, `tools/gerar_ruido.py`). O nível alto continua igual. |

### Níveis de qualidade

| Nível | Pixels do 3D | Suavização | Sombra | Chão |
| --- | --- | --- | --- | --- |
| Baixa | até 0,64 milhão (1.066 x 600) | desligada | 1.024 px, borda dura | ruído em textura |
| Média | até 1,3 milhão (1.520 x 855) | 2x | 2.048 px, suave | ruído em textura |
| Alta | até 3,8 milhões (2.560 x 1.440) | 4x | 4.096 px, suave | ruído calculado (como era) |

Em qualquer nível a resolução dinâmica pode descer até 60% do limite do nível. Em Opções, "Qualidade" troca o nível (o padrão é Automática) e "Mostrar desempenho" liga um painel com quadros por segundo, nível, resolução do 3D, chamadas de desenho, triângulos e a placa de vídeo. Na Web, `?qualidade=baixa` (media, alta) e `?desempenho=1` no endereço valem para a visita.

### Trocar os modelos por imagens de longe

Foi avaliado e não entrou. O motor já troca cada malha por versões simplificadas conforme ela encolhe na tela (LOD automático, gerado na importação), e as plantas e o cenário já são desenhados em lote. Com 1.372 plantas, a cena tem 439 mil triângulos na câmera padrão e 127 mil no afastamento máximo: de longe a geometria já não é o que pesa. Nos níveis baixo e médio a troca acontece mais cedo (`mesh_lod_threshold`).

### Medições (contêiner, sem placa de vídeo)

`xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 -s tests/medir_desempenho.gd` mede três fazendas e desliga uma coisa de cada vez. Os quadros por segundo daqui só servem para comparar uma medição com outra.

| Cena, a 1.280 x 720 | Antes | Depois, alta | Depois, baixa |
| --- | --- | --- | --- |
| Partida nova | 159 chamadas, 105 mil triângulos, 158 MB | 157, 102 mil, 114 MB | 157, 85 mil, 91 MB |
| Quintal cheio, 32 canteiros | 210, 165 mil, 259 MB | 190, 161 mil, 240 MB | 190, 134 mil, 217 MB |
| Quintais vizinhos cheios, 140 canteiros | 447, 442 mil, 260 MB | 340, 439 mil, 241 MB | 340, 309 mil, 218 MB |
| Quadros por segundo por software, partida nova | 10,3 | 10,5 | 20,3 |

A lógica do jogo (sem desenho) custa 0,65 ms por quadro na partida nova e 4,1 ms com 1.372 plantas, no contêiner.

**Falta medir em aparelho de verdade.** O ganho no celular vem principalmente de desenhar menos pixels, e isso o contêiner não mostra. Para medir: abrir a prévia no aparelho com `?desempenho=1` e anotar a linha do painel.

### O que ainda pode ser feito

- Sombra: metade dos triângulos e um terço das chamadas de desenho são da passada de sombra. No nível baixo, as plantas poderiam deixar de projetar sombra (muda o visual; precisa de aprovação).
- Interface: 92 chamadas de desenho. Dá para reduzir com atlas dos ícones.
- O véu desfocado dos cartões copia a tela inteira a cada quadro enquanto o cartão está aberto.
- Shaders são compilados na primeira vez que aparecem (tranco). Dá para aquecê-los na tela de abertura.
- Modelos com 3.000 triângulos: reduzir para 1.500 continua pendente (`assets/MANIFESTO.md`).

### Fazenda grande cheia de plantas maduras (2026-12-11)

Relato do Vitor: na fazenda do Tailan, com trigo pronto em todos os canteiros,
o jogo ficava lento em dois notebooks e melhorava depois de colher. Duas causas:

1. **O trigo quase não simplificava de longe.** A versão simplificada que o
   motor cria sozinho parava em 1.902 dos 2.996 triângulos por pé (o milho
   maduro desce a 197). São 16 pés por canteiro, desenhados duas vezes (cena e
   sombra). O mesmo valia para arroz, batata, cenoura jovem, tomate jovem e
   outras. Agora `tools/modelos/malhas_de_longe.gd` roda na importação de cada
   GLB de cultura (`import_script/path` no .import) e acrescenta versões por
   grade até cerca de 50 triângulos, na malha e na malha da sombra. De perto
   nada muda. Com 2.240 pés de trigo maduro na câmera padrão, no desenho por
   software do contêiner: de 0,2 para 1,6 quadro por segundo.
2. **Todos os canteiros acordavam no mesmo quadro.** Canteiros plantados juntos
   eram conferidos juntos a cada meio segundo (9.152 chamadas num quadro só no
   mapa inteiro). Agora cada canteiro parado dorme até perto da própria troca
   de fase (no máximo 4 s, com folga sorteada) e a fila de ordens é lida uma
   vez por conferida. Pior quadro da lógica da cena: de 24 ms para 8 ms.

Depois da revisão pelo Codex (GPT-6.2-Astra), no mesmo dia:

- **Sombra das plantas só de perto.** `CampoDePlantas.definir_sombra` desliga a
  sombra dos lotes quando a câmera passa do alcance do nível
  (`sombra_das_plantas` em `Qualidade.NIVEIS`: 28, 45 e 55 m), com folga de 10%.
- **Versões leves entrando mais cedo** (`ERRO_POR_CUBINHO` 0,2) e uma grade a
  mais (0,5, cerca de 15 triângulos por pé). A troca dos pés por uma peça por
  canteiro foi medida e não feita: a 166 m ou mais as plantas são só 20% do
  quadro; o peso estava na câmera padrão (80% do quadro a 65 m).
- **Save abre sem animar cada pé** (`CropPlant.plantar_ja_crescida`), o sorteio
  do sono só antecipa, "Colher tudo" refaz a interface uma vez só e o toque só
  projeta os selos perto do ponteiro.

Mesma vista (2.240 pés de trigo maduro, câmera padrão a 65 m, nível alto,
1280x720, desenho por software):

| Estado | Tempo de quadro | Quadros por segundo |
|---|---|---|
| Antes | 4.237 ms | 0,2 |
| Malhas leves de longe | 610 ms | 1,6 |
| Sem sombra das plantas de longe | 541 ms | 1,8 |
| Versões leves entrando mais cedo | 250 ms | 4,0 |

No mapa inteiro (9.152 pés, câmera a 130 m) o quadro ficou em 306 ms; antes a
medição não terminava em dez minutos. No nível baixo a vista de 2.240 pés dá
86 ms.

Segunda rodada das sugestões (pedido do Vitor, mesmo dia):

- **Blocos de 8 m** (`CampoDePlantas.LADO_DO_BLOCO`): o motor escolhe uma
  versão da malha por bloco, pelo canto mais perto da câmera. Na câmera padrão
  deu igual; de perto, 7% menos tempo de quadro (1.422 para 1.318 ms).
- **Plantas de longe sem vento**: `planta_toon_longe.gdshader` (o mesmo corpo,
  em `planta_toon.gdshaderinc`, com `SEM_VENTO`). Entra além de
  `vento_das_plantas` (35, 50 e 60 m). No desenho por software não mudou o
  tempo; vale pelo vértice mais barato em GPU fraca.
- **Uma peça por canteiro bem de longe**: além de `pecas_de_longe` (110, 140 e
  170 m) os lotes somem e cada quadrado de 2 m com plantas vira um bloco da cor
  média da planta (`cor_de_longe`, gravada na importação), todos num MultiMesh
  só (`shaders/canteiro_de_longe.gdshader`). A 166 m, com 2.240 pés: de 10,6
  para 14,9 quadros por segundo.
- O script de importação deixa como está a malha de formato que ele não conhece.

Correção do mesmo dia (o Vitor viu o morango perder forma e textura a meio
zoom):

- As versões por grade juntavam vértices de **ilhas de textura** diferentes, e
  o triângulo pintava o que há entre elas no desenho da textura (o morango
  virava uma mancha marrom). Agora o vértice só se junta com os da mesma ilha.
- Cada versão entra pelo **tamanho da planta na tela** (`GRADES`: de 48 pontos
  para a mais fina a 7 para a mais grossa, no nível alto), e os limiares de
  versão dos níveis baixo e médio caíram para 2,0 e 1,25. O `ERRO_POR_CUBINHO`
  saiu.
- Custo: 2.240 pés de trigo na câmera padrão, nível alto, foram de 250 para
  562 ms (antes de tudo eram 4.237 ms). A meio zoom o detalhe é o cheio de novo.
- O painel de desempenho ganhou uma linha com a distância da câmera, o zoom e
  o estado das plantas (sombra, vento, peças de longe).
- Lição: conferir por foto mais de uma cultura e mais de um zoom antes de
  mexer nessas versões (`medir_desempenho.gd -- --cultura=X --foto=...` tira
  padrão, meio caminho e perto).

Correção da noite (o Vitor viu o jogo borrado e serrilhado no Mac e no
Windows com escala de 150%):

- Os limites de pixels foram pensados para celular e valiam também no
  computador. Numa tela Retina a fazenda pesada levava a resolução dinâmica ao
  mínimo, o nível descia sozinho até o baixo (640 mil pixels, sem suavização) e
  isso ficava guardado para sempre: o 3D chegava a 20% da resolução.
- Agora, no computador: limites próprios (`PIXELS_NO_COMPUTADOR`), o 3D nunca
  abaixo de 75% da resolução cheia nem de um ponto por ponto lógico da tela
  (`Qualidade.escala_para`), sempre com suavização, e o nível não desce
  sozinho. A medição guardada antiga é ignorada (`medido_2`).
- No celular os limites subiram um pouco (900 mil, 1,6 e 3,8 milhões de
  pixels; mínimos de 70%, 75% e 80%).

Atenção ao medir: o contador de triângulos do motor conta a malha de um lote
uma vez só, não uma vez por planta. Em fazenda cheia ele engana para baixo;
vale o tempo de quadro.

## Medições antigas (2026-12-03)

### Ambiente da medição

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
