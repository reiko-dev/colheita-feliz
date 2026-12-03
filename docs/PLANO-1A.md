# Plano da Fase 1A: o quintal

Situação conferida no código em 2026-12-03, depois do commit da Fase 1A. A referência é o "Prompt 1A" de `cozy-farm-prompt-por-fase-v2.md`, com os 16 critérios de aceitação.

## Regras do Vitor que mudam o texto do prompt

- Não existe lote pronto. Cada tile é colocado pelo jogador na casa que ele quiser, dentro da área jogável. Por isso "a partida começa com 4 tiles" deixa de valer, e "preparar o solo" é o ato de colocar o tile.
- Tiles no nível do chão e conectados entre si.
- As seis culturas já estão no jogo (o prompt pedia só o milho).
- Execuções em sequência no Godot. Uma entrega por vez.

## Critérios de aceitação: onde estamos

| # | Critério | Situação | O que falta |
| --- | --- | --- | --- |
| 1 | Partida nova com 4 tiles e 4 sementes de milho | Pronto | Coberto em `tests/cena_quintal.gd`: sem tile, 4 sementes de milho e 4 tiles grátis |
| 2 | Preparar tile tem animação e não tem custo | Pronto | Colocar muitos tiles seguidos funciona sem espera (testado na cena) |
| 3 | Plantar sem reabrir menus | Pronto | |
| 4 | Três fases visíveis, amadurece no tempo configurado | Pronto | Só o milho tem um modelo por fase; as outras cinco usam o modelo maduro menor (ver "Modelos") |
| 5 | Indicador de planta pronta | Pronto | Selo com a foto da cultura e brilho |
| 6 | Personagem anda até o tile; fila com cancelamento | Pronto | Fila, desvio da plantação e cancelar tocando de novo na casa, testados na cena. Personagem com modelo e animações do Tripo; as ferramentas ainda são feitas por código |
| 7 | Colher: recompensa aparece e produto entra no depósito | Pronto | Popup com ícone, quantidade e XP, produto voando até o depósito e depósito com capacidade |
| 8 | "Colher tudo" colhe só as maduras | Pronto | Testado na cena: enfileira só os 4 maduros |
| 9 | Depósito cheio avisa e não perde produto | Pronto | Colheita que não cabe é recusada inteira; testado na cena |
| 10 | Vender atualiza Moedinhas e histórico | Pronto | Venda por produto e em lote, com histórico na janela do Depósito |
| 11 | Comprar semente, bloqueado sem saldo | Pronto | Loja mostra nível mínimo e tranca a cultura acima do nível |
| 12 | Primeira expansão comprável, que transforma o mapa | Pronto | A área vira a união dos terrenos, a cerca segue o contorno e a placa do terreno comprado some |
| 13 | Fechar e reabrir mantém tudo | Pronto | Save local versionado; a cena reabre com o estado igual e as plantas amadurecidas |
| 14 | Sem duplicação de recompensa, com testes | Pronto | Id de operação em `core/farm.gd`; testes em `tests/run_tests.gd` e `tests/cena_quintal.gd` |
| 15 | Metas medidas em `docs/PERFORMANCE.md` | Parcial | Contagens de desenho e build Web medidos (21,7 MB com gzip). Falta fps em aparelho |
| 16 | `assets/MANIFESTO.md` com final e placeholder | Pronto | Coluna Status e seção dos itens feitos por código |

Fora dos critérios, mas pedido no prompt: XP e níveis com celebração, Gemas no HUD, dicas da primeira sessão no cenário, cenário vivo (flores, pedras, arbustos, árvores, vizinhos dessaturados), `docs/DECISOES.md` e `docs/SIMULADO.md` estão feitos. Export Web e CI também. Os textos num arquivo só e o build Android de debug também.

## Entregas, na ordem

Cada entrega termina com os testes de `tests/run_tests.gd` passando e, quando mexe em cena, com uma conferência na cena rodando.

### 1. Economia no core
- [x] XP e níveis com curva em `data/jogo.json`; XP por colheita e nível mínimo por cultura em `data/culturas.json`.
- [x] Colocar tile é livre: sem custo e sem espera. Plantar e colher também não gastam nada além da semente.
- [x] Gemas: campo no estado, sem fonte de ganho.
- [x] Depósito com capacidade. Colheita que não cabe é recusada inteira.
- [x] Toda operação econômica aceita um id de operação, é idempotente e entra no histórico de transações.
- [x] HUD do topo: nível, barra de XP, Moedinhas e Gemas.

### 2. Save local versionado
- [x] `SaveRepository` (interface) e `LocalSaveRepository` (arquivo em `user://`).
- [x] Estado completo da fazenda vai e volta de um dicionário, com número de versão e migração.
- [x] O relógio do jogo passa a ser a hora do sistema: planta amadurece com o jogo fechado.
- [x] A cena remonta tiles e plantas a partir do save e salva depois de cada operação.

### 3. Fila, colheita e recompensa
- [x] Tocar de novo num tile que está na fila cancela só aquela ordem.
- [x] "Colher tudo": enfileira só os tiles maduros, em rota curta.
- [x] Personagem desvia da plantação (caminho na grade).
- [x] Popup acima do tile com ícone, quantidade e XP; produto voa até o botão do depósito.
- [x] Aviso de depósito cheio.

### 4. Depósito, venda e loja
- [x] Janela do Depósito: capacidade, itens por produto, valor estimado, venda por produto e venda em lote.
- [x] Animação de moedas e histórico de transações visível.
- [x] Loja mostra XP e nível mínimo; cultura acima do nível aparece trancada.
- [x] Celebração curta ao subir de nível.

### 5. Primeira expansão
- [x] Terreno vizinho comprável com Moedinhas e nível mínimo, com custo vindo de uma curva não linear em `data/jogo.json`.
- [x] A área jogável passa a ser a união dos terrenos; a cerca segue o contorno.
- [x] Terrenos vizinhos visíveis, dessaturados, e que ganham cor na compra.

### 6. Primeira sessão e textos
- [x] Dicas curtas no próprio cenário (colocar terra, plantar, colher, vender) no lugar do painel "Primeiros passos".
- [x] Textos do jogo num arquivo só (`data/textos.json`, lido por `core/textos.gd`).

### 7. Personagem e cenário
- [x] Animações distintas de parado, andar, preparar solo, plantar e colher, com ferramenta na mão (modelo e animações do Tripo; ferramentas por código).
- [x] Flores, pedras, arbustos, árvores, pinheiros e tocos (modelos do Tripo) em volta do quintal.

### 8. Fechamento
- [x] Testes anti-duplicação (toque rápido, ação repetida, recarregar no meio).
- [x] `docs/PERFORMANCE.md` com as medidas.
- [x] `assets/MANIFESTO.md` com status final ou placeholder.
- [x] `docs/DECISOES.md` e `docs/SIMULADO.md`.
- [x] Export Web e Android configurados e workflow de CI. O export Web foi gerado e medido. O APK de debug do Android foi gerado no Mac do Vitor (39,9 MB) e ainda não foi instalado num aparelho.

As caixas são marcadas conforme cada entrega entra no branch. Os critérios 1 a 14 são cobertos na cena por `tests/cena_quintal.gd`.

## Segunda rodada (2026-12-03, pedidos do Vitor)

- [x] Depósito como construção: ocupa 2 x 2 casas, abre com o toque, muda de lugar com o Mover e sobe de nível com moedas (cinco níveis em `data/jogo.json`). O celeiro usa três modelos do Tripo, um por faixa de nível.
- [x] Vigor removido do jogo (decisão do Vitor).
- [x] Arrastar a semente do seletor até os tiles.
- [x] Textos num arquivo só.
- [x] APK de debug do Android.
- [ ] Modelos por fase das culturas novas.
- [ ] Personagem e cenário com modelos de verdade.

## Modelos por fase das culturas novas

Cenoura, alface, tomate, morango e abóbora têm só o modelo maduro. Broto e jovem reaproveitam esse modelo em tamanho menor, enterrado e com o fruto verde. Um modelo próprio por fase custa créditos (cerca de 1 crédito de imagem no Higgsfield e 30 no Tripo por modelo; 10 modelos dão perto de 300 créditos do Tripo, e o saldo era 170 em 2026-12-02). Isso depende do ok do Vitor e não trava os critérios de aceitação.

## Números provisórios

Todos em `data/`, escolhidos pelo Claude e ainda não confirmados pelo Vitor: ver a seção "Números provisórios" de `docs/DECISOES.md`.

## Pendências

- Ferramentas do personagem com modelo próprio e animação de enxada melhor (o clipe do Tripo não serviu).
- Desvios dos modelos de fase: morango e abóbora jovens já mostram o fruto colorido, o tomate jovem tem fruto grande e o broto da alface lembra couve.
- Medir fps em aparelho.
- Instalar o APK de debug num aparelho e gerar o de release (precisa de uma keystore de release).
- Reduzir as chamadas de desenho das plantas (ver `docs/PERFORMANCE.md`).
- Renomear a cena principal (`game/testes/teste_inicio.tscn`).
