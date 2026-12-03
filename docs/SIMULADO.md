# Simulado, provisório e ausente

O que ainda não é de verdade, e onde está no código. O que funciona de verdade não entra aqui. Atualizado na Fase 2.

## Simulado ou sem uso

| Item | Situação | Onde |
| --- | --- | --- |
| Gemas | Existe como campo no save e no HUD, mas não há fonte de ganho nem uso. Fase 3. | `core/farm.gd` (`gemas`), `ui/farm_hud.gd` |
| Fase 2 no servidor real | A migração existe e passa nos testes num Postgres local, mas não foi aplicada no projeto do Supabase. Depende do ok do Vitor. | `supabase/migrations/20261203230000_fase_2.sql` |
| Tempo até o nível 5 | 26 a 29 minutos na simulação. Ninguém jogou de verdade para medir. | `tools/economia.py`, `docs/ECONOMIA.md` |

## Placeholders

| Item | Situação | Onde |
| --- | --- | --- |
| Rabanete, batata, trigo e arroz (3 fases cada) | Modelos feitos por código. Trocar por modelos do Tripo. | `tools/gerar_placeholders.py`, `assets/MANIFESTO.md` |
| Poço, galinheiro, banca, lamparina, banco e espantalho | Modelos feitos por código. Trocar por modelos do Tripo. | `tools/gerar_placeholders.py`, `assets/MANIFESTO.md` |
| Ferramentas do personagem | Enxada, foice e semente feitas por código, presas à mão do modelo. | `game/player/farmer.gd` |
| Cerca | Feita por código, com formas simples. | `game/world/cerca.gd` |
| Placas de terreno à venda | Feitas por código. | `game/testes/teste_inicio.gd` (`_atualizar_placas`) |

## Ausente

| Item | Situação | Onde deveria entrar |
| --- | --- | --- |
| Chance de bônus na colheita | Não implementada. Colher rende sempre `colheita_por_tile`. | `Farm.pode_colher` e `Farm.colher` |
| Arrastar a semente até o tile | Não implementado. Planta-se com a ferramenta Plantar e toque no tile. | `game/testes/teste_inicio.gd` |
| Grama em lâminas (MultiMesh) | Não implementada. A grama é desenhada no shader do chão. | `shaders/solo_e_grama.gdshader` |
| Fontes Fredoka e Nunito | Não estão no repositório. A interface usa a fonte padrão do Godot engrossada. | `ui/estilo.gd` |
| Medida de fps em aparelho | Não feita. Ver `docs/PERFORMANCE.md`. | |
