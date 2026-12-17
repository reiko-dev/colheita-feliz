# Handoff: subir o Colheita Feliz na infra da Kepzen

Documento para o time da Kepzen que vai hospedar e operar o jogo. Estado em 2026-12-05, com o `main` no commit `9afb3d7`.

**Premissa deste documento.** Hoje o jogo roda em serviços de terceiros: o banco, o login e as funções no **Supabase cloud** (projeto `colheita-feliz`, ref `focypuzjpbllvdkmxndj`, São Paulo) e a versão Web planejada para o **GitHub Pages**. Este handoff descreve como levar tudo para a infra da Kepzen usando o **Supabase self-hosted (Docker Compose)** como caminho padrão, porque o jogo fala direto com a API do Supabase e assim nenhuma linha do cliente precisa mudar. A seção 10 diz o que muda se a infra for Kubernetes, Postgres puro ou se o banco continuar no Supabase cloud.

---

## 1. Resumo em uma página

| Peça | O que é | Onde vive hoje | Onde vai na Kepzen |
| --- | --- | --- | --- |
| Cliente | Jogo em Godot 4.7.2 (renderer Compatibility), exportado para Web (HTML5/WASM) e Android (APK/AAB) | Repositório `reiko-dev/colheita-feliz` | Build Web servido por Nginx; Android na Play Store |
| Banco | Postgres com 12 migrações (regras do jogo em PL/pgSQL, RLS) | Supabase cloud, só 5 das 12 aplicadas | Postgres do Supabase self-hosted |
| Login | Supabase Auth (GoTrue): anônimo, código por e-mail, Google | Supabase cloud | GoTrue do self-hosted |
| API | PostgREST (`/rest/v1/rpc/...`) | Supabase cloud | PostgREST do self-hosted, atrás do Kong |
| Funções de borda | 7 funções Deno (Stripe, Google Play, AdMob) | Escritas e testadas, **nunca publicadas** | Edge Runtime do self-hosted |
| E-mail | SMTP do Resend (códigos de login) | Ligado no Supabase cloud | Variáveis SMTP do GoTrue |
| Páginas legais | HTML estático em `site/` (privacidade, termos, excluir conta) | Não publicadas | Mesmo Nginx ou outro host estático |
| Operação | Backup, monitor, publicação de banco e Web | GitHub Actions (`.github/workflows/`) | GitHub Actions apontando para a infra nova, ou o agendador da Kepzen |

**O jogo ainda não está lançado.** Pagamentos e anúncios estão em modo de teste e falta parte jurídica. Tudo o que falta está em [`PENDENCIAS.md`](../PENDENCIAS.md), na raiz.

---

## 2. Arquitetura

```
           ┌────────────────────────┐        ┌───────────────────────────────┐
 Jogador → │ Web: index.html + wasm │ ─────► │ Kong (gateway, porta 8000)    │
 (Web ou   │ Android: APK/AAB       │  HTTPS │  /auth/v1      → GoTrue       │
  Android) └────────────────────────┘        │  /rest/v1/rpc  → PostgREST    │
                                             │  /functions/v1 → Edge Runtime │
                                             └───────────────┬───────────────┘
                                                             │
 Stripe, Google Play (RTDN), AdMob (SSV) ── webhooks ──► Edge Runtime
                                                             │
                                                      ┌──────▼──────┐
                                                      │  Postgres   │  ← backup diário (pg_dump + age)
                                                      └─────────────┘  ← monitor de hora em hora
```

Decisões que o time precisa conhecer (detalhe em `docs/DECISOES.md` e `docs/PLANO-1B.md`):

- **Servidor autoritativo em PL/pgSQL.** Toda regra da economia (plantar, colher, vender, comprar, roletas, Season) é função do Postgres, não Edge Function. O cliente só **lê** as tabelas (RLS sem política de escrita) e escreve por RPC.
- **Caminho único de escrita:** `aplicar_operacao(id, tipo, dados)` e `aplicar_operacoes` (lote). Cada operação tem id e é idempotente pelo livro `public.operacoes`. O cliente guarda uma fila em disco e reenvia sem duplicar.
- **Relógio do servidor.** O crescimento das plantas usa `now()` do banco, nunca o relógio do aparelho.
- **Configuração no banco.** Números do jogo ficam em `data/*.json` e viram a tabela `config_jogo` por migração gerada (`tools/publicar_config.py`). Mudou número em `data/`? Gera migração **nova**, não regenera a antiga.
- **Funções de borda só para o mundo de fora:** checkout e portal do Stripe, webhooks do Stripe e do Google Play, verificação de anúncio do AdMob. Elas chamam o banco com a chave de serviço.
- **Telemetria própria.** Erros e eventos do cliente vão para o esquema `operacao`; funil e retenção são views no esquema `analise`. Não há SDK de terceiros de analytics.

### O que o cliente usa do Supabase

Só três rotas, todas pelo Kong (`services/servidor_supabase.gd`):

| Rota | Para quê |
| --- | --- |
| `/auth/v1/signup`, `/token?grant_type=refresh_token\|pkce`, `/otp`, `/verify`, `/user`, `/user/identities/authorize?provider=google` | Conta anônima, código por e-mail, vincular e entrar com Google |
| `/rest/v1/rpc/<funcao>` | Todas as ações do jogo |
| `/functions/v1/<funcao>` | Checkout do Stripe e confirmação de compra do Google Play |

**Não usa** Realtime, Storage nem Studio em produção. No self-hosted esses serviços podem ficar desligados (Studio é útil só para o time, atrás de VPN).

---

## 3. Mapa do repositório

| Pasta | Conteúdo |
| --- | --- |
| `project.godot`, `export_presets.cfg` | Projeto Godot e os presets "Web" e "Android" |
| `core/` | Regras puras (fazenda, crescimento, save, caminho, operações) |
| `game/`, `ui/`, `shaders/`, `assets/` | Cena do quintal, personagem, interface, shaders e modelos 3D (GLB do Tripo) |
| `services/` | Cliente do Supabase, sincronizador (fila offline), anúncios, telemetria, save local |
| `data/` | Números do jogo em JSON. `data/servidor.json` é **o endereço do backend** que vai no build |
| `supabase/migrations/` | As 12 migrações, na ordem dos nomes |
| `supabase/functions/` | As 7 funções de borda (Deno) e o código comum em `_shared/` |
| `supabase/tests/` | Testes do banco (`rodar.sh`, ~1.100 verificações num Postgres comum) |
| `supabase/analise/` | Consultas de painel (funil, retenção, roleta e compras) |
| `site/` | Páginas estáticas de privacidade, termos e exclusão de conta |
| `tools/` | `configurar_build.py` (aponta o build para um backend), `publicar_config.py`, `monitor.py`, `conferir_backup.sh`, simuladores de economia |
| `tests/` | Testes do Godot (regras e cenas) |
| `.github/workflows/` | CI, testes do servidor, publicar Web, publicar banco, backup, monitor |
| `docs/` | Planos de cada fase, decisões, economia, balanceamento, operação, desempenho, lojas |

---

## 4. Subir o backend: Supabase self-hosted

### 4.1 Requisitos de máquina

Para o lançamento, uma VM com **4 vCPU, 8 GB de RAM e 80 GB de SSD** basta com folga (o jogo é leve: cada ação é uma chamada de RPC pequena). Docker Engine e Docker Compose v2. Um domínio com HTTPS, por exemplo `api.<dominio-do-jogo>` para o Kong e `jogo.<dominio-do-jogo>` para a Web. Os webhooks do Stripe e do Google exigem HTTPS público.

Saída de internet que o backend precisa: `api.stripe.com`, `oauth2.googleapis.com`, `androidpublisher.googleapis.com`, `www.gstatic.com` (chaves do AdMob), `accounts.google.com` (login Google) e `smtp.resend.com:465`.

### 4.2 Instalação

Siga o guia oficial (<https://supabase.com/docs/guides/self-hosting/docker>), que em resumo é:

```sh
git clone --depth 1 https://github.com/supabase/supabase
mkdir colheita-backend && cp -r supabase/docker/* colheita-backend/ && cp supabase/docker/.env.example colheita-backend/.env
cd colheita-backend
# Gere segredos novos ANTES de subir: POSTGRES_PASSWORD, JWT_SECRET, ANON_KEY,
# SERVICE_ROLE_KEY (as duas chaves são JWTs assinados com o JWT_SECRET),
# DASHBOARD_USERNAME/PASSWORD, SECRET_KEY_BASE, VAULT_ENC_KEY.
docker compose pull && docker compose up -d
```

Nunca suba com os segredos de exemplo do `.env.example`. Ponha o Kong (porta 8000) atrás do proxy HTTPS da Kepzen e **não exponha** a porta do Postgres (5432) nem o Studio à internet.

### 4.3 Configuração do Auth (GoTrue)

O jogo depende destas opções. No self-hosted elas são variáveis do `.env` / do serviço `auth` no `docker-compose.yml` (confira o nome exato na versão que vocês baixarem; os do Supabase mudam pouco, mas mudam):

| O que o jogo precisa | Variável (GoTrue) |
| --- | --- |
| Conta anônima no primeiro toque | `GOTRUE_EXTERNAL_ANONYMOUS_USERS_ENABLED=true` (no `.env`: `ENABLE_ANONYMOUS_USERS=true`) |
| Vincular e-mail/Google à conta anônima sem perder o progresso | `GOTRUE_SECURITY_MANUAL_LINKING_ENABLED=true` |
| Login com e-mail (código de 6 dígitos) | `ENABLE_EMAIL_SIGNUP=true`, `ENABLE_EMAIL_AUTOCONFIRM=false` e o modelo do e-mail mostrando `{{ .Token }}` (`GOTRUE_MAILER_TEMPLATES_MAGIC_LINK` apontando para um HTML hospedado) |
| Google | `GOTRUE_EXTERNAL_GOOGLE_ENABLED=true`, `GOTRUE_EXTERNAL_GOOGLE_CLIENT_ID`, `GOTRUE_EXTERNAL_GOOGLE_SECRET`, `GOTRUE_EXTERNAL_GOOGLE_REDIRECT_URI=https://api.<dominio>/auth/v1/callback` |
| URLs de retorno permitidas | `ADDITIONAL_REDIRECT_URLS` com `http://127.0.0.1:53682/` (login no computador), o endereço do jogo na Web e o de `excluir-conta.html` |
| Endereço público | `API_EXTERNAL_URL=https://api.<dominio>`, `SITE_URL=https://jogo.<dominio>` |
| SMTP (Resend) | `SMTP_HOST=smtp.resend.com`, `SMTP_PORT=465`, `SMTP_USER=resend`, `SMTP_PASS=<chave do Resend>`, `SMTP_ADMIN_EMAIL`, `SMTP_SENDER_NAME` |

No Google Cloud (cliente OAuth do Vitor), acrescente `https://api.<dominio>/auth/v1/callback` nos URIs de redirecionamento autorizados.

**Resend, cuidado:** a conta Resend da Kepzen tem só o domínio `kepzen.com`, e a chave dela é o único caminho do "Esqueci minha senha" do painel da Kepzen. **Não reaproveite, troque nem revogue essa chave**, e não mexa no DNS de `kepzen.com`. Para o jogo, crie uma chave nova só de envio (para testar) e, antes do lançamento, um time separado no Resend com o domínio próprio do jogo.

### 4.4 Banco: aplicar as migrações

Banco novo, então tudo entra de uma vez, **na ordem dos nomes**:

| # | Migração | O que traz |
| --- | --- | --- |
| 1 | `20261203010000_esquema` | Tabelas base (jogadores, fazendas, tiles, operações), RLS |
| 2 | `20261203020000_regras_da_fazenda` | `aplicar_operacao(es)` e as regras portadas de `core/farm.gd` |
| 3 | `20261203030000_social` | Amigos, visita, rega, presentes |
| 4 | `20261203040000_conta_e_operacoes` | Conta e migração do save local |
| 5 | `20261203055607_config_do_jogo` | Configuração (gerada de `data/`) |
| 6 | `20261203230000_fase_2` | Construções, território, missões, conquistas |
| 7 | `20261203231449_config_do_jogo` | Configuração da fase 2 |
| 8 | `20261204010000_fase_3` | Gemas, roletas, rankings, Season, assinaturas, compras |
| 9 | `20261204010001_config_do_jogo` | Configuração da fase 3 |
| 10 | `20261204011028_config_do_jogo` | Balanceamento |
| 11 | `20261204020000_exclusao_de_conta` | `excluir_conta`, limpeza de anônimas inativas |
| 12 | `20261204020001_operacao` | Esquemas `operacao` (erros/eventos) e `analise` (views) |

Com o Supabase CLI, de uma máquina que alcança o Postgres (túnel ou VPN):

```sh
export DB_URL='postgresql://postgres:<POSTGRES_PASSWORD>@<host>:5432/postgres'
supabase db push --db-url "$DB_URL" --dry-run   # confere a lista
supabase db push --db-url "$DB_URL"
```

Ou, sem o CLI: `for f in supabase/migrations/*.sql; do psql -v ON_ERROR_STOP=1 "$DB_URL" -f "$f"; done` (aí o histórico de migrações do CLI não é gravado; escolha um dos dois caminhos e fique nele).

Depois:

```sql
create extension if not exists pg_cron;
select cron.schedule('limpar-anonimas', '0 4 * * *',
  $$select public.excluir_contas_anonimas_inativas(365)$$);
```

Conferência rápida das permissões: o papel `anon` não executa nenhuma função do jogo; `authenticated` só as RPCs do jogo; `service_role` também as administrativas (`conceder_recompensa`, `resumo_da_operacao`, `limpar_operacao_antiga`, `excluir_contas_anonimas_inativas`). Os testes `supabase/tests/03_rls_e_permissoes.sql` e `07_fase_3.sql` listam quais são.

**Dados do Supabase cloud atual:** o projeto `focypuzjpbllvdkmxndj` só tem dados de teste do Vitor. Recomendação: começar do zero na Kepzen. Se quiserem levar, faça o dump com `supabase db dump` (veja o backup na seção 8) **depois** de aplicar as migrações 6 a 12 no cloud, e restaure no self-hosted.

### 4.5 Funções de borda

| Função | Quem chama | JWT do jogo? |
| --- | --- | --- |
| `stripe-checkout` | Jogo (Web) | Sim |
| `stripe-portal` | Jogo (Web) | Sim |
| `google-play` | Jogo (Android) | Sim |
| `stripe-webhook` | Stripe | **Não**: confere a assinatura do Stripe |
| `google-play-rtdn` | Google Pub/Sub | **Não**: confere `?token=` |
| `admob-ssv` | Google AdMob | **Não**: confere a assinatura com as chaves do Google |

No self-hosted:

1. Copie `supabase/functions/*` (incluindo `_shared/`) para `volumes/functions/` do diretório do Docker, ao lado da função `main` que vem com ele, e reinicie o serviço `functions`.
2. **Atenção ao JWT:** no self-hosted, a verificação de JWT é global (`FUNCTIONS_VERIFY_JWT` no `.env`, lida em `volumes/functions/main/index.ts`), e não por função como no `supabase/config.toml`. Ou deixem `false` (cada função que precisa de usuário já valida o token do jogo chamando o Auth), ou editem o `main/index.ts` para pular a verificação só nas três funções de webhook. **Com a verificação global ligada, os webhooks do Stripe, do Google e do AdMob vão falhar.**
3. Segredos das funções, como variáveis do serviço `functions` no `docker-compose.yml`:

| Variável | Para quê |
| --- | --- |
| `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` | Já vêm no compose do self-hosted |
| `STRIPE_SECRET_KEY`, `STRIPE_WEBHOOK_SECRET` | Stripe |
| `LOJA_VOLTAR_PARA` | Endereço do jogo na Web, para onde o checkout volta |
| `GOOGLE_PLAY_CONTA_DE_SERVICO` | JSON da conta de serviço com acesso à Play Developer API |
| `GOOGLE_PLAY_PACOTE` | Nome do pacote Android |
| `GOOGLE_PLAY_RTDN_TOKEN` | Token secreto no endereço do push do Pub/Sub |

Endereços para configurar fora: webhook do Stripe → `https://api.<dominio>/functions/v1/stripe-webhook`; push do Pub/Sub → `https://api.<dominio>/functions/v1/google-play-rtdn?token=<GOOGLE_PLAY_RTDN_TOKEN>`; SSV do AdMob → `https://api.<dominio>/functions/v1/admob-ssv`.

### 4.6 Chaves que vão para o jogo

O cliente leva **só** a URL do Kong e a chave pública. No self-hosted a chave pública é o `ANON_KEY` (um JWT). O `SERVICE_ROLE_KEY` nunca vai para o jogo nem para o build; `tools/configurar_build.py` recusa uma chave que pareça secreta. A chave pública é pública por desenho: o que protege os dados é a RLS e as funções `security definer`.

---

## 5. Versão Web

### 5.1 Build

```sh
# Godot 4.7.2 e os modelos de export 4.7.2 (web_*) instalados
SUPABASE_URL=https://api.<dominio> SUPABASE_CHAVE_PUBLICA=<ANON_KEY> \
  python3 tools/configurar_build.py --ambiente producao   # reescreve data/servidor.json e data/build.json
godot --headless --path . --import
godot --headless --path . --export-release "Web" build/web/index.html
cp data/build.json build/web/versao.json
```

O workflow `.github/workflows/publicar-web.yml` faz exatamente isso e serve de receita. Resultado: `build/web/` com `index.html`, `index.js`, `index.pck` e `index.wasm` (~40 MB).

### 5.2 Servir

Qualquer servidor estático. Pontos que importam:

- `index.wasm` com `Content-Type: application/wasm` e compressão (gzip ou brotli; o wasm cai para ~10 MB). Alguns CDNs limitam o tamanho de arquivo (o Cloudflare Pages aceita no máximo 25 MiB, por isso ficou de fora).
- **Não precisa** de COOP/COEP: o export é sem threads.
- `index.html` e `versao.json` sem cache; `.wasm`, `.pck` e `.js` podem ter cache longo **só** se o nome mudar por versão. Como o Godot usa nomes fixos, use cache curto ou `ETag`.
- HTTPS obrigatório (login com Google e cookies seguros).

Exemplo de Nginx:

```nginx
server {
  listen 443 ssl http2;
  server_name jogo.<dominio>;
  root /srv/colheita/web;
  types { application/wasm wasm; }
  gzip on; gzip_types application/wasm application/javascript application/octet-stream text/html;
  location = /index.html { add_header Cache-Control "no-cache"; }
  location = /versao.json { add_header Cache-Control "no-cache"; }
  location / { add_header Cache-Control "public, max-age=300"; try_files $uri $uri/ =404; }
}
```

As páginas de `site/` (privacidade, termos, `excluir-conta.html`) podem ir no mesmo servidor, por exemplo em `/legal/`. Depois de publicadas, preencha os três endereços em `data/legal.json` e refaça o build. `excluir-conta.html` chama a API do Supabase: ajuste a URL e a chave pública nela para o backend novo.

---

## 6. Android

- Preset "Android" em `export_presets.cfg`, só `arm64-v8a`, sem Gradle por enquanto. Precisa do Android SDK, do JDK 17 e dos modelos de export do Godot 4.7.2.
- Mesmo passo de `configurar_build.py` da Web, depois `godot --headless --path . --export-release "Android" build/android/colheita-feliz.apk`.
- Até hoje só saiu um **APK de debug** (39,9 MB, no Mac do Vitor) e ele **nunca foi instalado num aparelho**: não há medida de fps.
- Falta: keystore de release (guardar no cofre da Kepzen), AAB para a Play, plugins de cobrança do Google Play e do AdMob no export (exigem o build com Gradle) e os adaptadores no jogo (`game/premium.gd`, `_canal`, e `Anuncios.registrar("admob", ...)` em `services/anuncios.gd`).
- Login com Google no celular ainda não existe (precisa do login nativo); no Android o jogador usa conta anônima e e-mail.

---

## 7. Testes

| O que | Comando | Precisa de |
| --- | --- | --- |
| Banco (~1.100 verificações) | `TESTE_DB_URL=postgresql://postgres@localhost:5432/postgres supabase/tests/rodar.sh` | Qualquer Postgres 16+ descartável (o script simula `auth.users`, `auth.uid()` e os papéis do Supabase) |
| Funções de borda (partes puras) | `node --test supabase/functions/tests/funcoes.test.ts` | Node 24 |
| Configuração em dia com `data/` | `python3 tools/publicar_config.py --conferir` e `python3 tools/balanceamento.py` | Python 3 |
| Regras do jogo | `godot --headless --path . -s tests/run_tests.gd` | Godot 4.7.2 |
| Cenas de ponta a ponta | `godot --headless --path . -s tests/<cena>.gd` (lista em `.github/workflows/ci.yml`) | Godot; usam um servidor falso, não precisam de rede |

Os workflows `ci.yml` e `servidor.yml` rodam tudo isso a cada push. Testar contra o backend novo de verdade (conta anônima, fila, amigos, compra simulada) é o primeiro passo depois de subir: abra o build Web apontado para ele.

---

## 8. Operação

O runbook completo está em [`docs/OPERACAO.md`](OPERACAO.md), escrito para o Supabase cloud. O que muda na infra própria:

| Item | Hoje (cloud) | Na Kepzen |
| --- | --- | --- |
| Publicar migrações | `publicar-banco.yml` com `supabase link --project-ref` | Trocar por `supabase db push --db-url "$SUPABASE_DB_URL"` (e um runner que alcance o banco, ou túnel) |
| Publicar funções | `supabase functions deploy` | Copiar para `volumes/functions/` e reiniciar o serviço (rsync/ssh, ou imagem própria) |
| Backup | `backup-banco.yml`: `supabase db dump --db-url`, criptografado com age, artefato de 30 dias | Funciona igual apontando `SUPABASE_DB_URL` para o banco novo. Recomendado somar o backup da própria infra (snapshot do volume, WAL/PITR com pgBackRest ou wal-g) |
| Monitor | `monitor.yml` + `tools/monitor.py`: site, wasm, saúde da API, resumo da última hora; abre issue `alerta-producao` | Funciona igual com `SUPABASE_URL` = Kong e `SUPABASE_CHAVE_SECRETA` = `SERVICE_ROLE_KEY`. Ou plugar no monitor da Kepzen |
| Logs | Painel do Supabase | `docker compose logs` de cada serviço; vale mandar para o agregador de logs da Kepzen |
| Pausa por inatividade | Plano grátis pausa o projeto | Não existe |
| Atualizações | O Supabase cuida | O time da Kepzen atualiza as imagens do compose e o Postgres (com backup antes) |

Variáveis e segredos dos workflows: tabela em `docs/OPERACAO.md`, seção "Variáveis e segredos". Os nomes continuam os mesmos; só os valores passam a apontar para a Kepzen.

Ordem de publicação de uma versão: **banco antes do cliente**, e as migrações precisam aceitar o cliente antigo enquanto ele ainda está aberto nos navegadores.

---

## 9. Contas e segredos externos

| Serviço | Para quê | Situação em 2026-12-05 | Dono |
| --- | --- | --- | --- |
| Google Cloud (OAuth) | Login com Google | Cliente OAuth criado pelo Vitor; falta o callback do domínio novo | Vitor |
| Resend | E-mail com o código de login | SMTP ligado no cloud com a conta da Kepzen; falta time/domínio próprio do jogo | Vitor |
| Stripe | Compras e assinaturas na Web | **Conta não criada** | Vitor |
| Google Play Console | Publicação e compras no Android | **Não criada** | Vitor |
| AdMob | Anúncio premiado da roleta no Android | **Não criada** | Vitor |
| Provedor de anúncio Web | Roleta na Web | **Não escolhido** | Vitor |
| Apple Developer | iOS (planejado) | Não criada; o jogo ainda não exporta para iOS | Vitor |
| Domínio do jogo | Web, API, remetente de e-mail | Não existe | Vitor |
| Chave age | Abrir os backups | A criar; a privada fica no cofre, nunca no repositório | Vitor |

Onde guardar os segredos: no cofre da Kepzen (1Password, cofre Kepzen), nunca no repositório, que é **público**. O `supabase/config.toml` não tem chave nenhuma, e `data/servidor.json` só tem a URL e a chave pública.

---

## 10. Se a infra for outra

| Infra | O que muda |
| --- | --- |
| **Kubernetes** | Use o Helm chart da comunidade do Supabase (`supabase-community/supabase-kubernetes`) ou converta o compose. Postgres com volume persistente (ou um operador como CloudNativePG, mantendo a imagem `supabase/postgres`, que traz as extensões e papéis que o GoTrue e o PostgREST esperam). Build Web como imagem Nginx. O resto do documento vale igual. |
| **Só Postgres + backend próprio** | Dá, mas é bem mais trabalho. As migrações dependem dos papéis `anon`/`authenticated`/`service_role`, de `auth.users` e de `auth.uid()` lendo o JWT (veja `supabase/tests/apoio/supabase_falso.sql`, que é o mínimo). Seria preciso: um serviço de login compatível com as rotas `/auth/v1/*` que o cliente chama (anônimo, OTP, PKCE do Google, vínculo de identidades), um PostgREST (ou reescrever `services/servidor_supabase.gd`) e rodar as funções Deno em outro lugar. Na prática, isso é reimplementar o Supabase. |
| **Banco continua no Supabase cloud** | Só a Web (seção 5) e as páginas de `site/` vão para a Kepzen. Faltaria aplicar as migrações 6 a 12 no projeto `focypuzjpbllvdkmxndj` e publicar as funções, pelo `publicar-banco.yml` com o ok do Vitor. Para produção com pagamento, considerar o plano Pro (backup diário e sem pausa). |
| **"Dentro do Kepzen ERP"** | O jogo não depende do ERP: é um sistema separado com banco próprio. Se a ideia é que o ERP enxergue compras ou jogadores, a integração mais simples é ler as tabelas da Fase 3 (`direitos`, `eventos_de_pagamento`, `gemas_movimentos`) e as views de `analise` com um usuário de leitura no Postgres. |

---

## 11. Estado atual e pendências

- **Feito e no `main`:** fases 1A (quintal), 1B (online), 2 (progressão), 3 (competição e monetização), requisitos legais, operação, balanceamento e polimento (som e tutorial).
- **No Supabase cloud de hoje:** só as 5 primeiras migrações. Nada das fases 2 e 3, do balanceamento, da exclusão de conta nem da operação foi aplicado, e nenhuma função de borda foi publicada.
- **Modo de teste ligado** em `data/monetizacao.json`: `pagamentos.simulado: true`, `anuncios.provedores` todos `simulado`, `anuncios.aceita_confirmacao_do_cliente: true`. Desligar só depois das contas reais e de um pagamento de teste (passo a passo em `docs/SIMULADO.md`, "Antes de lançar").
- **Jurídico antes de lançar:** a roleta paga em Gemas pode ser "caixa de recompensa" vedada pelo ECA Digital (Lei 15.211/2025, art. 20) em jogo de acesso provável por menores; `roleta_gemas.ligada` em `data/monetizacao.json` desliga sem mexer no código. O nome "Colheita Feliz" precisa de pesquisa no INPI. Páginas de `site/` estão com campos a preencher (dados da Kepzen) e trechos a revisar.
- **Nunca testado de verdade:** fps em celular, chegada do e-mail com o código, Stripe, Google Play e AdMob contra os serviços reais, duas contas reais jogando juntas.

Lista viva e completa, com quem destrava cada item: [`PENDENCIAS.md`](../PENDENCIAS.md). Ao fechar um item, atualize esse arquivo.

---

## 12. Checklist de subida na Kepzen

1. [ ] Decidir a infra (seção 10) e o domínio do jogo.
2. [ ] Subir o Supabase self-hosted com segredos novos, HTTPS no Kong, Postgres e Studio fechados.
3. [ ] Configurar o Auth (anônimo, vínculo manual, e-mail com código, Google, URLs de retorno, SMTP com chave **nova** do Resend).
4. [ ] Aplicar as 12 migrações na ordem; ligar o `pg_cron` e agendar a limpeza das anônimas.
5. [ ] Rodar `supabase/tests/rodar.sh` num Postgres descartável da mesma versão, para garantir.
6. [ ] Copiar as funções de borda, resolver a verificação de JWT dos webhooks e pôr os segredos.
7. [ ] Build Web com `configurar_build.py` apontando para o Kong; publicar no Nginx; conferir `/versao.json`.
8. [ ] Publicar `site/`, preencher `data/legal.json` e ajustar `excluir-conta.html` para o backend novo.
9. [ ] Jogar a Web contra o backend novo: conta anônima, plantar e colher, fechar e abrir de novo, vincular e-mail e Google, amigos, compra simulada, roleta de teste.
10. [ ] Ajustar `publicar-banco.yml`, `backup-banco.yml` e `monitor.yml` (ou equivalentes da Kepzen); restaurar um backup num banco de teste.
11. [ ] Seguir `PENDENCIAS.md` para contas de pagamento, Android e jurídico antes de abrir ao público.
