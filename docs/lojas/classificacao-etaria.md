# Classificação etária (questionário IARC) e público-alvo

A Google Play usa o questionário da IARC, que gera ao mesmo tempo a classificação do Brasil (ClassInd), ESRB, PEGI, USK e outras. A App Store tem questionário próprio, com perguntas parecidas. Respostas abaixo para o jogo como está nas Fases 1A a 3.

## Respostas sugeridas (Play Console > Classificação do conteúdo)

| Tema | Resposta | Por quê |
| --- | --- | --- |
| Categoria | Jogo | |
| Violência | Não | Só plantar, colher e construir. A foice é ferramenta de colheita, sem uso contra personagens |
| Medo / terror | Não | |
| Sexualidade, nudez | Não | |
| Linguagem imprópria | Não | Textos do jogo são nossos. Apelidos são do jogador, ver "Interação" |
| Drogas, álcool, tabaco | Não | Nenhuma cultura ou item faz referência a isso. Conferir se entrar uva/vinho, cana/cachaça etc. |
| Jogo de azar simulado | Não | Não há cassino, cartas ou apostas. A roleta dá itens do jogo, nunca dinheiro. **Ver nota da roleta paga abaixo** |
| Usuários interagem | Sim | Pedidos de amizade, visitas, ajudas e presentes. Não há chat, voz ou imagem |
| Compartilha localização com outros usuários | Não | |
| Compras digitais | Sim | Gemas, passe premium e assinaturas |
| Itens aleatórios comprados (loot box) | **Depende da roleta paga**. Hoje: Não (só a roleta de anúncio, grátis). Se a roleta paga em Gemas entrar: Sim | |
| Anúncios | Sim (declaração separada em "Anúncios") | Só recompensados, opcionais |

**Resultado esperado**: ClassInd **Livre (L)**, PEGI 3, ESRB E (Everyone), USK 0, com os descritores "Compras no jogo" e "Usuários interagem" (e "Inclui itens aleatórios", se a roleta paga entrar). Na App Store, 4+.

## Público-alvo (Play Console > Público-alvo e conteúdo)

Esta é uma **decisão do Vitor** e muda bastante coisa:

- **Todas as idades (inclui menores de 13)**: o app entra no programa Famílias da Google. Exige SDK de anúncio certificado para Famílias, sem anúncio personalizado, sem ID de publicidade de crianças, e revisão mais rígida. Também deixa claro que o jogo é "direcionado a crianças" para o ECA Digital.
- **13 anos ou mais**: evita o programa Famílias. Mesmo assim o jogo continua "acessível por menores" para o ECA Digital (adolescentes), então as regras brasileiras abaixo valem de qualquer jeito.
- **18+**: não combina com o jogo nem com a classificação Livre.

Recomendação técnica: declarar **13+** na Play e tratar o jogo como acessível a adolescentes (anúncios não personalizados para menores, compras com controle parental da loja, sem caixa de recompensa paga). Confirmar com o advogado.

## ECA Digital (Lei 15.211/2025, em vigor desde 17/03/2026)

Pelo que as análises publicadas dizem (conferir no texto da lei):

1. **Caixas de recompensa** (loot boxes; definição no art. 2º, IV, vedação no art. 20, conferir no texto oficial) ficam proibidas em jogos direcionados a crianças e adolescentes ou acessíveis por eles. A **roleta paga em Gemas** (PR 8: Gemas compradas com dinheiro, prêmio sorteado, chances na tela, 1 giro grátis por dia e custo crescente) tem alto risco de se enquadrar. Ela desliga por configuração em `data/monetizacao.json` (`roleta_gemas.ligada`). A roleta de anúncio é grátis para o jogador, risco menor, mas também precisa de parecer.
2. **Verificação de idade** eficaz e **supervisão parental ativada por padrão** para produtos acessíveis a menores.
3. **Interação entre usuários** bloqueada por padrão até o consentimento dos pais, com moderação ativa. O jogo não tem chat, mas tem amizades, visitas e presentes, e apelido livre.
4. Proibido perfilar menores para publicidade: anúncio só não personalizado para menores.
5. Fiscalização pela ANPD, multa de até 10% do faturamento no Brasil ou R$ 50 milhões por infração.

Fontes: [Congresso em Foco, 17/03/2026](https://www.congressoemfoco.com.br/noticia/117235/eca-digital-entra-em-vigor-o-que-muda-com-a-nova-lei), [ConJur, 22/10/2025](https://www.conjur.com.br/2025-out-22/impactos-do-eca-digital-no-segmento-de-jogos-eletronicos/), texto oficial em [planalto.gov.br](https://www.planalto.gov.br/ccivil_03/_ato2023-2026/2025/lei/L15211.htm).

Isto não foi implementado neste PR: depende do parecer jurídico e de decisões de produto (público-alvo e roleta paga).
