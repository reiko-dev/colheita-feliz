-- Desfaz 20261210180000_plantar_com_moedas: o plantio volta a exigir semente
-- comprada (definição da migração da Fase 2). Rode também a migração de
-- configuração anterior se quiser as 4 sementes iniciais de volta.

create or replace function privado.op_plantar(f public.fazendas, d jsonb) returns jsonb
language plpgsql set search_path = ''
as $$
declare
	v_x int := privado.inteiro(d, 'x');
	v_y int := privado.inteiro(d, 'y');
	v_id text := d ->> 'cultura';
	v_casa public.casas;
	v_quando timestamptz;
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
	v_quando := now() - make_interval(secs =>
		privado.numero(privado.cultura(v_id), '{tempo_crescimento_s}', 0)::double precision
		* privado.efeito_dos_objetos(f.objetos, 'adianto_do_plantio_pct') / 100.0);
	update public.casas set cultura = v_id, plantado_em = v_quando, ajudas = 0
	where jogador_id = f.jogador_id and x = v_x and y = v_y;
	update public.fazendas set
		sementes = privado.somar(sementes, v_id, -1),
		estatisticas = privado.somar(estatisticas, 'plantios', 1)
	where jogador_id = f.jogador_id;
	return privado.aceita(jsonb_build_object(
		'plantado_em', extract(epoch from v_quando),
		'transacao', jsonb_build_object('tipo', 'plantio', 'cultura', v_id, 'quantidade', 1)
	));
end;
$$;
