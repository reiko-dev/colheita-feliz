# Conta, login e salvamento

Como o jogo trata a conta do jogador: sessão de convidado, entrar, sair, trocar de conta e o selo de salvamento. O jogo abre direto na fazenda, sem tela de login.

## O que o jogador vê

| Onde | O que mostra | Arquivo |
| --- | --- | --- |
| Aviso na entrada | Aparece em toda abertura com sessão de convidado: resumo curto e "Ver detalhes" | `ui/aviso_de_convidado.gd` |
| Botão da conta (alto, à esquerda) | Apelido, ou "Convidado" com um ponto de atenção | `ui/farm_hud.gd` (`definir_conta`) |
| Selo de salvamento (ao lado) | "Salvo", "Enviando" ou "Sem conexão: N para enviar" | `ui/farm_hud.gd` (`definir_salvamento`) |
| Janela Conta | Quem joga, a que a conta está ligada, salvamento, salvar com e-mail ou Google, "Já tenho conta", Trocar de conta, Sair, Privacidade, Termos, Excluir conta | `ui/janela_conta.gd` |
| Tela de saída | Depois de Sair ou de a sessão vencer: "Entrar ou criar conta" ou "Jogar como convidado" | `ui/tela_de_saida.gd` |

A janela Amigos ficou só com apelido, código e amigos.

## Regras

- **Convidado.** Na primeira abertura o jogo cria uma conta anônima no Supabase. O progresso fica no servidor, mas a sessão só existe neste aparelho (`user://conta.json`). Limpar os dados do navegador ou desinstalar perde o acesso.
- **Salvar o progresso (vincular).** Liga um e-mail ou o Google à mesma conta. A fazenda não muda.
- **Já tenho conta.** O convidado entra numa conta que existe. O jogo pede confirmação, porque a fazenda de convidado fica para trás: a fila é esquecida, o save do aparelho não sobe e a fazenda da conta toma o lugar. Não existe junção de fazendas.
- **Sair.** Só para conta vinculada (convidado perderia a fazenda) e só com internet. O jogo espera a fila subir (até 8 s; se não subir, pergunta), chama `POST /auth/v1/logout?scope=local`, grava `{"saiu": true}` em `user://conta.json`, apaga o save e a fila do aparelho e recarrega a cena na tela de saída.
- **Tela de saída.** Enquanto ela está aberta, `Servidor.encerrada()` devolve o motivo e nenhuma chamada abre sessão (o `Sincronizador` fica parado). "Entrar ou criar conta" aceita e-mail novo (`create_user: true`) e Google novo. "Jogar como convidado" apaga o save do aparelho e começa uma conta anônima nova: a fazenda da conta antiga nunca sobe para a conta nova.
- **Trocar de conta.** É Sair e já abrir o passo de entrar.
- **Sessão vencida.** Se o servidor recusa a renovação do token de uma conta vinculada, o jogo mostra a tela de saída ("Entre de novo na sua conta") em vez de criar uma conta anônima nova. Conta anônima com sessão recusada continua como antes: começa outra conta e o save do aparelho sobe para ela.
- **O que o aparelho lembra.** `user://conta.json` guarda, junto dos tokens, `anonima`, `email` e `google` da última resposta do servidor. É por isso que o aviso de convidado aparece na hora, antes de qualquer resposta da rede.
- **Dois aparelhos.** A mesma conta funciona nos dois. Ao voltar para a frente, o jogo confere o servidor e adota a fazenda dele.

## Entrar: e-mail com código e Google

- Não existe senha. O e-mail recebe um código de 6 números (`POST /auth/v1/otp`, depois `POST /auth/v1/verify`). Pedir outro código só depois de 60 segundos (`JanelaConta.ESPERA_DO_REENVIO_S`).
- Google: PKCE. No computador o retorno é `http://127.0.0.1:53682/`; na Web, a própria página do jogo. No celular, entrar com Google em conta existente ainda não funciona (ver `PENDENCIAS.md`).
- iOS: a App Store exige oferecer o login da Apple em apps que têm login do Google. Entra quando houver export para iOS.

## E-mail do código

Os modelos ficam em `supabase/templates/` e mostram o código (`{{ .Token }}`), não o link:

| Modelo do Supabase | Arquivo | Quando sai |
| --- | --- | --- |
| Magic Link | `codigo_de_entrada.html` | Entrar numa conta que existe |
| Confirm signup | `codigo_de_cadastro.html` | E-mail novo, a partir da tela de saída |
| Change Email Address | `codigo_de_vinculo.html` | Salvar o progresso com e-mail |

No projeto hospedado, colar cada arquivo em Authentication > Emails (o Supabase só deixa editar com SMTP próprio). `supabase/config.toml` aponta para os mesmos arquivos, para o ambiente local.

SMTP: Resend (`smtp.resend.com`, porta 465, usuário `resend`, senha = chave). Usar uma **chave própria do jogo**, só de envio. A chave da Kepzen não é reaproveitada, trocada nem revogada, e o DNS de `kepzen.com` não é mexido. O plano grátis do Resend envia 100 e-mails por dia para o time inteiro.

Teste de entrega (ainda não feito): pedir o código, receber em Gmail e Outlook, conferir o spam, digitar e entrar.

## Testes

`tests/cena_conta.gd` cobre tudo acima com o servidor de mentira (`tests/apoio/servidor_falso.gd`). Para as capturas de tela:

```
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 -s tests/cena_conta.gd -- --fotos=<pasta>
```

O que depende do Supabase real (Google, e-mail, logout) precisa de um teste à parte, fora do ambiente de nuvem.
