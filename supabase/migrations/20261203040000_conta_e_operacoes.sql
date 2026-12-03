-- Fase 1B: conta, estado da fazenda, o caminho único das operações,
-- migração do save local e recompensas concedidas pelo servidor.

-- ---------------------------------------------------------------------------
-- Estado
-- ---------------------------------------------------------------------------

-- O save completo do jogador, no formato de SaveData (core/save_data.gd):
-- {"versao", "salvo_em", "fazenda", "sessao"}, mais "agora" (relógio do
-- servidor), "revisao" e "jogador". Instantes vão em segundos (unix).
create function privado.estado(p_jogador uuid) returns jsonb
language sql stable set search_path = ''
as $$
	select jsonb_build_object(
		'versao', 1,
		'salvo_em', extract(epoch from now()),
		'agora', extract(epoch from now()),
		'revisao', f.revisao,
		'jogador', jsonb_build_object(
			'id', j.id, 'apelido', coalesce(j.apelido, ''), 'codigo_de_amigo', j.codigo_de_amigo,
			'save_local_migrado', f.save_local_migrado),
		'sessao', coalesce((select s.dados from public.sessoes s where s.jogador_id = j.id), '{}'::jsonb),
		'fazenda', jsonb_build_object(
			'moedas', f.moedas,
			'gemas', f.gemas,
			'nivel', f.nivel,
			'xp', f.xp,
			'sementes', f.sementes,
			'colheita', f.colheita,
			'tiles_colocados', f.tiles_colocados,
			'terrenos', to_jsonb(f.terrenos),
			'deposito', jsonb_build_object('nivel', f.deposito_nivel, 'x', f.deposito_x, 'y', f.deposito_y),
			'casas', coalesce((
				select jsonb_agg(jsonb_build_object(
					'x', c.x, 'y', c.y, 'cultura', coalesce(c.cultura, ''),
					'plantado_em', coalesce(extract(epoch from c.plantado_em), 0),
					'ajudas', c.ajudas) order by c.y, c.x)
				from public.casas c where c.jogador_id = j.id), '[]'::jsonb),
			-- As últimas 120 transações, da mais antiga para a mais nova.
			'historico', coalesce((
				select jsonb_agg(
					jsonb_build_object('id', h.id_op, 'em', extract(epoch from h.em)) || (h.resultado -> 'transacao')
					order by h.seq)
				from (
					select o.id_op, o.em, o.seq, o.resultado from public.operacoes o
					where o.jogador_id = j.id and o.resultado ? 'transacao'
					order by o.seq desc limit 120
				) h), '[]'::jsonb),
			'estatisticas', f.estatisticas,
			'operacoes', coalesce((
				select jsonb_agg(u.id_op order by u.seq)
				from (
					select o.id_op, o.seq from public.operacoes o
					where o.jogador_id = j.id order by o.seq desc limit 400
				) u), '[]'::jsonb)
		)
	)
	from public.jogadores j
	join public.fazendas f on f.jogador_id = j.id
	where j.id = p_jogador;
$$;


-- ---------------------------------------------------------------------------
-- O caminho único das operações
-- ---------------------------------------------------------------------------

-- Aplica uma operação do jogador. Trava a fazenda, confere se o id já foi
-- aplicado (devolve o resultado guardado, com "repetida") e só então executa.
-- Recusa não grava o id: ele continua livre, como na Fase 1A.
create function privado.aplicar(p_jogador uuid, p_id_op text, p_tipo text, p_dados jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	f public.fazendas;
	d jsonb := case when jsonb_typeof(p_dados) = 'object' then p_dados else '{}'::jsonb end;
	v_outro uuid;
	v_anterior jsonb;
	v_resultado jsonb;
	v_revisao bigint;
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

	v_resultado := case p_tipo
		when 'colocar_terra' then privado.op_colocar_terra(f, d)
		when 'mover_tile' then privado.op_mover_tile(f, d)
		when 'remover_tile' then privado.op_remover_tile(f, d)
		when 'mover_deposito' then privado.op_mover_deposito(f, d)
		when 'comprar_semente' then privado.op_comprar_semente(f, d)
		when 'plantar' then privado.op_plantar(f, d)
		when 'colher' then privado.op_colher(f, d)
		when 'vender' then privado.op_vender(f, d)
		when 'vender_tudo' then privado.op_vender_tudo(f, d)
		when 'comprar_terreno' then privado.op_comprar_terreno(f, d)
		when 'melhorar_deposito' then privado.op_melhorar_deposito(f, d)
		when 'ajudar' then privado.op_ajudar(f, d)
		when 'enviar_presente' then privado.op_enviar_presente(f, d)
		when 'receber_presente' then privado.op_receber_presente(f, d)
		else privado.recusa('operacao_desconhecida')
	end;

	if (v_resultado ->> 'ok')::boolean then
		insert into public.operacoes (jogador_id, id_op, tipo, resultado)
		values (p_jogador, p_id_op, p_tipo, v_resultado);
		update public.fazendas set revisao = revisao + 1, atualizada_em = now()
		where jogador_id = p_jogador returning revisao into v_revisao;
		update public.jogadores set ultima_atividade = now() where id = p_jogador;
		v_resultado := v_resultado || jsonb_build_object('revisao', v_revisao);
	end if;
	return v_resultado || jsonb_build_object('agora', extract(epoch from now()));
end;
$$;

create function public.aplicar_operacao(p_id text, p_tipo text, p_dados jsonb default '{}'::jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
begin
	return privado.aplicar(privado.eu(), p_id, p_tipo, coalesce(p_dados, '{}'::jsonb));
end;
$$;

-- Aplica, na ordem, a fila de operações que o cliente juntou sem rede:
-- [{"id", "tipo", "dados"}, ...]. Cada uma vale por si: a recusa de uma não
-- desfaz as outras. Devolve o resultado de cada uma e o estado no fim.
create function public.aplicar_operacoes(p_operacoes jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_op jsonb;
	v_um jsonb;
	v_resultados jsonb := '[]'::jsonb;
begin
	if jsonb_typeof(p_operacoes) is distinct from 'array' then
		return privado.recusa('dados_invalidos');
	end if;
	if jsonb_array_length(p_operacoes) > 100 then
		return privado.recusa('lote_grande', jsonb_build_object('maximo', 100));
	end if;
	for v_op in select valor from jsonb_array_elements(p_operacoes) with ordinality as t(valor, ordem) order by ordem loop
		begin
			v_um := privado.aplicar(v_eu, v_op ->> 'id', v_op ->> 'tipo', coalesce(v_op -> 'dados', '{}'::jsonb));
		exception when others then
			v_um := privado.recusa('erro_interno');
		end;
		v_resultados := v_resultados || jsonb_build_array(v_um || jsonb_build_object('id', v_op ->> 'id'));
	end loop;
	return privado.aceita(jsonb_build_object('resultados', v_resultados, 'estado', privado.estado(v_eu)));
end;
$$;


-- ---------------------------------------------------------------------------
-- Conta
-- ---------------------------------------------------------------------------

create function privado.novo_codigo_de_amigo() returns text
language sql volatile set search_path = ''
as $$
	-- Sem I, L, O, 0 e 1, para ninguém confundir ao digitar.
	select string_agg(substr('ABCDEFGHJKMNPQRSTUVWXYZ23456789', 1 + floor(random() * 31)::int, 1), '')
	from generate_series(1, 8);
$$;

-- Primeira chamada de toda sessão. Na primeira vez cria o jogador (com o
-- código de amigo) e a fazenda nova, com os valores iniciais de data/jogo.json.
-- Sempre devolve o estado completo.
create function public.entrar() returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_jogo jsonb := privado.config('jogo');
	v_economia jsonb;
	v_sementes jsonb;
	v_tentativa int;
begin
	if v_jogo is null or privado.config('culturas') is null or privado.config('social') is null then
		raise exception 'config_nao_publicada';
	end if;
	if not exists (select 1 from public.jogadores where id = v_eu) then
		for v_tentativa in 1 .. 8 loop
			begin
				insert into public.jogadores (id, codigo_de_amigo) values (v_eu, privado.novo_codigo_de_amigo());
				exit;
			exception when unique_violation then
				-- Código repetido: tenta outro. Jogador já criado por outra
				-- chamada ao mesmo tempo: segue.
				exit when exists (select 1 from public.jogadores where id = v_eu);
			end;
		end loop;
	end if;

	v_economia := coalesce(v_jogo -> 'economia', '{}'::jsonb);
	select coalesce(jsonb_object_agg(chave, privado.quanto(v_economia -> 'sementes_iniciais', chave)), '{}'::jsonb)
	into v_sementes
	from jsonb_object_keys(coalesce(v_economia -> 'sementes_iniciais', '{}'::jsonb)) as t(chave)
	where privado.cultura(chave) is not null;

	insert into public.fazendas (jogador_id, moedas, gemas, sementes, deposito_x, deposito_y)
	values (
		v_eu,
		greatest(0, privado.numero(v_economia, '{moedas_iniciais}', 0)::bigint),
		greatest(0, privado.numero(v_economia, '{gemas_iniciais}', 0)::bigint),
		v_sementes,
		privado.numero(v_economia, '{deposito,canto_inicial,0}', 0)::int,
		privado.numero(v_economia, '{deposito,canto_inicial,1}', 0)::int
	)
	on conflict (jogador_id) do nothing;
	insert into public.sessoes (jogador_id) values (v_eu) on conflict (jogador_id) do nothing;
	update public.jogadores set ultima_atividade = now() where id = v_eu;
	return privado.estado(v_eu);
end;
$$;

-- O estado atual, sem mudar nada. Null se o jogador ainda não chamou entrar().
create function public.estado_da_fazenda() returns jsonb
language sql stable security definer set search_path = ''
as $$
	select privado.estado(privado.eu());
$$;

-- Apelido de agricultor: único (sem diferenciar maiúsculas), com letras,
-- números, espaço, hífen e sublinhado.
create function public.definir_apelido(p_apelido text) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_apelido text := btrim(regexp_replace(coalesce(p_apelido, ''), '\s+', ' ', 'g'));
begin
	if length(v_apelido) < privado.social('{apelido,minimo}', 3)::int
		or length(v_apelido) > privado.social('{apelido,maximo}', 16)::int
		or v_apelido !~ '^[A-Za-zÀ-ÖØ-öø-ÿ0-9_ -]+$' then
		return privado.recusa('apelido_invalido', jsonb_build_object(
			'minimo', privado.social('{apelido,minimo}', 3)::int,
			'maximo', privado.social('{apelido,maximo}', 16)::int));
	end if;
	begin
		update public.jogadores set apelido = v_apelido where id = v_eu;
		if not found then
			return privado.recusa('sem_fazenda');
		end if;
	exception when unique_violation then
		return privado.recusa('apelido_em_uso');
	end;
	return privado.aceita(jsonb_build_object('apelido', v_apelido));
end;
$$;

-- Guarda as escolhas do jogador fora das regras (semente escolhida, dicas).
create function public.salvar_sessao(p_dados jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
begin
	if jsonb_typeof(p_dados) is distinct from 'object' or octet_length(p_dados::text) > 16384 then
		return privado.recusa('dados_invalidos');
	end if;
	update public.sessoes set dados = p_dados, atualizada_em = now() where jogador_id = v_eu;
	if not found then
		return privado.recusa('sem_fazenda');
	end if;
	return privado.aceita();
end;
$$;


-- ---------------------------------------------------------------------------
-- Migração do save local da Fase 1A
-- ---------------------------------------------------------------------------

-- Leva o save local (formato de SaveData, versão 1) para a conta. Vale uma
-- única vez e só numa fazenda que ainda não teve nenhuma operação. Chamar de
-- novo não muda nada.
--
-- O save local vem do aparelho, então não é confiável. Ele passa pelas mesmas
-- limpezas de Farm.carregar e por tetos de data/social.json ("migracao"). A
-- plantação nunca fica com instante no futuro, e Gemas não migram.
create function public.migrar_save_local(p_save jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	f public.fazendas;
	v_faz jsonb;
	v_mig jsonb := coalesce(privado.config('social') -> 'migracao', '{}'::jsonb);
	v_jogo jsonb := privado.config('jogo');
	v_moedas bigint;
	v_nivel int;
	v_xp int;
	v_teto_semente int;
	v_sementes jsonb;
	v_colheita jsonb := '{}'::jsonb;
	v_terrenos text[] := array['inicial'];
	v_candidato text;
	v_mudou boolean;
	v_volta int;
	v_niveis_dep int;
	v_dep_nivel int;
	v_dep_x int;
	v_dep_y int;
	v_tamanho int[] := privado.tamanho_do_deposito();
	v_capacidade int;
	v_resto int;
	v_quanto int;
	v_chave text;
	v_estat jsonb := '{}'::jsonb;
	v_item jsonb;
	v_achou boolean := false;
	r record;
begin
	select * into f from public.fazendas where jogador_id = v_eu for update;
	if not found then
		return privado.recusa('sem_fazenda');
	end if;
	if f.save_local_migrado then
		return privado.aceita(jsonb_build_object('repetida', true));
	end if;
	if coalesce(v_mig ->> 'ativa', 'false') <> 'true' then
		return privado.recusa('migracao_desligada');
	end if;
	if f.revisao > 0 then
		return privado.recusa('fazenda_em_uso');
	end if;
	v_faz := p_save -> 'fazenda';
	if jsonb_typeof(p_save) is distinct from 'object' or jsonb_typeof(v_faz) is distinct from 'object'
		or privado.inteiro(p_save, 'versao') is distinct from 1
		or octet_length(p_save::text) > 1048576 then
		return privado.recusa('save_invalido');
	end if;

	-- Moedas, nível e XP, com os tetos da migração.
	v_moedas := least(greatest(0, privado.numero(v_faz, '{moedas}', f.moedas)),
		privado.numero(v_mig, '{moedas_maximas}', 0))::bigint;
	v_nivel := least(greatest(1, privado.numero(v_faz, '{nivel}', 1)),
		least(privado.nivel_maximo(), privado.numero(v_mig, '{nivel_maximo}', 1)))::int;
	v_xp := least(greatest(0, privado.numero(v_faz, '{xp}', 0)), privado.xp_para_subir(v_nivel) - 1)::int;

	-- Sementes: só culturas que existem. Sem o campo, ficam as iniciais.
	v_teto_semente := privado.numero(v_mig, '{sementes_maximas_por_cultura}', 0)::int;
	if jsonb_typeof(v_faz -> 'sementes') = 'object' then
		select coalesce(jsonb_object_agg(chave,
			least(greatest(0, privado.numero(v_faz -> 'sementes', array[chave], 0)), v_teto_semente)::int), '{}'::jsonb)
		into v_sementes
		from jsonb_object_keys(privado.config('culturas')) as t(chave)
		where privado.numero(v_faz -> 'sementes', array[chave], 0) > 0;
	else
		v_sementes := f.sementes;
	end if;

	-- Terrenos: só os que existem e encostam na área, em qualquer ordem.
	if jsonb_typeof(v_faz -> 'terrenos') = 'array' then
		for v_volta in 1 .. 8 loop
			v_mudou := false;
			for v_candidato in
				select valor from jsonb_array_elements_text(v_faz -> 'terrenos') with ordinality as t(valor, ordem)
				where ordem <= 32 order by ordem
			loop
				if v_candidato <> all (v_terrenos)
					and exists (select 1 from privado.retangulos(array[v_candidato]))
					and privado.terreno_encosta(v_terrenos, v_candidato) then
					v_terrenos := v_terrenos || v_candidato;
					v_mudou := true;
				end if;
			end loop;
			exit when not v_mudou;
		end loop;
	end if;

	-- Tiles: dentro da área, um por casa. Plantio no futuro vira "agora".
	delete from public.casas where jogador_id = v_eu;
	if jsonb_typeof(v_faz -> 'casas') = 'array' then
		insert into public.casas (jogador_id, x, y, cultura, plantado_em)
		select distinct on (cx, cy) v_eu, cx, cy,
			case when privado.cultura(cultura) is not null then cultura end,
			case when privado.cultura(cultura) is not null
				then least(now(), to_timestamp(least(greatest(plantado, 0), 4102444800)::double precision)) end
		from (
			select privado.inteiro(valor, 'x') as cx, privado.inteiro(valor, 'y') as cy,
				valor ->> 'cultura' as cultura,
				privado.numero(valor, '{plantado_em}', 0) as plantado, ordem
			from jsonb_array_elements(v_faz -> 'casas') with ordinality as t(valor, ordem)
			where ordem <= 4000 and jsonb_typeof(valor) = 'object'
		) casas_do_save
		where cx is not null and cy is not null and privado.dentro_da_area(v_terrenos, cx, cy)
		order by cx, cy, ordem;
	end if;

	-- Depósito: nível dentro do que existe; lugar que caiba, como em
	-- Farm._acomodar_deposito.
	v_niveis_dep := greatest(1, coalesce(jsonb_array_length(
		case when jsonb_typeof(v_jogo #> '{economia,deposito,niveis}') = 'array'
			then v_jogo #> '{economia,deposito,niveis}' else '[]'::jsonb end), 0));
	v_dep_nivel := least(greatest(1, privado.numero(v_faz, '{deposito,nivel}', 1)), v_niveis_dep)::int;
	v_dep_x := coalesce(privado.inteiro(coalesce(v_faz -> 'deposito', '{}'::jsonb), 'x'), f.deposito_x);
	v_dep_y := coalesce(privado.inteiro(coalesce(v_faz -> 'deposito', '{}'::jsonb), 'y'), f.deposito_y);
	if v_tamanho[1] > 0 and v_tamanho[2] > 0
		and privado.deposito_cabe_em(v_eu, v_terrenos, v_dep_x, v_dep_y) <> '' then
		if privado.deposito_cabe_em(v_eu, v_terrenos, f.deposito_x, f.deposito_y) = '' then
			v_dep_x := f.deposito_x;
			v_dep_y := f.deposito_y;
			v_achou := true;
		else
			for r in
				select gx, gy
				from (select min(x0) as ax, min(y0) as ay, max(x1) as zx, max(y1) as zy from privado.retangulos(v_terrenos)) lim,
					generate_series(lim.ay, lim.zy - 1) as gy, generate_series(lim.ax, lim.zx - 1) as gx
				order by gy, gx
			loop
				if privado.deposito_cabe_em(v_eu, v_terrenos, r.gx, r.gy) = '' then
					v_dep_x := r.gx;
					v_dep_y := r.gy;
					v_achou := true;
					exit;
				end if;
			end loop;
		end if;
		if not v_achou then
			-- Sem lugar livre: fica no canto inicial e os tiles debaixo saem.
			v_dep_x := f.deposito_x;
			v_dep_y := f.deposito_y;
			delete from public.casas
			where jogador_id = v_eu
				and x >= v_dep_x and x < v_dep_x + v_tamanho[1] and y >= v_dep_y and y < v_dep_y + v_tamanho[2];
		end if;
	end if;

	-- Colheita guardada: só culturas que existem, até onde o depósito comporta.
	v_capacidade := privado.capacidade_do_deposito(v_dep_nivel);
	v_resto := case when v_capacidade > 0 then v_capacidade else 2000000000 end;
	if jsonb_typeof(v_faz -> 'colheita') = 'object' then
		for v_chave in select chave from jsonb_object_keys(privado.config('culturas')) as t(chave) order by chave loop
			v_quanto := least(greatest(0, privado.numero(v_faz -> 'colheita', array[v_chave], 0)), v_resto)::int;
			if v_quanto > 0 then
				v_colheita := v_colheita || jsonb_build_object(v_chave, v_quanto);
				v_resto := v_resto - v_quanto;
			end if;
		end loop;
	end if;

	-- Totais da vida da fazenda.
	foreach v_chave in array array['moedas_ganhas', 'colheitas', 'unidades_colhidas', 'unidades_vendidas', 'sementes_compradas'] loop
		if privado.numero(v_faz -> 'estatisticas', array[v_chave], 0) > 0 then
			v_estat := v_estat || jsonb_build_object(v_chave,
				trunc(least(privado.numero(v_faz -> 'estatisticas', array[v_chave], 0), 1000000000000)));
		end if;
	end loop;

	-- Histórico e ids de operação: entram no livro para que uma operação
	-- local repetida depois da migração não valha de novo.
	if jsonb_typeof(v_faz -> 'historico') = 'array' then
		for v_item in
			select valor from (
				select valor, ordem from jsonb_array_elements(v_faz -> 'historico') with ordinality as t(valor, ordem)
				order by ordem desc limit 120
			) ultimas order by ordem
		loop
			if jsonb_typeof(v_item) = 'object' and length(coalesce(v_item ->> 'id', '')) between 1 and 64
				and jsonb_typeof(v_item -> 'tipo') = 'string' then
				insert into public.operacoes (jogador_id, id_op, tipo, em, resultado)
				values (v_eu, v_item ->> 'id', 'migrado',
					least(now(), to_timestamp(least(greatest(privado.numero(v_item, '{em}', 0), 0), 4102444800)::double precision)),
					privado.aceita(jsonb_build_object('transacao', v_item - 'id' - 'em')))
				on conflict do nothing;
			end if;
		end loop;
	end if;
	if jsonb_typeof(v_faz -> 'operacoes') = 'array' then
		insert into public.operacoes (jogador_id, id_op, tipo, resultado)
		select v_eu, valor, 'migrado', privado.aceita()
		from (
			select valor, ordem from jsonb_array_elements_text(v_faz -> 'operacoes') with ordinality as t(valor, ordem)
			order by ordem desc limit 400
		) ultimas
		where length(valor) between 1 and 64
		order by ordem
		on conflict do nothing;
	end if;

	if jsonb_typeof(p_save -> 'sessao') = 'object' and octet_length((p_save -> 'sessao')::text) <= 16384 then
		update public.sessoes set dados = p_save -> 'sessao', atualizada_em = now() where jogador_id = v_eu;
	end if;

	update public.fazendas set
		moedas = v_moedas,
		nivel = v_nivel,
		xp = v_xp,
		sementes = v_sementes,
		colheita = v_colheita,
		terrenos = v_terrenos,
		deposito_nivel = v_dep_nivel,
		deposito_x = v_dep_x,
		deposito_y = v_dep_y,
		tiles_colocados = greatest(
			least(greatest(0, privado.numero(v_faz, '{tiles_colocados}', 0)), 1000000)::int,
			(select count(*)::int from public.casas where jogador_id = v_eu)),
		estatisticas = v_estat,
		save_local_migrado = true,
		revisao = revisao + 1,
		atualizada_em = now()
	where jogador_id = v_eu;
	update public.jogadores set ultima_atividade = now() where id = v_eu;
	return privado.aceita(jsonb_build_object('estado', privado.estado(v_eu)));
end;
$$;


-- ---------------------------------------------------------------------------
-- Recompensas concedidas pelo servidor
-- ---------------------------------------------------------------------------

-- Entrega moedas, Gemas, XP ou sementes a um jogador, com id único. Só o
-- papel service_role chama (uma Edge Function que validou a origem, por
-- exemplo o anúncio recompensado da Fase 3). O cliente nunca chama.
-- p_itens: {"moedas": 10, "gemas": 1, "xp": 5, "sementes": {"milho": 2}}
create function public.conceder_recompensa(p_jogador uuid, p_id text, p_origem text, p_itens jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	f public.fazendas;
	v_anterior jsonb;
	v_moedas int := coalesce(privado.inteiro(p_itens, 'moedas'), 0);
	v_gemas int := coalesce(privado.inteiro(p_itens, 'gemas'), 0);
	v_xp int := coalesce(privado.inteiro(p_itens, 'xp'), 0);
	v_sementes jsonb := '{}'::jsonb;
	v_chave text;
	v_quanto int;
	v_subiu int;
	v_resultado jsonb;
	v_revisao bigint;
begin
	if p_id is null or length(p_id) not between 1 and 64 then
		return privado.recusa('id_invalido');
	end if;
	select * into f from public.fazendas where jogador_id = p_jogador for update;
	if not found then
		return privado.recusa('sem_fazenda');
	end if;
	select resultado into v_anterior from public.operacoes where jogador_id = p_jogador and id_op = p_id;
	if found then
		return v_anterior || jsonb_build_object('repetida', true);
	end if;
	-- Valor presente que não é um inteiro razoável invalida a recompensa inteira.
	if jsonb_typeof(p_itens) is distinct from 'object' or v_moedas < 0 or v_gemas < 0 or v_xp < 0
		or (p_itens ? 'moedas' and privado.inteiro(p_itens, 'moedas') is null)
		or (p_itens ? 'gemas' and privado.inteiro(p_itens, 'gemas') is null)
		or (p_itens ? 'xp' and privado.inteiro(p_itens, 'xp') is null) then
		return privado.recusa('dados_invalidos');
	end if;
	if jsonb_typeof(p_itens -> 'sementes') = 'object' then
		for v_chave in select chave from jsonb_object_keys(p_itens -> 'sementes') as t(chave) loop
			v_quanto := privado.inteiro(p_itens -> 'sementes', v_chave);
			if v_quanto is null or v_quanto <= 0 or privado.cultura(v_chave) is null then
				return privado.recusa('dados_invalidos');
			end if;
			v_sementes := v_sementes || jsonb_build_object(v_chave, v_quanto);
		end loop;
	end if;

	update public.fazendas set moedas = moedas + v_moedas, gemas = gemas + v_gemas where jogador_id = p_jogador;
	for v_chave in select chave from jsonb_object_keys(v_sementes) as t(chave) loop
		update public.fazendas set sementes = privado.somar(sementes, v_chave, privado.quanto(v_sementes, v_chave))
		where jogador_id = p_jogador;
	end loop;
	v_subiu := privado.ganhar_xp(p_jogador, v_xp);
	v_resultado := privado.aceita(jsonb_build_object(
		'niveis_ganhos', v_subiu,
		'transacao', jsonb_build_object('tipo', 'recompensa', 'origem', coalesce(p_origem, ''),
			'moedas', v_moedas, 'gemas', v_gemas, 'xp', v_xp, 'sementes', v_sementes)));
	insert into public.operacoes (jogador_id, id_op, tipo, resultado) values (p_jogador, p_id, 'recompensa', v_resultado);
	update public.fazendas set revisao = revisao + 1, atualizada_em = now()
	where jogador_id = p_jogador returning revisao into v_revisao;
	return v_resultado || jsonb_build_object('revisao', v_revisao);
end;
$$;


-- ---------------------------------------------------------------------------
-- Quem pode chamar o quê
-- ---------------------------------------------------------------------------

-- Função nova não nasce aberta para todo mundo.
alter default privileges revoke execute on functions from public;
alter default privileges in schema public revoke execute on functions from anon, authenticated;

revoke execute on all functions in schema public from public, anon, authenticated;
revoke execute on all functions in schema privado from public, anon, authenticated;

-- O jogador que entrou (inclusive com conta anônima) chama só isto:
grant execute on function public.entrar() to authenticated;
grant execute on function public.estado_da_fazenda() to authenticated;
grant execute on function public.aplicar_operacao(text, text, jsonb) to authenticated;
grant execute on function public.aplicar_operacoes(jsonb) to authenticated;
grant execute on function public.definir_apelido(text) to authenticated;
grant execute on function public.salvar_sessao(jsonb) to authenticated;
grant execute on function public.migrar_save_local(jsonb) to authenticated;
grant execute on function public.pedir_amizade(text) to authenticated;
grant execute on function public.responder_amizade(uuid, boolean) to authenticated;
grant execute on function public.remover_amigo(uuid) to authenticated;
grant execute on function public.amigos() to authenticated;
grant execute on function public.visitar(uuid) to authenticated;
grant execute on function public.novidades() to authenticated;
grant execute on function public.marcar_ajudas_vistas() to authenticated;

-- Só o servidor (service_role) concede recompensa.
grant execute on function public.conceder_recompensa(uuid, text, text, jsonb) to service_role;

-- As políticas de RLS usam estas duas.
grant execute on function privado.sao_amigos(uuid, uuid) to authenticated;
grant execute on function privado.tem_vinculo(uuid, uuid) to authenticated;
