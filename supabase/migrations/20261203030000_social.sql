-- Fase 1B: amigos, visita, ajuda e presentes.
--
-- Todos os limites e valores vêm de data/social.json, publicado em
-- public.config_jogo (chave 'social').

-- ---------------------------------------------------------------------------
-- Apoio
-- ---------------------------------------------------------------------------

create function privado.social(p_caminho text[], p_padrao numeric) returns numeric
language sql stable set search_path = ''
as $$
	select privado.numero(privado.config('social'), p_caminho, p_padrao);
$$;

-- O dia dos limites diários vira à meia-noite do fuso configurado.
create function privado.dia_de_hoje() returns date
language sql stable set search_path = ''
as $$
	select (now() at time zone coalesce(privado.config('social') ->> 'fuso_do_dia', 'America/Sao_Paulo'))::date;
$$;

create function privado.uuid_ou_nulo(p_texto text) returns uuid
language sql immutable set search_path = ''
as $$
	select case when p_texto ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
		then p_texto::uuid else null end;
$$;

-- Quem está chamando. Sem sessão não há jogo.
create function privado.eu() returns uuid
language plpgsql stable set search_path = ''
as $$
declare
	v_uid uuid := auth.uid();
begin
	if v_uid is null then
		raise exception 'sem_sessao' using errcode = '28000';
	end if;
	return v_uid;
end;
$$;

create function privado.quantos_amigos(p_jogador uuid) returns int
language sql stable set search_path = ''
as $$
	select count(*)::int from public.amizades
	where aceita and p_jogador in (solicitante, destinatario);
$$;

-- Quantas ajudas o visitante ainda pode dar hoje: no total e nesta fazenda.
create function privado.ajudas_restantes(p_ajudante uuid, p_dono uuid) returns jsonb
language sql stable set search_path = ''
as $$
	select jsonb_build_object(
		'hoje', greatest(0, privado.social('{ajuda,por_dia}', 0)::int
			- (select count(*)::int from public.ajudas where ajudante = p_ajudante and dia = privado.dia_de_hoje())),
		'nesta_fazenda', greatest(0, privado.social('{ajuda,por_fazenda_por_dia}', 0)::int
			- (select count(*)::int from public.ajudas
				where ajudante = p_ajudante and dono = p_dono and dia = privado.dia_de_hoje()))
	);
$$;

create function privado.cartao_do_jogador(p_jogador uuid) returns jsonb
language sql stable set search_path = ''
as $$
	select jsonb_build_object(
		'id', j.id, 'apelido', coalesce(j.apelido, ''), 'nivel', coalesce(f.nivel, 1),
		'ultima_atividade', extract(epoch from j.ultima_atividade))
	from public.jogadores j
	left join public.fazendas f on f.jogador_id = j.id
	where j.id = p_jogador;
$$;


-- ---------------------------------------------------------------------------
-- Operações sociais (entram pelo mesmo caminho idempotente das outras)
-- ---------------------------------------------------------------------------

-- O visitante rega uma planta em crescimento do amigo: o tempo que falta cai
-- numa fração configurável. Quem ajuda ganha um pouco de XP.
create function privado.op_ajudar(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_dono uuid := privado.uuid_ou_nulo(d ->> 'dono');
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_casa public.casas;
	v_restante double precision;
	v_fracao double precision;
	v_reducao double precision;
	v_restantes jsonb;
	v_xp int;
	v_subiu int;
begin
	if v_dono is null or v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	if v_dono = f.jogador_id then
		return privado.recusa('voce_mesmo');
	end if;
	if not privado.sao_amigos(f.jogador_id, v_dono) then
		return privado.recusa('nao_sao_amigos');
	end if;
	select * into v_casa from public.casas where jogador_id = v_dono and x = v_x and y = v_y for update;
	if not found or v_casa.cultura is null then
		return privado.recusa('nada_plantado');
	end if;
	v_restante := extract(epoch from v_casa.plantado_em)
		+ privado.numero(privado.cultura(v_casa.cultura), '{tempo_crescimento_s}', 0)::double precision
		- extract(epoch from now());
	if v_restante <= 0 then
		return privado.recusa('ja_madura');
	end if;
	if v_casa.ajudas >= privado.social('{ajuda,por_planta}', 0)::int then
		return privado.recusa('planta_ja_ajudada');
	end if;
	v_restantes := privado.ajudas_restantes(f.jogador_id, v_dono);
	if (v_restantes ->> 'hoje')::int <= 0 then
		return privado.recusa('limite_diario');
	end if;
	if (v_restantes ->> 'nesta_fazenda')::int <= 0 then
		return privado.recusa('limite_da_fazenda');
	end if;

	v_fracao := least(1.0, greatest(0.0, privado.social('{ajuda,fracao_do_tempo_restante}', 0)::double precision));
	v_reducao := v_restante * v_fracao;
	v_xp := greatest(0, privado.social('{ajuda,xp}', 0)::int);
	update public.casas set plantado_em = plantado_em - make_interval(secs => v_reducao), ajudas = ajudas + 1
	where jogador_id = v_dono and x = v_x and y = v_y
	returning * into v_casa;
	insert into public.ajudas (ajudante, dono, x, y, cultura, segundos_reduzidos, xp, dia)
	values (f.jogador_id, v_dono, v_x, v_y, v_casa.cultura, v_reducao, v_xp, privado.dia_de_hoje());
	update public.fazendas set revisao = revisao + 1, atualizada_em = now() where jogador_id = v_dono;
	v_subiu := privado.ganhar_xp(f.jogador_id, v_xp);
	return privado.aceita(jsonb_build_object(
		'segundos_reduzidos', v_reducao, 'xp', v_xp, 'niveis_ganhos', v_subiu,
		'plantado_em', extract(epoch from v_casa.plantado_em),
		'restantes', privado.ajudas_restantes(f.jogador_id, v_dono),
		'transacao', jsonb_build_object('tipo', 'ajuda', 'dono', v_dono, 'cultura', v_casa.cultura, 'xp', v_xp)
	));
end;
$$;

-- Presente de sementes para um amigo. Não custa nada para quem envia.
create function privado.op_enviar_presente(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_amigo uuid := privado.uuid_ou_nulo(d ->> 'amigo');
	v_id text := d ->> 'cultura';
	v_cultura jsonb := privado.cultura(v_id);
	v_minimo int;
	v_quantidade int := greatest(1, privado.social('{presentes,sementes_por_presente}', 1)::int);
	v_hoje date := privado.dia_de_hoje();
	v_presente uuid;
begin
	if v_amigo is null then
		return privado.recusa('dados_invalidos');
	end if;
	if v_cultura is null then
		return privado.recusa('cultura_desconhecida');
	end if;
	if v_amigo = f.jogador_id then
		return privado.recusa('voce_mesmo');
	end if;
	if not privado.sao_amigos(f.jogador_id, v_amigo) then
		return privado.recusa('nao_sao_amigos');
	end if;
	-- Só dá para presentear semente que quem envia já liberou.
	v_minimo := greatest(1, privado.numero(v_cultura, '{nivel_minimo}', 1)::int);
	if f.nivel < v_minimo then
		return privado.recusa('nivel_baixo', jsonb_build_object('nivel', v_minimo));
	end if;
	if (select count(*) from public.presentes
		where remetente = f.jogador_id and destinatario = v_amigo and dia = v_hoje)
		>= privado.social('{presentes,por_amigo_por_dia}', 1)::int then
		return privado.recusa('presente_ja_enviado');
	end if;
	if (select count(*) from public.presentes where destinatario = v_amigo and recebido_em is null)
		>= privado.social('{presentes,caixa_limite}', 0)::int then
		return privado.recusa('caixa_cheia');
	end if;
	insert into public.presentes (remetente, destinatario, cultura, quantidade, dia)
	values (f.jogador_id, v_amigo, v_id, v_quantidade, v_hoje)
	returning id into v_presente;
	return privado.aceita(jsonb_build_object(
		'presente', v_presente, 'cultura', v_id, 'quantidade', v_quantidade,
		'transacao', jsonb_build_object('tipo', 'presente_enviado', 'amigo', v_amigo, 'cultura', v_id, 'quantidade', v_quantidade)
	));
end;
$$;

-- Tira o presente da caixa e põe as sementes na fazenda.
create function privado.op_receber_presente(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_id uuid := privado.uuid_ou_nulo(d ->> 'presente');
	v_presente public.presentes;
begin
	if v_id is null then
		return privado.recusa('dados_invalidos');
	end if;
	select * into v_presente from public.presentes
	where id = v_id and destinatario = f.jogador_id for update;
	if not found then
		return privado.recusa('presente_desconhecido');
	end if;
	if v_presente.recebido_em is not null then
		return privado.recusa('presente_ja_recebido');
	end if;
	update public.presentes set recebido_em = now() where id = v_id;
	-- Semente de cultura que saiu do jogo não entra, mas o presente sai da caixa.
	if privado.cultura(v_presente.cultura) is not null then
		update public.fazendas set sementes = privado.somar(sementes, v_presente.cultura, v_presente.quantidade)
		where jogador_id = f.jogador_id;
	end if;
	return privado.aceita(jsonb_build_object(
		'cultura', v_presente.cultura, 'quantidade', v_presente.quantidade, 'de', v_presente.remetente,
		'transacao', jsonb_build_object('tipo', 'presente_recebido', 'de', v_presente.remetente,
			'cultura', v_presente.cultura, 'quantidade', v_presente.quantidade)
	));
end;
$$;


-- ---------------------------------------------------------------------------
-- Amigos
-- ---------------------------------------------------------------------------

-- Aceita o pedido, conferindo o limite de amigos dos dois lados.
create function privado.aceitar_amizade(p_amizade public.amizades, p_eu uuid) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_maximo int := privado.social('{amigos,maximo}', 0)::int;
	v_outro uuid := case when p_amizade.solicitante = p_eu then p_amizade.destinatario else p_amizade.solicitante end;
begin
	if privado.quantos_amigos(p_eu) >= v_maximo then
		return privado.recusa('limite_de_amigos');
	end if;
	if privado.quantos_amigos(v_outro) >= v_maximo then
		return privado.recusa('limite_de_amigos_do_outro');
	end if;
	update public.amizades set aceita = true, aceita_em = now() where id = p_amizade.id;
	return privado.aceita(jsonb_build_object(
		'amizade', p_amizade.id, 'aceita', true, 'jogador', privado.cartao_do_jogador(v_outro)));
end;
$$;

-- Pede amizade pelo código de amigo ou pelo apelido. Se a outra pessoa já
-- tinha pedido, a amizade é aceita na hora.
create function public.pedir_amizade(p_quem text) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_texto text := btrim(coalesce(p_quem, ''));
	v_outro uuid;
	v_amizade public.amizades;
	v_limite int := privado.social('{amigos,pedidos_pendentes}', 0)::int;
begin
	if not exists (select 1 from public.jogadores where id = v_eu) then
		return privado.recusa('sem_fazenda');
	end if;
	if v_texto = '' or length(v_texto) > 64 then
		return privado.recusa('jogador_nao_encontrado');
	end if;
	select id into v_outro from public.jogadores where codigo_de_amigo = upper(v_texto);
	if v_outro is null then
		select id into v_outro from public.jogadores where lower(apelido) = lower(v_texto);
	end if;
	if v_outro is null then
		return privado.recusa('jogador_nao_encontrado');
	end if;
	if v_outro = v_eu then
		return privado.recusa('voce_mesmo');
	end if;
	-- Trava os dois jogadores, sempre na mesma ordem, para os limites valerem
	-- mesmo com pedidos simultâneos.
	perform 1 from public.jogadores where id in (v_eu, v_outro) order by id for update;

	select * into v_amizade from public.amizades
	where least(solicitante, destinatario) = least(v_eu, v_outro)
		and greatest(solicitante, destinatario) = greatest(v_eu, v_outro);
	if found then
		if v_amizade.aceita then
			return privado.recusa('ja_sao_amigos');
		end if;
		if v_amizade.solicitante = v_eu then
			return privado.recusa('pedido_ja_enviado');
		end if;
		return privado.aceitar_amizade(v_amizade, v_eu);
	end if;

	if privado.quantos_amigos(v_eu) >= privado.social('{amigos,maximo}', 0)::int then
		return privado.recusa('limite_de_amigos');
	end if;
	if (select count(*) from public.amizades where solicitante = v_eu and not aceita) >= v_limite then
		return privado.recusa('limite_de_pedidos');
	end if;
	if (select count(*) from public.amizades where destinatario = v_outro and not aceita) >= v_limite then
		return privado.recusa('limite_de_pedidos_do_outro');
	end if;
	insert into public.amizades (solicitante, destinatario) values (v_eu, v_outro)
	returning * into v_amizade;
	return privado.aceita(jsonb_build_object(
		'amizade', v_amizade.id, 'aceita', false, 'jogador', privado.cartao_do_jogador(v_outro)));
end;
$$;

-- Quem recebeu o pedido aceita ou recusa. Recusar apaga o pedido.
create function public.responder_amizade(p_amizade uuid, p_aceitar boolean) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_amizade public.amizades;
begin
	select * into v_amizade from public.amizades where id = p_amizade and destinatario = v_eu;
	if not found then
		return privado.recusa('pedido_desconhecido');
	end if;
	perform 1 from public.jogadores where id in (v_amizade.solicitante, v_amizade.destinatario) order by id for update;
	select * into v_amizade from public.amizades where id = p_amizade and destinatario = v_eu;
	if not found then
		return privado.recusa('pedido_desconhecido');
	end if;
	if v_amizade.aceita then
		return privado.recusa('ja_sao_amigos');
	end if;
	if coalesce(p_aceitar, false) then
		return privado.aceitar_amizade(v_amizade, v_eu);
	end if;
	delete from public.amizades where id = v_amizade.id;
	return privado.aceita(jsonb_build_object('amizade', v_amizade.id, 'aceita', false));
end;
$$;

-- Desfaz a amizade, ou cancela um pedido pendente em qualquer direção.
create function public.remover_amigo(p_jogador uuid) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
begin
	delete from public.amizades
	where least(solicitante, destinatario) = least(v_eu, p_jogador)
		and greatest(solicitante, destinatario) = greatest(v_eu, p_jogador);
	if not found then
		return privado.recusa('vinculo_inexistente');
	end if;
	return privado.aceita();
end;
$$;

-- Lista de amigos com nível e última atividade, mais os pedidos pendentes.
create function public.amigos() returns jsonb
language sql stable security definer set search_path = ''
as $$
	with eu as (select privado.eu() as id),
	vinculos as (
		select a.id as amizade, a.aceita, a.solicitante, a.criada_em,
			case when a.solicitante = eu.id then a.destinatario else a.solicitante end as outro
		from public.amizades a, eu
		where eu.id in (a.solicitante, a.destinatario)
	)
	select jsonb_build_object(
		'agora', extract(epoch from now()),
		'amigos', coalesce((
			select jsonb_agg(privado.cartao_do_jogador(v.outro) || jsonb_build_object(
				'amizade', v.amizade,
				'presente_enviado_hoje', exists (
					select 1 from public.presentes p
					where p.remetente = eu.id and p.destinatario = v.outro and p.dia = privado.dia_de_hoje()),
				'ajudas_restantes', privado.ajudas_restantes(eu.id, v.outro)
			) order by v.criada_em)
			from vinculos v where v.aceita), '[]'::jsonb),
		'pedidos_recebidos', coalesce((
			select jsonb_agg(privado.cartao_do_jogador(v.outro) || jsonb_build_object('amizade', v.amizade) order by v.criada_em)
			from vinculos v where not v.aceita and v.solicitante <> eu.id), '[]'::jsonb),
		'pedidos_enviados', coalesce((
			select jsonb_agg(privado.cartao_do_jogador(v.outro) || jsonb_build_object('amizade', v.amizade) order by v.criada_em)
			from vinculos v where not v.aceita and v.solicitante = eu.id), '[]'::jsonb)
	)
	from eu;
$$;


-- ---------------------------------------------------------------------------
-- Visita e novidades
-- ---------------------------------------------------------------------------

-- A fazenda do amigo em modo visita: só o que aparece no cenário. Moedas,
-- sementes, colheita guardada e histórico não entram.
create function public.visitar(p_dono uuid) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	f public.fazendas;
begin
	if p_dono is null or not privado.sao_amigos(v_eu, p_dono) then
		return privado.recusa('nao_sao_amigos');
	end if;
	select * into f from public.fazendas where jogador_id = p_dono;
	if not found then
		return privado.recusa('sem_fazenda');
	end if;
	return privado.aceita(jsonb_build_object(
		'agora', extract(epoch from now()),
		'dono', privado.cartao_do_jogador(p_dono),
		'revisao', f.revisao,
		'fazenda', jsonb_build_object(
			'nivel', f.nivel,
			'terrenos', to_jsonb(f.terrenos),
			'deposito', jsonb_build_object('nivel', f.deposito_nivel, 'x', f.deposito_x, 'y', f.deposito_y),
			'casas', coalesce((
				select jsonb_agg(jsonb_build_object(
					'x', c.x, 'y', c.y, 'cultura', coalesce(c.cultura, ''),
					'plantado_em', coalesce(extract(epoch from c.plantado_em), 0),
					'ajudas', c.ajudas) order by c.y, c.x)
				from public.casas c where c.jogador_id = p_dono), '[]'::jsonb)
		),
		'ajudas_restantes', privado.ajudas_restantes(v_eu, p_dono),
		'ajudas_por_planta', privado.social('{ajuda,por_planta}', 0)::int
	));
end;
$$;

-- O que aconteceu enquanto o dono estava fora: quem ajudou, presentes na
-- caixa e pedidos de amizade.
create function public.novidades() returns jsonb
language sql stable security definer set search_path = ''
as $$
	with eu as (select privado.eu() as id)
	select jsonb_build_object(
		'agora', extract(epoch from now()),
		'ajudas', coalesce((
			select jsonb_agg(jsonb_build_object(
				'id', a.id, 'de', privado.cartao_do_jogador(a.ajudante), 'cultura', a.cultura,
				'x', a.x, 'y', a.y, 'segundos_reduzidos', a.segundos_reduzidos,
				'em', extract(epoch from a.em)) order by a.em)
			from public.ajudas a where a.dono = eu.id and not a.vista_pelo_dono), '[]'::jsonb),
		'presentes', coalesce((
			select jsonb_agg(jsonb_build_object(
				'id', p.id, 'de', privado.cartao_do_jogador(p.remetente), 'cultura', p.cultura,
				'quantidade', p.quantidade, 'enviado_em', extract(epoch from p.enviado_em)) order by p.enviado_em)
			from public.presentes p where p.destinatario = eu.id and p.recebido_em is null), '[]'::jsonb),
		'pedidos_de_amizade', (
			select count(*) from public.amizades a where a.destinatario = eu.id and not a.aceita)
	)
	from eu;
$$;

-- O dono já viu quem ajudou: as ajudas saem das novidades.
create function public.marcar_ajudas_vistas() returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_quantas int;
begin
	update public.ajudas set vista_pelo_dono = true where dono = v_eu and not vista_pelo_dono;
	get diagnostics v_quantas = row_count;
	return privado.aceita(jsonb_build_object('quantas', v_quantas));
end;
$$;
