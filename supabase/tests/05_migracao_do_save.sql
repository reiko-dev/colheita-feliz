-- Migração do save local da Fase 1A para a conta: vale uma vez, numa fazenda
-- sem operações, e o save editado não ganha nada além dos tetos de
-- data/social.json ("migracao").

-- Save normal: nada se perde.
do $$
declare
	v_agora double precision := extract(epoch from now());
	v_save jsonb;
	r jsonb;
	e jsonb;
	f public.fazendas;
	v_antes text;
begin
	perform teste.novo_jogador('mig_ana');
	perform teste.sou('mig_ana');
	perform public.entrar(teste.proto());
	v_save := jsonb_build_object(
		'versao', 2,
		'salvo_em', 123,
		'fazenda', jsonb_build_object(
			'moedas', 321, 'gemas', 7, 'nivel', 3, 'xp', 10,
			'sementes', jsonb_build_object('milho', 5, 'alface', 2),
			'colheita', jsonb_build_object('milho', 12, 'cenoura', 3),
			'tiles_colocados', 6,
			'terrenos', jsonb_build_array('inicial', 'leste'),
			'deposito', jsonb_build_object('nivel', 2, 'x', 0, 'y', 16),
			'casas', jsonb_build_array(
				jsonb_build_object('x', 0, 'y', 0, 'cultura', 'milho', 'plantado_em', v_agora - 100),
				jsonb_build_object('x', 4, 'y', 0, 'cultura', '', 'plantado_em', 0),
				jsonb_build_object('x', 28, 'y', 8, 'cultura', 'alface', 'plantado_em', v_agora - 5)),
			'historico', jsonb_build_array(
				jsonb_build_object('id', 'local-1', 'tipo', 'tile', 'em', 1000),
				jsonb_build_object('id', 'local-2', 'tipo', 'plantio', 'cultura', 'milho', 'quantidade', 1, 'em', 1001)),
			'estatisticas', jsonb_build_object('colheitas', 4, 'unidades_colhidas', 36, 'moedas_ganhas', 50),
			'operacoes', jsonb_build_array('local-1', 'local-2', 'local-3')),
		'sessao', jsonb_build_object('semente_escolhida', 'alface', 'dicas_vistas', jsonb_build_array('plantar')));

	r := public.migrar_save_local(v_save, teste.proto());
	perform teste.igual(r ->> 'ok', 'true', 'o save normal migra');
	f := teste.fazenda('mig_ana');
	perform teste.igual(f.moedas::text, '321', 'as moedas migram');
	perform teste.igual(f.nivel::text || '/' || f.xp::text, '3/10', 'o nível e o XP migram');
	perform teste.igual(f.gemas::text, '0', 'as Gemas não vêm do save');
	perform teste.igual(f.sementes::text, '{"milho": 5, "alface": 2}', 'as sementes migram');
	perform teste.igual(f.colheita::text, '{"milho": 12, "cenoura": 3}', 'a colheita guardada migra');
	perform teste.igual(array_to_string(f.terrenos, ','), 'inicial,leste', 'os terrenos migram');
	perform teste.igual(f.deposito_nivel::text || '@' || f.deposito_x::text || ',' || f.deposito_y::text, '2@0,16',
		'o nível e o lugar do depósito migram');
	perform teste.igual(f.tiles_colocados::text, '6', 'o total de tiles colocados migra');
	perform teste.igual(f.estatisticas::text, '{"colheitas": 4, "moedas_ganhas": 50, "unidades_colhidas": 36}', 'as estatísticas migram');
	perform teste.confere(f.save_local_migrado, 'a fazenda fica marcada como migrada');
	perform teste.igual((select string_agg(x || ',' || y || ':' || coalesce(cultura, '-'), ' ' order by y, x) from public.casas
		where jogador_id = teste.id('mig_ana')), '0,0:milho 4,0:- 28,8:alface', 'os tiles plantados e vazios migram');
	perform teste.confere(abs((select extract(epoch from plantado_em) from public.casas
		where jogador_id = teste.id('mig_ana') and x = 0 and y = 0)::double precision - (v_agora - 100)) < 0.001, 'o instante do plantio migra');
	perform teste.igual((select dados from public.sessoes where jogador_id = teste.id('mig_ana'))::text, (v_save -> 'sessao')::text,
		'a sessão migra');

	e := public.estado_da_fazenda(teste.proto());
	perform teste.igual((r -> 'estado')::text, e::text, 'a migração devolve o estado atual');
	perform teste.igual(r #>> '{estado,jogador,save_local_migrado}', 'true', 'o estado diz que o save foi migrado');
	perform teste.igual(r #>> '{estado,fazenda,moedas}', '321', 'o estado devolvido traz as moedas migradas');
	perform teste.igual((select string_agg((h ->> 'id') || ':' || (h ->> 'tipo'), ',' order by o)
		from jsonb_array_elements(e #> '{fazenda,historico}') with ordinality as t(h, o)), 'local-1:tile,local-2:plantio',
		'o histórico migrado aparece com o tipo original');
	perform teste.igual(e #>> '{fazenda,historico,1,cultura}', 'milho', 'o histórico migrado guarda os campos da transação');

	-- Ids do save ficam gastos.
	v_antes := teste.foto();
	r := public.aplicar_operacao('local-3', 'colocar_terra', '{"x": 8, "y": 8}', teste.proto());
	perform teste.igual(r ->> 'repetida', 'true', 'operação local reenviada (id de "operacoes") volta como repetida');
	r := public.aplicar_operacao('local-2', 'plantar', '{"x": 4, "y": 0, "cultura": "milho"}', teste.proto());
	perform teste.igual(r ->> 'repetida', 'true', 'operação local reenviada (id do histórico) volta como repetida');
	perform teste.igual(teste.foto(), v_antes, 'as operações locais reenviadas não mudam nada');

	-- Uma segunda migração não muda nada.
	r := public.migrar_save_local(v_save, teste.proto());
	perform teste.igual(r ->> 'ok', 'true', 'migrar de novo o mesmo save é aceito');
	perform teste.igual(r ->> 'repetida', 'true', 'migrar de novo o mesmo save volta como repetida');
	r := public.migrar_save_local(jsonb_set(jsonb_set(v_save, '{fazenda,moedas}', '4999'), '{fazenda,operacoes}', '["outro-1"]'), teste.proto());
	perform teste.igual(r ->> 'repetida', 'true', 'migrar outro save depois volta como repetida');
	perform teste.igual(teste.foto(), v_antes, 'a segunda migração não muda nem duplica nada');

	-- Depois da migração a fazenda segue com as regras do servidor.
	perform teste.igual(teste.op('colher', '{"x": 0, "y": 0}') ->> 'ok', 'true', 'a planta migrada que já estava madura é colhida');
	perform teste.igual(teste.op('colher', '{"x": 28, "y": 8}') ->> 'motivo', 'ainda_crescendo', 'a planta migrada ainda verde continua crescendo');
end;
$$;

-- Fazenda já em uso, e saves inválidos.
do $$
declare
	v_valido jsonb := '{"versao": 1, "fazenda": {"moedas": 100}}';
	v_antes text;
	v_ruim jsonb;
begin
	perform teste.novo_jogador('mig_bia');
	perform teste.sou('mig_bia');
	perform public.entrar(teste.proto());
	perform teste.op('colocar_terra', '{"x": 0, "y": 0}');
	v_antes := teste.foto();
	perform teste.igual(public.migrar_save_local(v_valido, teste.proto()) ->> 'motivo', 'fazenda_em_uso', 'fazenda que já aplicou operação não migra');
	perform teste.igual(teste.foto(), v_antes, 'a recusa por fazenda em uso não muda nada');

	perform teste.novo_jogador('mig_caio');
	perform teste.sou('mig_caio');
	perform public.entrar(teste.proto());
	v_antes := teste.foto();
	foreach v_ruim in array array[
		'"texto"'::jsonb, '[1, 2]'::jsonb, '{"versao": 1}'::jsonb, '{"versao": 1, "fazenda": [1]}'::jsonb,
		'{"versao": 3, "fazenda": {"moedas": 100}}'::jsonb, '{"fazenda": {"moedas": 100}}'::jsonb
	] loop
		perform teste.igual(public.migrar_save_local(v_ruim, teste.proto()) ->> 'motivo', 'save_invalido', 'save inválido é recusado: ' || v_ruim::text);
	end loop;
	perform teste.igual(public.migrar_save_local(null, teste.proto()) ->> 'motivo', 'save_invalido', 'save nulo é recusado');
	perform teste.igual(teste.foto(), v_antes, 'os saves inválidos não mudam nada');
	perform teste.confere(not (teste.fazenda('mig_caio')).save_local_migrado, 'depois dos saves inválidos a fazenda não está migrada');
	perform teste.igual(public.migrar_save_local(v_valido, teste.proto()) ->> 'ok', 'true', 'depois dos saves inválidos um save bom ainda migra');
	perform teste.igual((teste.fazenda('mig_caio')).moedas::text, '100', 'o save bom entrou');
end;
$$;

-- Save editado: tetos e limpezas.
do $$
declare
	v_agora double precision := extract(epoch from now());
	r jsonb;
	f public.fazendas;
begin
	perform teste.novo_jogador('mig_davi');
	perform teste.sou('mig_davi');
	perform public.entrar(teste.proto());
	r := public.migrar_save_local(jsonb_build_object(
		'versao', 2,
		'fazenda', jsonb_build_object(
			'moedas', 999999999, 'gemas', 500, 'nivel', 99, 'xp', 999999,
			'sementes', jsonb_build_object('milho', 100000, 'alface', -3, 'jabuticaba', 10),
			'colheita', jsonb_build_object('milho', 500, 'alface', 40, 'uva', 5),
			'tiles_colocados', 0,
			'terrenos', jsonb_build_array('marte', 'inicial'),
			'deposito', jsonb_build_object('nivel', 1, 'x', 0, 'y', 0),
			'casas', jsonb_build_array(
				jsonb_build_object('x', 0, 'y', 0, 'cultura', 'milho', 'plantado_em', v_agora + 100000),
				jsonb_build_object('x', 0, 'y', 0, 'cultura', '', 'plantado_em', 0),
				jsonb_build_object('x', 4, 'y', 4, 'cultura', 'jabuticaba', 'plantado_em', 0),
				jsonb_build_object('x', 28, 'y', 0, 'cultura', '', 'plantado_em', 0),
				jsonb_build_object('x', 80, 'y', 80, 'cultura', 'milho', 'plantado_em', 0),
				jsonb_build_object('x', -4, 'y', 0, 'cultura', 'milho', 'plantado_em', 0),
				jsonb_build_object('x', 2.5, 'y', 0, 'cultura', '', 'plantado_em', 0),
				'"nao e tile"'::jsonb))), teste.proto());
	perform teste.igual(r ->> 'ok', 'true', 'o save editado migra');
	f := teste.fazenda('mig_davi');
	perform teste.igual(f.moedas::text, '5000', 'as moedas ficam no teto da migração');
	perform teste.igual(f.nivel::text, '10', 'o nível fica no teto da migração');
	perform teste.igual(f.xp::text, (privado.xp_para_subir(10) - 1)::text, 'o XP não passa do que cabe no nível');
	perform teste.igual(f.gemas::text, '0', 'as Gemas do save editado não entram');
	perform teste.igual(f.sementes::text, '{"milho": 50}', 'sementes no teto, sem negativas e sem cultura desconhecida');
	perform teste.igual(privado.total(f.colheita)::text, '60', 'a colheita é cortada na capacidade do depósito');
	perform teste.confere(not (f.colheita ? 'uva'), 'colheita de cultura desconhecida não entra');
	perform teste.igual(array_to_string(f.terrenos, ','), 'inicial', 'terreno desconhecido não entra');
	perform teste.igual((select string_agg(x || ',' || y || ':' || coalesce(cultura, '-'), ' ' order by y, x) from public.casas
		where jogador_id = teste.id('mig_davi')), '0,0:milho 4,4:-',
		'tiles fora da área, repetidos e inválidos não entram; cultura desconhecida vira terra vazia');
	perform teste.igual(f.tiles_colocados::text, '2', 'tile repetido conta uma vez');
	perform teste.igual((select plantado_em from public.casas where jogador_id = teste.id('mig_davi') and x = 0 and y = 0)::text,
		now()::text, 'plantio no futuro vira "agora"');
	perform teste.igual(f.deposito_x::text || ',' || f.deposito_y::text, '16,0', 'o depósito em cima de tile muda de lugar');
	perform teste.confere(privado.deposito_cabe_em(f.jogador_id, f.terrenos, f.deposito_x, f.deposito_y) = '',
		'o depósito fica num lugar livre');

	r := teste.op('colher', '{"x": 0, "y": 0}');
	perform teste.igual(r ->> 'motivo', 'ainda_crescendo', 'a planta do futuro não é colhida na hora');
	perform teste.igual((r ->> 'falta')::numeric::text, '15', 'a planta do futuro precisa do tempo inteiro');
	perform teste.passar_tempo('mig_davi', 14);
	perform teste.igual(teste.op('colher', '{"x": 0, "y": 0}') ->> 'motivo', 'ainda_crescendo', 'com 14 s ainda não colhe');
	perform teste.passar_tempo('mig_davi', 1);
	perform teste.igual(teste.op('colher', '{"x": 0, "y": 0}') ->> 'motivo', 'deposito_cheio',
		'com o tempo inteiro a planta amadurece (e o depósito cheio do save segura a colheita)');
end;
$$;

-- Números negativos e depósito fora da área.
do $$
declare
	r jsonb;
	f public.fazendas;
begin
	perform teste.novo_jogador('mig_eva');
	perform teste.sou('mig_eva');
	perform public.entrar(teste.proto());
	r := public.migrar_save_local(jsonb_build_object(
		'versao', 2,
		'fazenda', jsonb_build_object(
			'moedas', -50, 'gemas', -5, 'nivel', -3, 'xp', -7, 'tiles_colocados', -10,
			'sementes', jsonb_build_object('milho', -1),
			'colheita', jsonb_build_object('milho', -9),
			'estatisticas', jsonb_build_object('colheitas', -4, 'moedas_ganhas', 10),
			'deposito', jsonb_build_object('nivel', -2, 'x', 20, 'y', 20),
			'casas', jsonb_build_array(
				jsonb_build_object('x', 16, 'y', 0, 'cultura', 'milho', 'plantado_em', -100),
				jsonb_build_object('x', 20, 'y', 4, 'cultura', ''))),
		'sessao', '[1]'::jsonb), teste.proto());
	perform teste.igual(r ->> 'ok', 'true', 'o save com números negativos migra');
	f := teste.fazenda('mig_eva');
	perform teste.igual(f.moedas::text || '/' || f.gemas::text || '/' || f.xp::text, '0/0/0', 'moedas, Gemas e XP negativos viram 0');
	perform teste.igual(f.nivel::text, '1', 'nível negativo vira 1');
	perform teste.igual(f.deposito_nivel::text, '1', 'nível do depósito negativo vira 1');
	perform teste.igual(f.tiles_colocados::text, '2', 'tiles colocados negativos viram o número de tiles');
	perform teste.igual(f.sementes::text || '/' || f.colheita::text, '{}/{}', 'sementes e colheita negativas não entram');
	perform teste.igual(f.estatisticas::text, '{"moedas_ganhas": 10}', 'estatística negativa não entra');
	perform teste.igual((select extract(epoch from plantado_em) from public.casas
		where jogador_id = teste.id('mig_eva') and x = 16 and y = 0)::int::text, '0', 'plantio com instante negativo vira 0');
	perform teste.igual(f.deposito_x::text || ',' || f.deposito_y::text, '0,0',
		'o depósito fora da área vai para o primeiro lugar livre (o canto inicial tem tiles)');
	perform teste.confere(privado.deposito_cabe_em(f.jogador_id, f.terrenos, f.deposito_x, f.deposito_y) = '',
		'o depósito realocado cabe inteiro sem tile embaixo');
	perform teste.igual((select dados from public.sessoes where jogador_id = teste.id('mig_eva'))::text, '{}',
		'sessão que não é objeto não entra');
end;
$$;

-- Migração desligada na configuração.
do $$
declare
	v_social jsonb := (select dados from public.config_jogo where chave = 'social');
begin
	perform teste.novo_jogador('mig_fred');
	perform teste.sou('mig_fred');
	perform public.entrar(teste.proto());
	update public.config_jogo set dados = jsonb_set(dados, '{migracao,ativa}', 'false') where chave = 'social';
	perform teste.igual(public.migrar_save_local('{"versao": 1, "fazenda": {"moedas": 100}}', teste.proto()) ->> 'motivo', 'migracao_desligada',
		'com a migração desligada o save não migra');
	perform teste.confere(not (teste.fazenda('mig_fred')).save_local_migrado, 'a migração desligada não marca a fazenda');
	update public.config_jogo set dados = v_social where chave = 'social';
	perform teste.igual(public.migrar_save_local('{"versao": 1, "fazenda": {"moedas": 100}}', teste.proto()) ->> 'ok', 'true',
		'religada a migração, o save migra');
	perform teste.igual((teste.fazenda('mig_fred')).moedas::text, '100', 'o save migrou depois de religar');
end;
$$;

do $$
begin
	perform teste.igual((select dados #>> '{migracao,ativa}' from public.config_jogo where chave = 'social'), 'true',
		'a configuração da migração foi restaurada');
end;
$$;
