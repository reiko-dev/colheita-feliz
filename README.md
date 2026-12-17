# Colheita Feliz

Fazenda casual 3D com câmera isométrica, para Web e Android. Feita em Godot 4 com o renderer Compatibility.

## Como abrir

1. Instale o Godot 4.7 ou mais novo.
2. Abra a pasta do repositório no Godot. A primeira abertura importa os modelos.
3. Rode o projeto (F5). A cena principal é o quintal, hoje ainda em `game/testes/teste_inicio.tscn` (nome antigo). Para abrir o teste de crescimento do milho, abra `game/testes/teste_crescimento.tscn` no editor e rode a cena (F6).

Pela linha de comando:

```sh
godot --headless --path . --import          # importa os assets uma vez
godot --path .                              # roda o quintal
godot --headless --path . -s tests/run_tests.gd     # testes das regras
godot --headless --path . -s tests/cena_quintal.gd  # teste da cena de ponta a ponta
godot --path . -- --demo                    # demonstração sozinha, sem mouse nem teclado (para gravar)
godot --path . game/testes/teste_crescimento.tscn   # roda o teste de crescimento do milho
```

Argumentos do quintal, depois de `--`:

| Argumento | O que faz |
| --- | --- |
| `--sem-save` | Não lê nem grava o save |
| `--save=<caminho>` | Usa outro arquivo de save |
| `--novo` | Começa uma partida nova, apagando o save |
| `--demo` | Roda a demonstração sozinha |

## Privacidade e lojas

Política de privacidade, termos de uso e a página pública de exclusão de conta ficam em `site/` (HTML estático, para hospedar à parte). Rascunhos do formulário de Segurança dos dados, da classificação etária e da ficha da loja, e a lista do que falta, em `docs/lojas/`.

## Controles

| O que | Mouse ou toque | Teclado |
| --- | --- | --- |
| Andar com o personagem | Toque na grama, sem ferramenta | W A S D ou setas |
| Girar e inclinar a câmera | Arrastar (ou arrastar com o botão direito) | Q e E giram, R e F inclinam |
| Aproximar e afastar | Roda do mouse, pinça ou dois dedos no trackpad | Z e X |
| Voltar a câmera | Botão de centralizar | Home |
| Tela cheia | Botão de tela cheia | F11 |
| Modo foto (esconde toda a interface) | Botão da câmera fotográfica; para sair, tocar na tela e depois em "Sair do modo foto" | H ou F2 liga e desliga; Esc sai |
| Largar a ferramenta, fechar a loja | Tocar de novo na ferramenta | Esc |

Ferramentas da barra: Terra (pá), Plantar, Colher (foice), Mover e Excluir. Cada uma troca o cursor do mouse.

- Cada toque com uma ferramenta vira uma ordem na fila. Tocar de novo numa casa que está na fila cancela só aquela ordem. O botão Cancelar cancela todas.
- O botão Colher tudo aparece quando há mais de um tile maduro e enfileira só os maduros, em rota curta.
- O botão Depósito abre a janela com o que está guardado, a venda por produto ou em lote e o histórico.
- Tocar num terreno à venda abre a pergunta de compra.

## O que já existe

- `game/testes/teste_inicio.tscn`: o quintal, a cena do jogo. A área jogável começa com 6 x 6 casas vazias, cercadas. Não existe lote pronto: com a ferramenta Terra o jogador escolhe a casa de cada tile (o tile fantasma fica verde onde cabe e vermelho onde não cabe). Colocar terra é livre. Depois planta, espera crescer, colhe com a foice, vende no Depósito e compra mais semente na loja. Mover leva um tile para outra casa com o que estiver plantado nele, e Excluir apaga o tile de vez, depois de uma confirmação e sem devolver nada.
- Economia: Moedinhas, Gemas (só o campo, sem uso ainda), nível e XP e depósito com capacidade. Colheita que não cabe no depósito é recusada inteira. Cada colheita dá XP e subir de nível tem uma celebração. O nível mínimo de cada cultura vem de `data/culturas.json` e a loja tranca o que está acima do nível.
- Expansão: os terrenos vizinhos aparecem dessaturados, com uma placa de venda. Comprar um (Moedinhas e nível mínimo) soma o terreno à área jogável, e a cerca passa a seguir o novo contorno.
- Save: o estado vai para um arquivo local depois de cada operação e ao fechar. Ao abrir de novo, tudo volta como estava, com o que amadureceu nesse tempo.
- Dicas da primeira sessão: uma por vez, no próprio cenário (colocar terra, plantar, colher, vender, comprar semente).
- Cenário: canteiros de flores, pedras, arbustos, árvores, pinheiros e tocos em volta do mapa, modelos do Tripo.
- `core/farm.gd`: regras puras da fazenda: terrenos, colocação livre, mudança e exclusão dos tiles, moedas, sementes, plantio, colheita, depósito, venda, XP e expansão. Toda operação econômica aceita um id de operação, é idempotente e entra no histórico. Cada ação tem uma consulta (`pode_...`) e uma aplicação, e a recusa vem com o motivo.
- `core/save_data.gd` e `core/save_repository.gd`: formato versionado do save, com migração, e o contrato de onde ele é guardado.
- `services/local_save_repository.gd`: guarda o save em `user://save.json`, com arquivo temporário e cópia `.bak`.
- `core/caminho.gd`: caminho do personagem na grade, desviando da plantação.
- `core/crop_growth.gd`: regras puras de crescimento, sem nós nem cena. Recebe o instante do plantio e o instante atual.
- `game/player/farmer.gd`: o fazendeiro (modelo do Tripo com esqueleto mixamo), com uma animação por ação e a ferramenta na mão. Segue o caminho que a cena manda, sem passar da cerca.
- `game/world/celeiro.gd`: o celeiro do depósito, um modelo para o nível 1, outro para os níveis 2 e 3 e outro do 4 em diante. `game/world/modelo_glb.gd` lê os modelos estáticos e os leva para o chão; `shaders/toon_textura.gdshader` é a luz em duas faixas com textura.
- `game/world/cerca.gd`, `game/world/cenario.gd` e `game/world/selo_de_colheita.gd`: a cerca pelo contorno da área, o cenário em volta e o selo de planta pronta. `game/world/camera_rig.gd` é a câmera em órbita, com giro, inclinação e aproximação suaves.
- `ui/farm_hud.gd`, `ui/janela_deposito.gd`, `ui/loja_feirinha.gd` e `ui/action_indicator.gd`: a interface (recursos no topo, barra de ferramentas, botões da câmera, dicas, confirmação e avisos), a janela do Depósito, a loja Feirinha e o anel de carregamento da ação. `ui/estilo.gd` e `ui/botao_de_icone.gd` guardam as cores e as peças que elas usam.
- `game/crops/crop_snapshot.gd`: fotografa a cultura a partir do modelo 3D. As fotos viram as miniaturas da loja e o cursor de plantio.
- `game/crops/crop_plant.gd`: a planta. Um modelo por fase, crescimento contínuo dentro da fase, amassa e estica na troca, brilho quando madura.
- `assets/ui/icones/`: os ícones da interface, em PNG, com a fonte em SVG ao lado.
- `data/jogo.json`: área jogável, terrenos à venda e a curva da expansão, economia (Moedinhas, níveis, depósito), duração de cada ação e velocidade do personagem.
- `data/culturas.json`: tempo, fases, modelos, alturas, preço da semente, colheita por tile, preço de venda, XP e nível mínimo de cada cultura.
- `data/loja.json`: abas, filtros e sementes da vitrine da loja. As abas além de Sementes ainda não têm itens.
- `game/testes/teste_crescimento.tscn`: cinco tiles conectados com milho que cresce em 15 segundos e passa por três fases. Um painel controla a animação: tocar, pausar, arrastar a linha do tempo, pular de fase, colher, velocidade, vento e a comparação entre o vento só nas folhas e o balanço antigo do pé inteiro. Atalhos: Espaço, setas, C e R.
- `shaders/planta_toon.gdshader`: luz em duas faixas, saturação e vento no vértice. O caule e as espigas ficam quase parados e só as folhas batem, guiadas por uma máscara gravada em cada modelo.
- `tools/gerar_mascara_vento.py`: grava essa máscara no GLB (precisa de Python com numpy e Pillow).
- `shaders/solo_e_grama.gdshader`: chão único com grama e terra. Os tiles ficam no nível do chão e se unem aos vizinhos, sem borda entre eles. Fora dos terrenos do jogador o chão fica sem cor.
- Operação em produção (publicar a Web, aplicar migrações, backup, monitor, erros e analytics): `docs/OPERACAO.md`.
- Handoff para hospedar o jogo na infra da Kepzen (Supabase self-hosted, Web, Android, segredos e pendências): `docs/HANDOFF.md`.
- `docs/`: o plano da fase, as decisões técnicas, o que ainda é simulado e as medições de performance.

## Estrutura

| Pasta | Conteúdo |
| --- | --- |
| `core/` | Regras do jogo sem dependência de cena |
| `services/` | Onde o estado é guardado (save local) |
| `game/` | Cenas e scripts de apresentação |
| `ui/` | Interface |
| `shaders/` | Shaders compartilhados |
| `data/` | Dados de balanceamento |
| `assets/` | Modelos e texturas, listados em `assets/MANIFESTO.md` |
| `tests/` | Testes que rodam sem janela |
| `tools/` | Scripts de preparo de assets, fora do jogo |
| `docs/` | Plano da fase, decisões, o que é simulado e performance |
