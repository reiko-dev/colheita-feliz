-- Operação: eventos de analytics, erros do cliente, limites, permissões e as
-- consultas de análise (funil e retenção).

do $$
begin
	perform teste.novo_jogador('op_ana');
	perform teste.novo_jogador('op_bia');
	perform teste.sou('op_ana');
	perform public.entrar(teste.proto());
	perform teste.sou('op_bia');
	perform public.entrar(teste.proto());
end;
$$;

-- Eventos: aceita o lote válido e descarta só o que não presta.
do $$
declare
	v jsonb;
begin
	perform teste.sou('op_ana');
	set local role authenticated;
	v := public.registrar_eventos(jsonb_build_object(
		'sessao', 's1', 'plataforma', 'web', 'versao', '0.1.0',
		'eventos', jsonb_build_array(
			jsonb_build_object('nome', 'sessao_inicio', 'props', jsonb_build_object('carregou_ms', 1200)),
			jsonb_build_object('nome', 'Nome Inválido'),
			jsonb_build_object('nome', 'props_nao_objeto', 'props', '[1,2]'::jsonb),
			jsonb_build_object('nome', 'grande', 'props', jsonb_build_object('x', repeat('a', 5000))),
			jsonb_build_object('nome', 'janela_aberta', 'props', jsonb_build_object('janela', 'loja')))));
	perform teste.igual(v ->> 'aceitos', '2', 'eventos: aceita os válidos e descarta nome inválido, props que não é objeto e props grande');
	perform teste.igual(public.registrar_eventos('{"sessao": "", "eventos": []}') ->> 'motivo', 'lote_invalido', 'eventos: sessão vazia é recusada');
	perform teste.igual(public.registrar_eventos('{"sessao": "s1", "eventos": {}}') ->> 'motivo', 'lote_invalido', 'eventos: lista que não é lista é recusada');
end;
$$;

do $$
begin
	perform teste.igual((select count(*) from operacao.eventos where jogador_id = teste.id('op_ana'))::text, '2', 'eventos: duas linhas gravadas');
	perform teste.igual((select plataforma || '/' || versao from operacao.eventos where nome = 'sessao_inicio' and jogador_id = teste.id('op_ana')),
		'web/0.1.0', 'eventos: plataforma e versão do lote vão para cada linha');
end;
$$;

-- Limite por lote e por dia.
do $$
declare
	v_lote jsonb;
	v jsonb;
begin
	select jsonb_agg(jsonb_build_object('nome', 'clique')) into v_lote from generate_series(1, 80);
	perform teste.sou('op_bia');
	set local role authenticated;
	v := public.registrar_eventos(jsonb_build_object('sessao', 's2', 'eventos', v_lote));
	perform teste.igual(v ->> 'aceitos', '50', 'eventos: no máximo 50 por lote');
end;
$$;

do $$
declare
	v_lote jsonb;
	v jsonb;
begin
	update operacao.limites set valor = 60 where chave = 'eventos_por_dia';
	select jsonb_agg(jsonb_build_object('nome', 'clique')) into v_lote from generate_series(1, 30);
	perform teste.sou('op_bia');
	v := public.registrar_eventos(jsonb_build_object('sessao', 's2', 'eventos', v_lote));
	perform teste.igual(v ->> 'aceitos', '10', 'eventos: o que passa do limite do dia é descartado');
	v := public.registrar_eventos(jsonb_build_object('sessao', 's2', 'eventos', v_lote));
	perform teste.igual(v ->> 'aceitos', '0', 'eventos: com o dia cheio nada entra, sem erro');
	update operacao.limites set valor = 3000 where chave = 'eventos_por_dia';
end;
$$;

-- Erros do cliente.
do $$
declare
	v jsonb;
begin
	perform teste.sou('op_ana');
	set local role authenticated;
	v := public.registrar_erros(jsonb_build_object(
		'sessao', 's1', 'plataforma', 'android', 'versao', '0.1.0',
		'erros', jsonb_build_array(
			jsonb_build_object('tipo', 'script', 'mensagem', 'Invalid call', 'origem', 'res://ui/farm_hud.gd:10', 'pilha', 'x', 'vezes', 3),
			jsonb_build_object('tipo', 'inventado', 'mensagem', repeat('m', 3000), 'vezes', -5),
			jsonb_build_object('mensagem', ''))));
	perform teste.igual(v ->> 'aceitos', '2', 'erros: aceita os que têm mensagem');
end;
$$;

do $$
begin
	perform teste.igual((select vezes::text from operacao.erros_cliente where tipo = 'script'), '3', 'erros: guarda a contagem de repetidos');
	perform teste.igual((select tipo || ':' || length(mensagem) || ':' || vezes from operacao.erros_cliente where tipo <> 'script'),
		'erro:1000:1', 'erros: tipo desconhecido vira erro, mensagem cortada em 1000, contagem mínima 1');
end;
$$;

-- Quem não entrou não registra nada; anon nem executa.
do $$
begin
	perform teste.sou('');
	perform teste.igual(public.registrar_eventos('{"sessao": "x", "eventos": [{"nome": "a"}]}') ->> 'motivo', 'sem_sessao',
		'eventos: sem sessão é recusado');
	set local role anon;
	perform teste.barrado('select public.registrar_eventos(''{}'')', 'anon não registra eventos');
	perform teste.barrado('select public.registrar_erros(''{}'')', 'anon não registra erros');
end;
$$;

-- O jogador não lê nem escreve as tabelas de operação nem a análise, e não
-- chama as funções do monitor.
do $$
begin
	perform teste.sou('op_ana');
	set local role authenticated;
	perform teste.barrado('select 1 from operacao.eventos', 'jogador não lê os eventos');
	perform teste.barrado('insert into operacao.eventos (jogador_id, sessao, nome) values (auth.uid(), ''s'', ''x'')', 'jogador não escreve eventos direto');
	perform teste.barrado('select 1 from operacao.erros_cliente', 'jogador não lê os erros');
	perform teste.barrado('select 1 from analise.retencao', 'jogador não lê a análise');
	perform teste.barrado('select public.resumo_da_operacao(24)', 'jogador não chama o resumo do monitor');
	perform teste.barrado('select public.limpar_operacao_antiga()', 'jogador não chama a limpeza');
end;
$$;

-- O monitor (service_role) lê o resumo e a análise.
do $$
declare
	v jsonb;
begin
	set local role service_role;
	v := public.resumo_da_operacao(24);
	perform teste.confere((v ->> 'erros')::int >= 4, 'resumo: soma os erros com as repetições');
	perform teste.confere((v ->> 'jogadores_com_erro')::int = 1, 'resumo: conta quem teve erro');
	perform teste.confere(jsonb_array_length(v -> 'erros_mais_frequentes') >= 1, 'resumo: lista os erros mais frequentes');
	perform teste.confere((select count(*) from analise.funil_primeira_sessao) >= 1, 'service_role lê o funil');
	perform teste.confere((select count(*) from analise.erros_por_dia) >= 1, 'service_role lê os erros por dia');
end;
$$;

-- Funil e retenção saem do livro de operações.
do $$
declare
	v_ana uuid := teste.id('op_ana');
begin
	perform teste.sou('op_ana');
	perform teste.op('colocar_terra', '{"x": 0, "y": 0}');
	perform teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}');
	perform teste.confere((select primeira_terra is not null and primeiro_plantio is not null and primeira_colheita is null
		from analise.primeiros_passos where jogador_id = v_ana), 'funil: marca terra e plantio, ainda sem colheita');

	-- A op_ana entrou há 8 dias e voltou no dia seguinte e no sétimo dia.
	update public.jogadores set criado_em = date_trunc('day', now()) - interval '7 days' + interval '10 hours' where id = v_ana;
	update public.operacoes set em = date_trunc('day', now()) - interval '6 days' + interval '9 hours' where jogador_id = v_ana and tipo = 'colocar_terra';
	perform teste.igual((select d1 || '/' || d7 from analise.retencao where coorte = (date_trunc('day', now()) - interval '7 days')::date),
		'1/1', 'retenção: D1 pela operação do dia seguinte, D7 pelo plantio de hoje');
	perform teste.confere((select count(*) from analise.ativos_por_dia where dia = current_date) >= 1, 'ativos por dia conta hoje');
end;
$$;

-- Limpeza do que passou do prazo.
do $$
declare
	v jsonb;
begin
	update operacao.eventos set em = now() - interval '200 days' where nome = 'janela_aberta';
	v := public.limpar_operacao_antiga();
	perform teste.igual(v ->> 'eventos', '1', 'limpeza: apaga o evento velho');
	perform teste.igual((select count(*) from operacao.eventos where nome = 'sessao_inicio')::text, '1', 'limpeza: mantém o recente');
end;
$$;
