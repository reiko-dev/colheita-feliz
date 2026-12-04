# Simulado, provisório e ausente

O que ainda não é de verdade, e onde está no código. O que funciona de verdade não entra aqui. Atualizado na Fase 3.

## Simulado ou sem uso

| Item | Situação | Onde |
| --- | --- | --- |
| Anúncio da roleta | **Simulado nas três plataformas.** O jogo mostra um aviso "ANÚNCIO DE TESTE" com contagem de 5 s. Não é anúncio de verdade e não gera receita. A roleta mostra a faixa "MODO DE TESTE" enquanto for assim. | `data/monetizacao.json` (`anuncios.provedores`), `services/anuncios.gd`, `ui/janela_roleta.gd` |
| Confirmação do anúncio pelo aparelho | Ligada. Com ela, quem diz ao servidor que o anúncio acabou é o próprio jogo, e um cliente alterado pode pular o anúncio (os limites por dia e por hora e o intervalo continuam valendo). Só serve para o anúncio de teste. | `data/monetizacao.json` (`anuncios.aceita_confirmacao_do_cliente`), função `concluir_anuncio` |
| Compras e assinaturas | **Simuladas.** Com `pagamentos.simulado` ligado, o botão de compra credita sem cobrar nada. A loja mostra a faixa "MODO DE TESTE", cada botão diz "Teste" e o aviso da compra diz "Nada foi cobrado". No banco, essas compras ficam com o canal `simulado`. | `data/monetizacao.json` (`pagamentos.simulado`), função `compra_simulada`, `ui/loja_premium.gd` |
| Stripe | O código existe e a parte pura está testada (assinatura do aviso, tradução dos eventos, formulário do checkout). Nunca rodou contra o Stripe: não há conta nem chaves. | `supabase/functions/stripe-checkout`, `stripe-webhook`, `stripe-portal` |
| Google Play | No servidor, o código existe e a tradução das compras está testada. Nunca rodou contra o Google. No jogo, falta o plugin de cobrança e o adaptador: sem modo de teste, o botão de compra fica apagado no Android. | `supabase/functions/google-play`, `google-play-rtdn`, `game/premium.gd` (`_canal`) |
| AdMob | No servidor, a conferência da assinatura do aviso está testada com chaves geradas no teste. Nunca recebeu um aviso real do Google. No jogo, falta o plugin de anúncios e o adaptador (`Anuncios.registrar`). | `supabase/functions/admob-ssv`, `services/anuncios.gd` |
| Números da Fase 3 | Prêmios das roletas, pontos e recompensas do passe saíram da simulação de `docs/BALANCEAMENTO.md`. Os preços em reais foram escolhidos pelo Claude. Ninguém jogou para calibrar. | `data/monetizacao.json`, `data/season.json` |
| Fase 3 no servidor real | As migrações passam nos testes num Postgres local. Não foram aplicadas no projeto do Supabase, e as funções de borda não foram publicadas. Dependem do ok do Vitor. | `supabase/migrations/20261204010000_fase_3.sql`, `supabase/functions/` |
| Fase 2 no servidor real | A migração existe e passa nos testes num Postgres local, mas não foi aplicada no projeto do Supabase. Depende do ok do Vitor. | `supabase/migrations/20261203230000_fase_2.sql` |
| Tempo até o nível 5 | 32 a 33 minutos na simulação. Ninguém jogou de verdade para medir. | `tools/economia.py`, `docs/ECONOMIA.md` |
| Balanceamento | Preços, XP, território, missões, Gemas, roletas e passe foram ajustados por simulação de perfis de jogador (casual, engajado, pagante). Não há dado de jogador de verdade. | `tools/balanceamento.py`, `docs/BALANCEAMENTO.md` |

## Roleta de Gemas e a lei

A roleta de Gemas é um sorteio pago com uma moeda que se compra com dinheiro. A Lei 15.211/2025 (ECA Digital), em vigor desde 17/03/2026, veda no art. 20 as "caixas de recompensa" em jogos direcionados a crianças e adolescentes ou de acesso provável por eles, e define caixa de recompensa como a compra, mediante pagamento, de itens ou vantagens aleatórias (art. 2º, IV). Ninguém com formação jurídica avaliou se a roleta de Gemas cai nessa definição nem qual será a classificação indicativa do jogo. Antes de lançar, isso precisa ser visto por um advogado. Se a resposta for "não pode", `roleta_gemas.ligada` em `data/monetizacao.json` desliga a roleta de Gemas sem mexer em código; a de anúncio não envolve pagamento.

## Antes de lançar (Fase 3)

Enquanto algum item desta lista estiver aberto, o jogo não cobra ninguém e não mostra anúncio de verdade.

1. Aplicar as migrações da Fase 3 no Supabase e publicar as funções de `supabase/functions/` (`supabase functions deploy`).
2. Stripe: criar a conta, guardar `STRIPE_SECRET_KEY`, `STRIPE_WEBHOOK_SECRET` e `LOJA_VOLTAR_PARA` (o endereço do jogo na Web) nos segredos das funções, e apontar o webhook do Stripe para `stripe-webhook` com os avisos listados no alto do arquivo.
3. Google Play: criar os produtos com os mesmos ids de `data/monetizacao.json` (pacotes) e `assinatura_<plano>` com os planos base `mensal`, `semestral` e `anual`; guardar `GOOGLE_PLAY_CONTA_DE_SERVICO`, `GOOGLE_PLAY_PACOTE` e `GOOGLE_PLAY_RTDN_TOKEN`; apontar os avisos em tempo real (Pub/Sub) para `google-play-rtdn?token=...`; instalar o plugin de cobrança no export do Android e escrever o adaptador no jogo.
4. AdMob: criar o bloco de anúncio premiado, pôr o endereço de `admob-ssv` na verificação do lado do servidor, instalar o plugin no export do Android e registrar o adaptador com `Anuncios.registrar("admob", ...)`. Trocar `anuncios.provedores.android` para `admob`.
5. Escolher o provedor de anúncio da Web e fazer o adaptador dele.
6. Fazer um pagamento de teste de cada tipo no modo de teste do Stripe e do Google Play, com reembolso.
7. Só então, em `data/monetizacao.json`: `pagamentos.simulado` para `false` e `anuncios.aceita_confirmacao_do_cliente` para `false`. Rodar `python3 tools/publicar_config.py` e aplicar a migração de configuração gerada.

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
8. Ter a resposta de um advogado sobre a roleta de Gemas (seção acima) e, se preciso, desligá-la em `roleta_gemas.ligada`.
