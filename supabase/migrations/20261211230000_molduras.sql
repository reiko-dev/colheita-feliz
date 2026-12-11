-- Molduras do perfil (2026-12-11). Cosmético que o jogador ganha e equipa;
-- o servidor decide quem tem cada uma. Regras do Vitor:
--   - iniciante: todo jogador começa com ela;
--   - colheita: primeiro marco da conquista de colher ("moldura" no marco,
--     em data/missoes.json);
--   - natal: entrar no jogo durante o evento de Natal (jogo.molduras.eventos);
--   - lenda: terminar em 1º em qualquer ranking quando a Season fecha
--     (jogo.molduras.primeiro_no_ranking).
-- Desfazer: supabase/desfazer/molduras_desfazer.sql.

create table public.molduras_do_jogador (
	jogador_id uuid not null references public.jogadores (id) on delete cascade,
	moldura text not null,
	-- "conquista:colheitas", "evento:natal", "ranking:season:3:nivel"...
	origem text not null default '',
	ganha_em timestamptz not null default now(),
	primary key (jogador_id, moldura)
);
alter table public.molduras_do_jogador enable row level security;
revoke all on public.molduras_do_jogador from anon, authenticated;

alter table public.jogadores add column moldura text not null default 'iniciante';

-- As molduras que existem, na ordem da coleção.
create function privado.catalogo_de_molduras() returns jsonb
language sql stable set search_path = ''
as $$
	select case when jsonb_typeof(privado.config('jogo') #> '{molduras,catalogo}') = 'array'
		then privado.config('jogo') #> '{molduras,catalogo}' else '["iniciante"]'::jsonb end;
$$;

create function privado.moldura_inicial() returns text
language sql stable set search_path = ''
as $$
	select coalesce(nullif(privado.config('jogo') #>> '{molduras,inicial}', ''), 'iniciante');
$$;

-- As molduras do jogador: a inicial e as ganhas, na ordem do catálogo.
create function privado.molduras_de(p_jogador uuid) returns jsonb
language sql stable set search_path = ''
as $$
	select coalesce(jsonb_agg(c.id order by c.ordem), '[]'::jsonb)
	from jsonb_array_elements_text(privado.catalogo_de_molduras()) with ordinality as c(id, ordem)
	where c.id = privado.moldura_inicial()
		or exists (select 1 from public.molduras_do_jogador m where m.jogador_id = p_jogador and m.moldura = c.id);
$$;

-- A equipada, se o jogador ainda tem; senão, a inicial.
create function privado.moldura_de(p_jogador uuid) returns text
language sql stable set search_path = ''
as $$
	select case when privado.molduras_de(p_jogador) ? j.moldura then j.moldura else privado.moldura_inicial() end
	from public.jogadores j where j.id = p_jogador;
$$;

-- Dá a moldura ao jogador. Verdadeiro se ele ainda não tinha.
create function privado.dar_moldura(p_jogador uuid, p_moldura text, p_origem text) returns boolean
language plpgsql set search_path = ''
as $$
begin
	if coalesce(p_moldura, '') = '' or not privado.catalogo_de_molduras() ? p_moldura
		or p_moldura = privado.moldura_inicial()
		or not exists (select 1 from public.jogadores where id = p_jogador) then
		return false;
	end if;
	insert into public.molduras_do_jogador (jogador_id, moldura, origem)
	values (p_jogador, p_moldura, coalesce(p_origem, ''))
	on conflict (jogador_id, moldura) do nothing;
	return found;
end;
$$;

-- Equipa uma moldura que o jogador tem.
create function public.definir_moldura(p_moldura text) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
begin
	if coalesce(p_moldura, '') = '' or not privado.molduras_de(v_eu) ? p_moldura then
		return privado.recusa('moldura_desconhecida');
	end if;
	update public.jogadores set moldura = p_moldura where id = v_eu;
	return privado.aceita(jsonb_build_object('moldura', p_moldura, 'molduras', privado.molduras_de(v_eu)));
end;
$$;
revoke execute on function public.definir_moldura(text) from public, anon;
grant execute on function public.definir_moldura(text) to authenticated;

-- Evento ativo: quem entra no jogo durante a janela ganha a moldura.
create function privado.entregar_molduras_de_evento(p_jogador uuid) returns void
language plpgsql set search_path = ''
as $$
declare
	v_evento jsonb;
begin
	for v_evento in
		select e from jsonb_array_elements(case when jsonb_typeof(privado.config('jogo') #> '{molduras,eventos}') = 'array'
			then privado.config('jogo') #> '{molduras,eventos}' else '[]'::jsonb end) as t(e)
	loop
		begin
			if now() >= (v_evento ->> 'de')::timestamptz and now() < (v_evento ->> 'ate')::timestamptz then
				perform privado.dar_moldura(p_jogador, v_evento ->> 'moldura', 'evento:' || coalesce(v_evento ->> 'moldura', ''));
			end if;
		exception when others then
			-- Data mal escrita na configuração não derruba a entrada no jogo.
			null;
		end;
	end loop;
end;
$$;

-- Entrar no jogo e abrir a fazenda passam por renovar_missoes: é ali que o
-- evento confere o jogador.
alter function privado.renovar_missoes(uuid) rename to renovar_missoes_sem_molduras;
create function privado.renovar_missoes(p_jogador uuid) returns boolean
language plpgsql set search_path = ''
as $$
begin
	perform privado.entregar_molduras_de_evento(p_jogador);
	return privado.renovar_missoes_sem_molduras(p_jogador);
end;
$$;

-- Itens entregues aceitam "moldura".
alter function privado.entregar(uuid, jsonb, text, text, text) rename to entregar_sem_moldura;
create function privado.entregar(p_jogador uuid, p_itens jsonb, p_origem text, p_referencia text default '', p_tema text default '') returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_entregue jsonb := privado.entregar_sem_moldura(p_jogador, p_itens, p_origem, p_referencia, p_tema);
	v_moldura text := case when jsonb_typeof(p_itens) = 'object' then coalesce(p_itens ->> 'moldura', '') else '' end;
begin
	if v_moldura <> '' and v_entregue <> '{}'::jsonb then
		perform privado.dar_moldura(p_jogador, v_moldura, p_origem || case when p_referencia <> '' then ':' || p_referencia else '' end);
		v_entregue := v_entregue || jsonb_build_object('moldura', v_moldura);
	end if;
	return v_entregue;
end;
$$;

-- O marco da conquista pode trazer uma moldura.
alter function privado.op_resgatar_conquista(public.fazendas, jsonb) rename to op_resgatar_conquista_sem_moldura;
create function privado.op_resgatar_conquista(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_resultado jsonb := privado.op_resgatar_conquista_sem_moldura(f, d);
	v_moldura text;
begin
	if coalesce((v_resultado ->> 'ok')::boolean, false) then
		select c #>> array['marcos', ((v_resultado ->> 'marco')::int - 1)::text, 'moldura'] into v_moldura
		from jsonb_array_elements(coalesce(privado.config('missoes') -> 'conquistas', '[]'::jsonb)) as t(c)
		where c ->> 'id' = d ->> 'conquista' limit 1;
		if coalesce(v_moldura, '') <> '' then
			perform privado.dar_moldura(f.jogador_id, v_moldura, 'conquista:' || (d ->> 'conquista'));
			v_resultado := v_resultado || jsonb_build_object('moldura', v_moldura);
		end if;
	end if;
	return v_resultado;
end;
$$;

-- Quando a Season fecha, o 1º de cada ranking ganha a moldura de campeão:
-- o placar da Season e, de cada métrica, o geral e o da Season.
alter function privado.encerrar_seasons() rename to encerrar_seasons_sem_molduras;
create function privado.encerrar_seasons() returns int
language plpgsql set search_path = ''
as $$
declare
	v_moldura text := coalesce(nullif(privado.config('jogo') #>> '{molduras,primeiro_no_ranking}', ''), '');
	v_abertas int[];
	v_fechadas int;
	v_numero int;
	v_linha record;
begin
	select coalesce(array_agg(numero), '{}') into v_abertas
	from public.seasons where termina_em <= now() and encerrada_em is null;
	v_fechadas := privado.encerrar_seasons_sem_molduras();
	if v_moldura = '' then
		return v_fechadas;
	end if;
	for v_numero in
		select numero from public.seasons where numero = any (v_abertas) and encerrada_em is not null
	loop
		for v_linha in
			select s.jogador_id from public.season_jogadores s
			where s.season = v_numero and s.posicao_final = 1
		loop
			perform privado.dar_moldura(v_linha.jogador_id, v_moldura, 'ranking:season:' || v_numero);
		end loop;
		for v_linha in
			select distinct on (p.metrica, p.periodo) p.jogador_id, p.metrica, p.periodo
			from public.placares p
			where (p.periodo = 'geral' or p.periodo = 'season:' || v_numero) and p.valor > 0
			order by p.metrica, p.periodo, p.valor desc, p.atualizado_em, p.jogador_id
		loop
			perform privado.dar_moldura(v_linha.jogador_id, v_moldura,
				'ranking:season:' || v_numero || ':' || v_linha.metrica || ':' || v_linha.periodo);
		end loop;
	end loop;
	return v_fechadas;
end;
$$;

-- O estado da fazenda leva as molduras do jogador e a equipada.
alter function privado.estado(uuid) rename to estado_sem_molduras;
create function privado.estado(p_jogador uuid) returns jsonb
language sql stable set search_path = ''
as $$
	select case when e.estado is null or jsonb_typeof(e.estado -> 'jogador') <> 'object' then e.estado else
		jsonb_set(jsonb_set(e.estado, '{jogador,molduras}', privado.molduras_de(p_jogador)),
			'{jogador,moldura}', to_jsonb(coalesce(privado.moldura_de(p_jogador), privado.moldura_inicial())))
	end
	from (select privado.estado_sem_molduras(p_jogador) as estado) e;
$$;

-- Quem vê o cartão do jogador (amigos, visita) vê a moldura dele.
alter function privado.cartao_do_jogador(uuid) rename to cartao_do_jogador_sem_moldura;
create function privado.cartao_do_jogador(p_jogador uuid) returns jsonb
language sql stable set search_path = ''
as $$
	select privado.cartao_do_jogador_sem_moldura(p_jogador)
		|| jsonb_build_object('moldura', coalesce(privado.moldura_de(p_jogador), privado.moldura_inicial()));
$$;

revoke execute on function privado.catalogo_de_molduras(), privado.moldura_inicial(), privado.molduras_de(uuid),
	privado.moldura_de(uuid), privado.dar_moldura(uuid, text, text), privado.entregar_molduras_de_evento(uuid)
	from public, anon, authenticated;
