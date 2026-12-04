# Economia

Este arquivo é gerado por `python3 tools/economia.py` a partir de `data/`. Não edite à mão: mude os dados e gere de novo. O CI roda `--conferir`, e `tests/run_tests.gd` compara as tabelas com os dados.

## Culturas

Um plantio é um canteiro. O lucro é a venda de tudo que o canteiro rende menos a semente. Por hora vale para quem replanta assim que amadurece.

| id | Cultura | Nível | Tempo | Semente | Rende | Venda/un | Venda | Lucro | Lucro/h | XP | XP/h |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| milho | Milho | 1 | 15 s | 5 | 9 | 1 | 9 | 4 | 960 | 2 | 480 |
| alface | Alface | 1 | 45 s | 8 | 9 | 2 | 18 | 10 | 800 | 4 | 320 |
| rabanete | Rabanete | 2 | 2 min | 14 | 9 | 4 | 36 | 22 | 660 | 8 | 240 |
| cenoura | Cenoura | 3 | 5 min | 25 | 9 | 8 | 72 | 47 | 564 | 14 | 168 |
| tomate | Tomate | 4 | 15 min | 50 | 9 | 20 | 180 | 130 | 520 | 30 | 120 |
| batata | Batata | 5 | 30 min | 80 | 9 | 36 | 324 | 244 | 488 | 50 | 100 |
| morango | Morango | 7 | 1 h | 140 | 9 | 65 | 585 | 445 | 445 | 85 | 85 |
| trigo | Trigo | 9 | 2 h | 220 | 16 | 65 | 1040 | 820 | 410 | 140 | 70 |
| abobora | Abóbora | 11 | 4 h | 400 | 4 | 450 | 1800 | 1400 | 350 | 230 | 58 |
| arroz | Arroz | 13 | 8 h | 650 | 16 | 186 | 2976 | 2326 | 291 | 380 | 48 |

As culturas longas rendem mais por plantio e menos por hora: quem joga de passagem planta as longas, quem fica jogando gira as curtas.

## Níveis

XP para passar do nível n ao seguinte: `120 x n^1.8`, arredondado. Nível máximo: 40.

| Nível | XP do nível | XP acumulado | Jogo ativo até aqui | Libera |
| --- | --- | --- | --- | --- |
| 1 → 2 | 120 | 120 | 3 min 6 s | Rabanete, Arbusto, Banco de jardim, Toco com cogumelo, Quintais vizinhos |
| 2 → 3 | 418 | 538 | 9 min 34 s | Cenoura, Lamparina, Espantalho, Enxada reforçada |
| 3 → 4 | 867 | 1.405 | 16 min 13 s | Tomate, Banca de venda, Árvore, Plantadeira de mão |
| 4 → 5 | 1.455 | 2.860 | 26 min 1 s | Batata, Poço, Pinheiro, Foice afiada |
| 5 → 6 | 2.174 | 5.034 | 37 min 11 s | Galinheiro, Botas de couro, Pequeno sítio |
| 6 → 7 | 3.019 | 8.053 | 55 min 40 s | Morango |
| 7 → 8 | 3.984 | 12.037 | 1 h 12 min |  |
| 8 → 9 | 5.067 | 17.104 | 1 h 28 min | Trigo |
| 9 → 10 | 6.264 | 23.368 | 1 h 45 min |  |
| 10 → 11 | 7.571 | 30.939 | 2 h 4 min | Abóbora |
| 11 → 12 | 8.989 | 39.928 | 2 h 24 min | Propriedade rural |
| 12 → 13 | 10.513 | 50.441 |  | Arroz |
| 13 → 14 | 12.142 | 62.583 |  |  |
| 14 → 15 | 13.874 | 76.457 |  |  |
| 15 → 16 | 15.709 | 92.166 |  |  |
| 16 → 17 | 17.644 | 109.810 |  |  |
| 17 → 18 | 19.678 | 129.488 |  |  |
| 18 → 19 | 21.811 | 151.299 |  |  |
| 19 → 20 | 24.040 | 175.339 |  | Grande fazenda |
| 20 → 21 | 26.365 | 201.704 |  |  |

"Jogo ativo até aqui" é o tempo da simulação abaixo, sem parar de jogar; depois do nível 12 ela não segue.

## Jogador novo até o nível 5

Meta: cerca de 30 minutos de jogo ativo. A simulação joga sem parar: colhe o que amadureceu, vende quando o celeiro enche, compra a semente que dá mais XP por segundo entre as liberadas, planta em todo canteiro vazio, e com dinheiro sobrando melhora o celeiro e compra o bloco mais barato. Cada ação leva o tempo de `data/jogo.json` mais 0,5 s de caminhada; a Feirinha leva 4 s e a venda 3 s.

| Chega ao nível | Com as missões do dia | Sem missões |
| --- | --- | --- |
| 2 | 3 min 6 s | 4 min 42 s |
| 3 | 9 min 34 s | 10 min 41 s |
| 4 | 16 min 13 s | 19 min 17 s |
| 5 | 26 min 1 s | 29 min 21 s |

Resultado: nível 5 em 26 min 1 s com as missões diárias e 29 min 21 s sem elas.

## Celeiro

| Nível | Capacidade | Custo da melhoria |
| --- | --- | --- |
| 1 | 60 | 0 |
| 2 | 120 | 120 |
| 3 | 220 | 320 |
| 4 | 360 | 750 |
| 5 | 600 | 1.600 |
| 6 | 1.000 | 3.500 |
| 7 | 1.600 | 8.000 |
| 8 | 2.600 | 18.000 |
| 9 | 4.000 | 40.000 |
| 10 | 6.500 | 90.000 |

## Território

Preço da próxima casa para quem já comprou k: `6 x (1 + k/20)^2.2`, arredondado. O bloco inteiro sai com 15% de desconto sobre a soma das casas que faltam. O nível pedido é o do estágio.

| id | Estágio | Nível | Tamanho | Casas |
| --- | --- | --- | --- | --- |
| quintal | Fundo de quintal | 1 | 6 x 6 | 36 |
| vizinhos | Quintais vizinhos | 2 | 12 x 12 | 144 |
| sitio | Pequeno sítio | 6 | 16 x 16 | 256 |
| propriedade | Propriedade rural | 12 | 20 x 20 | 400 |
| fazenda | Grande fazenda | 20 | 24 x 24 | 576 |

Preço de uma casa conforme o jogador cresce:

| Casas já compradas | Preço da próxima |
| --- | --- |
| 0 | 6 |
| 10 | 15 |
| 25 | 36 |
| 50 | 94 |
| 100 | 309 |
| 150 | 665 |
| 200 | 1.173 |
| 300 | 2.674 |
| 400 | 4.864 |
| 500 | 7.782 |
| 539 | 9.124 |

Blocos, comprados na ordem de `data/jogo.json` (o preço real depende de quantas casas o jogador já tem):

| id | Bloco | Estágio | Nível | Casas | Preço | Acumulado |
| --- | --- | --- | --- | --- | --- | --- |
| leste | Terreno do leste | Quintais vizinhos | 2 | 18 | 211 | 211 |
| sul | Terreno do sul | Quintais vizinhos | 2 | 18 | 597 | 808 |
| oeste | Terreno do oeste | Quintais vizinhos | 2 | 18 | 1.216 | 2.024 |
| norte | Terreno do norte | Quintais vizinhos | 2 | 18 | 2.084 | 4.108 |
| nordeste | Terreno do nordeste | Quintais vizinhos | 2 | 9 | 1.448 | 5.556 |
| sudeste | Terreno do sudeste | Quintais vizinhos | 2 | 9 | 1.764 | 7.320 |
| sudoeste | Terreno do sudoeste | Quintais vizinhos | 2 | 9 | 2.113 | 9.433 |
| noroeste | Terreno do noroeste | Quintais vizinhos | 2 | 9 | 2.497 | 11.930 |
| sitio_leste | Sítio do leste | Pequeno sítio | 6 | 24 | 8.812 | 20.742 |
| sitio_sul | Sítio do sul | Pequeno sítio | 6 | 24 | 12.482 | 33.224 |
| sitio_oeste | Sítio do oeste | Pequeno sítio | 6 | 24 | 16.861 | 50.085 |
| sitio_norte | Sítio do norte | Pequeno sítio | 6 | 24 | 21.970 | 72.055 |
| sitio_nordeste | Sítio do nordeste | Pequeno sítio | 6 | 4 | 4.209 | 76.264 |
| sitio_sudeste | Sítio do sudeste | Pequeno sítio | 6 | 4 | 4.377 | 80.641 |
| sitio_sudoeste | Sítio do sudoeste | Pequeno sítio | 6 | 4 | 4.546 | 85.187 |
| sitio_noroeste | Sítio do noroeste | Pequeno sítio | 6 | 4 | 4.718 | 89.905 |
| propriedade_leste | Propriedade do leste | Propriedade rural | 12 | 32 | 44.407 | 134.312 |
| propriedade_sul | Propriedade do sul | Propriedade rural | 12 | 32 | 57.550 | 191.862 |
| propriedade_oeste | Propriedade do oeste | Propriedade rural | 12 | 32 | 72.572 | 264.434 |
| propriedade_norte | Propriedade do norte | Propriedade rural | 12 | 32 | 89.514 | 353.948 |
| propriedade_nordeste | Propriedade do nordeste | Propriedade rural | 12 | 4 | 12.478 | 366.426 |
| propriedade_sudeste | Propriedade do sudeste | Propriedade rural | 12 | 4 | 12.777 | 379.203 |
| propriedade_sudoeste | Propriedade do sudoeste | Propriedade rural | 12 | 4 | 13.080 | 392.283 |
| propriedade_noroeste | Propriedade do noroeste | Propriedade rural | 12 | 4 | 13.386 | 405.669 |
| fazenda_leste | Fazenda do leste | Grande fazenda | 20 | 40 | 151.595 | 557.264 |
| fazenda_sul | Fazenda do sul | Grande fazenda | 20 | 40 | 186.604 | 743.868 |
| fazenda_oeste | Fazenda do oeste | Grande fazenda | 20 | 40 | 225.613 | 969.481 |
| fazenda_norte | Fazenda do norte | Grande fazenda | 20 | 40 | 268.694 | 1.238.175 |
| fazenda_nordeste | Fazenda do nordeste | Grande fazenda | 20 | 4 | 29.398 | 1.267.573 |
| fazenda_sudeste | Fazenda do sudeste | Grande fazenda | 20 | 4 | 29.874 | 1.297.447 |
| fazenda_sudoeste | Fazenda do sudoeste | Grande fazenda | 20 | 4 | 30.355 | 1.327.802 |
| fazenda_noroeste | Fazenda do noroeste | Grande fazenda | 20 | 4 | 30.839 | 1.358.641 |

## Construções, decorações e ferramentas

| id | Item | Tipo | Casas | Preço | Nível | Limite | Efeito |
| --- | --- | --- | --- | --- | --- | --- | --- |
| banca | Banca de venda | Construção | 2 x 1 | 600 | 4 | 1 | bonus_de_venda_pct 10 |
| poco | Poço | Construção | 1 x 1 | 900 | 5 | 1 | adianto_do_plantio_pct 10 |
| galinheiro | Galinheiro | Construção | 2 x 2 | 1.500 | 6 | 2 | 6 moedas e 2 XP a cada 10 min, até 8 (36 moedas/h) |
| canteiro | Canteiro de flores | Decoração | 1 x 1 | 60 | 1 | 30 |  |
| pedra | Pedras | Decoração | 1 x 1 | 50 | 1 | 20 |  |
| arbusto | Arbusto | Decoração | 1 x 1 | 80 | 2 | 30 |  |
| banco | Banco de jardim | Decoração | 1 x 1 | 120 | 2 | 10 |  |
| toco | Toco com cogumelo | Decoração | 1 x 1 | 70 | 2 | 20 |  |
| lamparina | Lamparina | Decoração | 1 x 1 | 150 | 3 | 20 |  |
| espantalho | Espantalho | Decoração | 1 x 1 | 250 | 3 | 5 |  |
| arvore | Árvore | Decoração | 1 x 1 | 300 | 4 | 15 |  |
| pinheiro | Pinheiro | Decoração | 1 x 1 | 300 | 5 | 15 |  |

| id | Ferramenta | Preço | Nível | Efeito |
| --- | --- | --- | --- | --- |
| enxada_reforcada | Enxada reforçada | 300 | 3 | colocar_terra: 50% do tempo |
| plantadeira | Plantadeira de mão | 500 | 4 | plantar: 50% do tempo |
| foice_afiada | Foice afiada | 800 | 5 | colher: 50% do tempo |
| botas | Botas de couro | 1.200 | 6 | anda a 130% da velocidade |

## Missões

Cada número é `base + por_nivel x (nível - 1)`, com o nível do jogador quando o período começou. O dia vira à meia-noite de Brasília (UTC-3), a semana na segunda e o mês no dia 1, pelo relógio do servidor.

### Diárias (3 por período)

| id | Missão | Nível | Alvo | Moedas | XP |
| --- | --- | --- | --- | --- | --- |
| colher | Colha N canteiros | 1 | 10 + 2/nível | 20 + 8/nível | 10 + 4/nível |
| vender | Venda N produtos | 1 | 60 + 20/nível | 20 + 8/nível | 10 + 4/nível |
| plantar | Plante N canteiros | 1 | 12 + 2/nível | 15 + 6/nível | 8 + 3/nível |
| ganhar | Ganhe N moedas com vendas | 1 | 80 + 60/nível | 25 + 10/nível | 10 + 4/nível |
| sementes | Compre N sementes | 1 | 10 + 2/nível | 15 + 6/nível | 8 + 3/nível |
| milho | Colha N milhos | 1 | 45 + 9/nível | 20 + 8/nível | 10 + 4/nível |
| alface | Colha N alfaces | 1 | 36 + 9/nível | 22 + 8/nível | 10 + 4/nível |
| rabanete | Colha N rabanetes | 2 | 27 + 9/nível | 25 + 10/nível | 12 + 4/nível |
| cenoura | Colha N cenouras | 3 | 18 + 9/nível | 30 + 10/nível | 14 + 5/nível |
| tomate | Colha N tomates | 4 | 18 + 9/nível | 40 + 12/nível | 18 + 6/nível |

### Semanais (3 por período)

| id | Missão | Nível | Alvo | Moedas | XP |
| --- | --- | --- | --- | --- | --- |
| colher | Colha N canteiros | 1 | 80 + 15/nível | 150 + 50/nível | 60 + 20/nível |
| vender | Venda N produtos | 1 | 500 + 150/nível | 150 + 50/nível | 60 + 20/nível |
| ganhar | Ganhe N moedas com vendas | 1 | 800 + 500/nível | 200 + 60/nível | 70 + 25/nível |
| plantar | Plante N canteiros | 1 | 90 + 15/nível | 120 + 40/nível | 50 + 20/nível |
| diarias | Resgate N missões diárias | 1 | 10 + 0/nível | 250 + 60/nível | 90 + 25/nível |
| regar | Regue N plantas de amigos | 2 | 10 + 0/nível | 180 + 40/nível | 70 + 20/nível |

### Mensais (2 por período)

| id | Missão | Nível | Alvo | Moedas | XP |
| --- | --- | --- | --- | --- | --- |
| colher | Colha N canteiros | 1 | 400 + 60/nível | 800 + 250/nível | 300 + 90/nível |
| ganhar | Ganhe N moedas com vendas | 1 | 5000 + 2500/nível | 1000 + 300/nível | 350 + 100/nível |
| semanais | Resgate N missões semanais | 1 | 6 + 0/nível | 1200 + 300/nível | 400 + 100/nível |
| vender | Venda N produtos | 1 | 2500 + 600/nível | 800 + 250/nível | 300 + 90/nível |

### Conquistas

| id | Conquista | Conta | Marcos |
| --- | --- | --- | --- |
| colheitas | Mãos na terra | colheitas | 10 → 20 moedas, 10 XP; 100 → 100 moedas, 40 XP; 1.000 → 600 moedas, 200 XP; 10.000 → 4.000 moedas, 1.200 XP |
| fortuna | Bom de feira | moedas_ganhas | 500 → 30 moedas, 10 XP; 10.000 → 200 moedas, 60 XP; 200.000 → 1.500 moedas, 400 XP; 5.000.000 → 12.000 moedas, 2.500 XP |
| nivel | Agricultor de carreira | @nivel | 5 → 100 moedas, 0 XP; 10 → 400 moedas, 0 XP; 20 → 2.000 moedas, 0 XP; 30 → 8.000 moedas, 0 XP |
| terras | Dono da terra | @casas | 54 → 80 moedas, 30 XP; 144 → 600 moedas, 150 XP; 256 → 3.000 moedas, 600 XP; 400 → 12.000 moedas, 2.000 XP; 576 → 50.000 moedas, 6.000 XP |
| construtor | Mestre de obras | objetos_comprados | 1 → 30 moedas, 10 XP; 10 → 300 moedas, 80 XP; 40 → 2.000 moedas, 400 XP |
| vizinho | Bom vizinho | ajudas_dadas | 5 → 40 moedas, 15 XP; 50 → 400 moedas, 100 XP; 500 → 3.000 moedas, 700 XP |
| missoes | Sempre em dia | missoes_resgatadas | 5 → 50 moedas, 20 XP; 50 → 500 moedas, 150 XP; 300 → 4.000 moedas, 900 XP |
| granja | Dia de granja | producao_coletada | 10 → 60 moedas, 20 XP; 200 → 800 moedas, 200 XP; 2.000 → 6.000 moedas, 1.200 XP |

### Meta da semana com os amigos

O alvo é 600 unidades colhidas por participante (o jogador mais os amigos que colheram na semana, até 10). Quem colheu pelo menos 100 unidades na semana resgata, com a meta batida, 300 + 60/nível moedas e 80 + 15/nível XP, com 10% a mais para cada amigo que colheu junto. Participa quem colheu alguma coisa na semana.
