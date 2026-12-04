# Google Play: rascunho do formulário "Segurança dos dados"

Rascunho para preencher em Play Console > Política do app > Segurança dos dados. Vale para o build Android com as Fases 1B, 2 e 3 (Supabase, Google Sign-In, Google Play Billing e AdMob). Conferir de novo se entrar outro SDK (análise, crash, outro provedor de anúncio).

> **Revisão jurídica**: as respostas precisam bater com a política de privacidade (`site/privacidade.html`). Se uma mudar, a outra muda junto.

## Visão geral

| Pergunta | Resposta |
| --- | --- |
| O app coleta ou compartilha algum dos tipos de dados exigidos? | Sim |
| Todos os dados coletados são criptografados em trânsito? | Sim (HTTPS para Supabase, Google e AdMob) |
| Você oferece uma forma de os usuários pedirem a exclusão dos dados? | Sim |
| URL para exclusão da conta | `https://[DOMINIO]/excluir-conta.html` (preencher quando o site estiver no ar) |
| O app permite criar conta? | Sim: conta anônima automática, com vínculo opcional a e-mail ou Google |
| Os usuários podem pedir exclusão de parte dos dados sem excluir a conta? | Não (só a conta inteira). Pedidos por e-mail ficam abertos pela política |

## Tipos de dados

"Coletado" = sai do aparelho para nós ou para um SDK. "Compartilhado" = vai para um terceiro que não é nosso prestador de serviço. Prestadores que processam em nosso nome (Supabase, Resend) não contam como compartilhamento. Pelas regras da Google, o AdMob coleta para publicidade, então entra como **compartilhado** nos itens que ele coleta.

| Categoria > Tipo | Coletado | Compartilhado | Opcional? | Processado só de forma efêmera? | Finalidades |
| --- | --- | --- | --- | --- | --- |
| Informações pessoais > Endereço de e-mail | Sim | Não | Sim (só quem vincula) | Não | Funcionalidade do app; Gerenciamento da conta |
| Informações pessoais > Nome | Sim | Não | Sim (o Google pode enviar ao vincular) | Não | Gerenciamento da conta |
| Informações pessoais > IDs do usuário | Sim | Não | Não | Não | Funcionalidade do app; Gerenciamento da conta; Prevenção de fraudes, segurança e conformidade |
| Informações financeiras > Histórico de compras | Sim | Não | Sim (só quem compra) | Não | Funcionalidade do app; Prevenção de fraudes, segurança e conformidade |
| Local > Local aproximado | Sim (AdMob, pelo IP) | Sim (AdMob) | Sim (só quem assiste anúncio) | Não | Publicidade ou marketing |
| Atividade no app > Interações com o app | Sim | Sim (AdMob, só a interação com o anúncio) | Não | Não | Funcionalidade do app; Publicidade ou marketing (AdMob); Prevenção de fraudes |
| Atividade no app > Outros conteúdos gerados pelo usuário | Sim (apelido) | Não | Sim | Não | Funcionalidade do app |
| Informações e desempenho do app > Registros de falhas | Sim (AdMob) | Sim (AdMob) | Sim | Não | Análise (do SDK) |
| Informações e desempenho do app > Diagnóstico | Sim (AdMob) | Sim (AdMob) | Sim | Não | Análise; Publicidade |
| Identificadores do dispositivo ou outros IDs | Sim (ID de publicidade, pelo AdMob) | Sim (AdMob) | Sim | Não | Publicidade ou marketing; Prevenção de fraudes |

Não coletados: dados de pagamento (cartão fica com a Google Play), localização precisa, contatos, fotos, áudio, arquivos, agenda, saúde, mensagens, histórico de navegação, apps instalados.

## Pontos a conferir

1. **AdMob**: confirmar na página oficial "Data disclosure" do Google Mobile Ads SDK a lista do que ele coleta na versão que entrar no build, e marcar igual. Se for usar mediação, somar os SDKs das redes.
2. **Público infantil**: se a "Público-alvo" incluir menores de 13 anos, o app entra no programa Famílias: só SDKs de anúncio autocertificados para Famílias, sem ID de publicidade de crianças, sem anúncio personalizado. As respostas acima mudam (ID de publicidade deixa de ser coletado para essa faixa).
3. **Nome do Google**: o Supabase guarda `full_name` e `avatar_url` em `user_metadata` quando a conta é ligada ao Google. Se não quisermos declarar "Nome", dá para limpar esses campos num gatilho do banco. Hoje estão declarados.
4. **Web e iOS** não usam este formulário. Na App Store o equivalente é o "App Privacy" (rótulo nutricional); as mesmas linhas servem de base, com "Tracking" = Não se não houver ATT/IDFA (anúncio não personalizado no iOS).
