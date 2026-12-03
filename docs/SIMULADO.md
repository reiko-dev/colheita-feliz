# Simulado, provisório e ausente

O que ainda não é de verdade na Fase 1A, e onde está no código. O que funciona de verdade não entra aqui.

## Simulado ou sem uso

| Item | Situação | Onde |
| --- | --- | --- |
| Gemas | Existe como campo no save e no HUD, mas não há fonte de ganho nem uso. `gemas_iniciais` é 0. | `core/farm.gd` (`gemas`), `ui/farm_hud.gd`, `ui/loja_feirinha.gd`, `data/jogo.json` |
| Abas da loja além de Sementes | Destaques, Animais, Árvores, Construções, Decoração, Veículos e Melhorias abrem uma tela com o aviso "Esta aba usa a mesma grade. Os itens chegam nas próximas fases." Não há botão de compra. | `ui/loja_feirinha.gd` (`_montar_grade`), `data/loja.json` |
| Save só local | Fica em `user://save.json`. Não há servidor, nem proteção contra relógio alterado: mudar a hora do aparelho adianta o crescimento. Resolve na Fase 1B. | `services/local_save_repository.gd`, `core/save_repository.gd` |

## Placeholders

| Item | Situação | Onde |
| --- | --- | --- |
| Personagem | Feito por código, com formas simples, sem esqueleto e sem modelo externo. As animações também são por código. | `game/player/farmer.gd` |
| Cenário | Flores, pedras, arbustos e árvores feitos por código, com formas simples. | `game/world/cenario.gd` |
| Cerca | Feita por código, com formas simples. | `game/world/cerca.gd` |
| Placas de terreno à venda | Feitas por código. | `game/testes/teste_inicio.gd` (`_atualizar_placas`) |
| Fases broto e jovem de cenoura, alface, tomate, morango e abóbora | Reaproveitam o modelo maduro, menor, com parte enterrada (`enterrar`) e fruto verde (`fruto_verde`). Só o milho tem um modelo por fase. Ver `assets/MANIFESTO.md`. | `data/culturas.json`, `game/crops/crop_plant.gd` |

## Ausente

| Item | Situação | Onde deveria entrar |
| --- | --- | --- |
| Chance de bônus na colheita | Não implementada. Colher rende sempre `colheita_por_tile`. | `Farm.pode_colher` e `Farm.colher` |
| Arrastar a semente até o tile | Não implementado. Planta-se com a ferramenta Plantar e toque no tile. | `game/testes/teste_inicio.gd` |
| Grama em lâminas (MultiMesh) | Não implementada. A grama é desenhada no shader do chão. | `shaders/solo_e_grama.gdshader` |
| Arquivo único de textos | Não existe. Os textos estão espalhados pelo código. O plano previa `data/textos.json`. | `ui/`, `game/testes/teste_inicio.gd` |
| Fontes Fredoka e Nunito | Não estão no repositório. A interface usa a fonte padrão do Godot engrossada. | `ui/estilo.gd` |
