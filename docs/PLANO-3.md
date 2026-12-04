# Plano da Fase 3: competição e monetização

A referência é o "Prompt 3" de `cozy-farm-prompt-por-fase-v2.md`: Gemas, rankings, Seasons de 30 dias com passe, assinaturas e pagamentos, mais a roleta de anúncio que o Vitor pediu como forma principal de gerar receita com quem não paga.

Todos os números desta fase estão em `data/monetizacao.json` e `data/season.json` e são provisórios: foram escolhidos para a fase funcionar de ponta a ponta, não saíram de teste com jogadores.

## Regras do Vitor que valem aqui

- O jogo não tem Vigor.
- Nada de pagar para ganhar: quem paga ganha conforto e enfeite, nunca ponto.
- A roleta dá pouco e tem limite, porque vai ter gente abusando.
- Só PT-BR.
- Contas de terceiros (Stripe, AdMob, Google Play) são do Vitor. O código fica pronto, com as chaves por configuração.

## O que entrou

| Parte | Como ficou | Onde |
| --- | --- | --- |
| Gemas | Moeda premium que só o servidor mexe. Toda mudança de saldo vira uma linha no histórico de Gemas, com a origem. | tabela `gemas_movimentos`, gatilho `privado.anotar_gemas` |
| Fontes de Gemas sem pagar | Roleta, passe gratuito, fim da Season e uma chance pequena ao vender (2%, até 3 por dia, só em venda de 50 moedas ou mais). | `data/monetizacao.json` (`gemas`, `anuncios`), `data/season.json` |
| Roleta de anúncio | O jogador toca em "Assistir e girar", vê o anúncio e ganha na hora um prêmio pequeno. 1 giro grátis por dia, sem anúncio. Com anúncio: até 100 por dia e 10 por hora (janela móvel de 60 minutos), 30 s entre um e outro. O sorteio é do servidor. A tela mostra a chance de cada prêmio. | `ui/janela_roleta.gd`, `game/premium.gd`, funções `roleta`, `pedir_anuncio`, `receber_premio` |
| Roleta de Gemas | Segunda aba da mesma janela, com prêmios maiores. 1 giro grátis por dia. Os pagos custam 5, 5, 5, 7, 10, 25 e 50 Gemas; depois disso cada giro custa o dobro do anterior, até 5.000. O preço volta ao início no dia seguinte. O servidor cobra, sorteia e recusa se o preço que a tela mostrava não for mais o de agora. Dá para desligar com `roleta_gemas.ligada`. | `data/monetizacao.json` (`roleta_gemas`), operação `girar_roleta`, tabela `giros_da_roleta` |
| Rankings | Nível, Fortuna, Tiles e Season. Visão de todos ou só de amigos. Fortuna também por semana e por Season. | tabela `placares`, função `ranking`, `ui/janela_rankings.gd` |
| Season | 30 dias, com tema e cultura do tema. Abre e fecha sozinha, pelo relógio do servidor. | tabelas `seasons` e `season_jogadores`, `privado.season_atual` |
| Passe | 20 níveis, um a cada 20.000 pontos. Trilha gratuita para todos; trilha premium liberada com 150 Gemas. | `data/season.json` (`passe`), `ui/janela_season.gd` |
| Missões da Season | 5 missões longas que dão pontos. | `data/season.json` (`missoes`) |
| Fim da Season | Prêmio por faixa de posição, por participação e por passe completo. Níveis do passe não resgatados são entregues. Tudo uma vez só. | `privado.encerrar_seasons` |
| Assinaturas | Prata, Ouro e Platina, em mensal, 6 meses e anual. Bônus de celeiro, XP, colheita e velocidade das construções; recompensa diária; título. | `data/monetizacao.json` (`assinaturas`), tabela `direitos` |
| Pacotes de Gemas | Três tamanhos e uma oferta de boas-vindas de uma vez só. | `data/monetizacao.json` (`pagamentos`) |
| Pagamentos | Stripe na Web e Google Play no Android, cada um com a sua função de borda. Modo de teste identificado na tela. | `supabase/functions/`, `ui/loja_premium.gd` |
| Títulos | Vêm do passe, do fim da Season e do plano. O jogador escolhe um para aparecer nos rankings. | `jogadores.titulos`, função `definir_titulo` |

## Como a justiça é garantida

- **Pontos de Season saem de valores de tabela.** Colher dá o XP de tabela da cultura vezes 10 (mais 50% na cultura do tema). Missão resgatada dá pontos fixos. O bônus de XP e de colheita da assinatura não entra nessa conta (`privado.pontos_da_operacao`). O teste do servidor planta o mesmo milho com uma assinante Platina e com quem nunca pagou e confere que os pontos são iguais.
- **O passe premium é comprado com Gemas**, e Gemas se ganham sem pagar. Ele dá recompensas, nunca pontos.
- **O bônus de velocidade da assinatura vale só para as construções** (galinheiro), não para o crescimento das plantas. Planta mais rápida daria mais colheitas e, com elas, mais pontos.
- **O ranking de Fortuna soma só o que o servidor aplicou**: vendas e produção recolhida. O total que veio de um save do aparelho não entra. `privado.recalcular_placares` refaz tudo a partir do livro de operações, e o teste confere que dá no mesmo.
- **O cliente não escreve em placar nenhum.** A tabela `placares` nem pode ser lida direto; só pela função `ranking`.

## Como o anúncio é validado

1. O jogador toca no botão. O jogo chama `pedir_anuncio`, que confere o limite do dia e o intervalo e devolve o id do pedido.
2. O jogo mostra o anúncio do provedor, mandando o id do pedido e o id do jogador.
3. O provedor avisa o servidor, direto, que o anúncio foi até o fim (`supabase/functions/admob-ssv`). A função confere a assinatura do Google e chama `confirmar_anuncio`.
4. O jogo chama `receber_premio`. Sem a confirmação do passo 3, a resposta é "ainda não confirmado" e nada é entregue. O sorteio acontece aqui, no servidor, e o prêmio fica gravado no pedido: pedir de novo devolve o mesmo.

No modo de teste não existe provedor. O jogo mostra um aviso "ANÚNCIO DE TESTE" com contagem e ele mesmo chama `concluir_anuncio`, que o servidor só aceita com `anuncios.aceita_confirmacao_do_cliente` ligado e depois do tempo mínimo. Ver `docs/SIMULADO.md`.

O jogo nunca abre anúncio sozinho. O único caminho até `Anuncios.mostrar` é o botão da roleta, e o teste da cena confere que nem entrar no jogo nem abrir a janela pedem anúncio.

## Como o pagamento é creditado

- O preço vem do servidor (`produto_a_venda`), nunca do cliente.
- O crédito sai do aviso do canal, nunca do aparelho. Stripe: `stripe-webhook`, com a assinatura do aviso conferida. Google Play: `google-play`, que pergunta à API do Google se a compra é verdadeira e de qual jogador.
- Um aviso repetido não credita de novo (`eventos_de_pagamento`, por canal e id do aviso). Outro aviso sobre o mesmo pagamento também não (`direitos`, único por canal e referência).
- Reembolso tira as Gemas do pacote (até zerar o saldo, sem ficar negativo) ou encerra a assinatura na hora.
- Assinatura cancelada vale até o fim do período pago. Expirada ou com cobrança recusada, deixa de valer.

## Testes

| O quê | Onde | Quanto |
| --- | --- | --- |
| Regras no banco | `supabase/tests/07_fase_3.sql` | 290 verificações novas (1.035 no total) |
| Assinaturas dos avisos e tradução dos eventos | `supabase/functions/tests/funcoes.test.ts` | 9 testes |
| Bônus da assinatura no aparelho e dados de `data/` | `tests/run_tests.gd` | 111 verificações novas |
| A cena, do botão ao prêmio | `tests/cena_fase3.gd` | 79 verificações |

## Critérios de aceite

| Critério | Situação |
| --- | --- |
| 1. Pacote em modo de teste credita uma vez, mesmo com aviso repetido | Atendido no banco e na cena. Não foi exercitado contra o Stripe de verdade. |
| 2. Assinatura de teste ativa, renova, cancela e expira com os bônus certos | Atendido no banco e na cena (botões de teste na aba Assinaturas). |
| 3. Quem não paga conclui o passe gratuito e aparece no ranking com pontuação igual | Atendido no banco. No teste, a igualdade dos pontos é medida colhendo de verdade; o resto dos pontos do mês é dado direto, sem jogar 30 dias. |
| 4. Rankings batem com o histórico e não aceitam valor do cliente | Atendido no banco. |
| 5. O fim da Season entrega uma vez e preserva o progresso permanente | Atendido no banco. |
| 6. Prêmio de anúncio só com conclusão validada e dentro do limite | Atendido no banco, nas funções e na cena. A validação do AdMob foi testada com chaves geradas no teste, não com um aviso real do Google. |
| 7. Nenhum anúncio sem o jogador pedir | Atendido na cena. |
| 8. Os critérios das fases anteriores continuam passando | Todos os testes antigos passam. |

## O que não entrou

- **Anúncio de verdade.** Falta a conta do AdMob e, no Android, o plugin de anúncios no export. Na Web falta escolher o provedor. Hoje as três plataformas usam o anúncio de teste.
- **Compra de verdade no Android.** O servidor está pronto; falta o plugin de cobrança do Google Play no export e o adaptador no jogo. Sem modo de teste, o botão de compra fica apagado no Android.
- **iOS.** Sem canal de pagamento nem provedor de anúncio.
- **Animais.** Continuam fora, como na Fase 2.
- **Tarefa agendada para fechar a Season.** Não é necessária para funcionar (a Season fecha quando alguém pede o estado dela), mas `public.encerrar_seasons()` existe para um agendamento, se o Vitor quiser o fechamento na hora exata.

## Para ligar de verdade

Ver a lista "Antes de lançar" em `docs/SIMULADO.md`.
