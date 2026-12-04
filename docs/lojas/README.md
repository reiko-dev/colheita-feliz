# Requisitos legais e das lojas

O que as lojas e a lei pedem para publicar o jogo, o que já está pronto e o que falta.

## O que está pronto

| Item | Onde |
| --- | --- |
| Política de privacidade (rascunho, LGPD) | `site/privacidade.html` |
| Termos de uso (rascunho) | `site/termos.html` |
| Página pública de exclusão de conta, sem precisar do jogo | `site/excluir-conta.html` |
| Página inicial com os três links | `site/index.html` |
| Excluir conta dentro do jogo | Janela Amigos > Excluir conta (`ui/janela_amigos.gd`, `game/testes/teste_inicio.gd`) |
| Links de privacidade e termos dentro do jogo | Janela Amigos, rodapé. Endereços em `data/legal.json` |
| Função de exclusão no servidor | `public.excluir_conta` em `supabase/migrations/20261204020000_exclusao_de_conta.sql` |
| Limpeza de contas anônimas inativas (12 meses) | `public.excluir_contas_anonimas_inativas`, só `service_role` |
| Rascunho do formulário de Segurança dos dados | `docs/lojas/data-safety.md` |
| Classificação etária (IARC) e público-alvo | `docs/lojas/classificacao-etaria.md` |
| Ficha da loja | `docs/lojas/ficha-da-loja.md` |

### Como a exclusão funciona

- O jogador confirma no jogo (ou digita EXCLUIR na página web). O servidor apaga a linha de `auth.users`; tudo o mais do jogo cai junto pelo `on delete cascade`.
- Recusa com `assinatura_ativa` enquanto houver assinatura que renova (Stripe ou Google Play), porque excluir a conta não cancela a cobrança. A checagem só liga quando a tabela `direitos` da Fase 3 existir.
- Fica só `privado.exclusoes_de_conta` (data, origem e se era anônima, sem id) e, com a Fase 3, `eventos_de_pagamento` como registro fiscal.
- No aparelho, o jogo apaga o save, a fila e a sessão e recomeça com uma conta anônima nova.
- Conta anônima não tem como entrar pela Web. A página explica o caminho pelo jogo, e a limpeza de 12 meses cobre quem perdeu o aparelho.

## O que falta (precisa do Vitor ou de terceiros)

### Dados da empresa (marcados em amarelo nas páginas)
- Razão social, CNPJ e endereço da Kepzen.
- E-mails de suporte e de privacidade, e o nome do encarregado (DPO).
- Domínio onde o site vai ficar.
- Provedor de anúncio da Web.
- Data de publicação, prazo de guarda fiscal e aviso prévio de encerramento.

### Revisão jurídica (blocos vermelhos nas páginas)
1. **Roleta paga em Gemas x ECA Digital**: risco de ser caixa de recompensa, proibida em jogos acessíveis a menores. É o ponto mais urgente, porque muda o desenho da monetização.
2. **Público-alvo** (todas as idades ou 13+) e o que o ECA Digital exige: verificação de idade, supervisão parental por padrão, interação entre usuários bloqueada até consentimento dos pais.
3. **Marca "Colheita Feliz"**: nome de um jogo famoso do Orkut. Pesquisar no INPI antes de publicar.
4. Direito de arrependimento em bens digitais, transferência internacional, prazos de guarda, titularidade dos assets gerados por IA.

### Configuração e publicação
1. **Hospedar a pasta `site/`** num endereço público (GitHub Pages se o repositório for público ou o plano permitir, Cloudflare Pages, Netlify, ou um subdomínio da Kepzen). É estático: basta copiar os arquivos.
2. Depois de hospedar, preencher `data/legal.json` com os três endereços. Até lá o jogo mostra "Esse documento ainda não está publicado".
3. **Supabase > Authentication > URL Configuration**: adicionar `https://[DOMINIO]/excluir-conta.html` às Redirect URLs, para o "Entrar com Google" da página de exclusão voltar para ela.
4. **Aplicar a migração** `20261204020000_exclusao_de_conta` no Supabase real (espera o ok do Vitor).
5. **Agendar a limpeza** das contas anônimas inativas: no Supabase, ligar a extensão `pg_cron` e rodar
   `select cron.schedule('limpar-anonimas', '0 4 * * *', $$select public.excluir_contas_anonimas_inativas(365)$$);`
6. Antes de publicar: tirar o aviso "Rascunho" e as marcas `.preencher`/`.revisar` das páginas.

### Quando juntar com os PRs 7 e 8
- `supabase/tests/03_rls_e_permissoes.sql`: somar `excluir_conta` à lista de funções do `authenticated` (fica 27 no PR 8) e somar `excluir_contas_anonimas_inativas` à lista do `service_role` em `07_fase_3.sql`.
- `data/textos.json`: as chaves novas ficam dentro de `conta`.
- A migração desta parte tem data depois das migrações da Fase 3, então a ordem de aplicação continua certa.
