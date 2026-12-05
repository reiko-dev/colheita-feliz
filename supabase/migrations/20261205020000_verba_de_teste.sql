-- Verba de teste: um botão nas Opções que dá 1 milhão de moedas (ou Gemas,
-- ou um nível) para quem está testando a loja na prévia.
--
-- Segurança: o servidor continua autoritativo. Só ganha quem está na lista
-- privado.testadores, que o cliente não lê nem escreve. A lista é preenchida
-- à mão no SQL Editor (privado.liberar_testador) e cada liberação vence
-- sozinha (30 dias por padrão). Banco novo nasce com a lista vazia, então em
-- produção o botão não existe para ninguém. Antes de abrir ao público, rodar
-- `delete from privado.testadores;` (está em PENDENCIAS.md).

create table privado.testadores (
	jogador_id uuid primary key references public.jogadores (id) on delete cascade,
	nota text not null default '' check (length(nota) <= 200),
	liberado_em timestamptz not null default now(),
	ate timestamptz not null default now() + interval '30 days'
);
alter table privado.testadores enable row level security;

-- O que cada botão entrega. Nível = o XP que falta para o próximo.
create function privado.pacote_de_teste(p_pacote text, p_nivel int, p_xp int) returns jsonb
language sql stable set search_path = ''
as $$
	select case p_pacote
		when 'moedas' then '{"moedas": 1000000}'::jsonb
		when 'gemas' then '{"gemas": 10000}'::jsonb
		when 'nivel' then case when p_nivel < privado.nivel_maximo()
			then jsonb_build_object('xp', greatest(1, privado.xp_para_subir(p_nivel) - p_xp)) end
	end;
$$;

create function privado.e_testador(p_jogador uuid) returns boolean
language sql stable set search_path = ''
as $$
	select exists (select 1 from privado.testadores where jogador_id = p_jogador and ate > now());
$$;

-- O jogo pergunta ao abrir as Opções: mostra a seção de testes só com `true`.
create function public.sou_testador() returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
	v_ate timestamptz;
begin
	select ate into v_ate from privado.testadores where jogador_id = privado.eu() and ate > now();
	if not found then
		return privado.aceita(jsonb_build_object('testador', false));
	end if;
	return privado.aceita(jsonb_build_object('testador', true, 'ate', extract(epoch from v_ate)::bigint));
end;
$$;

-- Entrega um pacote de teste. p_pacote: 'moedas', 'gemas' ou 'nivel'.
create function public.verba_de_teste(p_pacote text) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	f public.fazendas;
	v_itens jsonb;
	v_entregue jsonb;
	v_revisao bigint;
begin
	if not privado.e_testador(v_eu) then
		return privado.recusa('nao_e_testador');
	end if;
	select * into f from public.fazendas where jogador_id = v_eu for update;
	if not found then
		return privado.recusa('sem_fazenda');
	end if;
	if p_pacote not in ('moedas', 'gemas', 'nivel') then
		return privado.recusa('pacote_invalido');
	end if;
	v_itens := privado.pacote_de_teste(p_pacote, f.nivel, f.xp);
	if v_itens is null then
		return privado.recusa('nivel_maximo');
	end if;
	v_entregue := privado.entregar(v_eu, v_itens, 'teste', p_pacote);
	update public.fazendas set revisao = revisao + 1, atualizada_em = now()
	where jogador_id = v_eu returning revisao into v_revisao;
	return privado.aceita(jsonb_build_object('pacote', p_pacote, 'entregue', v_entregue, 'revisao', v_revisao));
end;
$$;

-- Libera um testador pelo e-mail da conta ou pelo código de amigo (janela
-- Amigos). Só roda no SQL Editor (postgres). Exemplos:
--   select privado.liberar_testador('voce@exemplo.com');
--   select privado.liberar_testador('ABCD2345', 'celular do Vitor', 60);
create function privado.liberar_testador(p_quem text, p_nota text default '', p_dias int default 30) returns text
language plpgsql security definer set search_path = ''
as $$
declare
	v_id uuid;
	v_quem text := btrim(coalesce(p_quem, ''));
begin
	if p_dias is null or p_dias not between 1 and 365 then
		raise exception 'p_dias precisa ficar entre 1 e 365';
	end if;
	select u.id into v_id from auth.users u join public.jogadores j on j.id = u.id
	where lower(u.email) = lower(v_quem);
	if v_id is null then
		select id into v_id from public.jogadores where codigo_de_amigo = upper(v_quem);
	end if;
	if v_id is null then
		return 'Ninguém encontrado com "' || v_quem || '". Entre no jogo uma vez com essa conta e tente de novo.';
	end if;
	insert into privado.testadores (jogador_id, nota, ate)
	values (v_id, left(coalesce(p_nota, ''), 200), now() + make_interval(days => p_dias))
	on conflict (jogador_id) do update set nota = excluded.nota, ate = excluded.ate, liberado_em = now();
	return 'Liberado até ' || to_char((now() + make_interval(days => p_dias)) at time zone 'America/Sao_Paulo', 'DD/MM/YYYY HH24:MI')
		|| ' (horário de Brasília). Feche e abra as Opções no jogo.';
end;
$$;

create function privado.tirar_testador(p_quem text) returns text
language plpgsql security definer set search_path = ''
as $$
declare
	v_quantos int;
	v_quem text := btrim(coalesce(p_quem, ''));
begin
	delete from privado.testadores t
	where t.jogador_id in (
		select u.id from auth.users u where lower(u.email) = lower(v_quem)
		union
		select j.id from public.jogadores j where j.codigo_de_amigo = upper(v_quem));
	get diagnostics v_quantos = row_count;
	return case when v_quantos > 0 then 'Removido.' else 'Não estava na lista.' end;
end;
$$;

revoke execute on function privado.pacote_de_teste(text, int, int) from public, anon, authenticated;
revoke execute on function privado.e_testador(uuid) from public, anon, authenticated;
revoke execute on function privado.liberar_testador(text, text, int) from public, anon, authenticated, service_role;
revoke execute on function privado.tirar_testador(text) from public, anon, authenticated, service_role;
revoke execute on function public.sou_testador() from public, anon;
revoke execute on function public.verba_de_teste(text) from public, anon;
grant execute on function public.sou_testador() to authenticated;
grant execute on function public.verba_de_teste(text) to authenticated;
