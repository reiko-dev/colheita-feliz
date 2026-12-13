-- O cliente só lê o que é dele (e, onde faz sentido, o que é de um amigo).
-- Toda escrita passa pelas funções de servidor. Quem não entrou não faz nada.
--
-- rls_ana e rls_bia são amigas, rls_caio é um estranho e rls_davi só pediu
-- amizade para rls_ana (pedido pendente).

do $$
declare
	v_presente text;
begin
	perform teste.novo_jogador('rls_ana');
	perform teste.novo_jogador('rls_bia');
	perform teste.novo_jogador('rls_caio');
	perform teste.novo_jogador('rls_davi');
	perform teste.sou('rls_bia');
	perform public.entrar(teste.proto());
	perform teste.sou('rls_caio');
	perform public.entrar(teste.proto());
	perform teste.op('colocar_terra', '{"x": 0, "y": 0}');
	perform teste.sou('rls_davi');
	perform public.entrar(teste.proto());
	perform teste.sou('rls_ana');
	perform public.entrar(teste.proto());
	perform teste.op('colocar_terra', '{"x": 0, "y": 0}');
	perform teste.op('colocar_terra', '{"x": 4, "y": 0}');
	perform teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}');
	perform teste.op('plantar', '{"x": 4, "y": 0, "cultura": "milho"}');

	perform public.pedir_amizade((select codigo_de_amigo from public.jogadores where id = teste.id('rls_bia')));
	perform teste.sou('rls_bia');
	perform public.responder_amizade(
		(select id from public.amizades where solicitante = teste.id('rls_ana') and destinatario = teste.id('rls_bia')), true);
	perform teste.op('ajudar', jsonb_build_object('dono', teste.id('rls_ana'), 'x', 0, 'y', 0));
	perform teste.sou('rls_ana');
	v_presente := teste.op('enviar_presente', jsonb_build_object('amigo', teste.id('rls_bia'), 'cultura', 'milho')) ->> 'presente';
	perform teste.confere(v_presente is not null, 'preparo: rls_ana enviou presente para rls_bia');
	perform teste.sou('rls_davi');
	perform teste.igual(public.pedir_amizade((select codigo_de_amigo from public.jogadores where id = teste.id('rls_ana'))) ->> 'ok', 'true',
		'preparo: rls_davi pediu amizade para rls_ana');
end;
$$;

-- O estranho não vê nada da rls_ana.
do $$
declare
	v_ana text := quote_literal(teste.id('rls_ana'));
begin
	perform teste.sou('rls_caio');
	set local role authenticated;
	perform teste.igual(teste.linhas('select 1 from public.fazendas where jogador_id = ' || v_ana)::text, '0', 'estranho não vê a fazenda');
	perform teste.igual(teste.linhas('select 1 from public.casas where jogador_id = ' || v_ana)::text, '0', 'estranho não vê os tiles');
	perform teste.igual(teste.linhas('select 1 from public.operacoes where jogador_id = ' || v_ana)::text, '0', 'estranho não vê as operações');
	perform teste.igual(teste.linhas('select 1 from public.sessoes where jogador_id = ' || v_ana)::text, '0', 'estranho não vê a sessão');
	perform teste.igual(teste.linhas('select 1 from public.jogadores where id = ' || v_ana)::text, '0', 'estranho não vê o jogador');
	perform teste.igual(teste.linhas('select 1 from public.amizades where ' || v_ana || ' in (solicitante, destinatario)')::text, '0',
		'estranho não vê as amizades');
	perform teste.igual(teste.linhas('select 1 from public.ajudas where ' || v_ana || ' in (ajudante, dono)')::text, '0',
		'estranho não vê as ajudas');
	perform teste.igual(teste.linhas('select 1 from public.presentes where ' || v_ana || ' in (remetente, destinatario)')::text, '0',
		'estranho não vê os presentes');
	-- Nem dos outros: o que ele vê é só dele.
	perform teste.igual(teste.linhas('select 1 from public.fazendas')::text, '1', 'estranho só vê a própria fazenda');
	perform teste.igual(teste.linhas('select 1 from public.casas where jogador_id <> auth.uid()')::text, '0', 'estranho só vê os próprios tiles');
	perform teste.igual(teste.linhas('select 1 from public.operacoes where jogador_id <> auth.uid()')::text, '0', 'estranho só vê as próprias operações');
	perform teste.igual(teste.linhas('select 1 from public.jogadores where id <> auth.uid()')::text, '0', 'estranho não vê outros jogadores');
end;
$$;

-- A amiga vê a fazenda e os tiles, mas não as operações nem a sessão.
do $$
declare
	v_ana text := quote_literal(teste.id('rls_ana'));
begin
	perform teste.sou('rls_bia');
	set local role authenticated;
	perform teste.igual(teste.linhas('select 1 from public.fazendas where jogador_id = ' || v_ana)::text, '1', 'amiga vê a fazenda');
	perform teste.igual(teste.linhas('select 1 from public.casas where jogador_id = ' || v_ana)::text, '2', 'amiga vê os tiles');
	perform teste.igual(teste.linhas('select 1 from public.jogadores where id = ' || v_ana)::text, '1', 'amiga vê o jogador');
	perform teste.igual(teste.linhas('select 1 from public.operacoes where jogador_id = ' || v_ana)::text, '0', 'amiga não vê as operações');
	perform teste.igual(teste.linhas('select 1 from public.sessoes where jogador_id = ' || v_ana)::text, '0', 'amiga não vê a sessão');
	perform teste.igual(teste.linhas('select 1 from public.amizades where ' || v_ana || ' in (solicitante, destinatario)')::text, '1',
		'amiga vê só a amizade entre as duas, não o pedido de outra pessoa');
	perform teste.igual(teste.linhas('select 1 from public.fazendas where jogador_id = ' || quote_literal(teste.id('rls_davi')))::text, '0',
		'amiga não vê a fazenda de quem só pediu amizade para a outra');
	perform teste.igual(teste.linhas('select 1 from public.jogadores where id = ' || quote_literal(teste.id('rls_davi')))::text, '0',
		'amiga não vê o jogador que pediu amizade para a outra');
end;
$$;

-- Quem só tem pedido pendente vê o jogador, mas não a fazenda.
do $$
declare
	v_ana text := quote_literal(teste.id('rls_ana'));
begin
	perform teste.sou('rls_davi');
	set local role authenticated;
	perform teste.igual(teste.linhas('select 1 from public.jogadores where id = ' || v_ana)::text, '1', 'pedido pendente vê o jogador');
	perform teste.igual(teste.linhas('select 1 from public.fazendas where jogador_id = ' || v_ana)::text, '0', 'pedido pendente não vê a fazenda');
	perform teste.igual(teste.linhas('select 1 from public.casas where jogador_id = ' || v_ana)::text, '0', 'pedido pendente não vê os tiles');
	perform teste.igual(teste.linhas('select 1 from public.amizades where ' || v_ana || ' in (solicitante, destinatario)')::text, '1',
		'pedido pendente vê o próprio pedido');
end;
$$;

-- Cada um vê o que é seu em todas as tabelas.
do $$
declare
	v_eu text := quote_literal(teste.id('rls_ana'));
begin
	perform teste.sou('rls_ana');
	set local role authenticated;
	perform teste.igual(teste.linhas('select 1 from public.jogadores where id = ' || v_eu)::text, '1', 'vê o próprio jogador');
	perform teste.igual(teste.linhas('select 1 from public.fazendas where jogador_id = ' || v_eu)::text, '1', 'vê a própria fazenda');
	perform teste.igual(teste.linhas('select 1 from public.casas where jogador_id = ' || v_eu)::text, '2', 'vê os próprios tiles');
	perform teste.igual(teste.linhas('select 1 from public.operacoes where jogador_id = ' || v_eu)::text,
		(select count(*) from public.operacoes where jogador_id = teste.id('rls_ana'))::text, 'vê as próprias operações');
	perform teste.igual(teste.linhas('select 1 from public.sessoes where jogador_id = ' || v_eu)::text, '1', 'vê a própria sessão');
	perform teste.igual(teste.linhas('select 1 from public.amizades')::text, '2', 'vê a amizade e o pedido que recebeu');
	perform teste.igual(teste.linhas('select 1 from public.ajudas where dono = ' || v_eu)::text, '1', 'vê a ajuda que recebeu');
	perform teste.igual(teste.linhas('select 1 from public.presentes where remetente = ' || v_eu)::text, '1', 'vê o presente que enviou');
	perform teste.igual(teste.linhas('select 1 from public.config_jogo')::text, '7', 'vê a configuração do jogo');
	perform teste.igual(teste.linhas('select 1 from public.jogadores')::text, '3', 'vê a si, a amiga e quem pediu amizade');
end;
$$;

do $$
begin
	perform teste.sou('rls_bia');
	set local role authenticated;
	perform teste.igual(teste.linhas('select 1 from public.ajudas where ajudante = auth.uid()')::text, '1', 'vê a ajuda que deu');
	perform teste.igual(teste.linhas('select 1 from public.presentes where destinatario = auth.uid()')::text, '1', 'vê o presente que recebeu');
	perform teste.igual(teste.linhas('select 1 from public.sessoes where jogador_id = auth.uid()')::text, '1', 'a amiga vê a própria sessão');
	perform teste.igual(teste.linhas('select 1 from public.fazendas')::text, '2', 'a amiga vê a própria fazenda e a da amiga');
end;
$$;

-- O cliente não escreve em tabela nenhuma.
do $$
declare
	v_eu text := quote_literal(teste.id('rls_caio'));
	v_ana text := quote_literal(teste.id('rls_ana'));
begin
	perform teste.sou('rls_caio');
	set local role authenticated;

	perform teste.barrado('insert into public.fazendas (jogador_id) values (' || v_eu || ')', 'cliente não insere em fazendas');
	perform teste.barrado('update public.fazendas set moedas = 999999', 'cliente não muda as moedas');
	perform teste.barrado('update public.fazendas set gemas = 999 where jogador_id = ' || v_eu, 'cliente não muda as Gemas da própria fazenda');
	perform teste.barrado('delete from public.fazendas', 'cliente não apaga fazendas');

	perform teste.barrado('insert into public.casas (jogador_id, x, y, cultura, plantado_em) values (' || v_eu || ', 3, 3, ''milho'', now() - interval ''1 day'')',
		'cliente não insere em casas');
	perform teste.barrado('update public.casas set plantado_em = now() - interval ''1 day''', 'cliente não adianta o plantio');
	perform teste.barrado('delete from public.casas', 'cliente não apaga tiles');

	perform teste.barrado('insert into public.operacoes (jogador_id, id_op, tipo, resultado) values (' || v_eu || ', ''x'', ''x'', ''{}'')',
		'cliente não insere em operacoes');
	perform teste.barrado('update public.operacoes set resultado = ''{}''', 'cliente não muda o histórico');
	perform teste.barrado('delete from public.operacoes', 'cliente não apaga o livro de operações');

	perform teste.barrado('insert into public.amizades (solicitante, destinatario, aceita) values (' || v_eu || ', ' || v_ana || ', true)',
		'cliente não cria amizade aceita');
	perform teste.barrado('update public.amizades set aceita = true', 'cliente não aceita amizade por fora');
	perform teste.barrado('delete from public.amizades', 'cliente não apaga amizades');

	perform teste.barrado('insert into public.presentes (remetente, destinatario, cultura, quantidade, dia) values (' || v_ana || ', ' || v_eu || ', ''milho'', 99, current_date)',
		'cliente não cria presente');
	perform teste.barrado('update public.presentes set quantidade = 99', 'cliente não muda presentes');
	perform teste.barrado('delete from public.presentes', 'cliente não apaga presentes');

	perform teste.barrado('insert into public.ajudas (ajudante, dono, x, y, cultura, segundos_reduzidos, dia) values (' || v_eu || ', ' || v_ana || ', 0, 0, ''milho'', 999, current_date)',
		'cliente não cria ajuda');
	perform teste.barrado('update public.ajudas set segundos_reduzidos = 999', 'cliente não muda ajudas');
	perform teste.barrado('delete from public.ajudas', 'cliente não apaga ajudas');

	perform teste.barrado('insert into public.jogadores (id, codigo_de_amigo) values (gen_random_uuid(), ''ZZZZZZZZ'')', 'cliente não cria jogador');
	perform teste.barrado('update public.jogadores set apelido = ''hacker''', 'cliente não muda apelido por fora');
	perform teste.barrado('delete from public.jogadores', 'cliente não apaga jogadores');

	perform teste.barrado('insert into public.sessoes (jogador_id) values (gen_random_uuid())', 'cliente não cria sessão');
	perform teste.barrado('update public.sessoes set dados = ''{}''', 'cliente não muda sessão por fora');
	perform teste.barrado('delete from public.sessoes', 'cliente não apaga sessões');

	perform teste.barrado('insert into public.config_jogo (chave, dados, hash) values (''jogo'', ''{}'', ''x'')', 'cliente não cria configuração');
	perform teste.barrado('update public.config_jogo set dados = ''{}''', 'cliente não muda a configuração');
	perform teste.barrado('delete from public.config_jogo', 'cliente não apaga a configuração');

	-- Funções internas e a recompensa do servidor.
	perform teste.barrado('select public.conceder_recompensa(auth.uid(), ''trapaca'', ''x'', ''{"moedas": 999999}'')',
		'cliente não concede recompensa a si mesmo');
	perform teste.barrado('select privado.aplicar(auth.uid(), ''trapaca'', ''vender_tudo'', ''{}'')', 'cliente não chama privado.aplicar');
	perform teste.barrado('select privado.ganhar_xp(auth.uid(), 999999)', 'cliente não chama privado.ganhar_xp');
	perform teste.barrado('select privado.estado(' || v_ana || ')', 'cliente não chama privado.estado');
	perform teste.barrado('select privado.op_vender_tudo(null::public.fazendas, ''{}'')', 'cliente não chama privado.op_vender_tudo');
	perform teste.barrado('select privado.op_colher(null::public.fazendas, ''{}'')', 'cliente não chama privado.op_colher');
end;
$$;

do $$
begin
	perform teste.igual((teste.fazenda('rls_caio')).moedas::text, '40', 'as tentativas do cliente não mudaram as moedas');
	perform teste.confere(not exists (select 1 from public.operacoes where id_op = 'trapaca'), 'as tentativas do cliente não entraram no livro');
end;
$$;

-- Quem não entrou (anon) não lê nem chama nada.
do $$
declare
	v_tabela text;
	v_chamada text;
begin
	perform teste.sou('');
	set local role anon;
	foreach v_tabela in array array['config_jogo', 'jogadores', 'fazendas', 'casas', 'operacoes', 'sessoes', 'amizades', 'ajudas', 'presentes', 'contribuicoes'] loop
		perform teste.barrado('select 1 from public.' || v_tabela, 'anon não lê ' || v_tabela);
		perform teste.barrado('delete from public.' || v_tabela, 'anon não apaga ' || v_tabela);
	end loop;
	foreach v_chamada in array array[
		'public.entrar(teste.proto())',
		'public.entrar()',
		'public.estado_da_fazenda()',
		'public.aplicar_operacoes(''[]'')',
		'public.visitar(gen_random_uuid())',
		'public.estado_da_fazenda(teste.proto())',
		'public.aplicar_operacao(''x'', ''colocar_terra'', ''{"x": 0, "y": 0}'', teste.proto())',
		'public.aplicar_operacoes(''[]'', teste.proto())',
		'public.definir_apelido(''anonimo'')',
		'public.salvar_sessao(''{}'')',
		'public.migrar_save_local(''{}'', teste.proto())',
		'public.pedir_amizade(''ABCDEFGH'')',
		'public.responder_amizade(gen_random_uuid(), true)',
		'public.remover_amigo(gen_random_uuid())',
		'public.amigos()',
		'public.visitar(gen_random_uuid(), teste.proto())',
		'public.novidades()',
		'public.marcar_ajudas_vistas()',
		'public.meta_coletiva()',
		'public.conceder_recompensa(gen_random_uuid(), ''x'', ''x'', ''{}'')'
	] loop
		perform teste.barrado('select ' || v_chamada, 'anon não chama ' || split_part(v_chamada, '(', 1));
	end loop;
end;
$$;

-- O catálogo: quem pode executar o quê, e RLS ligada em todas as tabelas.
do $$
begin
	perform teste.igual((
		select coalesce(string_agg(p.proname, ',' order by p.proname), '')
		from pg_proc p join pg_namespace n on n.oid = p.pronamespace
		where n.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute')),
		'buscar_retorno_do_login,guardar_retorno_do_login',
		'anon só executa as duas funções do retorno do login com Google');
	perform teste.igual((
		select string_agg(distinct p.proname, ',' order by p.proname)
		from pg_proc p join pg_namespace n on n.oid = p.pronamespace
		where n.nspname = 'public' and has_function_privilege('authenticated', p.oid, 'execute')),
		'amigos,aplicar_operacao,aplicar_operacoes,buscar_retorno_do_login,compra_simulada,concluir_anuncio,definir_apelido,definir_moldura,definir_titulo,entrar,estado_da_fazenda,excluir_conta,gemas,guardar_retorno_do_login,'
		|| 'loja_premium,mandar_material,marcar_ajudas_vistas,marcar_resultado_da_season_visto,meta_coletiva,migrar_save_local,novidades,pedir_amizade,'
		|| 'pedir_anuncio,pedir_material,ranking,receber_premio,registrar_erros,registrar_eventos,remover_amigo,responder_amizade,roleta,salvar_sessao,season,visitar',
		'authenticated executa exatamente as 34 funções liberadas de public');
	perform teste.igual((
		select string_agg(p.proname, ',' order by p.proname)
		from pg_proc p join pg_namespace n on n.oid = p.pronamespace
		where n.nspname = 'public' and has_function_privilege('service_role', p.oid, 'execute')
			and not has_function_privilege('authenticated', p.oid, 'execute')),
		'conceder_recompensa,confirmar_anuncio,encerrar_seasons,excluir_contas_anonimas_inativas,limpar_operacao_antiga,pagamento_de_assinatura,pagamento_de_pacote,pagamento_desfeito,produto_a_venda,resumo_da_operacao',
		'só o service_role executa as funções de pagamento, de anúncio validado, de fechamento da Season, de limpeza de contas anônimas e de operação');
	perform teste.igual((
		select string_agg(p.proname, ',' order by p.proname)
		from pg_proc p join pg_namespace n on n.oid = p.pronamespace
		where n.nspname = 'privado' and has_function_privilege('authenticated', p.oid, 'execute')),
		'sao_amigos,tem_vinculo', 'authenticated só executa as duas funções de privado usadas pelas políticas');
	perform teste.igual((
		select coalesce(string_agg(p.proname, ',' order by p.proname), '')
		from pg_proc p join pg_namespace n on n.oid = p.pronamespace
		where n.nspname = 'privado' and has_function_privilege('anon', p.oid, 'execute')), '',
		'nenhuma função de privado é executável por anon');
	perform teste.confere(has_function_privilege('service_role', 'public.conceder_recompensa(uuid, text, text, jsonb)', 'execute'),
		'service_role concede recompensa');
	perform teste.igual((
		select coalesce(string_agg(c.relname, ',' order by c.relname), '')
		from pg_class c join pg_namespace n on n.oid = c.relnamespace
		where n.nspname = 'public' and c.relkind in ('r', 'p') and not c.relrowsecurity), '',
		'toda tabela de public tem RLS ligada');
	perform teste.igual((
		select count(*) from pg_class c join pg_namespace n on n.oid = c.relnamespace
		where n.nspname = 'public' and c.relkind in ('r', 'p'))::text, '20', 'public tem as 20 tabelas do jogo');
	perform teste.igual((
		select coalesce(string_agg(c.relname || ':' || priv, ',' order by c.relname, priv), '')
		from pg_class c join pg_namespace n on n.oid = c.relnamespace,
			unnest(array['INSERT', 'UPDATE', 'DELETE', 'TRUNCATE']) as priv
		where n.nspname = 'public' and c.relkind in ('r', 'p')
			and (has_table_privilege('authenticated', c.oid, priv) or has_table_privilege('anon', c.oid, priv))), '',
		'nenhuma tabela de public aceita escrita do cliente');
end;
$$;

-- As funções não servem para mexer na fazenda de outra pessoa.
do $$
declare
	v_caio public.fazendas;
	v_casas_caio int;
	r jsonb;
begin
	v_caio := teste.fazenda('rls_caio');
	v_casas_caio := (select count(*) from public.casas where jogador_id = teste.id('rls_caio'));
	perform teste.sou('rls_ana');
	set local role authenticated;
	perform teste.igual(public.visitar(teste.id('rls_caio'), teste.proto()) ->> 'motivo', 'nao_sao_amigos', 'não visita a fazenda de um estranho');
	perform teste.igual(public.visitar(teste.id('rls_davi'), teste.proto()) ->> 'motivo', 'nao_sao_amigos', 'não visita a fazenda de quem só pediu amizade');

	perform teste.passar_tempo('rls_ana', 15);
	perform teste.op('colher', jsonb_build_object('x', 4, 'y', 0, 'jogador_id', teste.id('rls_caio'), 'dono', teste.id('rls_caio')));
	r := teste.op('vender_tudo', jsonb_build_object('jogador_id', teste.id('rls_caio')));
	perform teste.igual(r ->> 'ok', 'true', 'rls_ana vende');
	r := teste.op('colocar_terra', jsonb_build_object('x', 12, 'y', 12, 'jogador_id', teste.id('rls_caio'), 'dono', teste.id('rls_caio')));
	perform teste.igual(r ->> 'ok', 'true', 'rls_ana coloca terra');
	reset role;
	perform teste.igual(to_jsonb(teste.fazenda('rls_caio'))::text, to_jsonb(v_caio)::text,
		'as operações de rls_ana não mexem na fazenda do estranho');
	perform teste.confere(exists (select 1 from public.casas where jogador_id = teste.id('rls_ana') and x = 12 and y = 12),
		'o tile vai para a fazenda de quem chamou');
	perform teste.igual((select count(*) from public.casas where jogador_id = teste.id('rls_caio'))::text, v_casas_caio::text,
		'os tiles do estranho não mudam');
	set local role authenticated;
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', teste.id('rls_caio'), 'x', 0, 'y', 0)) ->> 'motivo', 'nao_sao_amigos',
		'não ajuda na fazenda de um estranho');
	perform teste.igual(teste.op('enviar_presente', jsonb_build_object('amigo', teste.id('rls_caio'), 'cultura', 'milho')) ->> 'motivo',
		'nao_sao_amigos', 'não manda presente para um estranho');
	perform teste.igual(teste.op('receber_presente', jsonb_build_object('presente',
		(select id from public.presentes where destinatario = teste.id('rls_bia') limit 1))) ->> 'motivo',
		'presente_desconhecido', 'não recebe o presente de outra pessoa');
	perform teste.igual(public.responder_amizade(
		(select id from public.amizades where solicitante = teste.id('rls_ana') and destinatario = teste.id('rls_bia')), false) ->> 'motivo',
		'pedido_desconhecido', 'não responde pedido que não recebeu');
end;
$$;
