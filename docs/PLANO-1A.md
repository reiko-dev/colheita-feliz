# Plano da Fase 1A: o quintal

Situação conferida no código do `main` em 2026-12-03 (depois dos PRs 1 a 4). A referência é o "Prompt 1A" de `cozy-farm-prompt-por-fase-v2.md`, com os 16 critérios de aceitação.

## Regras do Vitor que mudam o texto do prompt

- Não existe lote pronto. Cada tile é colocado pelo jogador na casa que ele quiser, dentro da área jogável. Por isso "a partida começa com 4 tiles" vira "os 4 primeiros tiles são grátis" (não gastam Vigor), e "preparar o solo" é o ato de colocar o tile.
- Tiles no nível do chão e conectados entre si.
- As seis culturas já estão no jogo (o prompt pedia só o milho).
- Execuções em sequência no Godot. Uma entrega por vez.

## Critérios de aceitação: onde estamos

| # | Critério | Situação | O que falta |
| --- | --- | --- | --- |
| 1 | Partida nova com 4 tiles e 4 sementes de milho | Parcial | 4 sementes já existem. Falta a regra dos 4 primeiros tiles grátis (depende do Vigor) |
| 2 | Preparar tile com animação; primeiro preparo sem Vigor | Parcial | Animação e poeira prontas. Falta o Vigor |
| 3 | Plantar sem reabrir menus | Pronto | |
| 4 | Três fases visíveis, amadurece no tempo configurado | Pronto | Só o milho tem um modelo por fase; as outras cinco usam o modelo maduro menor (ver "Modelos") |
| 5 | Indicador de planta pronta | Pronto | Selo com a foto da cultura e brilho |
| 6 | Personagem anda até o tile; fila com cancelamento | Parcial | Fila e marcador prontos. Falta cancelar uma ordem tocando de novo no tile (hoje só existe "Cancelar" tudo), desviar da plantação e animações distintas por ação |
| 7 | Colher: recompensa aparece e produto entra no depósito | Parcial | Colhe e guarda. Falta o popup com ícone, quantidade e XP, o produto voando até o depósito e o próprio depósito com capacidade |
| 8 | "Colher tudo" colhe só as maduras | Falta | |
| 9 | Depósito cheio avisa e não perde produto | Falta | |
| 10 | Vender atualiza Moedinhas e histórico | Parcial | Vende tudo de uma vez. Falta a janela do depósito (venda por produto e em lote), o histórico e a animação de moedas |
| 11 | Comprar semente, bloqueado sem saldo | Pronto | Falta só mostrar XP e nível mínimo na loja |
| 12 | Primeira expansão comprável, que transforma o mapa | Falta | A cerca hoje é um retângulo fixo |
| 13 | Fechar e reabrir mantém tudo | Falta | Não existe save. O relógio do jogo começa em zero a cada abertura |
| 14 | Sem duplicação de recompensa, com testes | Falta | Falta id de operação e os testes |
| 15 | Metas medidas em `docs/PERFORMANCE.md` | Falta | |
| 16 | `assets/MANIFESTO.md` com final e placeholder | Parcial | O manifesto existe, sem a coluna de status |

Fora dos critérios, mas pedido no prompt: XP e níveis com celebração, Gemas no HUD, dicas da primeira sessão no cenário, textos num arquivo só, cenário vivo (flores, pedras, arbustos, árvore, vizinhos dessaturados), export Web e Android, CI, `docs/DECISOES.md` e `docs/SIMULADO.md`.

## Entregas, na ordem

Cada entrega termina com os testes de `tests/run_tests.gd` passando e, quando mexe em cena, com uma conferência na cena rodando.

### 1. Economia no core
- [ ] XP e níveis com curva em `data/jogo.json`; XP por colheita e nível mínimo por cultura em `data/culturas.json`.
- [ ] Vigor com máximo e regeneração por timestamp. Colocar tile gasta Vigor; os 4 primeiros são grátis. Plantar e colher não gastam.
- [ ] Gemas: campo no estado, sem fonte de ganho.
- [ ] Depósito com capacidade. Colheita que não cabe é recusada inteira.
- [ ] Toda operação econômica aceita um id de operação, é idempotente e entra no histórico de transações.
- [ ] HUD do topo: nível, barra de XP, Moedinhas, Gemas e Vigor.

### 2. Save local versionado
- [ ] `SaveRepository` (interface) e `LocalSaveRepository` (arquivo em `user://`).
- [ ] Estado completo da fazenda vai e volta de um dicionário, com número de versão e migração.
- [ ] O relógio do jogo passa a ser a hora do sistema: planta amadurece com o jogo fechado.
- [ ] A cena remonta tiles e plantas a partir do save e salva depois de cada operação.

### 3. Fila, colheita e recompensa
- [ ] Tocar de novo num tile que está na fila cancela só aquela ordem.
- [ ] "Colher tudo": enfileira só os tiles maduros, em rota curta.
- [ ] Personagem desvia da plantação (caminho na grade).
- [ ] Popup acima do tile com ícone, quantidade e XP; produto voa até o botão do depósito.
- [ ] Aviso de depósito cheio.

### 4. Depósito, venda e loja
- [ ] Janela do Depósito: capacidade, itens por produto, valor estimado, venda por produto e venda em lote.
- [ ] Animação de moedas e histórico de transações visível.
- [ ] Loja mostra XP e nível mínimo; cultura acima do nível aparece trancada.
- [ ] Celebração curta ao subir de nível.

### 5. Primeira expansão
- [ ] Terreno vizinho comprável com Moedinhas, Vigor e nível mínimo, com custo vindo de uma curva não linear em `data/jogo.json`.
- [ ] A área jogável passa a ser a união dos terrenos; a cerca segue o contorno.
- [ ] Terrenos vizinhos visíveis, dessaturados, e que ganham cor na compra.

### 6. Primeira sessão e textos
- [ ] Dicas curtas no próprio cenário (colocar terra, plantar, colher, vender) no lugar do painel "Primeiros passos".
- [ ] Textos do jogo num arquivo só (`data/textos.json`).

### 7. Personagem e cenário
- [ ] Animações distintas de parado, andar, preparar solo, plantar e colher, com ferramenta na mão (personagem ainda procedural, marcado como placeholder).
- [ ] Flores, pedras, arbustos e uma árvore procedurais em volta do quintal.

### 8. Fechamento
- [ ] Testes anti-duplicação (toque rápido, ação repetida, recarregar no meio).
- [ ] `docs/PERFORMANCE.md` com as medidas.
- [ ] `assets/MANIFESTO.md` com status final ou placeholder.
- [ ] `docs/DECISOES.md` e `docs/SIMULADO.md`.
- [ ] Export Web e Android configurados e workflow de CI.

As caixas são marcadas conforme cada entrega entra no branch.

## Modelos por fase das culturas novas

Cenoura, alface, tomate, morango e abóbora têm só o modelo maduro. Broto e jovem reaproveitam esse modelo em tamanho menor, enterrado e com o fruto verde. Um modelo próprio por fase custa créditos (cerca de 1 crédito de imagem no Higgsfield e 30 no Tripo por modelo; 10 modelos dão perto de 300 créditos do Tripo, e o saldo era 170 em 2026-12-02). Isso depende do ok do Vitor e não trava os critérios de aceitação.

## Números provisórios

Todos em `data/`, escolhidos pelo Claude e ainda não confirmados pelo Vitor: ver a seção "Números provisórios" de `docs/DECISOES.md`.
