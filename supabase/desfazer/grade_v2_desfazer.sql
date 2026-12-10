-- Desfaz a migração da grade fina (20261210000000_grade_fina.sql e a config
-- publicada junto, 20261210005612_config_do_jogo.sql).
--
-- NÃO é uma migração: só roda à mão, se a grade fina precisar ser revertida
-- depois de aplicada. Antes, publique de novo o cliente da grade 1 (o build
-- anterior), porque o cliente da grade 2 deixa de conversar com o servidor.
--
--   psql "$DB_URL" -v ON_ERROR_STOP=1 --single-transaction -f supabase/desfazer/grade_v2_desfazer.sql
--
-- O que faz, numa transação só:
-- 1. Guarda o estado da grade 2 em privado.desfeito_grade_v2_* (nada se perde).
-- 2. Divide as posições por 4. O que foi jogado depois da migração continua:
--    - canteiro fora do passo de 4 (deslocado meia casa) não tem lugar na
--      grade de casas: vai para privado.desfeito_grade_v2_sem_lugar e a terra
--      sai do chão; quem tinha planta recebe a semente de volta;
--    - construção fora do passo volta para os guardados do jogador;
--    - o depósito fica na casa que contém o seu canto.
-- 3. Volta as funções e a config do jogo de antes, e tira a coluna versao_grade.
-- 4. Confere: nenhuma posição repetida, todo canteiro dentro da área.
--
-- As tabelas privado.backup_grade_v1_* ficam onde estão.

do $$
begin
	if not exists (select 1 from information_schema.columns
		where table_schema = 'public' and table_name = 'fazendas' and column_name = 'versao_grade') then
		raise exception 'a grade fina não está aplicada nesta base';
	end if;
	if to_regclass('privado.backup_grade_v1_config') is null then
		raise exception 'falta privado.backup_grade_v1_config';
	end if;
end;
$$;

-- 1. Cópias do estado da grade 2 -------------------------------------------

create table privado.desfeito_grade_v2_fazendas as select * from public.fazendas;
create table privado.desfeito_grade_v2_casas as select * from public.casas;
create table privado.desfeito_grade_v2_ajudas as select * from public.ajudas;
create table privado.desfeito_grade_v2_config as select * from public.config_jogo;
revoke all on privado.desfeito_grade_v2_fazendas, privado.desfeito_grade_v2_casas,
	privado.desfeito_grade_v2_ajudas, privado.desfeito_grade_v2_config from public, anon, authenticated;

-- 2. Posições ÷4 -------------------------------------------------------------

-- Canteiros que não cabem na grade de casas: fora do passo, ou que cairiam na
-- mesma casa que outro.
create table privado.desfeito_grade_v2_sem_lugar as
select c.* from public.casas c
where c.x % 4 <> 0 or c.y % 4 <> 0;
revoke all on privado.desfeito_grade_v2_sem_lugar from public, anon, authenticated;

-- A semente de quem tinha planta num canteiro sem lugar volta ao jogador.
update public.fazendas f set sementes = jsonb_set(f.sementes, array[s.cultura],
	to_jsonb(coalesce((f.sementes ->> s.cultura)::int, 0) + s.n))
from (select jogador_id, cultura, count(*)::int as n
	from privado.desfeito_grade_v2_sem_lugar where cultura is not null
	group by jogador_id, cultura) s
where s.jogador_id = f.jogador_id;

delete from public.casas where x % 4 <> 0 or y % 4 <> 0;
alter table public.casas drop constraint casas_pkey;
update public.casas set x = x / 4, y = y / 4;
alter table public.casas add primary key (jogador_id, x, y);

update public.ajudas set x = floor(x / 4.0)::int, y = floor(y / 4.0)::int;

-- Construções: no passo, ÷4; fora dele, de volta aos guardados.
update public.fazendas f set
	guardados = coalesce((
		select f.guardados || jsonb_object_agg(t.tipo, coalesce((f.guardados ->> t.tipo)::int, 0) + t.n)
		from (select o ->> 'tipo' as tipo, count(*)::int as n
			from jsonb_array_elements(f.objetos) o
			where jsonb_typeof(o) = 'object'
				and (coalesce(privado.inteiro(o, 'x'), 0) % 4 <> 0 or coalesce(privado.inteiro(o, 'y'), 0) % 4 <> 0)
			group by o ->> 'tipo') t), f.guardados),
	objetos = coalesce((
		select jsonb_agg(
			case when jsonb_typeof(o) = 'object' then
				o || jsonb_build_object('x', privado.inteiro(o, 'x') / 4, 'y', privado.inteiro(o, 'y') / 4)
			else o end
			order by i)
		from jsonb_array_elements(f.objetos) with ordinality as t(o, i)
		where jsonb_typeof(o) <> 'object'
			or (coalesce(privado.inteiro(o, 'x'), 0) % 4 = 0 and coalesce(privado.inteiro(o, 'y'), 0) % 4 = 0)), '[]'::jsonb)
where jsonb_typeof(f.objetos) = 'array';

update public.fazendas set
	deposito_x = floor(deposito_x / 4.0)::int,
	deposito_y = floor(deposito_y / 4.0)::int;

alter table public.fazendas drop column versao_grade;

-- 3. Config e funções de antes ----------------------------------------------

update public.config_jogo c set dados = b.dados, hash = b.hash, publicado_em = now()
from privado.backup_grade_v1_config b where b.chave = c.chave;

drop function public.aplicar_operacao(text, text, jsonb, jsonb);
drop function public.aplicar_operacoes(jsonb, jsonb);
drop function public.entrar(jsonb);
drop function public.estado_da_fazenda(jsonb);
drop function public.migrar_save_local(jsonb, jsonb);
drop function public.visitar(uuid, jsonb);

-- privado.deposito_cabe_em
CREATE OR REPLACE FUNCTION privado.deposito_cabe_em(p_jogador uuid, p_terrenos text[], p_x integer, p_y integer)
 RETURNS text
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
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
$function$
;

-- privado.estado
CREATE OR REPLACE FUNCTION privado.estado(p_jogador uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
	select case when e.estado is null then null else
		jsonb_set(
			jsonb_set(e.estado, '{fazenda,bonus}', privado.bonus(p_jogador)),
			'{fazenda,materiais}', coalesce((select f.materiais from public.fazendas f where f.jogador_id = p_jogador), '{}'::jsonb))
		|| jsonb_build_object('premium', jsonb_build_object(
			'assinatura', privado.resumo_da_assinatura(p_jogador),
			'titulo', privado.titulo_de(p_jogador)))
	end
	from (select privado.estado_ate_a_fase_2(p_jogador) as estado) e;
$function$
;

-- privado.migrar_save_local_com_tetos
CREATE OR REPLACE FUNCTION privado.migrar_save_local_com_tetos(p_save jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
	if jsonb_typeof(p_save) is distinct from 'object' or jsonb_typeof(v_faz) is distinct from 'object'
		or privado.inteiro(p_save, 'versao') is distinct from 1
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

	-- Tiles: dentro da área, um por casa. Plantio no futuro vira "agora".
	delete from public.casas where jogador_id = v_eu;
	if jsonb_typeof(v_faz -> 'casas') = 'array' then
		insert into public.casas (jogador_id, x, y, cultura, plantado_em)
		select distinct on (cx, cy) v_eu, cx, cy,
			case when privado.cultura(cultura) is not null then cultura end,
			case when privado.cultura(cultura) is not null
				then least(now(), to_timestamp(least(greatest(plantado, 0), 4102444800)::double precision)) end
		from (
			select privado.inteiro(valor, 'x') as cx, privado.inteiro(valor, 'y') as cy,
				valor ->> 'cultura' as cultura,
				privado.numero(valor, '{plantado_em}', 0) as plantado, ordem
			from jsonb_array_elements(v_faz -> 'casas') with ordinality as t(valor, ordem)
			where ordem <= 4000 and jsonb_typeof(valor) = 'object'
		) casas_do_save
		where cx is not null and cy is not null and privado.dentro_da_area(v_terrenos, cx, cy)
		order by cx, cy, ordem;
	end if;

	-- Depósito: nível dentro do que existe; lugar que caiba, como em
	-- Farm._acomodar_deposito.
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
				if privado.deposito_cabe_em(v_eu, v_terrenos, r.gx, r.gy) = '' then
					v_dep_x := r.gx;
					v_dep_y := r.gy;
					v_achou := true;
					exit;
				end if;
			end loop;
		end if;
		if not v_achou then
			-- Sem lugar livre: fica no canto inicial e os tiles debaixo saem.
			v_dep_x := f.deposito_x;
			v_dep_y := f.deposito_y;
			delete from public.casas
			where jogador_id = v_eu
				and x >= v_dep_x and x < v_dep_x + v_tamanho[1] and y >= v_dep_y and y < v_dep_y + v_tamanho[2];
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
$function$
;

-- privado.objeto_cabe_em
CREATE OR REPLACE FUNCTION privado.objeto_cabe_em(f fazendas, p_tipo text, p_x integer, p_y integer, p_rot integer, p_ignorar integer DEFAULT '-1'::integer)
 RETURNS text
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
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
$function$
;

-- privado.op_colocar_objeto
CREATE OR REPLACE FUNCTION privado.op_colocar_objeto(f fazendas, d jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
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
$function$
;

-- privado.op_colocar_terra
CREATE OR REPLACE FUNCTION privado.op_colocar_terra(f fazendas, d jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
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
$function$
;

-- privado.op_iniciar_obra
CREATE OR REPLACE FUNCTION privado.op_iniciar_obra(f fazendas, d jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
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
$function$
;

-- privado.op_mover_deposito
CREATE OR REPLACE FUNCTION privado.op_mover_deposito(f fazendas, d jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_motivo text;
begin
	if v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	v_motivo := privado.deposito_cabe_em(f.jogador_id, f.terrenos, v_x, v_y);
	if v_motivo <> '' then
		return privado.recusa(v_motivo);
	end if;
	update public.fazendas set deposito_x = v_x, deposito_y = v_y where jogador_id = f.jogador_id;
	return privado.aceita();
end;
$function$
;

-- privado.op_mover_objeto
CREATE OR REPLACE FUNCTION privado.op_mover_objeto(f fazendas, d jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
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
$function$
;

-- privado.op_mover_tile
CREATE OR REPLACE FUNCTION privado.op_mover_tile(f fazendas, d jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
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
$function$
;

-- public.aplicar_operacao
CREATE OR REPLACE FUNCTION public.aplicar_operacao(p_id text, p_tipo text, p_dados jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
	return privado.aplicar(privado.eu(), p_id, p_tipo, coalesce(p_dados, '{}'::jsonb));
end;
$function$
;

-- public.aplicar_operacoes
CREATE OR REPLACE FUNCTION public.aplicar_operacoes(p_operacoes jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
	v_eu uuid := privado.eu();
	v_op jsonb;
	v_um jsonb;
	v_resultados jsonb := '[]'::jsonb;
begin
	if jsonb_typeof(p_operacoes) is distinct from 'array' then
		return privado.recusa('dados_invalidos');
	end if;
	if jsonb_array_length(p_operacoes) > 100 then
		return privado.recusa('lote_grande', jsonb_build_object('maximo', 100));
	end if;
	for v_op in select valor from jsonb_array_elements(p_operacoes) with ordinality as t(valor, ordem) order by ordem loop
		begin
			v_um := privado.aplicar(v_eu, v_op ->> 'id', v_op ->> 'tipo', coalesce(v_op -> 'dados', '{}'::jsonb));
		exception when others then
			v_um := privado.recusa('erro_interno');
		end;
		v_resultados := v_resultados || jsonb_build_array(v_um || jsonb_build_object('id', v_op ->> 'id'));
	end loop;
	return privado.aceita(jsonb_build_object('resultados', v_resultados, 'estado', privado.estado(v_eu)));
end;
$function$
;

-- public.entrar
CREATE OR REPLACE FUNCTION public.entrar()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;

-- public.estado_da_fazenda
CREATE OR REPLACE FUNCTION public.estado_da_fazenda()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
	v_eu uuid := privado.eu();
begin
	perform privado.renovar_missoes(v_eu);
	return privado.estado(v_eu);
end;
$function$
;

-- public.migrar_save_local
CREATE OR REPLACE FUNCTION public.migrar_save_local(p_save jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
	v_eu uuid := privado.eu();
	v_res jsonb;
	v_faz jsonb := p_save -> 'fazenda';
	v_nivel int;
	f public.fazendas;
begin
	v_res := privado.migrar_save_local_com_tetos(p_save);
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
$function$
;

-- public.visitar
CREATE OR REPLACE FUNCTION public.visitar(p_dono uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;


drop function privado.conferir_protocolo(jsonb);
drop function privado.dados_da_grade_1(text, jsonb);
drop function privado.fazenda_da_grade_1(jsonb);
drop function privado.lugar_livre(uuid, text[], jsonb, integer[], integer, integer, integer, integer, integer[], integer);
drop function privado.no_passo(integer, integer, integer);
drop function privado.passo_de(text);
drop function privado.retangulo_na_area(text[], integer, integer, integer, integer);
drop function privado.tamanho_do_canteiro();
drop function privado.unidades_por_casa();
drop function privado.vezes_quatro(jsonb);

revoke execute on all functions in schema privado from public, anon, authenticated;
grant execute on function privado.sao_amigos(uuid, uuid) to authenticated;
grant execute on function privado.tem_vinculo(uuid, uuid) to authenticated;
revoke execute on function public.entrar(), public.estado_da_fazenda(),
	public.aplicar_operacao(text, text, jsonb), public.aplicar_operacoes(jsonb),
	public.migrar_save_local(jsonb), public.visitar(uuid) from public, anon;
grant execute on function public.entrar(), public.estado_da_fazenda(),
	public.aplicar_operacao(text, text, jsonb), public.aplicar_operacoes(jsonb),
	public.migrar_save_local(jsonb), public.visitar(uuid) to authenticated;

-- 4. Conferência ----------------------------------------------------------------

do $$
declare
	v_fora int;
	v_sem_lugar int;
begin
	select count(*) into v_fora from public.casas c join public.fazendas f using (jogador_id)
	where not privado.dentro_da_area(f.terrenos, c.x, c.y);
	if v_fora > 0 then
		raise exception 'desfazer: % canteiros fora da área; nada foi mudado', v_fora;
	end if;
	if (select count(*) from public.fazendas) <> (select count(*) from privado.desfeito_grade_v2_fazendas) then
		raise exception 'desfazer: o número de fazendas mudou; nada foi mudado';
	end if;
	select count(*) into v_sem_lugar from privado.desfeito_grade_v2_sem_lugar;
	raise notice 'grade 1 de volta; % canteiros sem lugar guardados em privado.desfeito_grade_v2_sem_lugar', v_sem_lugar;
end;
$$;
