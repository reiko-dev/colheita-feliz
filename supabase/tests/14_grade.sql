-- Grade fina de 0,5 m: versão do jogo, casos de posicionamento iguais aos do
-- jogo (tests/casos/posicionamento.json) e conversão da grade 1.

-- O arquivo de casos é lido pelo psql, do lado de quem roda os testes.
\set casos `cat tests/casos/posicionamento.json`

-- ---------------------------------------------------------------------------
-- Versão do jogo
-- ---------------------------------------------------------------------------

create function pg_temp.erro_de(p_sql text) returns text
language plpgsql
as $$
begin
	execute p_sql;
	return '';
exception when others then
	return sqlerrm;
end;
$$;

do $$
declare
	r jsonb;
begin
	perform teste.novo_jogador('grade_ana');
	perform teste.sou('grade_ana');

	-- O jogo de antes da grade fina recebe ERRO (não recusa): o aparelho
	-- guarda a fila e tenta de novo depois de recarregar.
	perform teste.igual(pg_temp.erro_de('select public.entrar()'), 'cliente_desatualizado', 'entrar() antigo dá erro de versão');
	perform teste.igual(pg_temp.erro_de('select public.estado_da_fazenda()'), 'cliente_desatualizado', 'estado_da_fazenda() antigo dá erro de versão');
	perform teste.igual(pg_temp.erro_de('select public.aplicar_operacoes(''[]'')'), 'cliente_desatualizado', 'aplicar_operacoes antigo dá erro de versão');
	perform teste.igual(pg_temp.erro_de('select public.aplicar_operacao(''a'', ''colocar_terra'', ''{"x": 0, "y": 0}'')'), 'cliente_desatualizado', 'aplicar_operacao antigo dá erro de versão');
	perform teste.igual(pg_temp.erro_de('select public.migrar_save_local(''{}'')'), 'cliente_desatualizado', 'migrar_save_local antigo dá erro de versão');
	perform teste.igual(pg_temp.erro_de('select public.visitar(gen_random_uuid())'), 'cliente_desatualizado', 'visitar antigo dá erro de versão');
	perform teste.igual(pg_temp.erro_de('select public.entrar(''{"grade": 1}'')'), 'cliente_desatualizado', 'protocolo da grade 1 dá erro de versão');
	perform teste.igual(pg_temp.erro_de('select public.entrar(''[]'')'), 'cliente_desatualizado', 'protocolo que não é objeto dá erro de versão');
	perform teste.igual(pg_temp.erro_de('select public.entrar(null)'), 'cliente_desatualizado', 'protocolo nulo dá erro de versão');
	perform teste.igual(pg_temp.erro_de('select public.entrar(''{"grade": 2}'')'), '', 'protocolo da grade 2 entra');

	-- O build mínimo barra o jogo velho; o build 0 (editor) sempre passa.
	update public.config_jogo set dados = jsonb_set(dados, '{cliente,build_minimo}', '500') where chave = 'jogo';
	perform teste.igual(pg_temp.erro_de('select public.entrar(''{"grade": 2, "build": 499}'')'), 'cliente_desatualizado', 'build abaixo do mínimo dá erro de versão');
	perform teste.igual(pg_temp.erro_de('select public.entrar(''{"grade": 2, "build": 500}'')'), '', 'build no mínimo entra');
	perform teste.igual(pg_temp.erro_de('select public.entrar(''{"grade": 2, "build": 0}'')'), '', 'build 0 (editor) entra');
	update public.config_jogo set dados = jsonb_set(dados, '{cliente,build_minimo}', '0') where chave = 'jogo';

	r := public.estado_da_fazenda(teste.proto());
	perform teste.igual(r ->> 'grade', '2', 'o estado diz a grade');
	perform teste.igual(r ->> 'versao', '2', 'o estado tem a versão do save da grade fina');
	perform teste.igual(r #>> '{fazenda,deposito,x}', '16', 'o depósito nasce no canto inicial em unidades');

	-- Operação sem "grade" vale a do protocolo; a da grade 1 é convertida ×4.
	r := public.aplicar_operacoes(jsonb_build_array(
		jsonb_build_object('id', 'g-1', 'tipo', 'colocar_terra', 'dados', jsonb_build_object('x', 1, 'y', 0)),
		jsonb_build_object('id', 'g-2', 'tipo', 'colocar_terra', 'grade', 1, 'dados', jsonb_build_object('x', 2, 'y', 2)),
		jsonb_build_object('id', 'g-3', 'tipo', 'colocar_terra', 'grade', 3, 'dados', jsonb_build_object('x', 12, 'y', 0))
	), teste.proto());
	perform teste.igual(r #>> '{resultados,0,ok}', 'true', 'operação sem grade usa unidades');
	perform teste.confere(exists (select 1 from public.casas where jogador_id = teste.id('grade_ana') and x = 1 and y = 0), 'canteiro solto gravado em unidades');
	perform teste.igual(r #>> '{resultados,1,ok}', 'true', 'operação da grade 1 é aceita');
	perform teste.confere(exists (select 1 from public.casas where jogador_id = teste.id('grade_ana') and x = 8 and y = 8), 'operação da grade 1 vira unidades ×4');
	perform teste.igual(r #>> '{resultados,2,motivo}', 'protocolo_invalido', 'grade desconhecida na operação é recusada');
end;
$$;

-- ---------------------------------------------------------------------------
-- Casos de posicionamento compartilhados com o jogo
-- ---------------------------------------------------------------------------

create temp table casos_da_grade as select (:'casos')::jsonb as dados;

do $$
declare
	v_caso jsonb;
	v_i int := 0;
	v_passo jsonb;
	v_nome text;
	v_preparo jsonb;
	r jsonb;
	v_obtido text;
begin
	for v_caso in select c from casos_da_grade, jsonb_array_elements(dados -> 'casos') as t(c) loop
		v_i := v_i + 1;
		v_nome := 'grade_caso_' || v_i;
		perform teste.novo_jogador(v_nome);
		perform teste.sou(v_nome);
		perform public.entrar(teste.proto());
		update public.fazendas set moedas = 1000000, nivel = 30 where jogador_id = teste.id(v_nome);
		v_passo := coalesce(v_caso -> 'passo_minimo', '1');
		update public.config_jogo set dados = jsonb_set(dados, '{posicionamento,passo_minimo}', v_passo) where chave = 'jogo';
		for v_preparo in select p from jsonb_array_elements(coalesce(v_caso -> 'preparo', '[]')) as t(p) loop
			r := teste.op(v_preparo ->> 0, v_preparo -> 1);
			perform teste.igual(r ->> 'ok', 'true', 'caso "' || (v_caso ->> 'nome') || '": preparo ' || (v_preparo ->> 0));
		end loop;
		r := teste.op(v_caso #>> '{operacao,0}', v_caso #> '{operacao,1}');
		v_obtido := case when (r ->> 'ok')::boolean then 'ok' else r ->> 'motivo' end;
		perform teste.igual(v_obtido, v_caso ->> 'esperado', 'caso "' || (v_caso ->> 'nome') || '"');
		update public.config_jogo set dados = jsonb_set(dados, '{posicionamento,passo_minimo}', '1') where chave = 'jogo';
	end loop;
	perform teste.confere(v_i >= 20, 'os casos de posicionamento foram lidos');
end;
$$;

-- ---------------------------------------------------------------------------
-- Save do aparelho da grade 1 (versão 1) sobe convertido
-- ---------------------------------------------------------------------------

do $$
declare
	r jsonb;
begin
	perform teste.novo_jogador('grade_bia');
	perform teste.sou('grade_bia');
	perform public.entrar(teste.proto());
	r := public.migrar_save_local(jsonb_build_object(
		'versao', 1, 'salvo_em', 0,
		'fazenda', jsonb_build_object(
			'moedas', 100, 'nivel', 2,
			'casas', jsonb_build_array(
				jsonb_build_object('x', 0, 'y', 0, 'cultura', '', 'plantado_em', 0),
				jsonb_build_object('x', 1, 'y', 2, 'cultura', 'milho', 'plantado_em', 1)),
			'deposito', jsonb_build_object('nivel', 1, 'x', 2, 'y', 3))), teste.proto());
	perform teste.igual(r ->> 'ok', 'true', 'save da versão 1 migra');
	perform teste.igual((select string_agg(x || ',' || y, ';' order by y, x) from public.casas where jogador_id = teste.id('grade_bia')),
		'0,0;4,8', 'canteiros do save da versão 1 chegam ×4');
	perform teste.igual((teste.fazenda('grade_bia')).deposito_x || ',' || (teste.fazenda('grade_bia')).deposito_y, '8,12',
		'depósito do save da versão 1 chega ×4');

	-- Save da grade fina: canteiro sobreposto ou saindo da área fica de fora.
	perform teste.novo_jogador('grade_caio');
	perform teste.sou('grade_caio');
	perform public.entrar(teste.proto());
	r := public.migrar_save_local(jsonb_build_object(
		'versao', 2, 'salvo_em', 0,
		'fazenda', jsonb_build_object(
			'casas', jsonb_build_array(
				jsonb_build_object('x', 1, 'y', 1),
				jsonb_build_object('x', 3, 'y', 3),
				jsonb_build_object('x', 5, 'y', 1),
				jsonb_build_object('x', 22, 'y', 10)),
			'deposito', jsonb_build_object('nivel', 1, 'x', 16, 'y', 0))), teste.proto());
	perform teste.igual(r ->> 'ok', 'true', 'save da versão 2 migra');
	perform teste.igual((select string_agg(x || ',' || y, ';' order by y, x) from public.casas where jogador_id = teste.id('grade_caio')),
		'1,1;5,1', 'canteiro sobreposto e canteiro fora da área ficam de fora');
end;
$$;
