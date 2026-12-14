-- Pedir material aos amigos (Vitor, 2026-12-13), como o "Pedir mais" da Mini
-- Fazenda: o jogador pede um material da obra (um pedido por material por
-- dia) e cada amigo pode mandar uma vez, de graça. O que o amigo manda chega
-- como presente (cultura vazia, só material), recebido pela operação de
-- sempre (receber_presente). Números em data/social.json ("pedidos").

create table public.pedidos_de_material (
	id uuid primary key default gen_random_uuid(),
	jogador uuid not null references public.jogadores (id) on delete cascade,
	material text not null,
	dia date not null,
	criado_em timestamptz not null default now(),
	unique (jogador, material, dia)
);
create index pedidos_de_material_do_dia on public.pedidos_de_material (dia, jogador);
alter table public.pedidos_de_material enable row level security;
create policy "pedidos de material: os meus e os dos amigos" on public.pedidos_de_material
	for select to authenticated
	using ((select auth.uid()) = jogador or privado.sao_amigos((select auth.uid()), jogador));
revoke all on public.pedidos_de_material from anon, authenticated;
grant select on public.pedidos_de_material to authenticated;

-- O presente que atende um pedido: só material, sem semente.
alter table public.presentes
	add column pedido uuid references public.pedidos_de_material (id) on delete set null;
alter table public.presentes drop constraint presentes_quantidade_check;
alter table public.presentes add constraint presentes_quantidade_check check (quantidade >= 0);
create unique index presentes_um_por_pedido on public.presentes (pedido, remetente) where pedido is not null;

-- Pede aos amigos um material de obra. Um pedido por material por dia.
create function public.pedir_material(p_material text) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_dados jsonb := privado.material(coalesce(p_material, ''));
	v_nivel int;
	v_minimo int;
	v_pedido uuid;
begin
	select nivel into v_nivel from public.fazendas where jogador_id = v_eu;
	if not found then
		return privado.recusa('sem_fazenda');
	end if;
	if v_dados is null then
		return privado.recusa('material_desconhecido');
	end if;
	v_minimo := greatest(1, privado.numero(v_dados, '{nivel_minimo}', 1)::int);
	if v_nivel < v_minimo then
		return privado.recusa('nivel_baixo', jsonb_build_object('nivel', v_minimo));
	end if;
	insert into public.pedidos_de_material (jogador, material, dia)
	values (v_eu, p_material, privado.dia_de_hoje())
	on conflict (jogador, material, dia) do nothing
	returning id into v_pedido;
	if v_pedido is null then
		return privado.recusa('pedido_ja_feito');
	end if;
	return privado.aceita(jsonb_build_object('pedido', v_pedido, 'material', p_material));
end;
$$;

-- O amigo atende o pedido: manda o material, de graça, uma vez por pedido.
create function public.mandar_material(p_pedido uuid) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_pedido public.pedidos_de_material;
	v_quantidade int := greatest(1, privado.social('{pedidos,material_por_resposta}', 1)::int);
	v_presente uuid;
begin
	if not exists (select 1 from public.jogadores where id = v_eu) then
		return privado.recusa('sem_fazenda');
	end if;
	select * into v_pedido from public.pedidos_de_material where id = p_pedido for update;
	if not found then
		return privado.recusa('pedido_desconhecido');
	end if;
	if v_pedido.jogador = v_eu then
		return privado.recusa('voce_mesmo');
	end if;
	if not privado.sao_amigos(v_eu, v_pedido.jogador) then
		return privado.recusa('nao_sao_amigos');
	end if;
	if v_pedido.dia <> privado.dia_de_hoje() then
		return privado.recusa('pedido_vencido');
	end if;
	if privado.material(v_pedido.material) is null then
		return privado.recusa('material_desconhecido');
	end if;
	if exists (select 1 from public.presentes where pedido = v_pedido.id and remetente = v_eu) then
		return privado.recusa('pedido_ja_atendido');
	end if;
	if (select count(*) from public.presentes where pedido = v_pedido.id)
		>= privado.social('{pedidos,respostas_por_pedido}', 0)::int then
		return privado.recusa('pedido_completo');
	end if;
	if (select count(*) from public.presentes where destinatario = v_pedido.jogador and recebido_em is null)
		>= privado.social('{presentes,caixa_limite}', 0)::int then
		return privado.recusa('caixa_cheia');
	end if;
	insert into public.presentes (remetente, destinatario, cultura, quantidade, dia, material, material_quantidade, pedido)
	values (v_eu, v_pedido.jogador, '', 0, privado.dia_de_hoje(), v_pedido.material, v_quantidade, v_pedido.id)
	returning id into v_presente;
	return privado.aceita(jsonb_build_object(
		'presente', v_presente, 'material', v_pedido.material, 'material_quantidade', v_quantidade,
		'para', privado.cartao_do_jogador(v_pedido.jogador)));
end;
$$;

grant execute on function public.pedir_material(text) to authenticated;
grant execute on function public.mandar_material(uuid) to authenticated;

-- Presente comum: o limite por amigo por dia não conta o material que atende
-- um pedido.
create or replace function privado.op_enviar_presente(f public.fazendas, d jsonb) returns jsonb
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
	v_material text := coalesce(d ->> 'material', '');
	v_quanto_material int := 0;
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
	-- O material de obra que vai junto com as sementes, se quem envia escolheu um.
	if v_material <> '' then
		if privado.material(v_material) is null then
			return privado.recusa('material_desconhecido');
		end if;
		if f.nivel < greatest(1, privado.numero(privado.material(v_material), '{nivel_minimo}', 1)::int) then
			return privado.recusa('nivel_baixo', jsonb_build_object(
				'nivel', greatest(1, privado.numero(privado.material(v_material), '{nivel_minimo}', 1)::int)));
		end if;
		v_quanto_material := greatest(0, privado.social('{presentes,materiais_por_presente}', 0)::int);
		if v_quanto_material = 0 then
			v_material := '';
		end if;
	end if;
	if (select count(*) from public.presentes
		where remetente = f.jogador_id and destinatario = v_amigo and dia = v_hoje and pedido is null)
		>= privado.social('{presentes,por_amigo_por_dia}', 1)::int then
		return privado.recusa('presente_ja_enviado');
	end if;
	if (select count(*) from public.presentes where destinatario = v_amigo and recebido_em is null)
		>= privado.social('{presentes,caixa_limite}', 0)::int then
		return privado.recusa('caixa_cheia');
	end if;
	insert into public.presentes (remetente, destinatario, cultura, quantidade, dia, material, material_quantidade)
	values (f.jogador_id, v_amigo, v_id, v_quantidade, v_hoje, v_material, v_quanto_material)
	returning id into v_presente;
	return privado.aceita(jsonb_build_object(
		'presente', v_presente, 'cultura', v_id, 'quantidade', v_quantidade,
		'material', v_material, 'material_quantidade', v_quanto_material,
		'transacao', jsonb_build_object('tipo', 'presente_enviado', 'amigo', v_amigo, 'cultura', v_id, 'quantidade', v_quantidade)
	));
end;
$$;

create or replace function public.amigos() returns jsonb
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
					where p.remetente = eu.id and p.destinatario = v.outro and p.dia = privado.dia_de_hoje() and p.pedido is null),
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

create or replace function public.novidades() returns jsonb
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
				'quantidade', p.quantidade, 'material', p.material, 'material_quantidade', p.material_quantidade, 'enviado_em', extract(epoch from p.enviado_em)) order by p.enviado_em)
			from public.presentes p where p.destinatario = eu.id and p.recebido_em is null), '[]'::jsonb),
		'pedidos_de_amizade', (
			select count(*) from public.amizades a where a.destinatario = eu.id and not a.aceita),
		-- Pedidos de material de hoje dos amigos que eu ainda não atendi e que
		-- ainda aceitam resposta.
		'pedidos_de_material', coalesce((
			select jsonb_agg(jsonb_build_object(
				'id', pm.id, 'de', privado.cartao_do_jogador(pm.jogador), 'material', pm.material,
				'criado_em', extract(epoch from pm.criado_em)) order by pm.criado_em)
			from public.pedidos_de_material pm
			where pm.dia = privado.dia_de_hoje() and pm.jogador <> eu.id
				and privado.sao_amigos(eu.id, pm.jogador)
				and not exists (select 1 from public.presentes p where p.pedido = pm.id and p.remetente = eu.id)
				and (select count(*) from public.presentes p where p.pedido = pm.id)
					< privado.social('{pedidos,respostas_por_pedido}', 0)::int), '[]'::jsonb),
		-- Os materiais que eu já pedi hoje (o botão Pedir fica desligado).
		'meus_pedidos_de_hoje', coalesce((
			select jsonb_agg(pm.material order by pm.material)
			from public.pedidos_de_material pm where pm.jogador = eu.id and pm.dia = privado.dia_de_hoje()), '[]'::jsonb)
	)
	from eu;
$$;
