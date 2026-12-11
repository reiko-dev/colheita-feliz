-- Terra que precisa ser arada de novo (20261211190000_terra_sem_arar):
-- canteiro novo vem arado, a colheita deixa sem arar, 'arar' volta, plantar
-- só depois de arar (20261211220000_plantar_so_em_terra_arada), e o estado e a visita contam.

do $$
declare
	r jsonb;
	e jsonb;
	v_casa jsonb;
begin
	perform teste.novo_jogador('arado_ana');
	perform teste.sou('arado_ana');
	perform public.entrar(teste.proto());
	update public.fazendas set sementes = '{"milho": 5}'::jsonb where jogador_id = teste.id('arado_ana');
	perform teste.op('colocar_terra', '{"x": 0, "y": 0}');
	perform teste.op('colocar_terra', '{"x": 4, "y": 0}');

	perform teste.igual(teste.op('arar', '{"x": 0, "y": 0}') ->> 'motivo', 'ja_arado', 'canteiro novo já vem arado');
	perform teste.igual(teste.op('arar', '{"x": 40, "y": 40}') ->> 'motivo', 'sem_terra', 'arar sem canteiro é recusado');
	perform teste.igual(teste.op('arar', '{"x": 0}') ->> 'motivo', 'dados_invalidos', 'arar sem a posição é recusado');

	perform teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}');
	perform teste.igual(teste.op('arar', '{"x": 0, "y": 0}') ->> 'motivo', 'ja_plantado', 'arar plantação é recusado');
	perform teste.passar_tempo('arado_ana', 100000);
	perform teste.igual(teste.op('colher', '{"x": 0, "y": 0}') ->> 'ok', 'true', 'colhe');
	perform teste.confere((select sem_arar from public.casas where jogador_id = teste.id('arado_ana') and x = 0 and y = 0),
		'depois da colheita o canteiro fica sem arar');
	perform teste.confere(not (select sem_arar from public.casas where jogador_id = teste.id('arado_ana') and x = 4 and y = 0),
		'o vizinho continua arado');

	e := public.estado_da_fazenda(teste.proto());
	select c into v_casa from jsonb_array_elements(e #> '{estado,fazenda,casas}') c where (c ->> 'x')::int = 0 and (c ->> 'y')::int = 0;
	if v_casa is null then
		select c into v_casa from jsonb_array_elements(e #> '{fazenda,casas}') c where (c ->> 'x')::int = 0 and (c ->> 'y')::int = 0;
	end if;
	perform teste.igual(v_casa ->> 'sem_arar', 'true', 'o estado diz que o canteiro colhido está sem arar');

	r := teste.op('arar', '{"x": 0, "y": 0}');
	perform teste.igual(r ->> 'ok', 'true', 'arar o canteiro colhido');
	perform teste.confere(not (r ? 'transacao'), 'arar não entra no histórico de transações');
	perform teste.confere(not (select sem_arar from public.casas where jogador_id = teste.id('arado_ana') and x = 0 and y = 0),
		'arado de novo');
	perform teste.igual((teste.fazenda('arado_ana')).sementes ->> 'milho', '4', 'arar não gasta nada');

	-- Terra sem arar recusa o plantio (20261211220000_plantar_so_em_terra_arada).
	perform teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}');
	perform teste.passar_tempo('arado_ana', 100000);
	perform teste.op('colher', '{"x": 0, "y": 0}');
	r := teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}');
	perform teste.igual(r ->> 'motivo', 'precisa_arar', 'plantar na terra sem arar é recusado');
	perform teste.confere((select sem_arar and cultura is null from public.casas where jogador_id = teste.id('arado_ana') and x = 0 and y = 0),
		'o plantio recusado não planta nem ara');
	perform teste.igual((teste.fazenda('arado_ana')).sementes ->> 'milho', '3', 'o plantio recusado não gasta semente');
	perform teste.op('arar', '{"x": 0, "y": 0}');
	r := teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}');
	perform teste.igual(r ->> 'ok', 'true', 'depois de arar, o plantio é aceito');

	-- Mover leva o estado junto.
	perform teste.passar_tempo('arado_ana', 100000);
	perform teste.op('colher', '{"x": 0, "y": 0}');
	perform teste.igual(teste.op('mover_tile', '{"x": 0, "y": 0, "para_x": 0, "para_y": 8}') ->> 'ok', 'true', 'move o canteiro colhido');
	perform teste.confere((select sem_arar from public.casas where jogador_id = teste.id('arado_ana') and x = 0 and y = 8),
		'o canteiro movido continua sem arar');
end;
$$;
