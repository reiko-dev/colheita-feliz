-- Grade fina de 0,5 m e posicionamento livre (docs/PLANO-GRADE-FINA.md).
--
-- Até aqui, tudo no chão era contado em casas de 2 m. Daqui em diante os
-- canteiros (public.casas), o depósito e as construções (fazendas.objetos)
-- são posicionados em unidades de 0,5 m: uma casa tem 4×4 unidades e um
-- canteiro ocupa 4×4 unidades com o canto em qualquer unidade. Território
-- (terrenos, casas compradas, estágios, preço) continua em casas.
--
-- O que esta migração faz, numa transação só:
-- 1. Guarda cópias de fazendas, casas e ajudas em privado.backup_grade_v1_*.
-- 2. Multiplica por 4 as posições: casas.x/y, fazendas.deposito_x/y, os
--    cantos em fazendas.objetos e ajudas.x/y. A conta é exata.
-- 3. Confere tudo (contagens, posições ×4, nada fora da área, nada
--    sobreposto, moedas/XP/inventários iguais) e aborta se algo não bater.
-- 4. Publica as regras em unidades (config_jogo: jogo e construções ×4; a
--    migração de config seguinte grava o mesmo conteúdo).
-- 5. Troca as funções de posição por versões que validam por retângulo, com
--    passo por tipo (posicionamento.passo_minimo volta ao comportamento
--    antigo sem publicar cliente).
-- 6. Versão do jogo: as funções públicas que levam ou trazem posição ganham
--    o parâmetro p_protocolo ({"grade": 2, "build": N}). As assinaturas
--    antigas levantam a exceção 'cliente_desatualizado': o jogo antigo vê
--    ERRO (não recusa), mantém a fila no aparelho e o jogador recarrega. O
--    jogo novo converte a fila antiga ×4 e sobe.
--
-- Para desfazer logo depois de aplicar: supabase/desfazer/grade_v2_desfazer.sql.

-- ---------------------------------------------------------------------------
-- 1. Cópias de segurança
-- ---------------------------------------------------------------------------

create table privado.backup_grade_v1_fazendas as select * from public.fazendas;
create table privado.backup_grade_v1_casas as select * from public.casas;
create table privado.backup_grade_v1_ajudas as select * from public.ajudas;
create table privado.backup_grade_v1_config as select * from public.config_jogo where chave in ('jogo', 'construcoes');
revoke all on privado.backup_grade_v1_fazendas, privado.backup_grade_v1_casas,
	privado.backup_grade_v1_ajudas, privado.backup_grade_v1_config from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Posições ×4
-- ---------------------------------------------------------------------------

alter table public.fazendas add column versao_grade int not null default 1;

-- A chave primária sai durante a conta: (1,0)→(4,0) colidiria por um instante
-- com a (4,0) que ainda não andou.
alter table public.casas drop constraint casas_pkey;
update public.casas set x = x * 4, y = y * 4;
alter table public.casas add primary key (jogador_id, x, y);

update public.ajudas set x = x * 4, y = y * 4;

update public.fazendas set
	deposito_x = deposito_x * 4,
	deposito_y = deposito_y * 4,
	objetos = coalesce((
		select jsonb_agg(
			case when jsonb_typeof(o) = 'object' then
				o || jsonb_build_object(
					'x', coalesce(privado.inteiro(o, 'x'), 0) * 4,
					'y', coalesce(privado.inteiro(o, 'y'), 0) * 4)
			else o end
			order by i)
		from jsonb_array_elements(objetos) with ordinality as t(o, i)), '[]'::jsonb),
	versao_grade = 2
where jsonb_typeof(objetos) = 'array';
update public.fazendas set deposito_x = deposito_x * 4, deposito_y = deposito_y * 4, versao_grade = 2
where versao_grade = 1;

alter table public.fazendas alter column versao_grade set default 2;

-- ---------------------------------------------------------------------------
-- 4. Regras em unidades
-- ---------------------------------------------------------------------------
-- (Vem antes da conferência: ela usa os tamanhos novos.)

update public.config_jogo set dados = jsonb_set(
		jsonb_set(dados, '{economia,deposito,tamanho}', to_jsonb(array[
			privado.numero(dados, '{economia,deposito,tamanho,0}', 0)::int * 4,
			privado.numero(dados, '{economia,deposito,tamanho,1}', 0)::int * 4])),
		'{economia,deposito,canto_inicial}', to_jsonb(array[
			privado.numero(dados, '{economia,deposito,canto_inicial,0}', 0)::int * 4,
			privado.numero(dados, '{economia,deposito,canto_inicial,1}', 0)::int * 4]))
	|| jsonb_build_object(
		'grade', jsonb_build_object('unidades_por_casa', 4, 'metros_por_unidade', 0.5, 'canteiro', jsonb_build_array(4, 4)),
		'posicionamento', coalesce(dados -> 'posicionamento',
			jsonb_build_object('passo_minimo', 1, 'canteiro', jsonb_build_object('passo', 1),
				'deposito', jsonb_build_object('passo', 1), 'ima_m', 0.4)),
		'cliente', coalesce(dados -> 'cliente', jsonb_build_object('grade', 2, 'build_minimo', 0)))
where chave = 'jogo'
	and not coalesce(dados ? 'grade', false);

update public.config_jogo set dados = jsonb_set(dados, '{objetos}', (
		select coalesce(jsonb_object_agg(k,
			case when jsonb_typeof(v -> 'tamanho') = 'array' then
				jsonb_set(v, '{tamanho}', to_jsonb(array[
					greatest(1, privado.numero(v, '{tamanho,0}', 1)::int) * 4,
					greatest(1, privado.numero(v, '{tamanho,1}', 1)::int) * 4]))
			else v || jsonb_build_object('tamanho', jsonb_build_array(4, 4)) end), '{}'::jsonb)
		from jsonb_each(dados -> 'objetos') as t(k, v)))
where chave = 'construcoes'
	and jsonb_typeof(dados -> 'objetos') = 'object';

-- ---------------------------------------------------------------------------
-- 5. Posição por retângulo
-- ---------------------------------------------------------------------------

create function privado.unidades_por_casa() returns int
language sql stable set search_path = ''
as $$
	select greatest(1, privado.numero(privado.config('jogo'), '{grade,unidades_por_casa}', 4)::int);
$$;

create function privado.tamanho_do_canteiro() returns int[]
language sql stable set search_path = ''
as $$
	select array[
		greatest(1, privado.numero(privado.config('jogo'), '{grade,canteiro,0}', 4)::int),
		greatest(1, privado.numero(privado.config('jogo'), '{grade,canteiro,1}', 4)::int)
	];
$$;

-- De quantas em quantas unidades o canto pode ficar: 'canteiro', 'deposito'
-- ou o id de uma construção. Nunca menos que posicionamento.passo_minimo. A
-- mesma conta de Farm.passo_de.
create function privado.passo_de(p_tipo text) returns int
language sql stable set search_path = ''
as $$
	select greatest(1,
		case when p_tipo in ('canteiro', 'deposito')
			then privado.numero(privado.config('jogo'), array['posicionamento', p_tipo, 'passo'], 1)::int
			else privado.numero(privado.objeto(p_tipo), '{passo}', 1)::int end,
		privado.numero(privado.config('jogo'), '{posicionamento,passo_minimo}', 1)::int);
$$;

create function privado.no_passo(p_x int, p_y int, p_passo int) returns boolean
language sql immutable set search_path = ''
as $$
	select p_passo <= 1 or (((p_x % p_passo) + p_passo) % p_passo = 0 and ((p_y % p_passo) + p_passo) % p_passo = 0);
$$;

-- Todas as unidades do retângulo ficam em casas da área.
create function privado.retangulo_na_area(p_terrenos text[], p_x int, p_y int, p_w int, p_h int) returns boolean
language sql stable set search_path = ''
as $$
	select p_w > 0 and p_h > 0 and not exists (
		select 1
		from (select privado.unidades_por_casa() as u) as g,
			generate_series(floor(p_x::numeric / g.u)::int, floor((p_x + p_w - 1)::numeric / g.u)::int) as cx,
			generate_series(floor(p_y::numeric / g.u)::int, floor((p_y + p_h - 1)::numeric / g.u)::int) as cy
		where not privado.dentro_da_area(p_terrenos, cx, cy)
	);
$$;

-- '' se o retângulo (em unidades) cabe livre; 'fora_da_area' se alguma
-- unidade sai da área; 'casa_ocupada' se encosta em canteiro, construção ou
-- depósito. p_deposito é {x, y} do depósito, ou nulo para não contar com ele.
-- p_ignorar_canteiro é {x, y} de um canteiro que não conta (o próprio, ao
-- mover); p_ignorar_objeto é o índice de uma construção que não conta. A
-- mesma conta de Farm.motivo_do_lugar.
create function privado.lugar_livre(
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

create or replace function privado.objeto_cabe_em(f public.fazendas, p_tipo text, p_x int, p_y int, p_rot int, p_ignorar int default -1)
returns text
language plpgsql stable set search_path = ''
as $$
declare
	t int[] := privado.tamanho_do_objeto(p_tipo, p_rot);
begin
	return privado.lugar_livre(f.jogador_id, f.terrenos, f.objetos, array[f.deposito_x, f.deposito_y],
		p_x, p_y, t[1], t[2], null, p_ignorar);
end;
$$;

create or replace function privado.deposito_cabe_em(p_jogador uuid, p_terrenos text[], p_x int, p_y int)
returns text
language plpgsql stable set search_path = ''
as $$
declare
	t int[] := privado.tamanho_do_deposito();
begin
	if t[1] <= 0 or t[2] <= 0 then
		return 'fora_da_area';
	end if;
	return privado.lugar_livre(p_jogador, p_terrenos,
		(select fz.objetos from public.fazendas fz where fz.jogador_id = p_jogador), null,
		p_x, p_y, t[1], t[2]);
end;
$$;

create or replace function privado.op_colocar_terra(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	c int[] := privado.tamanho_do_canteiro();
	v_motivo text;
begin
	if v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	if not privado.no_passo(v_x, v_y, privado.passo_de('canteiro')) then
		return privado.recusa('fora_do_passo');
	end if;
	v_motivo := privado.lugar_livre(f.jogador_id, f.terrenos, f.objetos, array[f.deposito_x, f.deposito_y],
		v_x, v_y, c[1], c[2]);
	if v_motivo <> '' then
		return privado.recusa(v_motivo);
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
	c int[] := privado.tamanho_do_canteiro();
	v_casa public.casas;
	v_motivo text;
begin
	if v_x is null or v_y is null or v_px is null or v_py is null then
		return privado.recusa('dados_invalidos');
	end if;
	select * into v_casa from public.casas where jogador_id = f.jogador_id and x = v_x and y = v_y;
	if not found then
		return privado.recusa('sem_terra');
	end if;
	if not privado.no_passo(v_px, v_py, privado.passo_de('canteiro')) then
		return privado.recusa('fora_do_passo');
	end if;
	-- Ficar no mesmo lugar não é movimento.
	if v_px = v_x and v_py = v_y then
		return privado.recusa('casa_ocupada');
	end if;
	v_motivo := privado.lugar_livre(f.jogador_id, f.terrenos, f.objetos, array[f.deposito_x, f.deposito_y],
		v_px, v_py, c[1], c[2], array[v_x, v_y]);
	if v_motivo <> '' then
		return privado.recusa(v_motivo);
	end if;
	update public.casas set x = v_px, y = v_py where jogador_id = f.jogador_id and x = v_x and y = v_y;
	return privado.aceita(jsonb_build_object('cultura', coalesce(v_casa.cultura, '')));
end;
$$;

create or replace function privado.op_mover_deposito(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	t int[] := privado.tamanho_do_deposito();
	v_motivo text;
begin
	if v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	if t[1] <= 0 or t[2] <= 0 then
		return privado.recusa('fora_da_area');
	end if;
	if not privado.no_passo(v_x, v_y, privado.passo_de('deposito')) then
		return privado.recusa('fora_do_passo');
	end if;
	v_motivo := privado.deposito_cabe_em(f.jogador_id, f.terrenos, v_x, v_y);
	if v_motivo <> '' then
		return privado.recusa(v_motivo);
	end if;
	update public.fazendas set deposito_x = v_x, deposito_y = v_y where jogador_id = f.jogador_id;
	return privado.aceita();
end;
$$;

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

create or replace function privado.op_mover_objeto(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_px int := privado.inteiro(d, 'para_x');
	v_py int := privado.inteiro(d, 'para_y');
	v_rot int := ((coalesce(privado.inteiro(d, 'rot'), 0) % 4) + 4) % 4;
	v_i int;
	v_tipo text;
	v_motivo text;
begin
	if v_x is null or v_y is null or v_px is null or v_py is null then
		return privado.recusa('dados_invalidos');
	end if;
	v_i := privado.indice_do_objeto(f.objetos, v_x, v_y);
	if v_i is null then
		return privado.recusa('sem_objeto');
	end if;
	v_tipo := f.objetos -> v_i ->> 'tipo';
	if not privado.no_passo(v_px, v_py, privado.passo_de(v_tipo)) then
		return privado.recusa('fora_do_passo');
	end if;
	v_motivo := privado.objeto_cabe_em(f, v_tipo, v_px, v_py, v_rot, v_i);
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

create or replace function privado.op_iniciar_obra(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_tipo text := d ->> 'objeto';
	v_dados jsonb := privado.objeto(v_tipo);
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_rot int := ((coalesce(privado.inteiro(d, 'rot'), 0) % 4) + 4) % 4;
	v_minimo int;
	v_limite int;
	v_preco bigint;
	v_motivo text;
begin
	if v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	if v_dados is null or jsonb_typeof(v_dados) <> 'object' then
		return privado.recusa('objeto_desconhecido');
	end if;
	if privado.quantas_etapas(v_tipo) = 0 then
		return privado.recusa('sem_obra');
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
	if not privado.no_passo(v_x, v_y, privado.passo_de(v_tipo)) then
		return privado.recusa('fora_do_passo');
	end if;
	v_motivo := privado.objeto_cabe_em(f, v_tipo, v_x, v_y, v_rot);
	if v_motivo <> '' then
		return privado.recusa(v_motivo);
	end if;
	update public.fazendas set
		moedas = moedas - v_preco,
		objetos = objetos || jsonb_build_array(jsonb_build_object(
			'tipo', v_tipo, 'x', v_x, 'y', v_y, 'rot', v_rot, 'desde', extract(epoch from now()),
			'obra', jsonb_build_object('etapa', 0, 'entregue', '{}'::jsonb))),
		estatisticas = privado.somar(estatisticas, 'objetos_comprados', 1)
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'objeto', v_tipo, 'moedas', v_preco,
		'transacao', jsonb_build_object('tipo', 'obra_iniciada', 'objeto', v_tipo, 'moedas', -v_preco)
	));
end;
$$;

-- ---------------------------------------------------------------------------
-- Conversão da grade 1 (casas) para a 2 (unidades), para saves e operações
-- de um jogo antigo que chegam por um jogo novo. A mesma conta de Grade.
-- ---------------------------------------------------------------------------

create function privado.vezes_quatro(p_item jsonb) returns jsonb
language sql immutable set search_path = ''
as $$
	select case when jsonb_typeof(p_item) <> 'object' then p_item else
		p_item
		|| case when jsonb_typeof(p_item -> 'x') = 'number' then jsonb_build_object('x', (p_item ->> 'x')::numeric * 4) else '{}'::jsonb end
		|| case when jsonb_typeof(p_item -> 'y') = 'number' then jsonb_build_object('y', (p_item ->> 'y')::numeric * 4) else '{}'::jsonb end
	end;
$$;

create function privado.dados_da_grade_1(p_tipo text, p_dados jsonb) returns jsonb
language sql immutable set search_path = ''
as $$
	select case when p_tipo = 'comprar_casa' or jsonb_typeof(p_dados) <> 'object' then p_dados else
		privado.vezes_quatro(p_dados)
		|| case when jsonb_typeof(p_dados -> 'para_x') = 'number' then jsonb_build_object('para_x', (p_dados ->> 'para_x')::numeric * 4) else '{}'::jsonb end
		|| case when jsonb_typeof(p_dados -> 'para_y') = 'number' then jsonb_build_object('para_y', (p_dados ->> 'para_y')::numeric * 4) else '{}'::jsonb end
	end;
$$;

create function privado.fazenda_da_grade_1(p_fazenda jsonb) returns jsonb
language sql immutable set search_path = ''
as $$
	select case when jsonb_typeof(p_fazenda) <> 'object' then p_fazenda else
		p_fazenda
		|| case when jsonb_typeof(p_fazenda -> 'casas') = 'array' then jsonb_build_object('casas',
			(select coalesce(jsonb_agg(privado.vezes_quatro(c) order by i), '[]'::jsonb)
			from jsonb_array_elements(p_fazenda -> 'casas') with ordinality as t(c, i))) else '{}'::jsonb end
		|| case when jsonb_typeof(p_fazenda -> 'objetos') = 'array' then jsonb_build_object('objetos',
			(select coalesce(jsonb_agg(privado.vezes_quatro(o) order by i), '[]'::jsonb)
			from jsonb_array_elements(p_fazenda -> 'objetos') with ordinality as t(o, i))) else '{}'::jsonb end
		|| case when jsonb_typeof(p_fazenda -> 'deposito') = 'object' then jsonb_build_object('deposito',
			privado.vezes_quatro(p_fazenda -> 'deposito')) else '{}'::jsonb end
	end;
$$;

-- ---------------------------------------------------------------------------
-- Migração do save do aparelho: canteiros por retângulo
-- ---------------------------------------------------------------------------

create or replace function privado.migrar_save_local_com_tetos(p_save jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	f public.fazendas;
	v_faz jsonb;
	v_mig jsonb := coalesce(privado.config('social') -> 'migracao', '{}'::jsonb);
	v_jogo jsonb := privado.config('jogo');
	v_moedas bigint;
	v_nivel int;
	v_xp int;
	v_teto_semente int;
	v_sementes jsonb;
	v_colheita jsonb := '{}'::jsonb;
	v_terrenos text[] := array['inicial'];
	v_candidato text;
	v_mudou boolean;
	v_volta int;
	v_niveis_dep int;
	v_dep_nivel int;
	v_dep_x int;
	v_dep_y int;
	v_tamanho int[] := privado.tamanho_do_deposito();
	v_canteiro int[] := privado.tamanho_do_canteiro();
	v_u int := privado.unidades_por_casa();
	v_capacidade int;
	v_resto int;
	v_quanto int;
	v_chave text;
	v_estat jsonb := '{}'::jsonb;
	v_item jsonb;
	v_achou boolean := false;
	r record;
begin
	select * into f from public.fazendas where jogador_id = v_eu for update;
	if not found then
		return privado.recusa('sem_fazenda');
	end if;
	if f.save_local_migrado then
		return privado.aceita(jsonb_build_object('repetida', true));
	end if;
	if coalesce(v_mig ->> 'ativa', 'false') <> 'true' then
		return privado.recusa('migracao_desligada');
	end if;
	if f.revisao > 0 then
		return privado.recusa('fazenda_em_uso');
	end if;
	v_faz := p_save -> 'fazenda';
	-- Só o save da grade fina (versão 2). O da versão 1 chega aqui já
	-- convertido por public.migrar_save_local.
	if jsonb_typeof(p_save) is distinct from 'object' or jsonb_typeof(v_faz) is distinct from 'object'
		or privado.inteiro(p_save, 'versao') is distinct from 2
		or octet_length(p_save::text) > 1048576 then
		return privado.recusa('save_invalido');
	end if;

	-- Moedas, nível e XP, com os tetos da migração.
	v_moedas := least(greatest(0, privado.numero(v_faz, '{moedas}', f.moedas)),
		privado.numero(v_mig, '{moedas_maximas}', 0))::bigint;
	v_nivel := least(greatest(1, privado.numero(v_faz, '{nivel}', 1)),
		least(privado.nivel_maximo(), privado.numero(v_mig, '{nivel_maximo}', 1)))::int;
	v_xp := least(greatest(0, privado.numero(v_faz, '{xp}', 0)), privado.xp_para_subir(v_nivel) - 1)::int;

	-- Sementes: só culturas que existem. Sem o campo, ficam as iniciais.
	v_teto_semente := privado.numero(v_mig, '{sementes_maximas_por_cultura}', 0)::int;
	if jsonb_typeof(v_faz -> 'sementes') = 'object' then
		select coalesce(jsonb_object_agg(chave,
			least(greatest(0, privado.numero(v_faz -> 'sementes', array[chave], 0)), v_teto_semente)::int), '{}'::jsonb)
		into v_sementes
		from jsonb_object_keys(privado.config('culturas')) as t(chave)
		where privado.numero(v_faz -> 'sementes', array[chave], 0) > 0;
	else
		v_sementes := f.sementes;
	end if;

	-- Terrenos: só os que existem e encostam na área, em qualquer ordem.
	if jsonb_typeof(v_faz -> 'terrenos') = 'array' then
		for v_volta in 1 .. 8 loop
			v_mudou := false;
			for v_candidato in
				select valor from jsonb_array_elements_text(v_faz -> 'terrenos') with ordinality as t(valor, ordem)
				where ordem <= 32 order by ordem
			loop
				if v_candidato <> all (v_terrenos)
					and exists (select 1 from privado.retangulos(array[v_candidato]))
					and privado.terreno_encosta(v_terrenos, v_candidato) then
					v_terrenos := v_terrenos || v_candidato;
					v_mudou := true;
				end if;
			end loop;
			exit when not v_mudou;
		end loop;
	end if;

	-- Canteiros: inteiros dentro da área e sem sobrepor outro, na ordem do
	-- save (o primeiro fica). Plantio no futuro vira "agora".
	delete from public.casas where jogador_id = v_eu;
	if jsonb_typeof(v_faz -> 'casas') = 'array' then
		for r in
			select privado.inteiro(valor, 'x') as cx, privado.inteiro(valor, 'y') as cy,
				valor ->> 'cultura' as cultura,
				privado.numero(valor, '{plantado_em}', 0) as plantado
			from jsonb_array_elements(v_faz -> 'casas') with ordinality as t(valor, ordem)
			where ordem <= 4000 and jsonb_typeof(valor) = 'object'
			order by ordem
		loop
			if r.cx is not null and r.cy is not null
				and privado.lugar_livre(v_eu, v_terrenos, '[]'::jsonb, null, r.cx, r.cy, v_canteiro[1], v_canteiro[2]) = '' then
				insert into public.casas (jogador_id, x, y, cultura, plantado_em)
				values (v_eu, r.cx, r.cy,
					case when privado.cultura(r.cultura) is not null then r.cultura end,
					case when privado.cultura(r.cultura) is not null
						then least(now(), to_timestamp(least(greatest(r.plantado, 0), 4102444800)::double precision)) end);
			end if;
		end loop;
	end if;

	-- Depósito: nível dentro do que existe; lugar que caiba, como em
	-- Farm._acomodar_deposito: o do save, o canto inicial, e o canto de cada
	-- casa da área, linha a linha.
	v_niveis_dep := greatest(1, coalesce(jsonb_array_length(
		case when jsonb_typeof(v_jogo #> '{economia,deposito,niveis}') = 'array'
			then v_jogo #> '{economia,deposito,niveis}' else '[]'::jsonb end), 0));
	v_dep_nivel := least(greatest(1, privado.numero(v_faz, '{deposito,nivel}', 1)), v_niveis_dep)::int;
	v_dep_x := coalesce(privado.inteiro(coalesce(v_faz -> 'deposito', '{}'::jsonb), 'x'), f.deposito_x);
	v_dep_y := coalesce(privado.inteiro(coalesce(v_faz -> 'deposito', '{}'::jsonb), 'y'), f.deposito_y);
	if v_tamanho[1] > 0 and v_tamanho[2] > 0
		and privado.deposito_cabe_em(v_eu, v_terrenos, v_dep_x, v_dep_y) <> '' then
		if privado.deposito_cabe_em(v_eu, v_terrenos, f.deposito_x, f.deposito_y) = '' then
			v_dep_x := f.deposito_x;
			v_dep_y := f.deposito_y;
			v_achou := true;
		else
			for r in
				select gx, gy
				from (select min(x0) as ax, min(y0) as ay, max(x1) as zx, max(y1) as zy from privado.retangulos(v_terrenos)) lim,
					generate_series(lim.ay, lim.zy - 1) as gy, generate_series(lim.ax, lim.zx - 1) as gx
				order by gy, gx
			loop
				if privado.deposito_cabe_em(v_eu, v_terrenos, r.gx * v_u, r.gy * v_u) = '' then
					v_dep_x := r.gx * v_u;
					v_dep_y := r.gy * v_u;
					v_achou := true;
					exit;
				end if;
			end loop;
		end if;
		if not v_achou then
			-- Sem lugar livre: fica no canto inicial e os canteiros debaixo saem.
			v_dep_x := f.deposito_x;
			v_dep_y := f.deposito_y;
			delete from public.casas
			where jogador_id = v_eu
				and x < v_dep_x + v_tamanho[1] and v_dep_x < x + v_canteiro[1]
				and y < v_dep_y + v_tamanho[2] and v_dep_y < y + v_canteiro[2];
		end if;
	end if;

	-- Colheita guardada: só culturas que existem, até onde o depósito comporta.
	v_capacidade := privado.capacidade_do_deposito(v_dep_nivel);
	v_resto := case when v_capacidade > 0 then v_capacidade else 2000000000 end;
	if jsonb_typeof(v_faz -> 'colheita') = 'object' then
		for v_chave in select chave from jsonb_object_keys(privado.config('culturas')) as t(chave) order by chave loop
			v_quanto := least(greatest(0, privado.numero(v_faz -> 'colheita', array[v_chave], 0)), v_resto)::int;
			if v_quanto > 0 then
				v_colheita := v_colheita || jsonb_build_object(v_chave, v_quanto);
				v_resto := v_resto - v_quanto;
			end if;
		end loop;
	end if;

	-- Totais da vida da fazenda.
	foreach v_chave in array array['moedas_ganhas', 'colheitas', 'unidades_colhidas', 'unidades_vendidas', 'sementes_compradas'] loop
		if privado.numero(v_faz -> 'estatisticas', array[v_chave], 0) > 0 then
			v_estat := v_estat || jsonb_build_object(v_chave,
				trunc(least(privado.numero(v_faz -> 'estatisticas', array[v_chave], 0), 1000000000000)));
		end if;
	end loop;

	-- Histórico e ids de operação: entram no livro para que uma operação
	-- local repetida depois da migração não valha de novo.
	if jsonb_typeof(v_faz -> 'historico') = 'array' then
		for v_item in
			select valor from (
				select valor, ordem from jsonb_array_elements(v_faz -> 'historico') with ordinality as t(valor, ordem)
				order by ordem desc limit 120
			) ultimas order by ordem
		loop
			if jsonb_typeof(v_item) = 'object' and length(coalesce(v_item ->> 'id', '')) between 1 and 64
				and jsonb_typeof(v_item -> 'tipo') = 'string' then
				insert into public.operacoes (jogador_id, id_op, tipo, em, resultado)
				values (v_eu, v_item ->> 'id', 'migrado',
					least(now(), to_timestamp(least(greatest(privado.numero(v_item, '{em}', 0), 0), 4102444800)::double precision)),
					privado.aceita(jsonb_build_object('transacao', v_item - 'id' - 'em')))
				on conflict do nothing;
			end if;
		end loop;
	end if;
	if jsonb_typeof(v_faz -> 'operacoes') = 'array' then
		insert into public.operacoes (jogador_id, id_op, tipo, resultado)
		select v_eu, valor, 'migrado', privado.aceita()
		from (
			select valor, ordem from jsonb_array_elements_text(v_faz -> 'operacoes') with ordinality as t(valor, ordem)
			order by ordem desc limit 400
		) ultimas
		where length(valor) between 1 and 64
		order by ordem
		on conflict do nothing;
	end if;

	if jsonb_typeof(p_save -> 'sessao') = 'object' and octet_length((p_save -> 'sessao')::text) <= 16384 then
		update public.sessoes set dados = p_save -> 'sessao', atualizada_em = now() where jogador_id = v_eu;
	end if;

	update public.fazendas set
		moedas = v_moedas,
		nivel = v_nivel,
		xp = v_xp,
		sementes = v_sementes,
		colheita = v_colheita,
		terrenos = v_terrenos,
		deposito_nivel = v_dep_nivel,
		deposito_x = v_dep_x,
		deposito_y = v_dep_y,
		tiles_colocados = greatest(
			least(greatest(0, privado.numero(v_faz, '{tiles_colocados}', 0)), 1000000)::int,
			(select count(*)::int from public.casas where jogador_id = v_eu)),
		estatisticas = v_estat,
		save_local_migrado = true,
		revisao = revisao + 1,
		atualizada_em = now()
	where jogador_id = v_eu;
	update public.jogadores set ultima_atividade = now() where id = v_eu;
	return privado.aceita(jsonb_build_object('estado', privado.estado(v_eu)));
end;
$$;
revoke all on function privado.migrar_save_local_com_tetos(jsonb) from public, anon, authenticated;

-- O estado diz em que grade estão as posições.
create or replace function privado.estado(p_jogador uuid) returns jsonb
language sql stable set search_path = ''
as $$
	select case when e.estado is null then null else
		jsonb_set(
			jsonb_set(e.estado, '{fazenda,bonus}', privado.bonus(p_jogador)),
			'{fazenda,materiais}', coalesce((select f.materiais from public.fazendas f where f.jogador_id = p_jogador), '{}'::jsonb))
		|| jsonb_build_object('premium', jsonb_build_object(
			'assinatura', privado.resumo_da_assinatura(p_jogador),
			'titulo', privado.titulo_de(p_jogador)))
		|| jsonb_build_object('versao', 2, 'grade', 2)
	end
	from (select privado.estado_ate_a_fase_2(p_jogador) as estado) e;
$$;

-- ---------------------------------------------------------------------------
-- 6. Versão do jogo
-- ---------------------------------------------------------------------------

-- Levanta 'cliente_desatualizado' se o jogo não fala a grade 2 ou se o build
-- dele é menor que cliente.build_minimo (build 0 é o do editor: passa).
create function privado.conferir_protocolo(p_protocolo jsonb) returns void
language plpgsql stable set search_path = ''
as $$
declare
	v_build int;
	v_minimo int := privado.numero(privado.config('jogo'), '{cliente,build_minimo}', 0)::int;
begin
	if jsonb_typeof(p_protocolo) is distinct from 'object'
		or privado.inteiro(p_protocolo, 'grade') is distinct from 2 then
		raise exception 'cliente_desatualizado';
	end if;
	v_build := coalesce(privado.inteiro(p_protocolo, 'build'), 0);
	if v_minimo > 0 and v_build > 0 and v_build < v_minimo then
		raise exception 'cliente_desatualizado';
	end if;
end;
$$;

-- As assinaturas antigas: o jogo de antes da grade fina recebe um erro, guarda
-- a fila e o jogador recarrega.
create or replace function public.entrar() returns jsonb
language plpgsql security definer set search_path = ''
as $$
begin
	raise exception 'cliente_desatualizado';
end;
$$;

create or replace function public.estado_da_fazenda() returns jsonb
language plpgsql security definer set search_path = ''
as $$
begin
	raise exception 'cliente_desatualizado';
end;
$$;

create or replace function public.aplicar_operacoes(p_operacoes jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
begin
	raise exception 'cliente_desatualizado';
end;
$$;

create or replace function public.aplicar_operacao(p_id text, p_tipo text, p_dados jsonb default '{}'::jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
begin
	raise exception 'cliente_desatualizado';
end;
$$;

create or replace function public.migrar_save_local(p_save jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
begin
	raise exception 'cliente_desatualizado';
end;
$$;

-- visitar era stable; a versão que só levanta o erro também é.
create or replace function public.visitar(p_dono uuid) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
begin
	raise exception 'cliente_desatualizado';
end;
$$;

-- As assinaturas novas.
create function public.entrar(p_protocolo jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_jogo jsonb := privado.config('jogo');
	v_economia jsonb;
	v_sementes jsonb;
	v_tentativa int;
begin
	perform privado.conferir_protocolo(p_protocolo);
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

create function public.estado_da_fazenda(p_protocolo jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
begin
	perform privado.conferir_protocolo(p_protocolo);
	perform privado.renovar_missoes(v_eu);
	return privado.estado(v_eu);
end;
$$;

create function public.aplicar_operacao(p_id text, p_tipo text, p_dados jsonb, p_protocolo jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
begin
	perform privado.conferir_protocolo(p_protocolo);
	return privado.aplicar(privado.eu(), p_id, p_tipo, coalesce(p_dados, '{}'::jsonb));
end;
$$;

-- Cada operação pode dizer a grade em que foi feita ("grade"). Sem o campo,
-- vale a do protocolo. Uma operação da grade 1 (fila antiga que escapou da
-- conversão do aparelho) é convertida aqui, com a mesma conta de Grade.
create function public.aplicar_operacoes(p_operacoes jsonb, p_protocolo jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := privado.eu();
	v_op jsonb;
	v_um jsonb;
	v_grade int;
	v_dados jsonb;
	v_resultados jsonb := '[]'::jsonb;
begin
	perform privado.conferir_protocolo(p_protocolo);
	if jsonb_typeof(p_operacoes) is distinct from 'array' then
		return privado.recusa('dados_invalidos');
	end if;
	if jsonb_array_length(p_operacoes) > 100 then
		return privado.recusa('lote_grande', jsonb_build_object('maximo', 100));
	end if;
	for v_op in select valor from jsonb_array_elements(p_operacoes) with ordinality as t(valor, ordem) order by ordem loop
		begin
			v_grade := coalesce(privado.inteiro(v_op, 'grade'), 2);
			v_dados := coalesce(v_op -> 'dados', '{}'::jsonb);
			if v_grade = 1 then
				v_dados := privado.dados_da_grade_1(v_op ->> 'tipo', v_dados);
			end if;
			if v_grade not in (1, 2) then
				v_um := privado.recusa('protocolo_invalido');
			else
				v_um := privado.aplicar(v_eu, v_op ->> 'id', v_op ->> 'tipo', v_dados);
			end if;
		exception when others then
			v_um := privado.recusa('erro_interno');
		end;
		v_resultados := v_resultados || jsonb_build_array(v_um || jsonb_build_object('id', v_op ->> 'id'));
	end loop;
	return privado.aceita(jsonb_build_object('resultados', v_resultados, 'estado', privado.estado(v_eu)));
end;
$$;

-- O save do aparelho: o da versão 1 (casas) é convertido para unidades antes.
create function public.migrar_save_local(p_save jsonb, p_protocolo jsonb) returns jsonb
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
		or coalesce(privado.config('social') #>> '{migracao,completa}', 'false') <> 'true'
		or jsonb_typeof(v_faz) is distinct from 'object' then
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
		guardados = case when jsonb_typeof(v_faz -> 'guardados') = jsonb_typeof(f.guardados) then v_faz -> 'guardados' else f.guardados end,
		ferramentas = case when jsonb_typeof(v_faz -> 'ferramentas') = jsonb_typeof(f.ferramentas) then v_faz -> 'ferramentas' else f.ferramentas end,
		missoes = case when jsonb_typeof(v_faz -> 'missoes') = jsonb_typeof(f.missoes) then v_faz -> 'missoes' else f.missoes end,
		conquistas = case when jsonb_typeof(v_faz -> 'conquistas') = jsonb_typeof(f.conquistas) then v_faz -> 'conquistas' else f.conquistas end,
		atualizada_em = now()
	where jogador_id = v_eu;

	return privado.aceita(jsonb_build_object('estado', privado.estado(v_eu), 'completa', true));
end;
$$;

create function public.visitar(p_dono uuid, p_protocolo jsonb) returns jsonb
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

revoke execute on all functions in schema privado from public, anon, authenticated;
grant execute on function privado.sao_amigos(uuid, uuid) to authenticated;
grant execute on function privado.tem_vinculo(uuid, uuid) to authenticated;
revoke execute on function public.entrar(jsonb), public.estado_da_fazenda(jsonb),
	public.aplicar_operacao(text, text, jsonb, jsonb), public.aplicar_operacoes(jsonb, jsonb),
	public.migrar_save_local(jsonb, jsonb), public.visitar(uuid, jsonb) from public, anon;
grant execute on function public.entrar(jsonb) to authenticated;
grant execute on function public.estado_da_fazenda(jsonb) to authenticated;
grant execute on function public.aplicar_operacao(text, text, jsonb, jsonb) to authenticated;
grant execute on function public.aplicar_operacoes(jsonb, jsonb) to authenticated;
grant execute on function public.migrar_save_local(jsonb, jsonb) to authenticated;
grant execute on function public.visitar(uuid, jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- 3. Conferência: se algo não bater, a migração inteira volta atrás.
-- ---------------------------------------------------------------------------

do $$
declare
	v_n bigint;
	v_c int[] := privado.tamanho_do_canteiro();
	v_t int[] := privado.tamanho_do_deposito();
	v_problema text;
begin
	-- Contagens iguais.
	if (select count(*) from public.casas) <> (select count(*) from privado.backup_grade_v1_casas) then
		raise exception 'grade_v2: número de canteiros mudou';
	end if;
	if (select count(*) from public.ajudas) <> (select count(*) from privado.backup_grade_v1_ajudas) then
		raise exception 'grade_v2: número de ajudas mudou';
	end if;
	if (select count(*) from public.fazendas) <> (select count(*) from privado.backup_grade_v1_fazendas) then
		raise exception 'grade_v2: número de fazendas mudou';
	end if;
	if exists (select 1 from public.fazendas where versao_grade <> 2) then
		raise exception 'grade_v2: fazenda sem conversão';
	end if;

	-- Cada canteiro é o de antes ×4, com a mesma plantação.
	select count(*) into v_n
	from public.casas c join privado.backup_grade_v1_casas b
		on b.jogador_id = c.jogador_id and b.x * 4 = c.x and b.y * 4 = c.y
		and b.cultura is not distinct from c.cultura and b.plantado_em is not distinct from c.plantado_em
		and b.ajudas = c.ajudas;
	if v_n <> (select count(*) from privado.backup_grade_v1_casas) then
		raise exception 'grade_v2: canteiro que não é o de antes ×4';
	end if;
	select count(*) into v_n
	from public.ajudas a join privado.backup_grade_v1_ajudas b
		on b.id = a.id and b.x * 4 = a.x and b.y * 4 = a.y;
	if v_n <> (select count(*) from privado.backup_grade_v1_ajudas) then
		raise exception 'grade_v2: ajuda que não é a de antes ×4';
	end if;

	-- O que o jogador tem não mudou; o depósito e as construções andaram ×4.
	select count(*) into v_n
	from public.fazendas f join privado.backup_grade_v1_fazendas b on b.jogador_id = f.jogador_id
	where f.moedas = b.moedas and f.gemas = b.gemas and f.nivel = b.nivel and f.xp = b.xp
		and f.sementes = b.sementes and f.colheita = b.colheita and f.guardados = b.guardados
		and f.materiais = b.materiais and f.ferramentas = b.ferramentas and f.terrenos = b.terrenos
		and f.missoes = b.missoes and f.conquistas = b.conquistas and f.estatisticas = b.estatisticas
		and f.revisao = b.revisao and f.tiles_colocados = b.tiles_colocados and f.deposito_nivel = b.deposito_nivel
		and f.deposito_x = b.deposito_x * 4 and f.deposito_y = b.deposito_y * 4
		and jsonb_array_length(f.objetos) = jsonb_array_length(b.objetos)
		and not exists (
			select 1
			from jsonb_array_elements(f.objetos) with ordinality as n(o, i)
			join jsonb_array_elements(b.objetos) with ordinality as v(o, i) on v.i = n.i
			where (n.o - 'x' - 'y') <> (v.o - 'x' - 'y')
				or privado.inteiro(n.o, 'x') is distinct from privado.inteiro(v.o, 'x') * 4
				or privado.inteiro(n.o, 'y') is distinct from privado.inteiro(v.o, 'y') * 4);
	if v_n <> (select count(*) from privado.backup_grade_v1_fazendas) then
		raise exception 'grade_v2: fazenda com valores diferentes dos de antes';
	end if;

	-- Nada fora da área.
	select 'canteiro fora da área: ' || c.x || ',' || c.y into v_problema
	from public.casas c join public.fazendas f on f.jogador_id = c.jogador_id
	where not privado.retangulo_na_area(f.terrenos, c.x, c.y, v_c[1], v_c[2]) limit 1;
	if v_problema is not null then
		raise exception 'grade_v2: %', v_problema;
	end if;
	select 'construção fora da área: ' || o.tipo || ' ' || o.x0 || ',' || o.y0 into v_problema
	from public.fazendas f, privado.objetos_no_chao(f.objetos) o
	where not privado.retangulo_na_area(f.terrenos, o.x0, o.y0, o.x1 - o.x0, o.y1 - o.y0) limit 1;
	if v_problema is not null then
		raise exception 'grade_v2: %', v_problema;
	end if;
	if v_t[1] > 0 and v_t[2] > 0 then
		select 'depósito fora da área: ' || f.deposito_x || ',' || f.deposito_y into v_problema
		from public.fazendas f
		where not privado.retangulo_na_area(f.terrenos, f.deposito_x, f.deposito_y, v_t[1], v_t[2]) limit 1;
		if v_problema is not null then
			raise exception 'grade_v2: %', v_problema;
		end if;
	end if;

	-- Nada sobreposto.
	if exists (
		select 1 from public.casas a join public.casas b
			on b.jogador_id = a.jogador_id and (b.x, b.y) <> (a.x, a.y)
			and a.x < b.x + v_c[1] and b.x < a.x + v_c[1] and a.y < b.y + v_c[2] and b.y < a.y + v_c[2]
	) then
		raise exception 'grade_v2: canteiros sobrepostos';
	end if;
	if exists (
		select 1 from public.casas c join public.fazendas f on f.jogador_id = c.jogador_id,
			privado.objetos_no_chao(f.objetos) o
		where c.x < o.x1 and o.x0 < c.x + v_c[1] and c.y < o.y1 and o.y0 < c.y + v_c[2]
	) then
		raise exception 'grade_v2: canteiro debaixo de construção';
	end if;
	if v_t[1] > 0 and v_t[2] > 0 and exists (
		select 1 from public.casas c join public.fazendas f on f.jogador_id = c.jogador_id
		where c.x < f.deposito_x + v_t[1] and f.deposito_x < c.x + v_c[1]
			and c.y < f.deposito_y + v_t[2] and f.deposito_y < c.y + v_c[2]
	) then
		raise exception 'grade_v2: canteiro debaixo do depósito';
	end if;
	if exists (
		select 1 from public.fazendas f, privado.objetos_no_chao(f.objetos) a, privado.objetos_no_chao(f.objetos) b
		where a.indice < b.indice and a.x0 < b.x1 and b.x0 < a.x1 and a.y0 < b.y1 and b.y0 < a.y1
	) then
		raise exception 'grade_v2: construções sobrepostas';
	end if;
	if v_t[1] > 0 and v_t[2] > 0 and exists (
		select 1 from public.fazendas f, privado.objetos_no_chao(f.objetos) o
		where o.x0 < f.deposito_x + v_t[1] and f.deposito_x < o.x1 and o.y0 < f.deposito_y + v_t[2] and f.deposito_y < o.y1
	) then
		raise exception 'grade_v2: construção debaixo do depósito';
	end if;
end;
$$;
