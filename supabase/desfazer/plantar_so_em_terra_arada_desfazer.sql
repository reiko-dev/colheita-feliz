-- Volta op_plantar à versão de 20261211190000_terra_sem_arar (plantar também ara).
create or replace function privado.op_plantar(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_resultado jsonb := privado.op_plantar_sem_aragem(f, d);
begin
	if coalesce((v_resultado ->> 'ok')::boolean, false) then
		update public.casas set sem_arar = false
		where jogador_id = f.jogador_id and x = privado.inteiro(d, 'x') and y = privado.inteiro(d, 'y');
	end if;
	return v_resultado;
end;
$$;
