# Plano: grade fina de 0,5 m e posicionamento livre

Versão 1 · 2026-12-10 · Base: `main` em d38fe62 · Supabase real com as 19 migrações do `main`.

## 1. O que fica decidido (Vitor, 2026-12-10)

- **Unidade lógica de 0,5 m.** A casa de 2 m vira 4 × 4 unidades. O canteiro continua com 2 × 2 m (4 × 4 unidades), mas pode ficar em qualquer posição de 0,5 m em 0,5 m se toda a área estiver livre.
- **Os modelos calibrados não mudam.** O celeiro e os demais modelos 3D mantêm a escala visual e as dimensões físicas atuais. O footprint deles é o tamanho de hoje × 4. Ele só pode encolher, por objeto, se a medição do modelo permitir, e nunca crescer.
- **O ímã ajuda, mas não obriga.** Ele sugere o alinhamento, e o jogador sempre consegue soltar fora dele.
- **A faixa de grama entre canteiros é escolha do jogador.** Canteiros encostados formam solo contínuo, inclusive com alinhamento parcial das bordas.
- **O passo de encaixe é configurável por tipo de objeto.** O grid só aparece em modo de edição. Cliente e servidor validam do mesmo jeito.
- **Sobreposição no servidor é validada por retângulo.**
- **Navegação:** a resolução é decidida por benchmark, antes e depois da troca.
- **Ordem obrigatória:** versão mínima de cliente primeiro. A fila offline nunca é mal interpretada nem descartada em silêncio.
- **Produção:** só depois de validar em homologação, fazer backup, conferir a integridade e receber o ok expresso do Vitor.

## 2. O que já existe e será reaproveitado

| Peça | Onde | Muda o quê |
|---|---|---|
| Regras e ocupação | `core/farm.gd` (`_casas`, `_objetos`, `_casas_dos_objetos`, `pode_colocar_*`, `pode_mover_*`) | Coordenada passa a ser em unidades. A ocupação vira retângulos com um índice espacial. |
| Footprint e rotação | `data/construcoes.json` (`tamanho`), `Farm.tamanho_do_objeto(tipo, rot)` | Tamanhos passam a ser em unidades. Entra o campo `passo` por tipo. |
| Território, expansões, casa avulsa, preço | `retangulo_do_terreno`, `comprar_casa`, `privado.casas_compradas`, ids `casa:x:y` | **Continua em casas de 2 m.** Só a pergunta "esta unidade é minha?" converte unidade em casa. |
| Cerca do contorno | `game/world/cerca.gd` | Nada: segue a área em casas. |
| Prévia verde/vermelha, grade só na edição | `_fantasma`, `grade_de_casas.gdshader` (opacidade 0 fora das ferramentas) | A prévia ganha tamanho em unidades. A grade mostra só a vizinhança do fantasma. |
| Solo contínuo | `solo_e_grama.gdshader` + máscara com 1 texel por casa (filtro linear une vizinhos) | A máscara passa a ter 1 texel por unidade, e os sulcos ficam ancorados no canteiro. |
| Caminho do fazendeiro | `core/caminho.gd` (busca com lista aberta varrida a cada passo) | Troca pelo `AStarGrid2D`, com a resolução decidida por benchmark. |
| Protocolo e fila | `core/operacoes.gd`, `services/sincronizador.gd` (fila em `user://fila_de_operacoes.json`, lote em `aplicar_operacoes`) | Ganha a versão do protocolo e a conversão da fila antiga. |
| Save local | `core/save_data.gd` (`VERSAO := 1`, com passos de migração) | `VERSAO` 2 converte casas em unidades. |
| Servidor | RPCs PL/pgSQL que portam `farm.gd`, tabela `casas (x, y)`, `fazendas.deposito_x/y`, `objetos` jsonb, obras, ajudas | Passa a falar em unidades e mantém as assinaturas antigas só para responder "atualize o jogo". |
| Testes | `tests/*.gd`, `supabase/tests/*.sql` (rodam em Postgres local), `tests/medir_desempenho.gd` | Ganha casos compartilhados entre cliente e servidor e o benchmark de navegação. |

Os 8 componentes sugeridos no documento original **não serão criados**. Entra só um conversor (`core/grade.gd`: unidade ↔ metro ↔ casa) e um índice de ocupação dentro de `Farm`.

## 3. Pontos que exigem atenção

1. **Por que nada sai do lugar na troca de unidade.** Tudo é guardado como canto + tamanho (`Rect2i(canto, tamanho)`), sem pivô no centro. Então `novo = antigo × 4` é exato, e com footprint × 4 nenhuma sobreposição nova aparece.
2. **Fila offline: risco real.** Quando o servidor responde com erro (e não com uma recusa), o `sincronizador.gd` mantém a fila e tenta de novo (`_falhou`). Uma recusa, ao contrário, tira o lote da fila. A estratégia de compatibilidade parte disso: o cliente antigo recebe **erro**, nunca recusa, e nada se perde.
3. **Envio completo da fazenda.** A chave `completa` está ligada no Supabase real (PENDENCIAS 2.9). O save enviado pelo aparelho precisa dizer em que unidade está, senão uma fazenda em casas seria lida como unidades.
4. **Sulcos do solo.** O padrão de sulcos (`passo_sulco`) hoje segue o mundo. Com um canteiro deslocado 0,5 m, os sulcos ficariam fora de fase com as bordas dele. Na Etapa 4 a fase do sulco passa a vir do canteiro (num canal da máscara). Quando dois canteiros encostados estão desalinhados, cada um mantém seus sulcos, e a terra se funde sem borda entre eles.
5. **Ambiente de homologação.** Hoje não existe Supabase de desenvolvimento: a org Kepzen já está no limite de 2 projetos grátis, e o `x-services-acre` é de outro trabalho. Ver a decisão na seção 9.

## 4. Compatibilidade entre cliente e servidor

**Versão do protocolo da grade:** `grade = 1` significa casas (hoje) e `grade = 2` significa unidades de 0,5 m.

- **Cliente novo:**
  - Chama `aplicar_operacoes(p_operacoes, p_protocolo)`, `estado_da_fazenda(p_protocolo)`, a visita e o envio do save, todos com `p_protocolo = {"grade": 2, "versao": "<build>"}`.
  - Cada operação que entra na fila é gravada com `"grade": 2`.
  - Ao abrir, converte a fila antiga: uma operação sem `grade` é de grade 1, e as coordenadas dela (`x`, `y`, `para_x`, `para_y`) são multiplicadas por 4. A conversão é exata.
  - A fila em disco ganha cabeçalho de versão. Se faltar ou for desconhecido, a fila é **guardada à parte** (`fila_de_operacoes.grade1.json`) e o jogador vê um aviso. Ela nunca é apagada.
- **Servidor novo:**
  - Recebe operações com `grade` 1 ou 2 e normaliza para 2 antes de aplicar. Isso é uma defesa extra; o cliente novo já converte.
  - Uma operação de grade 1 vira `×4`, sem interpretação.
  - Uma operação sem `grade`, vinda pela assinatura nova, é recusada com `protocolo_invalido`, sem tocar a fazenda.
- **Cliente antigo:**
  - As assinaturas antigas (`aplicar_operacoes(jsonb)`, `estado_da_fazenda()` e as demais sem protocolo) passam a **lançar o erro `cliente_desatualizado`**.
  - Para o cliente antigo isso é uma falha de chamada: ele mantém a fila e não desenha um estado em unidades que não entende.
  - Quando o jogador recarrega a Web (ou atualiza o APK), o cliente novo converte a fila e a envia. **Nada é descartado em silêncio.**
- **Versão mínima (Etapa 0):**
  - `config_jogo` ganha `cliente.versao_minima` e `cliente.grade`. O cliente compara ao abrir e, ao receber `cliente_desatualizado`, mostra "Tem versão nova do jogo. Recarregue." (botão Recarregar na Web, link da loja no Android).
  - Esse aviso precisa estar publicado **antes** da Etapa 1, para que, no dia da troca, os clientes em uso já saibam mostrá-lo.
- **Save local:** `SaveData.VERSAO` vai a 2 e o passo 1→2 multiplica por 4 os cantos de canteiros, objetos, depósito e obras. A migração única do save para o servidor manda a `versao` junto, e o servidor recusa um save sem versão.
- **Visitas a amigos:** o cliente novo só visita através do servidor novo, então os dois lados estão sempre em unidades.

## 5. Etapas

Cada etapa é um PR próprio, com CI verde, capturas e o seu ok para mesclar. As etapas 1, 3 e 4 têm migração e passam pela seção 7.

### Etapa 0: versão mínima de cliente e aviso de atualização
- **Depende de:** nada.
- **O que entra:**
  - `cliente.versao_minima` e `cliente.grade` na configuração.
  - O tratamento de `cliente_desatualizado` e da versão mínima no `servidor_supabase.gd`/`sincronizador.gd`, com a tela de aviso.
  - O cabeçalho de versão na fila em disco.
  - O protocolo enviado junto (ainda `grade = 1`).
  - As novas assinaturas no servidor, convivendo com as antigas, sem mudar coordenada nenhuma.
- **Aceitação:**
  - O cliente com build abaixo do mínimo mostra o aviso e não perde a fila.
  - O cliente atual continua igual.
  - Os testes de sincronia cobrem: erro mantém a fila, recusa tira o lote.
- **Rollback:** republicar o build anterior. A migração é só aditiva.
- **Produção:** pode subir sozinha, como qualquer release, com o seu ok de sempre.

### Etapa 1: troca de unidade sem mudança visível
- **Depende de:** Etapa 0 publicada há alguns dias, para os testadores receberem o aviso novo.
- **Cliente:**
  - `core/grade.gd` com `UNIDADES_POR_CASA = 4` e `METROS_POR_UNIDADE = 0.5`, lidos de `data/jogo.json`.
  - `Farm` em unidades. Território continua em casas, convertido só na consulta.
  - Footprints de `data/construcoes.json` e do depósito × 4. Canteiro = 4 × 4.
  - Passo de encaixe ainda **4** para tudo, então o comportamento é idêntico ao de hoje.
  - Máscara do solo e grade seguem por casa nesta etapa.
  - Conversão da fila e save `VERSAO` 2.
- **Servidor:** migração `grade_v2` numa transação só:
  1. Cópia das tabelas afetadas para `privado.backup_grade_v1_*`.
  2. `casas.x/y`, `deposito_x/y`, os cantos em `objetos`, obras e ajudas × 4.
  3. `fazendas.versao_grade = 2`.
  4. RPCs em unidades.
  5. Assinaturas antigas passam a lançar `cliente_desatualizado`.
  6. Verificação de integridade **dentro da transação**, que aborta se falhar: mesma contagem de canteiros e objetos por fazenda, todo canto divisível por 4, nenhuma sobreposição, tudo dentro da área comprada, moedas, XP e inventários idênticos.
- **Aceitação:**
  - Todos os testes atuais passam, convertidos.
  - A captura antes/depois das cenas de quintal, celeiro, obras e fase 2 sai idêntica pixel a pixel.
  - Uma fila gravada pelo build antigo, aplicada no servidor novo, chega à mesma fazenda que chegaria no servidor antigo.
  - Uma cópia anônima das fazendas reais migra com 0 divergência.
- **Rollback:** script `grade_v2_desfazer.sql` (÷4 e as funções antigas de volta). Ele é exato enquanto nenhuma posição fora de múltiplo de 4 existir, o que é garantido até a Etapa 3. Também dá para restaurar de `privado.backup_grade_v1_*` ou do dump.

### Etapa 2: navegação e benchmark
- **Depende de:** Etapa 1. Pode correr em paralelo com o começo da Etapa 3, mas mescla antes dela.
- **Benchmark antes:** estender `tests/medir_desempenho.gd` para medir o caminho atual com fazendas sintéticas pequena, média e no maior mapa, de 20 a 50% ocupadas e com corredores estreitos. Medir p50, p95 e máximo por busca, mais o pior caso sem caminho, no desktop, no export Web (wasm) e num Android modesto.
- **Benchmark depois:** `AStarGrid2D` (nativo do Godot) a 2 m, 1 m e 0,5 m, com o mesmo cenário.
- **Regra de decisão** (proposta, você confirma ao ver os números):
  - A navegação usa a resolução mais grossa que ainda deixa passar todo corredor que o jogador consegue criar.
  - Se o jogo permitir corredores de 0,5 m (o que acontece com passo 1), a navegação precisa de 0,5 m **ou** de 1 m com folga.
  - A escolha também precisa caber em **p95 abaixo de 2 ms por busca no Web**.
  - A resolução fica em `data/jogo.json` (`navegacao.passo`), independente da grade.
- **Também entra:** o fazendeiro vai até o ponto livre mais próximo da **borda** do canteiro ou do objeto, não mais ao centro da casa. A regra do PR 30 se mantém (pelas setas a plantação não barra, construção barra).
- **Aceitação:**
  - Relatório do benchmark anexado ao PR.
  - O fazendeiro passa em corredor de 0,5 m entre canteiros, contorna, chega a canteiros em áreas compradas e nunca trava.
  - Sem queda de FPS na cena cheia.
- **Rollback:** a flag `navegacao.motor` volta ao `caminho.gd` antigo.

### Etapa 3: objetos pequenos e passo por tipo
- **Depende de:** Etapas 1 e 2.
- **O que entra:**
  - Campo `passo` por tipo em `data/construcoes.json` (padrão 1 = 0,5 m).
  - Para cada decoração e objeto, medição da base do modelo (AABB) para propor o footprint mínimo sem mudar a escala visual.
  - Tabela de footprints para você aprovar antes de aplicar. Só encolhe.
  - Servidor valida por retângulo (`privado.retangulo_livre`) e aceita o passo da configuração.
  - Mover e girar mantêm escala, nível, conteúdo e progresso da obra.
- **Flag:** `posicionamento.passo_minimo` no servidor. Com 4, o servidor só aceita múltiplos de 4.
- **Aceitação:**
  - Decoração pequena cabe em vão menor que um canteiro.
  - Rotação troca largura e profundidade.
  - Cancelar o Mover devolve tudo.
  - Casos compartilhados (seção 6) iguais no cliente e no servidor.
- **Rollback:** a flag volta para 4. Nada salvo é desfeito, e o que já foi colocado fora de múltiplo de 4 continua válido e visível.

#### Proposta de footprints (para aprovar; ainda não aplicada)

Medida com `tests/medir_pegadas.gd`: a base do modelo na escala de hoje e o menor retângulo de unidades de 0,5 m em que ele cabe com a mesma folga de hoje (90%). Só encolhe. Enquanto não for aprovada, todos os objetos ficam com o footprint de hoje × 4.

| Objeto | Hoje (unidades) | Base do modelo (m) | Proposta (unidades) |
| --- | --- | --- | --- |
| banca | 8×4 | 0.80 × 1.76 | 2×4 |
| poco | 4×4 | 1.27 × 1.27 | 3×3 |
| galinheiro | 8×8 | 2.10 × 2.50 | 5×6 |
| canteiro | 4×4 | 1.17 × 1.27 | 3×3 |
| pedra | 4×4 | 0.95 × 1.16 | 3×3 |
| arbusto | 4×4 | 1.13 × 1.12 | 3×3 |
| banco | 4×4 | 0.59 × 1.20 | 2×3 |
| toco | 4×4 | 0.75 × 0.82 | 2×2 |
| lamparina | 4×4 | 0.61 × 1.41 | 2×4 |
| espantalho | 4×4 | 1.02 × 1.73 | 3×4 |
| arvore | 4×4 | 1.66 × 1.80 | 4×4 |
| pinheiro | 4×4 | 1.58 × 1.80 | 4×4 |

A banca chama atenção: a base medida (0,80 × 1,76 m) está de lado em relação ao footprint 8×4. Vale olhar o modelo antes de encolher.

**Versão 3 (pedido do Vitor, 2026-12-10).** Tudo contado em tiles de 0,5 m, em colunas × linhas como se vê de cima (o `tamanho` de `data/construcoes.json` já é isso). Cada objeto ocupa um número inteiro de tiles e o modelo cresce ou diminui até encher esses tiles vistos de cima, sem a folga de 90%. O banco deita (giro de 1/4 de volta no modelo) para ficar 3 colunas × 2 linhas. Gerada por `tests/foto_pegadas.gd`.

| Objeto | Hoje (tiles) | Novo (tiles) | Tamanho do modelo |
| --- | --- | --- | --- |
| banca | 8 × 4 | 2 × 4 | 113% |
| poco | 4 × 4 | 3 × 3 | 118% |
| galinheiro | 8 × 8 | 4 × 5 | 95% |
| canteiro | 4 × 4 | 2 × 2 | 79% |
| pedra | 4 × 4 | 2 × 2 | 87% |
| arbusto | 4 × 4 | 2 × 2 | 89% |
| banco | 4 × 4 | 3 × 2 (deitado) | 125% |
| toco | 4 × 4 | 2 × 2 | 122% |
| lamparina | 4 × 4 | 2 × 3 | 107% |
| espantalho | 4 × 4 | 2 × 3 | 87% (em 2 × 2 cairia para 58%) |
| arvore | 4 × 4 | 4 × 4 | 111% |
| pinheiro | 4 × 4 | 4 × 4 | 111% |

Aprovados pelo Vitor: canteiro de flores 2 × 2 (79%) e banca 2 × 4 em pé. Já aplicado no cliente (`data/construcoes.json`, `enche` e `giro_do_modelo` em `ObjetoDoTerreno`); falta o servidor. Para conferir: `godot --path . --script res://tools/vitrine_decoracoes.gd` e depois `godot --path . -- --offline --save=user://vitrine_decoracoes.json`.

Para aplicar no jogo: `tamanho` novo em `data/construcoes.json` e no servidor, e dois campos por objeto, `enche` (o modelo enche os tiles, sem a folga e sem o teto de altura) e `giro_do_modelo` (só o banco).

Vermelho: o espaço de hoje. Verde: o novo, com o modelo já na escala nova.

![Tiles](fotos/pegadas-v3-1-tiles.png)

Um vão de 2 tiles entre canteiros, onde hoje nenhuma decoração cabe:

![Vão de 2 tiles](fotos/pegadas-v3-2-vao-de-2-tiles.png)

### Etapa 4: canteiro livre, ímã e solo contínuo
- **Depende de:** Etapa 3.
- **Canteiro:**
  - Passo 1 (0,5 m).
  - Toque em canteiro e plantio por **entidade** (qual canteiro contém o ponto tocado), não por casa.
- **Máscara do solo:**
  - Passa a 1 texel por unidade, com fase do sulco por canteiro.
  - Canteiros encostados se unem sem borda em qualquer alinhamento, inclusive parcial.
  - Com vão, aparece grama.
- **Ímã:**
  - Arrastando, o fantasma segue o dedo ou o mouse em passos de 0,5 m.
  - Quando a borda fica a menos de ~0,4 m de alinhar ou encostar num vizinho, ela gruda e mostra uma linha-guia.
  - Passando do limite, solta.
  - Botão "Ímã" na barra de posicionamento (lembrado em `user://opcoes.cfg`). No PC, segurar Shift desliga na hora.
- **Conforto:**
  - **Celular:** tocar cria o fantasma onde caiu o dedo. Arrastar o fantasma move. Barra flutuante com ✓, ✗, girar e setinhas de 0,5 m para ajuste fino.
  - **PC:** o fantasma segue o mouse, clique confirma, setas ajustam 0,5 m enquanto houver fantasma.
  - **Modo carimbo da Terra:** depois de confirmar, o próximo fantasma já aparece encostado ao último, para fileiras alinhadas rápidas.
  - A grade aparece só em volta do fantasma, suave.
- **Aceitação:**
  - Dá para criar a "plantação alinhada" e a "plantação personalizada" da sua imagem.
  - Canteiro aceito em qualquer deslocamento de 0,5 m.
  - O ímã nunca impede uma posição válida.
  - Solo contínuo com encostado parcial.
  - Testado no Web do PC e no Android pelo toque.
- **Rollback:** a flag `posicionamento.canteiro.passo` volta para 4 (canteiros já colocados continuam onde estão), e a máscara fina continua a desenhá-los.

### Etapa 5: itens novos
- **Depende de:** Etapa 4.
- **O que entra:** caminho (1 × 1, não bloqueia o fazendeiro), cerca interna (1 × 4, gira), árvores e arbustos (2 × 2, 3 × 3). Cada um com modelo novo, o que custa créditos do Tripo e depende do seu ok.
- **Fica para depois:** footprint irregular. A estrutura de retângulos aceita uma lista de retângulos por objeto, e é por esse caminho que ele vem.

## 6. Testes

- **Casos compartilhados cliente × servidor:** `tests/casos/posicionamento.json` com algumas centenas de casos (colocar, mover, girar, sobrepor, fora da área, atravessar dois terrenos, borda do mapa, passo por tipo). Rodam no GDScript (`Farm`) e no SQL (`supabase/tests/14_grade.sql`), e o CI falha se algum resultado divergir.
- **Propriedade:** sorteio de milhares de operações aleatórias aplicadas no `Farm` e no servidor local; as fazendas resultantes precisam ser iguais.
- **Migração:** fazendas de teste e uma cópia anônima das reais migradas e desfeitas (ida e volta idêntica).
- **Fila offline:** fila gravada pelo build atual → servidor novo; fila corrompida; cliente antigo contra servidor novo (precisa receber erro e manter a fila).
- **Cenas com fotos (xvfb):** quintal, celeiro, obras, tutorial (`cena_polimento`), amigos e visita, câmera.
- **Desempenho:** `medir_desempenho.gd` antes/depois (FPS, draw calls, memória) e o benchmark de navegação.
- **Manual:** Web no PC, Web no celular e APK Android.

## 7. Migração em produção (Etapa 1, e a 3 e a 4 só ligam flags)

1. **Homologação:** aplicar a migração num banco de homologação com a cópia anônima das fazendas reais, rodar a verificação de integridade e jogar com o cliente novo de ponta a ponta.
2. **Antes:** pedir o seu ok expresso, com data e hora combinadas. Avisar os testadores para ficarem online antes, para esvaziar as filas.
3. **Backup:** dump completo pelo Supabase CLI no seu Mac, guardado criptografado, mais as cópias em `privado.backup_grade_v1_*` dentro da própria transação.
4. **Aplicar:** a migração numa transação. Se a verificação falhar, nada muda.
5. **Publicar:** o cliente novo no R2 logo em seguida (minutos). Nesse intervalo, os clientes antigos veem "Recarregue" e mantêm a fila.
6. **Conferir:** rodar de novo as consultas de integridade, conferir `versao.json` e a fazenda de um testador.
7. **Desfazer, se preciso:** `grade_v2_desfazer.sql` mais o build anterior. É exato até a Etapa 3 ser ligada.

Volume hoje: 35 fazendas, 429 canteiros e 18 objetos, então a transação leva segundos.

## 8. Ordem e dependências

```
Etapa 0 ──► (alguns dias no ar) ──► Etapa 1 ──► Etapa 2 ──► Etapa 3 ──► Etapa 4 ──► Etapa 5
                                    │ migração │ benchmark  │ flag       │ flag
```

## 9. Decisões que ainda faltam

1. **Ambiente de homologação** (ver o cartão no thread). Recomendação: uma organização Supabase grátis nova só para dev, como já proposto em `docs/OPERACAO.md`. Ela precisa ser criada por você. A alternativa é homologar no Postgres local do contêiner, que roda os testes SQL mas não o jogo de ponta a ponta.
2. **Resolução da navegação:** depois do benchmark da Etapa 2.
3. **Tabela de footprints encolhidos:** na Etapa 3.
4. **Créditos do Tripo para os itens novos:** na Etapa 5.
