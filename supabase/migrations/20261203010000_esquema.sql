-- Fase 1B: tabelas, RLS e permissões.
--
-- Regra geral: o cliente só LÊ as tabelas (o que é dele e, onde faz sentido,
-- o que é de um amigo). Toda escrita passa pelas funções de servidor
-- (migrações seguintes). Por isso não existe política de insert, update ou
-- delete para o cliente.

create schema if not exists privado;
revoke all on schema privado from public;

-- Configuração de economia publicada a partir de data/ (tools/publicar_config.py).
create table public.config_jogo (
	chave text primary key check (chave in ('jogo', 'culturas', 'social')),
	dados jsonb not null,
	hash text not null,
	publicado_em timestamptz not null default now()
);

create table public.jogadores (
	id uuid primary key references auth.users (id) on delete cascade,
	apelido text,
	codigo_de_amigo text not null unique,
	ultima_atividade timestamptz not null default now(),
	criado_em timestamptz not null default now()
);
create unique index jogadores_apelido_unico on public.jogadores (lower(apelido));

create table public.fazendas (
	jogador_id uuid primary key references public.jogadores (id) on delete cascade,
	moedas bigint not null default 0 check (moedas >= 0),
	gemas bigint not null default 0 check (gemas >= 0),
	nivel int not null default 1 check (nivel >= 1),
	xp int not null default 0 check (xp >= 0),
	-- Sementes e colheita guardadas: {"milho": 4, ...}
	sementes jsonb not null default '{}'::jsonb,
	colheita jsonb not null default '{}'::jsonb,
	tiles_colocados int not null default 0,
	terrenos text[] not null default array['inicial'],
	deposito_nivel int not null default 1 check (deposito_nivel >= 1),
	deposito_x int not null default 0,
	deposito_y int not null default 0,
	estatisticas jsonb not null default '{}'::jsonb,
	-- Sobe a cada mudança. O cliente compara para saber se está em dia.
	revisao bigint not null default 0,
	save_local_migrado boolean not null default false,
	criada_em timestamptz not null default now(),
	atualizada_em timestamptz not null default now()
);

-- Um tile de terra por linha. Sem cultura = terra vazia.
create table public.casas (
	jogador_id uuid not null references public.fazendas (jogador_id) on delete cascade,
	x int not null,
	y int not null,
	cultura text,
	-- Instante do plantio pelo relógio do servidor. A ajuda de um amigo
	-- adianta este instante.
	plantado_em timestamptz,
	-- Quantas ajudas esta plantação já recebeu.
	ajudas int not null default 0,
	primary key (jogador_id, x, y),
	check ((cultura is null) = (plantado_em is null))
);

-- Livro das operações aplicadas: é a garantia de idempotência (chave primária)
-- e também o histórico de transações.
create table public.operacoes (
	jogador_id uuid not null references public.fazendas (jogador_id) on delete cascade,
	id_op text not null check (length(id_op) between 1 and 64),
	seq bigint generated always as identity,
	tipo text not null,
	em timestamptz not null default now(),
	resultado jsonb not null,
	primary key (jogador_id, id_op)
);
create index operacoes_por_ordem on public.operacoes (jogador_id, seq desc);

-- Escolhas do jogador fora das regras (semente escolhida, dicas vistas).
create table public.sessoes (
	jogador_id uuid primary key references public.jogadores (id) on delete cascade,
	dados jsonb not null default '{}'::jsonb,
	atualizada_em timestamptz not null default now()
);

create table public.amizades (
	id uuid primary key default gen_random_uuid(),
	solicitante uuid not null references public.jogadores (id) on delete cascade,
	destinatario uuid not null references public.jogadores (id) on delete cascade,
	aceita boolean not null default false,
	criada_em timestamptz not null default now(),
	aceita_em timestamptz,
	check (solicitante <> destinatario)
);
-- Um único vínculo por par de jogadores, em qualquer direção.
create unique index amizades_par on public.amizades (least(solicitante, destinatario), greatest(solicitante, destinatario));
create index amizades_destinatario on public.amizades (destinatario);

create table public.ajudas (
	id uuid primary key default gen_random_uuid(),
	ajudante uuid not null references public.jogadores (id) on delete cascade,
	dono uuid not null references public.jogadores (id) on delete cascade,
	x int not null,
	y int not null,
	cultura text not null,
	segundos_reduzidos double precision not null,
	xp int not null default 0,
	-- Dia do limite diário, no fuso de data/social.json.
	dia date not null,
	em timestamptz not null default now(),
	vista_pelo_dono boolean not null default false
);
create index ajudas_do_ajudante on public.ajudas (ajudante, dia);
create index ajudas_do_dono on public.ajudas (dono, vista_pelo_dono);

create table public.presentes (
	id uuid primary key default gen_random_uuid(),
	remetente uuid not null references public.jogadores (id) on delete cascade,
	destinatario uuid not null references public.jogadores (id) on delete cascade,
	cultura text not null,
	quantidade int not null check (quantidade > 0),
	dia date not null,
	enviado_em timestamptz not null default now(),
	recebido_em timestamptz,
	check (remetente <> destinatario)
);
create index presentes_do_remetente on public.presentes (remetente, destinatario, dia);
create index presentes_pendentes on public.presentes (destinatario) where recebido_em is null;


-- ---------------------------------------------------------------------------
-- Quem é amigo de quem. Usada pelas políticas e pelas funções.
-- ---------------------------------------------------------------------------

create function privado.sao_amigos(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = ''
as $$
	select exists (
		select 1 from public.amizades
		where aceita
			and least(solicitante, destinatario) = least(a, b)
			and greatest(solicitante, destinatario) = greatest(a, b)
	);
$$;

-- Amigo, ou alguém com pedido de amizade pendente comigo.
create function privado.tem_vinculo(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = ''
as $$
	select exists (
		select 1 from public.amizades
		where least(solicitante, destinatario) = least(a, b)
			and greatest(solicitante, destinatario) = greatest(a, b)
	);
$$;


-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------

alter table public.config_jogo enable row level security;
alter table public.jogadores enable row level security;
alter table public.fazendas enable row level security;
alter table public.casas enable row level security;
alter table public.operacoes enable row level security;
alter table public.sessoes enable row level security;
alter table public.amizades enable row level security;
alter table public.ajudas enable row level security;
alter table public.presentes enable row level security;

create policy "config: todo jogador lê" on public.config_jogo
	for select to authenticated using (true);

create policy "jogadores: eu, amigos e pedidos" on public.jogadores
	for select to authenticated
	using (id = (select auth.uid()) or privado.tem_vinculo((select auth.uid()), id));

create policy "fazendas: a minha e a de amigos" on public.fazendas
	for select to authenticated
	using (jogador_id = (select auth.uid()) or privado.sao_amigos((select auth.uid()), jogador_id));

create policy "casas: as minhas e as de amigos" on public.casas
	for select to authenticated
	using (jogador_id = (select auth.uid()) or privado.sao_amigos((select auth.uid()), jogador_id));

create policy "operacoes: só as minhas" on public.operacoes
	for select to authenticated using (jogador_id = (select auth.uid()));

create policy "sessoes: só a minha" on public.sessoes
	for select to authenticated using (jogador_id = (select auth.uid()));

create policy "amizades: as que me envolvem" on public.amizades
	for select to authenticated
	using ((select auth.uid()) in (solicitante, destinatario));

create policy "ajudas: as que dei ou recebi" on public.ajudas
	for select to authenticated
	using ((select auth.uid()) in (ajudante, dono));

create policy "presentes: os que enviei ou recebi" on public.presentes
	for select to authenticated
	using ((select auth.uid()) in (remetente, destinatario));

-- O cliente só lê. Quem não entrou (papel anon) não lê nada.
revoke all on all tables in schema public from anon, authenticated;
grant select on all tables in schema public to authenticated;

grant usage on schema privado to authenticated;
revoke execute on all functions in schema privado from public, anon, authenticated;
grant execute on function privado.sao_amigos(uuid, uuid) to authenticated;
grant execute on function privado.tem_vinculo(uuid, uuid) to authenticated;
