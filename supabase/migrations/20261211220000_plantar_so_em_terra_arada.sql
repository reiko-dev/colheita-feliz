-- Plantar só em terra arada (Vitor, 2026-12-11).
--
-- Antes, plantar num canteiro colhido também arava. Agora o canteiro sem arar
-- recusa o plantio com 'precisa_arar' e o jogador usa o Arar antes.
-- Cliente antigo que tentar plantar ali recebe a recusa e a fila tira a
-- operação, como em qualquer outra recusa.
--
-- Desfazer: supabase/desfazer/plantar_so_em_terra_arada_desfazer.sql.

create or replace function privado.op_plantar(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_resultado jsonb;
begin
	if exists (
		select 1 from public.casas
		where jogador_id = f.jogador_id and x = privado.inteiro(d, 'x') and y = privado.inteiro(d, 'y')
			and sem_arar and cultura is null
	) then
		return privado.recusa('precisa_arar');
	end if;
	v_resultado := privado.op_plantar_sem_aragem(f, d);
	return v_resultado;
end;
$$;
