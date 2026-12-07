-- Migração completa do save do aparelho (prévia).
--
-- Por que: na Web o jogo não lia as respostas grandes do servidor (gzip) e
-- testadores jogaram dias sem nada chegar. A conta deles segue vazia no
-- servidor (revisão 0) e o progresso está só no aparelho. A migração da Fase
-- 1B sobe esse save com tetos (nível 10, 5.000 moedas, 50 sementes) e sem
-- construções, ferramentas, missões, conquistas e materiais.
--
-- Com `social.migracao.completa` = true, depois da migração com tetos o save
-- vale inteiro: moedas, nível, XP, sementes, objetos (construções e obras),
-- guardados, ferramentas, missões, conquistas e materiais. Gemas continuam as
-- do servidor (são compradas). Só vale para conta vazia (revisão 0), como
-- antes, e uma vez só. Antes do lançamento público, desligar em
-- data/social.json (está em PENDENCIAS.md).

alter function public.migrar_save_local(jsonb) rename to migrar_save_local_com_tetos;
alter function public.migrar_save_local_com_tetos(jsonb) set schema privado;
revoke all on function privado.migrar_save_local_com_tetos(jsonb) from public, anon, authenticated;

-- Um objeto JSON de inteiros >= 0, só com as chaves que existem em p_validas
-- (ou qualquer chave, se p_validas for nulo).
create function privado.contagens(p_valor jsonb, p_validas jsonb, p_teto bigint) returns jsonb
language sql immutable set search_path = ''
as $$
	select coalesce(jsonb_object_agg(k, least(greatest(0, trunc((v #>> '{}')::numeric)), p_teto)::bigint), '{}'::jsonb)
	from jsonb_each(case when jsonb_typeof(p_valor) = 'object' then p_valor else '{}'::jsonb end) as t(k, v)
	where jsonb_typeof(v) = 'number' and (v #>> '{}')::numeric > 0
		and (p_validas is null or p_validas ? k);
$$;

create function public.migrar_save_local(p_save jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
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
$$;

revoke all on function public.migrar_save_local(jsonb) from public, anon;
grant execute on function public.migrar_save_local(jsonb) to authenticated;
