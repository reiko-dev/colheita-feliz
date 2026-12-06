-- Obras por etapas.
--
-- Construção que tem "obra" em data/construcoes.json não é mais comprada
-- pronta. O jogador inicia a obra num lugar do terreno (paga o custo inicial e
-- reserva as casas) e entrega os materiais de cada etapa, de uma vez ou aos
-- poucos. O prédio só passa a valer (bônus, produção) quando a última etapa
-- fecha.
--
-- No terreno, a obra é o mesmo objeto de sempre com o campo "obra":
--   {"tipo", "x", "y", "rot", "desde", "obra": {"etapa": 0, "entregue": {"tabua": 4}}}
-- "etapa" é o índice da etapa que está recebendo material. Objeto sem "obra"
-- está pronto: por isso tudo o que já existia continua concluído e valendo.

alter table public.fazendas
	-- Materiais de obra do jogador: {"tabua": 4, "prego": 2}
	add column materiais jsonb not null default '{}'::jsonb;

alter table public.presentes
	-- Material de obra que vai junto com as sementes ('' = nenhum).
	add column material text not null default '',
	add column material_quantidade int not null default 0 check (material_quantidade >= 0);


-- ---------------------------------------------------------------------------
-- Leitura da configuração
-- ---------------------------------------------------------------------------

-- Dados de um material de data/construcoes.json ("materiais"), ou null.
create function privado.material(p_id text) returns jsonb
language sql stable set search_path = ''
as $$
	select case when p_id is null or p_id = '' then null
		when jsonb_typeof(privado.config('construcoes') #> array['materiais', p_id]) = 'object'
			then privado.config('construcoes') #> array['materiais', p_id]
		else null end;
$$;

-- Quantas etapas tem a obra do item. Zero: o item é comprado pronto.
create function privado.quantas_etapas(p_tipo text) returns int
language sql stable set search_path = ''
as $$
	select case when jsonb_typeof(privado.objeto(p_tipo) #> '{obra,etapas}') = 'array'
		then jsonb_array_length(privado.objeto(p_tipo) #> '{obra,etapas}') else 0 end;
$$;

-- Verdadeiro se o objeto com o canto em (d.x, d.y) ainda está em obra.
create function privado.em_obra_em(p_objetos jsonb, d jsonb) returns boolean
language sql stable set search_path = ''
as $$
	select coalesce(jsonb_typeof(
		p_objetos -> privado.indice_do_objeto(p_objetos, privado.inteiro(d, 'x'), privado.inteiro(d, 'y')) -> 'obra') = 'object', false);
$$;

-- Obra em andamento não dá bônus: só conta o que está pronto.
create or replace function privado.efeito_dos_objetos(p_objetos jsonb, p_nome text) returns int
language sql stable set search_path = ''
as $$
	select coalesce(sum(privado.numero(privado.objeto(tipo), array['efeito', p_nome], 0)::int), 0)::int
	from (
		select distinct o ->> 'tipo' as tipo
		from jsonb_array_elements(case when jsonb_typeof(p_objetos) = 'array' then p_objetos else '[]'::jsonb end) as t(o)
		where jsonb_typeof(o -> 'obra') is distinct from 'object'
	) as tipos;
$$;


-- ---------------------------------------------------------------------------
-- Operações
-- ---------------------------------------------------------------------------

-- Construção com obra não é comprada pronta (as decorações continuam sendo).
create or replace function privado.op_comprar_objeto(f public.fazendas, d jsonb) returns jsonb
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
	return privado.aceita(jsonb_build_object(
		'objeto', v_tipo, 'moedas', v_preco,
		'transacao', jsonb_build_object('tipo', 'compra_objeto', 'objeto', v_tipo, 'moedas', -v_preco)
	));
end;
$$;

-- Começa a obra no lugar que o jogador escolheu: cobra o custo inicial, reserva
-- as casas e põe o canteiro de obras. A obra já conta para o limite do prédio.
create function privado.op_iniciar_obra(f public.fazendas, d jsonb) returns jsonb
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

-- Entrega à obra o que o jogador tem dos materiais que a etapa ainda pede.
-- Pode ser parte: o que foi entregue fica guardado na obra. Quando a etapa
-- fecha, a obra avança UMA etapa; na última, o prédio fica pronto e a
-- produção começa a contar daquele instante.
--
-- "etapa" (opcional) é a etapa que o aparelho estava vendo: se a obra já está
-- em outra, a entrega é recusada, e uma ação antiga que ficou na fila não cai
-- na etapa seguinte.
create function privado.op_entregar_material(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_i int;
	v_objeto jsonb;
	v_tipo text;
	v_etapa int;
	v_quantas int;
	v_receita jsonb;
	v_entregue jsonb;
	v_materiais jsonb := f.materiais;
	v_agora jsonb := '{}'::jsonb;
	v_chave text;
	v_falta int;
	v_dar int;
	v_total int := 0;
	v_completa boolean := true;
	v_concluida boolean := false;
begin
	if v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	v_i := privado.indice_do_objeto(f.objetos, v_x, v_y);
	if v_i is null then
		return privado.recusa('sem_objeto');
	end if;
	v_objeto := f.objetos -> v_i;
	if jsonb_typeof(v_objeto -> 'obra') is distinct from 'object' then
		return privado.recusa('obra_concluida');
	end if;
	v_tipo := v_objeto ->> 'tipo';
	v_etapa := greatest(0, privado.numero(v_objeto, '{obra,etapa}', 0)::int);
	if d ? 'etapa' and privado.inteiro(d, 'etapa') is distinct from v_etapa then
		return privado.recusa('etapa_errada', jsonb_build_object('etapa', v_etapa));
	end if;
	v_quantas := privado.quantas_etapas(v_tipo);
	v_receita := privado.objeto(v_tipo) #> array['obra', 'etapas', v_etapa::text, 'materiais'];
	if jsonb_typeof(v_receita) is distinct from 'object' then
		v_receita := '{}'::jsonb;
	end if;
	v_entregue := case when jsonb_typeof(v_objeto #> '{obra,entregue}') = 'object'
		then v_objeto #> '{obra,entregue}' else '{}'::jsonb end;

	for v_chave in select chave from jsonb_object_keys(v_receita) as t(chave) order by chave loop
		v_falta := greatest(0, privado.quanto(v_receita, v_chave) - privado.quanto(v_entregue, v_chave));
		v_dar := least(v_falta, privado.quanto(v_materiais, v_chave));
		if v_dar > 0 then
			v_entregue := privado.somar(v_entregue, v_chave, v_dar);
			v_materiais := privado.somar(v_materiais, v_chave, -v_dar);
			v_agora := privado.somar(v_agora, v_chave, v_dar);
			v_total := v_total + v_dar;
		end if;
		if v_falta - v_dar > 0 then
			v_completa := false;
		end if;
	end loop;
	if v_total = 0 and not v_completa then
		return privado.recusa('sem_material');
	end if;

	if v_completa then
		if v_etapa + 1 >= v_quantas then
			-- Pronto: o campo "obra" sai e a produção conta a partir de agora.
			v_concluida := true;
			v_objeto := (v_objeto - 'obra') || jsonb_build_object('desde', extract(epoch from now()));
		else
			v_objeto := jsonb_set(v_objeto, '{obra}', jsonb_build_object('etapa', v_etapa + 1, 'entregue', '{}'::jsonb));
		end if;
	else
		v_objeto := jsonb_set(v_objeto, '{obra}', jsonb_build_object('etapa', v_etapa, 'entregue', v_entregue));
	end if;
	update public.fazendas set
		materiais = v_materiais,
		objetos = jsonb_set(objetos, array[v_i::text], v_objeto),
		estatisticas = case when v_concluida then privado.somar(estatisticas, 'obras_concluidas', 1) else estatisticas end
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'objeto', v_tipo, 'etapa', v_etapa, 'entregues', v_agora, 'quantidade', v_total,
		'avancou', v_completa, 'concluida', v_concluida,
		'transacao', jsonb_build_object('tipo', 'entrega_de_material', 'objeto', v_tipo, 'etapa', v_etapa,
			'quantidade', v_total, 'avancou', v_completa, 'concluida', v_concluida)
	));
end;
$$;

-- Compra material de obra na Feirinha.
create function privado.op_comprar_material(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_id text := d ->> 'material';
	v_dados jsonb := privado.material(v_id);
	v_quantidade int := privado.inteiro(d, 'quantidade');
	v_minimo int;
	v_total bigint;
begin
	if v_dados is null then
		return privado.recusa('material_desconhecido');
	end if;
	if v_quantidade is null or v_quantidade <= 0 or v_quantidade > 999 then
		return privado.recusa('quantidade_invalida');
	end if;
	v_minimo := greatest(1, privado.numero(v_dados, '{nivel_minimo}', 1)::int);
	if f.nivel < v_minimo then
		return privado.recusa('nivel_baixo', jsonb_build_object('nivel', v_minimo));
	end if;
	v_total := greatest(0, privado.numero(v_dados, '{moedas}', 0)::bigint) * v_quantidade;
	if f.moedas < v_total then
		return privado.recusa('sem_moedas', jsonb_build_object('falta', v_total - f.moedas));
	end if;
	update public.fazendas set
		moedas = moedas - v_total,
		materiais = privado.somar(materiais, v_id, v_quantidade)
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'material', v_id, 'quantidade', v_quantidade, 'moedas', v_total,
		'transacao', jsonb_build_object('tipo', 'compra_material', 'material', v_id, 'quantidade', v_quantidade, 'moedas', -v_total)
	));
end;
$$;

-- Depois de uma colheita: a cada "a_cada_colheitas" colheitas, o jogador acha
-- um material da lista de data/construcoes.json ("achados"), em rodízio.
-- Devolve o material achado, ou null. A mesma conta é feita no aparelho.
create function privado.achado_da_colheita(p_jogador uuid) returns text
language plpgsql set search_path = ''
as $$
declare
	v_cfg jsonb := privado.config('construcoes') -> 'achados';
	v_cada int := greatest(0, privado.numero(v_cfg, '{a_cada_colheitas}', 0)::int);
	v_lista jsonb := v_cfg -> 'materiais';
	v_colheitas int;
	v_material text;
begin
	if v_cada = 0 or jsonb_typeof(v_lista) is distinct from 'array' or jsonb_array_length(v_lista) = 0 then
		return null;
	end if;
	select privado.quanto(estatisticas, 'colheitas') into v_colheitas from public.fazendas where jogador_id = p_jogador;
	if v_colheitas <= 0 or v_colheitas % v_cada <> 0 then
		return null;
	end if;
	v_material := v_lista ->> ((v_colheitas / v_cada - 1) % jsonb_array_length(v_lista));
	if privado.material(v_material) is null then
		return null;
	end if;
	update public.fazendas set materiais = privado.somar(materiais, v_material, 1) where jogador_id = p_jogador;
	return v_material;
end;
$$;


-- ---------------------------------------------------------------------------
-- Presentes: as sementes de sempre e, se quem envia escolher, material de obra
-- ---------------------------------------------------------------------------

create or replace function privado.op_enviar_presente(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_amigo uuid := privado.uuid_ou_nulo(d ->> 'amigo');
	v_id text := d ->> 'cultura';
	v_cultura jsonb := privado.cultura(v_id);
	v_minimo int;
	v_quantidade int := greatest(1, privado.social('{presentes,sementes_por_presente}', 1)::int);
	v_hoje date := privado.dia_de_hoje();
	v_presente uuid;
	v_material text := coalesce(d ->> 'material', '');
	v_quanto_material int := 0;
begin
	if v_amigo is null then
		return privado.recusa('dados_invalidos');
	end if;
	if v_cultura is null then
		return privado.recusa('cultura_desconhecida');
	end if;
	if v_amigo = f.jogador_id then
		return privado.recusa('voce_mesmo');
	end if;
	if not privado.sao_amigos(f.jogador_id, v_amigo) then
		return privado.recusa('nao_sao_amigos');
	end if;
	-- Só dá para presentear semente que quem envia já liberou.
	v_minimo := greatest(1, privado.numero(v_cultura, '{nivel_minimo}', 1)::int);
	if f.nivel < v_minimo then
		return privado.recusa('nivel_baixo', jsonb_build_object('nivel', v_minimo));
	end if;
	-- O material de obra que vai junto com as sementes, se quem envia escolheu um.
	if v_material <> '' then
		if privado.material(v_material) is null then
			return privado.recusa('material_desconhecido');
		end if;
		if f.nivel < greatest(1, privado.numero(privado.material(v_material), '{nivel_minimo}', 1)::int) then
			return privado.recusa('nivel_baixo', jsonb_build_object(
				'nivel', greatest(1, privado.numero(privado.material(v_material), '{nivel_minimo}', 1)::int)));
		end if;
		v_quanto_material := greatest(0, privado.social('{presentes,materiais_por_presente}', 0)::int);
		if v_quanto_material = 0 then
			v_material := '';
		end if;
	end if;
	if (select count(*) from public.presentes
		where remetente = f.jogador_id and destinatario = v_amigo and dia = v_hoje)
		>= privado.social('{presentes,por_amigo_por_dia}', 1)::int then
		return privado.recusa('presente_ja_enviado');
	end if;
	if (select count(*) from public.presentes where destinatario = v_amigo and recebido_em is null)
		>= privado.social('{presentes,caixa_limite}', 0)::int then
		return privado.recusa('caixa_cheia');
	end if;
	insert into public.presentes (remetente, destinatario, cultura, quantidade, dia, material, material_quantidade)
	values (f.jogador_id, v_amigo, v_id, v_quantidade, v_hoje, v_material, v_quanto_material)
	returning id into v_presente;
	return privado.aceita(jsonb_build_object(
		'presente', v_presente, 'cultura', v_id, 'quantidade', v_quantidade,
		'material', v_material, 'material_quantidade', v_quanto_material,
		'transacao', jsonb_build_object('tipo', 'presente_enviado', 'amigo', v_amigo, 'cultura', v_id, 'quantidade', v_quantidade)
	));
end;
$$;

create or replace function privado.op_receber_presente(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_id uuid := privado.uuid_ou_nulo(d ->> 'presente');
	v_presente public.presentes;
begin
	if v_id is null then
		return privado.recusa('dados_invalidos');
	end if;
	select * into v_presente from public.presentes
	where id = v_id and destinatario = f.jogador_id for update;
	if not found then
		return privado.recusa('presente_desconhecido');
	end if;
	if v_presente.recebido_em is not null then
		return privado.recusa('presente_ja_recebido');
	end if;
	update public.presentes set recebido_em = now() where id = v_id;
	-- Semente de cultura que saiu do jogo não entra, mas o presente sai da caixa.
	if privado.cultura(v_presente.cultura) is not null then
		update public.fazendas set sementes = privado.somar(sementes, v_presente.cultura, v_presente.quantidade)
		where jogador_id = f.jogador_id;
	end if;
	-- O material de obra que veio junto. Material que saiu do jogo não entra.
	if v_presente.material <> '' and v_presente.material_quantidade > 0 and privado.material(v_presente.material) is not null then
		update public.fazendas set materiais = privado.somar(materiais, v_presente.material, v_presente.material_quantidade)
		where jogador_id = f.jogador_id;
	end if;
	return privado.aceita(jsonb_build_object(
		'cultura', v_presente.cultura, 'quantidade', v_presente.quantidade, 'de', v_presente.remetente,
		'material', v_presente.material, 'material_quantidade', v_presente.material_quantidade,
		'transacao', jsonb_build_object('tipo', 'presente_recebido', 'de', v_presente.remetente,
			'cultura', v_presente.cultura, 'quantidade', v_presente.quantidade)
	));
end;
$$;

create or replace function public.novidades() returns jsonb
language sql stable security definer set search_path = ''
as $$
	with eu as (select privado.eu() as id)
	select jsonb_build_object(
		'agora', extract(epoch from now()),
		'ajudas', coalesce((
			select jsonb_agg(jsonb_build_object(
				'id', a.id, 'de', privado.cartao_do_jogador(a.ajudante), 'cultura', a.cultura,
				'x', a.x, 'y', a.y, 'segundos_reduzidos', a.segundos_reduzidos,
				'em', extract(epoch from a.em)) order by a.em)
			from public.ajudas a where a.dono = eu.id and not a.vista_pelo_dono), '[]'::jsonb),
		'presentes', coalesce((
			select jsonb_agg(jsonb_build_object(
				'id', p.id, 'de', privado.cartao_do_jogador(p.remetente), 'cultura', p.cultura,
				'quantidade', p.quantidade, 'material', p.material, 'material_quantidade', p.material_quantidade, 'enviado_em', extract(epoch from p.enviado_em)) order by p.enviado_em)
			from public.presentes p where p.destinatario = eu.id and p.recebido_em is null), '[]'::jsonb),
		'pedidos_de_amizade', (
			select count(*) from public.amizades a where a.destinatario = eu.id and not a.aceita)
	)
	from eu;
$$;


-- ---------------------------------------------------------------------------
-- Estado e o caminho das operações
-- ---------------------------------------------------------------------------

-- O estado ganha os materiais do jogador.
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


-- ---------------------------------------------------------------------------
-- Quem pode chamar o quê: as funções novas de `privado` ficam fechadas.
-- ---------------------------------------------------------------------------

revoke execute on all functions in schema privado from public, anon, authenticated;
grant execute on function privado.sao_amigos(uuid, uuid) to authenticated;
grant execute on function privado.tem_vinculo(uuid, uuid) to authenticated;
