# Vizinhos, presentes e ajuda entre jogadores

Esta parte responde também à dúvida do thread "Repaginar a aba de presentes", que não tinha achado prints da tela de presentes. **As fontes cobrem em parte**: há capturas da escolha de presente, da aba de amigos, do cartão "Eu quero:" e da missão que ensina a presentear. **Não** achamos print da caixa de presentes recebidos nem da lista de desejos aberta.

## O que o original fazia

### Vizinhos

- Vizinho = amigo do Orkut (depois Facebook) que também joga; entrava por **convite**. A barra de vizinhos ficava **sempre no rodapé**, com foto, nível e XP de cada um, e espaços "Adicionar vizinho" / "Convidar". IMG-MINIORK, IMG-TUT, F-AULA ✅
- Recomendação de 2010: no máximo 120 vizinhos (o jogo ficava lento) e remover os inativos. G-10DICAS ✅. "Vizinhos fantasmas" (que saíram do jogo) só saíam removendo todos; o evento do **Carteiro** (set/2011) os revelou. F-AULA, F-MES ✅
- Vizinhos destravavam expansões por MO (30, 55, 65… até ~90). Ver `08-expansoes-de-terreno.md`. ✅
- Não dava para **roubar** do vizinho (diferente do Colheita Feliz da Mentez). G-FAQ ✅
- **Recados** na fazenda do vizinho (jan/2010). G-INICIO ✅

### Ajudar na visita

| Fato | Fonte | Confiança |
| --- | --- | --- |
| Visitar e **adubar** canteiros do vizinho: **5 canteiros por dia** (por vizinho). | G-ADUB | ✅ |
| Quem aduba ganha **8 MO e 1 XP por canteiro**; o dono ganha **1 XP ao colher** o canteiro adubado. Estrelas aparecem sobre a plantação adubada; o mouse mostra quem adubou. | G-ADUB, G-VIZ | ✅ |
| Adubar 5 campos pode render **até 3 itens perdidos** (materiais, itens de missão como a rainha formiga, o Tratador, energia). Alguns itens aparecem só uma vez por dia. | F-AULA, N-NOSSA, F-CURIO, G-TRAT | ✅ |
| Havia limite de visitas consecutivas. | F-AULA | ✅ |
| Penas de evento eram achadas adubando e trocadas por filhotes. | N-NEW | ✅ |

### Presentes

| Fato | Fonte | Confiança |
| --- | --- | --- |
| Troca de presentes desde 17/12/2009. No começo os presentes eram só decoração. | G-FAQ | ✅ |
| O fluxo: abrir **Presentes**, **escolher o item**, depois **escolher o destinatário** (missão "Presenteie seus vizinhos": "Envie uma Tábua de presente"). | IMG-MISS | ✅ |
| A tela de escolha mostrava cartões verdes lado a lado com o item e um botão de rádio: **"você presenteia Torcedora da Paz" / "você ganha 10 XP"**, "você presenteia Torcedor Super Fã" / "você ganha Carga Pequena". Ou seja, **mandar presente também premiava quem mandava**. | IMG-PRES | ✅ |
| A lista de amigos tinha a aba **"Amigos com MiniFazenda"** e uma busca "Procurar amigos". | IMG-PRES | ✅ |
| **Caixa de presentes com limite de 30**. A dica era mandar para 30, abrir os recebidos e repetir. | G-PRES, N-DICASPRA | ✅ |
| Presentes podiam ser **vendidos** por MO (fonte de renda), **guardados** ou **colocados** na fazenda. Favos rendiam 500 MO. | G-OQUE, N-NEW, F-DICAS | ✅ |
| A lista de presentes grátis mudava com eventos (materiais de obra, sela, ferradura, torcedores, árvores, animais, cercas, floreiras). | G-INICIO, F-LISTA, F-EST | ✅ |
| O cartão **"Eu quero:"** no rodapé mostrava o item que o jogador queria; na lista de presentes, buscar pelo nome do item mostrava **quem o desejava**. A seleção em massa tinha bug. | IMG-TUT, F-AULA | ✅ |
| **Pedidos pelas atualizações do Orkut**: "Estou organizando uma torcida na minha fazenda! Quer me enviar um torcedor e ganhar um bônus?"; o primeiro vizinho a clicar ganhava prêmio. O mesmo valia para materiais ("Pedir Mais"). | G-PRES, G-INICIO, G-GAL | ✅ |
| Facebook (2011–2012): mandar até **5 energias por dia** a amigos; mandar presente a quem não está no círculo; caixas de presente e cartões de Natal. | F-MES | ✅ |
| Proibido mandar MG a si mesmo por conta falsa (jan/2013). | F-AULA | 🟡 |

### Outras formas de social

- **Trocas de animais** entre vizinhos; ter só garanhões e cavalos negros dava "prestígio" nas trocas. F-ESTAB ✅
- **Fazenda fake** (segunda conta) para "arrendar" sementes e animais e ativar fábricas. F-AULA ✅ (comportamento de jogadores, não recurso oficial)
- **Comunidades e blogs** organizavam pedidos de vizinhos, concursos de fazenda bonita, códigos de pedido. F-COD, N-CONCURSO ✅
- **Álbum de figurinhas** completado com ajuda de amigos (out/2011). F-MES ✅
- **Visitar Pasárgada** do vizinho (opções "Visitar", "Pasárgada", "Enviar presentes" no cartão do vizinho). F-PASAR ✅

## Como está no Colheita

- Amigos: máximo 50, até 20 pedidos pendentes (`data/social.json`).
- **Regar** na visita: adianta 10% do tempo restante; 20 por dia, 5 por fazenda, 3 por planta; 1 XP.
- **Presente**: 2 sementes + 2 materiais escolhidos por quem manda; 1 por amigo por dia; caixa com limite de 20.
- **Meta coletiva** semanal entre amigos (não existia no original).
- **Pedir aos amigos** (PR 67, aberto): 1 pedido por material por dia, cada amigo manda 1 grátis, até 10 respostas.
- Visual escolhido para a aba: **B – "Vizinhança"** com abas Presentes / Pedidos / Amigos (thread "Repaginar a aba de presentes"); ainda não aplicado.

## Diferenças

| Tema | Mini Fazenda | Colheita |
| --- | --- | --- |
| Onde fica o social | No HUD, sempre. | Numa janela. |
| Ajuda na visita | Adubar: 8 MO + 1 XP para quem ajuda, 1 XP para o dono, chance de item perdido. | Regar: adianta 10%, 1 XP. Sem item perdido. |
| Presente | Escolhido numa lista grande e variada; **quem manda ganha algo**; caixa de 30; dá para vender. | Fixo (sementes + materiais), quem manda não ganha nada, caixa de 20. |
| Lista de desejos | "Eu quero:" visível e pesquisável. | Só pedido de material (PR 67). |
| Pedido público | Link no feed do Orkut; primeiro a clicar ganha bônus. | Não há feed. |
| Troca | Trocas informais de animais. | Não. |
| Social coletivo | Não havia. | Meta coletiva (vantagem do Colheita). |

## Propostas para o Colheita 🟣

Pensadas para encaixar na aba "Vizinhança" (B) já escolhida.

1. **Quem manda presente ganha um mimo** (ex.: 5 XP ou 10 moedas), como o "você presenteia X / você ganha Y". Incentiva o envio diário sem depender de retribuição.
2. **Lista de presentes variada e rotativa**: 6 a 8 itens grátis por dia (muda de semente, material de obra, fardo de feno, flor, item de evento). Cada cartão mostra "você manda" e "você ganha".
3. **"Eu quero"**: cada jogador escolhe 1 a 3 itens da lista; os amigos veem no cartão dele e em "Pedidos". Junta com o "Pedir aos amigos" do PR 67.
4. **Item perdido na visita**: regar tem chance de achar um material ou item de coleção (com limite diário). Dá motivo para visitar.
5. **Ajuda que rende para os dois**: o dono ganha +1 XP na colheita do canteiro regado (como o adubo).
6. **Convite com recompensa e link compartilhável** (o "feed do Orkut" de hoje é WhatsApp): "Me ajuda com 3 tábuas?" abre o jogo direto no pedido.
7. **Faixa de vizinhos no HUD** (ver `01-inicio-tutorial-e-hud.md`).
8. **Não** trazer venda de presente nem troca livre entre contas: abre caminho para contas falsas (o "fake" do original). Se houver troca, só de itens sem valor em moedas.
