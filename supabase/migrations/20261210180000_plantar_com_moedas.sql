-- Plantar pagando direto com moedas (Vitor, 2026-12-10).
--
-- Não existe mais compra de semente como item de estoque. O jogador escolhe a
-- cultura e cada plantio desconta das moedas o preço da semente, na hora.
-- Sementes guardadas (presentes de amigos, roleta, passe da Season, loja de
-- Gemas e as que ficaram da mecânica antiga) são gastas primeiro, sem custo.
--
-- Sem semente guardada, o plantio pede o nível mínimo da cultura (antes quem
-- barrava era a compra). Cada plantio pago soma 1 em `sementes_compradas`,
-- para as missões e conquistas que contam compras continuarem valendo.
--
-- `comprar_semente` continua aceito: um cliente antigo ou uma fila offline
-- feita antes desta versão não perde a operação.
--
-- Desfazer: supabase/desfazer/plantar_com_moedas_desfazer.sql.

create or replace function privado.op_plantar(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_id text := d ->> 'cultura';
	v_cultura jsonb := privado.cultura(v_id);
	v_casa public.casas;
	v_quando timestamptz;
	v_guardada boolean;
	v_minimo int;
	v_preco bigint := 0;
	v_transacao jsonb;
begin
	if v_x is null or v_y is null then
		return privado.recusa('dados_invalidos');
	end if;
	if v_cultura is null then
		return privado.recusa('cultura_desconhecida');
	end if;
	select * into v_casa from public.casas where jogador_id = f.jogador_id and x = v_x and y = v_y;
	if not found then
		return privado.recusa('sem_terra');
	end if;
	if v_casa.cultura is not null then
		return privado.recusa('ja_plantado');
	end if;
	v_guardada := privado.quanto(f.sementes, v_id) > 0;
	if not v_guardada then
		v_minimo := greatest(1, privado.numero(v_cultura, '{nivel_minimo}', 1)::int);
		if f.nivel < v_minimo then
			return privado.recusa('nivel_baixo', jsonb_build_object('nivel', v_minimo));
		end if;
		v_preco := greatest(0, privado.numero(v_cultura, '{preco_semente}', 0)::bigint);
		if f.moedas < v_preco then
			return privado.recusa('sem_moedas', jsonb_build_object('falta', v_preco - f.moedas));
		end if;
	end if;
	v_quando := now() - make_interval(secs =>
		privado.numero(v_cultura, '{tempo_crescimento_s}', 0)::double precision
		* privado.efeito_dos_objetos(f.objetos, 'adianto_do_plantio_pct') / 100.0);
	update public.casas set cultura = v_id, plantado_em = v_quando, ajudas = 0
	where jogador_id = f.jogador_id and x = v_x and y = v_y;
	if v_guardada then
		update public.fazendas set
			sementes = privado.somar(sementes, v_id, -1),
			estatisticas = privado.somar(estatisticas, 'plantios', 1)
		where jogador_id = f.jogador_id;
	else
		update public.fazendas set
			moedas = moedas - v_preco,
			estatisticas = privado.somar(privado.somar(estatisticas, 'plantios', 1), 'sementes_compradas', 1)
		where jogador_id = f.jogador_id;
	end if;
	v_transacao := jsonb_build_object('tipo', 'plantio', 'cultura', v_id, 'quantidade', 1);
	if v_preco > 0 then
		v_transacao := v_transacao || jsonb_build_object('moedas', -v_preco);
	end if;
	return privado.aceita(jsonb_build_object(
		'preco', v_preco,
		'plantado_em', extract(epoch from v_quando),
		'transacao', v_transacao
	));
end;
$$;
