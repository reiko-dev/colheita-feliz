# Decisões técnicas da Fase 1A

Cada seção diz o que foi decidido e por quê. Os números de balanceamento estão na última seção.

## Sem lote pronto

O jogador coloca cada tile na casa que quiser, dentro da área jogável. Por isso:

- "A partida começa com 4 tiles" deixou de valer: a partida começa sem tile nenhum, e colocar terra é livre.
- "Preparar o solo" é o ato de colocar o tile.

É regra do Vitor, dono do projeto.

## As seis culturas ficam

O plano da fase pedia só o milho. Milho, cenoura, alface, tomate, morango e abóbora já estavam prontas antes da fase e continuam no jogo. Tirar cinco culturas seria trabalho a mais sem ganho.

## Testes com runner próprio

- `tests/run_tests.gd` cobre as regras puras (`core/`) e os dados (`data/`).
- `tests/cena_quintal.gd` abre a cena do quintal e roda o jogo de ponta a ponta, sem mouse.

Não usamos o GUT para o projeto não depender de addon. Os dois rodam com `godot --headless`:

```sh
godot --headless --path . -s tests/run_tests.gd
godot --headless --path . -s tests/cena_quintal.gd
```

Os dois saem com código 1 se alguma verificação falhar.

## Farm é o serviço único das operações econômicas

Moedas, sementes, colheita e XP só mudam em `core/farm.gd`. A cena só pede e mostra.

- **Consulta e aplicação.** Cada ação tem `pode_...` (só consulta) e a função que aplica. Ambas devolvem `{"ok", "motivo"}`. O motivo é uma constante `RECUSA_*`.
- **Id de operação.** As operações econômicas aceitam `id_op` (colocar terra, comprar semente, plantar, colher, vender, vender tudo, comprar terreno). A cena gera um id novo por ordem da fila.
- **Idempotência.** Se o `id_op` já foi aplicado, a função não muda nada e devolve `{"ok": true, "repetida": true}`. Recusa não grava o id, então ele continua livre. Sem id (vazio), toda chamada vale.
- **Histórico.** Cada operação aplicada entra em `historico` com id, tipo, instante e os valores. Ficam as últimas 120 transações (`LIMITE_DO_HISTORICO`).
- **Ids guardados.** Os últimos 400 ids ficam em `_operacoes` (`LIMITE_DE_OPERACOES`). Eles vão no save, então repetir uma operação depois de reabrir o jogo também não aplica de novo.
- Mover e excluir tile não têm `id_op` nem histórico. Não mexem em moedas, sementes, colheita.

## Tempo por timestamp

O relógio do jogo é a hora do sistema (`Time.get_unix_time_from_system()`). O crescimento é calculado a partir de um instante guardado (`plantado_em`), nunca de contador em memória. Por isso a planta amadurece com o jogo fechado.

Consequência conhecida: mudar o relógio do aparelho adianta o crescimento. Isso só se resolve com o servidor, na Fase 1B.

## Save

- `SaveRepository` (`core/save_repository.gd`) é só o contrato: `carregar`, `salvar`, `apagar`. A cena não sabe onde o save mora.
- `LocalSaveRepository` (`services/local_save_repository.gd`) grava em `user://save.json`. Escreve primeiro em `save.json.tmp`. Se já existe um save, ele vira `save.json.bak`, e só então o temporário assume o nome definitivo. Se o principal não abrir, vale a cópia `.bak`. No Web, `user://` fica no armazenamento do navegador.
- `SaveData` (`core/save_data.gd`) define o formato `{"versao", "salvo_em", "fazenda", "sessao"}`. `SaveData.VERSAO` hoje é 1. Para mudar o formato, suba a versão e acrescente o trecho em `SaveData._passo`: um save antigo passa por todos os passos, um de cada vez. Save de versão mais nova que a do jogo é recusado.
- Salva depois de cada operação aplicada e ao fechar a janela, sair do aplicativo ou mandá-lo para o fundo (`NOTIFICATION_WM_CLOSE_REQUEST`, `APPLICATION_PAUSED`, `WM_GO_BACK_REQUEST`, `APPLICATION_FOCUS_OUT`).
- Ao carregar, `Farm.carregar` descarta o que não existe mais nas regras (cultura ou terreno removido, casa fora da área) e usa o valor de fazenda nova para campo que falta.

## Área jogável, cerca e chão

- A área jogável é a união de terrenos, cada um um retângulo de casas. O terreno inicial é 6 x 6 em (0, 0). Os quatro terrenos à venda (leste, sul, oeste, norte) ficam em `data/jogo.json`, em `expansao.terrenos`. Um terreno só pode ser comprado se encostar num lado de um terreno que o jogador já tem.
- A cerca (`game/world/cerca.gd`) segue o contorno da união. Postes e tábuas são dois MultiMesh, então a cerca custa duas chamadas de desenho, seja qual for o tamanho. Comprar terreno só chama `montar` de novo.
- O chão (`shaders/solo_e_grama.gdshader`) lê uma máscara: canal R é a terra (onde há tile) e canal G é o terreno do jogador. Fora do canal G o chão fica sem cor e com névoa, com a divisa irregular. É assim que os terrenos à venda aparecem dessaturados e ganham cor na compra.

## Caminho do personagem

`core/caminho.gd` busca o caminho na grade, em 8 direções, sem cortar a quina de casa bloqueada. Casa com plantação bloqueia. As pontas do caminho sempre valem. Depois de achado, o caminho é encurtado: o personagem pula para o ponto mais distante que alcança em linha reta, sem pisar em casa bloqueada. `Caminho.rota_curta` ordena as casas do "Colher tudo" pela mais perto da última.

## Colheita que não cabe é recusada inteira

Se a colheita de um tile não cabe no depósito, `pode_colher` recusa com `deposito_cheio`. A planta continua madura no tile e nada se perde. Não existe colheita parcial. Capacidade 0 em `data/jogo.json` quer dizer sem limite.

## Depósito como construção

Pedido do Vitor em 2026-12-03. O depósito deixou de ser só um número e virou uma construção no quintal.

- Ocupa `tamanho` casas (2 x 2) a partir de `canto_inicial`, em `economia.deposito` de `data/jogo.json`. Nessas casas não entra tile e o personagem desvia.
- O jogador muda a construção de lugar com a ferramenta Mover: toca no celeiro e depois na casa de destino. Ela muda na hora, sem custo. Precisa de casas da área sem terra.
- Tocar no celeiro com qualquer outra ferramenta abre a janela do depósito. O botão do HUD continua abrindo também.
- Cada nível tem `capacidade` e `moedas`. Melhorar gasta as moedas do nível seguinte, é idempotente (`id_op`) e entra no histórico como `melhoria_do_deposito`.
- Save antigo, sem o depósito: ele entra no canto inicial ou, se ali tem tile, na primeira posição livre. Sem nenhuma posição livre, fica no canto inicial e os tiles debaixo dele saem.
- Sem `tamanho` na configuração, o depósito não ocupa casa nenhuma e vale a `capacidade` antiga. Os testes das regras usam isso.

O celeiro (`game/world/celeiro.gd`) usa três modelos do Tripo: o pequeno no nível 1, o médio nos níveis 2 e 3 e o grande do 4 em diante. Os maiores passam um pouco das 2 x 2 casas, para o prédio crescer a cada troca.

## Sem Vigor

O Vitor decidiu em 2026-12-03 que o jogo não tem Vigor. Colocar terra é livre e a expansão custa moedas e nível. O "Prompt 1A" original pedia Vigor, e essa parte não vale mais. Saves antigos com `vigor` e `vigor_em` continuam carregando: os campos são ignorados.

## Arrastar a semente

No seletor de sementes, apertar e arrastar leva a semente até os tiles. Ela planta em cada tile vazio por onde passa, com a mesma regra do toque, então a fila e a quantidade de sementes são respeitadas. Arrasto curto (menos de 14 px) continua valendo como toque no botão.

## Textos num arquivo só

Tudo o que o jogador lê está em `data/textos.json`, por seção. `Textos.t("secao.chave", valores)` devolve o texto e aplica os valores com `%`. Singular e plural são chaves separadas e a escolha fica no código. Nomes de cultura, de ação e de terreno continuam em `data/culturas.json` e `data/jogo.json`.

## Personagem, celeiro e cenário do Tripo

Gerados no Tripo em 2026-12-03 a partir de texto, com aprovação do Vitor. A lista está em `assets/MANIFESTO.md`.

- **Personagem** (`game/player/farmer.gd`): um modelo com esqueleto e seis clipes (parado, andar, enxada, plantar, colher, carregar). Os clipes têm de 6 a 20 s e as ações do jogo duram até 1,5 s, então cada ação toca só um trecho (`INICIO`). O clipe "enxada" não é usado, porque nele o personagem trabalha deitado no chão: preparar a terra usa um trecho do clipe de plantar, com a enxada na mão. As ferramentas continuam feitas por código, presas ao osso da mão direita.
- **Cenário** (`game/world/cenario.gd`): flores, pedras, arbustos, árvores, pinheiros e tocos, um MultiMesh por tipo. O pinheiro veio laranja do Tripo e a textura foi recolorida para verde.
- **Fases das culturas**: broto e jovem próprios para as seis culturas, em `data/culturas.json`.
- **Texturas**: importadas com no máximo 1024 px e WebP com perda (qualidade 0,8), nos `.import`. Sem isso o build Web passava de 70 MB com gzip.

## Cena principal com nome antigo

A cena principal continua em `game/testes/teste_inicio.tscn` (`run/main_scene` em `project.godot`). Renomear fica para depois, para não misturar com esta entrega.

## Números

Os números do jogo estão em `data/` e a planilha que os explica é `docs/ECONOMIA.md`, gerada por `tools/economia.py`. O porquê dos números e a simulação de cada tipo de jogador estão em `docs/BALANCEAMENTO.md`, gerado por `tools/balanceamento.py`. Este arquivo não repete tabelas de balanceamento: elas ficavam velhas.

## Fase 2: território por casa

A área do jogador é um conjunto de casas, não mais uma lista de retângulos. Um bloco é só um jeito de comprar várias casas de uma vez, com desconto. O preço da casa sobe com o total de casas compradas, não com a posição, então não existe casa "cara" e casa "barata": o jogador cresce para onde quiser.

Um estágio é liberado por nível. Dentro do estágio liberado, a casa precisa encostar na área.

## Fase 2: construções e decorações são a mesma coisa

Para a regra, banca, poço, galinheiro e enfeite são todos "objetos": têm tamanho em casas, giro em quartos de volta, preço, nível e limite. O que muda é o campo `efeito` ou `producao` em `data/construcoes.json`. Comprar põe nos guardados; colocar, mover e guardar não custam nada. Assim o modo de edição é um só.

O efeito só vale com o objeto no terreno. Guardado, não rende.

## Fase 2: missões

- Não há sorteio: o número do período escolhe as missões, em rodízio entre as que o nível do jogador libera. O mesmo período dá as mesmas missões no aparelho e no servidor. O alvo e o prêmio são fixados com o nível do começo do período; subir de nível no meio do dia não muda a missão.
- O progresso é a diferença de uma estatística da fazenda desde o começo do período. Não há contador separado para burlar.
- O dia vira à meia-noite de Brasília, pelo relógio do servidor.
- Missão não resgatada some quando o período vira.

## Fase 2: meta coletiva

Conta o que cada um colheu na semana. O alvo cresce com o número de participantes, para o grupo grande não ganhar de graça. Só resgata quem colheu um mínimo. O prêmio cresce um pouco por amigo que participou.

## Fase 2: o mato some quando a terra é comprada

As peças baixas do cenário (flores, pedras, arbustos, tocos) cobrem toda a terra que não é do jogador, inclusive a que está à venda. As posições saem de uma semente fixa por estágio; a compra só deixa de desenhar o que está em cima da terra comprada. As árvores ficam fora do retângulo do próximo estágio.

## Fase 2: plantas paradas em lote

Uma planta que não está animando (crescendo dentro da mesma fase, ou madura) é desenhada por um MultiMesh do modelo dela no bloco de 16 m. Quando vai animar (nascer, trocar de fase, ser colhida) volta a ser um nó sozinho. O brilho de madura e o vento são feitos no shader, com a base e o brilho nos dados da instância. As casas com tudo parado são atualizadas no máximo duas vezes por segundo.

## Fase 2: saves antigos

O save local e a fazenda do servidor da Fase 1 continuam abrindo. Os campos novos nascem vazios. Os quatro terrenos antigos (leste, sul, oeste e norte) têm as mesmas casas na Fase 2. Os tempos e preços das culturas mudaram: o que já estava plantado passa a valer pelo tempo novo.

## Fase 3: o que é premium vive só no servidor

Gemas, prêmios, pontos de Season, posições e direitos (assinatura, pacote) não são previstos no aparelho. Cada toque vira uma chamada, e a tela mostra a resposta. A exceção são os bônus da assinatura: o servidor manda as porcentagens no estado (`fazenda.bonus`) e `Farm` usa as mesmas contas, para a colheita prevista no aparelho bater com a do servidor. Quem decide se o jogador tem bônus é sempre o servidor.

## Fase 3: sem pagar para ganhar

- Pontos de Season saem de valores de tabela, sem nenhum bônus de assinatura.
- O passe premium é comprado com Gemas, que também se ganham sem pagar, e só dá recompensas.
- O bônus de velocidade da assinatura vale para as construções, não para as plantas.
- Os canais de pagamento vendem só duas coisas: pacotes de Gemas e assinaturas.

## Fase 3: a roleta mostra as chances

As fatias da roleta têm o mesmo tamanho, mas os prêmios não têm a mesma chance. Para não enganar, a janela lista a chance de cada prêmio ao lado da roda. O servidor manda a porcentagem; o peso bruto fica só nele.

## Fase 3: duas roletas (Vitor, 2026-12-04)

O Vitor pediu a roleta de anúncio com limite por hora e por dia (exemplo dele: 10 por hora, 100 por dia) e uma segunda roleta, paga em Gemas, com custo crescente no dia (exemplo dele: três giros a 5, depois 7, 10, 25, 50), mais um giro grátis por dia em cada uma. Ficou assim, com os números dele em `data/monetizacao.json`.

- Com até 100 anúncios por dia, os prêmios da roleta de anúncio ficaram bem menores que antes (em média 0,16 Gema por giro), para 100 giros não valerem mais que um pacote pago.
- O limite por hora é uma janela móvel de 60 minutos, não a hora do relógio: assim não dá para girar 10 vezes às 13h59 e mais 10 às 14h00.
- O giro grátis da roleta de anúncio não conta nos limites nem no intervalo.
- Na roleta de Gemas o jogo manda o preço que o botão mostrava. Se o servidor tem outro preço (o jogador girou em outro aparelho, virou o dia), recusa sem cobrar.
- A roleta de Gemas devolve em média menos Gemas do que o giro mais barato custa; um teste dos dados confere isso.
- Os prêmios da roleta de Gemas incluem Moedinhas e XP,. Moedinhas de prêmio não entram no ranking de Fortuna, que só conta venda e produção, mas o XP conta para o ranking de Nível. É uma vantagem pequena que dá para comprar; fica registrada aqui porque encosta na regra de não pagar para ganhar. Pontos de Season não saem de roleta nenhuma.

## Fase 3: Season sem tarefa agendada

A Season abre e fecha quando alguém pede o estado dela depois da hora, com uma trava para dois pedidos ao mesmo tempo não fecharem duas vezes. O calendário vem de uma âncora fixa (`data/season.json`), então o número da Season de uma data é sempre o mesmo. Uma tarefa agendada pode chamar `encerrar_seasons()` para fechar na hora exata, mas o jogo não depende dela.

## Fase 3: um direito por pagamento

Cada pagamento vira uma linha em `direitos`, única por canal e referência (o id do pagamento, da assinatura ou do recibo). É isso que impede o crédito em dobro quando o canal manda dois avisos diferentes sobre o mesmo pagamento. O id do aviso, em `eventos_de_pagamento`, cuida do aviso repetido.

## Fase 3: funções de borda só para falar com serviço de fora

As regras continuam no banco. As funções de `supabase/functions/` conferem quem está chamando (assinatura do Stripe, assinatura do Google no AdMob, API do Google Play) e repassam para uma função do banco que só o papel de serviço pode chamar. A parte pura de cada uma roda igual no Deno e no Node, e é testada no Node.


## Obras por etapas

Banca, poço e galinheiro deixaram de ser comprados prontos. A receita de cada um fica em `data/construcoes.json` (`obra.etapas`), e o campo `moedas` passou a ser o custo para começar.

- A obra é o mesmo objeto do terreno com um campo a mais: `"obra": {"etapa", "entregue"}`. Objeto sem esse campo está pronto. Por isso os prédios que já existiam, no terreno ou guardados, continuam prontos sem migração de dados.
- Só a confirmação do lugar cobra e reserva (`iniciar_obra`). Escolher a obra na Feirinha e desistir do lugar não envia nada ao servidor.
- A obra em andamento conta para o limite do prédio, pode ser movida, e não pode ser guardada nem cancelada. Não há reembolso.
- Benefício só depois de pronto: `efeito_dos_objetos` ignora obras, e a conclusão grava `desde = agora`, de onde o galinheiro conta o primeiro ovo. O poço adianta só o que for plantado depois.
- `entregar_material` entrega o que o jogador tem do que falta na etapa, avança no máximo uma etapa por operação e leva o número da etapa: se a ação ficou na fila e a obra já andou, o servidor recusa (`etapa_errada`) em vez de entregar na etapa seguinte. A repetição do mesmo id é barrada pelo livro `operacoes`, como nas outras ações.
- Materiais ficam em `fazendas.materiais` e não ocupam o depósito. Desde 2026-12-13 (Vitor) eles NÃO são vendidos por moedas: vêm do achado da colheita (a cada N colheitas, 1 material num rodízio determinístico que tem todos os materiais, mais tábua e prego), dos presentes de amigos (o presente pode levar materiais, sem custo para quem envia) e, para quem tem pressa, da compra com Gemas (`comprar_material` cobra o campo "gemas" do material; na obra o botão vira "Completar"). Assim toda obra continua possível jogando sozinho, só que leva tempo.
- Preço: o total de cada obra comprando tudo na Feirinha ficou um pouco abaixo do preço antigo do prédio pronto (banca 2.870 contra 3.000; poço 5.750 contra 6.000; galinheiro 14.630 contra 15.000). Achados e presentes barateiam a partir daí.
- O visual de cada etapa é desenhado por código (`game/world/canteiro_de_obra.gd`), sem modelo 3D novo.
- Galinheiro (Vitor, 2026-12-12): o modelo do Tripo saiu (telhado derretido, furos, galinha grudada, não continuava a obra). Etapas e pronto vêm do mesmo desenho por código, a proposta A: casinha creme com telhado vermelho nos fundos, cercado de tela na frente, ninho na lateral e três galinhas (`game/world/galinheiro_de_codigo.gd`, `modelo_por_codigo` em `data/construcoes.json`). As peças viram uma malha só, com a cor em cada vértice, para pesar uma chamada de desenho.


## Terra que precisa ser arada de novo

Pedido do Vitor (2026-12-11), visual "A2 barro quente" escolhido entre propostas renderizadas no jogo.

- Canteiro novo já vem arado (a primeira preparação continua grátis). Depois da colheita ele fica sem arar: `sem_arar` na casa (Farm e `public.casas`).
- Arar não custa moedas nem dá XP. Com o Arar na mão, o toque num canteiro colhido ara ele de novo (operação `arar`); em qualquer outro lugar, o Arar continua abrindo canteiro novo.
- Plantar só em terra arada (Vitor, 2026-12-11, corrigindo a primeira versão em que plantar também arava): o canteiro sem arar recusa o plantio com `precisa_arar`, no jogo (fantasma vermelho e aviso "Use o Arar") e no servidor (`20261211220000_plantar_so_em_terra_arada`). Um jogo antigo que tentar plantar ali recebe a recusa e a fila tira a operação.
- Aviso (Vitor, 2026-12-13, modelo A): plantar em terra sem arar abre um snackbar creme no lugar da dica da ferramenta, com "Essa terra precisa ser arada antes.", o botão Arar (ara aquele canteiro sem largar a semente) e um X que só fecha. Some sozinho em 5 s ou ao trocar de ferramenta (`FarmHud.mostrar_aviso_de_arar`).
- Preparar e Arar separados (Vitor, 2026-12-13): no speed dial, Preparar (pá, ferramenta `terra`) abre canteiro na grama e Arar (ancinho, ferramenta `arar`) ara o canteiro colhido. Sem ferramenta na mão, passar o mouse num canteiro colhido mostra o ancinho e o clique ara, como a colheita automática.
- Visual: canal A da máscara do solo. O chão (`shaders/solo_e_grama.gdshaderinc`) troca a terra com sulcos por barro claro e liso (`barro_escuro`, `barro_claro`). A filtragem da máscara faz a passagem para o vizinho arado. Custo medido: mesmas chamadas e triângulos; a máscara passa de RGB para RGBA.

## Estábulo (abrigo de cavalos)

Aprovado pelo Vitor em 2026-12-14. O estábulo (visual "J, duplo com alas", 6 × 6 casas da grade fina) nasce como obra em 4 etapas (alicerce, baias, telhado, arreios); a última pede sela e ferradura, materiais novos. Pronto, é um abrigo (`"abrigo"` em `data/construcoes.json`):

- Um por jogador. Não vai para os guardados (`abrigo_nao_guarda`); pode ser movido.
- Cavalo do terreno entra pelo menu ("Estábulo") e libera o lugar 2 × 3. Lá dentro rende igual; um toque no estábulo escova todos os prontos (`escovar_abrigo`). O selo mostra quantos estão prontos.
- Potrinho do garanhão nasce lá dentro se houver vaga, senão vai para os guardados; o potrinho cresce lá dentro também.
- "Soltar" na janela manda o cavalo para os guardados, e o jogador escolhe onde pôr.
- 5 níveis: 4, 8, 12, 16 e 20 vagas. Cada melhoria custa moedas e material; cada nível tem o seu modelo, sempre 6 × 6.
- Os cavalos largam uma ferradura a cada 3 escovadas (`"material"` na produção), porque material não sai por moedas.
- Números (9.000 de início, melhorias 15 mil a 120 mil) são provisórios.
