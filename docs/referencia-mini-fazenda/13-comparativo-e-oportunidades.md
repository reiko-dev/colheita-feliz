# Comparativo geral e oportunidades

Resumo de todos os documentos. Legenda da coluna "Situação": **Existe** (o Colheita já tem, parecido), **Diferente** (tem, mas de outro jeito, às vezes de propósito), **Melhorar** (tem, mas fraco perto do original), **Falta** (não tem).

## Matriz

| Tema | Mini Fazenda (✅) | Colheita hoje | Situação | Doc |
| --- | --- | --- | --- | --- |
| Começo | 400 MO, 5 MG, 4 canteiros, 2 cerejeiras | 60 moedas, terreno vazio | Diferente | 01 |
| Tutorial | Rosinha, 4 passos + missões de abertura | 9 passos em `core/tutorial.gd` | Existe | 01 |
| HUD | Barra de topo, ferramentas, faixa de vizinhos | HUD Modern Organic, speed dial, sem faixa de vizinhos | Melhorar | 01 |
| Níveis | ~70+, 1 MG por nível, XP ao plantar | 40 níveis, `25·n³`, XP ao colher | Diferente | 02 |
| Sementes | 63 sementes, 2 min a 4 dias, apodrecem | 10 culturas, 15 s a 8 h, não apodrecem | Melhorar | 03 |
| Árvores | Frutíferas e ornamentais, colheita periódica | Só decoração | Falta | 04 |
| Animais | Galinhas, vacas, porcos, cavalos, coelhos… + abrigos | Galinheiro; cavalos no PR 67 | Melhorar | 05 |
| Reprodução | Garanhão, ovos misteriosos, raças | Potro do garanhão (PR 67) | Existe (parcial) | 05 |
| Construções | Projetos por materiais, níveis com metas | Obras por etapas (3 prédios) | Existe | 06 |
| Materiais | Presentes, pedidos no feed, MG | Achado, presente, Gemas, pedidos (PR 67) | Existe | 06 |
| Cercas e decoração | Muitas cercas, portões, fardos, caminhos | 8 cercas, ~10 decorações | Melhorar | 07 |
| Liberdade de organização | Grade fixa, mover tudo | Grade de 0,5 m, canteiro livre | **Colheita melhor** | 07 |
| Expansões | Quadrado 12→30, por nível + vizinhos + MO/MG | Casa a casa por nível | Diferente | 08 |
| Máquinas | Trator, plantadeira, colheitadeira com energia | Ferramentas de área por nível, sem energia | Diferente | 09 |
| Vizinhos | Visitar, adubar, presentes, pedidos | Amigos, regar, presentes, pedidos (PR 67) | Existe | 10 |
| Tela de presentes | Lista com "você manda / ganha", "Eu quero" | Design B escolhido, não aplicado | Melhorar | 10 |
| Conquistas | Por atividade, com degraus | 8 trilhas | Existe | 11 |
| Missões | Cadeias com história | Diárias, semanais, mensais | Diferente | 11 |
| Coleções | 13 coleções de achados | Não | Falta | 11 |
| Coleção Magnata | Luxo caríssimo de fim de jogo | Não | Falta | 11 |
| Bônus diário | Escada que zera | Roletas com giro grátis | Diferente | 12 |
| Energia | Recurso pago | Não (decisão) | Diferente (de propósito) | 12 |
| VIP | +30% ao plantar | Assinatura planejada, sem poder na Season | Diferente (de propósito) | 12 |
| Season / ranking | Não | Sim | **Colheita a mais** | — |

## O que o Colheita já faz melhor que o original

- **Liberdade de organização**: grade fina de 0,5 m, canteiro livre, mover tudo e território casa a casa. O original tinha um quadrado que crescia de 2 em 2.
- **Sem pagar para ganhar** em energia, VIP com bônus e expansão por MG.
- **Servidor que confere tudo** (o original sofria com contas falsas e trapaças de presentes).
- **Season e rankings**, que o original não tinha.

## Maiores oportunidades (em ordem sugerida) 🟣

1. **Árvores frutíferas** (doc 04): renda passiva simples, usa o mesmo mecanismo de produção do galinheiro e dos cavalos. Muito pedido no original, nada parecido no Colheita.
2. **Mais conteúdo de 15 a 40** (docs 02 e 03): culturas longas (12 h a 2 d), flores e uma novidade por nível. Ataca a PENDENCIAS 8.3.
3. **Tela de presentes completa** (doc 10): aplicar o design B com "você manda / você ganha", "Eu quero", mimo para quem envia e lista que muda por dia.
4. **Coleções de achados com troféu** (doc 11): reaproveita o achado dos materiais e dá motivo para colher, regar e visitar.
5. **Abrigos com níveis e metas de uso** (docs 05 e 06): estábulo e galinheiro guardam animais, colhem num toque e sobem de nível com materiais + meta.
6. **Bônus de login em escada que não zera** (doc 12).
7. **Máquinas de área sem energia** (doc 09) com garagem.
8. **Portões, fardos e caminhos** (doc 07) para quem gosta de desenhar a fazenda.
9. **Linha Magnata** de fim de jogo (doc 11), com XP baixo e limitado.
10. **Missões em cadeia com história** (doc 11) que terminam num prédio ou animal novo.

## O que não trazer (lições do original)

- Energia paga, fuga de animais, apodrecimento obrigatório, pular etapa com Gemas, venda e troca livre de presentes, item pago sem função (Cavalo de Troia), XP alto em itens caros (heliporto), renda de animais sem freio.

## Decisões que dependem do Vitor

- Apodrecimento suave opcional (doc 03): muda o tom "cozy".
- Começar com algo pronto e mais moedas (doc 01).
- Amigos como atalho para expansão (doc 08).
- Gema por nível e escada de login (doc 12): passar no simulador.
- Ovo surpresa e chances visíveis (doc 05): conferir ECA Digital (PENDENCIAS 5.1).
