-- Desfaz 20261211080000_cercas: volta as funções de antes e tira as novas.
--
-- ATENÇÃO: o último passo apaga a coluna fazendas.cercas (as cercas colocadas
-- somem). Antes, ele devolve cada cerca colocada para os guardados do dono,
-- para ninguém perder o que comprou. Rode numa transação só:
--   begin; \i supabase/desfazer/cercas_desfazer.sql; commit;

update public.fazendas f set guardados = (
	select coalesce(f.guardados, '{}'::jsonb) || coalesce(jsonb_object_agg(t.tipo,
		coalesce((f.guardados ->> t.tipo)::int, 0) + t.quantas), '{}'::jsonb)
	from (select c ->> 'tipo' as tipo, count(*)::int as quantas
		from jsonb_array_elements(f.cercas) c group by 1) t)
where jsonb_typeof(f.cercas) = 'array' and jsonb_array_length(f.cercas) > 0;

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

create or replace function privado.quantos_tem(f public.fazendas, p_tipo text) returns int
language sql stable set search_path = ''
as $$
	select privado.quanto(f.guardados, p_tipo)
		+ (select count(*)::int from privado.objetos_no_chao(f.objetos) o where o.tipo = p_tipo);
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

drop function if exists privado.op_colocar_cerca(public.fazendas, jsonb);
drop function if exists privado.op_mover_cerca(public.fazendas, jsonb);
drop function if exists privado.op_guardar_cerca(public.fazendas, jsonb);
drop function if exists privado.guardar_cercas_do_save(uuid, jsonb);
drop function if exists privado.motivo_da_cerca(public.fazendas, text, int, int, int, int);
drop function if exists privado.indice_da_cerca(jsonb, int, int, int);
drop function if exists privado.cerca_corta_retangulo(jsonb, int, int, int, int);
drop function if exists privado.arestas_das_cercas(jsonb);
drop function if exists privado.conexao_da_cerca(text);
drop function if exists privado.comprimento_da_cerca(text);
drop function if exists privado.e_cerca(text);

alter table public.fazendas drop column if exists cercas;

revoke execute on all functions in schema privado from public, anon, authenticated;
grant execute on function privado.sao_amigos(uuid, uuid) to authenticated;
grant execute on function privado.tem_vinculo(uuid, uuid) to authenticated;
