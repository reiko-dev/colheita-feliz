# Fazenda inicial, tutorial e HUD

## O que o original fazia

### Fazenda inicial

| Fato | Fonte | Confiança |
| --- | --- | --- |
| Em dez/2009 o jogador começava com **400 miniouros e 5 minigranas**, **4 canteiros** (um já com blueberry pronto para colher), **2 cerejeiras** e uma **cabana de descanso**. | G-OQUE | ✅ |
| Havia um "sorteio diário" de 80 miniouros; com ele, o começo somava 480 miniouros. Em ago/2010 virou o bônus diário em escada (ver `12-economia-e-balanceamento.md`). | G-OQUE, G-BONUS | ✅ |
| Em 2013 a fazenda nova já vinha com celeiro, casa, caminhão, cercas de madeira, galinha com pintinho, ovelhas num cercado, cavalo com potro, macieiras e alguns canteiros. | IMG-TUT | ✅ (captura) |
| O nome da fazenda era o primeiro nome do perfil ("Fazenda de ELIANE"). | G-FAQ, IMG-TUT | ✅ |

### Tutorial

Em 2013 o tutorial era guiado pela personagem **Rosinha** (fazendeira loira de chapéu), com balão "Passo N de 4" no canto inferior esquerdo e uma seta amarela grande apontando o alvo na fazenda ou no HUD (IMG-TUT, F-INICIO):

1. "Colha 3 campos de Cenoura Orgânica!" (seta sobre o canteiro maduro, que brilha em verde).
2. "Colha 1 Ovelha e 1 Cavalo!" (seta sobre o animal).
3. "Prepare suas terras!" (seta sobre a ferramenta pá no HUD).
4. "Plante campos de Cenoura Orgânica!" (o canteiro alvo fica com contorno verde).

Depois do tutorial, uma cadeia de **missões de abertura** em janelas modais, todas com a Rosinha, um título grande, um item com contador "0/N", uma frase de ajuda que diz qual botão usar e o botão **Aceitar** (IMG-MISS):

| Missão | Pede | Ensina |
| --- | --- | --- |
| Primeiros passos | "Cave 5 campos" (0/5) | usar a **Pá** da barra de menu |
| Organize seus campos | "Mova 1 campo" (0/1) | a ferramenta **Mover**: canteiro se move livremente |
| Cores em sua fazenda | "Compre 5 Fardos de Feno Azul" (0/5) | comprar decoração em série, "sem voltar à MiniLoja" |
| Presenteie seus vizinhos | "Envie uma Tábua de presente" (0/1) | a seção **Presentes**: escolher o item e o destinatário |
| (outras pelos nomes dos arquivos) | "missão personalizar a mf", "missão continue cavando", "caixa misteriosa", "aprisco cumprida" | personalizar, expandir campos, abrir caixa-surpresa, primeira construção |

A conclusão abria a janela **"Parabéns! Você foi recompensado: Super Milionário"** com 1.000 miniouros e 50 XP e o botão **Compartilhar** (IMG-MISS). ✅

Em 2009–2010 não havia tutorial guiado: os blogs ensinavam "clique no canteiro e aparece 'clique para arar'", "compre a semente na loja e clique nos canteiros", "para remover, clique na pá e no canteiro" (N-NEW, G-OQUE). ✅

### HUD

Duas capturas permitem descrever o HUD com segurança.

**Orkut, c. 2010–2011 (IMG-MINIORK)** ✅

- Canto superior esquerdo: barra de XP com o número "34430/35000" e uma estrela grande com o nível (27); abaixo, "Fazenda de <nome>" e um balão de recados.
- Lateral esquerda: coluna de ícones de missões/eventos (galinha com selo "Novas!", pássaro, pato), um por missão ativa.
- Topo central: miniouros (moeda dourada) e minigranas (nota verde).
- Canto superior direito: botão "Adicionar miniouro & minigrana" (loja de dinheiro real).
- Rodapé esquerdo: **barra de vizinhos** de madeira, com espaços "Adicionar vizinho", cartões com foto, estrela de nível, nome e XP de cada vizinho, e setas para rolar (uma, e "pular para o fim").
- Rodapé direito: botão grande **Loja**; grade 3 × 2 de ferramentas (seta/mão, enxada, pá; depósito/baú, **presentes com selo de quantidade (25)**, celeiro); acima, botões pequenos de zoom +, zoom −, tela cheia e olho (esconder objetos).

**Facebook, 2013 (IMG-TUT)** ✅

- Mesma estrutura. Novidades: botão **"Ver+"** com prancheta no lado direito (lista de missões), "MiniLoja" no alto à direita, banner de parceiro (Netflix) à esquerda.
- No rodapé, entre os vizinhos e a loja, um cartão **"Eu quero:"** com o avatar do jogador e o item desejado (lista de desejos) e a estrela de nível.
- Ferramentas: seta, pá, capacete de obra (construções); medalha (conquistas), presentes com selo, celeiro (depósito); ícones de som e música acima do zoom.

### Outras observações

- Os objetos podiam ser **girados** pelo menu do clique ("girar"). G-FAQ ✅
- Havia **tela cheia** com zoom desde jun/2010, ligada à expansão 22x22 (a fazenda ficou grande demais para a janela). G-INICIO ✅
- Dica clássica: "prender o fazendeiro" com fardos de feno em volta, porque ele precisava andar até cada canteiro e isso atrasava. G-10DICAS ✅; "use 3 fardos de feno para o fazendeiro trabalhar mais rápido". G-INICIO ✅ (O avatar andava até o canteiro, como no Colheita.)

## Como está no Colheita (main, 2026-12-14)

- Fazenda nova: 60 moedas, nenhuma semente, nenhum tile; o jogador põe o primeiro canteiro onde quiser (`data/jogo.json`, `docs/DECISOES.md` "Sem lote pronto").
- Tutorial de 9 passos (`core/tutorial.gd`): terra, plantou, colheu, vendeu, comprou, missões, construções, roleta (só online), expandiu. Painel em pílula "Primeiros passos N de M" com botão Pular (`ui/painel_do_tutorial.gd`); dá para rever em Opções.
- HUD "Modern Organic": perfil com nível, XP e moldura no alto à esquerda (PR 64), moedas e Gemas, Feirinha, speed dial com as ações (PR 55/69), missões, amigos, depósito, roleta, Season.

## Diferenças

| Tema | Mini Fazenda | Colheita | Leitura |
| --- | --- | --- | --- |
| Primeiro minuto | Fazenda já viva (casa, animais, árvores, algo pronto para colher). | Terreno vazio e 60 moedas. | O original dá uma colheita na primeira ação; o Colheita pede plantar e esperar. |
| Guia | Personagem fixa (Rosinha) com seta no alvo, depois missões com "0/N" e "Aceitar". | Pílula de progresso e balões, sem personagem. | Falta um rosto e a seta no alvo. |
| Missões de abertura | Ensinam Mover, decorar e **presentear**. | Não ensinam presentear nem mover. | O social entra cedo no original. |
| Recompensa final | Janela "Parabéns" com prêmio e "Compartilhar". | Snackbar de conclusão. | Falta o momento de celebração. |
| Vizinhos no HUD | Barra fixa no rodapé, sempre visível, com "Adicionar vizinho". | Dentro da janela Amigos. | No original o social é o HUD. |
| Lista de desejos | Cartão "Eu quero:" visível para os vizinhos. | Não existe (o "Pedir aos amigos" do PR 67 é por material de obra). | Ver `10-social-vizinhos-e-presentes.md`. |

## Propostas para o Colheita 🟣

1. **Começar com algo pronto**: 2 canteiros de milho já maduros e uma árvore frutífera, para a primeira ação ser colher (o Colheita já tem a regra de "colher deixa sem arar", que ensina o ciclo logo em seguida).
2. **Guia com personagem própria** (não a Rosinha): uma vizinha do Colheita com balão e uma seta 3D quicando sobre o alvo. Reaproveita `core/tutorial.gd`; muda só a apresentação.
3. **Missões de abertura em cadeia** depois do tutorial, no formato "título + item + 0/N + frase de qual botão usar + Aceitar", incluindo "Mova 1 canteiro", "Ponha 5 decorações" e "Mande 1 presente".
4. **Janela de celebração** ao fim do tutorial e em marcos (nível, conquista), com botão de compartilhar (link de convite).
5. **Faixa de vizinhos recolhível** no rodapé, com o cartão do próprio jogador ("Eu quero: …") e um espaço "Convidar". No celular, uma aba que puxa para cima.
