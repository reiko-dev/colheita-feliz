# Pendências

O que ainda falta para o jogo ir ao ar de verdade, em 2026-12-04, depois de mesclar no `main` as fases 1B, 2 e 3, os requisitos legais, a operação, o balanceamento e o polimento.

Cada item diz **quem** destrava: **Vitor** (conta, decisão ou ok), **Jurídico** (advogado) ou **Claude** (dá para fazer quando o Vitor pedir). O detalhe de cada assunto fica no documento citado.

## 1. Pagamentos e anúncios (hoje tudo em modo de teste)

Enquanto isso estiver aberto, o jogo não cobra ninguém e não mostra anúncio de verdade. Hoje, em `data/monetizacao.json`:

- `pagamentos.simulado` está `true`: compra e assinatura creditam sem cobrar, e a loja mostra a faixa "MODO DE TESTE".
- `anuncios.provedores` está "simulado" nas três plataformas: a roleta mostra um "ANÚNCIO DE TESTE" com contagem, sem receita.
- `anuncios.aceita_confirmacao_do_cliente` está `true`: o servidor aceita a palavra do aparelho de que o anúncio foi visto.

Passo a passo completo em `docs/SIMULADO.md`, seção "Antes de lançar".

| # | O que falta | Quem |
| --- | --- | --- |
| 1.1 | **Stripe** (Web): criar a conta, guardar `STRIPE_SECRET_KEY`, `STRIPE_WEBHOOK_SECRET` e `LOJA_VOLTAR_PARA` nos segredos das funções do Supabase e apontar o webhook para a função `stripe-webhook`. | Vitor |
| 1.2 | **Google Play Console** (Android): criar a conta de desenvolvedor, os produtos com os ids de `data/monetizacao.json` e as assinaturas `assinatura_<plano>` (planos `mensal`, `semestral`, `anual`); guardar `GOOGLE_PLAY_CONTA_DE_SERVICO`, `GOOGLE_PLAY_PACOTE` e `GOOGLE_PLAY_RTDN_TOKEN`; ligar os avisos em tempo real (Pub/Sub) para `google-play-rtdn`. | Vitor |
| 1.3 | **AdMob** (Android): criar a conta e o bloco de anúncio premiado, pôr o endereço de `admob-ssv` na verificação do lado do servidor. | Vitor |
| 1.4 | **Anúncio na Web**: escolher o provedor. | Vitor |
| 1.5 | **Apple Developer** (iOS): criar a conta. O jogo ainda não tem export para iOS, nem compras e anúncios no iOS. | Vitor |
| 1.6 | Plugins de cobrança e de anúncio no export do Android e os adaptadores no jogo (`Premium._canal`, `Anuncios.registrar("admob", ...)`). Depende de 1.2 e 1.3. | Claude |
| 1.7 | Adaptador do anúncio da Web. Depende de 1.4. | Claude |
| 1.8 | Publicar as funções de borda (`supabase/functions/`) no Supabase real. | Vitor (ok) |
| 1.9 | Um pagamento de teste de cada tipo no modo de teste do Stripe e do Google Play, com reembolso. | Vitor + Claude |
| 1.10 | Só depois de tudo acima: `pagamentos.simulado` e `anuncios.aceita_confirmacao_do_cliente` para `false`, `anuncios.provedores.android` para `admob`, gerar a migração com `python3 tools/publicar_config.py` e aplicá-la. | Claude, com ok do Vitor |

## 2. Supabase real (projeto `colheita-feliz`)

**Tudo aplicado** (conferido em 2026-12-11): o Supabase real tem as 26 migrações de `supabase/migrations/`, até as cercas. A tabela fica como histórico do que cada uma faz e de como desfazer.

| # | Migração | Origem |
| --- | --- | --- |
| 2.1 | `20261203230000_fase_2` e `20261203231449_config_do_jogo` | Fase 2. O script pronto para colar no SQL Editor foi entregue (`aplicar_fase_2.sql`, na pasta do projeto). O Vitor já deu o ok; falta colar e rodar. |
| 2.2 | `20261204010000_fase_3` e `20261204010001_config_do_jogo` | Fase 3 |
| 2.3 | `20261204011028_config_do_jogo` | Balanceamento |
| 2.4 | `20261204020000_exclusao_de_conta` | Requisitos legais |
| 2.5 | `20261204020001_operacao` | Operação (renomeada de `20261204020000` ao juntar, porque a exclusão de conta já usava esse número) |
| 2.6 | `20261205010000_retorno_do_login` | Google no celular (tabela nova e duas funções; não mexe em nada que já existe). Sem ela, entrar com Google pelo Android espera 3 minutos e desiste. |
| 2.7 | `20261205020000_verba_de_teste` | Botão de testes nas Opções. **Removido em 2026-12-09 pela 2.10**; aplicar as duas em sequência. A lista `privado.testadores` fica (vazia, só no SQL Editor). |
| 2.8 | `20261206010000_obras_por_etapas` e `20261206074246_config_do_jogo` | Obras por etapas (banca, poço e galinheiro construídos em etapas, com materiais). As duas vão juntas. Prédio que já existe continua pronto. **Publicar o jogo novo logo em seguida**: o jogo antigo tenta comprar esses três prédios prontos e o servidor novo recusa (`precisa_de_obra`); o resto continua funcionando. |

| 2.9 | `20261207010000_migracao_completa` e `20261207175444_config_do_jogo` | Migração completa do save do aparelho para conta vazia (revisão 0): sem os tetos da Fase 1B e com construções, obras, ferramentas, missões, conquistas e materiais. Feita para os testadores que jogaram com o defeito do gzip na Web. **Antes de abrir ao público: `"completa": false` em `data/social.json`** (com ela ligada, quem cria conta nova pode subir um save editado). |
| 2.10 | `20261209233900_remover_verba_de_teste` | Remove `verba_de_teste`, `sou_testador` e `pacote_de_teste` (pedido do Vitor, 2026-12-09). O jogo novo já não mostra o botão. Aplicar **antes** de publicar o jogo novo não quebra nada: o jogo antigo só perde a seção de testes nas Opções. |
| 2.11 | `20261210000000_grade_fina` e `20261210005612_config_do_jogo` | Grade fina de 0,5 m (`docs/PLANO-GRADE-FINA.md`). Converte as posições ×4 numa transação só, com cópia em `privado.backup_grade_v1_*` e conferência que desfaz tudo se algo não bater. **Aplicada no Supabase real em 2026-12-10**, depois de um dump local. Ensaiada antes na cópia anônima: 35 fazendas, 429 canteiros e 48 ajudas, nada perdido, e o jogo carrega todas. **Publicar o jogo novo (versão 0.2) logo em seguida**: o jogo antigo passa a receber `cliente_desatualizado` (a fila dele fica guardada no aparelho) e o novo mostra "Recarregar". As cópias `privado.backup_grade_v1_*` foram apagadas em 2026-12-11 (pedido do Vitor); o `grade_v2_desfazer.sql` precisaria delas, então voltar atrás agora só pelo dump local (fora do repositório). |
| 2.12 | `20261210180000_plantar_com_moedas` e `20261210180738_config_do_jogo` | Plantar pagando direto com moedas (pedido do Vitor, 2026-12-10): sem compra de semente; cada plantio desconta o preço da semente, e sementes guardadas (presentes, roleta, passe, as que sobraram) saem primeiro sem custo. Fazenda nova começa com 60 moedas e nenhuma semente (antes 40 + 4 de milho). Não mexe em dados de ninguém. **Aplicar antes de publicar o jogo novo**: o jogo novo contra o banco antigo tem o plantio sem semente recusado. O jogo antigo continua funcionando com o banco novo (a compra de semente segue aceita). Desfazer: `supabase/desfazer/plantar_com_moedas_desfazer.sql`. |
| 2.13 | `20261210230402_config_do_jogo` | Tamanhos novos das construções e decorações em tiles inteiros (PR 56). Aplicada junto com a 2.12 em 2026-12-10, numa transação só, e conferida contra o teste local. |
| 2.14 | `20261211080000_cercas` e `20261211080001_config_do_jogo` | Cercas modulares (PR 58). Aplicada em 2026-12-11. As cópias `privado.backup_cercas_20261211_*` continuam no banco. |
| 2.15 | `20261211190000_terra_sem_arar` e `20261211190001_config_do_jogo` | Terra que precisa ser arada de novo (pedido do Vitor, 2026-12-11): `casas.sem_arar`, colher deixa sem arar, operação `arar`, plantar também ara. Não mexe em dados de ninguém (todos os canteiros começam arados) e não pede versão mínima: o jogo antigo continua funcionando (só não mostra o barro claro). Aplicar antes de publicar o jogo novo, senão o `arar` do jogo novo é recusado e fica na fila. Desfazer: `supabase/desfazer/terra_sem_arar_desfazer.sql`. |
| 2.16 | `20261211220000_plantar_so_em_terra_arada` | Plantar só em terra arada (Vitor, 2026-12-11): `op_plantar` recusa `precisa_arar` no canteiro sem arar. Não mexe em dados. Desfazer: `supabase/desfazer/plantar_so_em_terra_arada_desfazer.sql`. |
| 2.17 | `20261211234837_config_do_jogo` | Configuração junta das molduras (main) com a terra sem arar: `20261211230001_config_do_jogo` das molduras não tem `acoes.arar`. Aplicar esta DEPOIS da das molduras, senão o Arar some da configuração do banco real. |

Próximas migrações: pelo workflow **Publicar banco** (seção 4), na ordem dos nomes, com backup antes.

Depois de aplicar:

- Agendar a limpeza das contas anônimas inativas com `pg_cron` (comando em `docs/lojas/README.md`).
- Conferir tabelas e permissões (o Claude faz pela leitura do banco).

## 3. Conta e e-mail

| # | O que falta | Quem |
| --- | --- | --- |
| 3.1 | **Código por e-mail de ponta a ponta**: o SMTP do Resend está ligado e o envio é aceito, mas ninguém confirmou que o e-mail chega (o `vitor@kepzen.com` pode não receber). Testar com outra caixa. | Vitor |
| 3.2 | Antes do lançamento: time separado no Resend com domínio próprio do jogo, sem mexer na chave nem no DNS da Kepzen. | Vitor |
| 3.3 | Teste entre duas contas reais no Supabase (amigos, visita e presente com duas pessoas). | Vitor + Claude |
| 3.4 | **Modelos de e-mail em português** (`supabase/templates/`): colar os três no painel do Supabase, em Authentication > Emails (Magic Link, Confirm signup e Change Email Address). Ver `docs/CONTA.md`. | Vitor |
| 3.5 | **Chave do Resend só para o jogo** no SMTP do Supabase, no lugar de qualquer chave compartilhada. | Vitor |
| 3.6 | **Sair, tela de saída e sessão vencida contra o Supabase real**: os testes usam o servidor de mentira. Falta um teste pelo navegador na prévia (sair, entrar de novo, entrar com e-mail novo). | Vitor + Claude |
| 3.7 | **Google no celular**: o código está pronto (página `site/retorno.html` + migração 2.6), testado só com servidor de mentira. Falta aplicar a migração, publicar a página em `/legal/retorno.html` e testar num Android de verdade (entrar e vincular). Ver `docs/CONTA.md`. | Vitor + Claude |
| 3.8 | **Compra com dinheiro só para conta vinculada**: regra decidida no plano de conta, a aplicar quando os pagamentos saírem do modo simulado. | Claude |
| 3.9 | **Login da Apple** quando houver export para iOS (exigência da App Store para apps com login do Google). | Vitor + Claude |

## 4. Operação e publicação na Web

Para hospedar na infra da Kepzen, ver `docs/HANDOFF.md`. Lista completa em `docs/OPERACAO.md`, seção "O que o Vitor precisa criar".

| # | O que falta | Quem |
| --- | --- | --- |
| 4.1 | Ambientes no GitHub: `dev`, `producao` (com aprovação do Vitor) e `operacao`. | Vitor |
| 4.2 | Segredos do Supabase de produção nos ambientes (token de acesso, senha do banco, conexão do pooler, chave secreta). | Vitor |
| 4.3 | Supabase de dev: a organização Kepzen já está no limite de 2 projetos grátis. Recomendado: uma organização nova grátis só para o dev. | Vitor |
| 4.4 | Ligar o GitHub Pages (Source "GitHub Actions") e `WEB_HOSPEDAGEM=github` no ambiente `producao`. | Vitor |
| 4.5 | Chave age do backup (`BACKUP_AGE_DESTINATARIO`). | Vitor |
| 4.6 | Domínio do jogo (opcional agora; resolve também o remetente de e-mail). | Vitor |
| 4.7 | Redirect URLs do Supabase Auth com os endereços do site de produção, de dev e da página `excluir-conta.html`. | Vitor |

## 5. Lojas e jurídico

Detalhes em `docs/lojas/README.md`.

| # | O que falta | Quem |
| --- | --- | --- |
| 5.1 | **Roleta paga em Gemas x ECA Digital** (Lei 15.211/2025, art. 20): pode ser "caixa de recompensa", proibida em jogo de acesso provável por menores. É o ponto mais urgente. Se não puder, `roleta_gemas.ligada` em `data/monetizacao.json` desliga a roleta de Gemas sem mexer em código. | Jurídico |
| 5.2 | **Marca "Colheita Feliz"**: nome de um jogo famoso do Orkut. Pesquisar no INPI antes de publicar. | Vitor / Jurídico |
| 5.3 | Público-alvo (todas as idades ou 13+) e o que o ECA Digital exige para ele (verificação de idade, supervisão parental, interação entre usuários). | Vitor / Jurídico |
| 5.4 | Revisar privacidade e termos (blocos vermelhos nas páginas de `site/`): arrependimento em bens digitais, transferência internacional, prazos de guarda, titularidade dos assets gerados por IA. | Jurídico |
| 5.5 | Dados da Kepzen nas páginas (campos amarelos): razão social, CNPJ, endereço, e-mails de suporte e privacidade, encarregado (DPO), data de publicação. | Vitor |
| 5.6 | ~~Hospedar `site/` e preencher `data/legal.json`~~ (feito em 05/12: prévia em `colheita.kepzen.com/legal/`). Falta trocar os endereços pelo domínio de produção e tirar os avisos "Rascunho" das páginas. | Vitor + Claude |
| 5.7 | Formulário de Segurança dos dados, classificação etária (IARC) e ficha da loja: rascunhos em `docs/lojas/`, falta preencher no Play Console. | Vitor |

## 6. Android e desempenho

| # | O que falta | Quem |
| --- | --- | --- |
| 6.1 | **Keystore de release** (o APK de hoje é de debug) e guardar a senha num cofre. | Vitor |
| 6.2 | **Ficha da Play** e **teste fechado** (a Play exige um teste fechado antes da produção em contas novas). | Vitor |
| 6.3 | **fps em celular**: o APK de debug nunca foi instalado num aparelho. Metas: 60 fps em Android médio e 30 fps na Web do celular (`docs/PERFORMANCE.md`). | Vitor |
| 6.4 | Reduzir os modelos de ~3.000 para ~1.500 triângulos, se o fps pedir. | Claude |

## 7. Arte e modelos 3D

| # | O que falta | Quem |
| --- | --- | --- |
| 7.1 | **4 modelos do Tripo que saíram diferentes do pedido** (trigo jovem com espigas, broto da batata com monte verde, broto do rabanete com botões rosados, galinheiro sem rampa). Refazer custa cerca de 30 créditos cada (~120 no total). | Vitor (ok para gastar) |
| 7.2 | Fontes Fredoka e Nunito (licença OFL) no repositório, para a interface ficar igual ao mockup da loja. | Claude |
| 7.3 | O som foi gerado por código e ninguém ouviu ainda: volumes e timbres podem pedir ajuste. | Vitor (ouvir) |

## 8. Balanceamento

| # | O que falta | Quem |
| --- | --- | --- |
| 8.1 | **Confirmar as metas** adotadas pelo Claude: nível 5 em ~30 min; quem joga 5 sessões de 15 min por dia completa o território em ~5 meses e chega ao nível 40 em ~7; quem joga 2 sessões de 8 min completa em ~13 meses; pagar adianta poucos dias. | Vitor |
| 8.2 | Preços, prêmios das roletas, pontos do passe e valores das assinaturas são provisórios. Ajustar com dados de jogadores reais (as consultas estão em `supabase/analise/`). | Vitor + Claude |
| 8.3 | Limites que pedem mudança de regra, não só de número (última seção de `docs/BALANCEAMENTO.md`): prêmio em moedas que acompanhe o nível, colher e plantar em área, mais destinos para Gemas, conteúdo depois do nível 15. | Vitor (decidir) |

## 9. Em aberto do lado do Vitor

- A "segunda forma de ganhar dinheiro" citada na fase 3 não foi descrita (só a roleta de anúncio foi).

## 10. Grade fina (0,5 m)

O que ficou de fora do primeiro corte da grade fina (`docs/PLANO-GRADE-FINA.md`).

| # | O que falta | Quem |
| --- | --- | --- |
| 10.1 | ~~Aplicar a 2.11 e publicar a Web 0.2~~ (feito: a prévia `colheita.kepzen.com` está na 0.2.171 em 2026-12-11). Produção (tag `v*`) ainda não existe; ver seção 4. | — |
| 10.2 | ~~Aprovar a tabela de footprints da Etapa 3~~ (aprovada pelo Vitor em 2026-12-10 e publicada: PR 56, migração 2.13). | — |
| 10.3 | ~~Setas no PC com item na mão~~: o Vitor decidiu em 2026-12-11 que nada muda (as setas só andam com o fazendeiro; o fantasma segue o mouse). Fica em aberto só o modo carimbo (pôr vários canteiros seguidos). | Vitor decide, Claude faz |
| 10.4 | ~~Barrinha ✓ ↻ ✗ no celular junto do fantasma~~ (feita em 2026-12-11: no toque o fantasma fica onde o dedo tocou, arrastar o fantasma ajusta, ✓ coloca, ↻ gira, ✗ desiste; só aparece ao pôr algo novo; arar e mover seguem direto; com o mouse nada muda). | — |
| 10.5 | ~~`tests/cena_modo_foto.gd` com 3 falhas ao arrastar a câmera~~: o teste lia `user://opcoes_de_teste.cfg`, que outra cena (`cena_camera`) deixa com a câmera seguindo o fazendeiro; passava ou falhava conforme a ordem. Agora ele apaga esse arquivo ao começar. O mesmo em `cena_loja`, que também esperava os botões de quantidade que saíram com o plantio pago em moedas. | — |
