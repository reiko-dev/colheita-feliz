# Economia e balanceamento

## Moedas do original ✅

- **Miniouro (MO)**, moeda amarela do jogo: vendas da colheita (automáticas), animais, árvores, conquistas, venda de presentes, adubar vizinhos. G-OQUE, G-FAQ
- **Minigrana (MG)**, moeda verde paga (SMS, boleto, cartão, PagSeguro, PayPal, E-PREPAG, Mercado Pago). Grátis só **1 por nível**, links patrocinados, bônus diário (dia 7) e promoções (vincular Orkut e Facebook; Netflix até 118 MG). G-FAQ, G-ATU, G-INICIO, F-MES, F-VIP
- **Energia**: terceiro recurso, para máquinas. Loja (2 a 44 MG), presentes, adubar, ovos raros, gerador, vaga-lumes. Ver `09-maquinas-agricolas.md`.

## Fontes de renda grátis ✅

| Fonte | Valor | Fonte |
| --- | --- | --- |
| Começo | 400 MO + 5 MG (dez/2009) | G-OQUE |
| Sorteio diário (até ago/2010) | 80 MO | G-OQUE, G-BONUS |
| **Bônus diário em escada** (ago/2010) | dia 1: 50 MO · 2: 100 MO · 3: 1 energia · 4: 200 MO · 5: 250 MO · 6: 5 XP · **7: 3 MG** · 8: 300 MO · 9: 500 MO · 10: 10 XP · 11: 12 XP · 12: 1 energia · 13: 3 MG. **Faltou um dia, volta ao dia 1.** | G-BONUS |
| Bônus do dia 7 em 2011 | 3 MG no Orkut, 5 MG no Facebook; 7 MG em dez/2011 | F-AULA, F-MES |
| Volta depois de 15 dias fora | 10 MG + prêmios conforme o nível | G-INICIO |
| Adubar vizinho | 8 MO + 1 XP por canteiro, 5 por dia | G-ADUB |
| Mandar presente | prêmio na hora (10 XP, carga pequena…) | IMG-PRES |
| Nível | 1 MG | G-FAQ |

## Gastos com Minigrana citados ✅

| Item | MG | Fonte |
| --- | ---: | --- |
| Coral colorido (árvore) | 5 | F-DICAS |
| Colhe tudo (árvores) | 8 | F-CURIO |
| Tratador | 10 | F-CURIO |
| Super vaga-lumes (300 de energia por dia) | 20 | F-CURIO |
| Algodão-doce (renda para ONG) | 25 | G-INICIO |
| Carneiro | 25 (relato) | G-APRI |
| Hipopótamo Nadador | 30 | N-ATHENNA |
| Expansão 24 × 24 / 26 × 26 / 30 × 30 | 40 / 50 / 100 | G-LUXO, G-GRANJA, F-MES |
| Avião adubador (por uso) | 53 | N-DICASPRA |
| Pacote de vaga-lumes (10 dias de energia) | 60 | F-MES |
| Cavalo de Troia | 120 (**fracasso**: vendeu menos de 1.000 de 3.000 e saiu em 3 dias) | F-MES |
| Guardião dos Cultivos | 250 | G-GUARD |
| Feijão Mágico (Pasárgada, pré-venda) | 299 | F-NOT |
| **VIP** | 350 = 15 dias (780 = 34 dias); +30% MO e XP ao plantar, animais não fogem, sementes exclusivas, 4 descontos por semana, facilitadores, suporte | F-VIP |
| Vostu Pag | R$ 4,99 por 15 MG semanais + tucano | F-NOT |

## Sumidouros de miniouro ✅

- Terra (30 MO por canteiro) e arar (30 MO por canteiro). F-CURIO
- Expansões: 20.000 → 50.000 → … → 1.000.000 → 1.500.000. Ver `08-expansoes-de-terreno.md`.
- Base das construções (galinheiro 50.000), projetos (lago dos hipopótamos 25.000).
- **Coleção Magnata** (até 3,2 milhões por item, XP = 0,3% do preço). Ver `11-conquistas-missoes-e-colecoes.md`.

## Escala e inflação 🔵

- Um jogador de nível 27 tinha ~30 mil MO (IMG-MINIORK). Em 2011–2012, jogadores falavam em 40 milhões de MO e "lucro de 1 milhão por dia" (F-AULA, F-EST). As **construções de animais** viraram a maior renda (estábulo com 20 garanhões negros: 36.000 por colheita a cada 2 dias; toca de coelhos 14.340 por dia), muito acima das plantações (~500 por canteiro em 3 dias).
- A Vostu respondeu com cortes: XP de itens caros caiu, a pata da primavera foi de 3.000 para 250 MO (F-CURIO), e as missões passaram a pedir muita MG (2012–2013).
- Lição: no original **a renda de animais e prédios escalou sem freio** e a de plantação ficou para trás; o fim de jogo virou "encher estábulos" e comprar luxo.

## Como está no Colheita

- Moedinhas e Gemas; sem energia.
- Fazenda nova com 60 moedas; XP `25 × n³`; nível 40 (`data/jogo.json`).
- Gema grátis: 10% de chance ao vender acima de 200 moedas (máximo 1 por dia), roleta de anúncio, roleta de Gemas, passe da Season (`data/monetizacao.json`, `data/season.json`).
- Venda pelo depósito, com bônus da banca (+10%).
- Pacotes de Gemas, assinatura e passe premium em modo simulado (PENDENCIAS 1).
- Simulador de balanceamento com metas de tempo (`tools/balanceamento.py`, `docs/BALANCEAMENTO.md`).

## Diferenças

| Tema | Mini Fazenda | Colheita |
| --- | --- | --- |
| Bônus diário | Escada de 13+ dias que zera se faltar. | Roletas com giro grátis por dia. Sem escada. |
| Gema por nível | 1 MG. | Não. |
| Volta do jogador sumido | 10 MG + prêmios. | Não. |
| Energia | Recurso pago. | Não (decisão do Vitor). |
| Assinatura | VIP com bônus de 30% e conveniências. | Assinatura planejada; Season ignora bônus de assinatura (decisão do Vitor). |
| Renda de fim de jogo | Animais e prédios, sem freio. | Simulada e com metas. |

## Propostas para o Colheita 🟣

1. **Bônus de login em escada de 7 dias** que **não zera** (só pausa) quando o jogador falta: guarda o hábito do original sem punir. Dia 7 com 1 a 3 Gemas. Rodar no simulador antes.
2. **Presente de volta** para quem ficou 7+ dias fora (moedas e sementes da melhor cultura).
3. **1 Gema por nível**, ou Gemas nos marcos de 5 em 5 níveis.
4. **Controlar a renda de animais e prédios desde já**: no simulador, limitar a renda por hora de um estábulo cheio a algo como 1,5× a de plantações do mesmo nível, para não repetir o fim de jogo do original.
5. **Lição do Cavalo de Troia**: item pago caro e sem função vende mal; vender conveniência (máquina, decoração única), não poder.
6. **Lição do VIP**: o "+30% ao plantar" do VIP é exatamente o pagar para ganhar que o Colheita já evita na Season. Manter assinatura em conveniência e cosmético.
