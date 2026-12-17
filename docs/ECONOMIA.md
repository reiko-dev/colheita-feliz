# Economia

Este arquivo é gerado por `python3 tools/economia.py` a partir de `data/`. Não edite à mão: mude os dados e gere de novo. O CI roda `--conferir`, e `tests/run_tests.gd` compara as tabelas com os dados.

## Culturas

Um plantio é um canteiro. O lucro é a venda de tudo que o canteiro rende menos a semente. Por hora vale para quem replanta assim que amadurece.

| id | Cultura | Nível | Tempo | Semente | Rende | Venda/un | Venda | Lucro | Lucro/h | XP | XP/h |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| milho | Milho | 1 | 15 s | 5 | 9 | 1 | 9 | 4 | 960 | 3 | 720 |
| alface | Alface | 1 | 45 s | 9 | 9 | 2 | 18 | 9 | 720 | 4 | 320 |
| rabanete | Rabanete | 2 | 2 min | 18 | 9 | 4 | 36 | 18 | 540 | 6 | 180 |
| cenoura | Cenoura | 3 | 5 min | 36 | 9 | 8 | 72 | 36 | 432 | 9 | 108 |
| tomate | Tomate | 4 | 15 min | 60 | 9 | 15 | 135 | 75 | 300 | 13 | 52 |
| batata | Batata | 5 | 30 min | 96 | 9 | 24 | 216 | 120 | 240 | 16 | 32 |
| morango | Morango | 7 | 1 h | 152 | 9 | 38 | 342 | 190 | 190 | 20 | 20 |
| trigo | Trigo | 9 | 2 h | 222 | 16 | 32 | 512 | 290 | 145 | 26 | 13 |
| abobora | Abóbora | 12 | 4 h | 340 | 4 | 195 | 780 | 440 | 110 | 33 | 8 |
| arroz | Arroz | 15 | 8 h | 492 | 16 | 72 | 1152 | 660 | 82 | 42 | 5 |

As culturas longas rendem mais por plantio e menos por hora: quem joga de passagem planta as longas, quem fica jogando gira as curtas.

## Níveis

XP para passar do nível n ao seguinte: `25 x n^3.0`, arredondado. Nível máximo: 40.

| Nível | XP do nível | XP acumulado | Jogo ativo até aqui | Libera |
| --- | --- | --- | --- | --- |
| 1 → 2 | 25 | 25 | 1 min 8 s | Rabanete, Arbusto, Banco de jardim, Toco com cogumelo, Quintais vizinhos |
| 2 → 3 | 200 | 225 | 4 min 51 s | Cenoura, Lamparina, Espantalho, Enxada reforçada |
| 3 → 4 | 675 | 900 | 13 min 49 s | Tomate, Banca de venda, Árvore, Plantadeira de mão |
| 4 → 5 | 1.600 | 2.500 | 32 min 33 s | Batata, Poço, Pinheiro, Foice afiada |
| 5 → 6 | 3.125 | 5.625 | 1 h | Galinheiro, Botas de couro, Pequeno sítio |
| 6 → 7 | 5.400 | 11.025 | 1 h 45 min | Morango |
| 7 → 8 | 8.575 | 19.600 | 2 h 40 min |  |
| 8 → 9 | 12.800 | 32.400 | 3 h 53 min | Trigo, Cavalo alazão, Estábulo |
| 9 → 10 | 18.225 | 50.625 | 5 h 34 min |  |
| 10 → 11 | 25.000 | 75.625 | 7 h 48 min | Cavalo tordilho |
| 11 → 12 | 33.275 | 108.900 | 10 h 46 min | Abóbora, Propriedade rural |
| 12 → 13 | 43.200 | 152.100 |  | Cavalo pampa |
| 13 → 14 | 54.925 | 207.025 |  |  |
| 14 → 15 | 68.600 | 275.625 |  | Arroz, Garanhão negro, Potrinho |
| 15 → 16 | 84.375 | 360.000 |  |  |
| 16 → 17 | 102.400 | 462.400 |  |  |
| 17 → 18 | 122.825 | 585.225 |  |  |
| 18 → 19 | 145.800 | 731.025 |  |  |
| 19 → 20 | 171.475 | 902.500 |  | Grande fazenda |
| 20 → 21 | 200.000 | 1.102.500 |  |  |

"Jogo ativo até aqui" é o tempo da simulação abaixo, sem parar de jogar; depois do nível 12 ela não segue.

## Jogador novo até o nível 5

Meta: cerca de 30 minutos de jogo ativo. A simulação joga sem parar: colhe o que amadureceu, vende quando o celeiro enche, compra a semente que dá mais XP por segundo entre as liberadas, planta em todo canteiro vazio, e com dinheiro sobrando melhora o celeiro e compra o bloco mais barato. Cada ação leva o tempo de `data/jogo.json` mais 0,5 s de caminhada; a Feirinha (celeiro e terrenos) leva 4 s, a semente é paga no plantio e a venda 3 s.

| Chega ao nível | Com as missões do dia | Sem missões |
| --- | --- | --- |
| 2 | 1 min 8 s | 1 min 22 s |
| 3 | 4 min 51 s | 6 min 3 s |
| 4 | 13 min 49 s | 14 min 16 s |
| 5 | 32 min 33 s | 28 min |

Resultado: nível 5 em 32 min 33 s com as missões diárias e 28 min sem elas.

## Celeiro

| Nível | Capacidade | Custo da melhoria |
| --- | --- | --- |
| 1 | 60 | 0 |
| 2 | 120 | 150 |
| 3 | 220 | 600 |
| 4 | 360 | 2.500 |
| 5 | 600 | 9.000 |
| 6 | 1.000 | 30.000 |
| 7 | 1.600 | 100.000 |
| 8 | 2.600 | 350.000 |
| 9 | 4.000 | 1.200.000 |
| 10 | 6.500 | 4.000.000 |

## Território

Preço da próxima casa para quem já comprou k: `4 x (1 + k/12)^3.3`, arredondado. O bloco inteiro sai com 15% de desconto sobre a soma das casas que faltam. O nível pedido é o do estágio.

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
| 0 | 4 |
| 10 | 30 |
| 25 | 164 |
| 50 | 903 |
| 100 | 6.356 |
| 150 | 21.486 |
| 200 | 52.200 |
| 300 | 186.841 |
| 400 | 467.652 |
| 500 | 957.972 |
| 539 | 1.220.568 |

Blocos, comprados na ordem de `data/jogo.json` (o preço real depende de quantas casas o jogador já tem):

| id | Bloco | Estágio | Nível | Casas | Preço | Acumulado |
| --- | --- | --- | --- | --- | --- | --- |
| leste | Terreno do leste | Quintais vizinhos | 2 | 18 | 445 | 445 |
| sul | Terreno do sul | Quintais vizinhos | 2 | 18 | 3.066 | 3.511 |
| oeste | Terreno do oeste | Quintais vizinhos | 2 | 18 | 10.492 | 14.003 |
| norte | Terreno do norte | Quintais vizinhos | 2 | 18 | 25.793 | 39.796 |
| nordeste | Terreno do nordeste | Quintais vizinhos | 2 | 9 | 22.012 | 61.808 |
| sudeste | Terreno do sudeste | Quintais vizinhos | 2 | 9 | 30.336 | 92.144 |
| sudoeste | Terreno do sudoeste | Quintais vizinhos | 2 | 9 | 40.636 | 132.780 |
| noroeste | Terreno do noroeste | Quintais vizinhos | 2 | 9 | 53.156 | 185.936 |
| sitio_leste | Sítio do leste | Pequeno sítio | 6 | 24 | 222.531 | 408.467 |
| sitio_sul | Sítio do sul | Pequeno sítio | 6 | 24 | 385.795 | 794.262 |
| sitio_oeste | Sítio do oeste | Pequeno sítio | 6 | 24 | 618.371 | 1.412.633 |
| sitio_norte | Sítio do norte | Pequeno sítio | 6 | 24 | 934.453 | 2.347.086 |
| sitio_nordeste | Sítio do nordeste | Pequeno sítio | 6 | 4 | 193.152 | 2.540.238 |
| sitio_sudeste | Sítio do sudeste | Pequeno sítio | 6 | 4 | 205.123 | 2.745.361 |
| sitio_sudoeste | Sítio do sudoeste | Pequeno sítio | 6 | 4 | 217.603 | 2.962.964 |
| sitio_noroeste | Sítio do noroeste | Pequeno sítio | 6 | 4 | 230.602 | 3.193.566 |
| propriedade_leste | Propriedade do leste | Propriedade rural | 12 | 32 | 2.379.121 | 5.572.687 |
| propriedade_sul | Propriedade do sul | Propriedade rural | 12 | 32 | 3.549.653 | 9.122.340 |
| propriedade_oeste | Propriedade do oeste | Propriedade rural | 12 | 32 | 5.072.104 | 14.194.444 |
| propriedade_norte | Propriedade do norte | Propriedade rural | 12 | 32 | 6.999.681 | 21.194.125 |
| propriedade_nordeste | Propriedade do nordeste | Propriedade rural | 12 | 4 | 1.032.795 | 22.226.920 |
| propriedade_sudeste | Propriedade do sudeste | Propriedade rural | 12 | 4 | 1.070.987 | 23.297.907 |
| propriedade_sudoeste | Propriedade do sudoeste | Propriedade rural | 12 | 4 | 1.110.154 | 24.408.061 |
| propriedade_noroeste | Propriedade do noroeste | Propriedade rural | 12 | 4 | 1.150.309 | 25.558.370 |
| fazenda_leste | Fazenda do leste | Grande fazenda | 20 | 40 | 13.938.819 | 39.497.189 |
| fazenda_sul | Fazenda do sul | Grande fazenda | 20 | 40 | 19.145.125 | 58.642.314 |
| fazenda_oeste | Fazenda do oeste | Grande fazenda | 20 | 40 | 25.574.537 | 84.216.851 |
| fazenda_norte | Fazenda do norte | Grande fazenda | 20 | 40 | 33.374.982 | 117.591.833 |
| fazenda_nordeste | Fazenda do nordeste | Grande fazenda | 20 | 4 | 3.823.814 | 121.415.647 |
| fazenda_sudeste | Fazenda do sudeste | Grande fazenda | 20 | 4 | 3.918.526 | 125.334.173 |
| fazenda_sudoeste | Fazenda do sudoeste | Grande fazenda | 20 | 4 | 4.014.859 | 129.349.032 |
| fazenda_noroeste | Fazenda do noroeste | Grande fazenda | 20 | 4 | 4.112.832 | 133.461.864 |

## Construções, decorações e ferramentas

| id | Item | Tipo | Unidades (0,5 m) | Preço (inicial, se tem obra) | Total com materiais | Nível | Limite | Efeito |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| banca | Banca de venda | Construção | 2 x 4 | 1.000 | 1.000 | 4 | 1 | bonus_de_venda_pct 10 |
| poco | Poço | Construção | 3 x 3 | 2.000 | 2.000 | 5 | 1 | adianto_do_plantio_pct 10 |
| galinheiro | Galinheiro | Construção | 4 x 5 | 5.000 | 5.000 | 6 | 2 | 40 moedas e 4 XP a cada 10 min, até 8 (240 moedas/h) |
| canteiro | Canteiro de flores | Decoração | 2 x 2 | 150 | 150 | 1 | 30 |  |
| pedra | Pedras | Decoração | 2 x 2 | 120 | 120 | 1 | 20 |  |
| arbusto | Arbusto | Decoração | 2 x 2 | 250 | 250 | 2 | 30 |  |
| banco | Banco de jardim | Decoração | 3 x 2 | 600 | 600 | 2 | 10 |  |
| toco | Toco com cogumelo | Decoração | 2 x 2 | 200 | 200 | 2 | 20 |  |
| lamparina | Lamparina | Decoração | 2 x 3 | 900 | 900 | 3 | 20 |  |
| espantalho | Espantalho | Decoração | 2 x 3 | 2.000 | 2.000 | 3 | 5 |  |
| arvore | Árvore | Decoração | 4 x 4 | 3.000 | 3.000 | 4 | 15 |  |
| pinheiro | Pinheiro | Decoração | 4 x 4 | 3.500 | 3.500 | 5 | 15 |  |
| cerca_branca | Cerca branca | Decoração | 1 x 1 | 150 | 150 | 1 | 400 |  |
| cerca_preta | Cerca preta | Decoração | 1 x 1 | 300 | 300 | 1 | 400 |  |
| cerca_azul | Cerca azul | Decoração | 1 x 1 | 300 | 300 | 1 | 400 |  |
| cerca_verde | Cerca verde | Decoração | 1 x 1 | 300 | 300 | 1 | 400 |  |
| cerca_rosa | Cerca rosa | Decoração | 1 x 1 | 300 | 300 | 1 | 400 |  |
| cerca_madeira | Cerca de madeira | Decoração | 1 x 1 | 375 | 375 | 1 | 400 |  |
| cerca_concreto | Cerca de concreto | Decoração | 1 x 1 | 375 | 375 | 1 | 400 |  |
| cerca_pequena | Cerca pequena | Decoração | 1 x 1 | 250 | 250 | 1 | 400 |  |
| cavalo_alazao | Cavalo alazão | Animal | 2 x 3 | 5.200 | 5.200 | 9 | 6 | 150 moedas e 8 XP a cada 72 h, até 1 (2 moedas/h) |
| cavalo_tordilho | Cavalo tordilho | Animal | 2 x 3 | 15 Gemas | 15 Gemas | 11 | 6 | 150 moedas e 12 XP a cada 72 h, até 1 (2 moedas/h) |
| cavalo_pampa | Cavalo pampa | Animal | 2 x 3 | 9 Gemas | 9 Gemas | 13 | 6 | 150 moedas e 16 XP a cada 72 h, até 1 (2 moedas/h) |
| cavalo_garanhao | Garanhão negro | Animal | 2 x 3 | 25 Gemas | 25 Gemas | 15 | 1 | 1500 moedas e 20 XP a cada 48 h, até 1 (31 moedas/h) |
| potro | Potrinho | Animal | 2 x 3 | 0 | 0 | 15 | 6 |  |
| estabulo | Estábulo | Construção | 6 x 6 | 9.000 | 9.000 | 9 | 1 |  |

## Obras por etapas

Banca, poço e galinheiro são construídos em etapas: o preço da tabela acima é o custo inicial, e cada etapa pede materiais. Os materiais não ocupam o depósito.

| Obra | Etapa | Materiais | Completar com Gemas |
| --- | --- | --- | --- |
| Banca de venda | 1. Armação de madeira | 8 tábuas, 6 pregos | 14 Gemas |
| Banca de venda | 2. Balcão | 6 tábuas, 4 pregos | 10 Gemas |
| Banca de venda | 3. Toldo | 3 lonas, 4 cordas | 13 Gemas |
| Poço | 1. Escavação | 8 tábuas, 6 cordas | 14 Gemas |
| Poço | 2. Revestimento de pedra | 24 pedras brutas | 24 Gemas |
| Poço | 3. Cobertura e balde | 6 tábuas, 6 telhas, 2 cordas, 1 balde | 23 Gemas |
| Galinheiro | 1. Estrutura de madeira | 40 tábuas, 30 pregos | 70 Gemas |
| Galinheiro | 2. Tela | 20 telas de arame, 20 pregos | 60 Gemas |
| Galinheiro | 3. Cobertura | 24 telhas, 10 tábuas | 58 Gemas |
| Estábulo | 1. Estrutura | 8 tábuas, 5 sacos de cimento, 2 tijolos | 15 Gemas |
| Estábulo | 2. Baias | 10 tijolos, 5 sacos de cimento | 15 Gemas |
| Estábulo | 3. Cobertura | 4 tábuas, 2 sacos de cimento, 6 ferraduras, 3 selas | 15 Gemas |
| Estábulo | 4. Arreios | 6 ferraduras, 9 selas | 15 Gemas |

| Material | Preço (Gemas) | Nível | Vezes no rodízio do achado |
| --- | --- | --- | --- |
| Tijolo | 1 Gemas | 1 | 0 de 24 |
| Cimento | 1 Gemas | 1 | 0 de 24 |
| Tábua | 1 Gemas | 1 | 6 de 24 |
| Prego | 1 Gemas | 1 | 5 de 24 |
| Pedra bruta | 1 Gemas | 1 | 2 de 24 |
| Corda | 1 Gemas | 1 | 2 de 24 |
| Lona | 3 Gemas | 1 | 1 de 24 |
| Tela de arame | 2 Gemas | 1 | 2 de 24 |
| Telha | 2 Gemas | 1 | 3 de 24 |
| Balde | 3 Gemas | 1 | 1 de 24 |
| Sela | 1 Gemas | 1 | 1 de 24 |
| Ferradura | 1 Gemas | 1 | 1 de 24 |

Material não é vendido por moedas (Vitor, 2026-12-13). Achado: a cada 10 colheitas o jogador ganha 1 material, seguindo o rodízio acima (mais tábua e prego, que as obras pedem mais). Presente de amigo pode levar materiais junto (quantidade em `data/social.json`). Quem tem pressa completa com Gemas.

| id | Ferramenta | Preço | Nível | Efeito |
| --- | --- | --- | --- | --- |
| enxada_reforcada | Enxada reforçada | 400 | 3 | colocar_terra: 50% do tempo |
| plantadeira | Plantadeira de mão | 1.200 | 4 | plantar: 50% do tempo |
| foice_afiada | Foice afiada | 2.500 | 5 | colher: 50% do tempo |
| botas | Botas de couro | 5.000 | 6 | anda a 130% da velocidade |

## Missões

Cada número é `base + por_nivel x (nível - 1)`, com o nível do jogador quando o período começou. O dia vira à meia-noite de Brasília (UTC-3), a semana na segunda e o mês no dia 1, pelo relógio do servidor.

### Diárias (3 por período)

| id | Missão | Nível | Alvo | Moedas | XP |
| --- | --- | --- | --- | --- | --- |
| colher | Colha N canteiros | 1 | 12 + 8/nível | 40 + 150/nível | 15 + 20/nível |
| vender | Venda N produtos | 1 | 100 + 70/nível | 40 + 150/nível | 15 + 20/nível |
| plantar | Plante N canteiros | 1 | 12 + 8/nível | 40 + 150/nível | 15 + 20/nível |
| ganhar | Ganhe N moedas com vendas | 1 | 100 + 600/nível | 40 + 150/nível | 15 + 20/nível |
| sementes | Compre N sementes | 1 | 10 + 6/nível | 40 + 150/nível | 15 + 20/nível |
| milho | Colha N milhos | 1 | 45 + 9/nível | 40 + 150/nível | 15 + 20/nível |
| alface | Colha N alfaces | 1 | 36 + 9/nível | 40 + 150/nível | 15 + 20/nível |
| rabanete | Colha N rabanetes | 2 | 27 + 9/nível | 40 + 150/nível | 15 + 20/nível |
| cenoura | Colha N cenouras | 3 | 18 + 9/nível | 40 + 150/nível | 15 + 20/nível |
| tomate | Colha N tomates | 4 | 18 + 9/nível | 40 + 150/nível | 15 + 20/nível |

### Semanais (3 por período)

| id | Missão | Nível | Alvo | Moedas | XP |
| --- | --- | --- | --- | --- | --- |
| colher | Colha N canteiros | 1 | 100 + 50/nível | 300 + 900/nível | 100 + 120/nível |
| vender | Venda N produtos | 1 | 800 + 500/nível | 300 + 900/nível | 100 + 120/nível |
| ganhar | Ganhe N moedas com vendas | 1 | 1000 + 5000/nível | 300 + 900/nível | 100 + 120/nível |
| plantar | Plante N canteiros | 1 | 100 + 50/nível | 300 + 900/nível | 100 + 120/nível |
| diarias | Resgate N missões diárias | 1 | 10 + 0/nível | 300 + 900/nível | 100 + 120/nível |
| regar | Regue N plantas de amigos | 2 | 10 + 0/nível | 300 + 900/nível | 100 + 120/nível |

### Mensais (2 por período)

| id | Missão | Nível | Alvo | Moedas | XP |
| --- | --- | --- | --- | --- | --- |
| colher | Colha N canteiros | 1 | 500 + 250/nível | 1500 + 4000/nível | 400 + 500/nível |
| ganhar | Ganhe N moedas com vendas | 1 | 5000 + 25000/nível | 1500 + 4000/nível | 400 + 500/nível |
| semanais | Resgate N missões semanais | 1 | 6 + 0/nível | 1500 + 4000/nível | 400 + 500/nível |
| vender | Venda N produtos | 1 | 4000 + 2500/nível | 1500 + 4000/nível | 400 + 500/nível |

### Conquistas

| id | Conquista | Conta | Marcos |
| --- | --- | --- | --- |
| colheitas | Mãos na terra | colheitas | 10 → 50 moedas, 20 XP; 100 → 500 moedas, 100 XP; 1.000 → 5.000 moedas, 600 XP; 10.000 → 50.000 moedas, 4.000 XP; 100.000 → 400.000 moedas, 20.000 XP |
| fortuna | Bom de feira | moedas_ganhas | 1.000 → 50 moedas, 20 XP; 50.000 → 1.000 moedas, 150 XP; 2.000.000 → 20.000 moedas, 1.500 XP; 50.000.000 → 300.000 moedas, 10.000 XP; 1.000.000.000 → 3.000.000 moedas, 50.000 XP |
| nivel | Agricultor de carreira | @nivel | 5 → 500 moedas, 0 XP; 10 → 5.000 moedas, 0 XP; 20 → 100.000 moedas, 0 XP; 30 → 600.000 moedas, 0 XP; 40 → 3.000.000 moedas, 0 XP |
| terras | Dono da terra | @casas | 54 → 300 moedas, 50 XP; 144 → 5.000 moedas, 500 XP; 256 → 60.000 moedas, 4.000 XP; 400 → 500.000 moedas, 20.000 XP; 576 → 3.000.000 moedas, 60.000 XP |
| construtor | Mestre de obras | objetos_comprados | 1 → 100 moedas, 20 XP; 10 → 2.000 moedas, 200 XP; 40 → 20.000 moedas, 1.500 XP |
| vizinho | Bom vizinho | ajudas_dadas | 5 → 100 moedas, 20 XP; 50 → 2.000 moedas, 200 XP; 500 → 30.000 moedas, 2.000 XP |
| missoes | Sempre em dia | missoes_resgatadas | 5 → 200 moedas, 30 XP; 50 → 5.000 moedas, 400 XP; 300 → 50.000 moedas, 3.000 XP; 1.000 → 300.000 moedas, 12.000 XP |
| granja | Dia de granja | producao_coletada | 10 → 150 moedas, 30 XP; 200 → 3.000 moedas, 300 XP; 2.000 → 40.000 moedas, 2.500 XP |

### Meta da semana com os amigos

O alvo é 3000 unidades colhidas por participante (o jogador mais os amigos que colheram na semana, até 10). Quem colheu pelo menos 500 unidades na semana resgata, com a meta batida, 500 + 1500/nível moedas e 100 + 60/nível XP, com 10% a mais para cada amigo que colheu junto. Participa quem colheu alguma coisa na semana.
