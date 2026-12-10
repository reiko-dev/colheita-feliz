-- Exclusão de conta: pelo próprio jogador (jogo ou web) e das contas anônimas
-- inativas (só o servidor).
--
-- exc_ana pede a exclusão; exc_bia é amiga dela e recebeu um presente;
-- exc_caio é anônimo e some por inatividade; exc_davi é anônimo e ativo.

do $$
declare
	v_nome text;
	r jsonb;
	v_ana uuid;
	v_bia uuid;
	v_codigo_bia text;
begin
	foreach v_nome in array array['exc_ana', 'exc_bia', 'exc_caio', 'exc_davi'] loop
		perform teste.novo_jogador(v_nome);
		perform teste.sou(v_nome);
		perform public.entrar(teste.proto());
	end loop;
	v_ana := teste.id('exc_ana');
	v_bia := teste.id('exc_bia');
	update auth.users set is_anonymous = false, email = 'ana@exemplo.com' where id = v_ana;

	-- Amizade e um pouco de jogo, para ter o que apagar.
	v_codigo_bia := (select codigo_de_amigo from public.jogadores where id = v_bia);
	perform teste.sou('exc_ana');
	r := public.pedir_amizade(v_codigo_bia);
	perform teste.sou('exc_bia');
	perform public.responder_amizade((r ->> 'amizade')::uuid, true);
	perform teste.sou('exc_ana');
	perform teste.op('colocar_terra', '{"x": 0, "y": 0}');

	-- Sem confirmação, nada acontece.
	r := public.excluir_conta('excluir');
	perform teste.igual(r ->> 'motivo', 'confirmacao_invalida', 'exclusão sem a palavra exata é recusada');
	r := public.excluir_conta(null);
	perform teste.igual(r ->> 'motivo', 'confirmacao_invalida', 'exclusão sem confirmação é recusada');
	perform teste.confere(exists (select 1 from auth.users where id = v_ana), 'a recusa não apaga a conta');

	-- Sem sessão, também não.
	perform teste.sou('');
	r := public.excluir_conta('EXCLUIR');
	perform teste.igual(r ->> 'motivo', 'sem_sessao', 'exclusão sem sessão é recusada');

	-- A exclusão de verdade.
	perform teste.sou('exc_ana');
	r := public.excluir_conta('EXCLUIR', 'web');
	perform teste.igual(r ->> 'ok', 'true', 'o jogador exclui a própria conta');
	perform teste.confere(not exists (select 1 from auth.users where id = v_ana), 'o usuário some do auth');
	perform teste.confere(not exists (select 1 from public.jogadores where id = v_ana), 'o jogador some');
	perform teste.confere(not exists (select 1 from public.fazendas where jogador_id = v_ana), 'a fazenda some');
	perform teste.confere(not exists (select 1 from public.casas where jogador_id = v_ana), 'os tiles somem');
	perform teste.confere(not exists (select 1 from public.operacoes where jogador_id = v_ana), 'o histórico de operações some');
	perform teste.confere(not exists (select 1 from public.sessoes where jogador_id = v_ana), 'a sessão some');
	perform teste.confere(not exists (select 1 from public.amizades where v_ana in (solicitante, destinatario)), 'as amizades somem');
	perform teste.confere(exists (select 1 from public.fazendas where jogador_id = v_bia), 'a amiga continua com a fazenda dela');
	perform teste.igual((select origem || '/' || anonima::text from privado.exclusoes_de_conta order by id desc limit 1),
		'web/false', 'fica só o registro da exclusão, sem id');
	perform teste.confere(not exists (
		select 1 from information_schema.columns
		where table_schema = 'privado' and table_name = 'exclusoes_de_conta' and data_type = 'uuid'
	), 'o registro da exclusão não guarda o id do jogador');

	-- Uma segunda chamada com o mesmo token não acha mais a conta.
	r := public.excluir_conta('EXCLUIR');
	perform teste.igual(r ->> 'motivo', 'conta_nao_encontrada', 'excluir de novo não acha a conta');

	-- Origem desconhecida vira "jogo".
	perform teste.sou('exc_davi');
	perform teste.novo_jogador('exc_eli');
	perform teste.sou('exc_eli');
	r := public.excluir_conta('EXCLUIR', 'qualquer');
	perform teste.igual((select origem || '/' || anonima::text from privado.exclusoes_de_conta order by id desc limit 1),
		'jogo/true', 'conta anônima sem fazenda também sai, com origem jogo');
end;
$$;

-- Contas anônimas inativas
do $$
declare
	v_caio uuid := teste.id('exc_caio');
	v_davi uuid := teste.id('exc_davi');
	v_bia uuid := teste.id('exc_bia');
	v_apagadas int;
begin
	update public.jogadores set ultima_atividade = now() - interval '400 days' where id in (v_caio, v_bia);
	update auth.users set is_anonymous = false where id = v_bia;

	begin
		perform public.excluir_contas_anonimas_inativas(10);
		perform teste.confere(false, 'prazo de 10 dias é recusado (passou)');
	exception when others then
		perform teste.confere(sqlerrm = 'prazo_curto_demais', 'prazo de 10 dias é recusado');
	end;

	v_apagadas := public.excluir_contas_anonimas_inativas(365);
	perform teste.igual(v_apagadas::text, '1', 'apaga só a conta anônima inativa');
	perform teste.confere(not exists (select 1 from auth.users where id = v_caio), 'a anônima inativa some');
	perform teste.confere(exists (select 1 from auth.users where id = v_davi), 'a anônima ativa fica');
	perform teste.confere(exists (select 1 from auth.users where id = v_bia), 'a conta com e-mail inativa fica');
	perform teste.igual((select origem from privado.exclusoes_de_conta order by id desc limit 1),
		'inatividade', 'a limpeza fica registrada');
end;
$$;

-- Permissões
set role anon;
select teste.barrado($$select public.excluir_conta('EXCLUIR')$$, 'anon não chama excluir_conta');
select teste.barrado($$select public.excluir_contas_anonimas_inativas(365)$$, 'anon não chama a limpeza');
reset role;
set role authenticated;
select teste.barrado($$select public.excluir_contas_anonimas_inativas(365)$$, 'o jogador não chama a limpeza');
select teste.barrado($$select * from privado.exclusoes_de_conta$$, 'o jogador não lê o registro de exclusões');
reset role;

-- Assinatura que renova trava a exclusão (só quando a tabela da Fase 3 existe).
do $$
declare
	v_id uuid;
	r jsonb;
begin
	if to_regclass('public.direitos') is null then
		return;
	end if;
	v_id := teste.novo_jogador('exc_fabi');
	perform teste.sou('exc_fabi');
	perform public.entrar(teste.proto());
	execute 'insert into public.direitos (jogador_id, tipo, produto, canal, referencia, estado)
		values ($1, ''assinatura'', ''ouro'', ''stripe'', ''sub_teste_exclusao'', ''ativo'')' using v_id;
	r := public.excluir_conta('EXCLUIR');
	perform teste.igual(r ->> 'motivo', 'assinatura_ativa', 'assinatura que renova trava a exclusão');
	perform teste.igual(public.excluir_contas_anonimas_inativas(30)::text, '0', 'a limpeza também poupa quem assina');
	execute 'update public.direitos set estado = ''cancelado'' where jogador_id = $1' using v_id;
	r := public.excluir_conta('EXCLUIR');
	perform teste.igual(r ->> 'ok', 'true', 'com a assinatura cancelada a exclusão passa');
end;
$$;
