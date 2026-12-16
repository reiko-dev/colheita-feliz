# Handoff: publicação da prévia Web pelo Mac

**Escopo:** ambiente `dev` acessível em <https://colheita.kepzen.com/>. Não é o lançamento de produção por tag `v*`. Este runbook registra o fluxo que era mantido na memória do Claude Code e permite a qualquer operador autorizado (Claude, Codex ou humano) reproduzi-lo. Para produção, backup, restauração e monitoramento, consultar [OPERACAO.md](OPERACAO.md).

## Infraestrutura e permissões

| Componente | Valor |
| --- | --- |
| Repositório | `reiko-dev/colheita-feliz`, branch `main` |
| Build | GitHub Actions **Publicar Web**, Godot 4.7.2, artefato `web-dev` |
| Bucket de prévia | Cloudflare R2 `colheita-web-dev` |
| Domínio | `https://colheita.kepzen.com/` (reescritas `/` → `/index.html`, `/legal/` → `/legal/index.html`) |
| Supabase | Projeto `focypuzjpbllvdkmxndj` (confirmar que é o alvo da build) |
| Operador | Mac autorizado da Kepzen; diretório de trabalho histórico `~/tripo-out/colheita-feliz/` |
| Ferramentas | `git`, `gh` autenticado, Node/npm, Wrangler autenticado por OAuth, Supabase CLI e Python 3 |

Não registrar tokens, senhas, cookies ou chaves nos logs, na documentação ou em commits. Não alterar DNS, regras Cloudflare, outros buckets nem outros projetos Supabase. O script deste runbook só escreve no bucket de **prévia**. O workflow tem suporte ao envio automático pelo R2 via `WEB_HOSPEDAGEM=r2`, mas na operação observada o job R2 foi pulado e somente o artefato foi produzido. Não habilitar esse fluxo sem configurar e validar as credenciais específicas do ambiente: trata-se de uma mudança de infraestrutura distinta.

## Procedimento

1. **Escolher a release e preservar rollback.** Confirme o SHA de `main`, a versão atualmente publicada e a conclusão dos workflows no mesmo SHA (CI, Servidor e Publicar Web). Não publicar build de PR/branch ou build com CI vermelho. Registrar o run ID e o SHA dos dois artefatos, e preparar uma pasta de trabalho nova e isolada.

   ```bash
   REPO=reiko-dev/colheita-feliz
   gh api "repos/$REPO/commits/main" --jq .sha
   gh run list -R "$REPO" --branch main -L 12
   gh run list -R "$REPO" --workflow "Publicar Web" --branch main -L 5
   curl -fsSL https://colheita.kepzen.com/versao.json
   ```

   Com os run IDs verificados, baixar ambos os artefatos:

   ```bash
   # Definir RUN_NOVO, RUN_ANTERIOR, SHA_NOVO e SHA_ANTERIOR (SHA completo).
   gh run download "$RUN_NOVO" -R "$REPO" -n web-dev -D web-dev
   gh run download "$RUN_ANTERIOR" -R "$REPO" -n web-dev -D web-rollback
   cat web-dev/versao.json web-rollback/versao.json
   ```

   Os artefatos devem corresponder aos commits exatos e ao ambiente `dev`. A retenção do CI é de 14 dias: se o anterior expirou, recupere/recrie a build anterior ou preserve uma cópia confiável antes de sobrescrever a prévia. Não use a mesma pasta para as duas builds.

2. **Banco antes do cliente.** Em um checkout limpo de `main` no SHA da build, confira as migrações e as funções, incluindo a comparação com o commit publicado. Se houver alteração de banco/funções ou qualquer pendência, não publique até o responsável aprovar e concluir o procedimento de [Publicar banco](OPERACAO.md#publicar-uma-versão), com backup quando aplicável.

   ```bash
   # Executar no checkout, já atualizado para SHA_NOVO.
   git diff --name-status "$SHA_ANTERIOR" "$SHA_NOVO" -- supabase/ site/
   npx -y supabase link --project-ref focypuzjpbllvdkmxndj
   npx -y supabase migration list --remote
   # Supabase CLI 3.x também aceita alvo explícito, sem link local:
   # npx -y supabase migration list --remote=focypuzjpbllvdkmxndj
   ```

   Em caso de timeout/autenticação, registrar a falha e resolver a consulta antes de aplicar ou publicar mudanças de banco. Se não houver qualquer alteração em `supabase/` em relação à versão publicada, a comparação do tree SHA é uma evidência de ausência de migração **nova**, mas não substitui a auditoria do estado remoto; uma exceção operacional deve ser registrada e decidida explicitamente. Nunca executar `supabase db push`, deploy de Edge Functions ou comandos de escrita sem a autorização prevista.

3. **Conferir o destino e simular.** Em uma máquina com Wrangler instalado/cacheado e sessão OAuth autorizada:

   ```bash
   npx --no-install wrangler r2 bucket info colheita-web-dev
   # Caminho a partir do checkout do repositório; paths de artefato são exemplos:
   tools/publicar_previa_mac.sh /caminho/web-dev "$SHA_NOVO" --dry-run
   tools/publicar_previa_mac.sh /caminho/web-rollback "$SHA_ANTERIOR" --dry-run
   ```

   O [script](../tools/publicar_previa_mac.sh) valida os campos `commit` e `ambiente` do `versao.json`, arquivos essenciais e entradas do diretório. O modo `--dry-run` não escreve no R2. Se faltar Wrangler, instalar uma versão aprovada em contexto local e autenticar pelo fluxo oficial, sem colocar tokens no script.

4. **Publicar.** Reconfira `main` e a versão viva imediatamente antes do envio para evitar deploy concorrente. Execute exclusivamente um envio por vez; não use `--execute` para validar.

   ```bash
   set -o pipefail
   tools/publicar_previa_mac.sh /caminho/web-dev "$SHA_NOVO" --execute 2>&1 | tee deploy.log
   ```

   O script chama `npx --no-install wrangler r2 object put` com `--remote`, `--file`, MIME explícito e cache curto nos arquivos do jogo (`public, max-age=300`). Envia `versao.json` e `index.html` por último com `no-cache`. O upload não é atômico (nomes Godot fixos); durante alguns minutos pode haver clientes com assets cacheados de outra versão. **Não** publicar simultaneamente, nem limpar outras chaves no bucket. As páginas de `site/` não fazem parte do artefato `web-dev`; o script preserva `legal/`. Se houve alterações nelas, usar o procedimento dedicado descrito em OPERACAO.md, com as chaves exclusivamente em `legal/`.

5. **Validar.** Não declarar sucesso apenas pelo exit code do upload. Compare o JSON remoto com o artefato, respostas HTTP 200, tipos MIME e cache-control. Compare SHA-256 dos assets remotos (GET com query única, para reduzir efeito de cache) com os arquivos da build, especialmente `index.html`, `index.js`, `index.wasm` e `index.pck`. Confirme `/legal/retorno.html` e, se possível, carregue o jogo num navegador e confira a versão nas Opções. Se o navegador não foi testado interativamente, registrar isso.

   ```bash
   curl -fsSL https://colheita.kepzen.com/versao.json
   for f in index.html index.js index.wasm index.pck versao.json legal/retorno.html; do
     curl -fsSI "https://colheita.kepzen.com/$f"
   done
   # Exemplo de verificação byte a byte sem modificar o bucket:
   curl -fsSL "https://colheita.kepzen.com/index.pck?verify=$(date +%s)" -o /tmp/colheita-check.pck
   shasum -a 256 /caminho/web-dev/index.pck /tmp/colheita-check.pck
   ```

6. **Rollback.** Se o envio falhar após escrever algum arquivo ou a validação detectar mistura de versões, interromper novos deploys; verificar se não há processo de upload pendente. Republicar o artefato anterior já validado, respeitando a mesma ordem, e conferir o JSON e hashes novamente. Não reverter o banco de forma automática.

   ```bash
   tools/publicar_previa_mac.sh /caminho/web-rollback "$SHA_ANTERIOR" --dry-run
   tools/publicar_previa_mac.sh /caminho/web-rollback "$SHA_ANTERIOR" --execute
   ```

## Registro do deploy de 15/12/2026 (horário do Acre)

- Build anterior: `0.2.279`, commit `979b6ce32bb175d490069c12258d88ae7bf42d80` (PR #74), [run 49215304411](https://github.com/reiko-dev/colheita-feliz/actions/runs/49215304411). Artefato preservado.
- Nova build: `0.2.283`, commit `fda38aa9c813911458dfe8db3759364bc95fbfbf` (PR #80), [run 49711124949](https://github.com/reiko-dev/colheita-feliz/actions/runs/49711124949).
- CI e Servidor: [49711124939](https://github.com/reiko-dev/colheita-feliz/actions/runs/49711124939) e [49711124878](https://github.com/reiko-dev/colheita-feliz/actions/runs/49711124878), ambos concluídos com sucesso. Build Web aprovada, job R2 do GitHub pulado.
- Banco: 38 arquivos locais de migração, mesma árvore Git `ad618a75615ef9813273eafbc7edb9a3d2f70aac` em ambos os commits. Sem alteração em `supabase/` ou `site/` no compare do GitHub. O Supabase CLI 3.6.0 não concluiu o link/list remoto dentro do tempo esperado; o operador prosseguiu com a publicação exclusiva do cliente diante da igualdade de árvores e da versão anterior online. Não foi feita nenhuma migração nem deploy de funções. A situação do histórico remoto permanece não auditada nesta execução; repetir a consulta quando o acesso estiver normal.
- Evidência local (Mac): `~/tripo-out/colheita-feliz/deploy-pr80-gpt-20261215/` contém as duas builds, checkout isolado e log de envio.
- Upload: 10 objetos, `FIM_OK (--execute)`, todos enviados ao bucket de prévia; `versao.json` e `index.html` por último. A URL viva retornou `0.2.283`, build `283`, commit `fda38aa9c813`, ambiente `dev`.
- Validação HTTP: todos os 10 objetos do artefato obtidos via URLs normais e com query de verificação corresponderam byte a byte (SHA-256); raiz e `/legal/retorno.html` HTTP 200. Hashes principais: `index.pck` = `0d156313799eed4c87275b861970050464724c143b1ae3450a27b7f2a465a905`; `index.wasm` = `fc74679e3b97f76878947fcd4fbe1268cbfa6188182a2e33bbc3f5dc9bfa57d0`.
- **Atenção ao cache:** o upload pediu `max-age=300` para todos os assets, mas o domínio retornou `max-age=14400` para JS e imagens; `index.pck` e `index.wasm` retornaram 300; HTML e JSON, `no-cache`. A checagem estrita de cabeçalhos acusou divergência, sem divergência de bytes. Clientes já com assets no cache podem receber conteúdos antigos (particularmente imagens). Recomenda-se revisar a configuração de Browser Cache TTL/regra específica do domínio e usar URLs de assets versionadas em evolução futura. Não se alteraram regras ou DNS nesta operação; não há garantia de propagação simultânea em todos os POPs/clientes.
- Smoke Web: Chrome headless em contexto novo, 1280×720. HTTP 200 para navegação, JS, WASM e PCK; canvas renderizou, sem erros JavaScript de página, screenshot local mostra tela de sessão convidado sobre a fazenda. O detector automatizado do overlay ficou inconclusivo porque o elemento de status foi removido; confirmação visual feita. Sem login, sem teste de gameplay completo ou conta real.
- Evidências: `deploy.log`, `verificacao-http.log`, `verificacao-direta.log`, `verificacao-browser.log`, `verificacao-browser.png` no diretório isolado do Mac. Não versionar builds, logs de autenticação, caches `.wrangler/` ou arquivos de link `.temp/`.
