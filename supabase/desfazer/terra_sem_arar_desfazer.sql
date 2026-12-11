-- Desfaz 20261211190000_terra_sem_arar: volta colher, plantar, estado,
-- visita e a lista de operações de antes, e apaga a coluna casas.sem_arar
-- (os canteiros colhidos voltam a contar como arados; nada mais se perde).
-- Rode numa transação só:
--   begin; \i supabase/desfazer/terra_sem_arar_desfazer.sql; commit;
-- Depois, apague a linha da migração em supabase_migrations.schema_migrations
-- (versão 20261211190000) se ela foi aplicada pelo CLI.

-- A lista de operações sem 'arar' (versão das cercas).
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

drop function privado.op_arar(public.fazendas, jsonb);
drop function privado.op_colher(public.fazendas, jsonb);
drop function privado.op_plantar(public.fazendas, jsonb);
alter function privado.op_colher_sem_aragem(public.fazendas, jsonb) rename to op_colher;
alter function privado.op_plantar_sem_aragem(public.fazendas, jsonb) rename to op_plantar;

drop function privado.estado(uuid);
alter function privado.estado_sem_aragem(uuid) rename to estado;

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

alter table public.casas drop column sem_arar;

revoke execute on all functions in schema privado from public, anon, authenticated;
grant execute on function privado.sao_amigos(uuid, uuid) to authenticated;
grant execute on function privado.tem_vinculo(uuid, uuid) to authenticated;
