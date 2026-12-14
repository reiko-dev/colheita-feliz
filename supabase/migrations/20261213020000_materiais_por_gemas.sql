-- Materiais de obra sem moedas (Vitor, 2026-12-13): vêm do achado da
-- colheita e dos presentes de amigos, e quem tem pressa compra com Gemas.
-- O material com "gemas" em data/construcoes.json cobra Gemas; "moedas"
-- continua valendo para config antiga. Mesma conta de Farm.pode_comprar_material.

create or replace function privado.op_comprar_material(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_id text := d ->> 'material';
	v_dados jsonb := privado.material(v_id);
	v_quantidade int := privado.inteiro(d, 'quantidade');
	v_minimo int;
	v_total bigint;
	v_gemas bigint;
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
	v_gemas := greatest(0, privado.numero(v_dados, '{gemas}', 0)::bigint) * v_quantidade;
	if f.gemas < v_gemas then
		return privado.recusa('sem_gemas', jsonb_build_object('falta', v_gemas - f.gemas));
	end if;
	update public.fazendas set
		moedas = moedas - v_total,
		gemas = gemas - v_gemas,
		materiais = privado.somar(materiais, v_id, v_quantidade)
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'material', v_id, 'quantidade', v_quantidade, 'moedas', v_total, 'gemas', v_gemas,
		'transacao', jsonb_build_object('tipo', 'compra_material', 'material', v_id, 'quantidade', v_quantidade, 'moedas', -v_total)
			|| case when v_gemas > 0 then jsonb_build_object('gemas', -v_gemas) else '{}'::jsonb end
	));
end;
$$;
