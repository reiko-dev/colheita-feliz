# Operação em produção

Como o Colheita Feliz é publicado, monitorado e recuperado. O pipeline de produção é descrito abaixo. Atualmente a prévia Web é compilada no GitHub Actions e publicada no Cloudflare R2 pelo Mac autorizado, via Wrangler. Consulte o [runbook da publicação da prévia Web](DEPLOY_PREVIA_WEB.md).

## Visão geral

| Peça | Onde | Arquivo |
| --- | --- | --- |
| Publicar a versão Web e as páginas legais | GitHub Actions → Cloudflare R2 (ou GitHub Pages); prévia atualmente enviada pelo Mac | `.github/workflows/publicar-web.yml`, `tools/publicar_r2.sh`, [runbook de prévia](DEPLOY_PREVIA_WEB.md) |
| Aplicar migrações e funções no Supabase | GitHub Actions, à mão, com aprovação em produção | `.github/workflows/publicar-banco.yml` |
| Backup diário do banco | GitHub Actions, criptografado com age | `.github/workflows/backup-banco.yml` |
| Monitor de hora em hora | GitHub Actions, abre issue `alerta-producao` | `.github/workflows/monitor.yml`, `tools/monitor.py` |
| Erros e eventos do cliente | Jogo → `registrar_erros` / `registrar_eventos` → esquema `operacao` | `services/telemetria.gd`, `supabase/migrations/20261204020001_operacao.sql` |
| Funil, retenção e painel | Views do esquema `analise`, lidas no SQL Editor | `supabase/analise/painel.sql`, `supabase/analise/roleta_e_compras.sql` |

## Ambientes

| Ambiente do GitHub | Para quê | Proteção |
| --- | --- | --- |
| `dev` | Todo push no `main` gera o build de dev (artefato) | Nenhuma |
| `producao` | Tag `v*` publica a Web; migrações em produção | Aprovação do Vitor (required reviewer) |
| `operacao` | Backup e monitor (rodam sozinhos, sem aprovação) | Só leitura do que precisam |

Cada ambiente tem o seu Supabase. O build escreve `data/servidor.json` com o Supabase do ambiente (`tools/configurar_build.py`) e grava `data/build.json` com versão, commit e ambiente, que vão junto de cada erro e evento.

### Variáveis e segredos

Settings → Environments → (ambiente) → Variables / Secrets.

| Nome | Tipo | dev | producao | operacao | O que é |
| --- | --- | :-: | :-: | :-: | --- |
| `SUPABASE_URL` | variável | ✓ | ✓ | ✓ | `https://<ref>.supabase.co` |
| `SUPABASE_CHAVE_PUBLICA` | variável | ✓ | ✓ | ✓ | Chave publishable (`sb_publishable_...`). Vai no jogo. |
| `SUPABASE_PROJECT_REF` | variável | ✓ | ✓ | | O ref do projeto |
| `SUPABASE_ACCESS_TOKEN` | segredo | ✓ | ✓ | | Token pessoal do Supabase (Account → Access Tokens) |
| `SUPABASE_DB_PASSWORD` | segredo | ✓ | ✓ | | Senha do banco do projeto |
| `SUPABASE_DB_URL` | segredo | | | ✓ | Conexão do pooler em modo sessão (porta 5432), IPv4: Connect → Session pooler |
| `SUPABASE_CHAVE_SECRETA` | segredo | | | ✓ | Chave secreta (`sb_secret_...`), só para o monitor |
| `BACKUP_AGE_DESTINATARIO` | variável | | | ✓ | Chave pública age (`age1...`) do Vitor |
| `WEB_URL` | variável | | | ✓ | Endereço público do jogo |
| `LIMITE_ERROS`, `LIMITE_JOGADORES_COM_ERRO` | variável | | | opcional | Limites do alerta por hora (padrão 200 e 20) |
| `WEB_HOSPEDAGEM` | variável | opcional | ✓ | | `r2` envia ao bucket R2 do ambiente; `github` publica no GitHub Pages; vazio só gera o build (artefato) |
| `R2_CONTA` | variável | opcional | ✓ | | ID da conta do Cloudflare (endpoint S3 do R2) |
| `R2_BUCKET` | variável | opcional | ✓ | | Bucket do ambiente (ex.: `colheita-web` em produção, `colheita-web-dev` na prévia) |
| `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY` | segredo | opcional | ✓ | | Token de API do R2 com "Object Read & Write" só no bucket do ambiente |

A chave secreta do Supabase nunca vai para `dev`/`producao` nem para o jogo: `configurar_build.py` para o build se a chave pública parecer secreta.

## Versão e build

Toda release (Web de dev ou de produção, e todo APK) sai com versão e build novos, sem passo manual (pedido do Vitor, 08/12/2026):

- **Build** = número de commits até o commit publicado (`git rev-list --count HEAD`) mais `DESLOCAMENTO_DO_BUILD` de `tools/configurar_build.py` (hoje 10). Cresce a cada merge no `main`, é igual no CI e no Mac e vira o `version/code` do Android, que a Play Store exige crescente.
- **Publique sempre do `main`.** Um branch tem mais commits que o `main` depois do squash; a 0.1.124 saiu de um branch e por isso existe o deslocamento. Se um dia for preciso publicar de um branch, mescle com merge commit, não com squash.
- **Versão** = `MAJOR.MINOR` de `application/config/version` no `project.godot` (hoje `0.1`) + `.build`, por exemplo `0.1.412`. Para subir `MAJOR` ou `MINOR`, troque só esse campo.
- `tools/configurar_build.py` calcula as duas, grava `data/build.json` (vira `/versao.json` na Web) e redesenha a tela de abertura `assets/ui/abertura.png` com `tools/abertura.py`: a arte `tools/abertura/fundo.png` com a versão numa etiqueta embaixo (Pillow, fonte Nunito em `tools/fontes/`). Com `--android` também grava `version/code` e `version/name` no preset Android.
- O jogo mostra "Versão 0.1.412 · build 412" na tela de abertura e no rodapé das **Opções** (" · prévia" no ambiente `dev`; "local" quando roda pelo editor).
- O checkout precisa do histórico completo (`fetch-depth: 0`); em clone raso o script para com erro em vez de gerar um número errado.
- **APK**: `tools/gerar_apk.sh dev debug` (ou `producao release`). Ele configura, exporta e devolve `export_presets.cfg` e a tela de abertura como estavam.

## Publicar uma versão

Para publicar a prévia `dev` em `colheita.kepzen.com` pelo Mac, use [DEPLOY_PREVIA_WEB.md](DEPLOY_PREVIA_WEB.md). O procedimento seguinte é o fluxo de release de produção.

1. Tudo no `main` e verde no CI. Baixe o build de dev do `main` (Actions → Publicar Web → artefato `web-dev`) e jogue.
2. Migrações novas? Rode **Publicar banco** em `producao` com "simular" ligado, confira a lista, e rode de novo com "simular" desligado. O GitHub pede a sua aprovação e faz um backup antes.
3. Veja a versão do commit que vai sair: `/versao.json` da prévia (se ela já tem esse commit) ou `python3 tools/configurar_build.py --ambiente dev --sem-abertura` num clone completo, no commit certo. Crie a tag com ela: no GitHub, Releases → Draft a new release → tag `v0.1.412` (por exemplo) → Publish. O **Publicar Web** roda, pede a aprovação e publica. Tag que não bate com a versão do commit faz o build parar, com a tag certa na mensagem.
4. Confira `https://<site>/versao.json`: deve mostrar a versão, o build e o commit novos. Abra o jogo e veja a mesma versão na tela de abertura e nas Opções.

Ordem importa: banco antes do cliente. As migrações precisam aceitar o cliente antigo enquanto ele ainda está aberto nos navegadores.

### Voltar uma versão (rollback)

- **Web**: Actions → Publicar Web → Run workflow em `producao`, a partir da tag anterior (campo "Use workflow from").
- **Banco**: migração não volta sozinha. Escreva uma migração nova que desfaz e publique. Se houve perda de dados, veja "Restaurar um backup".

## Monitoramento

- **Monitor de hora em hora**: confere o site, o `index.wasm`, a saúde do Supabase e o resumo da última hora (`resumo_da_operacao`). Problema → issue com o rótulo `alerta-producao` (chega por e-mail e no app do GitHub). Normalizou → a issue é comentada e fechada.
- **Erros do cliente**: o jogo registra erros de script e do motor (um `Logger` do Godot), mais as respostas 4xx/5xx das funções do servidor (`rpc <função> devolveu HTTP ...`). Erros repetidos na mesma sessão sobem como uma linha com a contagem. Limite de 300 linhas por jogador por dia.
- **Erros do servidor**: além do que o jogo vê, o Supabase guarda os logs do Postgres, da API e das funções de borda em Logs & Analytics. Em incidente, comece por `Logs → Postgres` filtrando `ERROR`.
- **Onde olhar**: `supabase/analise/painel.sql` no SQL Editor de produção.

### Desligar a telemetria

`data/operacao.json`: `"analytics": false` e/ou `"erros": false`, e publique. No servidor, `update operacao.limites set valor = 0 where chave in ('eventos_por_dia', 'erros_por_dia')` corta tudo na hora, sem publicar.

## Analytics

O funil e a retenção saem do livro de operações (`public.operacoes`), que o servidor grava em toda ação aceita. Por isso valem mesmo para quem jogou sem rede e sincronizou depois, e não dá para o cliente inventar.

| View | O que mostra |
| --- | --- |
| `analise.funil_primeira_sessao` | Por dia de entrada: entraram, colocaram terra, plantaram, colheram, venderam, compraram semente, compraram terreno, colheram na primeira hora |
| `analise.retencao` | Coorte por dia de entrada e quantos voltaram em D1, D7 e D30 |
| `analise.ativos_por_dia` | Jogadores distintos por dia |
| `analise.eventos_por_dia` | Eventos do cliente por nome e plataforma |
| `analise.erros_por_dia` | Erros do cliente agrupados por mensagem, origem e versão |

Eventos do cliente hoje: `sessao_inicio` (tempo de carga, tela, ambiente, commit) e `sessao_pausa` (Android em segundo plano). Para registrar outro: `Telemetria.evento("nome_em_minusculas", {...})`, com `props` pequeno (até 2 KB).

Roleta e compras vêm das tabelas da Fase 3 (o servidor é a fonte da verdade). As consultas estão prontas em `supabase/analise/roleta_e_compras.sql` e viram views quando a Fase 3 estiver no `main`.

Eventos e erros ficam 180 dias (`operacao.limites`, chave `dias_guardados`); o monitor apaga o que passou uma vez por dia.

**Privacidade (LGPD)**: os eventos ficam ligados ao id do jogador (pseudônimo, sem e-mail), não guardam IP nem dados do aparelho além de plataforma e tamanho da tela, e somem com a conta (`on delete cascade`). A política de privacidade do jogo precisa citar isso antes do lançamento.

## Backup e restauração

O plano grátis do Supabase não tem backup que dê para baixar. Por isso:

- **Todo dia às 03:17 (Brasília)** e **antes de cada migração em produção**, o **Backup do banco** gera `roles.sql`, `schema.sql` e `data.sql` com o Supabase CLI, confere que as tabelas do jogo estão lá (`tools/conferir_backup.sh`), criptografa com age e guarda como artefato por 30 dias.
- O repositório é público: o arquivo só abre com a chave privada age, que fica com o Vitor (gerenciador de senhas), nunca no GitHub.
- Quando houver pagamento de verdade, vale ligar o plano Pro do Supabase (backup diário automático e PITR como opção) e manter este backup como segunda cópia.

### Criar a chave age (uma vez)

```sh
brew install age
age-keygen -o colheita-feliz-backup.key   # guarde este arquivo no 1Password
# a linha "public key: age1..." vai para BACKUP_AGE_DESTINATARIO
```

### Restaurar um backup

1. Actions → Backup do banco → a execução → baixe o artefato.
2. Abra: `age -d -i colheita-feliz-backup.key colheita-feliz-<data>.tar.gz.age | tar xz -C restauracao/`
3. Restaure num projeto **novo** do Supabase (nunca por cima de produção sem antes pensar duas vezes), com a conexão dele em `ALVO`:

```sh
psql --single-transaction --variable ON_ERROR_STOP=1 \
  --file restauracao/roles.sql \
  --file restauracao/schema.sql \
  --command 'SET session_replication_role = replica' \
  --file restauracao/data.sql \
  --dbname "$ALVO"
```

4. Confira: `select count(*) from public.jogadores;` e `select public.resumo_da_operacao(720);`.
5. Aponte o jogo para o projeto novo: troque `SUPABASE_URL`, `SUPABASE_CHAVE_PUBLICA` e `SUPABASE_PROJECT_REF` no ambiente `producao` e publique a Web. Refaça no projeto novo as configurações do painel que não estão no banco: Auth (anônimo, vínculo manual, Google, URLs de retorno), SMTP e segredos das funções.

**Treino**: uma vez por mês, restaure o último backup no projeto de dev e jogue nele. Backup que nunca foi restaurado não é backup.

## Incidentes

| Sinal | Primeiro passo |
| --- | --- |
| Issue "site não respondeu" | Abra o site. GitHub fora? githubstatus.com. Deploy quebrado? Rollback da Web. |
| Issue "Supabase não respondeu" | status.supabase.com e o painel do projeto (pausado por inatividade no plano grátis? "Restore"). |
| Muitos erros do cliente | `painel.sql`, bloco dos erros: a mensagem, a origem e a versão dizem onde. Se começou com uma versão nova, rollback da Web. |
| Jogador perdeu progresso | `select * from public.operacoes where jogador_id = '<id>' order by seq desc limit 50;` mostra o que o servidor aceitou. |
| Banco corrompido ou apagado | "Restaurar um backup", acima. |
| Chave vazada | Supabase → API Keys → gere outra e revogue a velha; troque nos ambientes do GitHub; publique. A chave publishable no jogo é pública por desenho: o que protege os dados é a RLS. |

## O que o Vitor precisa criar

Nada aqui aplica coisa no Supabase de produção sozinho: as migrações só entram pelo **Publicar banco**, com a aprovação do Vitor.

1. **Ambientes no GitHub** (Settings → Environments): `dev`, `producao` (marcar "Required reviewers" com você e, em "Deployment branches and tags", só `main` e `v*`) e `operacao`.
2. **Supabase de dev**: a organização Kepzen já tem dois projetos (o limite do plano grátis). Opções: uma organização nova grátis só para o dev do jogo (recomendado), ou usar o Supabase local (`supabase start`) para desenvolver e deixar o ambiente `dev` apontando para produção até ter o plano Pro.
3. **Supabase de produção**: token de acesso, senha do banco, conexão do pooler em modo sessão e chave secreta, nos ambientes da tabela acima.
4. **Hospedagem da Web: Cloudflare R2** (recomendado, decidido em 05/12/2026). O R2 aceita o `index.wasm` de ~40 MB, não cobra a saída e tem 10 GB grátis. Passos, uma vez por ambiente:
    1. Cloudflare → R2 → Create bucket (`colheita-web`; para a prévia, `colheita-web-dev`).
    2. Bucket → Settings → Custom Domains → `jogo.<dominio>` (a zona do domínio precisa estar na mesma conta do Cloudflare). Não use o `r2.dev` em produção: ele tem limite de taxa.
    3. Na zona do domínio, Rules → Transform Rules → URL Rewrite: caminho `/` vira `/index.html` e `/legal/` vira `/legal/index.html`. O R2 não tem "documento índice"; sem a regra, a raiz dá 404.
    4. R2 → Manage API Tokens → token "Object Read & Write" só nesse bucket. Guarde no cofre e ponha em `R2_ACCESS_KEY_ID`/`R2_SECRET_ACCESS_KEY` do ambiente, com `R2_CONTA`, `R2_BUCKET` e `WEB_HOSPEDAGEM=r2`.
    5. Publique e confira com `curl -sI https://jogo.<dominio>/index.wasm -H 'Accept-Encoding: gzip, br'`: `content-type: application/wasm` e `content-encoding` comprimido. Em `index.html` e `versao.json`, `cache-control: no-cache`.
    6. Preencha `data/legal.json` com `https://jogo.<dominio>/legal/privacidade.html`, `termos.html` e `excluir-conta.html` e publique de novo.

    Alternativa sem domínio: GitHub Pages, sem conta nova (o repositório é público, então é grátis). Settings → Pages → Source "GitHub Actions", e `WEB_HOSPEDAGEM=github` no ambiente `producao`. O build não usa threads, então não precisa dos cabeçalhos COOP/COEP que o GitHub Pages não deixa configurar. O Cloudflare Pages ficou de fora porque aceita no máximo 25 MiB por arquivo e o `index.wasm` do Godot tem uns 40 MB. Dev fica como artefato do workflow (baixar e abrir com `python3 -m http.server`); uma prévia de dev publicada pede outra hospedagem (ex.: um segundo repositório só para o site, ou itch.io).
5. **Chave age** do backup (acima).
6. **Domínio do jogo**: necessário para o R2 (item 4), com a zona DNS no Cloudflare, separada de kepzen.com. Também resolve o remetente de e-mail próprio no Resend.
7. **Redirect URLs** do Supabase Auth: incluir o endereço do site de produção e o de dev, para o login com Google voltar ao jogo na Web.
