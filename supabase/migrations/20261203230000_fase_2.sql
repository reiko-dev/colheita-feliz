-- Fase 2: progressão. Território por casa ou em bloco, construções e
-- decorações que o jogador posiciona, ferramentas, missões (diárias, semanais
-- e mensais), conquistas e a meta coletiva da semana entre amigos.
--
-- É a mesma regra de core/farm.gd e core/missoes.gd, com os mesmos motivos de
-- recusa. Os números vêm de public.config_jogo ("jogo", "construcoes" e
-- "missoes"), publicada a partir de data/. O relógio é sempre o do servidor.

-- ---------------------------------------------------------------------------
-- Esquema
-- ---------------------------------------------------------------------------

alter table public.config_jogo drop constraint config_jogo_chave_check;
alter table public.config_jogo add constraint config_jogo_chave_check
	check (chave in ('jogo', 'culturas', 'social', 'construcoes', 'missoes'));

alter table public.fazendas
	-- O que está no terreno: [{"tipo", "x", "y", "rot", "desde"}]. "desde" é o
	-- instante (unix, relógio do servidor) em que a produção começou a contar.
	add column objetos jsonb not null default '[]'::jsonb,
	-- Comprados e ainda não colocados: {"poco": 1, ...}
	add column guardados jsonb not null default '{}'::jsonb,
	add column ferramentas jsonb not null default '[]'::jsonb,
	-- {"diaria": {"periodo", "fim", "lista": [{"id", "estatistica", "alvo",
	-- "inicio", "moedas", "xp", "resgatada"}]}, "semanal": ..., "mensal": ...}
	add column missoes jsonb not null default '{}'::jsonb,
	-- Marcos já resgatados de cada conquista: {"colheitas": 2, ...}
	add column conquistas jsonb not null default '{}'::jsonb;

-- Quanto cada jogador colheu em cada semana, para a meta coletiva.
create table public.contribuicoes (
	jogador_id uuid not null references public.jogadores (id) on delete cascade,
	semana int not null,
	unidades bigint not null default 0 check (unidades >= 0),
	resgatada boolean not null default false,
	primary key (jogador_id, semana)
);
create index contribuicoes_da_semana on public.contribuicoes (semana);

alter table public.contribuicoes enable row level security;
create policy "contribuicoes: as minhas e as de amigos" on public.contribuicoes
	for select to authenticated
	using (jogador_id = (select auth.uid()) or privado.sao_amigos((select auth.uid()), jogador_id));
revoke all on public.contribuicoes from anon, authenticated;
grant select on public.contribuicoes to authenticated;


-- ---------------------------------------------------------------------------
-- Território: estágios, casas avulsas e blocos
-- ---------------------------------------------------------------------------

-- Índice (a partir de 0) do estágio da casa: o primeiro cujo limite a contém.
-- -1 se a casa fica fora do mapa.
create function privado.estagio_da_casa(p_x int, p_y int) returns int
language sql stable set search_path = ''
as $$
	select coalesce(min(i)::int - 1, -1)
	from jsonb_array_elements(coalesce(privado.config('jogo') #> '{territorio,estagios}', '[]'::jsonb))
		with ordinality as t(e, i)
	where p_x >= privado.numero(e, '{limite,0}', 0)::int
		and p_y >= privado.numero(e, '{limite,1}', 0)::int
		and p_x < privado.numero(e, '{limite,0}', 0)::int + privado.numero(e, '{limite,2}', 0)::int
		and p_y < privado.numero(e, '{limite,1}', 0)::int + privado.numero(e, '{limite,3}', 0)::int;
$$;

create function privado.nivel_do_estagio(p_indice int) returns int
language sql stable set search_path = ''
as $$
	select case when p_indice < 0 then 1 else greatest(1, privado.numero(
		privado.config('jogo') #> '{territorio,estagios}', array[p_indice::text, 'nivel_minimo'], 1)::int) end;
$$;

-- Retângulos dos terrenos pedidos. x1 e y1 ficam fora (como Rect2i.end). Uma
-- casa comprada sozinha fica na lista de terrenos como "casa:x:y" e vale um
-- retângulo de 1 x 1, desde que esteja dentro do mapa.
create or replace function privado.retangulos(p_terrenos text[]) returns table (id text, x0 int, y0 int, x1 int, y1 int)
language sql stable set search_path = ''
as $$
	with jogo as (select privado.config('jogo') as c)
	select 'inicial', 0, 0,
		privado.numero(c, '{area_jogavel,colunas}', 6)::int,
		privado.numero(c, '{area_jogavel,linhas}', 6)::int
	from jogo
	where 'inicial' = any (p_terrenos)
	union all
	select t ->> 'id',
		privado.numero(t, '{origem,0}', 0)::int,
		privado.numero(t, '{origem,1}', 0)::int,
		privado.numero(t, '{origem,0}', 0)::int + privado.numero(t, '{colunas}', 0)::int,
		privado.numero(t, '{origem,1}', 0)::int + privado.numero(t, '{linhas}', 0)::int
	from jogo, jsonb_array_elements(coalesce(c #> '{expansao,terrenos}', '[]'::jsonb)) as t
	where t ->> 'id' = any (p_terrenos) and t ->> 'id' <> 'inicial'
	union all
	select casa.id, m[1]::int, m[2]::int, m[1]::int + 1, m[2]::int + 1
	from (select distinct u as id from unnest(p_terrenos) as u) as casa,
		lateral regexp_match(casa.id, '^casa:(-?[0-9]{1,4}):(-?[0-9]{1,4})$') as m
	where m is not null and privado.estagio_da_casa(m[1]::int, m[2]::int) >= 0;
$$;

-- Todas as casas da área do jogador, sem repetir.
create function privado.casas_da_area(p_terrenos text[]) returns table (x int, y int)
language sql stable set search_path = ''
as $$
	select distinct gx, gy
	from privado.retangulos(p_terrenos) r,
		generate_series(r.x0, r.x1 - 1) as gx,
		generate_series(r.y0, r.y1 - 1) as gy;
$$;

-- Casas compradas além do terreno inicial. É o que faz o preço subir.
create function privado.casas_compradas(p_terrenos text[]) returns int
language sql stable set search_path = ''
as $$
	select greatest(0, (select count(*) from privado.casas_da_area(p_terrenos))::int
		- privado.numero(privado.config('jogo'), '{area_jogavel,colunas}', 6)::int
		* privado.numero(privado.config('jogo'), '{area_jogavel,linhas}', 6)::int);
$$;

-- Preço da próxima casa para quem já comprou `p_compradas`.
create function privado.preco_da_casa(p_compradas int) returns bigint
language sql stable set search_path = ''
as $$
	with r as (select coalesce(privado.config('jogo') #> '{territorio,casa}', '{}'::jsonb) as c)
	select privado.arredondar(
		privado.numero(c, '{moedas_base}', 0)::double precision
		* power(1.0::double precision + p_compradas::double precision
				/ greatest(1.0::double precision, privado.numero(c, '{escala}', 1)::double precision),
			privado.numero(c, '{expoente}', 1)::double precision))
	from r;
$$;

-- Soma do preço de `p_quantas` casas compradas uma atrás da outra.
create function privado.preco_de_casas(p_compradas int, p_quantas int) returns bigint
language sql stable set search_path = ''
as $$
	select coalesce(sum(privado.preco_da_casa(p_compradas + i)), 0)::bigint
	from generate_series(0, p_quantas - 1) as i;
$$;

-- Custo do bloco inteiro: {"moedas", "nivel", "casas"}. Só as casas que o
-- jogador ainda não tem entram na conta, e o bloco sai com desconto.
create function privado.custo_do_terreno(p_terrenos text[], p_id text) returns jsonb
language plpgsql stable set search_path = ''
as $$
declare
	r record;
	v_livres int;
	v_desconto int := least(100, greatest(0, privado.numero(privado.config('jogo'), '{territorio,desconto_do_bloco_pct}', 0)::int));
	v_estagio int;
begin
	select * into r from privado.retangulos(array[p_id]) limit 1;
	if not found then
		return jsonb_build_object('moedas', 0, 'nivel', 1, 'casas', 0);
	end if;
	select count(*)::int into v_livres
	from generate_series(r.x0, r.x1 - 1) as gx, generate_series(r.y0, r.y1 - 1) as gy
	where not exists (select 1 from privado.casas_da_area(p_terrenos) a where a.x = gx and a.y = gy);
	v_estagio := greatest(privado.estagio_da_casa(r.x0, r.y0), privado.estagio_da_casa(r.x1 - 1, r.y1 - 1));
	return jsonb_build_object(
		'moedas', (privado.preco_de_casas(privado.casas_compradas(p_terrenos), v_livres) * (100 - v_desconto) + 50) / 100,
		'nivel', privado.nivel_do_estagio(v_estagio),
		'casas', v_livres);
end;
$$;

-- Compra uma casa vizinha da área.
create function privado.op_comprar_casa(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_id text;
	v_estagio int;
	v_nivel int;
	v_preco bigint;
begin
	if v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	if privado.dentro_da_area(f.terrenos, v_x, v_y) then
		return privado.recusa('terreno_ja_comprado');
	end if;
	v_estagio := privado.estagio_da_casa(v_x, v_y);
	if v_estagio < 0 then
		return privado.recusa('fora_do_mapa');
	end if;
	v_id := 'casa:' || v_x || ':' || v_y;
	if not privado.terreno_encosta(f.terrenos, v_id) then
		return privado.recusa('terreno_distante');
	end if;
	v_nivel := privado.nivel_do_estagio(v_estagio);
	if f.nivel < v_nivel then
		return privado.recusa('nivel_baixo', jsonb_build_object('nivel', v_nivel));
	end if;
	v_preco := privado.preco_da_casa(privado.casas_compradas(f.terrenos));
	if f.moedas < v_preco then
		return privado.recusa('sem_moedas', jsonb_build_object('falta', v_preco - f.moedas));
	end if;
	update public.fazendas set
		moedas = moedas - v_preco,
		terrenos = terrenos || v_id,
		estatisticas = privado.somar(estatisticas, 'casas_compradas', 1)
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'moedas', v_preco,
		'transacao', jsonb_build_object('tipo', 'expansao', 'x', v_x, 'y', v_y, 'moedas', -v_preco)
	));
end;
$$;

-- Compra o bloco: ele passa a fazer parte da área jogável. As casas dele que
-- tinham sido compradas sozinhas saem da lista, porque o bloco as cobre.
create or replace function privado.op_comprar_terreno(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_id text := d ->> 'terreno';
	v_custo jsonb;
	v_moedas bigint;
	v_casas int;
	r record;
	v_terrenos text[];
begin
	if v_id is null or v_id = '' then
		return privado.recusa('terreno_desconhecido');
	end if;
	if v_id = any (f.terrenos) then
		return privado.recusa('terreno_ja_comprado');
	end if;
	if v_id = 'inicial' or not exists (
		select 1 from jsonb_array_elements(coalesce(privado.config('jogo') #> '{expansao,terrenos}', '[]'::jsonb)) as t
		where t ->> 'id' = v_id
	) then
		return privado.recusa('terreno_desconhecido');
	end if;
	v_custo := privado.custo_do_terreno(f.terrenos, v_id);
	v_casas := (v_custo ->> 'casas')::int;
	if v_casas <= 0 then
		return privado.recusa('terreno_ja_comprado');
	end if;
	if not privado.terreno_encosta(f.terrenos, v_id) then
		return privado.recusa('terreno_distante');
	end if;
	if f.nivel < (v_custo ->> 'nivel')::int then
		return privado.recusa('nivel_baixo', jsonb_build_object('nivel', (v_custo ->> 'nivel')::int));
	end if;
	v_moedas := (v_custo ->> 'moedas')::bigint;
	if f.moedas < v_moedas then
		return privado.recusa('sem_moedas', jsonb_build_object('falta', v_moedas - f.moedas));
	end if;
	select * into r from privado.retangulos(array[v_id]) limit 1;
	select coalesce(array_agg(t.id order by t.ordem), array[]::text[]) into v_terrenos
	from unnest(f.terrenos) with ordinality as t(id, ordem)
	where not exists (
		select 1 from regexp_match(t.id, '^casa:(-?[0-9]{1,4}):(-?[0-9]{1,4})$') as m
		where m is not null
			and m[1]::int >= r.x0 and m[1]::int < r.x1 and m[2]::int >= r.y0 and m[2]::int < r.y1
	);
	update public.fazendas set
		moedas = moedas - v_moedas,
		terrenos = v_terrenos || v_id,
		estatisticas = privado.somar(estatisticas, 'casas_compradas', v_casas)
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'terreno', v_id, 'moedas', v_moedas, 'casas', v_casas,
		'transacao', jsonb_build_object('tipo', 'expansao', 'terreno', v_id, 'moedas', -v_moedas)
	));
end;
$$;

-- A regra antiga (preço pelo número de terrenos comprados) saiu.
drop function privado.custo_da_expansao(int);


-- ---------------------------------------------------------------------------
-- Construções e decorações
-- ---------------------------------------------------------------------------

-- Dados de um item de data/construcoes.json ("objetos"), ou null.
create function privado.objeto(p_tipo text) returns jsonb
language sql stable set search_path = ''
as $$
	select case when p_tipo is null or p_tipo = '' then null
		else privado.config('construcoes') #> array['objetos', p_tipo] end;
$$;

-- Casas que o item ocupa: [largura, fundo]. Nos giros ímpares, trocam.
create function privado.tamanho_do_objeto(p_tipo text, p_rot int) returns int[]
language sql stable set search_path = ''
as $$
	with t as (
		select greatest(1, privado.numero(privado.objeto(p_tipo), '{tamanho,0}', 1)::int) as a,
			greatest(1, privado.numero(privado.objeto(p_tipo), '{tamanho,1}', 1)::int) as b
	)
	select case when ((coalesce(p_rot, 0) % 2) + 2) % 2 = 1 then array[b, a] else array[a, b] end from t;
$$;

-- Os objetos do terreno com o retângulo que cada um ocupa.
create function privado.objetos_no_chao(p_objetos jsonb)
returns table (indice int, tipo text, x0 int, y0 int, x1 int, y1 int, rot int, desde double precision)
language sql stable set search_path = ''
as $$
	select (i - 1)::int, o ->> 'tipo',
		privado.numero(o, '{x}', 0)::int, privado.numero(o, '{y}', 0)::int,
		privado.numero(o, '{x}', 0)::int + (privado.tamanho_do_objeto(o ->> 'tipo', privado.numero(o, '{rot}', 0)::int))[1],
		privado.numero(o, '{y}', 0)::int + (privado.tamanho_do_objeto(o ->> 'tipo', privado.numero(o, '{rot}', 0)::int))[2],
		privado.numero(o, '{rot}', 0)::int,
		privado.numero(o, '{desde}', 0)::double precision
	from jsonb_array_elements(case when jsonb_typeof(p_objetos) = 'array' then p_objetos else '[]'::jsonb end)
		with ordinality as t(o, i);
$$;

create function privado.casa_tem_objeto(p_objetos jsonb, p_x int, p_y int) returns boolean
language sql stable set search_path = ''
as $$
	select exists (
		select 1 from privado.objetos_no_chao(p_objetos) o
		where p_x >= o.x0 and p_x < o.x1 and p_y >= o.y0 and p_y < o.y1
	);
$$;

-- '' se o item cabe com o canto em (p_x, p_y), ou o motivo. `p_ignorar` é o
-- índice de um objeto que não conta como ocupação (o próprio, ao mover).
create function privado.objeto_cabe_em(f public.fazendas, p_tipo text, p_x int, p_y int, p_rot int, p_ignorar int default -1)
returns text
language plpgsql stable set search_path = ''
as $$
declare
	t int[] := privado.tamanho_do_objeto(p_tipo, p_rot);
	cx int;
	cy int;
begin
	for cx in p_x .. p_x + t[1] - 1 loop
		for cy in p_y .. p_y + t[2] - 1 loop
			if not privado.dentro_da_area(f.terrenos, cx, cy) then
				return 'fora_da_area';
			end if;
		end loop;
	end loop;
	if exists (
		select 1 from public.casas
		where jogador_id = f.jogador_id and x >= p_x and x < p_x + t[1] and y >= p_y and y < p_y + t[2]
	) then
		return 'casa_ocupada';
	end if;
	for cx in p_x .. p_x + t[1] - 1 loop
		for cy in p_y .. p_y + t[2] - 1 loop
			if privado.casa_e_do_deposito(f, cx, cy) then
				return 'casa_ocupada';
			end if;
		end loop;
	end loop;
	if exists (
		select 1 from privado.objetos_no_chao(f.objetos) o
		where o.indice <> p_ignorar
			and o.x0 < p_x + t[1] and p_x < o.x1 and o.y0 < p_y + t[2] and p_y < o.y1
	) then
		return 'casa_ocupada';
	end if;
	return '';
end;
$$;

-- Quantos o jogador tem do item, no terreno e guardados.
create function privado.quantos_tem(f public.fazendas, p_tipo text) returns int
language sql stable set search_path = ''
as $$
	select privado.quanto(f.guardados, p_tipo)
		+ (select count(*)::int from privado.objetos_no_chao(f.objetos) o where o.tipo = p_tipo);
$$;

-- Soma do efeito `p_nome` dos itens que estão no terreno. Cada tipo conta uma
-- vez só, mesmo com mais de um colocado.
create function privado.efeito_dos_objetos(p_objetos jsonb, p_nome text) returns int
language sql stable set search_path = ''
as $$
	select coalesce(sum(privado.numero(privado.objeto(tipo), array['efeito', p_nome], 0)::int), 0)::int
	from (select distinct o.tipo from privado.objetos_no_chao(p_objetos) o) as tipos;
$$;

-- Valor de uma venda com o bônus das construções (a banca de venda).
create function privado.com_bonus_de_venda(p_objetos jsonb, p_valor bigint) returns bigint
language sql stable set search_path = ''
as $$
	select p_valor + p_valor * privado.efeito_dos_objetos(p_objetos, 'bonus_de_venda_pct') / 100;
$$;

-- Tile e celeiro não entram em casa que tem objeto.
create or replace function privado.deposito_cabe_em(p_jogador uuid, p_terrenos text[], p_x int, p_y int) returns text
language plpgsql stable set search_path = ''
as $$
declare
	t int[] := privado.tamanho_do_deposito();
	cx int;
	cy int;
begin
	if t[1] <= 0 or t[2] <= 0 then
		return 'fora_da_area';
	end if;
	for cx in p_x .. p_x + t[1] - 1 loop
		for cy in p_y .. p_y + t[2] - 1 loop
			if not privado.dentro_da_area(p_terrenos, cx, cy) then
				return 'fora_da_area';
			end if;
		end loop;
	end loop;
	if exists (
		select 1 from public.casas
		where jogador_id = p_jogador
			and x >= p_x and x < p_x + t[1] and y >= p_y and y < p_y + t[2]
	) or exists (
		select 1 from public.fazendas fz, privado.objetos_no_chao(fz.objetos) o
		where fz.jogador_id = p_jogador
			and o.x0 < p_x + t[1] and p_x < o.x1 and o.y0 < p_y + t[2] and p_y < o.y1
	) then
		return 'casa_ocupada';
	end if;
	return '';
end;
$$;

create or replace function privado.op_colocar_terra(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
begin
	if v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	if not privado.dentro_da_area(f.terrenos, v_x, v_y) then
		return privado.recusa('fora_da_area');
	end if;
	if privado.casa_e_do_deposito(f, v_x, v_y) or privado.casa_tem_objeto(f.objetos, v_x, v_y)
		or exists (select 1 from public.casas where jogador_id = f.jogador_id and x = v_x and y = v_y) then
		return privado.recusa('casa_ocupada');
	end if;
	insert into public.casas (jogador_id, x, y) values (f.jogador_id, v_x, v_y);
	update public.fazendas set tiles_colocados = tiles_colocados + 1 where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object('transacao', jsonb_build_object('tipo', 'tile')));
end;
$$;

create or replace function privado.op_mover_tile(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_px int := privado.inteiro(d, 'para_x');
	v_py int := privado.inteiro(d, 'para_y');
	v_casa public.casas;
begin
	if v_x is null or v_y is null or v_px is null or v_py is null then
		return privado.recusa('dados_invalidos');
	end if;
	select * into v_casa from public.casas where jogador_id = f.jogador_id and x = v_x and y = v_y;
	if not found then
		return privado.recusa('sem_terra');
	end if;
	if not privado.dentro_da_area(f.terrenos, v_px, v_py) then
		return privado.recusa('fora_da_area');
	end if;
	if privado.casa_e_do_deposito(f, v_px, v_py) or privado.casa_tem_objeto(f.objetos, v_px, v_py)
		or exists (select 1 from public.casas where jogador_id = f.jogador_id and x = v_px and y = v_py) then
		return privado.recusa('casa_ocupada');
	end if;
	update public.casas set x = v_px, y = v_py where jogador_id = f.jogador_id and x = v_x and y = v_y;
	return privado.aceita(jsonb_build_object('cultura', coalesce(v_casa.cultura, '')));
end;
$$;

-- Compra o item. Ele vai para os guardados, e o jogador escolhe onde pôr.
create function privado.op_comprar_objeto(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_tipo text := d ->> 'objeto';
	v_dados jsonb := privado.objeto(v_tipo);
	v_minimo int;
	v_limite int;
	v_preco bigint;
begin
	if v_dados is null or jsonb_typeof(v_dados) <> 'object' then
		return privado.recusa('objeto_desconhecido');
	end if;
	v_minimo := greatest(1, privado.numero(v_dados, '{nivel_minimo}', 1)::int);
	if f.nivel < v_minimo then
		return privado.recusa('nivel_baixo', jsonb_build_object('nivel', v_minimo));
	end if;
	v_limite := privado.numero(v_dados, '{limite}', 0)::int;
	if v_limite > 0 and privado.quantos_tem(f, v_tipo) >= v_limite then
		return privado.recusa('limite_atingido', jsonb_build_object('limite', v_limite));
	end if;
	v_preco := greatest(0, privado.numero(v_dados, '{moedas}', 0)::bigint);
	if f.moedas < v_preco then
		return privado.recusa('sem_moedas', jsonb_build_object('falta', v_preco - f.moedas));
	end if;
	update public.fazendas set
		moedas = moedas - v_preco,
		guardados = privado.somar(guardados, v_tipo, 1),
		estatisticas = privado.somar(estatisticas, 'objetos_comprados', 1)
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'objeto', v_tipo, 'moedas', v_preco,
		'transacao', jsonb_build_object('tipo', 'compra_objeto', 'objeto', v_tipo, 'moedas', -v_preco)
	));
end;
$$;

-- Tira o item dos guardados e põe no terreno, onde o jogador escolheu.
create function privado.op_colocar_objeto(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_tipo text := d ->> 'objeto';
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_rot int := ((coalesce(privado.inteiro(d, 'rot'), 0) % 4) + 4) % 4;
	v_motivo text;
begin
	if v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	if privado.objeto(v_tipo) is null or jsonb_typeof(privado.objeto(v_tipo)) <> 'object' then
		return privado.recusa('objeto_desconhecido');
	end if;
	if privado.quanto(f.guardados, v_tipo) <= 0 then
		return privado.recusa('sem_objeto');
	end if;
	v_motivo := privado.objeto_cabe_em(f, v_tipo, v_x, v_y, v_rot);
	if v_motivo <> '' then
		return privado.recusa(v_motivo);
	end if;
	update public.fazendas set
		guardados = privado.somar(guardados, v_tipo, -1),
		objetos = objetos || jsonb_build_array(jsonb_build_object(
			'tipo', v_tipo, 'x', v_x, 'y', v_y, 'rot', v_rot, 'desde', extract(epoch from now())))
	where jogador_id = f.jogador_id;
	return privado.aceita();
end;
$$;

-- Índice do objeto com o canto em (p_x, p_y), ou null.
create function privado.indice_do_objeto(p_objetos jsonb, p_x int, p_y int) returns int
language sql stable set search_path = ''
as $$
	select o.indice from privado.objetos_no_chao(p_objetos) o where o.x0 = p_x and o.y0 = p_y limit 1;
$$;

-- Muda o item de lugar ou de giro. Não custa nada e a produção continua.
create function privado.op_mover_objeto(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_px int := privado.inteiro(d, 'para_x');
	v_py int := privado.inteiro(d, 'para_y');
	v_rot int := ((coalesce(privado.inteiro(d, 'rot'), 0) % 4) + 4) % 4;
	v_i int;
	v_motivo text;
begin
	if v_x is null or v_y is null or v_px is null or v_py is null then
		return privado.recusa('dados_invalidos');
	end if;
	v_i := privado.indice_do_objeto(f.objetos, v_x, v_y);
	if v_i is null then
		return privado.recusa('sem_objeto');
	end if;
	v_motivo := privado.objeto_cabe_em(f, f.objetos -> v_i ->> 'tipo', v_px, v_py, v_rot, v_i);
	if v_motivo <> '' then
		return privado.recusa(v_motivo);
	end if;
	update public.fazendas set
		objetos = jsonb_set(objetos, array[v_i::text],
			(objetos -> v_i) || jsonb_build_object('x', v_px, 'y', v_py, 'rot', v_rot))
	where jogador_id = f.jogador_id;
	return privado.aceita();
end;
$$;

-- Tira o item do terreno e guarda. O que ele estava produzindo se perde.
create function privado.op_guardar_objeto(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_i int;
	v_tipo text;
begin
	if v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	v_i := privado.indice_do_objeto(f.objetos, v_x, v_y);
	if v_i is null then
		return privado.recusa('sem_objeto');
	end if;
	v_tipo := f.objetos -> v_i ->> 'tipo';
	update public.fazendas set
		objetos = objetos - v_i,
		guardados = privado.somar(guardados, v_tipo, 1)
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object('objeto', v_tipo));
end;
$$;

-- Recolhe o que a construção produziu: as moedas e o XP entram na hora.
create function privado.op_coletar_producao(f public.fazendas, d jsonb) returns jsonb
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
	v_intervalo := greatest(1.0, privado.numero(v_producao, '{intervalo_s}', 1)::double precision);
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


-- ---------------------------------------------------------------------------
-- Ferramentas
-- ---------------------------------------------------------------------------

-- Compra a ferramenta. Ela vale para sempre.
create function privado.op_comprar_ferramenta(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_id text := d ->> 'ferramenta';
	v_dados jsonb := case when coalesce(v_id, '') = '' then null
		else privado.config('construcoes') #> array['ferramentas', v_id] end;
	v_minimo int;
	v_preco bigint;
begin
	if v_dados is null or jsonb_typeof(v_dados) <> 'object' then
		return privado.recusa('ferramenta_desconhecida');
	end if;
	if f.ferramentas ? v_id then
		return privado.recusa('ja_tem');
	end if;
	v_minimo := greatest(1, privado.numero(v_dados, '{nivel_minimo}', 1)::int);
	if f.nivel < v_minimo then
		return privado.recusa('nivel_baixo', jsonb_build_object('nivel', v_minimo));
	end if;
	v_preco := greatest(0, privado.numero(v_dados, '{moedas}', 0)::bigint);
	if f.moedas < v_preco then
		return privado.recusa('sem_moedas', jsonb_build_object('falta', v_preco - f.moedas));
	end if;
	update public.fazendas set
		moedas = moedas - v_preco,
		ferramentas = ferramentas || to_jsonb(v_id)
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'ferramenta', v_id, 'moedas', v_preco,
		'transacao', jsonb_build_object('tipo', 'compra_ferramenta', 'ferramenta', v_id, 'moedas', -v_preco)
	));
end;
$$;


-- ---------------------------------------------------------------------------
-- Plantar, colher e vender com as regras novas
-- ---------------------------------------------------------------------------

-- Com o poço no terreno, a planta já nasce adiantada.
create or replace function privado.op_plantar(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_id text := d ->> 'cultura';
	v_casa public.casas;
	v_quando timestamptz;
begin
	if v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	if privado.cultura(v_id) is null then
		return privado.recusa('cultura_desconhecida');
	end if;
	select * into v_casa from public.casas where jogador_id = f.jogador_id and x = v_x and y = v_y;
	if not found then
		return privado.recusa('sem_terra');
	end if;
	if v_casa.cultura is not null then
		return privado.recusa('ja_plantado');
	end if;
	if privado.quanto(f.sementes, v_id) <= 0 then
		return privado.recusa('sem_semente');
	end if;
	v_quando := now() - make_interval(secs =>
		privado.numero(privado.cultura(v_id), '{tempo_crescimento_s}', 0)::double precision
		* privado.efeito_dos_objetos(f.objetos, 'adianto_do_plantio_pct') / 100.0);
	update public.casas set cultura = v_id, plantado_em = v_quando, ajudas = 0
	where jogador_id = f.jogador_id and x = v_x and y = v_y;
	update public.fazendas set
		sementes = privado.somar(sementes, v_id, -1),
		estatisticas = privado.somar(estatisticas, 'plantios', 1)
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'plantado_em', extract(epoch from v_quando),
		'transacao', jsonb_build_object('tipo', 'plantio', 'cultura', v_id, 'quantidade', 1)
	));
end;
$$;

-- Número e fim do período em que `p_quando` cai: o dia vira à meia-noite do
-- fuso do jogo, a semana de domingo para segunda e o mês no dia 1.
create function privado.periodo(p_tipo text, p_quando timestamptz) returns jsonb
language plpgsql stable set search_path = ''
as $$
declare
	v_desloc bigint := privado.numero(privado.config('missoes'), '{deslocamento_do_dia_h}', 0)::bigint * 3600;
	v_local bigint := floor(extract(epoch from p_quando))::bigint + v_desloc;
	v_dia bigint := floor(v_local / 86400.0)::bigint;
	v_semana bigint;
	v_data timestamp;
begin
	if p_tipo = 'semanal' then
		-- O dia 0 (1/1/1970) foi uma quinta: somar 3 leva a virada para a segunda.
		v_semana := floor((v_dia + 3) / 7.0)::bigint;
		return jsonb_build_object('numero', v_semana, 'fim', ((v_semana + 1) * 7 - 3) * 86400 - v_desloc);
	elsif p_tipo = 'mensal' then
		v_data := to_timestamp(v_local) at time zone 'UTC';
		return jsonb_build_object(
			'numero', extract(year from v_data)::int * 12 + extract(month from v_data)::int - 1,
			'fim', extract(epoch from ((date_trunc('month', v_data) + interval '1 month') at time zone 'UTC'))::bigint - v_desloc);
	end if;
	return jsonb_build_object('numero', v_dia, 'fim', (v_dia + 1) * 86400 - v_desloc);
end;
$$;

create or replace function privado.op_colher(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_casa public.casas;
	v_cultura jsonb;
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
	v_quantidade := privado.numero(v_cultura, '{colheita_por_tile}', 1)::int;
	v_xp := privado.numero(v_cultura, '{xp}', 0)::int;
	-- A colheita entra inteira ou não entra: nada se perde.
	v_capacidade := privado.capacidade_do_deposito(f.deposito_nivel);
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

create or replace function privado.op_vender(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_id text := d ->> 'cultura';
	v_cultura jsonb := privado.cultura(v_id);
	v_quantidade int := privado.inteiro(d, 'quantidade');
	v_guardado int;
	v_valor bigint;
begin
	if v_cultura is null then
		return privado.recusa('cultura_desconhecida');
	end if;
	if v_quantidade is null or v_quantidade <= 0 then
		return privado.recusa('quantidade_invalida');
	end if;
	v_guardado := privado.quanto(f.colheita, v_id);
	if v_guardado < v_quantidade then
		return privado.recusa('sem_colheita', jsonb_build_object('falta', v_quantidade - v_guardado));
	end if;
	v_valor := privado.com_bonus_de_venda(f.objetos, privado.numero(v_cultura, '{preco_venda}', 0)::bigint * v_quantidade);
	update public.fazendas set
		moedas = moedas + v_valor,
		colheita = privado.somar(colheita, v_id, -v_quantidade),
		estatisticas = privado.somar(privado.somar(estatisticas, 'unidades_vendidas', v_quantidade), 'moedas_ganhas', v_valor)
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'cultura', v_id, 'quantidade', v_quantidade, 'valor', v_valor,
		'transacao', jsonb_build_object('tipo', 'venda', 'cultura', v_id, 'quantidade', v_quantidade, 'moedas', v_valor)
	));
end;
$$;

create or replace function privado.op_vender_tudo(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_item record;
	v_itens jsonb := '{}'::jsonb;
	v_colheita jsonb := f.colheita;
	v_quantidade bigint := 0;
	v_valor bigint := 0;
	v_cultura jsonb;
	v_guardado int;
begin
	for v_item in select chave from jsonb_object_keys(f.colheita) as t(chave) order by chave loop
		v_cultura := privado.cultura(v_item.chave);
		v_guardado := privado.quanto(f.colheita, v_item.chave);
		if v_cultura is null or v_guardado <= 0 then
			continue;
		end if;
		v_itens := v_itens || jsonb_build_object(v_item.chave, v_guardado);
		v_colheita := v_colheita || jsonb_build_object(v_item.chave, 0);
		v_quantidade := v_quantidade + v_guardado;
		v_valor := v_valor + v_guardado * privado.numero(v_cultura, '{preco_venda}', 0)::bigint;
	end loop;
	if v_quantidade = 0 then
		return privado.recusa('sem_colheita');
	end if;
	v_valor := privado.com_bonus_de_venda(f.objetos, v_valor);
	update public.fazendas set
		moedas = moedas + v_valor,
		colheita = v_colheita,
		estatisticas = privado.somar(privado.somar(estatisticas, 'unidades_vendidas', v_quantidade), 'moedas_ganhas', v_valor)
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'quantidade', v_quantidade, 'valor', v_valor, 'itens', v_itens,
		'transacao', jsonb_build_object('tipo', 'venda', 'cultura', '', 'quantidade', v_quantidade, 'moedas', v_valor, 'itens', v_itens)
	));
end;
$$;


-- ---------------------------------------------------------------------------
-- Missões e conquistas
-- ---------------------------------------------------------------------------

-- Valor atual de uma estatística. "@nivel" é o nível e "@casas" o tamanho da área.
create function privado.valor_da_estatistica(f public.fazendas, p_nome text) returns bigint
language sql stable set search_path = ''
as $$
	select case p_nome
		when '@nivel' then f.nivel::bigint
		when '@casas' then (select count(*) from privado.casas_da_area(f.terrenos))
		else trunc(privado.numero(f.estatisticas, array[p_nome], 0))::bigint
	end;
$$;

-- Valor de um par [base, por_nivel] no nível dado.
create function privado.valor_do_par(p_par jsonb, p_nivel int) returns bigint
language sql immutable set search_path = ''
as $$
	select case when jsonb_typeof(p_par) = 'array' and jsonb_array_length(p_par) > 0
		then greatest(0, privado.numero(p_par, '{0}', 0)::bigint
			+ privado.numero(p_par, '{1}', 0)::bigint * (greatest(1, p_nivel) - 1))
		else 0 end;
$$;

-- As missões do período `p_numero`, como Missoes.gerar: os modelos liberados
-- para o nível, a partir de uma posição que depende só do número do período.
create function privado.gerar_missoes(f public.fazendas, p_config jsonb, p_numero bigint) returns jsonb
language plpgsql stable set search_path = ''
as $$
declare
	v_elegiveis jsonb;
	v_total int;
	v_quantas int;
	v_lista jsonb := '[]'::jsonb;
	v_modelo jsonb;
	i int;
begin
	select coalesce(jsonb_agg(m order by ordem), '[]'::jsonb) into v_elegiveis
	from jsonb_array_elements(case when jsonb_typeof(p_config -> 'modelos') = 'array' then p_config -> 'modelos' else '[]'::jsonb end)
		with ordinality as t(m, ordem)
	where jsonb_typeof(m) = 'object' and privado.numero(m, '{nivel_minimo}', 1)::int <= f.nivel;
	v_total := jsonb_array_length(v_elegiveis);
	v_quantas := least(privado.numero(p_config, '{quantidade}', 0)::int, v_total);
	for i in 0 .. v_quantas - 1 loop
		v_modelo := v_elegiveis -> ((((p_numero * v_quantas + i) % v_total) + v_total) % v_total)::int;
		v_lista := v_lista || jsonb_build_array(jsonb_build_object(
			'id', coalesce(v_modelo ->> 'id', ''),
			'estatistica', coalesce(v_modelo ->> 'estatistica', ''),
			'alvo', greatest(1, privado.valor_do_par(v_modelo -> 'alvo', f.nivel)),
			'inicio', privado.valor_da_estatistica(f, coalesce(v_modelo ->> 'estatistica', '')),
			'moedas', privado.valor_do_par(v_modelo -> 'moedas', f.nivel),
			'xp', privado.valor_do_par(v_modelo -> 'xp', f.nivel),
			'resgatada', false));
	end loop;
	return v_lista;
end;
$$;

-- Troca as missões dos períodos que viraram, pelo relógio do servidor.
-- Devolve se alguma mudou.
create function privado.renovar_missoes(p_jogador uuid) returns boolean
language plpgsql set search_path = ''
as $$
declare
	f public.fazendas;
	v_periodos jsonb := privado.config('missoes') -> 'periodos';
	v_missoes jsonb;
	v_tipo text;
	v_periodo jsonb;
	v_mudou boolean := false;
begin
	if v_periodos is null or jsonb_typeof(v_periodos) <> 'object' then
		return false;
	end if;
	select * into f from public.fazendas where jogador_id = p_jogador for update;
	if not found then
		return false;
	end if;
	v_missoes := f.missoes;
	foreach v_tipo in array array['diaria', 'semanal', 'mensal'] loop
		continue when not v_periodos ? v_tipo;
		v_periodo := privado.periodo(v_tipo, now());
		continue when v_missoes ? v_tipo
			and privado.numero(v_missoes, array[v_tipo, 'periodo'], -1)::bigint = (v_periodo ->> 'numero')::bigint;
		v_missoes := v_missoes || jsonb_build_object(v_tipo, jsonb_build_object(
			'periodo', (v_periodo ->> 'numero')::bigint,
			'fim', (v_periodo ->> 'fim')::bigint,
			'lista', privado.gerar_missoes(f, v_periodos -> v_tipo, (v_periodo ->> 'numero')::bigint)));
		v_mudou := true;
	end loop;
	if v_mudou then
		-- A revisão não sobe: fazenda nova continua "sem uso" para a migração do
		-- save local, e o cliente compara o estado inteiro, não só a revisão.
		update public.fazendas set missoes = v_missoes where jogador_id = p_jogador;
	end if;
	return v_mudou;
end;
$$;

-- Entrega a recompensa de uma missão completa. Cada missão vale uma vez.
create function privado.op_resgatar_missao(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_tipo text := d ->> 'periodo';
	v_id text := d ->> 'missao';
	v_atual jsonb;
	v_missao jsonb;
	v_i int;
	v_alvo bigint;
	v_progresso bigint;
	v_moedas bigint;
	v_xp int;
	v_subiu int;
	v_estat text;
begin
	if v_tipo is null or v_tipo not in ('diaria', 'semanal', 'mensal') then
		return privado.recusa('missao_desconhecida');
	end if;
	v_atual := f.missoes -> v_tipo;
	-- Período que já virou: a missão não vale mais.
	if v_atual is null or extract(epoch from now()) >= privado.numero(v_atual, '{fim}', 0)::double precision then
		return privado.recusa('missao_desconhecida');
	end if;
	select m, (i - 1)::int into v_missao, v_i
	from jsonb_array_elements(v_atual -> 'lista') with ordinality as t(m, i)
	where m ->> 'id' = v_id limit 1;
	if not found then
		return privado.recusa('missao_desconhecida');
	end if;
	if coalesce((v_missao ->> 'resgatada')::boolean, false) then
		return privado.recusa('ja_resgatada');
	end if;
	v_alvo := greatest(1, privado.numero(v_missao, '{alvo}', 1)::bigint);
	v_progresso := least(v_alvo, greatest(0,
		privado.valor_da_estatistica(f, v_missao ->> 'estatistica') - privado.numero(v_missao, '{inicio}', 0)::bigint));
	if v_progresso < v_alvo then
		return privado.recusa('missao_incompleta', jsonb_build_object('falta', v_alvo - v_progresso));
	end if;
	v_moedas := greatest(0, privado.numero(v_missao, '{moedas}', 0)::bigint);
	v_xp := greatest(0, privado.numero(v_missao, '{xp}', 0)::int);
	v_estat := case v_tipo when 'diaria' then 'missoes_diarias_resgatadas'
		when 'semanal' then 'missoes_semanais_resgatadas' else 'missoes_mensais_resgatadas' end;
	update public.fazendas set
		moedas = moedas + v_moedas,
		missoes = jsonb_set(missoes, array[v_tipo, 'lista', v_i::text, 'resgatada'], 'true'::jsonb),
		estatisticas = privado.somar(privado.somar(estatisticas, 'missoes_resgatadas', 1), v_estat, 1)
	where jogador_id = f.jogador_id;
	v_subiu := privado.ganhar_xp(f.jogador_id, v_xp);
	return privado.aceita(jsonb_build_object(
		'periodo', v_tipo, 'missao', v_id, 'moedas', v_moedas, 'xp', v_xp, 'niveis_ganhos', v_subiu,
		'transacao', jsonb_build_object('tipo', 'missao', 'periodo', v_tipo, 'missao', v_id, 'moedas', v_moedas, 'xp', v_xp)
	));
end;
$$;

-- Entrega a recompensa do próximo marco da conquista.
create function privado.op_resgatar_conquista(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_id text := d ->> 'conquista';
	v_definicao jsonb;
	v_marcos jsonb;
	v_feito int;
	v_proximo jsonb;
	v_valor bigint;
	v_alvo bigint;
	v_moedas bigint;
	v_xp int;
	v_subiu int;
begin
	select c into v_definicao
	from jsonb_array_elements(coalesce(privado.config('missoes') -> 'conquistas', '[]'::jsonb)) as t(c)
	where c ->> 'id' = v_id limit 1;
	if v_definicao is null or coalesce(v_id, '') = '' then
		return privado.recusa('conquista_desconhecida');
	end if;
	v_marcos := case when jsonb_typeof(v_definicao -> 'marcos') = 'array' then v_definicao -> 'marcos' else '[]'::jsonb end;
	v_feito := least(greatest(privado.quanto(f.conquistas, v_id), 0), jsonb_array_length(v_marcos));
	if v_feito >= jsonb_array_length(v_marcos) then
		return privado.recusa('conquista_completa');
	end if;
	v_proximo := v_marcos -> v_feito;
	v_valor := privado.valor_da_estatistica(f, coalesce(v_definicao ->> 'estatistica', ''));
	v_alvo := privado.numero(v_proximo, '{alvo}', 0)::bigint;
	if v_valor < v_alvo then
		return privado.recusa('missao_incompleta', jsonb_build_object('falta', v_alvo - v_valor));
	end if;
	v_moedas := greatest(0, privado.numero(v_proximo, '{moedas}', 0)::bigint);
	v_xp := greatest(0, privado.numero(v_proximo, '{xp}', 0)::int);
	update public.fazendas set
		moedas = moedas + v_moedas,
		conquistas = conquistas || jsonb_build_object(v_id, v_feito + 1)
	where jogador_id = f.jogador_id;
	v_subiu := privado.ganhar_xp(f.jogador_id, v_xp);
	return privado.aceita(jsonb_build_object(
		'conquista', v_id, 'marco', v_feito + 1, 'moedas', v_moedas, 'xp', v_xp, 'niveis_ganhos', v_subiu,
		'transacao', jsonb_build_object('tipo', 'conquista', 'conquista', v_id, 'marco', v_feito + 1, 'moedas', v_moedas, 'xp', v_xp)
	));
end;
$$;


-- ---------------------------------------------------------------------------
-- Meta coletiva da semana
-- ---------------------------------------------------------------------------

-- Como está a meta da semana para o jogador. Participa quem colheu alguma
-- coisa na semana: o jogador e os amigos dele que mais colheram, até o máximo.
create function privado.situacao_da_meta(p_jogador uuid) returns jsonb
language plpgsql stable set search_path = ''
as $$
declare
	v_regra jsonb := coalesce(privado.config('missoes') -> 'meta_coletiva', '{}'::jsonb);
	v_periodo jsonb := privado.periodo('semanal', now());
	v_semana int := (v_periodo ->> 'numero')::int;
	v_maximo int := greatest(1, privado.numero(v_regra, '{maximo_de_participantes}', 1)::int);
	v_minimo bigint := greatest(0, privado.numero(v_regra, '{minimo_para_resgatar}', 0)::bigint);
	v_nivel int;
	v_minha bigint;
	v_resgatada boolean;
	v_amigos jsonb;
	v_participantes int;
	v_total bigint;
	v_alvo bigint;
	v_fator bigint;
begin
	select nivel into v_nivel from public.fazendas where jogador_id = p_jogador;
	select coalesce(max(c.unidades), 0), coalesce(bool_or(c.resgatada), false) into v_minha, v_resgatada
	from public.contribuicoes c where c.jogador_id = p_jogador and c.semana = v_semana;
	select coalesce(jsonb_agg(jsonb_build_object('apelido', apelido, 'unidades', unidades) order by unidades desc, apelido), '[]'::jsonb),
		coalesce(sum(unidades), 0)::bigint, count(*)::int
	into v_amigos, v_total, v_participantes
	from (
		select coalesce(j.apelido, '') as apelido, c.unidades
		from public.amizades a
		join public.contribuicoes c
			on c.jogador_id = case when a.solicitante = p_jogador then a.destinatario else a.solicitante end
			and c.semana = v_semana and c.unidades > 0
		join public.jogadores j on j.id = c.jogador_id
		where a.aceita and p_jogador in (a.solicitante, a.destinatario)
		order by c.unidades desc, c.jogador_id
		limit v_maximo - 1
	) as ativos;
	v_total := v_total + v_minha;
	v_participantes := v_participantes + 1;
	v_alvo := greatest(1, privado.numero(v_regra, '{alvo_por_participante}', 1)::bigint) * v_participantes;
	v_fator := 100 + greatest(0, privado.numero(v_regra, '{bonus_por_amigo_pct}', 0)::bigint) * (v_participantes - 1);
	return jsonb_build_object(
		'semana', v_semana,
		'fim', (v_periodo ->> 'fim')::bigint,
		'agora', extract(epoch from now()),
		'alvo', v_alvo,
		'total', v_total,
		'minha', v_minha,
		'minimo', v_minimo,
		'participantes', v_participantes,
		'amigos', v_amigos,
		'moedas', privado.valor_do_par(v_regra -> 'moedas', coalesce(v_nivel, 1)) * v_fator / 100,
		'xp', privado.valor_do_par(v_regra -> 'xp', coalesce(v_nivel, 1)) * v_fator / 100,
		'resgatada', v_resgatada,
		'pode_resgatar', not v_resgatada and v_total >= v_alvo and v_minha >= v_minimo
	);
end;
$$;

create function public.meta_coletiva() returns jsonb
language sql stable security definer set search_path = ''
as $$
	select privado.aceita(privado.situacao_da_meta(privado.eu()));
$$;

-- Resgata a recompensa da meta da semana, uma vez por semana.
create function privado.op_resgatar_meta(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_meta jsonb := privado.situacao_da_meta(f.jogador_id);
	v_moedas bigint := (v_meta ->> 'moedas')::bigint;
	v_xp int := (v_meta ->> 'xp')::int;
	v_subiu int;
begin
	if (v_meta ->> 'resgatada')::boolean then
		return privado.recusa('ja_resgatada');
	end if;
	if (v_meta ->> 'total')::bigint < (v_meta ->> 'alvo')::bigint then
		return privado.recusa('missao_incompleta', jsonb_build_object('falta', (v_meta ->> 'alvo')::bigint - (v_meta ->> 'total')::bigint));
	end if;
	if (v_meta ->> 'minha')::bigint < (v_meta ->> 'minimo')::bigint then
		return privado.recusa('contribuicao_baixa', jsonb_build_object('falta', (v_meta ->> 'minimo')::bigint - (v_meta ->> 'minha')::bigint));
	end if;
	insert into public.contribuicoes (jogador_id, semana, unidades, resgatada)
	values (f.jogador_id, (v_meta ->> 'semana')::int, 0, true)
	on conflict (jogador_id, semana) do update set resgatada = true;
	update public.fazendas set
		moedas = moedas + v_moedas,
		estatisticas = privado.somar(estatisticas, 'metas_coletivas_resgatadas', 1)
	where jogador_id = f.jogador_id;
	v_subiu := privado.ganhar_xp(f.jogador_id, v_xp);
	return privado.aceita(jsonb_build_object(
		'moedas', v_moedas, 'xp', v_xp, 'niveis_ganhos', v_subiu, 'semana', (v_meta ->> 'semana')::int,
		'transacao', jsonb_build_object('tipo', 'meta_coletiva', 'moedas', v_moedas, 'xp', v_xp)
	));
end;
$$;


-- ---------------------------------------------------------------------------
-- Estado, visita e o caminho das operações
-- ---------------------------------------------------------------------------

create or replace function privado.estado(p_jogador uuid) returns jsonb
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
		) || jsonb_build_object(
			'objetos', f.objetos,
			'guardados', f.guardados,
			'ferramentas', f.ferramentas,
			'missoes', f.missoes,
			'conquistas', f.conquistas
		)
	)
	from public.jogadores j
	join public.fazendas f on f.jogador_id = j.id
	where j.id = p_jogador;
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
		else privado.recusa('operacao_desconhecida')
	end;

	if (v_resultado ->> 'ok')::boolean then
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

-- Entrar e pedir o estado também renovam as missões: quem abre o jogo no dia
-- seguinte já encontra as novas.
create or replace function public.estado_da_fazenda() returns jsonb
language plpgsql volatile security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
begin
	perform privado.renovar_missoes(v_eu);
	return privado.estado(v_eu);
end;
$$;

create or replace function public.entrar() returns jsonb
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
	perform privado.renovar_missoes(v_eu);
	return privado.estado(v_eu);
end;
$$;

-- A fazenda do amigo em modo visita agora mostra também as construções.
create or replace function public.visitar(p_dono uuid) returns jsonb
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
			'objetos', f.objetos,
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

grant execute on function public.conceder_recompensa(uuid, text, text, jsonb) to service_role;

grant execute on function privado.sao_amigos(uuid, uuid) to authenticated;
grant execute on function privado.tem_vinculo(uuid, uuid) to authenticated;
