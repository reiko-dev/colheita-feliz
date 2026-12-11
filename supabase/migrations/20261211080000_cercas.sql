-- Cercas modulares (piloto: cerca branca).
--
-- A cerca não ocupa unidade da grade: fica nas ARESTAS entre unidades de
-- 0,5 m. Cada peça é guardada como {tipo, x, y, eixo, desde}: começa no nó
-- (x, y) e segue `comprimento` arestas para +x (eixo 0) ou +y (eixo 1). A
-- aresta (x, y, 0) vai do nó (x, y) ao (x+1, y) e separa as unidades (x, y-1)
-- e (x, y); a (x, y, 1) vai do nó (x, y) ao (x, y+1) e separa (x-1, y) e
-- (x, y). Os encaixes e os postes não são guardados: saem das posições.
--
-- As regras são as de core/cercas.gd e Farm.motivo_da_cerca:
-- * nenhuma aresta repetida;
-- * toda aresta encosta em pelo menos uma unidade da área;
-- * não corta por dentro canteiro, construção nem depósito (na borda pode);
-- * modelos de outra "conexao" não dividem nó;
-- * canteiro, construção e depósito não podem ser postos com uma cerca
--   passando por dentro deles.
--
-- Não destrutiva: só acrescenta a coluna fazendas.cercas (vazia para todos) e
-- troca funções. Para desfazer: supabase/desfazer/cercas_desfazer.sql.

alter table public.fazendas add column if not exists cercas jsonb not null default '[]'::jsonb;

-- ---------------------------------------------------------------------------
-- Regras
-- ---------------------------------------------------------------------------

create or replace function privado.e_cerca(p_tipo text) returns boolean
language sql stable set search_path = ''
as $$
	select coalesce(jsonb_typeof(privado.objeto(p_tipo)) = 'object'
		and privado.objeto(p_tipo) ->> 'tipo' = 'cerca', false);
$$;

-- Quantas arestas a peça cobre (Cercas.regras: comprimento, padrão 4).
create or replace function privado.comprimento_da_cerca(p_tipo text) returns int
language sql stable set search_path = ''
as $$
	select greatest(1, privado.numero(privado.objeto(p_tipo), '{cerca,comprimento}', 4)::int);
$$;

-- Quem encaixa com quem: cercas da mesma conexão dividem poste (padrão: o
-- modelo; sem modelo, o próprio tipo).
create or replace function privado.conexao_da_cerca(p_tipo text) returns text
language sql stable set search_path = ''
as $$
	select coalesce(privado.objeto(p_tipo) #>> '{cerca,conexao}',
		privado.objeto(p_tipo) #>> '{cerca,modelo}', 'branca');
$$;

-- Cada aresta das cercas guardadas em `p_cercas`, com o índice da peça.
create or replace function privado.arestas_das_cercas(p_cercas jsonb)
returns table (indice int, tipo text, conexao text, ax int, ay int, eixo int)
language sql stable set search_path = ''
as $$
	select (t.i - 1)::int, t.c ->> 'tipo', privado.conexao_da_cerca(t.c ->> 'tipo'),
		privado.numero(t.c, '{x}', 0)::int + case when privado.numero(t.c, '{eixo}', 0)::int = 0 then k else 0 end,
		privado.numero(t.c, '{y}', 0)::int + case when privado.numero(t.c, '{eixo}', 0)::int = 0 then 0 else k end,
		privado.numero(t.c, '{eixo}', 0)::int
	from jsonb_array_elements(case when jsonb_typeof(p_cercas) = 'array' then p_cercas else '[]'::jsonb end)
		with ordinality as t(c, i),
		generate_series(0, privado.comprimento_da_cerca(t.c ->> 'tipo') - 1) as k;
$$;

-- Verdadeiro se alguma cerca passa por DENTRO do retângulo (em unidades). A
-- borda não conta. A mesma conta de Cercas.corta_retangulo.
create or replace function privado.cerca_corta_retangulo(p_cercas jsonb, p_x int, p_y int, p_w int, p_h int)
returns boolean
language sql stable set search_path = ''
as $$
	select p_w > 0 and p_h > 0 and exists (
		select 1 from privado.arestas_das_cercas(p_cercas) a
		where (a.eixo = 0 and a.ay > p_y and a.ay < p_y + p_h and a.ax >= p_x and a.ax < p_x + p_w)
			or (a.eixo = 1 and a.ax > p_x and a.ax < p_x + p_w and a.ay >= p_y and a.ay < p_y + p_h)
	);
$$;

-- Índice da peça com início em (x, y) e eixo, ou nulo.
create or replace function privado.indice_da_cerca(p_cercas jsonb, p_x int, p_y int, p_eixo int) returns int
language sql stable set search_path = ''
as $$
	select (t.i - 1)::int
	from jsonb_array_elements(case when jsonb_typeof(p_cercas) = 'array' then p_cercas else '[]'::jsonb end)
		with ordinality as t(c, i)
	where privado.numero(t.c, '{x}', 0)::int = p_x and privado.numero(t.c, '{y}', 0)::int = p_y
		and privado.numero(t.c, '{eixo}', 0)::int = p_eixo
	limit 1;
$$;

-- '' se a peça `p_tipo` cabe começando no nó (p_x, p_y) com o eixo dado, ou o
-- motivo. `p_ignorar` é o índice de uma peça que não conta (a própria, ao
-- mover). A mesma conta de Farm.motivo_da_cerca.
create or replace function privado.motivo_da_cerca(f public.fazendas, p_tipo text, p_x int, p_y int, p_eixo int, p_ignorar int default -1)
returns text
language plpgsql stable set search_path = ''
as $$
declare
	u int := privado.unidades_por_casa();
	c int[] := privado.tamanho_do_canteiro();
	t int[] := privado.tamanho_do_deposito();
	v_comp int;
	v_conexao text;
	k int;
	v_ax int;
	v_ay int;
	l0x int;
	l0y int;
	l1x int;
	l1y int;
begin
	if not privado.e_cerca(p_tipo) then
		return 'nao_e_cerca';
	end if;
	if p_eixo is null or p_eixo not in (0, 1) then
		return 'casa_ocupada';
	end if;
	if not privado.no_passo(p_x, p_y, privado.passo_de(p_tipo)) then
		return 'fora_do_passo';
	end if;
	v_comp := privado.comprimento_da_cerca(p_tipo);
	v_conexao := privado.conexao_da_cerca(p_tipo);
	for k in 0 .. v_comp - 1 loop
		v_ax := p_x + case when p_eixo = 0 then k else 0 end;
		v_ay := p_y + case when p_eixo = 0 then 0 else k end;
		-- As duas unidades dos lados da aresta.
		l0x := case when p_eixo = 0 then v_ax else v_ax - 1 end;
		l0y := case when p_eixo = 0 then v_ay - 1 else v_ay end;
		l1x := v_ax;
		l1y := v_ay;
		if not privado.dentro_da_area(f.terrenos, floor(l0x::numeric / u)::int, floor(l0y::numeric / u)::int)
			and not privado.dentro_da_area(f.terrenos, floor(l1x::numeric / u)::int, floor(l1y::numeric / u)::int) then
			return 'fora_da_area';
		end if;
		if exists (
			select 1 from privado.arestas_das_cercas(f.cercas) a
			where a.indice <> coalesce(p_ignorar, -1) and a.ax = v_ax and a.ay = v_ay and a.eixo = p_eixo
		) then
			return 'casa_ocupada';
		end if;
		-- Não corta canteiro, construção nem o depósito por dentro.
		if exists (
			select 1 from public.casas q
			where q.jogador_id = f.jogador_id
				and l0x >= q.x and l0x < q.x + c[1] and l0y >= q.y and l0y < q.y + c[2]
				and l1x >= q.x and l1x < q.x + c[1] and l1y >= q.y and l1y < q.y + c[2]
		) or exists (
			select 1 from privado.objetos_no_chao(f.objetos) o
			where l0x >= o.x0 and l0x < o.x1 and l0y >= o.y0 and l0y < o.y1
				and l1x >= o.x0 and l1x < o.x1 and l1y >= o.y0 and l1y < o.y1
		) or (t[1] > 0 and t[2] > 0
			and l0x >= f.deposito_x and l0x < f.deposito_x + t[1] and l0y >= f.deposito_y and l0y < f.deposito_y + t[2]
			and l1x >= f.deposito_x and l1x < f.deposito_x + t[1] and l1y >= f.deposito_y and l1y < f.deposito_y + t[2]) then
			return 'casa_ocupada';
		end if;
	end loop;
	-- Modelos diferentes não dividem nó: nenhum nó da peça nova encosta numa
	-- cerca de outra conexão.
	if exists (
		select 1
		from generate_series(0, v_comp) as n,
			privado.arestas_das_cercas(f.cercas) a
		where a.indice <> coalesce(p_ignorar, -1)
			and a.conexao is distinct from v_conexao
			and (
				(a.ax = p_x + case when p_eixo = 0 then n else 0 end and a.ay = p_y + case when p_eixo = 0 then 0 else n end)
				or (a.ax + case when a.eixo = 0 then 1 else 0 end = p_x + case when p_eixo = 0 then n else 0 end
					and a.ay + case when a.eixo = 0 then 0 else 1 end = p_y + case when p_eixo = 0 then 0 else n end)
			)
	) then
		return 'cerca_de_outro_modelo';
	end if;
	return '';
end;
$$;

-- ---------------------------------------------------------------------------
-- Operações
-- ---------------------------------------------------------------------------

-- colocar_cerca {objeto, x, y, eixo}: tira uma dos guardados e põe.
create or replace function privado.op_colocar_cerca(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_tipo text := d ->> 'objeto';
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_eixo int := privado.inteiro(d, 'eixo');
	v_motivo text;
begin
	if v_x is null or v_y is null or v_eixo is null then
		return privado.recusa('dados_invalidos');
	end if;
	if privado.objeto(v_tipo) is null or jsonb_typeof(privado.objeto(v_tipo)) <> 'object' then
		return privado.recusa('objeto_desconhecido');
	end if;
	if not privado.e_cerca(v_tipo) then
		return privado.recusa('nao_e_cerca');
	end if;
	if privado.quanto(f.guardados, v_tipo) <= 0 then
		return privado.recusa('sem_objeto');
	end if;
	v_motivo := privado.motivo_da_cerca(f, v_tipo, v_x, v_y, v_eixo);
	if v_motivo <> '' then
		return privado.recusa(v_motivo);
	end if;
	update public.fazendas set
		guardados = privado.somar(guardados, v_tipo, -1),
		cercas = cercas || jsonb_build_array(jsonb_build_object(
			'tipo', v_tipo, 'x', v_x, 'y', v_y, 'eixo', v_eixo, 'desde', extract(epoch from now())))
	where jogador_id = f.jogador_id;
	return privado.aceita();
end;
$$;

-- mover_cerca {x, y, eixo, para_x, para_y, para_eixo}: muda de lugar ou gira.
create or replace function privado.op_mover_cerca(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_eixo int := privado.inteiro(d, 'eixo');
	v_px int := privado.inteiro(d, 'para_x');
	v_py int := privado.inteiro(d, 'para_y');
	v_pe int := privado.inteiro(d, 'para_eixo');
	v_i int;
	v_motivo text;
begin
	if v_x is null or v_y is null or v_eixo is null or v_px is null or v_py is null or v_pe is null then
		return privado.recusa('dados_invalidos');
	end if;
	v_i := privado.indice_da_cerca(f.cercas, v_x, v_y, v_eixo);
	if v_i is null then
		return privado.recusa('sem_objeto');
	end if;
	v_motivo := privado.motivo_da_cerca(f, f.cercas -> v_i ->> 'tipo', v_px, v_py, v_pe, v_i);
	if v_motivo <> '' then
		return privado.recusa(v_motivo);
	end if;
	update public.fazendas set
		cercas = jsonb_set(cercas, array[v_i::text],
			(cercas -> v_i) || jsonb_build_object('x', v_px, 'y', v_py, 'eixo', v_pe))
	where jogador_id = f.jogador_id;
	return privado.aceita();
end;
$$;

-- guardar_cerca {x, y, eixo}: tira do terreno e volta para os guardados.
create or replace function privado.op_guardar_cerca(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_eixo int := privado.inteiro(d, 'eixo');
	v_i int;
	v_tipo text;
begin
	if v_x is null or v_y is null or v_eixo is null then
		return privado.recusa('dados_invalidos');
	end if;
	v_i := privado.indice_da_cerca(f.cercas, v_x, v_y, v_eixo);
	if v_i is null then
		return privado.recusa('sem_objeto');
	end if;
	v_tipo := f.cercas -> v_i ->> 'tipo';
	update public.fazendas set
		cercas = cercas - v_i,
		guardados = privado.somar(guardados, v_tipo, 1)
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object('objeto', v_tipo));
end;
$$;

-- As cercas do save do aparelho voltam para os guardados, até o limite de
-- cada tipo. Devolve verdadeiro se guardou alguma.
create or replace function privado.guardar_cercas_do_save(p_jogador uuid, p_cercas jsonb) returns boolean
language plpgsql set search_path = ''
as $$
declare
	f public.fazendas;
	r record;
	v_limite int;
	v_quantas int;
	v_guardou boolean := false;
begin
	if jsonb_typeof(p_cercas) is distinct from 'array' then
		return false;
	end if;
	for r in
		select c ->> 'tipo' as tipo, count(*)::int as quantas
		from jsonb_array_elements(p_cercas) c
		where jsonb_typeof(c) = 'object' and privado.e_cerca(c ->> 'tipo')
		group by 1
	loop
		select * into f from public.fazendas where jogador_id = p_jogador;
		v_limite := privado.numero(privado.objeto(r.tipo), '{limite}', 0)::int;
		v_quantas := r.quantas;
		if v_limite > 0 then
			v_quantas := least(v_quantas, greatest(0, v_limite - privado.quantos_tem(f, r.tipo)));
		end if;
		if v_quantas > 0 then
			update public.fazendas set guardados = privado.somar(guardados, r.tipo, v_quantas)
			where jogador_id = p_jogador;
			v_guardou := true;
		end if;
	end loop;
	return v_guardou;
end;
$$;

-- ---------------------------------------------------------------------------
-- Funções trocadas
-- ---------------------------------------------------------------------------

-- Canteiro, construção e depósito não podem ficar com uma cerca passando por
-- dentro (na borda pode). A mesma conta de Farm.motivo_do_lugar.
create or replace function privado.lugar_livre(
	p_jogador uuid, p_terrenos text[], p_objetos jsonb, p_deposito int[],
	p_x int, p_y int, p_w int, p_h int,
	p_ignorar_canteiro int[] default null, p_ignorar_objeto int default -1
) returns text
language plpgsql stable set search_path = ''
as $$
declare
	t int[] := privado.tamanho_do_deposito();
	c int[] := privado.tamanho_do_canteiro();
begin
	if not privado.retangulo_na_area(p_terrenos, p_x, p_y, p_w, p_h) then
		return 'fora_da_area';
	end if;
	if p_deposito is not null and t[1] > 0 and t[2] > 0
		and p_deposito[1] < p_x + p_w and p_x < p_deposito[1] + t[1]
		and p_deposito[2] < p_y + p_h and p_y < p_deposito[2] + t[2] then
		return 'casa_ocupada';
	end if;
	if exists (
		select 1 from public.casas k
		where k.jogador_id = p_jogador
			and k.x < p_x + p_w and p_x < k.x + c[1]
			and k.y < p_y + p_h and p_y < k.y + c[2]
			and (p_ignorar_canteiro is null or k.x <> p_ignorar_canteiro[1] or k.y <> p_ignorar_canteiro[2])
	) then
		return 'casa_ocupada';
	end if;
	if privado.cerca_corta_retangulo(
		(select fz.cercas from public.fazendas fz where fz.jogador_id = p_jogador), p_x, p_y, p_w, p_h) then
		return 'casa_ocupada';
	end if;
	if exists (
		select 1 from privado.objetos_no_chao(p_objetos) o
		where o.indice <> coalesce(p_ignorar_objeto, -1)
			and o.x0 < p_x + p_w and p_x < o.x1 and o.y0 < p_y + p_h and p_y < o.y1
	) then
		return 'casa_ocupada';
	end if;
	return '';
end;
$$;

-- A cerca não entra como construção: tem as próprias operações.
create or replace function privado.op_colocar_objeto(f public.fazendas, d jsonb) returns jsonb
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
	if privado.e_cerca(v_tipo) then
		return privado.recusa('nao_e_cerca');
	end if;
	if privado.quanto(f.guardados, v_tipo) <= 0 then
		return privado.recusa('sem_objeto');
	end if;
	if not privado.no_passo(v_x, v_y, privado.passo_de(v_tipo)) then
		return privado.recusa('fora_do_passo');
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

-- A compra dá o XP do item (as cercas têm "xp"; as outras construções, não).
create or replace function privado.op_comprar_objeto(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_tipo text := d ->> 'objeto';
	v_dados jsonb := privado.objeto(v_tipo);
	v_minimo int;
	v_limite int;
	v_preco bigint;
	v_xp int;
	v_subiu int := 0;
begin
	if v_dados is null or jsonb_typeof(v_dados) <> 'object' then
		return privado.recusa('objeto_desconhecido');
	end if;
	if privado.quantas_etapas(v_tipo) > 0 then
		return privado.recusa('precisa_de_obra');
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
	-- Item com "xp" (as cercas) dá experiência na compra. Guardar e pôr de
	-- novo não dá mais nada.
	v_xp := greatest(0, privado.numero(v_dados, '{xp}', 0)::int);
	if v_xp > 0 then
		v_subiu := privado.ganhar_xp(f.jogador_id, v_xp);
	end if;
	return privado.aceita(jsonb_build_object(
		'objeto', v_tipo, 'moedas', v_preco, 'xp', v_xp, 'niveis_ganhos', v_subiu,
		'transacao', jsonb_build_object('tipo', 'compra_objeto', 'objeto', v_tipo, 'moedas', -v_preco)
	));
end;
$$;

-- O limite por tipo conta as cercas colocadas.
create or replace function privado.quantos_tem(f public.fazendas, p_tipo text) returns int
language sql stable set search_path = ''
as $$
	select privado.quanto(f.guardados, p_tipo)
		+ (select count(*)::int from privado.objetos_no_chao(f.objetos) o where o.tipo = p_tipo)
		+ (select count(*)::int from jsonb_array_elements(
			case when jsonb_typeof(f.cercas) = 'array' then f.cercas else '[]'::jsonb end) c
			where c ->> 'tipo' = p_tipo);
$$;

-- As operações das cercas.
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
	v_achado text;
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
		when 'iniciar_obra' then privado.op_iniciar_obra(f, d)
		when 'entregar_material' then privado.op_entregar_material(f, d)
		when 'comprar_material' then privado.op_comprar_material(f, d)
		when 'colocar_objeto' then privado.op_colocar_objeto(f, d)
		when 'mover_objeto' then privado.op_mover_objeto(f, d)
		when 'colocar_cerca' then privado.op_colocar_cerca(f, d)
		when 'mover_cerca' then privado.op_mover_cerca(f, d)
		when 'guardar_cerca' then privado.op_guardar_cerca(f, d)
		-- Obra em andamento não é guardada nem produz.
		when 'guardar_objeto' then case when privado.em_obra_em(f.objetos, d)
			then privado.recusa('em_obra') else privado.op_guardar_objeto(f, d) end
		when 'coletar_producao' then case when privado.em_obra_em(f.objetos, d)
			then privado.recusa('em_obra') else privado.op_coletar_producao(f, d) end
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

		-- De tantas em tantas colheitas, o jogador acha um material de obra.
		if p_tipo = 'colher' then
			v_achado := privado.achado_da_colheita(p_jogador);
			if v_achado is not null then
				v_resultado := v_resultado || jsonb_build_object('achado', v_achado);
			end if;
		end if;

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

-- O estado leva as cercas.
create or replace function privado.estado(p_jogador uuid) returns jsonb
language sql stable set search_path = ''
as $$
	select case when e.estado is null then null else
		jsonb_set(
			jsonb_set(
				jsonb_set(e.estado, '{fazenda,bonus}', privado.bonus(p_jogador)),
				'{fazenda,cercas}', coalesce((select f.cercas from public.fazendas f where f.jogador_id = p_jogador), '[]'::jsonb)),
			'{fazenda,materiais}', coalesce((select f.materiais from public.fazendas f where f.jogador_id = p_jogador), '{}'::jsonb))
		|| jsonb_build_object('premium', jsonb_build_object(
			'assinatura', privado.resumo_da_assinatura(p_jogador),
			'titulo', privado.titulo_de(p_jogador)))
		|| jsonb_build_object('versao', 2, 'grade', 2)
	end
	from (select privado.estado_ate_a_fase_2(p_jogador) as estado) e;
$$;

-- Quem visita vê as cercas.
create or replace function public.visitar(p_dono uuid, p_protocolo jsonb) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	f public.fazendas;
begin
	perform privado.conferir_protocolo(p_protocolo);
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
			'cercas', f.cercas,
			'casas', coalesce((
				select jsonb_agg(jsonb_build_object(
					'x', c.x, 'y', c.y, 'cultura', coalesce(c.cultura, ''),
					'plantado_em', coalesce(extract(epoch from c.plantado_em), 0),
					'ajudas', c.ajudas) order by c.y, c.x)
				from public.casas c where c.jogador_id = p_dono), '[]'::jsonb)
		),
		'ajudas_restantes', privado.ajudas_restantes(v_eu, p_dono),
		'ajudas_por_planta', privado.social('{ajuda,por_planta}', 0)::int,
		'grade', 2
	));
end;
$$;

-- O save do aparelho com cercas.
create or replace function public.migrar_save_local(p_save jsonb, p_protocolo jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_save jsonb := p_save;
	v_res jsonb;
	v_faz jsonb;
	v_nivel int;
	f public.fazendas;
begin
	perform privado.conferir_protocolo(p_protocolo);
	if jsonb_typeof(v_save) = 'object' and privado.inteiro(v_save, 'versao') = 1
		and jsonb_typeof(v_save -> 'fazenda') = 'object' then
		v_save := jsonb_set(v_save, '{fazenda}', privado.fazenda_da_grade_1(v_save -> 'fazenda'))
			|| jsonb_build_object('versao', 2);
	end if;
	v_faz := v_save -> 'fazenda';
	v_res := privado.migrar_save_local_com_tetos(v_save);
	if not coalesce((v_res ->> 'ok')::boolean, false) or coalesce((v_res ->> 'repetida')::boolean, false)
		or jsonb_typeof(v_faz) is distinct from 'object' then
		return v_res;
	end if;
	if coalesce(privado.config('social') #>> '{migracao,completa}', 'false') <> 'true' then
		-- As cercas do aparelho voltam guardadas (o jogador põe de novo), sem
		-- passar do limite de cada tipo.
		if privado.guardar_cercas_do_save(v_eu, v_faz -> 'cercas') and v_res ? 'estado' then
			v_res := v_res || jsonb_build_object('estado', privado.estado(v_eu));
		end if;
		return v_res;
	end if;

	select * into f from public.fazendas where jogador_id = v_eu for update;
	v_nivel := least(greatest(1, privado.numero(v_faz, '{nivel}', 1)), privado.nivel_maximo())::int;
	update public.fazendas set
		moedas = least(greatest(0, privado.numero(v_faz, '{moedas}', f.moedas)), 1000000000000)::bigint,
		nivel = v_nivel,
		xp = least(greatest(0, privado.numero(v_faz, '{xp}', 0)), privado.xp_para_subir(v_nivel) - 1)::int,
		sementes = case when jsonb_typeof(v_faz -> 'sementes') = 'object'
			then privado.contagens(v_faz -> 'sementes', privado.config('culturas'), 1000000) else f.sementes end,
		materiais = case when jsonb_typeof(v_faz -> 'materiais') = 'object'
			then privado.contagens(v_faz -> 'materiais', privado.config('construcoes') -> 'materiais', 1000000) else f.materiais end,
		objetos = case when jsonb_typeof(v_faz -> 'objetos') = jsonb_typeof(f.objetos) then v_faz -> 'objetos' else f.objetos end,
		cercas = case when jsonb_typeof(v_faz -> 'cercas') = 'array' then v_faz -> 'cercas' else f.cercas end,
		guardados = case when jsonb_typeof(v_faz -> 'guardados') = jsonb_typeof(f.guardados) then v_faz -> 'guardados' else f.guardados end,
		ferramentas = case when jsonb_typeof(v_faz -> 'ferramentas') = jsonb_typeof(f.ferramentas) then v_faz -> 'ferramentas' else f.ferramentas end,
		missoes = case when jsonb_typeof(v_faz -> 'missoes') = jsonb_typeof(f.missoes) then v_faz -> 'missoes' else f.missoes end,
		conquistas = case when jsonb_typeof(v_faz -> 'conquistas') = jsonb_typeof(f.conquistas) then v_faz -> 'conquistas' else f.conquistas end,
		atualizada_em = now()
	where jogador_id = v_eu;

	return privado.aceita(jsonb_build_object('estado', privado.estado(v_eu), 'completa', true));
end;
$$;

revoke execute on all functions in schema privado from public, anon, authenticated;
grant execute on function privado.sao_amigos(uuid, uuid) to authenticated;
grant execute on function privado.tem_vinculo(uuid, uuid) to authenticated;
