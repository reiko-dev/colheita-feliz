# Expansões de terreno

## O que o original fazia

- Dentro da área, **cada canteiro novo custava 30 MO** (enxada). A expansão aumentava a **área** onde se podia pôr coisas. G-FAQ ✅
- Expansões eram compradas na loja, aba Expansão, **em ordem** (precisava da anterior). Com MO exigiam **um número mínimo de vizinhos**; com MG, não. G-ATU ✅
- A área de fora da fazenda ficava visível e a fazenda cresceu tanto que veio a **tela cheia com zoom** (22x22) e reclamações de não alcançar as bordas sem monitor grande. G-INICIO, G-GRANJA ✅

| Expansão | Tamanho (canteiros) | Preço MO | Preço MG | Vizinhos (com MO) | Quando | Fonte |
| --- | --- | ---: | ---: | ---: | --- | --- |
| (inicial) | 12 × 12 | — | — | — | 2009 | N-DICASPRA ✅ |
| Roça | 14 × 14 | 20.000 | — | — | dez/2009 | G-FAQ, G-ATU ✅ (resposta do autor) |
| Chácara | 16 × 16 | 50.000 | — | — | dez/2009 | G-ATU ✅ (resposta do autor) |
| Sítio | 18 × 18 | — | — | — | liberada no beta (2010) | G-ADUB ✅ |
| (20 × 20) | — | — | — | — | — | sem fonte |
| — | 22 × 22 | — | — | 30 | jun/2010 | G-GAL ✅, G-LUXO 🟡 |
| Minifúndio | 24 × 24 | 1.000.000 | 40 | 55 | ago/2010 | G-LUXO ✅ (vizinhos 🟡) |
| Granja | 26 × 26 | 1.500.000 | 50 | 65 | out/2010 | G-GRANJA ✅ |
| Cabanha | 28 × 28 | — | — | — | anunciada out/2010 | G-GRANJA ✅ |
| (máxima) + Prefeitura | 30 × 30 | — | 100 (relato de quem pagou) | — | out/2011 | F-MES ✅ |

- "Para ter todas as expansões, cerca de **90 vizinhos**"; "50 amigos com Mini Fazenda liberam todas" (2010). F-AULA ✅, N-DICASPRA ✅ (números de épocas diferentes)
- A **Prefeitura** só abria depois da 28 × 28 instalada. F-MES ✅
- **Pasárgada** (fev/2012): uma **segunda fazenda** separada, aberta pelo Feijão Mágico (299 MG na pré-venda, depois ~30 MG na loja de upgrades ou por missões diárias), com construções, animais e projetos exclusivos; viaja-se clicando no feijão; dá para visitar a Pasárgada do vizinho. Uma terceira fazenda foi anunciada. F-PASAR, F-NOT, F-DICAS, F-AULA ✅
- Missões pediam muita terra: "pelo menos 180 campos". F-AULA ✅

## Como está no Colheita

- Território por **casa** (2 × 2 m): começa com 6 × 6 casas; estágios Quintais vizinhos (nível 2, 12 × 12), Pequeno sítio (6, 16 × 16), Propriedade rural (12, 20 × 20), Grande fazenda (20, 24 × 24) (`data/jogo.json`, `territorio`).
- Preço da casa cresce com o total já comprado (`4 × (1 + k/12)^3,3`), 15% de desconto no bloco. O jogador cresce para onde quiser, encostado na área.
- Nada exige amigos.

## Diferenças

| Tema | Mini Fazenda | Colheita |
| --- | --- | --- |
| Unidade | Quadrado inteiro de N × N. | Casa a casa, em qualquer direção. Mais livre. |
| Tamanho final | 30 × 30 = 900 canteiros (+ Pasárgada). | 24 × 24 = 576 casas. |
| Porta de entrada | Vizinhos (ou MG). | Nível. |
| Marcos com nome | Roça, Chácara, Sítio, Minifúndio, Granja, Cabanha. | Quintal, Quintais vizinhos, Pequeno sítio, Propriedade rural, Grande fazenda. Já parecido. |
| Segunda fazenda | Pasárgada. | Não. |
| Prédio-marco | Prefeitura no fim. | Não. |

## Propostas para o Colheita 🟣

1. **Amigos como atalho, não como portão**: cada estágio libera por nível **ou** por nível menor + N amigos ativos (ex.: Pequeno sítio no nível 6 ou no 4 com 3 amigos). Resgata o social sem travar quem joga sozinho.
2. **Prédio-marco por estágio** (placa com o nome da propriedade, depois uma sede, por último uma "prefeitura"/cooperativa) como recompensa visual do território completo.
3. **Segunda área temática** (ilha, serra) como conteúdo de longo prazo depois do nível 30, com culturas e animais próprios. Só faz sentido depois de o jogo ter mais conteúdo.
4. **Manter a compra casa a casa**: é a maior liberdade de organização que o original não tinha.
