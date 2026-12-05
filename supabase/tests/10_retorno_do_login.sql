-- Retorno do login com Google no celular: a página do site guarda o código e
-- o jogo busca. As duas funções rodam sem sessão (papel anon).

do $$
declare
	r jsonb;
	v_estado text := repeat('Ab3', 16);
	v_outro text := repeat('Zx9', 16);
begin
	perform teste.sou('');
	set local role anon;

	-- Nada chegou ainda.
	r := public.buscar_retorno_do_login(v_estado);
	perform teste.igual(r::text, '{"ok": true, "chegou": false}', 'sem retorno guardado, a busca diz que não chegou');

	-- Entradas ruins.
	r := public.guardar_retorno_do_login('curto', 'abc');
	perform teste.igual(r ->> 'motivo', 'estado_invalido', 'estado curto é recusado');
	r := public.guardar_retorno_do_login(null, 'abc');
	perform teste.igual(r ->> 'motivo', 'estado_invalido', 'estado nulo é recusado');
	r := public.guardar_retorno_do_login(repeat('a', 31) || '!', 'abc');
	perform teste.igual(r ->> 'motivo', 'estado_invalido', 'estado com símbolo é recusado');
	r := public.guardar_retorno_do_login(repeat('a', 129), 'abc');
	perform teste.igual(r ->> 'motivo', 'estado_invalido', 'estado comprido demais é recusado');
	r := public.guardar_retorno_do_login(v_estado);
	perform teste.igual(r ->> 'motivo', 'retorno_invalido', 'retorno sem código e sem erro é recusado');
	r := public.guardar_retorno_do_login(v_estado, 'abc', 'access_denied');
	perform teste.igual(r ->> 'motivo', 'retorno_invalido', 'retorno com código e erro juntos é recusado');
	r := public.guardar_retorno_do_login(v_estado, repeat('a', 513));
	perform teste.igual(r ->> 'motivo', 'retorno_invalido', 'código comprido demais é recusado');
	r := public.guardar_retorno_do_login(v_estado, 'abc def');
	perform teste.igual(r ->> 'motivo', 'retorno_invalido', 'código com espaço é recusado');
	r := public.guardar_retorno_do_login(v_estado, '', 'Erro <b>');
	perform teste.igual(r ->> 'motivo', 'retorno_invalido', 'erro fora do formato é recusado');
	r := public.buscar_retorno_do_login('curto');
	perform teste.igual(r ->> 'motivo', 'estado_invalido', 'busca com estado ruim é recusada');
	r := public.buscar_retorno_do_login(v_estado);
	perform teste.igual(r ->> 'chegou', 'false', 'as recusas não guardaram nada');

	-- O caminho feliz: guarda, busca uma vez, some.
	r := public.guardar_retorno_do_login(v_estado, '3f2b8c1e-aaaa-4bbb-8ccc-1234567890ab');
	perform teste.igual(r ->> 'ok', 'true', 'a página guarda o código');
	r := public.guardar_retorno_do_login(v_estado, 'outro-codigo');
	perform teste.igual(r ->> 'ok', 'true', 'guardar de novo o mesmo estado não dá erro');
	r := public.buscar_retorno_do_login(v_outro);
	perform teste.igual(r ->> 'chegou', 'false', 'outro estado não acha o retorno');
	r := public.buscar_retorno_do_login(v_estado);
	perform teste.igual(r ->> 'codigo', '3f2b8c1e-aaaa-4bbb-8ccc-1234567890ab', 'o jogo recebe o primeiro código guardado');
	perform teste.igual(r ->> 'erro', '', 'retorno com código vem sem erro');
	r := public.buscar_retorno_do_login(v_estado);
	perform teste.igual(r ->> 'chegou', 'false', 'o retorno só é entregue uma vez');

	-- O Google recusou: o motivo chega no lugar do código.
	r := public.guardar_retorno_do_login(v_outro, '', 'access_denied');
	r := public.buscar_retorno_do_login(v_outro);
	perform teste.igual(r ->> 'erro', 'access_denied', 'o jogo recebe o motivo da recusa');
	perform teste.igual(r ->> 'codigo', '', 'retorno com erro vem sem código');

	-- O cliente não toca na tabela nem nas funções internas.
	perform teste.barrado('select 1 from privado.retornos_do_login', 'anon não lê os retornos guardados');
	perform teste.barrado('select privado.resumo_do_estado(''x'')', 'anon não chama privado.resumo_do_estado');
end;
$$;

-- Quem tem sessão (convidado esperando o Google) também busca.
do $$
declare
	r jsonb;
	v_estado text := repeat('Qw7', 16);
begin
	perform teste.novo_jogador('ret_ana');
	perform teste.sou('ret_ana');
	set local role authenticated;
	r := public.guardar_retorno_do_login(v_estado, 'codigo-da-ana');
	r := public.buscar_retorno_do_login(v_estado);
	perform teste.igual(r ->> 'codigo', 'codigo-da-ana', 'jogador com sessão busca o retorno');
	perform teste.barrado('select 1 from privado.retornos_do_login', 'authenticated não lê os retornos guardados');
end;
$$;

-- A tabela não guarda o estado, vence em 10 minutos e tem teto.
do $$
declare
	r jsonb;
	v_estado text := repeat('Lm4', 16);
	v_velho text := repeat('Vh2', 16);
begin
	perform teste.sou('');
	perform public.guardar_retorno_do_login(v_estado, 'codigo-novo');
	perform teste.confere(not exists (select 1 from privado.retornos_do_login where estado_resumo = v_estado),
		'a tabela não guarda o estado em claro');
	perform teste.confere(exists (select 1 from privado.retornos_do_login
		where estado_resumo = encode(sha256(convert_to(v_estado, 'UTF8')), 'hex')), 'a tabela guarda o resumo do estado');

	-- Vencido: a busca não entrega, e o próximo guardar limpa.
	perform public.guardar_retorno_do_login(v_velho, 'codigo-velho');
	update privado.retornos_do_login set criado_em = now() - interval '11 minutes'
	where estado_resumo = encode(sha256(convert_to(v_velho, 'UTF8')), 'hex');
	r := public.buscar_retorno_do_login(v_velho);
	perform teste.igual(r ->> 'chegou', 'false', 'retorno vencido não é entregue');
	perform public.guardar_retorno_do_login(v_velho, 'codigo-velho');
	update privado.retornos_do_login set criado_em = now() - interval '11 minutes'
	where estado_resumo = encode(sha256(convert_to(v_velho, 'UTF8')), 'hex');
	perform public.guardar_retorno_do_login(repeat('Nv5', 16), 'mais-um');
	perform teste.confere(not exists (select 1 from privado.retornos_do_login
		where estado_resumo = encode(sha256(convert_to(v_velho, 'UTF8')), 'hex')), 'guardar um retorno apaga os vencidos');

	-- Teto: com a tabela cheia, guardar é recusado até os antigos vencerem.
	insert into privado.retornos_do_login (estado_resumo, codigo)
	select encode(sha256(convert_to('enchimento' || n, 'UTF8')), 'hex'), 'x' from generate_series(1, 5000) n;
	r := public.guardar_retorno_do_login(repeat('Ch8', 16), 'nao-cabe');
	perform teste.igual(r ->> 'motivo', 'cheio', 'com a tabela no teto, guardar é recusado');
	update privado.retornos_do_login set criado_em = now() - interval '11 minutes';
	r := public.guardar_retorno_do_login(repeat('Ch8', 16), 'agora-cabe');
	perform teste.igual(r ->> 'ok', 'true', 'depois que os antigos vencem, volta a guardar');
	perform teste.igual((select count(*) from privado.retornos_do_login)::text, '1', 'os vencidos saíram da tabela');
	delete from privado.retornos_do_login;
end;
$$;
