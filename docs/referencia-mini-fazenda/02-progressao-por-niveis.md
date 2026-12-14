# Progressão por níveis

## O que o original fazia

| Fato | Fonte | Confiança |
| --- | --- | --- |
| XP aparece numa barra laranja/amarela com "atual/necessário" e o nível numa estrela. | G-FAQ, IMG-MINIORK | ✅ |
| Nível 27 pedia **35.000 XP acumulados** (a captura mostra 34.430/35.000). | IMG-MINIORK | ✅ (um ponto só) |
| Cada nível dava **1 minigrana**. Era a única minigrana grátis no começo. | G-FAQ, G-ATU | ✅ |
| Subir de nível libera sementes novas (e itens da loja). | G-OQUE, N-REGIAO, G-VIZ | ✅ |
| XP vinha de **arar (1)**, **plantar (1 a 3 por semente)**, colher animais/árvores, adubar vizinhos (1), conquistas, construções e decorações compradas. Comprar decoração dava XP (fardo de feno amarelo: 110 MO e 6 XP). | G-FAQ, G-VIZ, F-CURIO, N-DICASPRA | ✅ |
| **O XP da semente é ganho ao plantar, não ao colher.** | resposta do autor em G-VIZ | ✅ |
| Itens caros davam XP alto e viraram atalho: heliporto (3,2 milhões de MO, 9.600 XP) dava cerca de 1 nível; 720 patos-patonautas (4.000 MO e 250 XP cada) davam ~20 níveis. A Vostu cortou esse XP depois. | F-CURIO, N-DICASPRA | ✅ |
| Hipopótamo Nadador (30 MG) dava 1.500 XP cada vez que era posto para fora da Arca de Noé (nível 18). | N-ATHENNA | ✅ (2014) |
| Em 2011–2012, cada nível pedia **cerca de 9.000 XP**; nível máximo citado **2.000**, com relatos de jogadores acima de 3.000. "Fazendeiro Top" era quem chegava ao máximo. | F-AULA | 🟡 (autora; parece valer para níveis altos) |
| Itens magnatas exigiam **nível 70**. Heliporto: nível 70 (relato). | N-DICASPRA, G-LUXO | ✅ / 🟡 |
| A segunda fazenda (Pasárgada) exigia nível 60+ (relato) ou o Feijão Mágico a 299 MG na pré-venda. | F-PASAR, F-NOT | 🟡 / ✅ |
| A Reserva Natural só ia para quem passava do **nível 20**; cada nível da reserva tinha **3 missões** que davam um filhote. | N-VOSTU | ✅ |

**Níveis em que as sementes abriam** (dez/2009–jan/2010, G-CALC) ✅: nível 0 blueberry, abóbora, soja, pimentão, milho especial; 1 espinafre e trevo; 2 pimenta e bromélia; 3 cenoura; 4 arroz e lírio; 5 alcachofra; 6 abacaxi; 7 uvas; 8 berinjela; 9 trigo; 10 tomate; 11 framboesa e margarida; 12 morango; 13 batata; 14 beterraba, algodão e centeio; … 26 melão e abóbora moranga; 28 kiwi; flores até o nível 75 (dália). Tabela completa em `03-plantacoes-e-sementes.md`.

**Ritmo sugerido pelos blogs** (N-NEW, N-ATHENNA) ✅: blueberry até o nível 4 (ou 12), abóbora do 4 ao 12, algodão do 12 ao 18, morango do 12 ao 20, café no 21, maracujá no 22 para quem tem pouco tempo, melão no 26.

### Estimativa da curva 🔵

Com um ponto só (nível 27 = 35.000 XP) e o "cerca de 9.000 por nível" dos níveis altos, a curva do original parece **quadrática no começo e linear depois**. Por exemplo, 48·n² dá 35.000 no nível 27, e a diferença entre níveis chega a ~9.000 perto do nível 95. É só uma hipótese: não temos outros pontos.

## Como está no Colheita

- XP `25 × n³`, nível máximo 40 (`data/jogo.json`, `niveis`). Metas adotadas (não confirmadas pelo Vitor): nível 5 em ~30 min, nível 40 em ~7 meses para o engajado (`docs/BALANCEAMENTO.md`).
- 10 culturas, liberadas nos níveis 1, 1, 2, 3, 4, 5, 7, 9, 12, 15. Nada novo depois do 15 (limite já apontado no balanceamento).
- Território por estágios: 2, 6, 12 e 20 (`territorio.estagios`).
- XP da cultura é ganho ao **colher**.
- Subir de nível não dá Gema.

## Diferenças

| Tema | Mini Fazenda | Colheita |
| --- | --- | --- |
| Teto | Centenas (até 2.000) com conteúdo até o 75 nas sementes. | 40, conteúdo até o 15. |
| Desbloqueio | 60+ sementes espalhadas até o nível 75; construções por nível (Arca 18, Reserva 20, Lago 23, magnatas 70). | 10 culturas até o 15; construções até o 6. |
| Prêmio por nível | 1 MG. | Nada fixo. |
| Atalho de XP | Comprar decoração cara dava XP alto (virou abuso e foi cortado). | Objetos não dão XP. |
| XP da semente | Ao plantar. | Ao colher. |

## Propostas para o Colheita 🟣

1. **Plano de desbloqueio até o 40**: uma novidade a cada nível (semente, árvore, animal, construção ou decoração), para resolver o "conteúdo depois do nível 15" (PENDENCIAS 8.3).
2. **Prêmio pequeno de Gema por nível** (1 Gema, como o original dava 1 MG): dá destino previsível para Gemas grátis. Precisa passar no simulador de balanceamento.
3. **XP em decoração, com teto**: dar XP ao comprar decoração (ex.: 1 XP por 20 moedas), mas sem o abuso do heliporto, com limite diário de XP vindo de compras.
4. **Manter o XP na colheita** (diferente do original): evita plantar-e-arrancar para farmar XP. Registrar como diferença consciente em `docs/DECISOES.md` se aprovado.
5. **Rever a curva**: `25 × n³` com teto 40 é mais íngreme no fim que o original. Se o teto subir, testar uma curva que fica linear depois de um nível (como o original parece ter feito).
