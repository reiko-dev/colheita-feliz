# Colheita Feliz

Fazenda casual 3D com câmera isométrica, para Web e Android. Feita em Godot 4 com o renderer Compatibility.

## Como abrir

1. Instale o Godot 4.7 ou mais novo.
2. Abra a pasta do repositório no Godot. A primeira abertura importa os modelos.
3. Rode o projeto (F5). A cena principal hoje é o teste do início do jogo. Para abrir o teste de crescimento do milho, abra `game/testes/teste_crescimento.tscn` no editor e rode a cena (F6).

Pela linha de comando:

```sh
godot --headless --path . --import          # importa os assets uma vez
godot --path .                              # roda o teste do início do jogo
godot --headless --path . -s tests/run_tests.gd   # testes das regras
godot --path . -- --demo                    # demonstração sozinha, sem mouse nem teclado (para gravar)
godot --path . game/testes/teste_crescimento.tscn   # roda o teste de crescimento do milho
```

## Controles do teste do início do jogo

| O que | Mouse ou toque | Teclado |
| --- | --- | --- |
| Andar com o personagem | Toque na grama, sem ferramenta | W A S D ou setas |
| Girar e inclinar a câmera | Arrastar (ou arrastar com o botão direito) | Q e E giram, R e F inclinam |
| Aproximar e afastar | Roda do mouse, pinça ou dois dedos no trackpad | Z e X |
| Voltar a câmera | Botão de centralizar | Home |
| Tela cheia | Botão de tela cheia | F11 |
| Largar a ferramenta, fechar a loja | Tocar de novo na ferramenta | Esc |

Cada ferramenta troca o cursor do mouse: pá em Terra, a planta madura em Plantar, setas em Mover e lixeira em Excluir.

## O que já existe

- `game/testes/teste_inicio.tscn`: o primeiro plantio. A área jogável é uma grade de 6 x 6 casas vazias, cercada. Não existe lote pronto: com a ferramenta Terra o jogador escolhe a casa de cada tile (o tile fantasma fica verde onde cabe e vermelho onde não cabe). A partida começa com 4 sementes de milho e colocar tile não custa moedas: o jogador planta, espera crescer, colhe, vende o milho no botão ao lado dos recursos e compra mais semente na loja. Mover leva um tile para outra casa com o que estiver plantado nele, e Excluir apaga o tile de vez, depois de uma confirmação e sem devolver nada. Cada toque vira uma ordem na fila: o personagem anda até a casa e trabalha com um anel de carregamento acima da cabeça, e o efeito e o custo só valem quando o anel fecha. O painel Primeiros passos acompanha as seis etapas.
- `core/farm.gd`: regras puras da fazenda: grade, colocação livre, mudança e exclusão dos tiles, moedas, sementes, plantio, colheita e venda. Colocar tile não custa moedas; elas saem na compra de semente e entram na venda da colheita. Cada ação tem uma consulta (`pode_...`) e uma aplicação, e a recusa vem com o motivo.
- `game/player/farmer.gd`: personagem provisório feito de formas simples. Anda em linha reta até um ponto, ou na direção que o teclado manda, sem passar da cerca.
- `game/world/camera_rig.gd`: câmera em órbita, com giro, inclinação e aproximação suaves. Longe, olha para o centro da área; perto, acompanha o personagem.
- `ui/farm_hud.gd`, `ui/loja_feirinha.gd` e `ui/action_indicator.gd`: a interface do teste (recursos, passos, barra de ferramentas, botões da câmera, confirmação e avisos), a loja Feirinha e o anel de carregamento da ação. `ui/estilo.gd` e `ui/botao_de_icone.gd` guardam as cores e as peças que as três usam.
- `game/crops/crop_snapshot.gd`: fotografa a cultura a partir do modelo 3D. As fotos viram as miniaturas da loja e o cursor de plantio.
- `assets/ui/icones/`: os ícones da interface, em PNG, com a fonte em SVG ao lado.
- `data/jogo.json`: tamanho da área jogável, moedas e sementes iniciais, duração de cada ação e velocidade do personagem.
- `data/loja.json`: abas, filtros e sementes da vitrine da loja. Preço, tempo e colheita vêm de `data/culturas.json`; a semente que ainda não tem cultura aparece como "Em breve".
- `game/testes/teste_crescimento.tscn`: cinco tiles conectados com milho que cresce em 15 segundos e passa por três fases. Um painel controla a animação: tocar, pausar, arrastar a linha do tempo, pular de fase, colher, velocidade, vento e a comparação entre o vento só nas folhas e o balanço antigo do pé inteiro. Atalhos: Espaço, setas, C e R.
- `game/crops/crop_plant.gd`: a planta. Um modelo por fase, crescimento contínuo dentro da fase, amassa e estica na troca, brilho quando madura.
- `core/crop_growth.gd`: regras puras de crescimento, sem nós nem cena. Recebe o instante do plantio e o instante atual.
- `shaders/planta_toon.gdshader`: luz em duas faixas, saturação e vento no vértice. O caule e as espigas ficam quase parados e só as folhas batem, guiadas por uma máscara gravada em cada modelo.
- `tools/gerar_mascara_vento.py`: grava essa máscara no GLB (precisa de Python com numpy e Pillow).
- `shaders/solo_e_grama.gdshader`: chão único com grama e terra. Os tiles ficam no nível do chão e se unem aos vizinhos, sem borda entre eles.
- `data/culturas.json`: tempo, fases, modelos, alturas, preço da semente, colheita por tile e preço de venda de cada cultura.

## Estrutura

| Pasta | Conteúdo |
| --- | --- |
| `core/` | Regras do jogo sem dependência de cena |
| `game/` | Cenas e scripts de apresentação |
| `ui/` | Interface |
| `shaders/` | Shaders compartilhados |
| `data/` | Dados de balanceamento |
| `assets/` | Modelos e texturas, listados em `assets/MANIFESTO.md` |
| `tests/` | Testes que rodam sem janela |
| `tools/` | Scripts de preparo de assets, fora do jogo |
