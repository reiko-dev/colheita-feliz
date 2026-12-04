-- Operação em produção: eventos de analytics, erros do cliente e as
-- consultas de acompanhamento (funil da primeira sessão, retenção, saúde).
--
-- Nada aqui mexe em regra, economia ou save. As tabelas novas ficam no esquema
-- `operacao`, que a API não expõe e o cliente não lê. O cliente só escreve
-- por duas funções com limites (registrar_eventos e registrar_erros). As
-- consultas de análise ficam no esquema `analise`, lidas pelo painel SQL do
-- Supabase ou pela service_role.

create schema if not exists operacao;
create schema if not exists analise;
revoke all on schema operacao from public;
revoke all on schema analise from public;
grant usage on schema operacao, analise to service_role;

-- Um evento de analytics vindo do jogo. O instante é o do servidor.
create table operacao.eventos (
	id bigint generated always as identity primary key,
	jogador_id uuid not null references public.jogadores (id) on delete cascade,
	sessao text not null check (length(sessao) between 1 and 64),
	nome text not null check (nome ~ '^[a-z0-9_]{1,40}$'),
	props jsonb not null default '{}'::jsonb check (pg_column_size(props) <= 2048),
	plataforma text not null default '' check (length(plataforma) <= 20),
	versao text not null default '' check (length(versao) <= 40),
	em timestamptz not null default now()
);
create index eventos_por_nome on operacao.eventos (nome, em);
create index eventos_do_jogador on operacao.eventos (jogador_id, em);

-- Um erro do cliente (script, motor, rede). O cliente já agrupa os repetidos
-- da mesma sessão e manda a contagem em `vezes`.
create table operacao.erros_cliente (
	id bigint generated always as identity primary key,
	jogador_id uuid not null references public.jogadores (id) on delete cascade,
	sessao text not null check (length(sessao) between 1 and 64),
	tipo text not null default 'erro' check (tipo in ('erro', 'aviso', 'script', 'shader', 'rede')),
	mensagem text not null check (length(mensagem) between 1 and 1000),
	origem text not null default '' check (length(origem) <= 300),
	pilha text not null default '' check (length(pilha) <= 4000),
	vezes int not null default 1 check (vezes between 1 and 100000),
	plataforma text not null default '' check (length(plataforma) <= 20),
	versao text not null default '' check (length(versao) <= 40),
	em timestamptz not null default now()
);
create index erros_por_dia on operacao.erros_cliente (em);
create index erros_do_jogador on operacao.erros_cliente (jogador_id, em);

-- Limites por jogador e por dia (UTC). Acima deles o lote é aceito em parte e
-- o resto é descartado em silêncio: analytics não pode virar caminho de abuso.
create table operacao.limites (
	chave text primary key,
	valor int not null
);
insert into operacao.limites (chave, valor) values
	('eventos_por_lote', 50),
	('eventos_por_dia', 3000),
	('erros_por_lote', 20),
	('erros_por_dia', 300),
	-- Dias que eventos e erros ficam guardados (operacao.limpar_antigos).
	('dias_guardados', 180);

create function operacao.limite(p_chave text) returns int
language sql stable security definer set search_path = ''
as $$
	select valor from operacao.limites where chave = p_chave;
$$;

create function operacao.texto(p_valor jsonb, p_tamanho int) returns text
language sql immutable set search_path = ''
as $$
	select left(coalesce(p_valor #>> '{}', ''), p_tamanho);
$$;


-- Registra um lote de eventos do jogador atual.
-- p_lote: {"sessao", "plataforma", "versao", "eventos": [{"nome", "props"}]}
-- Devolve {"ok": true, "aceitos": n}.
create function public.registrar_eventos(p_lote jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := auth.uid();
	v_sessao text := operacao.texto(p_lote -> 'sessao', 64);
	v_hoje int;
	v_cabe int;
	v_aceitos int := 0;
begin
	if v_eu is null then
		return jsonb_build_object('ok', false, 'motivo', 'sem_sessao');
	end if;
	if not exists (select 1 from public.jogadores where id = v_eu) then
		return jsonb_build_object('ok', false, 'motivo', 'sem_jogador');
	end if;
	if v_sessao = '' or jsonb_typeof(p_lote -> 'eventos') is distinct from 'array' then
		return jsonb_build_object('ok', false, 'motivo', 'lote_invalido');
	end if;

	select count(*) into v_hoje from operacao.eventos
	where jogador_id = v_eu and em >= date_trunc('day', now());
	v_cabe := least(operacao.limite('eventos_por_lote'), greatest(0, operacao.limite('eventos_por_dia') - v_hoje));

	with entrada as (
		select e.valor, e.ordem
		from jsonb_array_elements(p_lote -> 'eventos') with ordinality as e (valor, ordem)
		where jsonb_typeof(e.valor) = 'object'
			and coalesce(e.valor ->> 'nome', '') ~ '^[a-z0-9_]{1,40}$'
			and pg_column_size(coalesce(e.valor -> 'props', '{}'::jsonb)) <= 2048
			and jsonb_typeof(coalesce(e.valor -> 'props', '{}'::jsonb)) = 'object'
		order by e.ordem
		limit v_cabe
	), gravados as (
		insert into operacao.eventos (jogador_id, sessao, nome, props, plataforma, versao)
		select v_eu, v_sessao, valor ->> 'nome', coalesce(valor -> 'props', '{}'::jsonb),
			operacao.texto(p_lote -> 'plataforma', 20), operacao.texto(p_lote -> 'versao', 40)
		from entrada
		returning 1
	)
	select count(*) into v_aceitos from gravados;

	return jsonb_build_object('ok', true, 'aceitos', v_aceitos);
end;
$$;


-- Registra um lote de erros do cliente do jogador atual.
-- p_lote: {"sessao", "plataforma", "versao", "erros": [{"tipo", "mensagem", "origem", "pilha", "vezes"}]}
create function public.registrar_erros(p_lote jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := auth.uid();
	v_sessao text := operacao.texto(p_lote -> 'sessao', 64);
	v_hoje int;
	v_cabe int;
	v_aceitos int := 0;
begin
	if v_eu is null then
		return jsonb_build_object('ok', false, 'motivo', 'sem_sessao');
	end if;
	if not exists (select 1 from public.jogadores where id = v_eu) then
		return jsonb_build_object('ok', false, 'motivo', 'sem_jogador');
	end if;
	if v_sessao = '' or jsonb_typeof(p_lote -> 'erros') is distinct from 'array' then
		return jsonb_build_object('ok', false, 'motivo', 'lote_invalido');
	end if;

	select count(*) into v_hoje from operacao.erros_cliente
	where jogador_id = v_eu and em >= date_trunc('day', now());
	v_cabe := least(operacao.limite('erros_por_lote'), greatest(0, operacao.limite('erros_por_dia') - v_hoje));

	with entrada as (
		select e.valor, e.ordem
		from jsonb_array_elements(p_lote -> 'erros') with ordinality as e (valor, ordem)
		where jsonb_typeof(e.valor) = 'object' and operacao.texto(e.valor -> 'mensagem', 1000) <> ''
		order by e.ordem
		limit v_cabe
	), gravados as (
		insert into operacao.erros_cliente (jogador_id, sessao, tipo, mensagem, origem, pilha, vezes, plataforma, versao)
		select v_eu, v_sessao,
			case when valor ->> 'tipo' in ('erro', 'aviso', 'script', 'shader', 'rede') then valor ->> 'tipo' else 'erro' end,
			operacao.texto(valor -> 'mensagem', 1000),
			operacao.texto(valor -> 'origem', 300),
			operacao.texto(valor -> 'pilha', 4000),
			least(100000, greatest(1, case when jsonb_typeof(valor -> 'vezes') = 'number'
				then floor((valor ->> 'vezes')::numeric)::int else 1 end)),
			operacao.texto(p_lote -> 'plataforma', 20), operacao.texto(p_lote -> 'versao', 40)
		from entrada
		returning 1
	)
	select count(*) into v_aceitos from gravados;

	return jsonb_build_object('ok', true, 'aceitos', v_aceitos);
end;
$$;


-- Resumo para o monitor (.github/workflows/monitor.yml), só service_role.
-- Conta o que aconteceu nas últimas p_horas: jogadores ativos, operações,
-- erros do cliente e os erros mais frequentes.
create function public.resumo_da_operacao(p_horas int default 24) returns jsonb
language sql stable security definer set search_path = ''
as $$
	with janela as (select now() - make_interval(hours => greatest(1, least(p_horas, 720))) as desde)
	select jsonb_build_object(
		'horas', greatest(1, least(p_horas, 720)),
		'agora', now(),
		'jogadores_novos', (select count(*) from public.jogadores, janela where criado_em >= desde),
		'jogadores_ativos', (select count(*) from public.jogadores, janela where ultima_atividade >= desde),
		'operacoes', (select count(*) from public.operacoes, janela where em >= desde),
		'eventos', (select count(*) from operacao.eventos, janela where em >= desde),
		'erros', (select coalesce(sum(vezes), 0) from operacao.erros_cliente, janela where em >= desde),
		'jogadores_com_erro', (select count(distinct jogador_id) from operacao.erros_cliente, janela where em >= desde),
		'erros_mais_frequentes', coalesce((
			select jsonb_agg(jsonb_build_object('mensagem', mensagem, 'origem', origem, 'vezes', vezes, 'jogadores', jogadores) order by vezes desc)
			from (
				select mensagem, origem, sum(vezes) as vezes, count(distinct jogador_id) as jogadores
				from operacao.erros_cliente, janela where em >= desde
				group by mensagem, origem order by sum(vezes) desc limit 5
			) t
		), '[]'::jsonb)
	);
$$;

-- Apaga eventos e erros mais velhos que o limite `dias_guardados`. O monitor
-- chama uma vez por dia. Devolve quantas linhas saíram.
create function public.limpar_operacao_antiga() returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_limite timestamptz := now() - make_interval(days => operacao.limite('dias_guardados'));
	v_eventos int;
	v_erros int;
begin
	delete from operacao.eventos where em < v_limite;
	get diagnostics v_eventos = row_count;
	delete from operacao.erros_cliente where em < v_limite;
	get diagnostics v_erros = row_count;
	return jsonb_build_object('eventos', v_eventos, 'erros', v_erros);
end;
$$;


-- ---------------------------------------------------------------------------
-- Análise. O funil e a retenção saem do livro de operações, que o servidor
-- grava sozinho: valem mesmo para quem joga sem rede e sincroniza depois, e
-- não dependem do cliente mandar analytics.

-- Primeira vez de cada passo da primeira sessão, por jogador.
create view analise.primeiros_passos as
select
	j.id as jogador_id,
	j.criado_em as entrou_em,
	min(o.em) filter (where o.tipo = 'colocar_terra') as primeira_terra,
	min(o.em) filter (where o.tipo = 'plantar') as primeiro_plantio,
	min(o.em) filter (where o.tipo = 'colher') as primeira_colheita,
	min(o.em) filter (where o.tipo in ('vender', 'vender_tudo')) as primeira_venda,
	min(o.em) filter (where o.tipo = 'comprar_semente') as primeira_semente,
	min(o.em) filter (where o.tipo = 'comprar_terreno') as primeiro_terreno
from public.jogadores j
left join public.operacoes o on o.jogador_id = j.id
group by j.id, j.criado_em;

-- O funil por dia de entrada: quantos chegaram a cada passo.
create view analise.funil_primeira_sessao as
select
	date_trunc('day', entrou_em)::date as dia,
	count(*) as entraram,
	count(primeira_terra) as colocaram_terra,
	count(primeiro_plantio) as plantaram,
	count(primeira_colheita) as colheram,
	count(primeira_venda) as venderam,
	count(primeira_semente) as compraram_semente,
	count(primeiro_terreno) as compraram_terreno,
	-- Quem colheu na primeira hora: o "aha" do jogo.
	count(*) filter (where primeira_colheita < entrou_em + interval '1 hour') as colheram_na_primeira_hora
from analise.primeiros_passos
group by 1;

-- Dias em que cada jogador apareceu: operação aplicada ou evento de sessão.
create view analise.dias_ativos as
select jogador_id, date_trunc('day', em)::date as dia from public.operacoes
union
select jogador_id, date_trunc('day', em)::date as dia from operacao.eventos where nome = 'sessao_inicio';

-- Retenção clássica por coorte de entrada: D1, D7 e D30 (voltou exatamente
-- naquele dia depois de entrar).
create view analise.retencao as
select
	date_trunc('day', j.criado_em)::date as coorte,
	count(*) as jogadores,
	count(*) filter (where exists (select 1 from analise.dias_ativos d where d.jogador_id = j.id and d.dia = j.criado_em::date + 1)) as d1,
	count(*) filter (where exists (select 1 from analise.dias_ativos d where d.jogador_id = j.id and d.dia = j.criado_em::date + 7)) as d7,
	count(*) filter (where exists (select 1 from analise.dias_ativos d where d.jogador_id = j.id and d.dia = j.criado_em::date + 30)) as d30
from public.jogadores j
group by 1;

-- Jogadores ativos por dia.
create view analise.ativos_por_dia as
select dia, count(distinct jogador_id) as jogadores
from analise.dias_ativos group by dia;

-- Eventos do cliente por dia, nome e plataforma.
create view analise.eventos_por_dia as
select date_trunc('day', em)::date as dia, nome, plataforma, count(*) as vezes, count(distinct jogador_id) as jogadores
from operacao.eventos group by 1, 2, 3;

-- Erros do cliente por dia, agrupados por mensagem e versão.
create view analise.erros_por_dia as
select date_trunc('day', em)::date as dia, versao, plataforma, tipo, mensagem, origem,
	sum(vezes) as vezes, count(distinct jogador_id) as jogadores, max(em) as ultimo
from operacao.erros_cliente group by 1, 2, 3, 4, 5, 6;


-- Permissões. Como toda função nova do esquema public nasce liberada para os
-- papéis da API, fecha tudo e abre só o necessário.
revoke all on all tables in schema operacao from public, anon, authenticated;
revoke all on all tables in schema analise from public, anon, authenticated;
revoke execute on all functions in schema operacao from public, anon, authenticated;
revoke execute on function public.registrar_eventos(jsonb) from public, anon, authenticated;
revoke execute on function public.registrar_erros(jsonb) from public, anon, authenticated;
revoke execute on function public.resumo_da_operacao(int) from public, anon, authenticated;
revoke execute on function public.limpar_operacao_antiga() from public, anon, authenticated;

grant execute on function public.registrar_eventos(jsonb) to authenticated;
grant execute on function public.registrar_erros(jsonb) to authenticated;
grant execute on function public.resumo_da_operacao(int) to service_role;
grant execute on function public.limpar_operacao_antiga() to service_role;
grant select on all tables in schema analise to service_role;
grant select on all tables in schema operacao to service_role;
