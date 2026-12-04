-- Ferramentas dos testes de servidor. Tudo fica no esquema `teste`, que só
-- existe no banco de teste.

create schema teste;
grant usage on schema teste to anon, authenticated, service_role;

create table teste.resultados (
	id serial primary key,
	descricao text not null,
	passou boolean not null
);

create table teste.jogadores (
	nome text primary key,
	id uuid not null
);

-- Registra uma verificação. Condição nula conta como falha.
create function teste.confere(p_condicao boolean, p_descricao text) returns void
language plpgsql security definer set search_path = ''
as $$
begin
	insert into teste.resultados (descricao, passou) values (p_descricao, coalesce(p_condicao, false));
	if not coalesce(p_condicao, false) then
		raise warning 'FALHOU: %', p_descricao;
	end if;
end;
$$;

-- Compara dois valores como texto e mostra os dois na falha.
create function teste.igual(p_obtido text, p_esperado text, p_descricao text) returns void
language plpgsql security definer set search_path = ''
as $$
begin
	insert into teste.resultados (descricao, passou)
	values (p_descricao, p_obtido is not distinct from p_esperado);
	if p_obtido is distinct from p_esperado then
		raise warning 'FALHOU: % (esperado %, veio %)', p_descricao, coalesce(p_esperado, 'null'), coalesce(p_obtido, 'null');
	end if;
end;
$$;

-- Passa se o comando for barrado por falta de permissão (ou pela RLS).
create function teste.barrado(p_sql text, p_descricao text) returns void
language plpgsql set search_path = ''
as $$
begin
	begin
		execute p_sql;
	exception when insufficient_privilege then
		perform teste.confere(true, p_descricao);
		return;
	end;
	perform teste.confere(false, p_descricao || ' (o comando passou)');
end;
$$;

-- Quantas linhas a consulta devolve para o papel atual.
create function teste.linhas(p_sql text) returns int
language plpgsql set search_path = ''
as $$
declare
	v_total int;
begin
	execute 'select count(*) from (' || p_sql || ') as consulta' into v_total;
	return v_total;
end;
$$;

-- Cria um usuário (como o Supabase Auth faria) e guarda o id pelo nome.
create function teste.novo_jogador(p_nome text) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
	v_id uuid;
begin
	insert into auth.users default values returning id into v_id;
	insert into teste.jogadores (nome, id) values (p_nome, v_id);
	return v_id;
end;
$$;

create function teste.id(p_nome text) returns uuid
language sql stable security definer set search_path = ''
as $$
	select id from teste.jogadores where nome = p_nome;
$$;

-- A partir daqui as chamadas valem como se viessem deste jogador (auth.uid()).
-- Nome vazio = ninguém entrou.
create function teste.sou(p_nome text) returns void
language plpgsql security definer set search_path = ''
as $$
begin
	if coalesce(p_nome, '') = '' then
		perform set_config('request.jwt.claims', '', false);
	else
		perform set_config('request.jwt.claims',
			jsonb_build_object('sub', teste.id(p_nome), 'role', 'authenticated')::text, false);
	end if;
end;
$$;

-- Aplica uma operação com um id novo, como o jogador atual.
create function teste.op(p_tipo text, p_dados jsonb default '{}'::jsonb) returns jsonb
language sql set search_path = ''
as $$
	select public.aplicar_operacao(gen_random_uuid()::text, p_tipo, p_dados);
$$;

-- Faz o tempo passar para as plantações de um jogador: adianta o plantio.
create function teste.passar_tempo(p_nome text, p_segundos double precision) returns void
language sql security definer set search_path = ''
as $$
	update public.casas set plantado_em = plantado_em - make_interval(secs => p_segundos)
	where jogador_id = teste.id(p_nome) and plantado_em is not null;
$$;

-- A linha da fazenda de um jogador, lida por fora da RLS.
create function teste.fazenda(p_nome text) returns public.fazendas
language sql stable security definer set search_path = ''
as $$
	select * from public.fazendas where jogador_id = teste.id(p_nome);
$$;

-- Impressão digital de todas as tabelas do jogo, lida por fora da RLS. Se
-- nada mudou no banco, a foto é a mesma.
create function teste.foto() returns text
language sql stable security definer set search_path = ''
as $$
	select md5(concat_ws('|',
		(select string_agg(to_jsonb(t)::text, ',' order by t.jogador_id) from public.fazendas t),
		(select string_agg(to_jsonb(t)::text, ',' order by t.jogador_id, t.x, t.y) from public.casas t),
		(select string_agg(to_jsonb(t)::text, ',' order by t.jogador_id, t.id_op) from public.operacoes t),
		(select string_agg(to_jsonb(t)::text, ',' order by t.id) from public.jogadores t),
		(select string_agg(to_jsonb(t)::text, ',' order by t.jogador_id) from public.sessoes t),
		(select string_agg(to_jsonb(t)::text, ',' order by t.id) from public.amizades t),
		(select string_agg(to_jsonb(t)::text, ',' order by t.id) from public.ajudas t),
		(select string_agg(to_jsonb(t)::text, ',' order by t.id) from public.presentes t),
		(select string_agg(to_jsonb(t)::text, ',' order by t.jogador_id, t.semana) from public.contribuicoes t)
	));
$$;

-- Aplica a mesma operação duas vezes com o mesmo id, como o jogador atual, e
-- confere que a segunda volta como repetida, com o resultado original, sem
-- mudar nada no banco. Devolve o resultado da primeira.
create function teste.duas_vezes(p_id text, p_tipo text, p_dados jsonb, p_descricao text) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	r1 jsonb;
	r2 jsonb;
	v_antes text;
begin
	r1 := public.aplicar_operacao(p_id, p_tipo, p_dados);
	perform teste.igual(r1 ->> 'ok', 'true', p_descricao || ': a primeira vez é aplicada');
	v_antes := teste.foto();
	r2 := public.aplicar_operacao(p_id, p_tipo, p_dados);
	perform teste.igual(r2 ->> 'repetida', 'true', p_descricao || ': a segunda vez volta como repetida');
	perform teste.igual((r2 - 'repetida')::text, (r1 - 'revisao' - 'agora')::text,
		p_descricao || ': a repetida traz o resultado original');
	perform teste.igual(teste.foto(), v_antes, p_descricao || ': a repetida não muda nada no banco');
	return r1;
end;
$$;

grant execute on all functions in schema teste to anon, authenticated, service_role;
