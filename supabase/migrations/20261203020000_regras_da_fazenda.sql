-- Fase 1B: as regras da fazenda no servidor.
--
-- É a mesma regra de core/farm.gd, escrita em PL/pgSQL. As recusas usam os
-- mesmos motivos (RECUSA_*) e os números vêm de public.config_jogo, que é
-- publicada a partir de data/. O relógio é sempre o do servidor (now()).
--
-- Cada função `privado.op_*` recebe a fazenda já travada (for update) e os
-- dados da operação. Confere tudo antes de mudar qualquer coisa e devolve
-- {"ok", "motivo", ...}. Quando a operação entra no histórico, a resposta traz
-- "transacao", no formato do histórico da Fase 1A.

-- ---------------------------------------------------------------------------
-- Apoio
-- ---------------------------------------------------------------------------

create function privado.config(p_chave text) returns jsonb
language sql stable set search_path = ''
as $$
	select dados from public.config_jogo where chave = p_chave;
$$;

-- Dados de uma cultura, ou null se ela não existe.
create function privado.cultura(p_id text) returns jsonb
language sql stable set search_path = ''
as $$
	select case when p_id is null or p_id = '' then null else privado.config('culturas') -> p_id end;
$$;

create function privado.aceita(p_extra jsonb default '{}'::jsonb) returns jsonb
language sql immutable set search_path = ''
as $$
	select jsonb_build_object('ok', true, 'motivo', '') || coalesce(p_extra, '{}'::jsonb);
$$;

create function privado.recusa(p_motivo text, p_extra jsonb default '{}'::jsonb) returns jsonb
language sql immutable set search_path = ''
as $$
	select jsonb_build_object('ok', false, 'motivo', p_motivo) || coalesce(p_extra, '{}'::jsonb);
$$;

-- Número inteiro de um campo do JSON, ou null se não for um inteiro razoável.
-- O Godot manda inteiros como 3.0, então 3.0 vale como 3.
create function privado.inteiro(p_dados jsonb, p_chave text) returns int
language plpgsql immutable set search_path = ''
as $$
declare
	v jsonb := p_dados -> p_chave;
	n numeric;
begin
	if v is null or jsonb_typeof(v) <> 'number' then
		return null;
	end if;
	n := (v #>> '{}')::numeric;
	if n <> trunc(n) or abs(n) > 1000000 then
		return null;
	end if;
	return n::int;
end;
$$;

-- Número de um caminho da configuração, com valor padrão.
create function privado.numero(p_json jsonb, p_caminho text[], p_padrao numeric) returns numeric
language sql immutable set search_path = ''
as $$
	select case when jsonb_typeof(p_json #> p_caminho) = 'number'
		then (p_json #>> p_caminho)::numeric else p_padrao end;
$$;

-- Quantidade guardada de uma chave em {"milho": 4, ...}.
create function privado.quanto(p_json jsonb, p_chave text) returns int
language sql immutable set search_path = ''
as $$
	select greatest(0, privado.numero(p_json, array[p_chave], 0)::int);
$$;

create function privado.somar(p_json jsonb, p_chave text, p_quanto bigint) returns jsonb
language sql immutable set search_path = ''
as $$
	select jsonb_set(coalesce(p_json, '{}'::jsonb), array[p_chave],
		to_jsonb(privado.numero(p_json, array[p_chave], 0)::bigint + p_quanto));
$$;

-- Soma de todos os valores de {"milho": 4, "alface": 2}.
create function privado.total(p_json jsonb) returns int
language sql immutable set search_path = ''
as $$
	select coalesce(sum(greatest(0, valor::numeric::int)), 0)::int
	from jsonb_each_text(coalesce(p_json, '{}'::jsonb)) as t(chave, valor)
	where valor ~ '^-?[0-9]+(\.[0-9]+)?$';
$$;

-- Arredonda como o roundi do Godot (metade vai para longe do zero).
create function privado.arredondar(p_valor double precision) returns bigint
language sql immutable set search_path = ''
as $$
	select round(p_valor::numeric)::bigint;
$$;


-- ---------------------------------------------------------------------------
-- Área jogável
-- ---------------------------------------------------------------------------

-- Retângulos dos terrenos pedidos. x1 e y1 ficam fora (como Rect2i.end).
create function privado.retangulos(p_terrenos text[]) returns table (id text, x0 int, y0 int, x1 int, y1 int)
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
	where t ->> 'id' = any (p_terrenos) and t ->> 'id' <> 'inicial';
$$;

create function privado.dentro_da_area(p_terrenos text[], p_x int, p_y int) returns boolean
language sql stable set search_path = ''
as $$
	select exists (
		select 1 from privado.retangulos(p_terrenos) r
		where p_x >= r.x0 and p_x < r.x1 and p_y >= r.y0 and p_y < r.y1
	);
$$;

-- Verdadeiro se o terreno `p_id` divide um lado com algum dos terrenos dados.
create function privado.terreno_encosta(p_terrenos text[], p_id text) returns boolean
language sql stable set search_path = ''
as $$
	select exists (
		select 1
		from privado.retangulos(array[p_id]) novo, privado.retangulos(p_terrenos) dono
		where ((novo.x0 = dono.x1 or novo.x1 = dono.x0) and novo.y0 < dono.y1 and dono.y0 < novo.y1)
			or ((novo.y0 = dono.y1 or novo.y1 = dono.y0) and novo.x0 < dono.x1 and dono.x0 < novo.x1)
	);
$$;

-- Tamanho da construção do depósito, em casas: [largura, altura]. [0, 0]
-- quando a configuração não tem "tamanho" (o depósito não ocupa lugar).
create function privado.tamanho_do_deposito() returns int[]
language sql stable set search_path = ''
as $$
	select array[
		greatest(0, privado.numero(privado.config('jogo'), '{economia,deposito,tamanho,0}', 0)::int),
		greatest(0, privado.numero(privado.config('jogo'), '{economia,deposito,tamanho,1}', 0)::int)
	];
$$;

create function privado.casa_e_do_deposito(p_f public.fazendas, p_x int, p_y int) returns boolean
language sql stable set search_path = ''
as $$
	select t[1] > 0 and t[2] > 0
		and p_x >= p_f.deposito_x and p_x < p_f.deposito_x + t[1]
		and p_y >= p_f.deposito_y and p_y < p_f.deposito_y + t[2]
	from (select privado.tamanho_do_deposito() as t) as tamanho;
$$;

-- A construção inteira cabe com o canto em (p_x, p_y)? Devolve '' se cabe,
-- ou o motivo: 'fora_da_area' ou 'casa_ocupada'.
create function privado.deposito_cabe_em(p_jogador uuid, p_terrenos text[], p_x int, p_y int) returns text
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
	) then
		return 'casa_ocupada';
	end if;
	return '';
end;
$$;


-- ---------------------------------------------------------------------------
-- Depósito, XP e expansão
-- ---------------------------------------------------------------------------

-- Quantas unidades cabem no depósito no nível dado. Zero = sem limite.
create function privado.capacidade_do_deposito(p_nivel int) returns int
language sql stable set search_path = ''
as $$
	with d as (select coalesce(privado.config('jogo') #> '{economia,deposito}', '{}'::jsonb) as c),
	n as (select case when jsonb_typeof(c -> 'niveis') = 'array' then c -> 'niveis' else '[]'::jsonb end as niveis, c from d)
	select case
		when jsonb_array_length(niveis) = 0 then greatest(0, privado.numero(c, '{capacidade}', 0)::int)
		else greatest(0, privado.numero(
			niveis -> (least(greatest(p_nivel, 1), jsonb_array_length(niveis)) - 1), '{capacidade}', 0)::int)
	end
	from n;
$$;

create function privado.nivel_maximo() returns int
language sql stable set search_path = ''
as $$
	select greatest(1, privado.numero(privado.config('jogo'), '{economia,niveis,nivel_maximo}', 99)::int);
$$;

-- XP que falta juntar, dentro do nível, para passar ao seguinte.
create function privado.xp_para_subir(p_nivel int) returns int
language sql stable set search_path = ''
as $$
	select greatest(1, privado.arredondar(
		privado.numero(privado.config('jogo'), '{economia,niveis,xp_base}', 20)::double precision
		* power(p_nivel::double precision,
			privado.numero(privado.config('jogo'), '{economia,niveis,expoente}', 1.5)::double precision)
	))::int;
$$;

-- Soma XP e sobe de nível enquanto der. Devolve quantos níveis subiu.
create function privado.ganhar_xp(p_jogador uuid, p_quanto int) returns int
language plpgsql set search_path = ''
as $$
declare
	v_nivel int;
	v_xp int;
	v_maximo int := privado.nivel_maximo();
	v_subiu int := 0;
begin
	if p_quanto is null or p_quanto <= 0 then
		return 0;
	end if;
	select nivel, xp into v_nivel, v_xp from public.fazendas where jogador_id = p_jogador;
	v_xp := v_xp + p_quanto;
	while v_nivel < v_maximo and v_xp >= privado.xp_para_subir(v_nivel) loop
		v_xp := v_xp - privado.xp_para_subir(v_nivel);
		v_nivel := v_nivel + 1;
		v_subiu := v_subiu + 1;
	end loop;
	if v_nivel >= v_maximo then
		v_xp := least(v_xp, privado.xp_para_subir(v_nivel));
	end if;
	update public.fazendas set nivel = v_nivel, xp = v_xp where jogador_id = p_jogador;
	return v_subiu;
end;
$$;

-- Custo da próxima expansão para quem já comprou `p_compradas` terrenos.
create function privado.custo_da_expansao(p_compradas int) returns jsonb
language sql stable set search_path = ''
as $$
	with e as (select coalesce(privado.config('jogo') -> 'expansao', '{}'::jsonb) as c)
	select jsonb_build_object(
		'moedas', privado.arredondar(
			privado.numero(c, '{moedas_base}', 0)::double precision
			* power(privado.numero(c, '{fator_moedas}', 1)::double precision, p_compradas)),
		'nivel', privado.numero(c, '{nivel_base}', 1)::int + p_compradas * privado.numero(c, '{niveis_por_compra}', 0)::int
	)
	from e;
$$;


-- ---------------------------------------------------------------------------
-- Operações
-- ---------------------------------------------------------------------------

create function privado.op_colocar_terra(f public.fazendas, d jsonb) returns jsonb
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
	if privado.casa_e_do_deposito(f, v_x, v_y)
		or exists (select 1 from public.casas where jogador_id = f.jogador_id and x = v_x and y = v_y) then
		return privado.recusa('casa_ocupada');
	end if;
	insert into public.casas (jogador_id, x, y) values (f.jogador_id, v_x, v_y);
	update public.fazendas set tiles_colocados = tiles_colocados + 1 where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object('transacao', jsonb_build_object('tipo', 'tile')));
end;
$$;

-- O tile inteiro muda de casa, com o que estiver plantado nele. Não custa nada.
create function privado.op_mover_tile(f public.fazendas, d jsonb) returns jsonb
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
	if privado.casa_e_do_deposito(f, v_px, v_py)
		or exists (select 1 from public.casas where jogador_id = f.jogador_id and x = v_px and y = v_py) then
		return privado.recusa('casa_ocupada');
	end if;
	update public.casas set x = v_px, y = v_py where jogador_id = f.jogador_id and x = v_x and y = v_y;
	return privado.aceita(jsonb_build_object('cultura', coalesce(v_casa.cultura, '')));
end;
$$;

-- Exclui o tile e o que estiver plantado nele. A perda é total.
create function privado.op_remover_tile(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_cultura text;
begin
	if v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	delete from public.casas where jogador_id = f.jogador_id and x = v_x and y = v_y
		returning cultura into v_cultura;
	if not found then
		return privado.recusa('sem_terra');
	end if;
	return privado.aceita(jsonb_build_object('cultura', coalesce(v_cultura, '')));
end;
$$;

-- Muda a construção do depósito de lugar. Não custa nada.
create function privado.op_mover_deposito(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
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
$$;

create function privado.op_comprar_semente(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_id text := d ->> 'cultura';
	v_cultura jsonb := privado.cultura(v_id);
	v_quantidade int := privado.inteiro(d, 'quantidade');
	v_minimo int;
	v_total bigint;
begin
	if v_cultura is null then
		return privado.recusa('cultura_desconhecida');
	end if;
	if v_quantidade is null or v_quantidade <= 0 or v_quantidade > 9999 then
		return privado.recusa('quantidade_invalida');
	end if;
	v_minimo := greatest(1, privado.numero(v_cultura, '{nivel_minimo}', 1)::int);
	if f.nivel < v_minimo then
		return privado.recusa('nivel_baixo', jsonb_build_object('nivel', v_minimo));
	end if;
	v_total := privado.numero(v_cultura, '{preco_semente}', 0)::bigint * v_quantidade;
	if f.moedas < v_total then
		return privado.recusa('sem_moedas', jsonb_build_object('falta', v_total - f.moedas));
	end if;
	update public.fazendas set
		moedas = moedas - v_total,
		sementes = privado.somar(sementes, v_id, v_quantidade),
		estatisticas = privado.somar(estatisticas, 'sementes_compradas', v_quantidade)
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'preco', v_total,
		'transacao', jsonb_build_object('tipo', 'compra_semente', 'cultura', v_id, 'quantidade', v_quantidade, 'moedas', -v_total)
	));
end;
$$;

-- Planta no instante do servidor. Gasta uma semente.
create function privado.op_plantar(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_id text := d ->> 'cultura';
	v_casa public.casas;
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
	update public.casas set cultura = v_id, plantado_em = now(), ajudas = 0
	where jogador_id = f.jogador_id and x = v_x and y = v_y;
	update public.fazendas set sementes = privado.somar(sementes, v_id, -1) where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'plantado_em', extract(epoch from now()),
		'transacao', jsonb_build_object('tipo', 'plantio', 'cultura', v_id, 'quantidade', 1)
	));
end;
$$;

-- Colhe a casa madura: a colheita vai para o depósito, o XP entra e a casa
-- volta a ser terra vazia.
create function privado.op_colher(f public.fazendas, d jsonb) returns jsonb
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
		estatisticas = privado.somar(privado.somar(estatisticas, 'colheitas', 1), 'unidades_colhidas', v_quantidade)
	where jogador_id = f.jogador_id;
	v_subiu := privado.ganhar_xp(f.jogador_id, v_xp);
	return privado.aceita(jsonb_build_object(
		'cultura', v_casa.cultura, 'quantidade', v_quantidade, 'xp', v_xp, 'niveis_ganhos', v_subiu,
		'transacao', jsonb_build_object('tipo', 'colheita', 'cultura', v_casa.cultura, 'quantidade', v_quantidade, 'xp', v_xp)
	));
end;
$$;

create function privado.op_vender(f public.fazendas, d jsonb) returns jsonb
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
	v_valor := privado.numero(v_cultura, '{preco_venda}', 0)::bigint * v_quantidade;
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

-- Vende de uma vez tudo o que está guardado, numa operação só.
create function privado.op_vender_tudo(f public.fazendas, d jsonb) returns jsonb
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

-- Compra o terreno: ele passa a fazer parte da área jogável. Só vale terreno
-- que divide um lado com a área que o jogador já tem.
create function privado.op_comprar_terreno(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_id text := d ->> 'terreno';
	v_custo jsonb;
	v_moedas bigint;
begin
	if v_id is null or v_id = '' then
		return privado.recusa('terreno_desconhecido');
	end if;
	if v_id = any (f.terrenos) then
		return privado.recusa('terreno_ja_comprado');
	end if;
	if not exists (select 1 from privado.retangulos(array[v_id])) then
		return privado.recusa('terreno_desconhecido');
	end if;
	if not privado.terreno_encosta(f.terrenos, v_id) then
		return privado.recusa('terreno_distante');
	end if;
	v_custo := privado.custo_da_expansao(cardinality(f.terrenos) - 1);
	if f.nivel < (v_custo ->> 'nivel')::int then
		return privado.recusa('nivel_baixo', jsonb_build_object('nivel', (v_custo ->> 'nivel')::int));
	end if;
	v_moedas := (v_custo ->> 'moedas')::bigint;
	if f.moedas < v_moedas then
		return privado.recusa('sem_moedas', jsonb_build_object('falta', v_moedas - f.moedas));
	end if;
	update public.fazendas set moedas = moedas - v_moedas, terrenos = terrenos || v_id
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'terreno', v_id, 'moedas', v_moedas,
		'transacao', jsonb_build_object('tipo', 'expansao', 'terreno', v_id, 'moedas', -v_moedas)
	));
end;
$$;

-- Sobe um nível do depósito: gasta moedas e aumenta a capacidade.
create function privado.op_melhorar_deposito(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_niveis jsonb := privado.config('jogo') #> '{economia,deposito,niveis}';
	v_proximo jsonb;
	v_moedas bigint;
begin
	if v_niveis is null or jsonb_typeof(v_niveis) <> 'array' or f.deposito_nivel >= jsonb_array_length(v_niveis) then
		return privado.recusa('deposito_no_maximo');
	end if;
	v_proximo := v_niveis -> f.deposito_nivel;
	v_moedas := greatest(0, privado.numero(v_proximo, '{moedas}', 0)::bigint);
	if f.moedas < v_moedas then
		return privado.recusa('sem_moedas', jsonb_build_object('falta', v_moedas - f.moedas));
	end if;
	update public.fazendas set moedas = moedas - v_moedas, deposito_nivel = deposito_nivel + 1
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'nivel', f.deposito_nivel + 1, 'moedas', v_moedas,
		'capacidade', greatest(0, privado.numero(v_proximo, '{capacidade}', 0)::int),
		'transacao', jsonb_build_object('tipo', 'melhoria_do_deposito', 'nivel', f.deposito_nivel + 1, 'moedas', -v_moedas)
	));
end;
$$;
