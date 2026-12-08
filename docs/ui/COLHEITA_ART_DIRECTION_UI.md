# COLHEITA — Art Direction & UI Design System

> **Direção oficial:** Modern Organic — Soft Matte & Gold Accents  
> **Versão:** 2.0 — substitui integralmente o handoff anterior de Organic Glassmorphism  
> **Status:** referência visual aprovada; especificação de implementação proposta, sujeita à validação na engine  
> **Stack:** Godot 4, Blender  
> **Idioma:** pt-BR  
> **Canvas de referência:** 1920 × 1080 (16:9, landscape)

## 0. Golden Visual Reference

![Golden Visual Reference — Feirinha, painel creme opaco, verde-floresta e dourado](COLHEITA_GOLDEN_REFERENCE.png)

A referência oficial é a **segunda opção do conjunto moderno**, confirmada pelo responsável do projeto: fazenda iluminada pelo sol, estabelecimento de feira no mundo 3D, cabeçalho verde-floresta com acabamento dourado, painel de compra creme opaco, dois cards de produtos e toolbar inferior creme com ferramenta Plantar selecionada em verde e dourado.

O arquivo `COLHEITA_GOLDEN_REFERENCE.png` deve permanecer ao lado deste Markdown ou ser referenciado pelo caminho equivalente no repositório. A imagem aprovada é a autoridade para composição, materiais, hierarquia e linguagem visual. Este documento é a autoridade para a parametrização e as extensões de implementação, até revisão formal.

**Importante:** a referência é uma imagem conceitual rasterizada, não um arquivo de design editável. Não é possível recuperar dela os valores exatos dos materiais, fontes, curvas, shaders ou iluminação. Os tokens abaixo são valores propostos, com algumas cores conferidas visualmente e por amostragem de pixels; não devem ser confundidos com parâmetros originais. Os elementos de interação não visíveis na imagem foram especificados como extensões propostas.

## 1. Missão e princípios

Construir uma interface proprietária para a Colheita que seja moderna, acolhedora, premium, legível e consistente com os modelos 3D existentes. A UI deve ter materialidade e profundidade sem parecer infantil, inflada, excessivamente decorada ou semelhante a um dashboard administrativo.

| Pilar | Aplicação |
| --- | --- |
| Modern Organic | Formas suaves, paleta natural, composição organizada e geometria controlada. |
| Soft Matte | Superfícies opacas creme e verde, acabamento acetinado, gradientes de baixa amplitude. |
| Subtle Skeuomorphism | Relevos discretos, chanfros, highlights e sombras que sugerem material físico. |
| Gold Accents | Dourado localizado em molduras de destaque, seleção, moeda e preço. |
| Soft 3D | Ícones renderizados a partir de objetos 3D com materiais plausíveis e silhuetas claras. |
| World First | O cenário permanece protagonista; a UI não deve ocupar área desnecessária nem exigir remodelagem do mundo. |

### 1.1. Regras não negociáveis

- Painéis principais, cards e toolbar são **opacos**. Não usar glassmorphism, transparência de fundo como material, backdrop blur, refração ou shaders de leitura da tela para estilizar a UI.
- Usar creme quente como superfície dominante, verde-floresta para cabeçalhos e ações, dourado para ênfase e marrom-cacau para texto em superfícies claras.
- Utilizar relevo sutil e luz coerente, com destaque superior e sombra inferior; evitar aparência de plástico inflado.
- Não utilizar costuras, bordados, tecidos, papel, pergaminho, molduras ornamentais ou placas de madeira como material padrão de UI.
- O toldo e a madeira da referência pertencem ao estabelecimento no **mundo 3D**, não ao sistema genérico de janelas.
- Não copiar a estética visual de jogos rurais existentes. Usar os assets aprovados da Colheita como base.
- Não substituir a UI por uma imagem achatada com textos e controles embutidos. Cada elemento precisa ser funcional, localizado, responsivo e reutilizável.

## 2. Leitura da referência visual

A referência aprovada possui as seguintes relações observáveis:

| Região | Aparência observada |
| --- | --- |
| HUD superior esquerdo | Medalhão hexagonal verde com moldura dourada, barra XP verde-lima, contadores escuros opacos em formato cápsula. |
| Feirinha | Cabeçalho verde separado do painel, moldura dourada chanfrada, dois rebites laterais, título creme. |
| Painel de compra | Bloco creme acetinado, borda clara fina, cantos arredondados moderados, sombra inferior. |
| Cards | Creme mais claro que o painel, milho e cenoura renderizados em 3D, nome marrom, preço em cápsula dourada. |
| CTA | Botão verde-floresta em formato cápsula, borda metálica dourada, highlight superior, sombra inferior. |
| Toolbar | Seis botões creme com ícones 3D; estado Plantar verde com contorno dourado e badge vermelho. |
| Cenário | Fazenda visível, cores vivas, luz quente, assets estilizados, personagem chibi e banca física. |

A referência não exibe botão de fechamento, tooltip, navegação de catálogo, seleção de item explícita, menu de configurações ou estados de erro. Esses elementos devem ser adicionados somente conforme necessidade funcional, utilizando as extensões deste documento.

## 3. Paleta cromática e design tokens

A paleta é definida em sRGB. Todas as superfícies de UI abaixo possuem alpha 1.0 por padrão. Sombras, overlays auxiliares e efeitos de animação podem utilizar alpha; isso não torna o material de fundo translúcido.

### 3.1. Tokens de superfície e texto

| Token | HEX | Uso |
| --- | --- | --- |
| `surface.cream` | `#E4C59C` | Painéis principais. |
| `surface.cream.top` | `#EED2B5` | Região iluminada do painel. |
| `surface.cream.bottom` | `#E0C098` | Região inferior do painel. |
| `surface.card` | `#F1DBB9` | Cards de item e botões neutros. |
| `surface.card.bottom` | `#E8D1B2` | Gradiente inferior dos cards. |
| `surface.shadow` | `#B99B73` | Sombra de contato em creme. |
| `surface.highlight` | `#FFF2D9` | Borda e highlight superior. |
| `surface.forest` | `#304B36` | Cabeçalhos e ferramentas selecionadas. |
| `surface.forest.deep` | `#243D2A` | Bases e sombras verdes. |
| `surface.hud` | `#313B1F` | Contadores escuros opacos. |
| `text.on_light` | `#492B14` | Texto principal sobre creme e preço dourado. |
| `text.on_dark` | `#FFF6E7` | Texto sobre verde e HUD escuro. |
| `text.secondary.light` | `#6D5036` | Texto auxiliar sobre creme. |
| `text.secondary.dark` | `#E4D8BF` | Texto auxiliar sobre verde. |

### 3.2. Tokens de interação, moedas e estados

| Token | HEX | Uso |
| --- | --- | --- |
| `action.primary.top` | `#579440` | Topo do CTA verde. |
| `action.primary.mid` | `#326B32` | Centro do CTA. |
| `action.primary.bottom` | `#234929` | Base do CTA. |
| `action.selected.fill` | `#39563A` | Ferramenta selecionada. |
| `action.selected.rim` | `#FFE5A0` | Contorno dourado claro do estado ativo. |
| `xp.fill` | `#88D82F` | Barra de experiência. |
| `xp.track` | `#283521` | Trilho da barra. |
| `metal.gold` | `#D6A344` | Borda metálica principal. |
| `metal.gold.highlight` | `#FFE5A0` | Reflexo metálico superior. |
| `metal.gold.shadow` | `#A6752C` | Faixa inferior de relevo. |
| `price.top` | `#F7CB70` | Topo da cápsula de preço. |
| `price.bottom` | `#EDB64D` | Base da cápsula de preço. |
| `currency.gold` | `#F6C344` | Moeda comum. |
| `currency.gem` | `#20CDBD` | Gema premium. |
| `semantic.danger` | `#E83A35` | Erros, notificações urgentes e ação destrutiva. |
| `semantic.success` | `#326B32` | Confirmação positiva. |
| `semantic.warning` | `#D29B35` | Avisos. |
| `semantic.info` | `#397D87` | Informação contextual. |
| `focus.light` | `#FFE5A0` | Foco sobre superfície escura. |
| `focus.dark` | `#355D37` | Foco sobre superfície clara. |

Não utilizar verde-lima como fundo generalizado de ações; sua função principal é XP e pequenos sinais de progresso. Não usar dourado em todas as bordas: a moldura metálica é reservada aos elementos de maior importância. O dourado das cápsulas de preço é uma superfície acetinada, distinta da moldura metálica.

Distribuição sugerida, considerando apenas a UI: 60% superfícies creme, 25% verdes e escuros, 10% dourados e 5% cores semânticas ou de moeda. Trata-se de uma heurística, não de uma regra de cálculo de pixels.

### 3.3. Tipografia

**Família proposta: Nunito**, com pesos 500, 600, 700 e 800. Alternativa, caso a comparação visual mostre melhor aderência: Rubik. Não há metadados tipográficos no render; a escolha é uma aproximação.

- Preferir Nunito Bold 700 e ExtraBold 800 para controles e títulos.
- Usar caixa normal, espaçamento natural, alinhamento claro e números tabulares quando suportados.
- Não usar contornos pretos grossos. Uma sombra de texto muito discreta é admissível sobre verde escuro.
- Garantir caracteres pt-BR (incluindo acentos, cedilha e pontuação), números e sinais monetários.
- Manter a licença da fonte no repositório; não depender de fontes instaladas no sistema operacional.
- Referência para obtenção: https://fonts.google.com/specimen/Nunito

| Papel | Tamanho lógico 1080p | Peso | Cor |
| --- | ---: | ---: | --- |
| Window title | 54–58 px | 800 | `text.on_dark` |
| Section title | 36 px | 800 | conforme superfície |
| Primary CTA | 46–50 px | 800 | `text.on_dark` |
| Item title | 32–35 px | 800 | `text.on_light` |
| Price | 38–42 px | 800 | `text.on_light` |
| Currency counter | 36–40 px | 800 | `text.on_dark` |
| Level badge | 34–36 px | 800 | `text.on_dark` |
| Tool label | 30–32 px | 800 | conforme estado |
| Body | 24 px | 500/600 | conforme superfície |
| Caption | 20 px | 600 | cor secundária |
| Notification badge | 30–32 px | 800 | `text.on_dark` |

A escala é uma estimativa inicial da referência. Validar métricas reais da fonte (altura, largura, baseline) e ajustar com comparação lado a lado, não somente pelo tamanho nominal.

## 4. Sistema de materiais

### 4.1. Soft Matte Cream — painel, cards e controles neutros

- Fundo opaco. Gradiente vertical sutil: painel `#EED2B5` → `#E0C098`; card `#F1DBB9` → `#E8D1B2`.
- Borda clara `#FFF2D9`, 2 px na resolução lógica.
- Highlight superior e lateral superior esquerda, estreito e controlado.
- Sombra inferior quente, sem preto puro: `#49351E` com alpha aproximado de 0,18–0,25.
- Acabamento liso, fosco a acetinado. Sem trama têxtil, grãos de papel ou reflexos especulares dominantes.
- Painel deve ser ligeiramente mais escuro que os cards, criando hierarquia de profundidade.

### 4.2. Forest Satin — cabeçalhos e HUD

- Fundo opaco verde escuro. Cabeçalho: `#3E5038` → `#243D2A`; HUD: `#394425` → `#29321E`.
- Texto creme/ivory, com sombra discreta quando necessária.
- Moldura metálica fina de cor dourada. O cabeçalho da Feirinha possui acabamento mais elaborado que os contadores.
- Os dois rebites laterais do cabeçalho da referência são detalhes visuais específicos dessa janela; não são obrigatórios em todas as telas.

### 4.3. Gold Bevel — acabamento metálico

A moldura deve sugerir latão polido ou dourado envelhecido leve, sem ornamentos e sem emissividade permanente.

Gradiente vertical sugerido para o anel externo:

| Posição | Cor |
| ---: | --- |
| 0% | `#FFF2C3` |
| 25% | `#E7C47A` |
| 55% | `#D6A344` |
| 80% | `#A6752C` |
| 100% | `#F3D18C` |

Espessura típica de 3–5 px; no CTA e no cabeçalho pode atingir 5–7 px considerando todas as camadas. Usar uma borda interna mais escura e um pequeno highlight superior. Abaixo do anel, usar sombra de contato curta para separar o elemento do painel.

### 4.4. Primary Green — CTA

- Formato cápsula (raio igual à metade da altura).
- Gradiente opaco: `#579440` (topo) → `#326B32` (meio) → `#234929` (base).
- Moldura `Gold Bevel` com highlight superior.
- Texto em ivory, ExtraBold, centralizado.
- Sombra de 5–7 px de deslocamento vertical, blur visual de 12–16 px e alpha de 0,25–0,30 como ponto inicial.
- Não substituir por esmeralda saturada, vidro, neon ou verde-lima.

### 4.5. Selected Tool — ferramenta ativa

Fundo verde-floresta opaco, texto ivory e moldura dourada mais brilhante que os controles neutros. Admitir halo dourado muito localizado de 4–8 px, com alpha baixo; não usar glow verde nem bloom global. A seleção precisa ser reconhecível pela mudança de superfície, pelo contorno e pelo estado semântico, não apenas pela cor.

### 4.6. Price Pill — preço

Cápsula dourada acetinada com gradiente `#F7CB70` → `#EDB64D`, borda superior clara e sombra inferior curta. Ícone de moeda e valor marrom. A cápsula é um indicador de preço; não deve parecer um segundo CTA se não for interativa.

### 4.7. Métricas de acabamento

| Componente | Raio lógico | Borda | Sombra visual (offset y / blur / alpha) |
| --- | ---: | ---: | --- |
| Painel principal | 44 px | 2–3 px clara | 8 / 22 / 0,20 |
| Card | 30 px | 2 px clara | 4 / 9 / 0,22 |
| Toolbar button | 30–34 px | 2 px clara | 6 / 12 / 0,22 |
| Selected tool | 30–34 px | 4–6 px dourada | 6 / 12 / 0,24 |
| Header plaque | 50% da altura | 5–7 px dourada | 5 / 10 / 0,25 |
| CTA | 50% da altura | 5–7 px dourada | 6 / 14 / 0,28 |
| Price pill | 50% da altura | 1–2 px clara | 3 / 6 / 0,18 |
| HUD capsule | 50% da altura | 2–3 px dourada | 3 / 8 / 0,18 |

Os valores de blur desta tabela se referem **somente à sombra do componente**, não ao fundo da cena.

## 5. Composição e layout

### 5.1. Sistema espacial

Adotar escala de espaçamento de 4 px: `4, 8, 12, 16, 24, 32, 48, 64`. Padding deve ser consistente entre elementos equivalentes. Utilizar anchors e containers; coordenadas abaixo são alvos para comparação visual, não posições absolutas a hardcodar em gameplay.

A imagem aprovada tem 1672 × 941 px. Os retângulos abaixo são aproximações normalizadas da sua composição, convertidas para o canvas lógico 1920 × 1080. O painel principal é mais compacto que no handoff anterior.

| Componente | x / y aproximado (1080p) | L × A aproximada |
| --- | --- | --- |
| HUD completo | 42 / 12 | 860 × 94 |
| Medalhão de nível | 42 / 12 | 114 × 94 |
| XP track | 140 / 32 | 260 × 56 |
| Contador moedas | 422 / 25 | 260 × 66 |
| Contador gemas | 702 / 25 | 200 × 66 |
| Header da Feirinha | 740 / 134 | 495 × 100 |
| Painel de compra | 698 / 304 | 570 × 472 |
| Card de milho | 732 / 337 | 245 × 298 |
| Card de cenoura | 993 / 337 | 245 × 298 |
| CTA Comprar | 760 / 650 | 455 × 100 |
| Toolbar completa | 395 / 845 | 1190 × 200 |
| Ferramenta individual | — | 188 × 188–196 |
| Badge de notificação | sobre o canto superior direito | 50–54 × 50–54 |

Valores recomendados para reconstrução: painel com padding de 32 px; gap de cards de 16 px; toolbar com gap de 8–12 px; margem inferior da toolbar de 36–40 px. A Feirinha fica levemente abaixo do centro vertical, com o cabeçalho destacado acima. A toolbar pode ser centralizada em relação ao viewport; pequenos desvios da imagem são permitidos para acomodar a safe area.

### 5.2. HUD

Ordem: nível, XP, moedas de ouro, gemas turquesa. O medalhão hexagonal sobrepõe visualmente o início do trilho XP, mas não deve bloquear a barra. A estrela do handoff anterior foi descartada.

- Medalhão hexagonal de pontas suavizadas, fundo verde-floresta e contorno dourado. Texto `Nv 6` em ivory.
- Barra horizontal com trilho escuro rebaixado e preenchimento verde-lima arredondado, sem gradiente neon. O progresso deve representar `xp_current / xp_required`, limitado visualmente a 0–100%.
- Contadores com cápsulas escuras e borda dourada, ícone à esquerda, valor alinhado de forma estável.
- Valores dinâmicos e formatação pt-BR, por exemplo `94.275` e `12`. Não hardcodar os valores conceituais. Suportar crescimento de dígitos sem colisão, com abreviação somente se houver especificação de UX e acesso ao valor completo.
- Se houver botões de compra de moeda, seguir o mesmo tema; o símbolo `+` não aparece na referência e não deve ser adicionado só por decoração.

### 5.3. Feirinha — vertical slice

Preservar a composição de título separado, painel creme e dois cards lado a lado na referência. O título `Feirinha` fica em uma placa verde opaca com moldura dourada e rebites laterais. A imagem inclui uma banca real no mundo atrás da janela. Não transformar a banca em skin genérica de interface nem tornar sua presença obrigatória para abrir a loja em outros contextos.

Conteúdo do painel: ícone 3D do produto, nome e cápsula de preço; ação primária `Comprar`. Exemplos conceituais: `Milho` (5 moedas) e `Cenoura` (25 moedas). A implementação deve utilizar o catálogo, preços e disponibilidade reais do jogo.

Os cards têm o mesmo tamanho, iconografia de escala perceptual equivalente, baseline de texto alinhada e preços alinhados. A seleção (não mostrada explicitamente no render) deve utilizar uma borda dourada escura ou verde-floresta com sinal claro de estado; não mudar a altura do card. Estado indisponível: dessaturar ícone, preservar contraste do texto e comunicar o motivo. CTA desabilitado quando a ação não for válida conforme as regras de negócio.

Em um modal real, fornecer mecanismo acessível de fechamento (por exemplo, botão X discreto e tecla Escape/ação Voltar). O render não mostra fechamento, portanto sua posição e desenho são extensões propostas; evitar alterar a silhueta do cabeçalho. Para catálogos maiores, preservar a estrutura e usar scroll interno ou paginação. Não comprimir indiscriminadamente os cards.

A referência mantém o cenário visível e iluminado. Não escurecer por padrão nem desfocar a fazenda. Um scrim neutro de baixa opacidade (0–12%) pode ser adotado se testes demonstrarem necessidade de contraste ou hierarquia modal. Bloquear input no mundo durante o modal quando o fluxo exigir; o bloqueio não depende de um overlay escuro.

### 5.4. Toolbar de ferramentas

| Ordem | Label | Ícone |
| ---: | --- | --- |
| 1 | Andar | Par de botas de trabalho marrons. |
| 2 | Terra | Pá de metal com cabo de madeira. |
| 3 | Plantar | Broto verde emergindo de pequeno monte de terra. |
| 4 | Colher | Foice de metal com cabo de madeira. |
| 5 | Mover | Setas verdes 3D em quatro direções. |
| 6 | Excluir | Lixeira metálica cinza com tampa. |

Botões creme opacos, com ícone acima e label abaixo, cantos arredondados e sombra inferior. A ferramenta ativa troca para fundo verde-floresta, label creme e borda dourada luminosa. Na referência, `Plantar` tem um badge vermelho `2`, que deve ficar no canto superior direito e não encobrir o ícone ou texto. Badge é opcional e vinculado a um estado real do jogo; seu significado e valor não devem ser inventados.

Somente uma ferramenta mutuamente exclusiva pode permanecer selecionada. A ferramenta Excluir deve ter confirmação ou mecanismo de reversão quando previsto pelas regras de gameplay; não colorir todo o botão vermelho permanentemente. A toolbar permanece ancorada em baixo e não deve competir com a área de plantio.

## 6. Iconografia e pipeline de arte

A linguagem é **stylized semi-realistic 3D**. A UI pode ter ícones mais refinados que a malha de gameplay, mas não deve criar duas identidades visuais incompatíveis.

### 6.1. Diretrizes

- Priorizar os modelos existentes da Colheita para milho, cenoura e outros itens. Renderizar vistas específicas para a UI com enquadramento e iluminação padronizados.
- Materiais PBR simplificados: metal reconhecível, couro nas botas, madeira nos cabos, solo e vegetação com cores naturais e detalhes controlados.
- Não usar emoji, clipart, glyph genérico ou linha fina como substituto dos ícones principais. Símbolos utilitários simples (X, chevron, check) podem ser vetoriais.
- Manter silhueta clara em tamanho reduzido, orientação coerente e espaço negativo uniforme. Não compensar um ícone pouco legível adicionando brilho excessivo.
- Os ícones não devem conter texto, preço, badge, moldura de UI ou fundo incorporados.

### 6.2. Preset Blender proposto

| Parâmetro | Valor inicial |
| --- | --- |
| Câmera | Ortográfica, vista 3/4; azimute ~35–45°, elevação ~20–35°. |
| Key light | Área ampla, superior esquerda, suave, neutra a levemente quente. |
| Fill | Difusa e mais fraca, lado oposto. |
| Rim | Opcional, discreta, sem halo. |
| Roughness orgânica | 0,45–0,75. |
| Roughness metálica | 0,20–0,45, ajustada por material. |
| Ambient occlusion | Moderada, especialmente em interseções. |
| Fundo | Transparente, sem cenário. |
| Master | 1024 × 1024 px, com padding seguro de ~8–12%. |
| Exportação | PNG RGBA 128/256/512 px conforme uso; sRGB; WebP lossless opcional após teste. |

Usar um arquivo Blender de referência contendo câmera e iluminação padronizadas. Escolher uma transformação de cor consistente para todos os ícones, comparar render exportado com Godot e corrigir divergências de gamma/alpha. Não assar sombra de fundo que forme retângulo visível; se necessário, sombra de contato deve respeitar o alpha ou ser desenhada separadamente pela UI.

### 6.3. Assets iniciais

| Asset ID sugerido | Conteúdo |
| --- | --- |
| `currency_gold` | Moeda dourada circular em relevo. |
| `currency_gem` | Gema turquesa facetada. |
| `level_medallion` | Medalhão hexagonal verde e dourado, sem texto. |
| `tool_walk` | Botas. |
| `tool_soil` | Pá. |
| `tool_plant` | Broto e terra. |
| `tool_harvest` | Foice. |
| `tool_move` | Setas verdes 3D. |
| `tool_delete` | Lixeira metálica. |
| `crop_corn` | Espiga de milho. |
| `crop_carrot` | Cenoura com folhas. |

Badges, molduras, painéis, trilhos e preços são componentes de UI e não precisam ser modelados como ícones 3D completos. Para assets estáticos, preferir renders pré-calculados, evitando SubViewport por item em tempo real.

## 7. Estados, microinterações e acessibilidade

A aparência deve ser estável; animações complementam o material sem alterar a composição dos elementos adjacentes.

| Estado | Comportamento proposto |
| --- | --- |
| Normal | Material, sombra e highlight padrão. |
| Hover (mouse) | Elevação ou highlight ligeiramente maior; escala até 1,02 em 120 ms. |
| Pressed | Escala 0,96–0,98, sombra encurtada; 80 ms. |
| Release | Retorno suave a 1,0; 140–160 ms. |
| Selected | Fundo verde, contorno dourado; 150–180 ms. |
| Focused | Contorno contrastante, independente da seleção; não confiar apenas em glow. |
| Disabled | Superfície e ícone dessaturados, sem halo; texto legível e sem interação. |
| Loading | Spinner ou progresso localizado; preservar dimensões do controle e bloquear duplicação da ação. |

| Evento | Animação | Duração inicial |
| --- | --- | ---: |
| Abrir janela | Opacidade 0→1 e escala 0,96→1 | 220 ms |
| Fechar janela | Opacidade 1→0 e escala 1→0,98 | 160 ms |
| Trocar ferramenta | Transição de material e contorno | 150 ms |
| XP recebido | Preenchimento progressivo da barra | 400 ms |
| Receber moeda/gema | Contador incremental, pequena partícula opcional | 450–500 ms |
| Badge atualizado | Pulso 1→1,15→1 | 250 ms |
| Compra confirmada | Realce curto do item/feedback de sucesso | 300 ms |
| Erro | Feedback textual; deslocamento curto opcional | 180 ms |
| Level up | Realce dourado e partículas moderadas | 700–900 ms |

Curvas iniciais: ease-out cubic para entradas e release, ease-in quad para saídas, ease-in-out sine para pulsos suaves. Evitar bounce exagerado, brilhos repetitivos e animações contínuas em controles inativos. Usar um pivot central e animar um filho visual em vez de redimensionar containers.

Feedback sonoro opcional: cliques secos e suaves, seleção de ferramenta, confirmação de compra, moedas e evolução; respeitar volume e mute. Sem sons longos em ações repetidas.

### 7.1. Legibilidade e interação

- Validar contraste de texto normal de pelo menos 4,5:1 e de texto grande/controles gráficos essenciais de pelo menos 3:1, como metas de acessibilidade. Medir contra a superfície efetivamente renderizada, inclusive gradientes.
- Texto marrom sobre creme e ivory sobre verde devem ser combinações dominantes. Ajustar valores se falharem nos testes; evitar texto branco sobre cápsula de preço dourada.
- Usar texto/ícone/contorno juntamente com cor para indicar sucesso, erro e seleção.
- Fornecer foco visível e ordem lógica de navegação para teclado ou controle quando suportados.
- Alvos de toque equivalentes a pelo menos 48 dp na plataforma móvel, considerando escala real, não apenas pixels lógicos. Não depender de hover para revelar funções críticas.
- Suportar redução de movimento; preservar feedback de estado mesmo sem animações ou partículas.
- Mensagens de erro e indisponibilidade precisam ser compreensíveis; não depender só de uma mudança de cor.

## 8. Direção artística do mundo e integração com a UI

Os screenshots existentes mostram personagem chibi com chapéu amarelo, plantações densas, solo em linhas, celeiro, poço e vegetação estilizada de cores vivas. Preservar esses assets e sua identidade; a meta da UI é elevar a apresentação sem exigir substituição da arte existente.

| Aspecto | Direção |
| --- | --- |
| Personagem | Chibi estilizado, proporções atuais, materiais semirrealistas. |
| Vegetação | Formas orgânicas legíveis, cores naturais estilizadas, densidade coerente com gameplay. |
| Construções | Low-poly detalhado, madeira e pedra reconhecíveis no mundo. |
| Iluminação | Quente e natural na cena de referência, com sombras suaves e ambient occlusion moderada. |
| Terreno | Tiles legíveis, variação orgânica de cor e solo coerente com plantio. |
| Pós-processamento | Moderado; não esconder os detalhes ou exagerar bloom/saturação. |
| UI | Iluminação visual própria, independente da exposição e do horário do mundo. |

A golden hour é uma direção para a apresentação de referência, não uma exigência de horário fixo no gameplay. Validar UI em horários e condições diferentes. O render conceitual tem maior riqueza ambiental que os screenshots do jogo; não é evidência de que todos esses detalhes já existam no projeto.

### 8.1. Indicadores contextuais sobre plantações (extensão proposta)

Os screenshots atuais mostram muitos círculos acima de plantações. Para preservar a legibilidade em fazendas grandes, propor:

- Indicador compacto com fundo creme opaco, borda verde e ícone da cultura ou check de colheita; evitar vidro.
- Na câmera próxima, mostrar informação contextual quando necessário; na intermediária, apenas estado; na distante, agrupar ou reduzir indicadores conforme testes de UX.
- Ao selecionar Colher, realçar plantações prontas; ao selecionar tile, usar contorno de contraste com solo e vegetação.
- Manter a interação com os tiles e distinguir indicadores informativos de controles interativos.
- Validar com fazendas de alta densidade. Essa alteração não está na golden reference e requer aprovação funcional antes de mudar o comportamento existente.

## 9. Arquitetura de implementação em Godot

### 9.1. Componentização

Inspecionar o projeto antes de criar arquivos. Adaptar a proposta à arquitetura atual, evitando sistema paralelo. Centralizar tokens e Theme, utilizar cenas reutilizáveis, containers, sinais e bindings de estado. Manter UI desacoplada de regras econômicas, persistência, plantio, inventário e progressão.

Estrutura sugerida (nomes adaptáveis):

```text
res://ui/
  design_system/
    colheita_theme.tres
    design_tokens.gd
    motion_tokens.gd
    palette.tres
  materials/
    soft_matte.gdshader
    gold_bevel.gdshader
    primary_green.gdshader
  components/
    matte_panel/
    header_plaque/
    cream_card/
    primary_button/
    secondary_button/
    tool_button/
    price_pill/
    currency_counter/
    level_medallion/
    xp_progress/
    notification_badge/
    close_button/
    item_card/
    tooltip/
    world_indicator/
  screens/
    hud/
    shop/
    inventory/
    settings/
    neighbors/
    achievements/
  assets/
    fonts/
    icons/
    currencies/
    surfaces/
  showcase/
    ui_component_showcase.tscn
  tests/
    visual/
    interaction/
```

### 9.2. Estratégia de materiais

Utilizar Theme e StyleBoxFlat para superfícies simples, cores, bordas, raios, margens e sombras. Usar StyleBoxTexture com 9-slice ou shaders CanvasItem locais onde for necessário reproduzir gradiente, bevel metálico, inner highlight ou acabamento que StyleBoxFlat não representa adequadamente.

**Não implementar screen-texture blur, refração, backdrop sampling ou dependência de BackBufferCopy como parte do tema oficial.** Esta é uma diferença arquitetural importante em relação ao handoff anterior. O custo e a complexidade do novo tema devem ser locais ao componente.

Estratégias aceitáveis:

- **9-slice:** criar textura de material em alta resolução, preservar cantos e bordas, estender somente áreas apropriadas. Separar texto, ícones e estados funcionais. Usar variantes reaproveitáveis e testar diferentes dimensões.
- **Shader procedural local:** utilizar coordenadas UV locais e dimensões do componente, bordas arredondadas, gradiente e máscara para bevel. Garantir antialiasing e estabilidade visual no scaling. Aplicar somente à superfície, não aos filhos.
- **Híbrida:** StyleBox para layout/tema e 9-slice ou shader para acabamentos premium de CTA, cabeçalho e selecionado.

Escolher a estratégia que reproduza melhor a referência com menor custo e maior facilidade de manutenção após protótipo. Não há necessidade de shader complexo para todos os botões. Usar clipping apenas onde necessário: badges e sombras podem ultrapassar limites do fundo sem ultrapassar a safe area.

### 9.3. Contratos e comportamento

| Componente | Entradas/estado sugerido | Saídas |
| --- | --- | --- |
| CurrencyCounter | tipo, valor, formatação | evento de ação somente se interativo |
| LevelMedallion / XP | nível, XP atual, XP requerido | apresentação, sem alterar progressão |
| ToolButton | tool_id, label, icon, enabled, selected, badge | tool_requested(tool_id) |
| ItemCard | item_id, nome, ícone, preço, moeda, disponível, selected | item_selected(item_id) |
| Shop | view model do catálogo, seleção, estado de transação | purchase_requested, close_requested |
| PrimaryButton | label, enabled, loading, icon opcional | pressed |
| WorldIndicator | entity_id, estado, relevância/zoom | interação opcional conforme regra |

Os nomes e assinaturas são exemplos, não contratos existentes verificados. Reutilizar o domínio atual. A UI nunca deve alterar saldo, inventário ou estado de plantio de forma independente do fluxo autorizado. Prevenir compra duplicada, preservar estados reais durante loading e refletir resultado de erro/sucesso do domínio.

Usar CanvasLayer/Control para HUD, modais e toolbar. Organizar a ordem de desenho para que modal, badges e tooltips tenham prioridade apropriada. Configurar input e foco para que painéis não encaminhem cliques indevidamente ao mundo. Indicadores informativos devem ignorar input quando não interativos.

## 10. Responsividade e performance

### 10.1. Layout adaptativo

Canvas lógico de referência 1920 × 1080. Escolher configuração de stretch adequada ao projeto e testar aspecto, densidade e safe areas; não impor configuração global sem medir impacto no mundo 3D.

| Cenário | Comportamento esperado |
| --- | --- |
| Desktop 16:9 | Proporções da golden reference. |
| Desktop 1280 × 720 / 1366 × 768 | Escala proporcional, fonte legível e ausência de colisões. |
| 2560 × 1440 / 3840 × 2160 | Escalonamento nítido; sem pixelização de ícones ou bevel. |
| Ultrawide 21:9 | HUD ancorado, toolbar central, modal com largura limitada; não esticar cards. |
| Tablet 4:3 | Reorganizar espaços e limitar altura do modal; preservar área interativa. |
| Mobile landscape | Respeitar safe areas, alvos de toque e altura disponível; catálogo com scroll. |

Mobile portrait exige composição própria se for suportado. Não está especificado na referência; tratá-lo como escopo separado. Breakpoints e medidas físicas devem ser validados no hardware real.

### 10.2. Performance

- Preferir texturas reutilizadas, 9-slice, shaders locais simples e ícones pré-renderizados.
- Evitar SubViewports continuamente ativos para cada ícone, efeitos de pós-processamento de tela e animações em componentes invisíveis.
- Atualizar somente controles cujo estado mudou. Evitar reconstruir HUD inteiro a cada alteração de saldo ou XP.
- Medir draw calls, memória de textura, tempo de CPU/GPU e custo de indicadores em fazendas densas. Comparar cena com UI ligada/desligada em condições iguais.
- Avaliar pooling de indicadores contextuais se profiling indicar necessidade.
- Perfil High: bevel completo e sombras suaves. Medium: sombras e highlights simplificados. Low: manter fundo opaco, cores, bordas e legibilidade, reduzindo efeitos e animações. Nenhum perfil utiliza glassmorphism.
- Meta inicial proposta: 60 FPS (16,67 ms/frame) em hardware-alvo a definir. Não declarar meta atingida sem medições nem assumir que o hardware de desenvolvimento representa todos os usuários.

## 11. Handoff de execução

### 11.1. Ordem de implementação

1. **Auditoria:** inventariar telas, temas, shaders, assets, fluxos de input, resoluções e regras de domínio atuais. Identificar e remover dependências de estilos antigos apenas quando seguro.
2. **Tokens e materiais:** implementar paleta, tipografia, espaçamentos, Soft Matte Cream, Forest Satin, Gold Bevel e Primary Green; comparar componentes isolados com a imagem.
3. **Component Showcase:** criar cena interna que demonstre superfícies, textos, todos os estados de botão, preços, badges, contadores e variações de tamanho. Aprovar antes da migração global.
4. **Vertical slice:** implementar HUD, toolbar e Feirinha em execução no cenário real, com os assets existentes e dados reais ou fixtures explícitas de teste. Comparar com a golden reference.
5. **Pipeline 3D:** padronizar renders Blender, substituir placeholders e validar consistência no inventário e gameplay.
6. **Expansão:** migrar inventário, vizinhos, conquistas, configurações, missões e demais janelas conforme o escopo atual. Usar os mesmos componentes; não criar skins arbitrárias por tela.
7. **Motion, input e acessibilidade:** estados completos, foco, toque, feedback e opção de reduzir movimento.
8. **QA e profiling:** screenshots comparáveis, testes funcionais, tamanhos alternativos, desempenho e registro de divergências.

### 11.2. Colaboração entre agentes

| Responsabilidade | Entrega |
| --- | --- |
| Design System Architect | Tokens, Theme, API dos componentes, padronização e integração. |
| UI Engineer | Cenas Godot, HUD, Feirinha, toolbar, input e responsividade. |
| Technical Artist | Materiais, bevel, iconografia Blender, exportação e refinamento visual. |
| QA / Visual Reviewer | Evidências de comparação, testes de interação, contraste, regressões e profiling. |

Definir contratos e ownership de arquivos antes de paralelizar. Não permitir que agentes inventem paletas, materiais ou componentes alternativos sem registrar e aprovar a mudança. O agente de QA deve revisar o jogo em execução, não apenas mockups ou imagens geradas.

### 11.3. Extensão do tema para outras telas

- Inventário: painel creme, grid de cards claros, títulos verde-floresta e ações principais verdes.
- Conquistas e recompensas: medalhões e dourado em pontos específicos; não transformar toda a tela em metal.
- Configurações: creme e verde com controles simples, sem obrigar iconografia 3D para todos os toggles.
- Vizinhos e presentes: cards reutilizáveis e CTAs semânticos; manter consistência com o sistema de moedas.
- Confirmações e alertas: painel creme, texto legível, ícone contextual e ações semânticas; destrutivo pode utilizar vermelho escuro com texto de alto contraste.
- Tooltips: fundo creme ou verde escuro opaco, contorno discreto, conteúdo compacto.

Estas aplicações são extensões propostas, pois a referência aprovada mostra somente Feirinha, HUD e toolbar.

## 12. Validação visual e Definition of Done

### 12.1. Método de comparação

Criar uma fixture reproduzível de 1920 × 1080 com `Nv 6`, `94.275`, `12`, Milho 5, Cenoura 25 e Plantar selecionado com badge 2. Usar esses dados apenas na fixture visual; gameplay mantém dados reais. Capturar screenshot com câmera e composição de cenário comparáveis, quando possível.

Comparar recortes da UI separadamente da arte do mundo. Revisar materiais, tipografia, alinhamento, proporção, cores e profundidade. Não exigir igualdade pixel a pixel do cenário gerado por IA; o alvo é a interface implementada. Usar screenshot de implementação aprovado como baseline de regressão futura, com tolerâncias calibradas para resolução e renderização.

Critérios propostos para a primeira revisão: dimensões e posições dos componentes principais dentro de ~5% dos alvos normalizados quando o viewport e conteúdo forem iguais; hierarquia tipográfica e materiais coerentes; nenhuma colisão, truncamento indevido ou alteração de funcionalidade. A tolerância de 5% é uma meta de revisão, não uma medição já realizada.

### 12.2. Checklist de aceite

- [ ] Golden reference correta incluída e identificada no repositório.
- [ ] Nenhum painel principal, card, HUD ou toolbar utiliza material de glassmorphism ou blur de fundo.
- [ ] Modal creme opaco; cards creme claro; cabeçalho verde e dourado; CTA verde-floresta; preço dourado.
- [ ] Medalhão hexagonal verde/dourado; XP verde-lima; contadores escuros e legíveis.
- [ ] Toolbar de seis ferramentas em ordem correta, com estado Plantar verde/dourado e badge quando aplicável.
- [ ] Ícones 3D finais consistentes com os assets existentes, sem emojis ou placeholders.
- [ ] Títulos, labels, moeda e números em pt-BR; nenhum texto assado em imagens de UI.
- [ ] Tokens centralizados e componentes reutilizáveis; sem skins paralelas desnecessárias.
- [ ] Estados normal, hover, pressed, selected, focus e disabled implementados conforme aplicabilidade.
- [ ] Layout testado nas resoluções acordadas, sem clipping indevido e com áreas de toque adequadas.
- [ ] Contraste medido em superfícies reais; feedback não depende apenas de cor.
- [ ] Domínio de compra, saldo, XP e ferramentas preservado; nenhuma ação duplicada ou input indevido no mundo.
- [ ] Performance medida no hardware-alvo; diferenças entre perfis documentadas.
- [ ] Showcase e Feirinha aprovados antes de expandir a migração.
- [ ] Divergências da referência registradas e aprovadas explicitamente.

### 12.3. Matriz de revisão sugerida

Pontuar cada dimensão de 0 a 10 e calcular a soma ponderada para obter um resultado de 0 a 100.

| Critério | Peso |
| --- | ---: |
| Fidelidade visual à referência correta | 25% |
| Consistência do design system | 20% |
| Qualidade da iconografia 3D | 15% |
| Legibilidade e acessibilidade | 10% |
| Integração com o cenário | 10% |
| Microinterações e estados | 10% |
| Performance e responsividade | 10% |

Meta proposta: 90/100. O score não substitui critérios bloqueantes; glassmorphism, regressão funcional, falha de contraste crítico ou assets temporários impedem aprovação mesmo que a nota seja alta.

## 13. Entregáveis técnicos

- Tema global Godot e arquivo central de design tokens.
- Biblioteca de componentes reutilizáveis, materiais e texturas 9-slice/shaders locais aplicáveis.
- Cena `UIComponentShowcase` com variações e estados.
- HUD, Feirinha e toolbar integrados ao jogo.
- Arquivos Blender e renders finais da iconografia produzida.
- Sistema de motion e feedback de interação.
- Screenshots de comparação com a golden reference e baselines de regressão.
- Evidências de testes de UI, gameplay, acessibilidade, resolução e performance.
- Este documento e a imagem de referência versionados, com registro de decisões e divergências.

## 14. Decisões, limites e pontos a validar

**Confirmado pelo responsável:** a referência é a imagem com painel creme opaco, sem glassmorphism. A direção anterior com painéis translúcidos e glow verde é descartada.

**Proposto neste handoff:** nome do tema, Nunito, valores HEX, dimensões normalizadas, gradientes, raios, parâmetros de renderização, motion, estados adicionais, estrutura de pastas, contratos de componentes, metas de acessibilidade/performance e extensões para outras telas. São pontos iniciais de implementação, não propriedades originais recuperadas do render.

**Ainda não verificado:** código-fonte do jogo, versão específica do Godot 4, renderizador, arquitetura de UI existente, assets Blender originais, hardware-alvo, plataformas e orientação móvel definitivas, regras de seleção/compra e significado dos badges. Nenhum teste na engine ou profiling foi executado neste handoff. Os agentes devem inspecionar e adaptar sem alterar regras de negócio silenciosamente.

**Regra final:** o design deve preservar a leitura material do creme opaco, o verde-floresta, o dourado seletivo, o relevo controlado e os ícones 3D. Não confundir modernidade com transparência, nem sofisticação com excesso de decoração. A Colheita deve continuar reconhecível como um mundo rural 3D acolhedor, com uma interface própria e premium.
