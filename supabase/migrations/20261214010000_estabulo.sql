-- Estábulo (Vitor, 2026-12-14): abrigo de animais com níveis.
--
-- Item com "abrigo" em data/construcoes.json ({"aceita", "niveis": [{"vagas",
-- "moedas", "materiais", "modelo"}]}). Depois de pronta a obra, o jogador
-- guarda os cavalos lá dentro: saem do chão, liberam o lugar e continuam
-- produzindo. No objeto ficam "nivel" (1 é o primeiro) e "animais":
-- [{"tipo", "desde"}]. Um toque escova todos; o potrinho cresce lá dentro e o
-- filhote nasce lá dentro se houver vaga. Cada nível custa moedas e material.
-- O cavalo também larga material ("material": {"id", "a_cada"} na produção),
-- contado pela estatística "material_de_<tipo>". Mesmas contas de core/farm.gd.

create function privado.e_abrigo(p_tipo text) returns boolean
language sql stable set search_path = ''
as $$
	select coalesce(jsonb_typeof(privado.objeto(p_tipo) #> '{abrigo,niveis}') = 'array'
		and jsonb_array_length(privado.objeto(p_tipo) #> '{abrigo,niveis}') > 0, false);
$$;

-- Nível do abrigo (1 é o primeiro), dentro dos níveis que existem.
create function privado.nivel_do_abrigo(p_objeto jsonb) returns int
language sql stable set search_path = ''
as $$
	select least(greatest(1, privado.numero(p_objeto, '{nivel}', 1)::int),
		greatest(1, coalesce(jsonb_array_length(privado.objeto(p_objeto ->> 'tipo') #> '{abrigo,niveis}'), 1)));
$$;

create function privado.vagas_do_abrigo(p_objeto jsonb) returns int
language sql stable set search_path = ''
as $$
	select greatest(0, privado.numero(privado.objeto(p_objeto ->> 'tipo'),
		array['abrigo', 'niveis', (privado.nivel_do_abrigo(p_objeto) - 1)::text, 'vagas'], 0)::int);
$$;

create function privado.animais_do_abrigo(p_objeto jsonb) returns jsonb
language sql immutable set search_path = ''
as $$
	select case when jsonb_typeof(p_objeto -> 'animais') = 'array' then p_objeto -> 'animais' else '[]'::jsonb end;
$$;

-- O abrigo aceita o animal? ("aceita" é o "tipo" do item, padrão "animal").
create function privado.animal_do_abrigo(p_abrigo text, p_tipo text) returns boolean
language sql stable set search_path = ''
as $$
	select coalesce(privado.objeto(p_tipo) ->> 'tipo' = coalesce(privado.objeto(p_abrigo) #>> '{abrigo,aceita}', 'animal'), false);
$$;

-- Os animais dentro do abrigo também contam para o limite de cada tipo.
create or replace function privado.quantos_tem(f public.fazendas, p_tipo text) returns int
language sql stable set search_path = ''
as $$
	select privado.quanto(f.guardados, p_tipo)
		+ (select count(*)::int from privado.objetos_no_chao(f.objetos) o where o.tipo = p_tipo)
		+ (select count(*)::int from jsonb_array_elements(
			case when jsonb_typeof(f.cercas) = 'array' then f.cercas else '[]'::jsonb end) c
			where c ->> 'tipo' = p_tipo)
		+ (select count(*)::int
			from jsonb_array_elements(case when jsonb_typeof(f.objetos) = 'array' then f.objetos else '[]'::jsonb end) o,
				jsonb_array_elements(privado.animais_do_abrigo(o)) a
			where a ->> 'tipo' = p_tipo);
$$;

-- O material que o animal larga ao ser escovado: a cada `a_cada` recolhidas,
-- um. Atualiza a estatística e os materiais da fazenda e devolve
-- {"material", "materiais_achados"}, ou null se não achou nada.
create function privado.material_da_producao(f public.fazendas, p_tipo text, p_producao jsonb, p_quantidade int) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_regra jsonb := p_producao -> 'material';
	v_id text;
	v_chave text := 'material_de_' || p_tipo;
	v_antes int;
	v_a_cada int;
	v_achados int;
begin
	if jsonb_typeof(v_regra) is distinct from 'object' or p_quantidade <= 0 then
		return null;
	end if;
	v_id := v_regra ->> 'id';
	if privado.material(v_id) is null then
		return null;
	end if;
	select privado.numero(estatisticas, array[v_chave], 0)::int into v_antes from public.fazendas where jogador_id = f.jogador_id;
	v_a_cada := greatest(1, privado.numero(v_regra, '{a_cada}', 10)::int);
	v_achados := floor((v_antes + p_quantidade)::numeric / v_a_cada)::int - floor(v_antes::numeric / v_a_cada)::int;
	update public.fazendas set
		estatisticas = privado.somar(estatisticas, v_chave, p_quantidade),
		materiais = case when v_achados > 0 then privado.somar(materiais, v_id, v_achados) else materiais end
	where jogador_id = f.jogador_id;
	if v_achados <= 0 then
		return null;
	end if;
	return jsonb_build_object('material', v_id, 'materiais_achados', v_achados);
end;
$$;

-- Recolher a produção de um animal solto: igual à versão dos cavalos, mais o
-- material que ele larga.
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
	v_material jsonb;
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
	v_material := privado.material_da_producao(f, v_tipo, v_producao, v_quantidade);
	v_resultado := jsonb_build_object(
		'objeto', v_tipo, 'quantidade', v_quantidade, 'moedas', v_moedas, 'xp', v_xp, 'niveis_ganhos', v_subiu,
		'transacao', jsonb_build_object('tipo', 'producao', 'objeto', v_tipo, 'quantidade', v_quantidade, 'moedas', v_moedas, 'xp', v_xp)
	);
	if v_nascidos > 0 then
		v_resultado := v_resultado || jsonb_build_object('filhote', v_tipo_filhote, 'filhotes', v_nascidos);
	end if;
	if v_material is not null then
		v_resultado := v_resultado || v_material;
	end if;
	return privado.aceita(v_resultado);
end;
$$;

-- Põe o animal do terreno (x, y) no abrigo (abrigo_x, abrigo_y). A produção
-- continua contando de onde estava.
create function privado.op_guardar_no_abrigo(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_i int := privado.indice_do_objeto(f.objetos, privado.inteiro(d, 'x'), privado.inteiro(d, 'y'));
	v_j int := privado.indice_do_objeto(f.objetos, privado.inteiro(d, 'abrigo_x'), privado.inteiro(d, 'abrigo_y'));
	v_animal jsonb;
	v_abrigo jsonb;
	v_objetos jsonb;
begin
	if v_i is null or v_j is null then
		return privado.recusa('sem_objeto');
	end if;
	v_animal := f.objetos -> v_i;
	v_abrigo := f.objetos -> v_j;
	if not privado.e_abrigo(v_abrigo ->> 'tipo') then
		return privado.recusa('nao_e_abrigo');
	end if;
	if jsonb_typeof(v_abrigo -> 'obra') = 'object' then
		return privado.recusa('em_obra');
	end if;
	if not privado.animal_do_abrigo(v_abrigo ->> 'tipo', v_animal ->> 'tipo') then
		return privado.recusa('nao_e_animal');
	end if;
	if jsonb_array_length(privado.animais_do_abrigo(v_abrigo)) >= privado.vagas_do_abrigo(v_abrigo) then
		return privado.recusa('abrigo_cheio', jsonb_build_object('vagas', privado.vagas_do_abrigo(v_abrigo)));
	end if;
	v_abrigo := jsonb_set(v_abrigo, '{animais}', privado.animais_do_abrigo(v_abrigo) || jsonb_build_array(jsonb_build_object(
		'tipo', v_animal ->> 'tipo', 'desde', privado.numero(v_animal, '{desde}', 0)::double precision)));
	v_objetos := jsonb_set(f.objetos, array[v_j::text], v_abrigo) - v_i;
	update public.fazendas set objetos = v_objetos where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object('objeto', v_animal ->> 'tipo'));
end;
$$;

-- Tira do abrigo o animal da posição `indice`: vai para os guardados.
create function privado.op_soltar_do_abrigo(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_i int := privado.indice_do_objeto(f.objetos, privado.inteiro(d, 'x'), privado.inteiro(d, 'y'));
	v_indice int := privado.inteiro(d, 'indice');
	v_animais jsonb;
	v_tipo text;
begin
	if v_i is null or not privado.e_abrigo(f.objetos -> v_i ->> 'tipo') then
		return privado.recusa('nao_e_abrigo');
	end if;
	v_animais := privado.animais_do_abrigo(f.objetos -> v_i);
	if v_indice is null or v_indice < 0 or v_indice >= jsonb_array_length(v_animais) then
		return privado.recusa('sem_objeto');
	end if;
	v_tipo := v_animais -> v_indice ->> 'tipo';
	update public.fazendas set
		objetos = jsonb_set(objetos, array[v_i::text, 'animais'], v_animais - v_indice),
		guardados = privado.somar(guardados, v_tipo, 1)
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object('objeto', v_tipo));
end;
$$;

-- Escova todos os animais prontos do abrigo de uma vez.
create function privado.op_escovar_abrigo(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_i int := privado.indice_do_objeto(f.objetos, privado.inteiro(d, 'x'), privado.inteiro(d, 'y'));
	v_abrigo jsonb;
	v_novos jsonb := '[]'::jsonb;
	v_animal jsonb;
	v_tipo text;
	v_dados jsonb;
	v_producao jsonb;
	v_cresce jsonb;
	v_filhote jsonb;
	v_desde double precision;
	v_agora double precision := extract(epoch from now());
	v_intervalo double precision;
	v_maximo int;
	v_quantidade int;
	v_total int := 0;
	v_prontos int := 0;
	v_moedas bigint := 0;
	v_xp int := 0;
	v_falta double precision;
	v_novo text;
	v_potros int;
	v_chave text;
	v_antes int;
	v_a_cada int;
	v_nascidos text[] := '{}';
	v_cresceram jsonb := '[]'::jsonb;
	v_vagas int;
	v_guardados int := 0;
	v_achados int := 0;
	v_material jsonb;
	v_material_id text;
	v_filho text;
	v_subiu int;
	v_resultado jsonb;
	v_velocidade int;
begin
	if v_i is null or not privado.e_abrigo(f.objetos -> v_i ->> 'tipo') then
		return privado.recusa('nao_e_abrigo');
	end if;
	v_abrigo := f.objetos -> v_i;
	if jsonb_typeof(v_abrigo -> 'obra') = 'object' then
		return privado.recusa('em_obra');
	end if;
	v_velocidade := least(90, greatest(0, privado.numero(privado.bonus(f.jogador_id), '{producao_velocidade_pct}', 0)::int));
	v_potros := privado.numero(f.estatisticas, '{potros_crescidos}', 0)::int;

	for v_animal in select a from jsonb_array_elements(privado.animais_do_abrigo(v_abrigo)) as t(a) loop
		v_tipo := v_animal ->> 'tipo';
		v_dados := privado.objeto(v_tipo);
		v_desde := privado.numero(v_animal, '{desde}', 0)::double precision;
		v_cresce := v_dados -> 'cresce';
		if jsonb_typeof(v_cresce) = 'object' and jsonb_typeof(v_cresce -> 'vira') = 'array'
				and jsonb_array_length(v_cresce -> 'vira') > 0 then
			-- O potrinho pronto cresce ali dentro, em rodízio pelos tipos de "vira".
			if v_agora - v_desde >= privado.numero(v_cresce, '{em_s}', 0)::double precision then
				v_novo := v_cresce -> 'vira' ->> (v_potros % jsonb_array_length(v_cresce -> 'vira'));
				v_potros := v_potros + 1;
				v_xp := v_xp + greatest(0, privado.numero(v_cresce, '{xp}', 0)::int);
				v_prontos := v_prontos + 1;
				v_cresceram := v_cresceram || to_jsonb(v_novo);
				v_animal := jsonb_build_object('tipo', v_novo, 'desde', v_agora);
			else
				v_falta := least(coalesce(v_falta, 'infinity'), v_desde + privado.numero(v_cresce, '{em_s}', 0)::double precision - v_agora);
			end if;
			v_novos := v_novos || jsonb_build_array(v_animal);
			continue;
		end if;
		v_producao := v_dados -> 'producao';
		if jsonb_typeof(v_producao) is distinct from 'object' or v_producao = '{}'::jsonb then
			v_novos := v_novos || jsonb_build_array(v_animal);
			continue;
		end if;
		v_intervalo := greatest(1.0, privado.numero(v_producao, '{intervalo_s}', 1)::double precision * (100 - v_velocidade) / 100.0);
		v_maximo := greatest(1, privado.numero(v_producao, '{maximo}', 1)::int);
		v_quantidade := least(v_maximo, greatest(0, floor((v_agora - v_desde) / v_intervalo)::int));
		if v_quantidade <= 0 then
			v_falta := least(coalesce(v_falta, 'infinity'), greatest(0, v_desde + v_intervalo - v_agora));
			v_novos := v_novos || jsonb_build_array(v_animal);
			continue;
		end if;
		v_prontos := v_prontos + 1;
		v_total := v_total + v_quantidade;
		v_moedas := v_moedas + v_quantidade * greatest(0, privado.numero(v_producao, '{moedas}', 0)::bigint);
		v_xp := v_xp + v_quantidade * greatest(0, privado.numero(v_producao, '{xp}', 0)::int);
		v_filhote := v_producao -> 'filhote';
		if jsonb_typeof(v_filhote) = 'object' and coalesce(v_filhote ->> 'tipo', '') <> '' then
			v_chave := 'filhotes_de_' || v_tipo;
			select privado.numero(estatisticas, array[v_chave], 0)::int into v_antes from public.fazendas where jogador_id = f.jogador_id;
			v_a_cada := greatest(1, privado.numero(v_filhote, '{a_cada}', 10)::int);
			for n in 1 .. (floor((v_antes + v_quantidade)::numeric / v_a_cada)::int - floor(v_antes::numeric / v_a_cada)::int) loop
				v_nascidos := v_nascidos || (v_filhote ->> 'tipo');
			end loop;
			update public.fazendas set estatisticas = privado.somar(estatisticas, v_chave, v_quantidade) where jogador_id = f.jogador_id;
		end if;
		v_material := privado.material_da_producao(f, v_tipo, v_producao, v_quantidade);
		if v_material is not null then
			v_material_id := v_material ->> 'material';
			v_achados := v_achados + (v_material ->> 'materiais_achados')::int;
		end if;
		v_animal := jsonb_build_object('tipo', v_tipo, 'desde',
			case when v_quantidade >= v_maximo then v_agora else v_desde + v_quantidade * v_intervalo end);
		v_novos := v_novos || jsonb_build_array(v_animal);
	end loop;

	if v_prontos = 0 then
		return privado.recusa('nada_a_coletar', jsonb_build_object('falta',
			case when v_falta is null or v_falta = 'infinity' then 0 else v_falta end));
	end if;

	-- O filhote entra no abrigo se houver vaga; senão vai para os guardados.
	v_vagas := privado.vagas_do_abrigo(v_abrigo);
	foreach v_filho in array v_nascidos loop
		if jsonb_array_length(v_novos) < v_vagas then
			v_novos := v_novos || jsonb_build_array(jsonb_build_object('tipo', v_filho, 'desde', v_agora));
		else
			v_guardados := v_guardados + 1;
			update public.fazendas set guardados = privado.somar(guardados, v_filho, 1) where jogador_id = f.jogador_id;
		end if;
	end loop;

	update public.fazendas set
		moedas = moedas + v_moedas,
		objetos = jsonb_set(objetos, array[v_i::text, 'animais'], v_novos),
		estatisticas = privado.somar(privado.somar(privado.somar(estatisticas, 'producao_coletada', v_total),
			'moedas_ganhas', v_moedas), 'potros_crescidos', jsonb_array_length(v_cresceram))
	where jogador_id = f.jogador_id;
	v_subiu := privado.ganhar_xp(f.jogador_id, v_xp);
	v_resultado := jsonb_build_object(
		'objeto', v_abrigo ->> 'tipo', 'animais', v_prontos, 'moedas', v_moedas, 'xp', v_xp, 'niveis_ganhos', v_subiu,
		'transacao', jsonb_build_object('tipo', 'producao', 'objeto', v_abrigo ->> 'tipo', 'quantidade', v_total, 'moedas', v_moedas, 'xp', v_xp));
	if coalesce(array_length(v_nascidos, 1), 0) > 0 then
		v_resultado := v_resultado || jsonb_build_object('filhote', v_nascidos[1], 'filhotes', array_length(v_nascidos, 1),
			'filhotes_nos_guardados', v_guardados);
	end if;
	if jsonb_array_length(v_cresceram) > 0 then
		v_resultado := v_resultado || jsonb_build_object('cresceram', v_cresceram);
	end if;
	if v_achados > 0 then
		v_resultado := v_resultado || jsonb_build_object('material', v_material_id, 'materiais_achados', v_achados);
	end if;
	return privado.aceita(v_resultado);
end;
$$;

-- Sobe o abrigo um nível: moedas e material do próximo nível.
create function privado.op_melhorar_abrigo(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_i int := privado.indice_do_objeto(f.objetos, privado.inteiro(d, 'x'), privado.inteiro(d, 'y'));
	v_abrigo jsonb;
	v_niveis jsonb;
	v_atual int;
	v_proximo jsonb;
	v_preco bigint;
	v_receita jsonb;
	v_materiais jsonb := f.materiais;
	v_chave text;
	v_custo jsonb;
begin
	if v_i is null or not privado.e_abrigo(f.objetos -> v_i ->> 'tipo') then
		return privado.recusa('nao_e_abrigo');
	end if;
	v_abrigo := f.objetos -> v_i;
	if jsonb_typeof(v_abrigo -> 'obra') = 'object' then
		return privado.recusa('em_obra');
	end if;
	v_niveis := privado.objeto(v_abrigo ->> 'tipo') #> '{abrigo,niveis}';
	v_atual := privado.nivel_do_abrigo(v_abrigo);
	if v_atual >= jsonb_array_length(v_niveis) then
		return privado.recusa('nivel_maximo');
	end if;
	v_proximo := v_niveis -> v_atual;
	v_preco := greatest(0, privado.numero(v_proximo, '{moedas}', 0)::bigint);
	v_receita := case when jsonb_typeof(v_proximo -> 'materiais') = 'object' then v_proximo -> 'materiais' else '{}'::jsonb end;
	v_custo := jsonb_build_object('nivel', v_atual + 1, 'vagas', privado.numero(v_proximo, '{vagas}', 0)::int,
		'moedas', v_preco, 'materiais', v_receita);
	if f.moedas < v_preco then
		return privado.recusa('sem_moedas', v_custo || jsonb_build_object('falta', v_preco - f.moedas));
	end if;
	for v_chave in select chave from jsonb_object_keys(v_receita) as t(chave) order by chave loop
		if privado.quanto(v_materiais, v_chave) < privado.quanto(v_receita, v_chave) then
			return privado.recusa('sem_material', v_custo || jsonb_build_object('material', v_chave,
				'falta', privado.quanto(v_receita, v_chave) - privado.quanto(v_materiais, v_chave)));
		end if;
		v_materiais := privado.somar(v_materiais, v_chave, -privado.quanto(v_receita, v_chave));
	end loop;
	update public.fazendas set
		moedas = moedas - v_preco,
		materiais = v_materiais,
		objetos = jsonb_set(objetos, array[v_i::text, 'nivel'], to_jsonb(v_atual + 1))
	where jogador_id = f.jogador_id;
	return privado.aceita(v_custo || jsonb_build_object(
		'transacao', jsonb_build_object('tipo', 'melhoria_do_abrigo', 'objeto', v_abrigo ->> 'tipo', 'nivel', v_atual + 1, 'moedas', -v_preco)));
end;
$$;

-- As operações do abrigo entram na lista; escovar o abrigo conta para a
-- Fortuna como recolher a produção. O abrigo não vai para os guardados. O
-- resto é igual à versão da terra sem arar.
create or replace function privado.aplicar(p_jogador uuid, p_id_op text, p_tipo text, p_dados jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	f public.fazendas;
	d jsonb := case when jsonb_typeof(p_dados) = 'object' then p_dados else '{}'::jsonb end;
	v_outro uuid;
	v_anterior jsonb;
	v_resultado jsonb;
	v_revisao bigint;
	v_gemas int;
	v_fortuna bigint;
	v_season public.seasons;
	v_achado text;
begin
	if p_id_op is null or length(p_id_op) not between 1 and 64 then
		return privado.recusa('id_invalido');
	end if;

	-- Operação que mexe em duas fazendas trava as duas, sempre na mesma ordem.
	if p_tipo in ('ajudar', 'enviar_presente') then
		v_outro := privado.uuid_ou_nulo(d ->> case p_tipo when 'ajudar' then 'dono' else 'amigo' end);
		if v_outro is not null then
			perform 1 from public.fazendas where jogador_id in (p_jogador, v_outro) order by jogador_id for update;
		end if;
	end if;
	select * into f from public.fazendas where jogador_id = p_jogador for update;
	if not found then
		return privado.recusa('sem_fazenda');
	end if;

	select resultado into v_anterior from public.operacoes where jogador_id = p_jogador and id_op = p_id_op;
	if found then
		return v_anterior || jsonb_build_object('repetida', true);
	end if;

	-- As missões viram pelo relógio do servidor, antes de a operação contar.
	if privado.renovar_missoes(p_jogador) then
		select * into f from public.fazendas where jogador_id = p_jogador;
	end if;

	v_resultado := case p_tipo
		when 'colocar_terra' then privado.op_colocar_terra(f, d)
		when 'arar' then privado.op_arar(f, d)
		when 'mover_tile' then privado.op_mover_tile(f, d)
		when 'remover_tile' then privado.op_remover_tile(f, d)
		when 'mover_deposito' then privado.op_mover_deposito(f, d)
		when 'comprar_semente' then privado.op_comprar_semente(f, d)
		when 'plantar' then privado.op_plantar(f, d)
		when 'colher' then privado.op_colher(f, d)
		when 'vender' then privado.op_vender(f, d)
		when 'vender_tudo' then privado.op_vender_tudo(f, d)
		when 'comprar_terreno' then privado.op_comprar_terreno(f, d)
		when 'comprar_casa' then privado.op_comprar_casa(f, d)
		when 'melhorar_deposito' then privado.op_melhorar_deposito(f, d)
		when 'comprar_objeto' then privado.op_comprar_objeto(f, d)
		when 'iniciar_obra' then privado.op_iniciar_obra(f, d)
		when 'entregar_material' then privado.op_entregar_material(f, d)
		when 'comprar_material' then privado.op_comprar_material(f, d)
		when 'colocar_objeto' then privado.op_colocar_objeto(f, d)
		when 'mover_objeto' then privado.op_mover_objeto(f, d)
		when 'colocar_cerca' then privado.op_colocar_cerca(f, d)
		when 'mover_cerca' then privado.op_mover_cerca(f, d)
		when 'guardar_cerca' then privado.op_guardar_cerca(f, d)
		-- Obra em andamento não é guardada nem produz.
		when 'guardar_objeto' then case when privado.em_obra_em(f.objetos, d)
			then privado.recusa('em_obra')
			when privado.e_abrigo(f.objetos -> privado.indice_do_objeto(f.objetos, privado.inteiro(d, 'x'), privado.inteiro(d, 'y')) ->> 'tipo')
			then privado.recusa('abrigo_nao_guarda')
			else privado.op_guardar_objeto(f, d) end
		when 'coletar_producao' then case when privado.em_obra_em(f.objetos, d)
			then privado.recusa('em_obra') else privado.op_coletar_producao(f, d) end
		when 'guardar_no_abrigo' then privado.op_guardar_no_abrigo(f, d)
		when 'soltar_do_abrigo' then privado.op_soltar_do_abrigo(f, d)
		when 'escovar_abrigo' then privado.op_escovar_abrigo(f, d)
		when 'melhorar_abrigo' then privado.op_melhorar_abrigo(f, d)
		when 'comprar_ferramenta' then privado.op_comprar_ferramenta(f, d)
		when 'resgatar_missao' then privado.op_resgatar_missao(f, d)
		when 'resgatar_conquista' then privado.op_resgatar_conquista(f, d)
		when 'resgatar_meta' then privado.op_resgatar_meta(f, d)
		when 'ajudar' then privado.op_ajudar(f, d)
		when 'enviar_presente' then privado.op_enviar_presente(f, d)
		when 'receber_presente' then privado.op_receber_presente(f, d)
		when 'comprar_passe' then privado.op_comprar_passe(f, d)
		when 'girar_roleta' then privado.op_girar_roleta(f, d)
		when 'resgatar_passe' then privado.op_resgatar_passe(f, d)
		when 'resgatar_missao_da_season' then privado.op_resgatar_missao_da_season(f, d)
		when 'resgatar_diaria' then privado.op_resgatar_diaria(f, d)
		else privado.recusa('operacao_desconhecida')
	end;

	if (v_resultado ->> 'ok')::boolean then
		if p_tipo in ('vender', 'vender_tudo', 'coletar_producao', 'escovar_abrigo') then
			-- Fortuna: o que a operação pagou, no geral, na semana e na Season.
			v_fortuna := greatest(0, privado.numero(v_resultado, '{transacao,moedas}', 0)::bigint);
			if v_fortuna > 0 then
				perform privado.pontuar(p_jogador, 'fortuna', 'geral', v_fortuna, true);
				perform privado.pontuar(p_jogador, 'fortuna', 'semana:' || (privado.periodo('semanal', now()) ->> 'numero'), v_fortuna, true);
				v_season := privado.season_atual();
				if v_season.numero is not null then
					perform privado.pontuar(p_jogador, 'fortuna', 'season:' || v_season.numero, v_fortuna, true);
				end if;
			end if;
			if p_tipo not in ('coletar_producao', 'escovar_abrigo') then
				v_gemas := privado.gema_da_venda(p_jogador, v_fortuna, p_id_op);
				if v_gemas > 0 then
					v_resultado := v_resultado || jsonb_build_object('gemas_achadas', v_gemas);
				end if;
			end if;
		end if;
		perform privado.pontuar_season(p_jogador, privado.pontos_da_operacao(p_tipo, v_resultado));

		-- De tantas em tantas colheitas, o jogador acha um material de obra.
		if p_tipo = 'colher' then
			v_achado := privado.achado_da_colheita(p_jogador);
			if v_achado is not null then
				v_resultado := v_resultado || jsonb_build_object('achado', v_achado);
			end if;
		end if;

		insert into public.operacoes (jogador_id, id_op, tipo, resultado)
		values (p_jogador, p_id_op, p_tipo, v_resultado);
		update public.fazendas set
			revisao = revisao + 1,
			atualizada_em = now(),
			-- Regar a planta de um amigo conta para as missões.
			estatisticas = case when p_tipo = 'ajudar' then privado.somar(estatisticas, 'ajudas_dadas', 1) else estatisticas end
		where jogador_id = p_jogador returning revisao into v_revisao;
		update public.jogadores set ultima_atividade = now() where id = p_jogador;
		v_resultado := v_resultado || jsonb_build_object('revisao', v_revisao);
	end if;
	return v_resultado || jsonb_build_object('agora', extract(epoch from now()));
end;
$$;

