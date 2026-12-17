-- O mesmo índice rege a maquete e a lotação. Preserva os demais abrigos.
create or replace function privado.nivel_do_abrigo(p_objeto jsonb) returns int
language sql stable set search_path = ''
as $$
	with cfg as (select privado.objeto(p_objeto ->> 'tipo') -> 'abrigo' as a)
	select least(greatest(1, coalesce(jsonb_array_length(a -> 'niveis'), 1)),
		greatest(1, case when a ->> 'por_etapa' = 'true'
			then case when jsonb_typeof(p_objeto -> 'obra') = 'object'
				then privado.numero(p_objeto, '{obra,etapa}', 0)::int + 1
				else jsonb_array_length(a -> 'niveis') end
			else privado.numero(p_objeto, '{nivel}', 1)::int end))
	from cfg;
$$;

create or replace function privado.op_guardar_no_abrigo(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_i int := privado.indice_do_objeto(f.objetos, privado.inteiro(d, 'x'), privado.inteiro(d, 'y'));
	v_j int := privado.indice_do_objeto(f.objetos, privado.inteiro(d, 'abrigo_x'), privado.inteiro(d, 'abrigo_y'));
	v_animal jsonb;
	v_abrigo jsonb;
	v_objetos jsonb;
begin
	if v_i is null or v_j is null then
		return privado.recusa('sem_objeto');
	end if;
	v_animal := f.objetos -> v_i;
	v_abrigo := f.objetos -> v_j;
	if not privado.e_abrigo(v_abrigo ->> 'tipo') then
		return privado.recusa('nao_e_abrigo');
	end if;
	if jsonb_typeof(v_abrigo -> 'obra') = 'object'
		and (coalesce(privado.objeto(v_abrigo ->> 'tipo') #>> '{abrigo,por_etapa}', 'false') <> 'true'
			or privado.vagas_do_abrigo(v_abrigo) < 1) then
		return privado.recusa('em_obra');
	end if;
	if not privado.animal_do_abrigo(v_abrigo ->> 'tipo', v_animal ->> 'tipo') then
		return privado.recusa('nao_e_animal');
	end if;
	if jsonb_array_length(privado.animais_do_abrigo(v_abrigo)) >= privado.vagas_do_abrigo(v_abrigo) then
		return privado.recusa('abrigo_cheio', jsonb_build_object('vagas', privado.vagas_do_abrigo(v_abrigo)));
	end if;
	v_abrigo := jsonb_set(v_abrigo, '{animais}', privado.animais_do_abrigo(v_abrigo) || jsonb_build_array(jsonb_build_object(
		'tipo', v_animal ->> 'tipo', 'desde', privado.numero(v_animal, '{desde}', 0)::double precision)));
	v_objetos := jsonb_set(f.objetos, array[v_j::text], v_abrigo) - v_i;
	update public.fazendas set objetos = v_objetos where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object('objeto', v_animal ->> 'tipo'));
end;
$$;


-- Preserva etapa e cavalos. Devolve só os itens parciais que não cabem mais.
do $$
declare
	f record;
	o jsonb;
	i int;
	receita jsonb;
	entrega jsonb;
	k text;
	n int;
	sobra int;
begin
	for f in select jogador_id, objetos, materiais from public.fazendas
		where objetos @> '[{"tipo":"estabulo"}]'::jsonb for update loop
		for i in 0 .. jsonb_array_length(f.objetos)-1 loop
			o := f.objetos -> i;
			if o ->> 'tipo' is distinct from 'estabulo' then continue; end if;
			if jsonb_typeof(o -> 'obra') = 'object' then
				receita := privado.objeto('estabulo') #> array['obra','etapas',o #>> '{obra,etapa}','materiais'];
				if receita is null then raise exception 'Etapa desconhecida'; end if;
				entrega := coalesce(o #> '{obra,entregue}', '{}'::jsonb);
				for k in select jsonb_object_keys(entrega) loop
					n := privado.quanto(entrega,k);
					sobra := greatest(0,n-privado.quanto(receita,k));
					if sobra > 0 then
						f.materiais := privado.somar(f.materiais,k,sobra);
						entrega := privado.somar(entrega,k,-sobra);
					end if;
				end loop;
				o := jsonb_set(o,'{obra,entregue}',entrega);
			end if;
			f.objetos := jsonb_set(f.objetos,array[i::text],jsonb_set(o,'{nivel}',to_jsonb(privado.nivel_do_abrigo(o))));
		end loop;
		update public.fazendas set objetos=f.objetos, materiais=f.materiais where jogador_id=f.jogador_id;
	end loop;
end;
$$;
