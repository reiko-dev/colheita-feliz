-- Cavalos (2026-12-13): animais com produção, garanhão que dá potrinho e
-- potrinho que cresce.
--
-- Os cavalos são itens de data/construcoes.json com "tipo": "animal" e
-- "producao", então comprar, pôr, mover e recolher usam as operações de
-- sempre. Muda só:
--  * produção com "filhote" ({"tipo", "a_cada"}): a cada `a_cada` recolhidas
--    nasce um filhote, que vai para os guardados. Conta pela estatística
--    "filhotes_de_<tipo>" (o cliente faz a mesma conta, sem sorteio);
--  * item com "cresce" ({"em_s", "xp", "vira": [tipos]}): depois de `em_s`,
--    recolher troca o tipo pelo próximo de "vira", em rodízio pela
--    estatística "potros_crescidos", e dá o XP;
--  * item com "so_nasce" não é vendido.

create or replace function privado.op_comprar_objeto(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_tipo text := d ->> 'objeto';
	v_dados jsonb := privado.objeto(v_tipo);
	v_minimo int;
	v_limite int;
	v_preco bigint;
	v_gemas int;
	v_xp int;
	v_subiu int := 0;
begin
	if v_dados is null or jsonb_typeof(v_dados) <> 'object' then
		return privado.recusa('objeto_desconhecido');
	end if;
	if privado.quantas_etapas(v_tipo) > 0 then
		return privado.recusa('precisa_de_obra');
	end if;
	-- O potrinho não é vendido: só nasce do garanhão.
	if coalesce((v_dados ->> 'so_nasce')::boolean, false) then
		return privado.recusa('so_nasce');
	end if;
	v_minimo := greatest(1, privado.numero(v_dados, '{nivel_minimo}', 1)::int);
	if f.nivel < v_minimo then
		return privado.recusa('nivel_baixo', jsonb_build_object('nivel', v_minimo));
	end if;
	v_limite := privado.numero(v_dados, '{limite}', 0)::int;
	if v_limite > 0 and privado.quantos_tem(f, v_tipo) >= v_limite then
		return privado.recusa('limite_atingido', jsonb_build_object('limite', v_limite));
	end if;
	v_preco := greatest(0, privado.numero(v_dados, '{moedas}', 0)::bigint);
	if f.moedas < v_preco then
		return privado.recusa('sem_moedas', jsonb_build_object('falta', v_preco - f.moedas));
	end if;
	-- Item pago em Gemas (os cavalos, menos o alazão).
	v_gemas := greatest(0, privado.numero(v_dados, '{gemas}', 0)::int);
	if f.gemas < v_gemas then
		return privado.recusa('sem_gemas', jsonb_build_object('falta', v_gemas - f.gemas));
	end if;
	update public.fazendas set
		moedas = moedas - v_preco,
		gemas = gemas - v_gemas,
		guardados = privado.somar(guardados, v_tipo, 1),
		estatisticas = privado.somar(estatisticas, 'objetos_comprados', 1)
	where jogador_id = f.jogador_id;
	-- Item com "xp" (as cercas) dá experiência na compra. Guardar e pôr de
	-- novo não dá mais nada.
	v_xp := greatest(0, privado.numero(v_dados, '{xp}', 0)::int);
	if v_xp > 0 then
		v_subiu := privado.ganhar_xp(f.jogador_id, v_xp);
	end if;
	return privado.aceita(jsonb_build_object(
		'objeto', v_tipo, 'moedas', v_preco, 'gemas', v_gemas, 'xp', v_xp, 'niveis_ganhos', v_subiu,
		'transacao', jsonb_build_object('tipo', 'compra_objeto', 'objeto', v_tipo, 'moedas', -v_preco)
			|| case when v_gemas > 0 then jsonb_build_object('gemas', -v_gemas) else '{}'::jsonb end
	));
end;
$$;

create or replace function privado.op_coletar_producao(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_i int;
	v_tipo text;
	v_dados jsonb;
	v_producao jsonb;
	v_cresce jsonb;
	v_filhote jsonb;
	v_intervalo double precision;
	v_maximo int;
	v_desde double precision;
	v_agora double precision := extract(epoch from now());
	v_quantidade int;
	v_moedas bigint;
	v_xp int;
	v_subiu int;
	v_novo text;
	v_chave text;
	v_antes int;
	v_a_cada int;
	v_nascidos int := 0;
	v_tipo_filhote text;
	v_resultado jsonb;
begin
	if v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	v_i := privado.indice_do_objeto(f.objetos, v_x, v_y);
	if v_i is null then
		return privado.recusa('sem_objeto');
	end if;
	v_tipo := f.objetos -> v_i ->> 'tipo';
	v_dados := privado.objeto(v_tipo);
	v_desde := privado.numero(f.objetos -> v_i, '{desde}', 0)::double precision;

	-- Animal que cresce (potrinho).
	v_cresce := v_dados -> 'cresce';
	if jsonb_typeof(v_cresce) = 'object' and jsonb_typeof(v_cresce -> 'vira') = 'array'
			and jsonb_array_length(v_cresce -> 'vira') > 0 then
		if v_agora - v_desde < privado.numero(v_cresce, '{em_s}', 0)::double precision then
			return privado.recusa('nada_a_coletar', jsonb_build_object(
				'falta', v_desde + privado.numero(v_cresce, '{em_s}', 0)::double precision - v_agora));
		end if;
		v_novo := v_cresce -> 'vira' ->> (privado.numero(f.estatisticas, '{potros_crescidos}', 0)::int
			% jsonb_array_length(v_cresce -> 'vira'));
		v_xp := greatest(0, privado.numero(v_cresce, '{xp}', 0)::int);
		update public.fazendas set
			objetos = jsonb_set(jsonb_set(objetos, array[v_i::text, 'tipo'], to_jsonb(v_novo)),
				array[v_i::text, 'desde'], to_jsonb(v_agora)),
			estatisticas = privado.somar(estatisticas, 'potros_crescidos', 1)
		where jogador_id = f.jogador_id;
		v_subiu := privado.ganhar_xp(f.jogador_id, v_xp);
		return privado.aceita(jsonb_build_object(
			'objeto', v_tipo, 'quantidade', 0, 'moedas', 0, 'xp', v_xp, 'niveis_ganhos', v_subiu, 'cresceu', v_novo,
			'transacao', jsonb_build_object('tipo', 'producao', 'objeto', v_tipo, 'quantidade', 0, 'moedas', 0, 'xp', v_xp, 'cresceu', v_novo)
		));
	end if;

	v_producao := v_dados -> 'producao';
	if v_producao is null or jsonb_typeof(v_producao) <> 'object' or v_producao = '{}'::jsonb then
		return privado.recusa('nada_a_coletar');
	end if;
	v_intervalo := greatest(1.0, privado.numero(v_producao, '{intervalo_s}', 1)::double precision
		* (100 - least(90, greatest(0, privado.numero(privado.bonus(f.jogador_id), '{producao_velocidade_pct}', 0)::int))) / 100.0);
	v_maximo := greatest(1, privado.numero(v_producao, '{maximo}', 1)::int);
	v_quantidade := least(v_maximo, greatest(0, floor((v_agora - v_desde) / v_intervalo)::int));
	if v_quantidade <= 0 then
		return privado.recusa('nada_a_coletar', jsonb_build_object('falta', greatest(0, v_desde + v_intervalo - v_agora)));
	end if;
	v_moedas := v_quantidade * greatest(0, privado.numero(v_producao, '{moedas}', 0)::bigint);
	v_xp := v_quantidade * greatest(0, privado.numero(v_producao, '{xp}', 0)::int);
	-- Cheia, a contagem recomeça agora. Senão, o tempo que sobrou continua valendo.
	update public.fazendas set
		moedas = moedas + v_moedas,
		objetos = jsonb_set(objetos, array[v_i::text, 'desde'],
			to_jsonb(case when v_quantidade >= v_maximo then v_agora else v_desde + v_quantidade * v_intervalo end)),
		estatisticas = privado.somar(privado.somar(estatisticas, 'producao_coletada', v_quantidade), 'moedas_ganhas', v_moedas)
	where jogador_id = f.jogador_id;

	-- Filhote (garanhão): a cada `a_cada` recolhidas nasce um.
	v_filhote := v_producao -> 'filhote';
	if jsonb_typeof(v_filhote) = 'object' and coalesce(v_filhote ->> 'tipo', '') <> '' then
		v_chave := 'filhotes_de_' || v_tipo;
		v_antes := privado.numero(f.estatisticas, array[v_chave], 0)::int;
		v_a_cada := greatest(1, privado.numero(v_filhote, '{a_cada}', 10)::int);
		v_nascidos := floor((v_antes + v_quantidade)::numeric / v_a_cada)::int - floor(v_antes::numeric / v_a_cada)::int;
		v_tipo_filhote := v_filhote ->> 'tipo';
		update public.fazendas set
			estatisticas = privado.somar(estatisticas, v_chave, v_quantidade),
			guardados = case when v_nascidos > 0 then privado.somar(guardados, v_tipo_filhote, v_nascidos) else guardados end
		where jogador_id = f.jogador_id;
	end if;

	v_subiu := privado.ganhar_xp(f.jogador_id, v_xp);
	v_resultado := jsonb_build_object(
		'objeto', v_tipo, 'quantidade', v_quantidade, 'moedas', v_moedas, 'xp', v_xp, 'niveis_ganhos', v_subiu,
		'transacao', jsonb_build_object('tipo', 'producao', 'objeto', v_tipo, 'quantidade', v_quantidade, 'moedas', v_moedas, 'xp', v_xp)
	);
	if v_nascidos > 0 then
		v_resultado := v_resultado || jsonb_build_object('filhote', v_tipo_filhote, 'filhotes', v_nascidos);
	end if;
	return privado.aceita(v_resultado);
end;
$$;
