# Plano da Fase 2: progressão

A referência é o "Prompt 2" de `cozy-farm-prompt-por-fase-v2.md`: 10 culturas por nível, território em 5 estágios, construções e decorações que o jogador posiciona, missões, conquistas e meta coletiva entre amigos. Os números estão em `docs/ECONOMIA.md`, que é gerado a partir de `data/`.

## Regras do Vitor que mudam o texto do prompt

- O jogo não tem Vigor, em nenhuma fase.
- Não existe lote pronto nem posição fixa: o jogador escolhe onde fica cada tile, cada construção e cada decoração.
- Tiles no nível do chão e conectados.
- O depósito é o celeiro, que ocupa casas e sobe de nível com moedas.
- Só PT-BR.

## O que entrou

| Parte | Como ficou | Onde |
| --- | --- | --- |
| 10 culturas | Milho, alface, rabanete, cenoura, tomate, batata, morango, trigo, abóbora e arroz, liberadas do nível 1 ao 13. Tempo de 15 s a 8 h. | `data/culturas.json` |
| Níveis | `120 x n^1,8`, até o nível 40. | `data/jogo.json` (`niveis`) |
| Território | 5 estágios (6 x 6 até 24 x 24 casas). Compra casa por casa, encostada na área, ou em bloco com 15% de desconto. | `data/jogo.json` (`estagios`, `terrenos`, `casa`), `Farm.comprar_casa`, `Farm.comprar_terreno` |
| Construções | Banca de venda (+10% na venda), poço (plantio 10% adiantado) e galinheiro (produz moedas e XP para recolher). | `data/construcoes.json`, `Farm.comprar_objeto` e seguintes |
| Decorações | 9 enfeites, com limite por tipo. | `data/construcoes.json` |
| Modo de edição | O item comprado vem para a mão; o toque põe. Mover pega e põe de novo, Girar vira um quarto de volta, Guardar devolve para os guardados sem perder. | `game/testes/teste_inicio.gd`, `game/world/objeto_do_terreno.gd`, `ui/farm_hud.gd` |
| Ferramentas | Enxada reforçada, plantadeira, foice afiada (metade do tempo da ação) e botas (anda 30% mais rápido). | `data/construcoes.json` (`ferramentas`) |
| Loja | Abas Sementes, Construções, Decoração, Ferramentas e Expansões, todas comprando. | `ui/loja_feirinha.gd`, `data/loja.json` |
| Missões | 3 diárias, 3 semanais e 2 mensais, escolhidas em rodízio pelo número do período, com o nível do jogador no começo dele. | `data/missoes.json`, `core/missoes.gd`, `ui/janela_missoes.gd` |
| Conquistas | 8 conquistas com marcos. | `data/missoes.json` (`conquistas`) |
| Meta coletiva | Colheita da semana somada com a dos amigos. | tabela `contribuicoes`, função `meta_coletiva` |
| Cenário por estágio | Cada estágio tem a sua mistura de flores, arbustos, árvores e pinheiros. O mato cobre a terra que ainda não é do jogador e some quando ela é comprada. | `game/world/cenario.gd` |
| Desenho em lote | Cenário em blocos de 16 m com corte por distância; plantas paradas num MultiMesh por modelo e bloco. | `game/world/cenario.gd`, `game/crops/campo_de_plantas.gd` |

## Servidor

Migração `supabase/migrations/20261203230000_fase_2.sql`, mais a da configuração gerada por `tools/publicar_config.py`.

- `fazendas` ganhou `objetos`, `guardados`, `ferramentas`, `missoes` e `conquistas`. Tabela nova `contribuicoes` (colheita por jogador e semana).
- `config_jogo` passou a guardar também `construcoes` e `missoes`.
- Operações novas em `aplicar_operacao`: `comprar_casa`, `comprar_objeto`, `colocar_objeto`, `mover_objeto`, `guardar_objeto`, `coletar_producao`, `comprar_ferramenta`, `resgatar_missao`, `resgatar_conquista` e `resgatar_meta`.
- Função nova `meta_coletiva()`, só de leitura.
- As missões são geradas e renovadas no servidor, pelo relógio dele (o dia vira à meia-noite de Brasília). O progresso é contado pelas estatísticas da fazenda, que só o servidor muda. O resgate marca a missão dentro da mesma transação que paga o prêmio, e o livro de operações segura a repetição: não há resgate duplo.
- As regras são as de `core/farm.gd` e `core/missoes.gd`, com os mesmos motivos de recusa.

**A migração ainda não foi aplicada no projeto real do Supabase.** Depende do ok do Vitor. Até lá, o jogo publicado continua com as regras da Fase 1B.

## Critérios de aceitação

| Critério | Situação | Onde é conferido |
| --- | --- | --- |
| `docs/ECONOMIA.md` existe e um teste falha se divergir de `data/` | Feito | `tools/economia.py --conferir` (CI) e `tests/run_tests.gd` |
| 10 culturas liberadas por nível | Feito | `tests/run_tests.gd`, `tests/cena_fase2.gd` |
| Custo de expansão em curva não linear | Feito: `6 x (1 + k/20)^2,2` por casa | `tests/run_tests.gd`, `supabase/tests/06_fase_2.sql` |
| Compra por tile ou por bloco | Feito | `tests/cena_fase2.gd`, `supabase/tests/06_fase_2.sql` |
| Cada estágio muda o cenário | Feito | `tests/cena_fase2.gd` |
| MultiMesh em blocos com corte por distância | Feito para o cenário e para as plantas paradas. Ver `docs/PERFORMANCE.md` | `tests/cena_quintal.gd`, `tests/medir_desempenho.gd` |
| Banca de venda | Feito: +10% no valor da venda enquanto está no terreno | `tests/cena_fase2.gd` |
| Decorações com modo de edição (mover, girar, guardar) | Feito | `tests/cena_fase2.gd` |
| Loja com Ferramentas, Expansões e Decorações | Feito | `tests/cena_fase2.gd` |
| Missões validadas no servidor, sem resgate duplo | Feito | `supabase/tests/06_fase_2.sql` |
| Meta coletiva semanal | Feito | `supabase/tests/06_fase_2.sql`, `tests/cena_fase2.gd` |
| Jogador novo no nível 5 em cerca de 30 min | 26 min com as missões do dia e 29 min sem elas, **na simulação** de `tools/economia.py`. Ninguém jogou de verdade para medir. | `docs/ECONOMIA.md` |
| Critérios das fases anteriores continuam passando | Feito | todas as suítes abaixo |
| Build Web dentro de 40 MB com gzip | Não medido aqui (o contêiner não tem os modelos de export). O CI mede a cada PR. | `.github/workflows/ci.yml` |

## Testes

| Suíte | Verificações |
| --- | --- |
| `tests/run_tests.gd` (regras) | 1.942 |
| `tests/cena_quintal.gd` | 86 |
| `tests/sincronia.gd` | 79 |
| `tests/cena_online.gd` | 60 |
| `tests/cena_amigos.gd` | 79 |
| `tests/cena_conta.gd` | 28 |
| `tests/cena_fase2.gd` (novo) | 81 |
| `supabase/tests/rodar.sh` (servidor, num Postgres local) | 745 |

Os testes de cena usam o servidor falso de `tests/apoio/servidor_falso.gd`, que aplica as mesmas regras de `core/`. O SQL de verdade é testado à parte, num Postgres local.

## O que falta e depende do Vitor

- **Aplicar as migrações no Supabase real.** São duas (`fase_2` e `config_do_jogo`). Só acrescentam colunas e uma tabela; não apagam nada. Efeito para quem já joga: os preços, tempos e níveis passam a ser os da Fase 2.
- **Modelos finais.** As 4 culturas novas (rabanete, batata, trigo e arroz, 3 fases cada) e os 6 objetos (poço, galinheiro, banca, lamparina, banco e espantalho) são placeholders feitos por código (`tools/gerar_placeholders.py`). São 18 modelos no Tripo, cerca de 540 créditos.

## Pontos em aberto

- Os números são de simulação. O ritmo real só aparece com gente jogando.
- O galinheiro é a única construção que produz. Animais de verdade são da Fase 3.
- As Gemas continuam sem fonte e sem uso (Fase 3).
- Árvores do cenário ficam fora do retângulo do próximo estágio, para não esconder as placas. Num mapa de 24 x 24 casas com tudo comprado quase não sobra mato dentro do quadro.
