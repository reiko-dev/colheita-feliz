# Balanceamento da economia

Este arquivo é gerado por `python3 tools/balanceamento.py` a partir de `data/`. Não edite à mão: mude os números em `data/`, rode `python3 tools/economia.py`, `python3 tools/balanceamento.py` e `python3 tools/publicar_config.py`, e confira as tabelas daqui. A lista de todos os números está em `docs/ECONOMIA.md`; aqui fica o porquê deles e o que a simulação diz.

## Resumo

Antes deste balanceamento os números tinham sido escolhidos só para cada fase funcionar. Simulando o jogo inteiro com eles, quem jogava 5 vezes por dia comprava o território todo no 2º dia e chegava ao nível 40 no 4º; quem jogava 2 vezes por dia terminava tudo em uma semana e meia. O jogo acabava antes da primeira Season.

Com os números de agora:

- O jogador engajado completa o território em 146 dias (4,9 meses) e chega ao nível 40 em 208 dias (6,9 meses).
- O jogador casual completa o território em 401 dias (13,4 meses) e chega ao nível 20 em 56 dias (8 semanas).
- Pagar não é preciso para nada: tudo o que existe no jogo se compra com Moedinhas. O pagante completa o território no dia 142, contra o dia 146 de quem joga igual sem pagar.
- A roleta de anúncio não quebra a economia: quem vê todos os anúncios que o limite deixa, todos os dias, completa o território no dia 143. O que ela dá de verdade são Gemas, em quantidade pequena.
- A roleta de Gemas tem um giro grátis por dia e giros pagos com preço que sobe a cada giro do dia. Os primeiros giros são baratos; do oitavo em diante o preço dobra a cada giro.
- Os testes de regra não dependem mais dos números de `data/`: eles rodam com uma configuração congelada (`supabase/tests/apoio/config_dos_testes.sql`).

## Como a simulação funciona

A simulação joga por sessão, durante dois anos. Em cada sessão o jogador colhe o que deixou plantado, vende, compra o que o dinheiro deixa (ferramentas, construções, celeiro e terra, nessa ordem), gira culturas curtas enquanto sobra tempo e, antes de sair, planta a cultura de maior lucro que fica pronta até a sessão seguinte. Cada canteiro custa o tempo de plantar e de colher de `data/jogo.json`, mais a caminhada e as idas ao celeiro para vender. De cada sessão, 85% do tempo vira ação na fazenda. Prêmios de sorteio entram pelo valor esperado.

| Perfil | Como joga |
| --- | --- |
| Casual | 2 sessões de 8 min por dia (manhã e noite), faz metade das missões, vê 2 anúncios por dia, nunca paga |
| Engajado | 5 sessões de 15 min por dia, faz todas as missões, vê 10 anúncios por dia, nunca paga |
| Pagante | joga como o engajado, com assinatura Ouro, passe premium todo mês, oferta de boas-vindas e 3 giros pagos por dia na roleta de Gemas |
| Baleia | joga como o engajado, com assinatura Platina, passe premium e 10 giros pagos por dia na roleta de Gemas, comprando as Gemas que faltarem |
| Maratonista de anúncio | joga como o engajado e vê todos os anúncios que o limite deixa, todo dia, sem pagar |

O que a simulação não conta: decorações (são gasto por gosto), presentes e rega de amigos (adiantam pouco), e o tempo que o jogador perde por distração. Ela também joga sempre do melhor jeito, então um jogador de verdade tende a ficar um pouco atrás dela.

## Marcos de cada perfil

Dia em que cada perfil chega a cada ponto, contando do primeiro dia de jogo.

| Marco | Casual | Engajado | Pagante | Baleia | Maratonista de anúncio |
| --- | --- | --- | --- | --- | --- |
| Nível 5 (libera Batata) | dia 2 | dia 1 | dia 1 | dia 1 | dia 1 |
| Nível 6 (libera Pequeno sítio) | dia 3 | dia 1 | dia 1 | dia 1 | dia 1 |
| Nível 8 | dia 6 | dia 2 | dia 2 | dia 2 | dia 2 |
| Nível 10 | dia 10 | dia 3 | dia 3 | dia 3 | dia 3 |
| Nível 12 (libera Abóbora, Propriedade rural) | dia 16 | dia 6 | dia 5 | dia 5 | dia 6 |
| Nível 15 (libera Arroz) | dia 27 | dia 10 | dia 9 | dia 9 | dia 10 |
| Nível 20 (libera Grande fazenda) | dia 56 | dia 22 | dia 21 | dia 20 | dia 22 |
| Nível 25 | dia 115 | dia 43 | dia 42 | dia 40 | dia 43 |
| Nível 30 | dia 224 | dia 76 | dia 73 | dia 70 | dia 76 |
| Nível 35 | dia 402 | dia 128 | dia 124 | dia 119 | dia 128 |
| Nível 40 | dia 675 | dia 208 | dia 201 | dia 192 | dia 208 |
| Quintais vizinhos completo | dia 8 | dia 3 | dia 3 | dia 3 | dia 3 |
| Pequeno sítio completo | dia 27 | dia 11 | dia 11 | dia 10 | dia 11 |
| Propriedade rural completo | dia 92 | dia 41 | dia 39 | dia 36 | dia 40 |
| Grande fazenda completo | dia 401 | dia 146 | dia 142 | dia 130 | dia 143 |

Como cada perfil está em alguns dias:

| Perfil | Dia | Nível | Casas | Celeiro | Lucro do dia | XP do dia |
| --- | --- | --- | --- | --- | --- | --- |
| Casual | 1 | 4 | 47 | 2 | 2.228 | 1.057 |
| Casual | 3 | 6 | 72 | 5 | 19.608 | 3.224 |
| Casual | 7 | 8 | 135 | 6 | 56.188 | 7.232 |
| Casual | 14 | 11 | 183 | 7 | 115.674 | 11.642 |
| Casual | 30 | 15 | 273 | 7 | 373.550 | 28.636 |
| Casual | 60 | 20 | 353 | 8 | 375.100 | 30.970 |
| Casual | 90 | 23 | 397 | 8 | 375.100 | 32.560 |
| Casual | 180 | 28 | 475 | 8 | 375.100 | 35.210 |
| Casual | 360 | 33 | 561 | 9 | 376.650 | 37.944 |
| Engajado | 1 | 6 | 94 | 4 | 44.732 | 8.948 |
| Engajado | 3 | 10 | 148 | 6 | 221.372 | 23.980 |
| Engajado | 7 | 13 | 200 | 8 | 456.114 | 47.431 |
| Engajado | 14 | 17 | 277 | 8 | 670.568 | 55.657 |
| Engajado | 30 | 22 | 366 | 8 | 876.353 | 81.296 |
| Engajado | 60 | 27 | 451 | 9 | 1.087.083 | 98.699 |
| Engajado | 90 | 31 | 507 | 9 | 1.136.808 | 105.958 |
| Engajado | 180 | 38 | 576 | 10 | 1.139.301 | 113.538 |
| Engajado | 360 | 40 | 576 | 10 | 1.139.301 | 115.658 |

O lucro do casual para de crescer perto de 243 canteiros: é o que cabe colher e replantar em uma sessão de 8 minutos, já com as quatro ferramentas. Para ele, a terra além disso é espaço para decorar. Isso vem do tempo das ações, não dos preços.

## Metas que os números perseguem

| Meta | Resultado |
| --- | --- |
| Nível 5 em cerca de 30 minutos de jogo sem parar | ver "Jogador novo até o nível 5" em `docs/ECONOMIA.md` |
| Primeiro bloco de terra na primeira sessão | custa 445 Moedinhas |
| Quintais vizinhos completos na primeira semana do engajado | dia 3 |
| Pequeno sítio completo em cerca de duas semanas do engajado | dia 11 |
| Território inteiro em 4 a 6 meses do engajado | dia 146 |
| Território inteiro em cerca de um ano do casual | dia 401 |
| O nível nunca trava a compra de terra por muito tempo | cada estágio é liberado antes de o anterior estar completo, nos dois perfis |
| Nível 40 depois do território, para sobrar objetivo | engajado: dia 208; casual: dia 675 |
| Pagar adianta pouco e nunca é preciso | pagante dia 142, baleia dia 130, engajado dia 146 |

## Culturas

O lucro por canteiro cresce com o tempo da cultura, mas menos que o tempo: nas culturas de 15 minutos para cima, dobrar o tempo rende de 50% a 60% a mais. Assim quem volta mais vezes ganha mais por dia, e quem volta poucas vezes não fica para trás por muito. A semente custa perto de metade do que a colheita rende, então uma colheita quase dobra o dinheiro posto nela.

| Cultura | Nível | Tempo | Semente | Venda do canteiro | Lucro | Lucro por hora | XP | XP por hora |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Milho | 1 | 15 s | 5 | 9 | 4 | 960 | 3 | 720 |
| Alface | 1 | 45 s | 9 | 18 | 9 | 720 | 4 | 320 |
| Rabanete | 2 | 2 min | 18 | 36 | 18 | 540 | 6 | 180 |
| Cenoura | 3 | 5 min | 36 | 72 | 36 | 432 | 9 | 108 |
| Tomate | 4 | 15 min | 60 | 135 | 75 | 300 | 13 | 52 |
| Batata | 5 | 30 min | 96 | 216 | 120 | 240 | 16 | 32 |
| Morango | 7 | 1 h | 152 | 342 | 190 | 190 | 20 | 20 |
| Trigo | 9 | 2 h | 222 | 512 | 290 | 145 | 26 | 13 |
| Abóbora | 12 | 4 h | 340 | 780 | 440 | 110 | 33 | 8 |
| Arroz | 15 | 8 h | 492 | 1152 | 660 | 82 | 42 | 5 |

Com todas as culturas liberadas, um canteiro rende por dia 1.970 Moedinhas e 153 XP para o engajado (Abóbora, Trigo, Trigo, Trigo, Arroz) e 1.320 Moedinhas e 84 XP para o casual (Arroz, Arroz). O engajado ganha 1,5 vez o que o casual ganha por canteiro, jogando 2,5 vezes mais sessões.

O XP cresce bem menos que o lucro com o tempo da cultura. O motivo é a conta do nível: o XP do dia já cresce sozinho com o número de canteiros, e se também crescesse muito com a cultura os últimos níveis sairiam em poucos dias.

As culturas longas foram espalhadas até o nível 15 para o jogador ter o que liberar por mais tempo. Depois do nível 15 só os estágios de território pedem nível.

## Níveis

XP para passar do nível n ao seguinte: `25 x n^3`. Com expoente inteiro a conta dá o mesmo número no aparelho e no servidor, sem depender de arredondamento.

| Nível | XP do último degrau | XP acumulado | Engajado | Casual |
| --- | --- | --- | --- | --- |
| 2 | 25 | 25 | dia 1 | dia 1 |
| 3 | 200 | 225 | dia 1 | dia 1 |
| 4 | 675 | 900 | dia 1 | dia 1 |
| 5 | 1.600 | 2.500 | dia 1 | dia 2 |
| 6 | 3.125 | 5.625 | dia 1 | dia 3 |
| 7 | 5.400 | 11.025 | dia 2 | dia 5 |
| 9 | 12.800 | 32.400 | dia 3 | dia 8 |
| 10 | 18.225 | 50.625 | dia 3 | dia 10 |
| 12 | 33.275 | 108.900 | dia 6 | dia 16 |
| 15 | 68.600 | 275.625 | dia 10 | dia 27 |
| 20 | 171.475 | 902.500 | dia 22 | dia 56 |
| 25 | 345.600 | 2.250.000 | dia 43 | dia 115 |
| 30 | 609.725 | 4.730.625 | dia 76 | dia 224 |
| 35 | 982.600 | 8.850.625 | dia 128 | dia 402 |
| 40 | 1.482.975 | 15.210.000 | dia 208 | dia 675 |

A curva antiga (`120 x n^1.8`) pedia 1,3 milhão de XP até o nível 40, e um engajado com a fazenda grande fazia isso em poucos dias. A nova começa mais leve (o nível 2 sai no primeiro minuto de jogo) e termina bem mais pesada.

## Moedinhas por hora e por dia, por nível

"Jogando sem parar" é o melhor que dá para tirar girando uma cultura sem sair do jogo, com os canteiros que o engajado tem ao chegar no nível e as ferramentas já liberadas. As duas últimas colunas são o lucro do dia inteiro de cada perfil no dia em que chega ao nível; como o engajado passa do nível 1 ao 6 no primeiro dia, essas linhas repetem o mesmo dia.

| Nível | Canteiros do engajado | Melhor cultura para girar | Moedinhas por hora jogando sem parar | Lucro do dia, engajado | Lucro do dia, casual |
| --- | --- | --- | --- | --- | --- |
| 1 | 32 | Alface | 11.270 | 44.732 | 2.228 |
| 2 | 32 | Rabanete | 17.280 | 44.732 | 2.228 |
| 3 | 32 | Rabanete | 17.280 | 44.732 | 2.228 |
| 4 | 88 | Cenoura | 38.016 | 44.732 | 2.228 |
| 5 | 88 | Cenoura | 38.016 | 44.732 | 7.634 |
| 6 | 88 | Cenoura | 38.016 | 44.732 | 19.608 |
| 7 | 88 | Rabanete | 38.202 | 131.329 | 39.213 |
| 9 | 118 | Cenoura | 50.976 | 221.372 | 60.771 |
| 12 | 178 | Cenoura | 76.864 | 415.953 | 124.559 |
| 15 | 226 | Cenoura | 77.161 | 532.758 | 248.122 |
| 20 | 312 | Tomate | 93.600 | 793.301 | 375.100 |
| 25 | 391 | Tomate | 117.300 | 981.043 | 375.100 |
| 30 | 468 | Tomate | 140.400 | 1.136.808 | 376.650 |
| 40 | 562 | Tomate | 161.350 | 1.139.301 | 376.650 |

## Para onde vão as Moedinhas

O território é o grande destino do dinheiro. Preço da próxima casa para quem já comprou k: `4 x (1 + k/12)^3.3`. A curva é íngreme de propósito: o lucro do dia cresce com os canteiros e com as culturas novas, e a terra precisa acompanhar para cada estágio durar mais que o anterior.

| Estágio | Nível | Casas | Primeira casa | Última casa | Soma das casas | Dias do engajado | Dias do casual |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Quintais vizinhos | 2 | 108 | 4 | 7.764 | 218.748 | 3 | 8 |
| Pequeno sítio | 6 | 112 | 7.981 | 69.292 | 3.538.388 | 8 | 19 |
| Propriedade rural | 12 | 144 | 70.287 | 342.819 | 26.311.535 | 30 | 65 |
| Grande fazenda | 20 | 176 | 345.845 | 1.220.568 | 126.945.288 | 105 | 309 |

Soma de todas as casas: 157.013.959 Moedinhas (o bloco inteiro sai 15% mais barato).

| Destino | Total | Quando pesa |
| --- | --- | --- |
| Território | 157.013.959 | do primeiro dia ao fim |
| Celeiro, do nível 2 ao 10 | 5.692.250 | cada nível custa perto de um dia de lucro da fase em que faz falta |
| Ferramentas (as 4) | 9.100 | primeiro e segundo dia |
| Construções (banca, poço e 2 galinheiros) | 22.000 | primeira semana |
| Decorações, comprando o limite de todas | 1.089.900 | quando o jogador quiser |
| Animais pagos em moedas, comprando o limite | 31.200 | depois do nível 9; os outros custam 169 Gemas no total, e o simulador não compra animais |

A banca dá 10% a mais em toda venda para sempre, por isso deixou de custar o mesmo que uma decoração. O ovo do galinheiro passou a valer 40 Moedinhas: no começo um galinheiro cheio é um bom dinheiro, e depois vira detalhe, porque o valor do ovo não cresce com o nível.

## Missões e conquistas

A recompensa de cada missão é `base + por_nivel x (nível - 1)`. Como o lucro do dia cresce bem mais rápido que o nível, a parte das missões no dinheiro do jogador cai com o tempo:

| Perfil | Dia | Nível | Moedinhas das diárias | Parte do lucro do dia | XP das diárias | Parte do XP do dia |
| --- | --- | --- | --- | --- | --- | --- |
| Casual | 1 | 4 | 735 | 33,0% | 112 | 10,6% |
| Casual | 7 | 8 | 1.635 | 2,9% | 232 | 3,2% |
| Casual | 30 | 15 | 3.210 | 0,9% | 442 | 1,5% |
| Casual | 90 | 23 | 5.010 | 1,3% | 682 | 2,1% |
| Casual | 180 | 28 | 6.135 | 1,6% | 832 | 2,4% |
| Engajado | 1 | 6 | 2.370 | 5,3% | 345 | 3,9% |
| Engajado | 7 | 13 | 5.520 | 1,2% | 765 | 1,6% |
| Engajado | 30 | 22 | 9.570 | 1,1% | 1.305 | 1,6% |
| Engajado | 90 | 31 | 13.620 | 1,2% | 1.845 | 1,7% |
| Engajado | 180 | 38 | 16.770 | 1,5% | 2.265 | 2,0% |

Por isso o peso das missões foi posto nos pontos da Season (ver abaixo), que são o que move o passe. Os alvos também sobem com o nível, para a missão continuar pedindo alguma coisa de quem tem a fazenda grande. As conquistas ganharam um último marco cada (100.000 colheitas, 1 bilhão em vendas, nível 40, 1.000 missões) e prêmios na escala nova.

## Gemas

Uma Gema custa de R$ 0,04 a R$ 0,06, conforme o pacote. As Gemas compram o passe premium (150 Gemas), giros da roleta de Gemas e os cavalos tordilho, pampa e garanhão (como na Mini Fazenda, só o cavalo marrom saía por moedas). Nada disso dá ponto de Season.

Média por mês no primeiro ano de cada perfil (negativo é gasto):

| Gemas por mês | Casual | Engajado | Pagante | Baleia | Maratonista de anúncio |
| --- | --- | --- | --- | --- | --- |
| Vendas | 18,0 | 30,0 | 30,0 | 30,0 | 30,0 |
| Roleta de anúncio | 16,2 | 59,4 | 59,4 | 59,4 | 545,4 |
| Roleta de Gemas | 39,6 | 39,6 | 158,4 | 435,6 | 39,6 |
| Passe gratuito | 13,7 | 30,0 | 30,0 | 30,0 | 30,0 |
| Passe premium (prêmios) | 50,0 | 91,7 | 100,0 | 100,0 | 91,7 |
| Fim da Season | 5,0 | 15,0 | 15,0 | 15,0 | 15,0 |
| Assinatura |  |  | 300,0 | 540,0 |  |
| Compradas |  |  | 12,5 | 23.171 |  |
| Passe premium | -125,0 | -137,5 | -150,0 | -150,0 | -137,5 |
| Giros pagos |  |  | -450,0 | -24.210 |  |
| Saldo depois de um ano | 210 | 1.538 | 1.264 | 250 | 7.370 |
| Gasto em dinheiro por mês | nada | nada | R$ 20,31 | R$ 1.024,50 | nada |

- Quem não paga e joga todo dia junta por mês mais do que o passe premium custa, então o passe premium é alcançável sem pagar.
- O passe premium devolve 100 das 150 Gemas para quem chega ao nível 20, mais Moedinhas, sementes, decorações e títulos. Antes devolvia as 150, e quem completasse um passe nunca mais precisaria de Gemas. A trilha gratuita dá 30 Gemas.
- A Gema achada ao vender ficou em 10% de chance, em venda de 200 Moedinhas ou mais, até 1 por dia. O teto é o que protege: com as vendas grandes do fim do jogo, o limite antigo de 3 por dia seria batido todo dia por quem vendesse aos poucos.
- A recompensa diária das assinaturas passou a dar Gemas em quantidade que faz diferença (5, 10 e 18 por dia) e sementes da melhor cultura, que valem em qualquer nível. Os preços em reais não mudaram.

## Roleta de anúncio

Um giro grátis por dia sem anúncio, e depois um giro por anúncio visto: até 10 por hora e 100 por dia, com 30 s entre um e outro.

| Prêmio | Chance |
| --- | --- |
| 30 Moedinhas | 26,0% |
| 1 Gema | 12,0% |
| 1 semente da melhor cultura liberada | 20,0% |
| 80 Moedinhas | 18,0% |
| 3 sementes da melhor cultura liberada | 8,0% |
| 10 XP | 8,0% |
| 200 Moedinhas | 6,0% |
| 3 Gemas | 2,0% |

Valor esperado de um giro: 0,18 Gema, 34 Moedinhas, 0,44 semente e 0,8 XP.

| Quem | Gemas por dia | Gemas por mês | Valor dessas Gemas no pacote maior | Moedinhas por dia | Sementes por dia |
| --- | --- | --- | --- | --- | --- |
| 2 anúncios por dia (casual) | 0,5 | 16 | R$ 0,69 | 103 | 1,3 |
| 10 anúncios por dia (engajado) | 2,0 | 59 | R$ 2,54 | 376 | 4,8 |
| 100 anúncios por dia (o teto) | 18,2 | 545 | R$ 23,30 | 3.454 | 44,4 |

Por que não quebra a economia: as Moedinhas do giro são fixas e pequenas. No 1º dia do engajado, 100 anúncios dariam cerca de 3.454 Moedinhas contra 44.732 de lucro jogando; no 7º dia, contra 456.114. Na simulação, o maratonista de anúncio completa cada estágio praticamente no mesmo dia do engajado (dia 3, dia 11, dia 40, dia 143 contra dia 3, dia 11, dia 41, dia 146). O que ele ganha são Gemas: perto de 545 por mês, depois de assistir 3.000 anúncios.

Do lado da receita: cada anúncio visto até o fim paga ao jogo uma fração de centavo a poucos centavos (depende do país, da rede e da época; não há medição ainda, é preciso conferir no AdMob depois de ligar). O giro entrega em média 0,18 Gema, que no pacote maior vale R$ 0,01. Se o anúncio pagar menos que isso, baixe o peso dos prêmios de Gema; se pagar bem mais, há folga para ser mais generoso.

## Roleta de Gemas

Um giro grátis por dia. Os giros pagos do dia custam cada vez mais: 5, 5, 5, 7, 10, 25, 50 Gemas, e depois 100% a mais a cada giro, até 5.000. A conta zera à meia-noite de Brasília.

| Prêmio | Chance |
| --- | --- |
| 1.000 Moedinhas | 22,0% |
| 3 Gemas | 14,0% |
| 10 sementes da melhor cultura liberada | 26,0% |
| 30 sementes da melhor cultura liberada | 15,0% |
| 10 Gemas | 4,0% |
| 150 XP | 13,0% |
| 100 sementes da melhor cultura liberada | 5,0% |
| 50 Gemas | 1,0% |

Valor esperado de um giro: 1,32 Gema de volta, 12,1 sementes da melhor cultura, 220 Moedinhas e 19,5 XP.

| Giro pago do dia | Custo | Gasto no dia até aqui | Em reais, no pacote maior | Gemas que voltam, em média |
| --- | --- | --- | --- | --- |
| 1 | 5 | 5 | R$ 0,21 | 26,4% |
| 2 | 5 | 10 | R$ 0,43 | 26,4% |
| 3 | 5 | 15 | R$ 0,64 | 26,4% |
| 4 | 7 | 22 | R$ 0,94 | 18,9% |
| 5 | 10 | 32 | R$ 1,37 | 13,2% |
| 6 | 25 | 57 | R$ 2,43 | 5,3% |
| 7 | 50 | 107 | R$ 4,57 | 2,6% |
| 8 | 100 | 207 | R$ 8,84 | 1,3% |
| 9 | 200 | 407 | R$ 17,38 | 0,7% |
| 10 | 400 | 807 | R$ 34,47 | 0,3% |
| 11 | 800 | 1.607 | R$ 68,64 | 0,2% |
| 12 | 1.600 | 3.207 | R$ 136,98 | 0,1% |
| 13 | 3.200 | 6.407 | R$ 273,67 | 0,0% |
| 14 | 5.000 | 11.407 | R$ 487,24 | 0,0% |

Como ler: os 3 primeiros giros pagos são o hábito diário de quem tem Gemas (custam 15 no total e devolvem perto de um quarto em Gemas). Dali em diante cada giro sai mais caro pelo mesmo prêmio. É a ideia do Vitor: a baleia pode continuar, e o jogo aceita, mas o custo fica alto de propósito.

O prêmio principal são sementes da melhor cultura liberada, porque valem em qualquer nível. No fim do jogo um giro vale em média 6.173 Moedinhas em sementes e dinheiro, contra 1.139.301 de lucro por dia do engajado. Dez giros pagos por dia custam 807 Gemas (R$ 34,47 por dia) e adiantam o território da baleia do dia 146 para o dia 130. Dá vantagem de conforto, não de ranking: semente não é ponto de Season, e o XP da roleta é pequeno.

## Pagar não é obrigatório

| Perfil | Gasto por mês | Nível 20 | Propriedade rural completa | Território completo | Nível 40 |
| --- | --- | --- | --- | --- | --- |
| Engajado | nada | dia 22 | dia 41 | dia 146 | dia 208 |
| Maratonista de anúncio | nada | dia 22 | dia 40 | dia 143 | dia 208 |
| Pagante | R$ 20,31 | dia 21 | dia 39 | dia 142 | dia 201 |
| Baleia | R$ 1.024,50 | dia 20 | dia 36 | dia 130 | dia 192 |

- Não existe item, cultura, terra ou construção que só se compre com dinheiro ou com Gemas.
- O que a assinatura adianta vem de três lugares: o celeiro maior (menos idas para vender), o XP a mais (5% ou 10%) e, na Platina, 10% a mais de colheita. A Platina é o único ponto em que pagar rende Moedinhas direto, e o teto é esses 10%.
- Os pontos de Season não levam nenhum bônus de assinatura. Isso é regra do servidor e tem teste.

## Season e passe

O passe tem 20 níveis de 200.000 pontos: 4.000.000 no total. Colher dá 1 ponto por XP de tabela da cultura (mais 50% na cultura do tema). Missão resgatada dá 15.000 (diária), 60.000 (semanal) e 150.000 (mensal). As 5 missões longas da Season somam 1.200.000.

Antes, colher valia 10 pontos por XP e as missões quase nada: quem tinha a fazenda grande completava o passe no primeiro dia só colhendo, e quem estava começando não completava. Agora as missões são a maior parte dos pontos de quem está começando, e a colheita separa quem joga mais no ranking.

| Perfil | Season | Pontos de colheita | Pontos de missões | Pontos das missões longas | Total | Nível do passe | Completa o passe no |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Casual | 1 | 319.283 | 1.185.000 | 1.000.000 | 2.504.283 | 12 de 20 | não completa |
| Casual | 2 | 609.798 | 1.185.000 | 1.000.000 | 2.794.798 | 13 de 20 | não completa |
| Casual | 6 | 609.840 | 1.185.000 | 1.000.000 | 2.794.840 | 13 de 20 | não completa |
| Casual | 12 | 612.360 | 1.185.000 | 1.000.000 | 2.797.360 | 13 de 20 | não completa |
| Engajado | 1 | 1.322.209 | 2.370.000 | 1.200.000 | 4.892.209 | 20 de 20 | dia 26 |
| Engajado | 2 | 1.934.224 | 2.370.000 | 1.200.000 | 5.504.224 | 20 de 20 | dia 21 |
| Engajado | 6 | 2.193.600 | 2.370.000 | 1.200.000 | 5.763.600 | 20 de 20 | dia 20 |
| Engajado | 12 | 2.193.600 | 2.370.000 | 1.200.000 | 5.763.600 | 20 de 20 | dia 20 |

O casual chega a cerca de dois terços do passe, e o engajado completa na terceira semana. Os prêmios do passe em Moedinhas são fixos, então os degraus de sementes são os que mais valem para quem já está adiantado.

## O que mudou, arquivo por arquivo

| Arquivo | O que mudou |
| --- | --- |
| `data/culturas.json` | Semente, preço de venda, XP e nível de todas as culturas menos o milho (que só mudou o XP, de 2 para 3). Tempos e quantidade por canteiro não mudaram. |
| `data/jogo.json` | Curva de XP, custos do celeiro e curva de preço da casa. Moedas e sementes iniciais, tempos das ações e níveis dos estágios não mudaram. |
| `data/construcoes.json` | Preços de construções, decorações e ferramentas; valor e XP do ovo. Efeitos, limites e níveis não mudaram. |
| `data/missoes.json` | Alvos e prêmios das missões, marcos das conquistas e meta da semana. |
| `data/monetizacao.json` | Gema ao vender, prêmios das duas roletas e recompensa diária das assinaturas. Limites das roletas, custos dos giros, pacotes e preços em reais não mudaram. |
| `data/season.json` | Pontos por colheita e por missão, pontos por nível do passe, prêmios do passe, alvos das missões longas e mínimo para o prêmio de participação. |
| `supabase/migrations/*_config_do_jogo.sql` | Migração gerada com a configuração nova. Só vale no Supabase real depois de aplicada, o que precisa do ok do Vitor. |
| `supabase/tests/` | Os testes de regra passam a rodar com `apoio/config_dos_testes.sql`, a configuração de antes do balanceamento, para número de `data/` não quebrar teste de regra. |

## Limites conhecidos e o que pede mudança de regra

Estes pontos não se resolvem trocando número em `data/`:

- **Prêmio fixo em Moedinhas envelhece.** Missões, roletas, passe e ovo pagam valores que não acompanham o lucro do jogador. As sementes da melhor cultura acompanham, e por isso viraram o prêmio principal. O conserto de verdade é um tipo de prêmio em Moedinhas que escale com o nível.
- **Recompensa de missão linear no nível.** Vale o mesmo raciocínio: no fim do jogo a missão diária vale pouco em dinheiro. Hoje o que a sustenta são os pontos de Season.
- **Fazenda grande pede sessão longa.** Colher e replantar 572 canteiros leva cerca de 16 minutos mesmo com as ferramentas. Quem joga sessões curtas não aproveita o território todo. Uma ferramenta de plantar e colher em área resolveria.
- **Depois do nível 15 não há nada novo para liberar** além de dois estágios de terra. Mais culturas, construções e animais dariam motivo aos níveis altos.
- **Faltam destinos para as Gemas.** Hoje são só o passe premium e a roleta. Decorações exclusivas por Gemas seriam o destino mais seguro, porque não dão vantagem.
- **Sem dados reais.** Tudo aqui é simulação. Com jogadores de verdade, os primeiros números a conferir são: tempo até o primeiro bloco, dia em que o jogador médio completa os quintais vizinhos, Gemas ganhas por dia e quantos anúncios por dia as pessoas veem de fato.
