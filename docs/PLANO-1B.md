# Plano da Fase 1B: o jogo online

A referência é o "Prompt 1B" de `cozy-farm-prompt-por-fase-v2.md`: conta, save na nuvem, servidor autoritativo e social. Este plano diz como o banco está montado, quais funções o servidor oferece e em que ordem a fase é entregue.

## Regras do Vitor que mudam o texto do prompt

- O jogo não tem Vigor. Toda menção a Vigor no plano original não vale.
- O depósito é um celeiro que ocupa casas e sobe de nível com moedas.
- Execuções em sequência no Godot. O cliente desta fase só começa depois que a Fase 1A (PR 5) entrar no `main`.
- O repositório é público: nenhuma chave secreta no código nem no histórico.

## Como a fase está dividida

1. **Servidor** (este PR). Migrações em `supabase/migrations`, testes em `supabase/tests`, publicação da configuração e este plano. Não toca em cena nem em `core/`.
2. **Cliente Godot** (no mesmo PR, depois do PR 5 mesclado). Conta anônima, fila de operações sem rede, telas de conta, amigos, visita e presentes.

## Escolhas de arquitetura

- **Funções de banco (RPC em PL/pgSQL), não Edge Functions.** Cada operação roda numa transação só, com a fazenda travada. Não precisa de chave secreta e dá para testar no próprio banco. Edge Function fica para o que precisa falar com serviço de fora (anúncio e pagamento, na Fase 3).
- **O cliente só lê as tabelas.** Não existe política de escrita. Toda mudança passa por uma função de servidor.
- **O relógio é o do servidor.** `plantado_em` é gravado com `now()` do banco. Nada que o cliente mande como instante é usado.
- **Um caminho só para as operações.** `aplicar_operacao(id, tipo, dados)` trava a fazenda, confere o id no livro de operações e só então executa. O livro (`operacoes`) é ao mesmo tempo a garantia de idempotência e o histórico de transações.
- **As regras são as de `core/farm.gd`.** Mesmos motivos de recusa (`RECUSA_*`), mesmas fórmulas e mesmo arredondamento. O cliente continua usando `Farm` para prever o resultado na hora, e o servidor decide.

## Esquema do banco

Tudo no esquema `public`, com RLS ligada em todas as tabelas. As funções internas ficam no esquema `privado`, que a API não expõe.

| Tabela | O que guarda | Quem lê |
| --- | --- | --- |
| `config_jogo` | `data/jogo.json`, `data/culturas.json` e `data/social.json` publicados | Todo jogador que entrou |
| `jogadores` | Apelido, código de amigo, última atividade | O próprio, os amigos e quem tem pedido pendente com ele |
| `fazendas` | Moedas, Gemas, nível, XP, sementes, colheita, terrenos, depósito, totais, `revisao` | O dono e os amigos |
| `casas` | Um tile por linha: cultura, `plantado_em`, ajudas recebidas | O dono e os amigos |
| `operacoes` | Livro das operações aplicadas, com id único por jogador e o resultado | Só o dono |
| `sessoes` | Escolhas fora das regras (semente escolhida, dicas vistas) | Só o dono |
| `amizades` | Pedido ou amizade entre dois jogadores, um vínculo por par | Os dois envolvidos |
| `ajudas` | Quem regou o quê, quanto tempo tirou, o dia do limite | Quem ajudou e o dono |
| `presentes` | Presentes enviados, pendentes e recebidos | Quem enviou e quem recebeu |

Quem não entrou (papel `anon`) não lê nada e não chama nenhuma função. A conta anônima do Supabase Auth usa o papel `authenticated`, então joga normalmente.

## Funções de servidor

O cliente chama só estas, todas pelo `rpc` do Supabase:

| Função | Para quê |
| --- | --- |
| `entrar()` | Primeira chamada da sessão. Cria o jogador e a fazenda na primeira vez. Devolve o estado completo |
| `estado_da_fazenda()` | O estado atual, sem mudar nada |
| `aplicar_operacao(id, tipo, dados)` | Uma operação |
| `aplicar_operacoes(lista)` | A fila que o cliente juntou sem rede, até 100 por chamada. Devolve o resultado de cada uma e o estado no fim |
| `definir_apelido(apelido)` | Apelido único, de 3 a 16 caracteres |
| `salvar_sessao(dados)` | Escolhas do jogador fora das regras |
| `migrar_save_local(save)` | Leva o save da 1A para a conta, uma única vez |
| `pedir_amizade(codigo_ou_apelido)` | Pedido de amizade. Se o outro já tinha pedido, aceita na hora |
| `responder_amizade(id, aceitar)` | Aceitar ou recusar |
| `remover_amigo(jogador)` | Desfaz a amizade ou cancela o pedido |
| `amigos()` | Lista com nível e última atividade, mais os pedidos |
| `visitar(jogador)` | A fazenda do amigo em modo visita: só o que aparece no cenário |
| `novidades()` | Quem ajudou, presentes na caixa e pedidos de amizade |
| `marcar_ajudas_vistas()` | O dono já viu quem ajudou |

Só o servidor (papel `service_role`) chama `conceder_recompensa(jogador, id, origem, itens)`. Ela entrega moedas, Gemas, XP ou sementes com id único. Não é usada nesta fase: fica pronta para a Fase 3, quando uma Edge Function validar o anúncio recompensado e chamar esta função.

### Tipos de operação

`aplicar_operacao` aceita: `colocar_terra`, `mover_tile`, `remover_tile`, `mover_deposito`, `comprar_semente`, `plantar`, `colher`, `vender`, `vender_tudo`, `comprar_terreno`, `melhorar_deposito`, `ajudar`, `enviar_presente`, `receber_presente`.

A resposta é sempre `{"ok", "motivo", ...}`. Regras:

- **Id repetido** devolve o resultado guardado, com `"repetida": true`, e não muda nada.
- **Recusa não grava o id.** Ele continua livre, como na 1A.
- **Operação aplicada** sobe a `revisao` da fazenda. O cliente compara a revisão para saber se está em dia.

### O estado

`entrar()` e `estado_da_fazenda()` devolvem o save no formato de `SaveData` versão 1 (`versao`, `salvo_em`, `fazenda`, `sessao`), mais `agora` (relógio do servidor), `revisao` e `jogador`. `fazenda` tem as mesmas chaves de `Farm.para_dicionario()`, então `Farm.carregar` lê direto. Cada casa ganha o campo `ajudas`.

## A configuração é a mesma para cliente e servidor

O cliente lê `data/*.json`. O servidor lê `config_jogo`. `tools/publicar_config.py` liga os dois: ele gera uma migração com o conteúdo de `data/jogo.json`, `data/culturas.json` e `data/social.json`. As fases visuais das culturas (modelos e alturas) ficam de fora, porque o servidor não usa.

```sh
python3 tools/publicar_config.py             # gera a migração se data/ mudou
python3 tools/publicar_config.py --conferir  # sai com 1 se falta publicar
```

Depois de mudar qualquer número em `data/`, rode o script e faça commit da migração gerada. O CI roda `--conferir` e falha se alguém esquecer.

## Conta

- Supabase Auth com acesso anônimo no primeiro toque. Vincular e-mail ou Google usa o vínculo de identidade do próprio Auth, que mantém o mesmo id de usuário. Por isso o progresso continua, sem migração de dados.
- `jogadores.id` é o id do usuário do Auth. Apagar o usuário apaga tudo dele.
- O código de amigo tem 8 caracteres, sem I, L, O, 0 e 1.
- O apelido aceita letras (com acento), números, espaço, hífen e sublinhado. É único sem diferenciar maiúsculas.

## Migração do save local

`migrar_save_local` vale uma vez por conta e só numa fazenda que ainda não teve nenhuma operação. Chamar de novo devolve `repetida` e não muda nada.

O save local vem do aparelho, então pode ter sido editado. Por isso:

- Passa pelas limpezas de `Farm.carregar`: cultura ou terreno que não existe sai, casa fora da área sai, o depósito é recolocado se caiu em lugar inválido.
- Tem tetos em `data/social.json` (`migracao`): moedas, nível e sementes por cultura.
- Gemas não migram. A colheita guardada respeita a capacidade do depósito.
- Plantação com instante no futuro vira "plantada agora".
- Os ids de operação do save entram no livro. Reenviar uma operação antiga depois da migração não vale de novo.

A chave `migracao.ativa` desliga a migração. A ideia é desligar no lançamento público, porque a 1A nunca foi distribuída e os únicos saves locais são os de teste.

## Social

Todos os números ficam em `data/social.json`.

- **Amigos.** Pedido por código ou apelido. Limite de amigos e de pedidos pendentes.
- **Visitar.** `visitar` devolve terrenos, depósito e casas. Moedas, sementes, colheita e histórico não entram.
- **Ajudar.** O visitante rega uma planta em crescimento e tira uma fração do tempo que falta (o servidor adianta `plantado_em`). Três limites: por visitante por dia, por visitante em cada fazenda por dia, e por planta. Quem ajuda ganha XP.
- **Presentes.** Sementes, sem custo para quem envia. Um por amigo por dia. Só dá para presentear cultura que quem envia já liberou. A caixa de quem recebe tem limite de pendentes.
- **O dia** dos limites vira à meia-noite de `fuso_do_dia` (America/Sao_Paulo).
- **Ao voltar**, `novidades()` mostra quem ajudou e o que chegou.

## Critérios de aceitação: onde cada um é coberto

| # | Critério | Servidor | Cliente |
| --- | --- | --- | --- |
| 1 | Jogável em um toque, com conta anônima | `entrar()` cria tudo | Login anônimo ao abrir |
| 2 | Vincular e-mail ou Google preserva o progresso | Mesmo id de usuário | Tela de conta |
| 3 | Mesmo progresso em outro dispositivo | O estado mora no banco | `SupabaseSaveRepository` |
| 4 | Save da 1A migra sem perda e sem duplicar | `migrar_save_local`, teste 05 | Chamar no primeiro login |
| 5 | Editar o save ou adiantar o relógio não gera recompensa | Relógio do servidor, tetos na migração, testes 02 e 05 | Nada do cliente decide recompensa |
| 6 | Chamar duas vezes não duplica | Livro de operações, teste 02 | Reenviar com o mesmo id |
| 7 | Não lê nem altera dados de quem não é amigo | RLS e permissões, teste 03 | |
| 8 | Amigo, visita, ajuda e presente entre duas contas | Teste 04 | Telas e modo visita, teste com duas contas reais |
| 9 | Limites diários respeitados no servidor | Teste 04 | |
| 10 | Rede caindo não perde nem duplica | Ids e `aplicar_operacoes` | Fila local persistida |
| 11 | Critérios da 1A continuam passando | | Testes da 1A no CI |

## Testes de servidor

```sh
supabase/tests/rodar.sh
```

O script recria um banco de teste num Postgres comum, aplica as migrações na ordem e roda cada arquivo de `supabase/tests/*.sql`. `supabase/tests/apoio/supabase_falso.sql` cria o mínimo do Supabase (papéis, `auth.users`, `auth.uid()`) para os testes não dependerem do Docker. O CI roda o mesmo script em `.github/workflows/servidor.yml`.

| Arquivo | O que confere |
| --- | --- |
| `01_regras_da_fazenda.sql` | As regras dão o mesmo resultado que `core/farm.gd` |
| `02_idempotencia_e_relogio.sql` | Id repetido não duplica; o relógio do cliente não vale |
| `03_rls_e_permissoes.sql` | Quem lê o quê; o cliente não escreve; `anon` não faz nada |
| `04_social.sql` | Amigos, visita, ajuda, presentes e os limites |
| `05_migracao_do_save.sql` | Migração única, sem perda, sem duplicar e com os tetos |

## O cliente Godot

### Feito: conta anônima, save na nuvem e jogo sem rede

| Arquivo | O que faz |
| --- | --- |
| `data/servidor.json` | URL e chave pública do projeto. A chave pública pode ficar no repositório; a `service_role` nunca. Sem este arquivo o jogo roda só no aparelho |
| `services/servidor.gd` | O contrato: `chamar(funcao, parametros)` |
| `services/servidor_supabase.gd` | Supabase por HTTP. Cria a conta anônima no primeiro acesso, guarda os tokens em `user://conta.json` e renova sozinho |
| `services/sincronizador.gd` | A fila de ações gravada em disco, o envio em lotes por `aplicar_operacoes`, as novas tentativas, a diferença de relógio e a subida do save antigo |
| `core/operacoes.gd` | Os nomes das operações, como aplicar uma delas numa `Farm` e o resumo que diz se duas fazendas estão iguais |

Como funciona:

1. **O save do aparelho continua existindo**, agora como cópia local. O jogo abre na hora com ele, sem esperar a rede.
2. **Cada ação passa por `Farm` no aparelho** (a previsão) e entra na fila com o mesmo `id_op`. A fila sobe em lotes. Se a resposta se perder, o lote sobe de novo e o servidor não aplica duas vezes.
3. **Quando a fila esvazia, a cena compara** a fazenda do aparelho com a do servidor. Se são iguais, só acerta o instante de cada plantio. Se são diferentes (ação recusada, ajuda de amigo, outro aparelho), a do servidor substitui a do aparelho e a tela é refeita.
4. **O relógio do jogo é o do servidor.** A cena soma à hora do aparelho a diferença medida em cada resposta.
5. **O save de antes da conta sobe uma vez**, por `migrar_save_local`, na primeira entrada. O save do aparelho ganha a marca `online` depois de conferido com o servidor, e daí em diante não migra mais.
6. **Sem rede** o HUD mostra "Sem conexão" e quantas ações esperam. As tentativas se espaçam de 2 s até 60 s.

O jogo roda só no aparelho na demonstração, nos testes de cena, com `--sem-save` e com `--offline`.

Testes: `tests/sincronia.gd` (a fila contra um servidor de mentira) e `tests/cena_online.gd` (a cena inteira contra o mesmo servidor de mentira). O servidor de mentira fica em `tests/apoio/servidor_falso.gd` e usa as regras de `core/`. O teste contra o Supabase de verdade ainda não foi feito: precisa do acesso anônimo ligado no painel.

### Feito: apelido, amigos, presentes, visita e rega

| Arquivo | O que faz |
| --- | --- |
| `ui/janela_amigos.gd` | A janela: apelido e código do jogador, adicionar amigo, caixa de presentes, pedidos, lista de amigos com Visitar, Presentear e Remover |
| `ui/farm_hud.gd` | Botão Amigos com o número de novidades, e a faixa do modo visita com as regas que restam e o botão de voltar |
| `game/testes/teste_inicio.gd` | As chamadas ao servidor e o modo visita |

- **Tudo isto só existe com rede.** As chamadas vão direto ao servidor, sem fila. Sem rede a janela avisa e o resto do jogo segue.
- **Presentear** manda sementes da cultura escolhida no seletor (ou da primeira liberada). Receber põe as sementes na fazenda na hora.
- **Visitar** troca a tela pela fazenda do amigo. Lá não há ferramentas, loja nem depósito: o toque numa planta crescendo manda o personagem regar. O servidor decide se a rega valeu, e a planta adianta na tela com a resposta. Os recursos no alto continuam sendo os do jogador.
- **Novidades**: o botão Amigos mostra quantos presentes, pedidos e ajudas há por ver. As ajudas contam como vistas quando a janela abre.

Teste: `tests/cena_amigos.gd`, com três contas de mentira no mesmo servidor (`tests/apoio/mundo_falso.gd`).

### Falta

1. **Vincular e-mail ou Google** à conta, e entrar com eles num aparelho novo. Depende do acesso anônimo ligado e de testar contra o Supabase de verdade.
2. **Teste entre duas contas reais** no projeto do Supabase.

### O que muda para o jogador sem rede

Plantar sem rede vale a partir do momento em que a fila sobe, porque o instante do plantio é o do servidor. O cliente mostra a planta crescendo desde o toque e acerta quando sincroniza. Colher uma planta que só amadureceu no relógio do aparelho é recusado ao sincronizar.

## O que o Vitor precisa fazer no painel do Supabase

- O projeto já existe: `colheita-feliz`, em São Paulo.
- Em Authentication, ligar o acesso anônimo e o vínculo manual de identidade.
- Para o login com Google: criar as credenciais OAuth no Google Cloud e colar no provedor Google do Supabase. O segredo fica só no painel.

## Números provisórios

Todos em `data/social.json`, escolhidos pelo Claude e ainda não confirmados pelo Vitor.

| Grupo | Chave | Valor |
| --- | --- | --- |
| Apelido | tamanho | 3 a 16 caracteres |
| Amigos | máximo | 50 |
| Amigos | pedidos pendentes | 20 |
| Ajuda | fração do tempo restante | 10% |
| Ajuda | por visitante por dia | 20 |
| Ajuda | por visitante em cada fazenda por dia | 5 |
| Ajuda | por planta | 3 |
| Ajuda | XP de quem ajuda | 1 |
| Presentes | sementes por presente | 2 |
| Presentes | por amigo por dia | 1 |
| Presentes | limite da caixa | 20 pendentes |
| Migração | moedas máximas | 5000 |
| Migração | nível máximo | 10 |
| Migração | sementes máximas por cultura | 50 |

## Pontos em aberto

- **Semente presenteada de cultura ainda não liberada.** Quem recebe pode plantar, porque plantar não confere nível (igual à 1A). É um agrado social; se não for desejado, basta conferir o nível no plantio.
- **O livro de operações cresce sem limite.** Para o MVP não pesa. Depois, uma limpeza periódica pode apagar ids com mais de 30 dias.
- **Sem filtro de palavrão no apelido e sem limite de tentativas na busca por apelido.** Ficam para antes do lançamento público.
- **Sem atualização ao vivo.** O dono vê a ajuda ao voltar ou ao sincronizar. Realtime do Supabase pode entrar depois, se fizer falta.

## Conta: e-mail e Google

Desde a entrega de conta, login e salvamento, a conta tem janela própria (botão no alto da tela), com Sair, trocar de conta e a tela de saída: ver `docs/CONTA.md`. O que segue descreve as chamadas ao Supabase, que continuam as mesmas.

- Vincular e-mail: `PUT /auth/v1/user {email}` manda um código de 6 números; `POST /auth/v1/verify {type: "email_change"}` confirma. A conta e a fazenda continuam as mesmas.
- Entrar por e-mail: `POST /auth/v1/otp {create_user: false}` e `POST /auth/v1/verify {type: "email"}`. Só entra em conta que já existe.
- Vincular Google: `GET /auth/v1/user/identities/authorize?provider=google`, abre o navegador e o jogo confere `GET /auth/v1/user` até a identidade aparecer.
- Entrar com Google: PKCE. No computador o retorno é `http://127.0.0.1:53682/`; na Web, a própria página do jogo. No celular ainda não (precisa do login nativo); lá, usar o e-mail.
- Ao entrar em outra conta, o `Servidor` emite `conta_trocada`: a fila é esquecida (`Sincronizador.recomecar`), o save do aparelho não sobe e a fazenda da conta toma o lugar.

Configuração no painel do Supabase (Authentication):

- Sign In / Providers: "Allow anonymous sign-ins" e "Allow manual linking" ligados; Google ligado com o Client ID e o segredo (o segredo fica só no painel).
- URL Configuration, Redirect URLs: `http://127.0.0.1:53682/` e o endereço do jogo na Web.
- Emails, modelos "Magic Link" e "Change Email Address": o corpo precisa mostrar `{{ .Token }}`, porque o jogo pede o código e não usa o link.
- O envio de e-mail padrão do Supabase só manda para endereços da equipe e poucos por hora. Antes do lançamento, configurar SMTP próprio.

Testes: `tests/cena_conta.gd`.
