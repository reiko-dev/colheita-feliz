-- Fase 3: competição e monetização. Gemas com histórico próprio, roleta de
-- anúncio recompensado, rankings, Seasons com passe, assinaturas e a tabela
-- única de direitos alimentada pelos canais de pagamento.
--
-- Regras de justiça que este arquivo garante:
-- - Nenhuma Gema, prêmio ou direito sai sem o servidor: o cliente só pede.
-- - A pontuação da Season sai do XP de tabela da cultura colhida e das
--   missões. Nenhum bônus de assinatura entra nessa conta.
-- - Os rankings saem do que o servidor aplicou (o livro de operações), nunca
--   de valor enviado pelo cliente.
--
-- Os números vêm de public.config_jogo ("monetizacao" e "season"), publicada a
-- partir de data/monetizacao.json e data/season.json.

-- ---------------------------------------------------------------------------
-- Esquema
-- ---------------------------------------------------------------------------

alter table public.config_jogo drop constraint config_jogo_chave_check;
alter table public.config_jogo add constraint config_jogo_chave_check
	check (chave in ('jogo', 'culturas', 'social', 'construcoes', 'missoes', 'monetizacao', 'season'));

alter table public.jogadores
	-- Títulos que o jogador ganhou (Season, passe) e o que ele escolheu mostrar.
	add column titulos jsonb not null default '[]'::jsonb,
	add column titulo text not null default '';

alter table public.fazendas
	-- Último dia (fuso do jogo) em que o assinante pegou a recompensa diária.
	add column diaria_do_assinante date;

-- O histórico próprio das Gemas: toda mudança de saldo vira uma linha aqui,
-- por um gatilho na fazenda. Não existe caminho que mexa em Gemas sem passar.
create table public.gemas_movimentos (
	id bigint generated always as identity primary key,
	jogador_id uuid not null references public.jogadores (id) on delete cascade,
	quantidade bigint not null check (quantidade <> 0),
	saldo bigint not null check (saldo >= 0),
	-- anuncio, roleta, venda, passe, season, assinatura, pacote, reembolso, recompensa, inicial, servidor
	origem text not null,
	referencia text not null default '',
	em timestamptz not null default now()
);
create index gemas_movimentos_do_jogador on public.gemas_movimentos (jogador_id, id desc);

-- Um pedido de anúncio recompensado. O prêmio só sai depois de `confirmado_em`.
create table public.anuncios (
	id uuid primary key default gen_random_uuid(),
	jogador_id uuid not null references public.jogadores (id) on delete cascade,
	ponto text not null,
	-- Dia do limite diário, no fuso de data/social.json.
	dia date not null,
	pedido_em timestamptz not null default now(),
	confirmado_em timestamptz,
	-- Quem confirmou: "admob" (validado pela assinatura do Google), "cliente"
	-- ou "gratis" (o giro grátis do dia, que não tem anúncio).
	provedor text not null default '',
	transacao text,
	entregue_em timestamptz,
	premio jsonb
);
create index anuncios_do_dia on public.anuncios (jogador_id, ponto, dia);
-- A mesma confirmação do provedor não vale para dois pedidos.
create unique index anuncios_transacao on public.anuncios (provedor, transacao) where transacao is not null;

-- Os giros da roleta de Gemas. O custo do próximo giro sai da contagem dos
-- giros pagos do dia.
create table public.giros_da_roleta (
	id bigint generated always as identity primary key,
	jogador_id uuid not null references public.jogadores (id) on delete cascade,
	-- Dia do custo crescente, no fuso de data/social.json.
	dia date not null,
	gratis boolean not null default false,
	custo bigint not null check (custo >= 0),
	premio jsonb not null,
	em timestamptz not null default now()
);
create index giros_da_roleta_do_dia on public.giros_da_roleta (jogador_id, dia);

-- A tabela única de direitos. Stripe, Google Play e o modo simulado escrevem
-- aqui pelas mesmas funções; as regras do jogo só leem daqui.
create table public.direitos (
	id uuid primary key default gen_random_uuid(),
	jogador_id uuid not null references public.jogadores (id) on delete cascade,
	tipo text not null check (tipo in ('assinatura', 'pacote')),
	-- Plano (prata, ouro, platina) ou pacote de Gemas.
	produto text not null,
	periodo text not null default '',
	canal text not null check (canal in ('stripe', 'google_play', 'simulado')),
	-- Id da assinatura, do pagamento ou do recibo no canal.
	referencia text not null check (length(referencia) between 1 and 512),
	-- ativo: vale. cancelado: vale até `vale_ate` e não renova. Os outros não valem.
	estado text not null check (estado in ('ativo', 'cancelado', 'expirado', 'reembolsado', 'inadimplente')),
	comeca_em timestamptz not null default now(),
	vale_ate timestamptz,
	-- Gemas creditadas (pacote), para tirar de volta num reembolso.
	gemas bigint not null default 0,
	criado_em timestamptz not null default now(),
	atualizado_em timestamptz not null default now(),
	unique (canal, referencia)
);
create index direitos_do_jogador on public.direitos (jogador_id, tipo);

-- Cada aviso de pagamento que já foi tratado, para o repetido não valer de novo.
create table public.eventos_de_pagamento (
	canal text not null,
	evento text not null check (length(evento) between 1 and 255),
	tipo text not null,
	referencia text not null default '',
	jogador_id uuid,
	resultado jsonb not null,
	recebido_em timestamptz not null default now(),
	primary key (canal, evento)
);

-- Os placares. "periodo" é "geral", "semana:<n>" ou "season:<n>"; os períodos
-- antigos ficam guardados, e são o histórico.
create table public.placares (
	metrica text not null,
	periodo text not null,
	jogador_id uuid not null references public.jogadores (id) on delete cascade,
	valor bigint not null default 0,
	-- Quando o valor mudou pela última vez: no empate, vem antes quem chegou primeiro.
	atualizado_em timestamptz not null default now(),
	primary key (metrica, periodo, jogador_id)
);
create index placares_em_ordem on public.placares (metrica, periodo, valor desc, atualizado_em);

create table public.seasons (
	numero int primary key,
	tema text not null,
	nome text not null,
	cultura text not null default '',
	comeca_em timestamptz not null,
	termina_em timestamptz not null,
	-- Preenchido quando as recompensas do fim foram distribuídas (uma única vez).
	encerrada_em timestamptz,
	check (termina_em > comeca_em)
);
create index seasons_por_fim on public.seasons (termina_em);

create table public.season_jogadores (
	season int not null references public.seasons (numero) on delete cascade,
	jogador_id uuid not null references public.jogadores (id) on delete cascade,
	pontos bigint not null default 0 check (pontos >= 0),
	premium boolean not null default false,
	gratis_resgatados int[] not null default '{}',
	premium_resgatados int[] not null default '{}',
	-- {"<id da missão>": {"inicio": <estatística ao entrar>, "resgatada": bool}}
	missoes jsonb not null default '{}'::jsonb,
	posicao_final int,
	premio_final jsonb,
	resultado_visto boolean not null default false,
	entrou_em timestamptz not null default now(),
	atualizado_em timestamptz not null default now(),
	primary key (season, jogador_id)
);
create index season_jogadores_em_ordem on public.season_jogadores (season, pontos desc, atualizado_em);
create index season_jogadores_do_jogador on public.season_jogadores (jogador_id, season desc);

alter table public.gemas_movimentos enable row level security;
alter table public.anuncios enable row level security;
alter table public.giros_da_roleta enable row level security;
alter table public.direitos enable row level security;
alter table public.eventos_de_pagamento enable row level security;
alter table public.placares enable row level security;
alter table public.seasons enable row level security;
alter table public.season_jogadores enable row level security;

create policy "gemas: só as minhas" on public.gemas_movimentos
	for select to authenticated using (jogador_id = (select auth.uid()));
create policy "giros da roleta: só os meus" on public.giros_da_roleta
	for select to authenticated using (jogador_id = (select auth.uid()));
create policy "anuncios: só os meus" on public.anuncios
	for select to authenticated using (jogador_id = (select auth.uid()));
create policy "direitos: só os meus" on public.direitos
	for select to authenticated using (jogador_id = (select auth.uid()));
create policy "seasons: todo jogador lê" on public.seasons
	for select to authenticated using (true);
create policy "season: só a minha linha" on public.season_jogadores
	for select to authenticated using (jogador_id = (select auth.uid()));
-- Placares e eventos de pagamento não têm política: o cliente lê os placares
-- só pela função `ranking`, e os eventos são só do servidor.

revoke all on public.gemas_movimentos, public.anuncios, public.giros_da_roleta, public.direitos, public.eventos_de_pagamento,
	public.placares, public.seasons, public.season_jogadores from anon, authenticated;
grant select on public.gemas_movimentos, public.anuncios, public.giros_da_roleta, public.direitos, public.seasons, public.season_jogadores
	to authenticated;


-- ---------------------------------------------------------------------------
-- Gemas
-- ---------------------------------------------------------------------------

create function privado.mon(p_caminho text[]) returns jsonb
language sql stable set search_path = ''
as $$
	select privado.config('monetizacao') #> p_caminho;
$$;

-- Anota no livro toda mudança no saldo de Gemas de uma fazenda.
create function privado.anotar_gemas() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
	if tg_op = 'INSERT' then
		if new.gemas > 0 then
			insert into public.gemas_movimentos (jogador_id, quantidade, saldo, origem)
			values (new.jogador_id, new.gemas, new.gemas, 'inicial');
		end if;
	elsif new.gemas is distinct from old.gemas then
		insert into public.gemas_movimentos (jogador_id, quantidade, saldo, origem, referencia)
		values (new.jogador_id, new.gemas - old.gemas, new.gemas,
			coalesce(nullif(current_setting('colheita.gemas_origem', true), ''), 'servidor'),
			coalesce(current_setting('colheita.gemas_referencia', true), ''));
	end if;
	return null;
end;
$$;

create trigger gemas_no_livro after insert or update of gemas on public.fazendas
	for each row execute function privado.anotar_gemas();

-- Soma (ou tira) Gemas, dizendo de onde vieram. O saldo nunca fica negativo:
-- devolve quanto mudou de verdade.
create function privado.mexer_gemas(p_jogador uuid, p_quanto bigint, p_origem text, p_referencia text default '') returns bigint
language plpgsql set search_path = ''
as $$
declare
	v_antes bigint;
	v_depois bigint;
begin
	if p_quanto is null or p_quanto = 0 then
		return 0;
	end if;
	select gemas into v_antes from public.fazendas where jogador_id = p_jogador for update;
	if not found then
		return 0;
	end if;
	v_depois := greatest(0, v_antes + p_quanto);
	perform set_config('colheita.gemas_origem', coalesce(p_origem, ''), true);
	perform set_config('colheita.gemas_referencia', left(coalesce(p_referencia, ''), 200), true);
	update public.fazendas set gemas = v_depois where jogador_id = p_jogador;
	perform set_config('colheita.gemas_origem', '', true);
	perform set_config('colheita.gemas_referencia', '', true);
	return v_depois - v_antes;
end;
$$;

-- A cultura de nível mais alto que o jogador já liberou.
create function privado.melhor_cultura(p_nivel int) returns text
language sql stable set search_path = ''
as $$
	select chave from jsonb_each(privado.config('culturas')) as t(chave, dados)
	where privado.numero(dados, '{nivel_minimo}', 1) <= greatest(1, p_nivel)
	order by privado.numero(dados, '{nivel_minimo}', 1) desc, chave
	limit 1;
$$;

-- Entrega um conjunto de itens e devolve o que foi entregue de verdade:
-- {"moedas", "gemas", "xp", "sementes": {...}, "objetos": {...}, "titulo",
-- "niveis_ganhos"}. `p_itens` aceita as mesmas chaves, mais
-- "sementes_da_melhor" (da cultura mais alta liberada). Objeto vai para os
-- guardados; título com "%s" recebe o nome do tema.
create function privado.entregar(p_jogador uuid, p_itens jsonb, p_origem text, p_referencia text default '', p_tema text default '') returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_itens jsonb := case when jsonb_typeof(p_itens) = 'object' then p_itens else '{}'::jsonb end;
	v_moedas bigint := greatest(0, privado.numero(v_itens, '{moedas}', 0)::bigint);
	v_gemas bigint := greatest(0, privado.numero(v_itens, '{gemas}', 0)::bigint);
	v_xp int := greatest(0, privado.numero(v_itens, '{xp}', 0)::int);
	v_sementes jsonb := '{}'::jsonb;
	v_objetos jsonb := '{}'::jsonb;
	v_titulo text := coalesce(v_itens ->> 'titulo', '');
	v_nivel int;
	v_chave text;
	v_quanto int;
	v_subiu int;
begin
	select nivel into v_nivel from public.fazendas where jogador_id = p_jogador for update;
	if not found then
		return '{}'::jsonb;
	end if;
	if jsonb_typeof(v_itens -> 'sementes') = 'object' then
		for v_chave in select chave from jsonb_object_keys(v_itens -> 'sementes') as t(chave) loop
			v_quanto := privado.quanto(v_itens -> 'sementes', v_chave);
			if v_quanto > 0 and privado.cultura(v_chave) is not null then
				v_sementes := privado.somar(v_sementes, v_chave, v_quanto);
			end if;
		end loop;
	end if;
	v_quanto := greatest(0, privado.numero(v_itens, '{sementes_da_melhor}', 0)::int);
	v_chave := privado.melhor_cultura(v_nivel);
	if v_quanto > 0 and v_chave is not null then
		v_sementes := privado.somar(v_sementes, v_chave, v_quanto);
	end if;
	if jsonb_typeof(v_itens -> 'objetos') = 'object' then
		for v_chave in select chave from jsonb_object_keys(v_itens -> 'objetos') as t(chave) loop
			v_quanto := privado.quanto(v_itens -> 'objetos', v_chave);
			if v_quanto > 0 and privado.objeto(v_chave) is not null then
				v_objetos := privado.somar(v_objetos, v_chave, v_quanto);
			end if;
		end loop;
	end if;
	v_titulo := btrim(replace(v_titulo, '%s', coalesce(p_tema, '')));

	update public.fazendas set moedas = moedas + v_moedas where jogador_id = p_jogador;
	for v_chave in select chave from jsonb_object_keys(v_sementes) as t(chave) loop
		update public.fazendas set sementes = privado.somar(sementes, v_chave, privado.quanto(v_sementes, v_chave))
		where jogador_id = p_jogador;
	end loop;
	for v_chave in select chave from jsonb_object_keys(v_objetos) as t(chave) loop
		update public.fazendas set guardados = privado.somar(guardados, v_chave, privado.quanto(v_objetos, v_chave))
		where jogador_id = p_jogador;
	end loop;
	perform privado.mexer_gemas(p_jogador, v_gemas, p_origem, p_referencia);
	v_subiu := privado.ganhar_xp(p_jogador, v_xp);
	if v_titulo <> '' then
		update public.jogadores set titulos = titulos || to_jsonb(v_titulo)
		where id = p_jogador and not titulos ? v_titulo;
	end if;
	return jsonb_build_object('moedas', v_moedas, 'gemas', v_gemas, 'xp', v_xp, 'sementes', v_sementes,
		'objetos', v_objetos, 'titulo', v_titulo, 'niveis_ganhos', v_subiu);
end;
$$;

-- O saldo e os últimos movimentos de Gemas do jogador.
create function public.gemas() returns jsonb
language sql stable security definer set search_path = ''
as $$
	select privado.aceita(jsonb_build_object(
		'saldo', (select gemas from public.fazendas where jogador_id = privado.eu()),
		'movimentos', coalesce((
			select jsonb_agg(jsonb_build_object('quantidade', m.quantidade, 'saldo', m.saldo, 'origem', m.origem,
				'em', extract(epoch from m.em)) order by m.id desc)
			from (select * from public.gemas_movimentos where jogador_id = privado.eu() order by id desc limit 50) m
		), '[]'::jsonb)));
$$;


-- ---------------------------------------------------------------------------
-- Assinaturas e direitos
-- ---------------------------------------------------------------------------

-- A assinatura que vale agora para o jogador (a do plano mais alto), ou uma
-- linha nula. Vale enquanto `vale_ate` não passou, com a tolerância que cobre
-- o atraso do aviso de renovação.
create function privado.assinatura_de(p_jogador uuid) returns public.direitos
language sql stable set search_path = ''
as $$
	select d.* from public.direitos d
	where d.jogador_id = p_jogador and d.tipo = 'assinatura' and d.estado in ('ativo', 'cancelado')
		and d.vale_ate is not null
		and d.vale_ate + make_interval(secs => case when d.estado = 'ativo'
			then privado.numero(privado.config('monetizacao'), '{assinaturas,tolerancia_s}', 0)::double precision else 0 end) > now()
		and jsonb_typeof(privado.mon(array['assinaturas', 'planos', d.produto])) = 'object'
	order by privado.numero(privado.mon(array['assinaturas', 'planos', d.produto]), '{ordem}', 0) desc, d.vale_ate desc
	limit 1;
$$;

-- Os bônus do plano do jogador: {"deposito_pct", "xp_pct",
-- "producao_velocidade_pct", "colheita_pct"}. Sem assinatura, vazio.
create function privado.bonus(p_jogador uuid) returns jsonb
language sql stable set search_path = ''
as $$
	select coalesce((
		select case when jsonb_typeof(privado.mon(array['assinaturas', 'planos', a.produto, 'bonus'])) = 'object'
			then privado.mon(array['assinaturas', 'planos', a.produto, 'bonus']) end
		from privado.assinatura_de(p_jogador) a where a.id is not null), '{}'::jsonb);
$$;

-- Capacidade do celeiro com o bônus do plano.
create function privado.capacidade_com_bonus(p_nivel int, p_bonus jsonb) returns int
language sql stable set search_path = ''
as $$
	select c + c * greatest(0, privado.numero(p_bonus, '{deposito_pct}', 0)::int) / 100
	from (select privado.capacidade_do_deposito(p_nivel) as c) base;
$$;

-- Soma `p_pct` por cento a um valor, arredondando a metade para cima.
create function privado.com_pct(p_valor int, p_pct int) returns int
language sql immutable set search_path = ''
as $$
	select p_valor + (p_valor * greatest(0, p_pct) + 50) / 100;
$$;

-- O título que o jogador mostra: um dos que ele ganhou, ou o do plano
-- enquanto a assinatura vale. Título que ele não tem mais não aparece.
create function privado.titulo_de(p_jogador uuid) returns text
language sql stable set search_path = ''
as $$
	select case
		when j.titulo = '' then ''
		when j.titulos ? j.titulo then j.titulo
		when j.titulo = coalesce(privado.mon(array['assinaturas', 'planos',
			(select a.produto from privado.assinatura_de(p_jogador) a), 'titulo']) #>> '{}', '') then j.titulo
		else ''
	end
	from public.jogadores j where j.id = p_jogador;
$$;

-- Resumo da assinatura para o cliente, ou null.
create function privado.resumo_da_assinatura(p_jogador uuid) returns jsonb
language sql stable set search_path = ''
as $$
	select case when a.id is null then null else jsonb_build_object(
		'plano', a.produto, 'periodo', a.periodo, 'estado', a.estado, 'canal', a.canal,
		'vale_ate', extract(epoch from a.vale_ate),
		'nome', coalesce(privado.mon(array['assinaturas', 'planos', a.produto, 'nome']) #>> '{}', a.produto)) end
	from privado.assinatura_de(p_jogador) a;
$$;

-- Guarda o aviso de pagamento. Devolve o resultado guardado se ele já tinha
-- sido tratado, ou null se é novo.
create function privado.evento_repetido(p_canal text, p_evento text) returns jsonb
language sql stable set search_path = ''
as $$
	select resultado || jsonb_build_object('repetida', true)
	from public.eventos_de_pagamento where canal = p_canal and evento = p_evento;
$$;

create function privado.guardar_evento(p_canal text, p_evento text, p_tipo text, p_referencia text, p_jogador uuid, p_resultado jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
begin
	insert into public.eventos_de_pagamento (canal, evento, tipo, referencia, jogador_id, resultado)
	values (p_canal, p_evento, p_tipo, coalesce(p_referencia, ''), p_jogador, p_resultado)
	on conflict (canal, evento) do nothing;
	return p_resultado;
end;
$$;

-- Credita um pacote de Gemas pago. A mesma referência (o pagamento) só
-- credita uma vez, venha o aviso quantas vezes vier e com o id que vier.
create function privado.registrar_pacote(p_canal text, p_jogador uuid, p_pacote text, p_referencia text) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_pacote jsonb := privado.mon(array['pagamentos', 'pacotes', p_pacote]);
	v_gemas bigint;
	v_id uuid;
begin
	if p_canal is null or p_canal not in ('stripe', 'google_play', 'simulado') then
		return privado.recusa('canal_desconhecido');
	end if;
	if p_referencia is null or length(p_referencia) not between 1 and 512 then
		return privado.recusa('referencia_invalida');
	end if;
	if jsonb_typeof(v_pacote) is distinct from 'object' then
		return privado.recusa('produto_desconhecido');
	end if;
	perform 1 from public.fazendas where jogador_id = p_jogador for update;
	if not found then
		return privado.recusa('sem_fazenda');
	end if;
	if exists (select 1 from public.direitos where canal = p_canal and referencia = p_referencia) then
		return privado.aceita(jsonb_build_object('repetida', true));
	end if;
	v_gemas := greatest(0, privado.numero(v_pacote, '{gemas}', 0)::bigint);
	insert into public.direitos (jogador_id, tipo, produto, canal, referencia, estado, gemas)
	values (p_jogador, 'pacote', p_pacote, p_canal, p_referencia, 'ativo', v_gemas)
	returning id into v_id;
	perform privado.mexer_gemas(p_jogador, v_gemas, 'pacote', p_canal || ':' || p_pacote);
	update public.fazendas set revisao = revisao + 1, atualizada_em = now() where jogador_id = p_jogador;
	return privado.aceita(jsonb_build_object('direito', v_id, 'pacote', p_pacote, 'gemas', v_gemas));
end;
$$;

-- Cria ou atualiza a assinatura com o estado que o canal informou. Para uma
-- assinatura que já existe bastam a referência, o estado e `p_vale_ate`.
create function privado.registrar_assinatura(p_canal text, p_jogador uuid, p_plano text, p_periodo text,
	p_referencia text, p_estado text, p_vale_ate timestamptz) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_atual public.direitos;
	v_jogador uuid;
	v_plano text;
	v_periodo text;
	v_ate timestamptz;
begin
	if p_canal is null or p_canal not in ('stripe', 'google_play', 'simulado') then
		return privado.recusa('canal_desconhecido');
	end if;
	if p_referencia is null or length(p_referencia) not between 1 and 512 then
		return privado.recusa('referencia_invalida');
	end if;
	if p_estado is null or p_estado not in ('ativo', 'cancelado', 'expirado', 'reembolsado', 'inadimplente') then
		return privado.recusa('estado_invalido');
	end if;
	select * into v_atual from public.direitos where canal = p_canal and referencia = p_referencia for update;
	if found and v_atual.tipo <> 'assinatura' then
		return privado.recusa('referencia_invalida');
	end if;
	v_jogador := coalesce(v_atual.jogador_id, p_jogador);
	v_plano := coalesce(nullif(p_plano, ''), v_atual.produto);
	v_periodo := coalesce(nullif(p_periodo, ''), v_atual.periodo, '');
	if v_jogador is null or not exists (select 1 from public.fazendas where jogador_id = v_jogador) then
		return privado.recusa('sem_fazenda');
	end if;
	if v_plano is null or jsonb_typeof(privado.mon(array['assinaturas', 'planos', v_plano])) is distinct from 'object' then
		return privado.recusa('produto_desconhecido');
	end if;
	if v_periodo <> '' and privado.mon(array['assinaturas', 'periodos', v_periodo]) is null then
		return privado.recusa('periodo_desconhecido');
	end if;
	-- Estado que não vale mais acaba agora, mesmo que o período pago fosse além.
	v_ate := case when p_estado in ('ativo', 'cancelado') then coalesce(p_vale_ate, v_atual.vale_ate)
		else least(coalesce(p_vale_ate, v_atual.vale_ate, now()), now()) end;
	if v_ate is null then
		return privado.recusa('sem_validade');
	end if;
	if v_atual.id is null then
		insert into public.direitos (jogador_id, tipo, produto, periodo, canal, referencia, estado, vale_ate)
		values (v_jogador, 'assinatura', v_plano, v_periodo, p_canal, p_referencia, p_estado, v_ate);
	else
		-- Reembolso é definitivo: aviso atrasado não reativa a assinatura.
		if v_atual.estado = 'reembolsado' then
			return privado.aceita(jsonb_build_object('plano', v_atual.produto, 'estado', v_atual.estado, 'ignorada', true));
		end if;
		update public.direitos set produto = v_plano, periodo = v_periodo, estado = p_estado, vale_ate = v_ate, atualizado_em = now()
		where id = v_atual.id;
	end if;
	-- A fazenda muda de revisão para o jogo buscar os bônus novos.
	update public.fazendas set revisao = revisao + 1, atualizada_em = now() where jogador_id = v_jogador;
	return privado.aceita(jsonb_build_object('jogador', v_jogador, 'plano', v_plano, 'periodo', v_periodo,
		'estado', p_estado, 'vale_ate', extract(epoch from v_ate)));
end;
$$;

-- Reembolso ou contestação: o pacote devolve as Gemas (até onde o saldo
-- alcança) e a assinatura acaba na hora.
create function privado.desfazer_pagamento(p_canal text, p_referencia text) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_direito public.direitos;
	v_tiradas bigint := 0;
begin
	select * into v_direito from public.direitos where canal = p_canal and referencia = p_referencia for update;
	if not found then
		return privado.recusa('direito_desconhecido');
	end if;
	if v_direito.estado = 'reembolsado' then
		return privado.aceita(jsonb_build_object('repetida', true));
	end if;
	if v_direito.tipo = 'pacote' then
		v_tiradas := -privado.mexer_gemas(v_direito.jogador_id, -v_direito.gemas, 'reembolso', p_canal || ':' || v_direito.produto);
	end if;
	update public.direitos set estado = 'reembolsado', vale_ate = case when tipo = 'assinatura' then least(coalesce(vale_ate, now()), now()) end,
		atualizado_em = now()
	where id = v_direito.id;
	update public.fazendas set revisao = revisao + 1, atualizada_em = now() where jogador_id = v_direito.jogador_id;
	return privado.aceita(jsonb_build_object('jogador', v_direito.jogador_id, 'tipo', v_direito.tipo,
		'produto', v_direito.produto, 'gemas_retiradas', v_tiradas));
end;
$$;

-- As três portas dos canais de pagamento. Só o papel service_role chama (as
-- Edge Functions, depois de validar a assinatura do aviso ou o recibo).
-- `p_evento` é o id do aviso no canal: o repetido devolve o mesmo resultado.

create function public.pagamento_de_pacote(p_canal text, p_evento text, p_jogador uuid, p_pacote text, p_referencia text) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_resultado jsonb := privado.evento_repetido(p_canal, p_evento);
begin
	if v_resultado is not null then
		return v_resultado;
	end if;
	if p_evento is null or length(p_evento) not between 1 and 255 then
		return privado.recusa('evento_invalido');
	end if;
	v_resultado := privado.registrar_pacote(p_canal, p_jogador, p_pacote, p_referencia);
	if (v_resultado ->> 'ok')::boolean then
		perform privado.guardar_evento(p_canal, p_evento, 'pacote', p_referencia, p_jogador, v_resultado);
	end if;
	return v_resultado;
end;
$$;

create function public.pagamento_de_assinatura(p_canal text, p_evento text, p_jogador uuid, p_plano text, p_periodo text,
	p_referencia text, p_estado text, p_vale_ate timestamptz) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_resultado jsonb := privado.evento_repetido(p_canal, p_evento);
begin
	if v_resultado is not null then
		return v_resultado;
	end if;
	if p_evento is null or length(p_evento) not between 1 and 255 then
		return privado.recusa('evento_invalido');
	end if;
	v_resultado := privado.registrar_assinatura(p_canal, p_jogador, p_plano, p_periodo, p_referencia, p_estado, p_vale_ate);
	if (v_resultado ->> 'ok')::boolean then
		perform privado.guardar_evento(p_canal, p_evento, 'assinatura', p_referencia,
			privado.uuid_ou_nulo(v_resultado ->> 'jogador'), v_resultado);
	end if;
	return v_resultado;
end;
$$;

create function public.pagamento_desfeito(p_canal text, p_evento text, p_referencia text) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_resultado jsonb := privado.evento_repetido(p_canal, p_evento);
begin
	if v_resultado is not null then
		return v_resultado;
	end if;
	if p_evento is null or length(p_evento) not between 1 and 255 then
		return privado.recusa('evento_invalido');
	end if;
	v_resultado := privado.desfazer_pagamento(p_canal, p_referencia);
	if (v_resultado ->> 'ok')::boolean then
		perform privado.guardar_evento(p_canal, p_evento, 'desfeito', p_referencia,
			privado.uuid_ou_nulo(v_resultado ->> 'jogador'), v_resultado);
	end if;
	return v_resultado;
end;
$$;

-- Verdadeiro se o pacote pode ser oferecido a este jogador agora: dentro do
-- prazo e, se for de uma vez só, ainda não comprado.
create function privado.pacote_disponivel(p_jogador uuid, p_pacote text) returns boolean
language sql stable set search_path = ''
as $$
	select jsonb_typeof(p) = 'object'
		and (privado.numero(p, '{ate}', 0) <= 0 or privado.numero(p, '{ate}', 0) > extract(epoch from now()))
		and (privado.numero(p, '{de}', 0) <= extract(epoch from now()))
		and (coalesce(p ->> 'uma_vez', 'false') <> 'true' or not exists (
			select 1 from public.direitos d
			where d.jogador_id = p_jogador and d.tipo = 'pacote' and d.produto = p_pacote and d.estado <> 'reembolsado'))
	from (select privado.mon(array['pagamentos', 'pacotes', p_pacote]) as p) pacote;
$$;

-- Confere um produto antes de abrir o pagamento. `p_produto` é o id do pacote
-- ou "assinatura:<plano>:<periodo>". Só o service_role chama (a Edge Function
-- que cria o checkout), com o jogador que ela leu do token.
create function public.produto_a_venda(p_jogador uuid, p_produto text) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
	v_partes text[] := string_to_array(coalesce(p_produto, ''), ':');
	v_plano jsonb;
	v_pacote jsonb;
begin
	if not exists (select 1 from public.fazendas where jogador_id = p_jogador) then
		return privado.recusa('sem_fazenda');
	end if;
	if v_partes[1] = 'assinatura' and array_length(v_partes, 1) = 3 then
		v_plano := privado.mon(array['assinaturas', 'planos', v_partes[2]]);
		if jsonb_typeof(v_plano) is distinct from 'object'
			or privado.mon(array['assinaturas', 'periodos', v_partes[3]]) is null
			or privado.numero(v_plano, array['precos_centavos', v_partes[3]], 0) <= 0 then
			return privado.recusa('produto_desconhecido');
		end if;
		if (privado.assinatura_de(p_jogador)).id is not null then
			return privado.recusa('ja_assina');
		end if;
		return privado.aceita(jsonb_build_object(
			'tipo', 'assinatura', 'plano', v_partes[2], 'periodo', v_partes[3],
			'nome', 'Assinatura ' || coalesce(v_plano ->> 'nome', v_partes[2]),
			'preco_centavos', privado.numero(v_plano, array['precos_centavos', v_partes[3]], 0)::int,
			'meses', privado.numero(privado.mon(array['assinaturas', 'periodos', v_partes[3]]), '{meses}', 1)::int,
			'moeda', coalesce(privado.mon('{pagamentos,moeda}') #>> '{}', 'brl')));
	end if;
	v_pacote := privado.mon(array['pagamentos', 'pacotes', coalesce(p_produto, '')]);
	if jsonb_typeof(v_pacote) is distinct from 'object' or privado.numero(v_pacote, '{preco_centavos}', 0) <= 0 then
		return privado.recusa('produto_desconhecido');
	end if;
	if not privado.pacote_disponivel(p_jogador, p_produto) then
		return privado.recusa('oferta_encerrada');
	end if;
	return privado.aceita(jsonb_build_object(
		'tipo', 'pacote', 'pacote', p_produto, 'nome', coalesce(v_pacote ->> 'nome', p_produto),
		'gemas', privado.numero(v_pacote, '{gemas}', 0)::int,
		'preco_centavos', privado.numero(v_pacote, '{preco_centavos}', 0)::int,
		'moeda', coalesce(privado.mon('{pagamentos,moeda}') #>> '{}', 'brl')));
end;
$$;

-- A vitrine de Gemas e assinaturas para o jogador.
create function public.loja_premium() returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	f public.fazendas;
	v_assinatura public.direitos;
	v_diaria jsonb := null;
begin
	select * into f from public.fazendas where jogador_id = v_eu;
	if not found then
		return privado.recusa('sem_fazenda');
	end if;
	v_assinatura := privado.assinatura_de(v_eu);
	if v_assinatura.id is not null then
		v_diaria := jsonb_build_object(
			'itens', coalesce(privado.mon(array['assinaturas', 'planos', v_assinatura.produto, 'diaria']), '{}'::jsonb),
			'disponivel', f.diaria_do_assinante is distinct from privado.dia_de_hoje());
	end if;
	return privado.aceita(jsonb_build_object(
		'agora', extract(epoch from now()),
		'gemas', f.gemas,
		'simulado', coalesce(privado.mon('{pagamentos,simulado}') #>> '{}', 'false') = 'true',
		'canais', coalesce(privado.mon('{pagamentos,canais}'), '{}'::jsonb),
		'pacotes', coalesce((
			select jsonb_agg(dados || jsonb_build_object('id', chave)
				order by privado.numero(dados, '{ordem}', 0), chave)
			from jsonb_each(coalesce(privado.mon('{pagamentos,pacotes}'), '{}'::jsonb)) as t(chave, dados)
			where privado.pacote_disponivel(v_eu, chave)), '[]'::jsonb),
		'planos', coalesce(privado.mon('{assinaturas,planos}'), '{}'::jsonb),
		'periodos', coalesce(privado.mon('{assinaturas,periodos}'), '{}'::jsonb),
		'assinatura', privado.resumo_da_assinatura(v_eu),
		'diaria', v_diaria,
		'titulo', privado.titulo_de(v_eu),
		'titulos', (select j.titulos || case
				when coalesce(privado.mon(array['assinaturas', 'planos', v_assinatura.produto, 'titulo']) #>> '{}', '') <> ''
				then jsonb_build_array(privado.mon(array['assinaturas', 'planos', v_assinatura.produto, 'titulo']))
				else '[]'::jsonb end
			from public.jogadores j where j.id = v_eu)));
end;
$$;

-- Compra de mentira, para desenvolver e testar sem cobrar ninguém. Só existe
-- enquanto data/monetizacao.json tiver "pagamentos.simulado": true; no
-- lançamento esse valor é false e a função recusa tudo. Passa pelas mesmas
-- funções dos canais de verdade, com o canal "simulado".
--   p_acao: "comprar" (padrão), "renovar", "cancelar", "expirar", "falhar" ou "reembolsar".
create function public.compra_simulada(p_produto text, p_acao text default 'comprar') returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_acao text := coalesce(nullif(p_acao, ''), 'comprar');
	v_item jsonb;
	v_atual public.direitos;
	v_meses int;
begin
	if coalesce(privado.mon('{pagamentos,simulado}') #>> '{}', 'false') <> 'true' then
		return privado.recusa('simulado_desligado');
	end if;
	if v_acao = 'comprar' then
		v_item := public.produto_a_venda(v_eu, p_produto);
		if not (v_item ->> 'ok')::boolean then
			return v_item;
		end if;
		if v_item ->> 'tipo' = 'pacote' then
			return privado.registrar_pacote('simulado', v_eu, v_item ->> 'pacote', 'sim:' || gen_random_uuid()::text)
				|| jsonb_build_object('simulado', true);
		end if;
		return privado.registrar_assinatura('simulado', v_eu, v_item ->> 'plano', v_item ->> 'periodo',
			'sim:' || gen_random_uuid()::text, 'ativo', now() + make_interval(months => (v_item ->> 'meses')::int))
			|| jsonb_build_object('simulado', true);
	end if;
	-- As outras ações valem para a assinatura simulada mais recente do jogador.
	select * into v_atual from public.direitos
	where jogador_id = v_eu and canal = 'simulado' and tipo = case when v_acao = 'reembolsar' and p_produto not like 'assinatura%' then 'pacote' else 'assinatura' end
		and (tipo = 'assinatura' or produto = p_produto)
	order by criado_em desc limit 1;
	if not found then
		return privado.recusa('direito_desconhecido');
	end if;
	if v_acao = 'reembolsar' then
		return privado.desfazer_pagamento('simulado', v_atual.referencia) || jsonb_build_object('simulado', true);
	end if;
	v_meses := greatest(1, privado.numero(privado.mon(array['assinaturas', 'periodos', v_atual.periodo]), '{meses}', 1)::int);
	return privado.registrar_assinatura('simulado', null, '', '', v_atual.referencia,
		case v_acao when 'renovar' then 'ativo' when 'cancelar' then 'cancelado' when 'expirar' then 'expirado'
			when 'falhar' then 'inadimplente' else null end,
		case v_acao when 'renovar' then greatest(v_atual.vale_ate, now()) + make_interval(months => v_meses) else null end)
		|| jsonb_build_object('simulado', true);
end;
$$;

-- A recompensa diária do assinante: uma vez por dia, enquanto a assinatura vale.
create function privado.op_resgatar_diaria(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_assinatura public.direitos := privado.assinatura_de(f.jogador_id);
	v_itens jsonb;
	v_entregue jsonb;
begin
	if v_assinatura.id is null then
		return privado.recusa('sem_assinatura');
	end if;
	if f.diaria_do_assinante is not distinct from privado.dia_de_hoje() then
		return privado.recusa('ja_resgatada');
	end if;
	v_itens := coalesce(privado.mon(array['assinaturas', 'planos', v_assinatura.produto, 'diaria']), '{}'::jsonb);
	update public.fazendas set diaria_do_assinante = privado.dia_de_hoje() where jogador_id = f.jogador_id;
	v_entregue := privado.entregar(f.jogador_id, v_itens, 'assinatura', v_assinatura.produto);
	return privado.aceita(jsonb_build_object('itens', v_entregue, 'niveis_ganhos', v_entregue -> 'niveis_ganhos',
		'transacao', jsonb_build_object('tipo', 'diaria_do_assinante', 'plano', v_assinatura.produto) || (v_entregue - 'niveis_ganhos')));
end;
$$;

-- Escolhe o título que aparece nos rankings. Vazio tira o título.
create function public.definir_titulo(p_titulo text) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_titulo text := coalesce(p_titulo, '');
	v_do_plano text := coalesce(privado.mon(array['assinaturas', 'planos', (privado.assinatura_de(v_eu)).produto, 'titulo']) #>> '{}', '');
begin
	if v_titulo <> '' and v_titulo <> v_do_plano
		and not exists (select 1 from public.jogadores where id = v_eu and titulos ? v_titulo) then
		return privado.recusa('titulo_desconhecido');
	end if;
	update public.jogadores set titulo = v_titulo where id = v_eu;
	if not found then
		return privado.recusa('sem_fazenda');
	end if;
	return privado.aceita(jsonb_build_object('titulo', v_titulo));
end;
$$;


-- ---------------------------------------------------------------------------
-- Placares
-- ---------------------------------------------------------------------------

-- Grava o valor de um jogador num placar: troca, ou soma se `p_somar`.
create function privado.pontuar(p_jogador uuid, p_metrica text, p_periodo text, p_valor bigint, p_somar boolean) returns void
language sql set search_path = ''
as $$
	insert into public.placares as p (metrica, periodo, jogador_id, valor)
	values (p_metrica, p_periodo, p_jogador, greatest(0, p_valor))
	on conflict (metrica, periodo, jogador_id) do update set
		valor = case when p_somar then p.valor + excluded.valor else excluded.valor end,
		atualizado_em = case
			when (case when p_somar then p.valor + excluded.valor else excluded.valor end) is distinct from p.valor then now()
			else p.atualizado_em end;
$$;

-- Nível e tiles desbloqueados acompanham a fazenda por gatilho: qualquer
-- caminho que mude um dos dois atualiza o placar.
create function privado.placar_da_fazenda() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
	if tg_op = 'INSERT' or new.nivel is distinct from old.nivel then
		perform privado.pontuar(new.jogador_id, 'nivel', 'geral', new.nivel, false);
	end if;
	if tg_op = 'INSERT' or new.terrenos is distinct from old.terrenos then
		perform privado.pontuar(new.jogador_id, 'tiles', 'geral',
			(select count(*) from privado.casas_da_area(new.terrenos)), false);
	end if;
	return null;
end;
$$;

create trigger fazenda_no_placar after insert or update of nivel, terrenos on public.fazendas
	for each row execute function privado.placar_da_fazenda();

-- A Fortuna pelo livro de operações: tudo o que o servidor pagou ao jogador
-- por venda e por produção. O que veio do save do aparelho não entra.
create function privado.fortuna_pelo_historico(p_jogador uuid) returns bigint
language sql stable set search_path = ''
as $$
	select coalesce(sum(privado.numero(o.resultado, '{transacao,moedas}', 0)), 0)::bigint
	from public.operacoes o
	where o.jogador_id = p_jogador and o.tipo in ('vender', 'vender_tudo', 'coletar_producao');
$$;

-- Refaz os placares gerais a partir das fazendas e do livro. Serve para
-- conferir e para corrigir, sem depender de nada que o cliente mande.
create function privado.recalcular_placares() returns void
language plpgsql set search_path = ''
as $$
begin
	insert into public.placares as p (metrica, periodo, jogador_id, valor)
	select m.metrica, 'geral', f.jogador_id, m.valor
	from public.fazendas f
	cross join lateral (values
		('nivel', f.nivel::bigint),
		('tiles', (select count(*) from privado.casas_da_area(f.terrenos))),
		('fortuna', privado.fortuna_pelo_historico(f.jogador_id))) as m(metrica, valor)
	on conflict (metrica, periodo, jogador_id) do update set
		valor = excluded.valor,
		atualizado_em = case when excluded.valor is distinct from p.valor then now() else p.atualizado_em end;
	-- Quem nunca vendeu nada não tem linha de Fortuna.
	delete from public.placares where metrica = 'fortuna' and periodo = 'geral' and valor = 0;
end;
$$;

-- "geral", "semana" e "season" viram o período de agora; "semana:<n>" e
-- "season:<n>" pedem um período guardado. Null se não é um período.
create function privado.periodo_do_ranking(p_periodo text) returns text
language plpgsql stable set search_path = ''
as $$
declare
	v_pedido text := coalesce(nullif(p_periodo, ''), 'geral');
begin
	if v_pedido = 'geral' then
		return 'geral';
	elsif v_pedido = 'semana' then
		return 'semana:' || (privado.periodo('semanal', now()) ->> 'numero');
	elsif v_pedido = 'season' then
		return 'season:' || coalesce((select numero::text from public.seasons
			where comeca_em <= now() and termina_em > now() order by numero desc limit 1), '0');
	elsif v_pedido ~ '^(semana|season):[0-9]{1,9}$' then
		return v_pedido;
	end if;
	return null;
end;
$$;

-- Um ranking. `p_visao`: "global" ou "amigos". Devolve as primeiras linhas, a
-- posição de quem pediu e quantos jogadores pontuaram.
create function public.ranking(p_metrica text, p_visao text default 'global', p_periodo text default 'geral', p_limite int default null) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_metrica jsonb := privado.mon(array['rankings', 'metricas', coalesce(p_metrica, '')]);
	v_visao text := coalesce(nullif(p_visao, ''), 'global');
	v_periodo text := privado.periodo_do_ranking(p_periodo);
	v_limite int;
	v_linhas jsonb;
	v_eu_linha jsonb;
	v_total bigint;
begin
	if jsonb_typeof(v_metrica) is distinct from 'object' then
		return privado.recusa('metrica_desconhecida');
	end if;
	if v_visao not in ('global', 'amigos') then
		return privado.recusa('visao_desconhecida');
	end if;
	if v_periodo is null or not (v_metrica -> 'periodos') ? split_part(v_periodo, ':', 1) then
		return privado.recusa('periodo_desconhecido');
	end if;
	v_limite := least(greatest(coalesce(p_limite, privado.numero(privado.mon('{rankings}'), '{tamanho_da_pagina}', 50)::int), 1), 100);

	with base as (
		select p.jogador_id, p.valor, p.atualizado_em
		from public.placares p
		where p.metrica = p_metrica and p.periodo = v_periodo and p.valor > 0
			and (v_visao = 'global' or p.jogador_id = v_eu or privado.sao_amigos(v_eu, p.jogador_id))
	), em_ordem as (
		select b.*, row_number() over (order by b.valor desc, b.atualizado_em, b.jogador_id) as posicao,
			count(*) over () as total
		from base b
	), com_nome as (
		select o.posicao, o.total, o.jogador_id, o.valor, coalesce(j.apelido, '') as apelido,
			privado.titulo_de(o.jogador_id) as titulo,
			coalesce((select a.produto from privado.assinatura_de(o.jogador_id) a), '') as plano
		from em_ordem o join public.jogadores j on j.id = o.jogador_id
		where o.posicao <= v_limite or o.jogador_id = v_eu
	)
	select
		coalesce(jsonb_agg(jsonb_build_object('posicao', posicao, 'id', jogador_id, 'apelido', apelido, 'titulo', titulo,
			'plano', plano, 'valor', valor, 'eu', jogador_id = v_eu) order by posicao) filter (where posicao <= v_limite), '[]'::jsonb),
		(jsonb_agg(jsonb_build_object('posicao', posicao, 'valor', valor)) filter (where jogador_id = v_eu)) -> 0,
		coalesce(max(total), 0)
	into v_linhas, v_eu_linha, v_total
	from com_nome;

	return privado.aceita(jsonb_build_object(
		'metrica', p_metrica, 'visao', v_visao, 'periodo', v_periodo, 'linhas', v_linhas,
		'eu', v_eu_linha, 'total', coalesce(v_total, 0), 'agora', extract(epoch from now())));
end;
$$;


-- ---------------------------------------------------------------------------
-- Seasons
-- ---------------------------------------------------------------------------

-- Dá as recompensas de um nível do passe a quem ainda não pegou. Devolve o
-- que entregou, ou null se o nível não existe ou já foi resgatado.
create function privado.entregar_nivel_do_passe(p_season public.seasons, p_jogador uuid, p_nivel int, p_trilha text) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_itens jsonb := privado.config('season') #> array['passe', 'niveis', (p_nivel - 1)::text, p_trilha];
	v_feito boolean;
begin
	if p_nivel < 1 or p_trilha not in ('gratis', 'premium') or jsonb_typeof(v_itens) is distinct from 'object' then
		return null;
	end if;
	if p_trilha = 'gratis' then
		update public.season_jogadores set gratis_resgatados = gratis_resgatados || p_nivel
		where season = p_season.numero and jogador_id = p_jogador and not p_nivel = any (gratis_resgatados)
		returning true into v_feito;
	else
		update public.season_jogadores set premium_resgatados = premium_resgatados || p_nivel
		where season = p_season.numero and jogador_id = p_jogador and premium and not p_nivel = any (premium_resgatados)
		returning true into v_feito;
	end if;
	if not coalesce(v_feito, false) then
		return null;
	end if;
	return privado.entregar(p_jogador, v_itens, 'passe', 'season:' || p_season.numero || ':' || p_trilha || ':' || p_nivel, p_season.nome);
end;
$$;

-- Nível do passe para uma pontuação (0 = nenhum nível liberado ainda).
create function privado.nivel_do_passe(p_pontos bigint) returns int
language sql stable set search_path = ''
as $$
	select least(
		(p_pontos / greatest(1, privado.numero(privado.config('season'), '{passe,pontos_por_nivel}', 1)::bigint))::int,
		coalesce(jsonb_array_length(case when jsonb_typeof(privado.config('season') #> '{passe,niveis}') = 'array'
			then privado.config('season') #> '{passe,niveis}' end), 0));
$$;

-- Fecha as Seasons que acabaram: posição final de cada jogador, recompensas
-- por posição, por participação e por passe completo, e os níveis do passe
-- que ficaram sem resgatar. Cada Season fecha uma única vez (`encerrada_em`),
-- e cada jogador recebe uma única vez (`premio_final`).
create function privado.encerrar_seasons() returns int
language plpgsql set search_path = ''
as $$
declare
	v_season public.seasons;
	v_cfg jsonb := coalesce(privado.config('season'), '{}'::jsonb);
	v_fim jsonb := coalesce(privado.config('season') -> 'fim', '{}'::jsonb);
	v_niveis int := coalesce(jsonb_array_length(case when jsonb_typeof(v_cfg #> '{passe,niveis}') = 'array' then v_cfg #> '{passe,niveis}' end), 0);
	v_por_nivel bigint := greatest(1, privado.numero(v_cfg, '{passe,pontos_por_nivel}', 1)::bigint);
	v_linha record;
	v_premio jsonb;
	v_um jsonb;
	v_itens jsonb;
	v_nivel int;
	v_fechadas int := 0;
begin
	for v_season in
		select * from public.seasons where termina_em <= now() and encerrada_em is null
		order by numero for update skip locked
	loop
		for v_linha in
			select s.jogador_id, s.pontos, s.premium, s.gratis_resgatados, s.premium_resgatados,
				row_number() over (order by s.pontos desc, s.atualizado_em, s.jogador_id) as posicao
			from public.season_jogadores s
			where s.season = v_season.numero and s.pontos > 0 and s.premio_final is null
		loop
			-- A fazenda fica travada enquanto recebe.
			perform 1 from public.fazendas where jogador_id = v_linha.jogador_id for update;
			if not found then
				continue;
			end if;
			v_premio := jsonb_build_object('posicao', v_linha.posicao, 'pontos', v_linha.pontos, 'entregas', '[]'::jsonb);
			-- Por posição: a primeira faixa em que o jogador cabe.
			select faixa -> 'itens' into v_itens
			from jsonb_array_elements(case when jsonb_typeof(v_fim -> 'posicoes') = 'array' then v_fim -> 'posicoes' else '[]'::jsonb end)
				with ordinality as t(faixa, ordem)
			where privado.numero(faixa, '{ate}', 0) >= v_linha.posicao
			order by privado.numero(faixa, '{ate}', 0), ordem limit 1;
			if found and jsonb_typeof(v_itens) = 'object' then
				v_um := privado.entregar(v_linha.jogador_id, v_itens, 'season', 'season:' || v_season.numero || ':posicao', v_season.nome);
				v_premio := jsonb_set(v_premio, '{entregas}', (v_premio -> 'entregas') || jsonb_build_array(v_um || jsonb_build_object('motivo', 'posicao')));
			elsif v_linha.pontos >= privado.numero(v_fim, '{participacao,pontos_minimos}', 0)::bigint
				and jsonb_typeof(v_fim #> '{participacao,itens}') = 'object' then
				v_um := privado.entregar(v_linha.jogador_id, v_fim #> '{participacao,itens}', 'season', 'season:' || v_season.numero || ':participacao', v_season.nome);
				v_premio := jsonb_set(v_premio, '{entregas}', (v_premio -> 'entregas') || jsonb_build_array(v_um || jsonb_build_object('motivo', 'participacao')));
			end if;
			-- Passe completo.
			if v_niveis > 0 and v_linha.pontos >= v_niveis * v_por_nivel and jsonb_typeof(v_fim #> '{conclusao_do_passe,itens}') = 'object' then
				v_um := privado.entregar(v_linha.jogador_id, v_fim #> '{conclusao_do_passe,itens}', 'season', 'season:' || v_season.numero || ':passe', v_season.nome);
				v_premio := jsonb_set(v_premio, '{entregas}', (v_premio -> 'entregas') || jsonb_build_array(v_um || jsonb_build_object('motivo', 'passe')));
			end if;
			-- O que o jogador liberou no passe e não resgatou vai junto.
			for v_nivel in 1 .. least(v_niveis, (v_linha.pontos / v_por_nivel)::int) loop
				v_um := privado.entregar_nivel_do_passe(v_season, v_linha.jogador_id, v_nivel, 'gratis');
				if v_um is not null then
					v_premio := jsonb_set(v_premio, '{entregas}', (v_premio -> 'entregas') || jsonb_build_array(v_um || jsonb_build_object('motivo', 'passe_gratis', 'nivel', v_nivel)));
				end if;
				if v_linha.premium then
					v_um := privado.entregar_nivel_do_passe(v_season, v_linha.jogador_id, v_nivel, 'premium');
					if v_um is not null then
						v_premio := jsonb_set(v_premio, '{entregas}', (v_premio -> 'entregas') || jsonb_build_array(v_um || jsonb_build_object('motivo', 'passe_premium', 'nivel', v_nivel)));
					end if;
				end if;
			end loop;
			update public.season_jogadores set posicao_final = v_linha.posicao, premio_final = v_premio
			where season = v_season.numero and jogador_id = v_linha.jogador_id;
			update public.fazendas set revisao = revisao + 1, atualizada_em = now() where jogador_id = v_linha.jogador_id;
		end loop;
		update public.seasons set encerrada_em = now() where numero = v_season.numero;
		v_fechadas := v_fechadas + 1;
	end loop;
	return v_fechadas;
end;
$$;

-- A Season que está valendo agora. Se nenhuma vale, fecha as que acabaram e
-- abre a próxima: começa onde a anterior terminou (ou na âncora de
-- data/season.json), com o tema seguinte da lista. Linha nula se as Seasons
-- ainda não começaram ou não há tema configurado.
create function privado.season_atual() returns public.seasons
language plpgsql set search_path = ''
as $$
declare
	v_season public.seasons;
	v_cfg jsonb := privado.config('season');
	v_temas jsonb;
	v_tema jsonb;
	v_duracao double precision;
	v_base timestamptz;
	v_numero int;
	v_comeca timestamptz;
begin
	select * into v_season from public.seasons where comeca_em <= now() and termina_em > now() order by numero desc limit 1;
	if found then
		return v_season;
	end if;
	v_temas := case when jsonb_typeof(v_cfg -> 'temas') = 'array' then v_cfg -> 'temas' else '[]'::jsonb end;
	if v_cfg is null or jsonb_array_length(v_temas) = 0 then
		return null;
	end if;
	-- Uma de cada vez: quem chega junto espera e encontra a Season já aberta.
	perform pg_advisory_xact_lock(hashtext('colheita.season'));
	select * into v_season from public.seasons where comeca_em <= now() and termina_em > now() order by numero desc limit 1;
	if found then
		return v_season;
	end if;
	perform privado.encerrar_seasons();
	v_duracao := greatest(1, privado.numero(v_cfg, '{dias}', 30)::double precision) * 86400.0;
	select coalesce(max(numero), 0) + 1, max(termina_em) into v_numero, v_base from public.seasons;
	v_base := coalesce(v_base, to_timestamp(privado.numero(v_cfg, '{ancora}', 0)::double precision));
	if v_base > now() then
		return null;
	end if;
	-- Se passou mais de uma Season inteira sem ninguém jogar, a nova começa
	-- no ciclo em que o agora cai, e não no passado.
	v_comeca := v_base + make_interval(secs => floor(extract(epoch from (now() - v_base)) / v_duracao) * v_duracao);
	v_tema := v_temas -> ((v_numero - 1) % jsonb_array_length(v_temas));
	insert into public.seasons (numero, tema, nome, cultura, comeca_em, termina_em)
	values (v_numero, coalesce(v_tema ->> 'id', ''), coalesce(v_tema ->> 'nome', 'Season ' || v_numero),
		case when privado.cultura(v_tema ->> 'cultura') is not null then v_tema ->> 'cultura' else '' end,
		v_comeca, v_comeca + make_interval(secs => v_duracao))
	on conflict (numero) do nothing;
	select * into v_season from public.seasons where numero = v_numero;
	return v_season;
end;
$$;

-- A linha do jogador na Season, criada na primeira vez. As missões da Season
-- guardam o valor da estatística nesse instante: o progresso conta daí.
create function privado.entrar_na_season(p_season public.seasons, p_jogador uuid) returns public.season_jogadores
language plpgsql set search_path = ''
as $$
declare
	v_linha public.season_jogadores;
	f public.fazendas;
	v_missoes jsonb := '{}'::jsonb;
	v_m jsonb;
begin
	select * into v_linha from public.season_jogadores where season = p_season.numero and jogador_id = p_jogador;
	if found then
		return v_linha;
	end if;
	select * into f from public.fazendas where jogador_id = p_jogador;
	if not found then
		return null;
	end if;
	for v_m in select m from jsonb_array_elements(case when jsonb_typeof(privado.config('season') -> 'missoes') = 'array'
		then privado.config('season') -> 'missoes' else '[]'::jsonb end) as t(m)
	loop
		v_missoes := v_missoes || jsonb_build_object(v_m ->> 'id', jsonb_build_object(
			'inicio', privado.valor_da_estatistica(f, replace(v_m ->> 'estatistica', '@cultura', p_season.cultura)),
			'resgatada', false));
	end loop;
	insert into public.season_jogadores (season, jogador_id, missoes) values (p_season.numero, p_jogador, v_missoes)
	on conflict (season, jogador_id) do nothing;
	select * into v_linha from public.season_jogadores where season = p_season.numero and jogador_id = p_jogador;
	return v_linha;
end;
$$;

-- Soma pontos da Season ao jogador e leva o total para o placar.
create function privado.pontuar_season(p_jogador uuid, p_pontos bigint) returns void
language plpgsql set search_path = ''
as $$
declare
	v_season public.seasons;
	v_total bigint;
begin
	if p_pontos is null or p_pontos <= 0 then
		return;
	end if;
	v_season := privado.season_atual();
	if v_season.numero is null then
		return;
	end if;
	perform privado.entrar_na_season(v_season, p_jogador);
	update public.season_jogadores set pontos = pontos + p_pontos, atualizado_em = now()
	where season = v_season.numero and jogador_id = p_jogador
	returning pontos into v_total;
	perform privado.pontuar(p_jogador, 'season', 'season:' || v_season.numero, v_total, false);
end;
$$;

-- Pontos da Season que uma operação aceita rende. Colheita: o XP de tabela da
-- cultura (sem bônus de assinatura), com o acréscimo da cultura do tema.
-- Missão do jogo resgatada: valor fixo por período.
create function privado.pontos_da_operacao(p_tipo text, p_resultado jsonb) returns bigint
language plpgsql set search_path = ''
as $$
declare
	v_cfg jsonb := privado.config('season') -> 'pontos';
	v_season public.seasons;
	v_pontos bigint;
begin
	if v_cfg is null then
		return 0;
	end if;
	if p_tipo = 'colher' then
		v_pontos := privado.numero(privado.cultura(p_resultado ->> 'cultura'), '{xp}', 0)::bigint
			* greatest(0, privado.numero(v_cfg, '{por_xp_de_colheita}', 0)::bigint);
		-- A Season pode nascer nesta colheita: season_atual() cria se faltar.
		v_season := privado.season_atual();
		if v_season.numero is not null and v_season.cultura <> '' and v_season.cultura = p_resultado ->> 'cultura' then
			v_pontos := v_pontos + v_pontos * greatest(0, privado.numero(v_cfg, '{bonus_da_cultura_pct}', 0)::bigint) / 100;
		end if;
		return v_pontos;
	elsif p_tipo = 'resgatar_missao' then
		return greatest(0, privado.numero(v_cfg, array['por_missao', p_resultado ->> 'periodo'], 0)::bigint);
	end if;
	return 0;
end;
$$;

-- Compra o passe premium da Season com Gemas.
create function privado.op_comprar_passe(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_season public.seasons := privado.season_atual();
	v_linha public.season_jogadores;
	v_preco bigint := greatest(0, privado.numero(privado.config('season'), '{passe,preco_premium_gemas}', 0)::bigint);
begin
	if v_season.numero is null then
		return privado.recusa('sem_season');
	end if;
	v_linha := privado.entrar_na_season(v_season, f.jogador_id);
	if v_linha.premium then
		return privado.recusa('ja_tem');
	end if;
	if f.gemas < v_preco then
		return privado.recusa('sem_gemas', jsonb_build_object('falta', v_preco - f.gemas));
	end if;
	perform privado.mexer_gemas(f.jogador_id, -v_preco, 'passe', 'season:' || v_season.numero);
	update public.season_jogadores set premium = true where season = v_season.numero and jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object('season', v_season.numero, 'gemas', v_preco,
		'transacao', jsonb_build_object('tipo', 'passe_premium', 'season', v_season.numero, 'gemas', -v_preco)));
end;
$$;

-- Gira a roleta de Gemas: {"custo": o preço que o jogador viu}. O primeiro
-- giro do dia é grátis; os pagos custam cada vez mais no mesmo dia. Se o
-- preço que a tela mostrava não é mais o de agora, recusa sem cobrar.
create function privado.op_girar_roleta(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_cfg jsonb := privado.mon('{roleta_gemas}');
	v_situacao jsonb := privado.situacao_da_roleta_de_gemas(f.jogador_id);
	v_custo bigint;
	v_gratis boolean;
	v_premio jsonb;
	v_entregue jsonb;
	v_giro bigint;
begin
	if not coalesce((v_situacao ->> 'ligada')::boolean, false) then
		return privado.recusa('roleta_desligada');
	end if;
	v_gratis := (v_situacao ->> 'gratis_restantes')::int > 0;
	v_custo := (v_situacao ->> 'custo')::bigint;
	if d ? 'custo' and privado.numero(d, '{custo}', -1)::bigint <> v_custo then
		return privado.recusa('preco_mudou', jsonb_build_object('custo', v_custo));
	end if;
	if f.gemas < v_custo then
		return privado.recusa('sem_gemas', jsonb_build_object('falta', v_custo - f.gemas));
	end if;
	v_premio := privado.sortear(v_cfg -> 'premios');
	if v_premio is null then
		return privado.recusa('roleta_desligada');
	end if;
	insert into public.giros_da_roleta (jogador_id, dia, gratis, custo, premio)
	values (f.jogador_id, privado.dia_de_hoje(), v_gratis, v_custo, '{}'::jsonb) returning id into v_giro;
	perform privado.mexer_gemas(f.jogador_id, -v_custo, 'roleta', 'giro:' || v_giro);
	v_entregue := privado.entregar(f.jogador_id, v_premio -> 'itens', 'roleta', 'premio:' || v_giro);
	v_premio := jsonb_build_object('id', v_premio ->> 'id', 'nome', v_premio ->> 'nome', 'indice', v_premio -> 'indice', 'itens', v_entregue);
	update public.giros_da_roleta set premio = v_premio where id = v_giro;
	return privado.aceita(jsonb_build_object('premio', v_premio, 'custo', v_custo, 'gratis', v_gratis,
		'niveis_ganhos', v_entregue -> 'niveis_ganhos',
		'roleta', privado.situacao_da_roleta_de_gemas(f.jogador_id),
		'saldo_de_gemas', (select gemas from public.fazendas where jogador_id = f.jogador_id),
		'transacao', jsonb_build_object('tipo', 'roleta_de_gemas', 'custo', v_custo) || (v_entregue - 'niveis_ganhos')));
end;
$$;

-- Resgata um nível do passe: {"nivel", "trilha": "gratis" | "premium"}.
create function privado.op_resgatar_passe(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_season public.seasons := privado.season_atual();
	v_linha public.season_jogadores;
	v_nivel int := privado.inteiro(d, 'nivel');
	v_trilha text := coalesce(d ->> 'trilha', 'gratis');
	v_entregue jsonb;
begin
	if v_season.numero is null then
		return privado.recusa('sem_season');
	end if;
	if v_nivel is null or v_trilha not in ('gratis', 'premium')
		or jsonb_typeof(privado.config('season') #> array['passe', 'niveis', (v_nivel - 1)::text, v_trilha]) is distinct from 'object' then
		return privado.recusa('nivel_desconhecido');
	end if;
	v_linha := privado.entrar_na_season(v_season, f.jogador_id);
	if v_trilha = 'premium' and not v_linha.premium then
		return privado.recusa('sem_passe_premium');
	end if;
	if v_nivel > privado.nivel_do_passe(v_linha.pontos) then
		return privado.recusa('nivel_bloqueado', jsonb_build_object('falta',
			v_nivel * greatest(1, privado.numero(privado.config('season'), '{passe,pontos_por_nivel}', 1)::bigint) - v_linha.pontos));
	end if;
	v_entregue := privado.entregar_nivel_do_passe(v_season, f.jogador_id, v_nivel, v_trilha);
	if v_entregue is null then
		return privado.recusa('ja_resgatada');
	end if;
	return privado.aceita(jsonb_build_object('nivel', v_nivel, 'trilha', v_trilha, 'itens', v_entregue,
		'niveis_ganhos', v_entregue -> 'niveis_ganhos',
		'transacao', jsonb_build_object('tipo', 'passe', 'nivel', v_nivel, 'trilha', v_trilha) || (v_entregue - 'niveis_ganhos')));
end;
$$;

-- Resgata uma missão da Season: {"missao"}. A recompensa são pontos da Season.
create function privado.op_resgatar_missao_da_season(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_season public.seasons := privado.season_atual();
	v_linha public.season_jogadores;
	v_id text := coalesce(d ->> 'missao', '');
	v_modelo jsonb;
	v_alvo bigint;
	v_progresso bigint;
	v_pontos bigint;
begin
	if v_season.numero is null then
		return privado.recusa('sem_season');
	end if;
	select m into v_modelo from jsonb_array_elements(case when jsonb_typeof(privado.config('season') -> 'missoes') = 'array'
		then privado.config('season') -> 'missoes' else '[]'::jsonb end) as t(m) where m ->> 'id' = v_id limit 1;
	v_linha := privado.entrar_na_season(v_season, f.jogador_id);
	if v_modelo is null or not v_linha.missoes ? v_id then
		return privado.recusa('missao_desconhecida');
	end if;
	if coalesce((v_linha.missoes #>> array[v_id, 'resgatada'])::boolean, false) then
		return privado.recusa('ja_resgatada');
	end if;
	v_alvo := greatest(1, privado.numero(v_modelo, '{alvo}', 1)::bigint);
	v_progresso := greatest(0, privado.valor_da_estatistica(f, replace(v_modelo ->> 'estatistica', '@cultura', v_season.cultura))
		- privado.numero(v_linha.missoes, array[v_id, 'inicio'], 0)::bigint);
	if v_progresso < v_alvo then
		return privado.recusa('missao_incompleta', jsonb_build_object('falta', v_alvo - v_progresso));
	end if;
	v_pontos := greatest(0, privado.numero(v_modelo, '{pontos}', 0)::bigint);
	update public.season_jogadores set missoes = jsonb_set(missoes, array[v_id, 'resgatada'], 'true'::jsonb)
	where season = v_season.numero and jogador_id = f.jogador_id;
	perform privado.pontuar_season(f.jogador_id, v_pontos);
	return privado.aceita(jsonb_build_object('missao', v_id, 'pontos', v_pontos,
		'transacao', jsonb_build_object('tipo', 'missao_da_season', 'missao', v_id, 'pontos', v_pontos)));
end;
$$;

-- Tudo o que a tela da Season mostra para o jogador.
create function public.season() returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	f public.fazendas;
	v_season public.seasons;
	v_linha public.season_jogadores;
	v_cfg jsonb := coalesce(privado.config('season'), '{}'::jsonb);
	v_por_nivel bigint := greatest(1, privado.numero(v_cfg, '{passe,pontos_por_nivel}', 1)::bigint);
	v_nivel int;
	v_anterior jsonb;
begin
	select * into f from public.fazendas where jogador_id = v_eu;
	if not found then
		return privado.recusa('sem_fazenda');
	end if;
	v_season := privado.season_atual();
	-- O resultado da última Season encerrada que o jogador ainda não viu.
	select jsonb_build_object('numero', s.numero, 'nome', s.nome, 'posicao', sj.posicao_final, 'premio', sj.premio_final)
	into v_anterior
	from public.season_jogadores sj join public.seasons s on s.numero = sj.season
	where sj.jogador_id = v_eu and sj.premio_final is not null and not sj.resultado_visto
	order by sj.season desc limit 1;
	if v_season.numero is null then
		return privado.aceita(jsonb_build_object('ativa', false, 'agora', extract(epoch from now()), 'resultado_anterior', v_anterior));
	end if;
	v_linha := privado.entrar_na_season(v_season, v_eu);
	v_nivel := privado.nivel_do_passe(v_linha.pontos);
	return privado.aceita(jsonb_build_object(
		'ativa', true,
		'agora', extract(epoch from now()),
		'numero', v_season.numero,
		'tema', v_season.tema,
		'nome', v_season.nome,
		'cultura', v_season.cultura,
		'bonus_da_cultura_pct', privado.numero(v_cfg, '{pontos,bonus_da_cultura_pct}', 0)::int,
		'comeca_em', extract(epoch from v_season.comeca_em),
		'termina_em', extract(epoch from v_season.termina_em),
		'pontos', v_linha.pontos,
		'pontos_por_nivel', v_por_nivel,
		'nivel', v_nivel,
		'premium', v_linha.premium,
		'preco_premium', privado.numero(v_cfg, '{passe,preco_premium_gemas}', 0)::int,
		'gemas', f.gemas,
		'posicao', (select count(*) + 1 from public.season_jogadores o
			where o.season = v_season.numero and v_linha.pontos > 0
				and (o.pontos > v_linha.pontos or (o.pontos = v_linha.pontos and (o.atualizado_em, o.jogador_id) < (v_linha.atualizado_em, v_linha.jogador_id)))),
		'niveis', coalesce((
			select jsonb_agg(jsonb_build_object(
				'nivel', ordem, 'gratis', n -> 'gratis', 'premium', n -> 'premium',
				'liberado', ordem <= v_nivel,
				'gratis_resgatado', ordem::int = any (v_linha.gratis_resgatados),
				'premium_resgatado', ordem::int = any (v_linha.premium_resgatados)) order by ordem)
			from jsonb_array_elements(case when jsonb_typeof(v_cfg #> '{passe,niveis}') = 'array' then v_cfg #> '{passe,niveis}' else '[]'::jsonb end)
				with ordinality as t(n, ordem)), '[]'::jsonb),
		'missoes', coalesce((
			select jsonb_agg(jsonb_build_object(
				'id', m ->> 'id', 'texto', m ->> 'texto',
				'alvo', greatest(1, privado.numero(m, '{alvo}', 1)::bigint),
				'pontos', privado.numero(m, '{pontos}', 0)::bigint,
				'progresso', least(greatest(1, privado.numero(m, '{alvo}', 1)::bigint), greatest(0,
					privado.valor_da_estatistica(f, replace(m ->> 'estatistica', '@cultura', v_season.cultura))
					- privado.numero(v_linha.missoes, array[m ->> 'id', 'inicio'], 0)::bigint)),
				'resgatada', coalesce((v_linha.missoes #>> array[m ->> 'id', 'resgatada'])::boolean, false)) order by ordem)
			from jsonb_array_elements(case when jsonb_typeof(v_cfg -> 'missoes') = 'array' then v_cfg -> 'missoes' else '[]'::jsonb end)
				with ordinality as t(m, ordem)
			where v_linha.missoes ? (m ->> 'id')), '[]'::jsonb),
		'resultado_anterior', v_anterior));
end;
$$;

-- O jogador viu o resultado da Season encerrada: não aparece de novo.
create function public.marcar_resultado_da_season_visto() returns jsonb
language sql security definer set search_path = ''
as $$
	with feito as (
		update public.season_jogadores set resultado_visto = true
		where jogador_id = privado.eu() and premio_final is not null and not resultado_visto
		returning 1)
	select privado.aceita(jsonb_build_object('marcados', (select count(*) from feito)));
$$;

-- Fecha as Seasons vencidas agora, sem esperar um jogador entrar. Para uma
-- tarefa agendada (service_role).
create function public.encerrar_seasons() returns jsonb
language plpgsql security definer set search_path = ''
as $$
begin
	perform pg_advisory_xact_lock(hashtext('colheita.season'));
	return privado.aceita(jsonb_build_object('fechadas', privado.encerrar_seasons()));
end;
$$;


-- ---------------------------------------------------------------------------
-- Anúncio recompensado e roleta
-- ---------------------------------------------------------------------------

-- Giros com anúncio que já contam no limite de hoje: os confirmados,
-- entregues ou não. O giro grátis do dia não entra na conta.
create function privado.giros_de_hoje(p_jogador uuid, p_ponto text) returns int
language sql stable set search_path = ''
as $$
	select count(*)::int from public.anuncios
	where jogador_id = p_jogador and ponto = p_ponto and dia = privado.dia_de_hoje()
		and confirmado_em is not null and provedor <> 'gratis';
$$;

-- Giros com anúncio confirmados nos últimos 60 minutos.
create function privado.giros_na_hora(p_jogador uuid, p_ponto text) returns int
language sql stable set search_path = ''
as $$
	select count(*)::int from public.anuncios
	where jogador_id = p_jogador and ponto = p_ponto
		and confirmado_em > now() - interval '1 hour' and provedor <> 'gratis';
$$;

-- Giros grátis (sem anúncio) já usados hoje, e quantos ainda sobram.
create function privado.gratis_de_hoje(p_jogador uuid, p_ponto text) returns int
language sql stable set search_path = ''
as $$
	select count(*)::int from public.anuncios
	where jogador_id = p_jogador and ponto = p_ponto and dia = privado.dia_de_hoje() and provedor = 'gratis';
$$;

create function privado.gratis_restantes(p_jogador uuid, p_ponto text) returns int
language sql stable set search_path = ''
as $$
	select greatest(0, greatest(0, privado.numero(privado.mon(array['anuncios', p_ponto]), '{gratis_por_dia}', 0)::int)
		- privado.gratis_de_hoje(p_jogador, p_ponto));
$$;

-- Segundos (unix) em que o próximo giro com anúncio fica liberado; 0 se já
-- está. Vale o que vier depois: o intervalo desde o último giro ou a saída do
-- giro mais antigo da janela de uma hora, quando o limite por hora encheu.
create function privado.proximo_giro(p_jogador uuid, p_ponto text) returns double precision
language plpgsql stable set search_path = ''
as $$
declare
	v_cfg jsonb := coalesce(privado.mon(array['anuncios', p_ponto]), '{}'::jsonb);
	v_por_hora int := greatest(0, privado.numero(v_cfg, '{por_hora}', 0)::int);
	v_libera timestamptz;
	v_da_hora timestamptz;
begin
	select max(coalesce(entregue_em, confirmado_em))
			+ make_interval(secs => privado.numero(v_cfg, '{intervalo_s}', 0)::double precision)
		into v_libera
	from public.anuncios
	where jogador_id = p_jogador and ponto = p_ponto and confirmado_em is not null and provedor <> 'gratis';
	if v_por_hora > 0 then
		select confirmado_em + interval '1 hour' into v_da_hora
		from public.anuncios
		where jogador_id = p_jogador and ponto = p_ponto and provedor <> 'gratis'
			and confirmado_em > now() - interval '1 hour'
		order by confirmado_em desc offset v_por_hora - 1 limit 1;
		if v_da_hora is not null and (v_libera is null or v_da_hora > v_libera) then
			v_libera := v_da_hora;
		end if;
	end if;
	return case when v_libera is not null and v_libera > now() then extract(epoch from v_libera) else 0 end;
end;
$$;

-- Os prêmios de uma roleta para desenhar: o jogador vê a chance de cada um,
-- em porcentagem.
create function privado.premios_com_chance(p_premios jsonb) returns jsonb
language sql stable set search_path = ''
as $$
	select coalesce((
		select jsonb_agg(jsonb_build_object('id', p ->> 'id', 'nome', p ->> 'nome', 'itens', p -> 'itens',
			'chance_pct', round(100.0 * greatest(0, privado.numero(p, '{peso}', 0))
				/ greatest(1, (select sum(greatest(0, privado.numero(q, '{peso}', 0)))
					from jsonb_array_elements(case when jsonb_typeof(p_premios) = 'array' then p_premios else '[]'::jsonb end) as u(q))), 1)) order by ordem)
		from jsonb_array_elements(case when jsonb_typeof(p_premios) = 'array' then p_premios else '[]'::jsonb end)
			with ordinality as t(p, ordem)), '[]'::jsonb);
$$;

-- Sorteia um prêmio pelos pesos. Devolve o prêmio com "indice" (a fatia da
-- roda), ou nulo se a lista não serve. O sorteio é sempre do servidor.
create function privado.sortear(p_premios jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_total numeric;
	v_sorteio numeric;
	v_premio jsonb;
	v_indice int;
	r record;
begin
	if jsonb_typeof(p_premios) is distinct from 'array' then
		return null;
	end if;
	select coalesce(sum(greatest(0, privado.numero(p, '{peso}', 0))), 0) into v_total from jsonb_array_elements(p_premios) as t(p);
	if v_total <= 0 then
		return null;
	end if;
	v_sorteio := random()::numeric * v_total;
	for r in select p, (ordem - 1)::int as indice from jsonb_array_elements(p_premios) with ordinality as t(p, ordem) order by ordem loop
		if privado.numero(r.p, '{peso}', 0) > 0 then
			v_premio := r.p;
			v_indice := r.indice;
			v_sorteio := v_sorteio - privado.numero(r.p, '{peso}', 0);
			exit when v_sorteio < 0;
		end if;
	end loop;
	return v_premio || jsonb_build_object('indice', v_indice);
end;
$$;

-- Quanto custa, em Gemas, o giro pago de número `p_pagos` + 1 do dia. Os
-- primeiros saem da lista "custos"; depois dela cada giro custa
-- "crescimento_depois_pct" a mais que o anterior, até "custo_maximo".
create function privado.custo_do_giro(p_cfg jsonb, p_pagos int) returns bigint
language plpgsql immutable set search_path = ''
as $$
declare
	v_custos jsonb := case when jsonb_typeof(p_cfg -> 'custos') = 'array' then p_cfg -> 'custos' else '[]'::jsonb end;
	v_quantos int := jsonb_array_length(v_custos);
	v_teto numeric := greatest(1, privado.numero(p_cfg, '{custo_maximo}', 1000000));
	v_fator numeric := 1 + greatest(0, privado.numero(p_cfg, '{crescimento_depois_pct}', 0)) / 100.0;
	v_custo numeric;
begin
	if v_quantos = 0 then
		return v_teto::bigint;
	end if;
	if p_pagos < v_quantos then
		return least(v_teto, greatest(1, (v_custos ->> greatest(0, p_pagos))::numeric))::bigint;
	end if;
	v_custo := greatest(1, (v_custos ->> (v_quantos - 1))::numeric);
	-- Sobe um giro por vez, parando no teto: a conta nunca estoura.
	for i in 1 .. least(p_pagos - v_quantos + 1, 200) loop
		v_custo := ceil(v_custo * v_fator);
		exit when v_custo >= v_teto;
	end loop;
	return least(v_teto, v_custo)::bigint;
end;
$$;

-- A situação da roleta de Gemas para o jogador.
create function privado.situacao_da_roleta_de_gemas(p_jogador uuid) returns jsonb
language plpgsql stable set search_path = ''
as $$
declare
	v_cfg jsonb := privado.mon('{roleta_gemas}');
	v_gratis int;
	v_pagos int;
	v_gratis_por_dia int;
begin
	if jsonb_typeof(v_cfg) is distinct from 'object' or coalesce(v_cfg ->> 'ligada', 'false') <> 'true' then
		return jsonb_build_object('ligada', false);
	end if;
	select count(*) filter (where gratis), count(*) filter (where not gratis) into v_gratis, v_pagos
	from public.giros_da_roleta where jogador_id = p_jogador and dia = privado.dia_de_hoje();
	v_gratis_por_dia := greatest(0, privado.numero(v_cfg, '{gratis_por_dia}', 0)::int);
	return jsonb_build_object(
		'ligada', true,
		'premios', privado.premios_com_chance(v_cfg -> 'premios'),
		'gratis_restantes', greatest(0, v_gratis_por_dia - v_gratis),
		'pagos_hoje', v_pagos,
		'custo', case when v_gratis < v_gratis_por_dia then 0 else privado.custo_do_giro(v_cfg, v_pagos) end,
		-- Os próximos custos pagos, para o jogador ver a escada antes de gastar.
		'proximos_custos', (select jsonb_agg(privado.custo_do_giro(v_cfg, v_pagos + n) order by n) from generate_series(0, 5) as t(n)));
end;
$$;

-- A situação das duas roletas para o jogador. A de anúncio: os prêmios (para
-- desenhar), quantos giros sobram hoje e nesta hora, o giro grátis, quando o
-- próximo libera e se há um giro esperando o prêmio. A de Gemas vem em "gemas".
create function public.roleta() returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_cfg jsonb := privado.mon('{anuncios,roleta}');
	v_por_dia int;
	v_por_hora int;
begin
	if not exists (select 1 from public.fazendas where jogador_id = v_eu) then
		return privado.recusa('sem_fazenda');
	end if;
	if jsonb_typeof(v_cfg) is distinct from 'object' then
		return privado.recusa('ponto_desconhecido');
	end if;
	v_por_dia := greatest(0, privado.numero(v_cfg, '{por_dia}', 0)::int);
	v_por_hora := greatest(0, privado.numero(v_cfg, '{por_hora}', 0)::int);
	return privado.aceita(jsonb_build_object(
		'agora', extract(epoch from now()),
		'por_dia', v_por_dia,
		'restantes', greatest(0, v_por_dia - privado.giros_de_hoje(v_eu, 'roleta')),
		'por_hora', v_por_hora,
		'restantes_na_hora', case when v_por_hora > 0 then greatest(0, v_por_hora - privado.giros_na_hora(v_eu, 'roleta')) else null end,
		'gratis_restantes', privado.gratis_restantes(v_eu, 'roleta'),
		'proximo_em', privado.proximo_giro(v_eu, 'roleta'),
		'premios', privado.premios_com_chance(v_cfg -> 'premios'),
		-- Giro já confirmado e ainda não entregue (o jogo fechou no meio).
		'pendente', (select id from public.anuncios
			where jogador_id = v_eu and ponto = 'roleta' and confirmado_em is not null and entregue_em is null
			order by confirmado_em desc limit 1),
		'gemas', privado.situacao_da_roleta_de_gemas(v_eu),
		'saldo_de_gemas', (select gemas from public.fazendas where jogador_id = v_eu),
		'provedores', coalesce(privado.mon('{anuncios,provedores}'), '{}'::jsonb),
		'admob', coalesce(privado.mon('{anuncios,admob}'), '{}'::jsonb),
		'duracao_do_simulado_s', privado.numero(privado.mon('{anuncios}'), '{duracao_do_simulado_s}', 5),
		'aceita_confirmacao_do_cliente', coalesce(privado.mon('{anuncios,aceita_confirmacao_do_cliente}') #>> '{}', 'false') = 'true'));
end;
$$;

-- O jogador pediu para girar a roleta de anúncio. Se o giro grátis do dia
-- ainda não saiu, o pedido já volta confirmado e sem anúncio. Senão confere
-- os limites do dia e da hora e o intervalo, e devolve o id do pedido: é ele
-- que o provedor confirma.
create function public.pedir_anuncio(p_ponto text default 'roleta') returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_ponto text := coalesce(nullif(p_ponto, ''), 'roleta');
	v_cfg jsonb;
	v_por_dia int;
	v_por_hora int;
	v_proximo double precision;
	v_id uuid;
begin
	-- Só a roleta existe por enquanto; outro ponto de oferta entra aqui.
	if v_ponto <> 'roleta' then
		return privado.recusa('ponto_desconhecido');
	end if;
	v_cfg := privado.mon(array['anuncios', v_ponto]);
	if jsonb_typeof(v_cfg) is distinct from 'object' then
		return privado.recusa('ponto_desconhecido');
	end if;
	-- A fazenda travada põe em fila os pedidos do mesmo jogador.
	perform 1 from public.fazendas where jogador_id = v_eu for update;
	if not found then
		return privado.recusa('sem_fazenda');
	end if;
	if privado.gratis_de_hoje(v_eu, v_ponto) < greatest(0, privado.numero(v_cfg, '{gratis_por_dia}', 0)::int) then
		delete from public.anuncios where jogador_id = v_eu and ponto = v_ponto and confirmado_em is null;
		insert into public.anuncios (jogador_id, ponto, dia, confirmado_em, provedor)
		values (v_eu, v_ponto, privado.dia_de_hoje(), now(), 'gratis') returning id into v_id;
		return privado.aceita(jsonb_build_object('anuncio', v_id, 'gratis', true, 'agora', extract(epoch from now())));
	end if;
	v_por_dia := greatest(0, privado.numero(v_cfg, '{por_dia}', 0)::int);
	if privado.giros_de_hoje(v_eu, v_ponto) >= v_por_dia then
		return privado.recusa('limite_diario', jsonb_build_object('por_dia', v_por_dia));
	end if;
	v_por_hora := greatest(0, privado.numero(v_cfg, '{por_hora}', 0)::int);
	v_proximo := privado.proximo_giro(v_eu, v_ponto);
	if v_por_hora > 0 and privado.giros_na_hora(v_eu, v_ponto) >= v_por_hora then
		return privado.recusa('limite_por_hora', jsonb_build_object('por_hora', v_por_hora,
			'falta', greatest(0, v_proximo - extract(epoch from now()))));
	end if;
	if v_proximo > 0 then
		return privado.recusa('cedo_demais', jsonb_build_object('falta', v_proximo - extract(epoch from now())));
	end if;
	-- Pedido antigo que nunca foi confirmado não serve mais.
	delete from public.anuncios where jogador_id = v_eu and ponto = v_ponto and confirmado_em is null;
	insert into public.anuncios (jogador_id, ponto, dia) values (v_eu, v_ponto, privado.dia_de_hoje()) returning id into v_id;
	return privado.aceita(jsonb_build_object('anuncio', v_id, 'agora', extract(epoch from now()),
		'minimo_assistido_s', privado.numero(v_cfg, '{minimo_assistido_s}', 0)));
end;
$$;

-- Marca o pedido como assistido até o fim. Confere dono, validade, tempo
-- mínimo assistido e o limite do dia. Confirmar de novo não muda nada.
create function privado.confirmar_anuncio(p_anuncio uuid, p_jogador uuid, p_provedor text, p_transacao text) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_anuncio public.anuncios;
	v_cfg jsonb;
begin
	select * into v_anuncio from public.anuncios where id = p_anuncio for update;
	if not found or (p_jogador is not null and v_anuncio.jogador_id <> p_jogador) then
		return privado.recusa('anuncio_desconhecido');
	end if;
	if v_anuncio.confirmado_em is not null then
		return privado.aceita(jsonb_build_object('repetida', true));
	end if;
	v_cfg := coalesce(privado.mon(array['anuncios', v_anuncio.ponto]), '{}'::jsonb);
	if v_anuncio.pedido_em + make_interval(secs => privado.numero(privado.mon('{anuncios}'), '{validade_do_pedido_s}', 900)::double precision) < now() then
		return privado.recusa('anuncio_vencido');
	end if;
	if v_anuncio.pedido_em + make_interval(secs => privado.numero(v_cfg, '{minimo_assistido_s}', 0)::double precision) > now() then
		return privado.recusa('cedo_demais', jsonb_build_object('falta',
			extract(epoch from v_anuncio.pedido_em) + privado.numero(v_cfg, '{minimo_assistido_s}', 0)::double precision - extract(epoch from now())));
	end if;
	if privado.giros_de_hoje(v_anuncio.jogador_id, v_anuncio.ponto) >= greatest(0, privado.numero(v_cfg, '{por_dia}', 0)::int) then
		return privado.recusa('limite_diario');
	end if;
	if privado.numero(v_cfg, '{por_hora}', 0)::int > 0
		and privado.giros_na_hora(v_anuncio.jogador_id, v_anuncio.ponto) >= privado.numero(v_cfg, '{por_hora}', 0)::int then
		return privado.recusa('limite_por_hora');
	end if;
	begin
		update public.anuncios set confirmado_em = now(), provedor = coalesce(p_provedor, ''), transacao = nullif(p_transacao, ''),
			dia = privado.dia_de_hoje()
		where id = p_anuncio;
	exception when unique_violation then
		-- A mesma confirmação do provedor já foi usada em outro pedido.
		return privado.recusa('transacao_repetida');
	end;
	return privado.aceita();
end;
$$;

-- Confirmação que vem do provedor de anúncios, já com a assinatura conferida
-- pela Edge Function. Só o service_role chama.
create function public.confirmar_anuncio(p_anuncio uuid, p_jogador uuid, p_provedor text, p_transacao text) returns jsonb
language plpgsql security definer set search_path = ''
as $$
begin
	if p_provedor is null or p_provedor = '' or p_transacao is null or p_transacao = '' then
		return privado.recusa('dados_invalidos');
	end if;
	return privado.confirmar_anuncio(p_anuncio, p_jogador, p_provedor, p_transacao);
end;
$$;

-- Confirmação dada pelo próprio jogo: o anúncio simulado do desenvolvimento e
-- as redes que não avisam o servidor. Só vale com
-- "anuncios.aceita_confirmacao_do_cliente" ligado; o limite do dia, o
-- intervalo e o tempo mínimo continuam valendo.
create function public.concluir_anuncio(p_anuncio uuid) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
begin
	if coalesce(privado.mon('{anuncios,aceita_confirmacao_do_cliente}') #>> '{}', 'false') <> 'true' then
		return privado.recusa('confirmacao_do_cliente_desligada');
	end if;
	perform 1 from public.fazendas where jogador_id = v_eu for update;
	return privado.confirmar_anuncio(p_anuncio, v_eu, 'cliente', null);
end;
$$;

-- Sorteia e entrega o prêmio de um anúncio confirmado. O sorteio é do
-- servidor. Pedir de novo devolve o mesmo prêmio, sem entregar outra vez.
create function public.receber_premio(p_anuncio uuid) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_anuncio public.anuncios;
	v_premios jsonb;
	v_premio jsonb;
	v_indice int;
	v_entregue jsonb;
	v_resultado jsonb;
	v_por_dia int;
begin
	perform 1 from public.fazendas where jogador_id = v_eu for update;
	if not found then
		return privado.recusa('sem_fazenda');
	end if;
	select * into v_anuncio from public.anuncios where id = p_anuncio and jogador_id = v_eu for update;
	if not found then
		return privado.recusa('anuncio_desconhecido');
	end if;
	v_por_dia := greatest(0, privado.numero(privado.mon(array['anuncios', v_anuncio.ponto]), '{por_dia}', 0)::int);
	if v_anuncio.entregue_em is not null then
		return privado.aceita(jsonb_build_object('premio', v_anuncio.premio, 'repetida', true,
			'restantes', greatest(0, v_por_dia - privado.giros_de_hoje(v_eu, v_anuncio.ponto)),
			'gratis_restantes', privado.gratis_restantes(v_eu, v_anuncio.ponto),
			'proximo_em', privado.proximo_giro(v_eu, v_anuncio.ponto), 'agora', extract(epoch from now())));
	end if;
	if v_anuncio.confirmado_em is null then
		return privado.recusa('anuncio_nao_confirmado');
	end if;
	v_premios := privado.mon(array['anuncios', v_anuncio.ponto, 'premios']);
	if jsonb_typeof(v_premios) is distinct from 'array' then
		return privado.recusa('ponto_desconhecido');
	end if;
	v_premio := privado.sortear(v_premios);
	if v_premio is null then
		return privado.recusa('ponto_desconhecido');
	end if;
	v_indice := (v_premio ->> 'indice')::int;
	v_entregue := privado.entregar(v_eu, v_premio -> 'itens', 'anuncio', v_anuncio.ponto || ':' || p_anuncio::text);
	v_premio := jsonb_build_object('id', v_premio ->> 'id', 'nome', v_premio ->> 'nome', 'indice', v_indice, 'itens', v_entregue);
	update public.anuncios set entregue_em = now(), premio = v_premio where id = p_anuncio;
	-- Entra no livro de operações (e no histórico do jogador) como as outras recompensas.
	v_resultado := privado.aceita(jsonb_build_object('premio', v_premio, 'niveis_ganhos', v_entregue -> 'niveis_ganhos',
		'transacao', jsonb_build_object('tipo', 'recompensa', 'origem', 'anuncio:' || v_anuncio.ponto) || (v_entregue - 'niveis_ganhos')));
	insert into public.operacoes (jogador_id, id_op, tipo, resultado) values (v_eu, 'anuncio:' || p_anuncio::text, 'recompensa', v_resultado);
	update public.fazendas set revisao = revisao + 1, atualizada_em = now() where jogador_id = v_eu;
	update public.jogadores set ultima_atividade = now() where id = v_eu;
	return v_resultado || jsonb_build_object(
		'restantes', greatest(0, v_por_dia - privado.giros_de_hoje(v_eu, v_anuncio.ponto)),
		'gratis_restantes', privado.gratis_restantes(v_eu, v_anuncio.ponto),
		'proximo_em', privado.proximo_giro(v_eu, v_anuncio.ponto), 'agora', extract(epoch from now()));
end;
$$;


-- ---------------------------------------------------------------------------
-- Regras da fazenda com os bônus do plano
-- ---------------------------------------------------------------------------

-- Colher: o plano pode aumentar o celeiro, o XP e o que o canteiro rende.
-- Nada disso entra na pontuação da Season (privado.pontos_da_operacao).
create or replace function privado.op_colher(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_casa public.casas;
	v_cultura jsonb;
	v_bonus jsonb := privado.bonus(f.jogador_id);
	v_falta double precision;
	v_quantidade int;
	v_xp int;
	v_capacidade int;
	v_espaco int;
	v_subiu int;
begin
	if v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	select * into v_casa from public.casas where jogador_id = f.jogador_id and x = v_x and y = v_y;
	if not found or v_casa.cultura is null then
		return privado.recusa('nada_plantado');
	end if;
	v_cultura := coalesce(privado.cultura(v_casa.cultura), '{}'::jsonb);
	v_falta := extract(epoch from v_casa.plantado_em) + privado.numero(v_cultura, '{tempo_crescimento_s}', 0)::double precision
		- extract(epoch from now());
	if v_falta > 0 then
		return privado.recusa('ainda_crescendo', jsonb_build_object('falta', v_falta, 'cultura', v_casa.cultura));
	end if;
	v_quantidade := privado.com_pct(privado.numero(v_cultura, '{colheita_por_tile}', 1)::int, privado.numero(v_bonus, '{colheita_pct}', 0)::int);
	v_xp := privado.com_pct(privado.numero(v_cultura, '{xp}', 0)::int, privado.numero(v_bonus, '{xp_pct}', 0)::int);
	-- A colheita entra inteira ou não entra: nada se perde.
	v_capacidade := privado.capacidade_com_bonus(f.deposito_nivel, v_bonus);
	if v_capacidade > 0 then
		v_espaco := greatest(0, v_capacidade - privado.total(f.colheita));
		if v_quantidade > v_espaco then
			return privado.recusa('deposito_cheio', jsonb_build_object(
				'cultura', v_casa.cultura, 'quantidade', v_quantidade, 'espaco', v_espaco));
		end if;
	end if;
	update public.casas set cultura = null, plantado_em = null, ajudas = 0
	where jogador_id = f.jogador_id and x = v_x and y = v_y;
	update public.fazendas set
		colheita = privado.somar(colheita, v_casa.cultura, v_quantidade),
		estatisticas = privado.somar(privado.somar(privado.somar(estatisticas,
			'colheitas', 1), 'unidades_colhidas', v_quantidade), 'colhidas_' || v_casa.cultura, v_quantidade)
	where jogador_id = f.jogador_id;
	-- O que foi colhido conta para a meta coletiva da semana.
	insert into public.contribuicoes (jogador_id, semana, unidades)
	values (f.jogador_id, (privado.periodo('semanal', now()) ->> 'numero')::int, v_quantidade)
	on conflict (jogador_id, semana) do update set unidades = public.contribuicoes.unidades + excluded.unidades;
	v_subiu := privado.ganhar_xp(f.jogador_id, v_xp);
	return privado.aceita(jsonb_build_object(
		'cultura', v_casa.cultura, 'quantidade', v_quantidade, 'xp', v_xp, 'niveis_ganhos', v_subiu,
		'transacao', jsonb_build_object('tipo', 'colheita', 'cultura', v_casa.cultura, 'quantidade', v_quantidade, 'xp', v_xp)
	));
end;
$$;

-- Recolher a produção: o plano pode encurtar o intervalo das construções.
create or replace function privado.op_coletar_producao(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_i int;
	v_tipo text;
	v_producao jsonb;
	v_intervalo double precision;
	v_maximo int;
	v_desde double precision;
	v_agora double precision := extract(epoch from now());
	v_quantidade int;
	v_moedas bigint;
	v_xp int;
	v_subiu int;
begin
	if v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	v_i := privado.indice_do_objeto(f.objetos, v_x, v_y);
	if v_i is null then
		return privado.recusa('sem_objeto');
	end if;
	v_tipo := f.objetos -> v_i ->> 'tipo';
	v_producao := privado.objeto(v_tipo) -> 'producao';
	if v_producao is null or jsonb_typeof(v_producao) <> 'object' or v_producao = '{}'::jsonb then
		return privado.recusa('nada_a_coletar');
	end if;
	v_intervalo := greatest(1.0, privado.numero(v_producao, '{intervalo_s}', 1)::double precision
		* (100 - least(90, greatest(0, privado.numero(privado.bonus(f.jogador_id), '{producao_velocidade_pct}', 0)::int))) / 100.0);
	v_maximo := greatest(1, privado.numero(v_producao, '{maximo}', 1)::int);
	v_desde := privado.numero(f.objetos -> v_i, '{desde}', 0)::double precision;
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
	v_subiu := privado.ganhar_xp(f.jogador_id, v_xp);
	return privado.aceita(jsonb_build_object(
		'objeto', v_tipo, 'quantidade', v_quantidade, 'moedas', v_moedas, 'xp', v_xp, 'niveis_ganhos', v_subiu,
		'transacao', jsonb_build_object('tipo', 'producao', 'objeto', v_tipo, 'quantidade', v_quantidade, 'moedas', v_moedas, 'xp', v_xp)
	));
end;
$$;

-- Pequena chance de achar uma Gema ao vender, com teto por dia. Devolve
-- quantas achou. O sorteio é do servidor.
create function privado.gema_da_venda(p_jogador uuid, p_valor bigint, p_id_op text) returns int
language plpgsql set search_path = ''
as $$
declare
	v_cfg jsonb := privado.mon('{gemas,ao_vender}');
	v_quantidade int;
begin
	if jsonb_typeof(v_cfg) is distinct from 'object' or privado.numero(v_cfg, '{chance_pct}', 0) <= 0
		or p_valor < privado.numero(v_cfg, '{valor_minimo_da_venda}', 0) then
		return 0;
	end if;
	if random() * 100 >= privado.numero(v_cfg, '{chance_pct}', 0)::double precision then
		return 0;
	end if;
	if (select count(*) from public.gemas_movimentos
		where jogador_id = p_jogador and origem = 'venda'
			and (em at time zone coalesce(privado.config('social') ->> 'fuso_do_dia', 'America/Sao_Paulo'))::date = privado.dia_de_hoje())
		>= privado.numero(v_cfg, '{maximo_por_dia}', 0)::int then
		return 0;
	end if;
	v_quantidade := greatest(0, privado.numero(v_cfg, '{quantidade}', 1)::int);
	return privado.mexer_gemas(p_jogador, v_quantidade, 'venda', p_id_op)::int;
end;
$$;


-- ---------------------------------------------------------------------------
-- Estado e o caminho das operações
-- ---------------------------------------------------------------------------

-- O estado ganha os bônus do plano (dentro de "fazenda", para as regras do
-- aparelho preverem igual) e o resumo do que é premium.
alter function privado.estado(uuid) rename to estado_ate_a_fase_2;

create function privado.estado(p_jogador uuid) returns jsonb
language sql stable set search_path = ''
as $$
	select case when e.estado is null then null else
		jsonb_set(e.estado, '{fazenda,bonus}', privado.bonus(p_jogador))
		|| jsonb_build_object('premium', jsonb_build_object(
			'assinatura', privado.resumo_da_assinatura(p_jogador),
			'titulo', privado.titulo_de(p_jogador)))
	end
	from (select privado.estado_ate_a_fase_2(p_jogador) as estado) e;
$$;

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
		when 'colocar_objeto' then privado.op_colocar_objeto(f, d)
		when 'mover_objeto' then privado.op_mover_objeto(f, d)
		when 'guardar_objeto' then privado.op_guardar_objeto(f, d)
		when 'coletar_producao' then privado.op_coletar_producao(f, d)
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
		if p_tipo in ('vender', 'vender_tudo', 'coletar_producao') then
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
			if p_tipo <> 'coletar_producao' then
				v_gemas := privado.gema_da_venda(p_jogador, v_fortuna, p_id_op);
				if v_gemas > 0 then
					v_resultado := v_resultado || jsonb_build_object('gemas_achadas', v_gemas);
				end if;
			end if;
		end if;
		perform privado.pontuar_season(p_jogador, privado.pontos_da_operacao(p_tipo, v_resultado));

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

-- A recompensa concedida pelo servidor diz de onde vieram as Gemas.
create or replace function public.conceder_recompensa(p_jogador uuid, p_id text, p_origem text, p_itens jsonb) returns jsonb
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
	v_entregue jsonb;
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
	v_entregue := privado.entregar(p_jogador,
		jsonb_build_object('moedas', v_moedas, 'gemas', v_gemas, 'xp', v_xp, 'sementes', v_sementes),
		'recompensa', coalesce(p_origem, ''));
	v_resultado := privado.aceita(jsonb_build_object(
		'niveis_ganhos', v_entregue -> 'niveis_ganhos',
		'transacao', jsonb_build_object('tipo', 'recompensa', 'origem', coalesce(p_origem, ''),
			'moedas', v_moedas, 'gemas', v_gemas, 'xp', v_xp, 'sementes', v_sementes)));
	insert into public.operacoes (jogador_id, id_op, tipo, resultado) values (p_jogador, p_id, 'recompensa', v_resultado);
	update public.fazendas set revisao = revisao + 1, atualizada_em = now()
	where jogador_id = p_jogador returning revisao into v_revisao;
	return v_resultado || jsonb_build_object('revisao', v_revisao);
end;
$$;


-- ---------------------------------------------------------------------------
-- Quem já jogava entra nos placares
-- ---------------------------------------------------------------------------

select privado.recalcular_placares();


-- ---------------------------------------------------------------------------
-- Quem pode chamar o quê
-- ---------------------------------------------------------------------------

revoke execute on all functions in schema public from public, anon, authenticated;
revoke execute on all functions in schema privado from public, anon, authenticated;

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
grant execute on function public.meta_coletiva() to authenticated;
-- Fase 3
grant execute on function public.gemas() to authenticated;
grant execute on function public.loja_premium() to authenticated;
grant execute on function public.compra_simulada(text, text) to authenticated;
grant execute on function public.definir_titulo(text) to authenticated;
grant execute on function public.ranking(text, text, text, int) to authenticated;
grant execute on function public.season() to authenticated;
grant execute on function public.marcar_resultado_da_season_visto() to authenticated;
grant execute on function public.roleta() to authenticated;
grant execute on function public.pedir_anuncio(text) to authenticated;
grant execute on function public.concluir_anuncio(uuid) to authenticated;
grant execute on function public.receber_premio(uuid) to authenticated;

-- Só o servidor (service_role): recompensas, avisos de pagamento, confirmação
-- de anúncio pelo provedor e o fechamento das Seasons.
grant execute on function public.conceder_recompensa(uuid, text, text, jsonb) to service_role;
grant execute on function public.pagamento_de_pacote(text, text, uuid, text, text) to service_role;
grant execute on function public.pagamento_de_assinatura(text, text, uuid, text, text, text, text, timestamptz) to service_role;
grant execute on function public.pagamento_desfeito(text, text, text) to service_role;
grant execute on function public.produto_a_venda(uuid, text) to service_role;
grant execute on function public.confirmar_anuncio(uuid, uuid, text, text) to service_role;
grant execute on function public.encerrar_seasons() to service_role;

grant execute on function privado.sao_amigos(uuid, uuid) to authenticated;
grant execute on function privado.tem_vinculo(uuid, uuid) to authenticated;
