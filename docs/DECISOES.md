# Decisões técnicas da Fase 1A

Cada seção diz o que foi decidido e por quê. Os números de balanceamento estão na última seção.

## Sem lote pronto

O jogador coloca cada tile na casa que quiser, dentro da área jogável. Por isso:

- "A partida começa com 4 tiles" deixou de valer: a partida começa sem tile nenhum, e colocar terra é livre.
- "Preparar o solo" é o ato de colocar o tile.

É regra do Vitor, dono do projeto.

## As seis culturas ficam

O plano da fase pedia só o milho. Milho, cenoura, alface, tomate, morango e abóbora já estavam prontas antes da fase e continuam no jogo. Tirar cinco culturas seria trabalho a mais sem ganho.

## Testes com runner próprio

- `tests/run_tests.gd` cobre as regras puras (`core/`) e os dados (`data/`).
- `tests/cena_quintal.gd` abre a cena do quintal e roda o jogo de ponta a ponta, sem mouse.

Não usamos o GUT para o projeto não depender de addon. Os dois rodam com `godot --headless`:

```sh
godot --headless --path . -s tests/run_tests.gd
godot --headless --path . -s tests/cena_quintal.gd
```

Os dois saem com código 1 se alguma verificação falhar.

## Farm é o serviço único das operações econômicas

Moedas, sementes, colheita e XP só mudam em `core/farm.gd`. A cena só pede e mostra.

- **Consulta e aplicação.** Cada ação tem `pode_...` (só consulta) e a função que aplica. Ambas devolvem `{"ok", "motivo"}`. O motivo é uma constante `RECUSA_*`.
- **Id de operação.** As operações econômicas aceitam `id_op` (colocar terra, comprar semente, plantar, colher, vender, vender tudo, comprar terreno). A cena gera um id novo por ordem da fila.
- **Idempotência.** Se o `id_op` já foi aplicado, a função não muda nada e devolve `{"ok": true, "repetida": true}`. Recusa não grava o id, então ele continua livre. Sem id (vazio), toda chamada vale.
- **Histórico.** Cada operação aplicada entra em `historico` com id, tipo, instante e os valores. Ficam as últimas 120 transações (`LIMITE_DO_HISTORICO`).
- **Ids guardados.** Os últimos 400 ids ficam em `_operacoes` (`LIMITE_DE_OPERACOES`). Eles vão no save, então repetir uma operação depois de reabrir o jogo também não aplica de novo.
- Mover e excluir tile não têm `id_op` nem histórico. Não mexem em moedas, sementes, colheita.

## Tempo por timestamp

O relógio do jogo é a hora do sistema (`Time.get_unix_time_from_system()`). O crescimento é calculado a partir de um instante guardado (`plantado_em`), nunca de contador em memória. Por isso a planta amadurece com o jogo fechado.

Consequência conhecida: mudar o relógio do aparelho adianta o crescimento. Isso só se resolve com o servidor, na Fase 1B.

## Save

- `SaveRepository` (`core/save_repository.gd`) é só o contrato: `carregar`, `salvar`, `apagar`. A cena não sabe onde o save mora.
- `LocalSaveRepository` (`services/local_save_repository.gd`) grava em `user://save.json`. Escreve primeiro em `save.json.tmp`. Se já existe um save, ele vira `save.json.bak`, e só então o temporário assume o nome definitivo. Se o principal não abrir, vale a cópia `.bak`. No Web, `user://` fica no armazenamento do navegador.
- `SaveData` (`core/save_data.gd`) define o formato `{"versao", "salvo_em", "fazenda", "sessao"}`. `SaveData.VERSAO` hoje é 1. Para mudar o formato, suba a versão e acrescente o trecho em `SaveData._passo`: um save antigo passa por todos os passos, um de cada vez. Save de versão mais nova que a do jogo é recusado.
- Salva depois de cada operação aplicada e ao fechar a janela, sair do aplicativo ou mandá-lo para o fundo (`NOTIFICATION_WM_CLOSE_REQUEST`, `APPLICATION_PAUSED`, `WM_GO_BACK_REQUEST`, `APPLICATION_FOCUS_OUT`).
- Ao carregar, `Farm.carregar` descarta o que não existe mais nas regras (cultura ou terreno removido, casa fora da área) e usa o valor de fazenda nova para campo que falta.

## Área jogável, cerca e chão

- A área jogável é a união de terrenos, cada um um retângulo de casas. O terreno inicial é 6 x 6 em (0, 0). Os quatro terrenos à venda (leste, sul, oeste, norte) ficam em `data/jogo.json`, em `expansao.terrenos`. Um terreno só pode ser comprado se encostar num lado de um terreno que o jogador já tem.
- A cerca (`game/world/cerca.gd`) segue o contorno da união. Postes e tábuas são dois MultiMesh, então a cerca custa duas chamadas de desenho, seja qual for o tamanho. Comprar terreno só chama `montar` de novo.
- O chão (`shaders/solo_e_grama.gdshader`) lê uma máscara: canal R é a terra (onde há tile) e canal G é o terreno do jogador. Fora do canal G o chão fica sem cor e com névoa, com a divisa irregular. É assim que os terrenos à venda aparecem dessaturados e ganham cor na compra.

## Caminho do personagem

`core/caminho.gd` busca o caminho na grade, em 8 direções, sem cortar a quina de casa bloqueada. Casa com plantação bloqueia. As pontas do caminho sempre valem. Depois de achado, o caminho é encurtado: o personagem pula para o ponto mais distante que alcança em linha reta, sem pisar em casa bloqueada. `Caminho.rota_curta` ordena as casas do "Colher tudo" pela mais perto da última.

## Colheita que não cabe é recusada inteira

Se a colheita de um tile não cabe no depósito, `pode_colher` recusa com `deposito_cheio`. A planta continua madura no tile e nada se perde. Não existe colheita parcial. Capacidade 0 em `data/jogo.json` quer dizer sem limite.

## Depósito como construção

Pedido do Vitor em 2026-12-03. O depósito deixou de ser só um número e virou uma construção no quintal.

- Ocupa `tamanho` casas (2 x 2) a partir de `canto_inicial`, em `economia.deposito` de `data/jogo.json`. Nessas casas não entra tile e o personagem desvia.
- O jogador muda a construção de lugar com a ferramenta Mover: toca no celeiro e depois na casa de destino. Ela muda na hora, sem custo. Precisa de casas da área sem terra.
- Tocar no celeiro com qualquer outra ferramenta abre a janela do depósito. O botão do HUD continua abrindo também.
- Cada nível tem `capacidade` e `moedas`. Melhorar gasta as moedas do nível seguinte, é idempotente (`id_op`) e entra no histórico como `melhoria_do_deposito`.
- Save antigo, sem o depósito: ele entra no canto inicial ou, se ali tem tile, na primeira posição livre. Sem nenhuma posição livre, fica no canto inicial e os tiles debaixo dele saem.
- Sem `tamanho` na configuração, o depósito não ocupa casa nenhuma e vale a `capacidade` antiga. Os testes das regras usam isso.

O celeiro (`game/world/celeiro.gd`) usa três modelos do Tripo: o pequeno no nível 1, o médio nos níveis 2 e 3 e o grande do 4 em diante. Os maiores passam um pouco das 2 x 2 casas, para o prédio crescer a cada troca.

## Sem Vigor

O Vitor decidiu em 2026-12-03 que o jogo não tem Vigor. Colocar terra é livre e a expansão custa moedas e nível. O "Prompt 1A" original pedia Vigor, e essa parte não vale mais. Saves antigos com `vigor` e `vigor_em` continuam carregando: os campos são ignorados.

## Arrastar a semente

No seletor de sementes, apertar e arrastar leva a semente até os tiles. Ela planta em cada tile vazio por onde passa, com a mesma regra do toque, então a fila e a quantidade de sementes são respeitadas. Arrasto curto (menos de 14 px) continua valendo como toque no botão.

## Textos num arquivo só

Tudo o que o jogador lê está em `data/textos.json`, por seção. `Textos.t("secao.chave", valores)` devolve o texto e aplica os valores com `%`. Singular e plural são chaves separadas e a escolha fica no código. Nomes de cultura, de ação e de terreno continuam em `data/culturas.json` e `data/jogo.json`.

## Personagem, celeiro e cenário do Tripo

Gerados no Tripo em 2026-12-03 a partir de texto, com aprovação do Vitor. A lista está em `assets/MANIFESTO.md`.

- **Personagem** (`game/player/farmer.gd`): um modelo com esqueleto e seis clipes (parado, andar, enxada, plantar, colher, carregar). Os clipes têm de 6 a 20 s e as ações do jogo duram até 1,5 s, então cada ação toca só um trecho (`INICIO`). O clipe "enxada" não é usado, porque nele o personagem trabalha deitado no chão: preparar a terra usa um trecho do clipe de plantar, com a enxada na mão. As ferramentas continuam feitas por código, presas ao osso da mão direita.
- **Cenário** (`game/world/cenario.gd`): flores, pedras, arbustos, árvores, pinheiros e tocos, um MultiMesh por tipo. O pinheiro veio laranja do Tripo e a textura foi recolorida para verde.
- **Fases das culturas**: broto e jovem próprios para as seis culturas, em `data/culturas.json`.
- **Texturas**: importadas com no máximo 1024 px e WebP com perda (qualidade 0,8), nos `.import`. Sem isso o build Web passava de 70 MB com gzip.

## Cena principal com nome antigo

A cena principal continua em `game/testes/teste_inicio.tscn` (`run/main_scene` em `project.godot`). Renomear fica para depois, para não misturar com esta entrega.

## Números provisórios

Todos os números abaixo foram escolhidos pelo Claude e ainda não foram confirmados pelo Vitor. Mudam só em `data/`.

### `data/jogo.json`

| Grupo | Chave | Valor |
| --- | --- | --- |
| Área inicial | colunas x linhas | 6 x 6 |
| Área inicial | tamanho da casa | 2,0 m |
| Economia | Moedinhas iniciais | 40 |
| Economia | sementes iniciais | 4 de milho |
| Economia | Gemas iniciais | 0 |
| Depósito | tamanho | 2 x 2 casas, canto inicial em (4, 0) |
| Depósito | nível 1 | cabe 60, grátis |
| Depósito | nível 2 | cabe 120, custa 120 |
| Depósito | nível 3 | cabe 220, custa 320 |
| Depósito | nível 4 | cabe 360, custa 750 |
| Depósito | nível 5 | cabe 600, custa 1600 |
| Níveis | xp_base | 20 |
| Níveis | expoente | 1,5 |
| Níveis | nível máximo | 30 |
| Ações | colocar terra | 1,5 s |
| Ações | plantar | 1,0 s |
| Ações | colher | 0,8 s |
| Ações | mover | 1,2 s |
| Ações | excluir | 1,2 s |
| Personagem | velocidade | 4,5 m/s |
| Expansão | moedas_base | 150 |
| Expansão | fator_moedas | 1,8 |
| Expansão | nivel_base | 2 |
| Expansão | niveis_por_compra | 2 |
| Terrenos | leste | origem (6, 0), 3 x 6 |
| Terrenos | sul | origem (0, 6), 6 x 3 |
| Terrenos | oeste | origem (-3, 0), 3 x 6 |
| Terrenos | norte | origem (0, -3), 6 x 3 |

A ordem de compra dos terrenos não é fixa: o jogador compra o que quiser, desde que encoste na área dele. O custo depende de quantos já foram comprados, não de qual.

### `data/culturas.json`

| Cultura | Tempo | Semente | Colheita por tile | Venda (por unidade) | XP | Nível mínimo |
| --- | --- | --- | --- | --- | --- | --- |
| Milho | 15 s | 5 | 9 | 1 | 3 | 1 |
| Cenoura | 25 s | 10 | 9 | 2 | 5 | 2 |
| Alface | 20 s | 4 | 9 | 1 | 4 | 1 |
| Tomate | 40 s | 14 | 9 | 3 | 8 | 3 |
| Morango | 60 s | 24 | 9 | 5 | 12 | 4 |
| Abóbora | 90 s | 30 | 4 | 15 | 18 | 5 |

As alturas, o início de cada fase e os fatores `enterrar` e `fruto_verde` de cada fase também estão em `data/culturas.json`. Não entram aqui por serem de apresentação, não de balanceamento.

### Curva resultante

Fórmula de `Farm.xp_para_subir`: `round(xp_base * nivel ^ expoente)`.

| Subir do nível | XP necessário |
| --- | --- |
| 1 para 2 | 20 |
| 2 para 3 | 57 |
| 3 para 4 | 104 |
| 4 para 5 | 160 |
| 5 para 6 | 224 |

Fórmula de `Farm.custo_da_expansao`, com `n` terrenos já comprados: moedas `round(150 * 1,8 ^ n)`, nível `2 + 2n`.

| Expansão | Moedas | Nível mínimo |
| --- | --- | --- |
| 1ª | 150 | 2 |
| 2ª | 270 | 4 |
| 3ª | 486 | 6 |
| 4ª | 875 | 8 |

### Velocidade do personagem

A velocidade é 4,5 m/s e o quintal inicial tem 12 m de lado (6 casas de 2 m). Atravessar leva cerca de 2,7 s. A meta de 1,5 s do plano era para um quintal de 2 x 2 tiles.
