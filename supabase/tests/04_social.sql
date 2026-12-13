-- Amigos, visita, ajuda e presentes, com os limites de data/social.json.
--
-- soc_eva ajuda e presenteia; soc_ana, soc_bia, soc_caio e soc_davi são as
-- fazendas amigas dela; soc_fred é um estranho.

-- Apelido
do $$
declare
	v_nome text;
begin
	foreach v_nome in array array['soc_ana', 'soc_bia', 'soc_caio', 'soc_davi', 'soc_eva', 'soc_fred'] loop
		perform teste.novo_jogador(v_nome);
		perform teste.sou(v_nome);
		perform public.entrar(teste.proto());
	end loop;

	perform teste.sou('soc_ana');
	perform teste.igual(public.definir_apelido('Soc Ana') ->> 'ok', 'true', 'define um apelido válido');
	perform teste.igual((select apelido from public.jogadores where id = teste.id('soc_ana')), 'Soc Ana', 'o apelido fica gravado');
	perform teste.igual(public.definir_apelido('Soc Ana') ->> 'ok', 'true', 'pode definir o próprio apelido de novo');
	perform teste.igual(public.definir_apelido('SOC ANA') ->> 'ok', 'true', 'pode trocar maiúsculas do próprio apelido');
	perform teste.igual(public.definir_apelido('Soc Ana') ->> 'ok', 'true', 'volta ao apelido de antes');
	perform teste.igual(public.definir_apelido('ab') ->> 'motivo', 'apelido_invalido', 'apelido com 2 letras é curto demais');
	perform teste.igual(public.definir_apelido('   ab   ') ->> 'motivo', 'apelido_invalido', 'espaços nas pontas não contam no tamanho');
	perform teste.igual(public.definir_apelido(repeat('a', 17)) ->> 'motivo', 'apelido_invalido', 'apelido com 17 letras é longo demais');
	perform teste.igual(public.definir_apelido(repeat('a', 16)) ->> 'ok', 'true', 'apelido com 16 letras vale');
	perform teste.igual(public.definir_apelido('ana!') ->> 'motivo', 'apelido_invalido', 'apelido com pontuação é recusado');
	perform teste.igual(public.definir_apelido('<script>') ->> 'motivo', 'apelido_invalido', 'apelido com sinais é recusado');
	perform teste.igual(public.definir_apelido(null) ->> 'motivo', 'apelido_invalido', 'apelido nulo é recusado');
	perform teste.igual(public.definir_apelido('João_da-Roça 2') ->> 'ok', 'true', 'aceita acento, número, espaço, hífen e sublinhado');
	perform teste.igual(public.definir_apelido('Soc Ana') ->> 'ok', 'true', 'soc_ana volta a se chamar Soc Ana');

	perform teste.sou('soc_bia');
	perform teste.igual(public.definir_apelido('soc ana') ->> 'motivo', 'apelido_em_uso', 'apelido de outra pessoa (outra caixa) está em uso');
	perform teste.igual(public.definir_apelido('SocBia') ->> 'ok', 'true', 'soc_bia define o apelido');
	perform teste.sou('soc_caio');
	perform public.definir_apelido('SocCaio');
	perform teste.sou('soc_davi');
	perform public.definir_apelido('SocDavi');
	perform teste.sou('soc_eva');
	perform public.definir_apelido('SocEva');
	perform teste.sou('soc_fred');
	perform public.definir_apelido('SocFred');
end;
$$;

-- Pedidos de amizade
do $$
declare
	r jsonb;
	v_codigo_ana text := (select codigo_de_amigo from public.jogadores where id = teste.id('soc_ana'));
	v_pedido uuid;
	a jsonb;
begin
	perform teste.sou('soc_eva');
	r := public.pedir_amizade(lower(v_codigo_ana));
	perform teste.igual(r ->> 'ok', 'true', 'pede amizade pelo código de amigo (em minúsculas)');
	perform teste.igual(r ->> 'aceita', 'false', 'o pedido fica pendente');
	perform teste.igual(r #>> '{jogador,apelido}', 'Soc Ana', 'o pedido devolve o cartão do outro jogador');
	v_pedido := (r ->> 'amizade')::uuid;
	perform teste.igual(public.pedir_amizade(v_codigo_ana) ->> 'motivo', 'pedido_ja_enviado', 'não pede duas vezes');
	perform teste.igual(public.pedir_amizade('sOcBiA') ->> 'ok', 'true', 'pede amizade pelo apelido, sem diferenciar maiúsculas');
	perform teste.igual(public.pedir_amizade('ninguem-aqui') ->> 'motivo', 'jogador_nao_encontrado', 'apelido que não existe');
	perform teste.igual(public.pedir_amizade('') ->> 'motivo', 'jogador_nao_encontrado', 'pedido vazio');
	perform teste.igual(public.pedir_amizade('SocEva') ->> 'motivo', 'voce_mesmo', 'não pede amizade a si mesmo');
	perform teste.igual(public.responder_amizade(v_pedido, true) ->> 'motivo', 'pedido_desconhecido', 'quem pediu não aceita o próprio pedido');

	-- amigos() mostra os pedidos dos dois lados.
	a := public.amigos();
	perform teste.igual((select string_agg(p ->> 'apelido', ',' order by p ->> 'apelido') from jsonb_array_elements(a -> 'pedidos_enviados') p),
		'Soc Ana,SocBia', 'amigos() lista os pedidos enviados');
	perform teste.igual(jsonb_array_length(a -> 'amigos')::text, '0', 'pedido pendente não é amigo ainda');
	perform teste.sou('soc_ana');
	a := public.amigos();
	perform teste.igual((select string_agg(p ->> 'apelido', ',') from jsonb_array_elements(a -> 'pedidos_recebidos') p),
		'SocEva', 'amigos() lista os pedidos recebidos');
	perform teste.igual((a #>> '{pedidos_recebidos,0,amizade}'), v_pedido::text, 'o pedido recebido traz o id para responder');

	-- Aceitar e recusar
	perform teste.sou('soc_caio');
	perform teste.igual(public.responder_amizade(v_pedido, true) ->> 'motivo', 'pedido_desconhecido', 'terceiro não responde pedido alheio');
	perform teste.sou('soc_ana');
	r := public.responder_amizade(v_pedido, true);
	perform teste.igual(r ->> 'aceita', 'true', 'quem recebeu aceita o pedido');
	perform teste.igual(public.responder_amizade(v_pedido, true) ->> 'motivo', 'ja_sao_amigos', 'pedido já aceito não é respondido de novo');
	perform teste.confere(privado.sao_amigos(teste.id('soc_ana'), teste.id('soc_eva')), 'soc_ana e soc_eva são amigas');

	perform teste.sou('soc_bia');
	r := public.responder_amizade((select id from public.amizades where solicitante = teste.id('soc_eva') and destinatario = teste.id('soc_bia')), false);
	perform teste.igual(r ->> 'ok', 'true', 'quem recebeu recusa o pedido');
	perform teste.confere(not privado.tem_vinculo(teste.id('soc_bia'), teste.id('soc_eva')), 'recusar apaga o pedido');
	perform teste.sou('soc_eva');
	perform teste.igual(public.pedir_amizade('SocBia') ->> 'ok', 'true', 'depois da recusa dá para pedir de novo');
	perform teste.sou('soc_bia');
	perform teste.igual(public.pedir_amizade('SocEva') ->> 'aceita', 'true', 'pedidos cruzados viram amizade na hora');
	perform teste.igual(public.pedir_amizade('SocEva') ->> 'motivo', 'ja_sao_amigos', 'não pede amizade a quem já é amigo');

	perform teste.sou('soc_eva');
	perform public.pedir_amizade('SocCaio');
	perform public.pedir_amizade('SocDavi');
	perform teste.igual(public.pedir_amizade('soccaio') ->> 'motivo', 'pedido_ja_enviado', 'pedido repetido pelo apelido');
	perform teste.sou('soc_caio');
	perform teste.igual(public.pedir_amizade('SocEva') ->> 'aceita', 'true', 'soc_caio aceita pedindo de volta');
	perform teste.sou('soc_davi');
	perform teste.igual(public.responder_amizade(
		(select id from public.amizades where solicitante = teste.id('soc_eva') and destinatario = teste.id('soc_davi')), true) ->> 'aceita',
		'true', 'soc_davi aceita');

	-- Desfazer
	perform teste.sou('soc_fred');
	perform public.pedir_amizade('SocDavi');
	perform teste.igual(public.remover_amigo(teste.id('soc_davi')) ->> 'ok', 'true', 'cancela o próprio pedido pendente');
	perform teste.igual(public.remover_amigo(teste.id('soc_davi')) ->> 'motivo', 'vinculo_inexistente', 'não remove o que não existe');
	perform teste.sou('soc_davi');
	perform teste.igual(public.remover_amigo(teste.id('soc_eva')) ->> 'ok', 'true', 'desfaz a amizade');
	perform teste.confere(not privado.sao_amigos(teste.id('soc_davi'), teste.id('soc_eva')), 'depois de remover não são mais amigos');
	perform teste.igual(public.visitar(teste.id('soc_eva'), teste.proto()) ->> 'motivo', 'nao_sao_amigos', 'depois de remover não visita mais');
	perform public.pedir_amizade('SocEva');
	perform teste.sou('soc_eva');
	perform teste.igual(public.pedir_amizade('SocDavi') ->> 'aceita', 'true', 'soc_eva e soc_davi voltam a ser amigas');

	-- A lista de amigos
	a := public.amigos();
	perform teste.igual((select string_agg(p ->> 'apelido', ',' order by p ->> 'apelido') from jsonb_array_elements(a -> 'amigos') p),
		'Soc Ana,SocBia,SocCaio,SocDavi', 'amigos() lista os quatro amigos');
	perform teste.confere(not exists (select 1 from jsonb_array_elements(a -> 'amigos') p
		where not (p ? 'nivel' and p ? 'ultima_atividade' and p ? 'id' and p ? 'ajudas_restantes' and p ? 'presente_enviado_hoje')),
		'cada amigo vem com nível, última atividade, ajudas restantes e presente do dia');
	perform teste.igual((select p ->> 'nivel' from jsonb_array_elements(a -> 'amigos') p where p ->> 'apelido' = 'Soc Ana'), '1',
		'o nível do amigo é o da fazenda dele');
	perform teste.igual(jsonb_array_length(a -> 'pedidos_enviados')::text || '/' || jsonb_array_length(a -> 'pedidos_recebidos')::text,
		'0/0', 'sem pedidos pendentes depois de tudo aceito');
end;
$$;

-- Visita
do $$
declare
	v jsonb;
begin
	perform teste.sou('soc_ana');
	perform teste.op('colocar_terra', '{"x": 0, "y": 0}');
	perform teste.op('colocar_terra', '{"x": 4, "y": 0}');
	perform teste.op('colocar_terra', '{"x": 8, "y": 0}');
	perform teste.op('colocar_terra', '{"x": 12, "y": 0}');
	perform teste.op('arar', '{"x": 0, "y": 0}');
	perform teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}');
	perform teste.op('arar', '{"x": 4, "y": 0}');
	perform teste.op('plantar', '{"x": 4, "y": 0, "cultura": "milho"}');

	perform teste.sou('soc_eva');
	v := public.visitar(teste.id('soc_ana'), teste.proto());
	perform teste.igual(v ->> 'ok', 'true', 'amiga visita a fazenda');
	perform teste.igual(v #>> '{fazenda,terrenos}', '["inicial"]', 'a visita traz os terrenos');
	perform teste.igual(v #>> '{fazenda,deposito}', '{"x": 16, "y": 0, "nivel": 1}', 'a visita traz o depósito');
	perform teste.igual(jsonb_array_length(v #> '{fazenda,casas}')::text, '4', 'a visita traz os tiles');
	perform teste.igual(v #>> '{dono,apelido}', 'Soc Ana', 'a visita traz o cartão do dono');
	perform teste.confere(not (v ? 'moedas' or v ? 'sementes' or v ? 'colheita' or v ? 'historico' or v ? 'gemas' or v ? 'operacoes'),
		'a visita não traz moedas, sementes, colheita nem histórico');
	perform teste.confere(not (v -> 'fazenda' ? 'moedas' or v -> 'fazenda' ? 'sementes' or v -> 'fazenda' ? 'colheita'
		or v -> 'fazenda' ? 'historico' or v -> 'fazenda' ? 'gemas' or v -> 'fazenda' ? 'operacoes' or v -> 'fazenda' ? 'estatisticas'),
		'a fazenda visitada não traz moedas, sementes, colheita nem histórico');
	perform teste.igual(v #>> '{ajudas_restantes,hoje}', '20', 'a visita diz quantas ajudas restam hoje');
	perform teste.igual(v #>> '{ajudas_restantes,nesta_fazenda}', '5', 'a visita diz quantas ajudas restam nesta fazenda');

	perform teste.sou('soc_fred');
	perform teste.igual(public.visitar(teste.id('soc_ana'), teste.proto()) ->> 'motivo', 'nao_sao_amigos', 'estranho não visita');
	perform teste.igual(public.visitar(null, teste.proto()) ->> 'motivo', 'nao_sao_amigos', 'visita sem dono é recusada');
end;
$$;

-- Ajuda
do $$
declare
	r jsonb;
	v_antes timestamptz;
	v_depois timestamptz;
	v_restante double precision;
	v_xp_eva int;
	v_xp_ana int;
	v_nome text;
	i int;
begin
	-- As outras três fazendas amigas plantam dois tiles cada.
	foreach v_nome in array array['soc_bia', 'soc_caio', 'soc_davi'] loop
		perform teste.sou(v_nome);
		perform teste.op('colocar_terra', '{"x": 0, "y": 0}');
		perform teste.op('colocar_terra', '{"x": 4, "y": 0}');
		perform teste.op('colocar_terra', '{"x": 8, "y": 0}');
		perform teste.op('arar', '{"x": 0, "y": 0}');
		perform teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}');
		perform teste.op('arar', '{"x": 4, "y": 0}');
		perform teste.op('plantar', '{"x": 4, "y": 0, "cultura": "milho"}');
		perform teste.op('arar', '{"x": 8, "y": 0}');
		perform teste.op('plantar', '{"x": 8, "y": 0, "cultura": "milho"}');
	end loop;

	perform teste.sou('soc_eva');
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_fred'), 'x', 0, 'y', 0)) ->> 'motivo',
		'nao_sao_amigos', 'não ajuda quem não é amigo');
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_eva'), 'x', 0, 'y', 0)) ->> 'motivo',
		'voce_mesmo', 'não ajuda a própria fazenda');
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_ana'), 'x', 8, 'y', 0)) ->> 'motivo',
		'nada_plantado', 'não ajuda tile vazio');
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_ana'), 'x', 20, 'y', 20)) ->> 'motivo',
		'nada_plantado', 'não ajuda casa sem tile');
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', 'nao-e-uuid', 'x', 0, 'y', 0)) ->> 'motivo',
		'dados_invalidos', 'dono que não é id é recusado');

	-- A primeira ajuda
	v_antes := (select plantado_em from public.casas where jogador_id = teste.id('soc_ana') and x = 0 and y = 0);
	v_restante := extract(epoch from v_antes) + 15 - extract(epoch from now());
	v_xp_eva := (teste.fazenda('soc_eva')).xp;
	v_xp_ana := (teste.fazenda('soc_ana')).xp;
	r := teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_ana'), 'x', 0, 'y', 0));
	perform teste.igual(r ->> 'ok', 'true', 'ajuda a planta do amigo');
	v_depois := (select plantado_em from public.casas where jogador_id = teste.id('soc_ana') and x = 0 and y = 0);
	perform teste.confere(abs((r ->> 'segundos_reduzidos')::double precision - v_restante * 0.1) < 0.001,
		'a ajuda tira 10% do tempo que falta');
	perform teste.confere(abs(extract(epoch from v_antes - v_depois)::double precision - (r ->> 'segundos_reduzidos')::double precision) < 0.001,
		'o plantio fica mais antigo pelos segundos reduzidos');
	perform teste.igual((teste.fazenda('soc_eva')).xp::text, (v_xp_eva + 1)::text, 'quem ajuda ganha 1 de XP');
	perform teste.igual((teste.fazenda('soc_ana')).xp::text, v_xp_ana::text, 'o dono não ganha XP pela ajuda');
	perform teste.igual((select ajudas from public.casas where jogador_id = teste.id('soc_ana') and x = 0 and y = 0)::text, '1',
		'a planta conta a ajuda');
	perform teste.igual(r #>> '{restantes,nesta_fazenda}', '4', 'a resposta diz quantas ajudas restam nesta fazenda');

	-- Três por planta
	perform teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_ana'), 'x', 0, 'y', 0));
	perform teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_ana'), 'x', 0, 'y', 0));
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_ana'), 'x', 0, 'y', 0)) ->> 'motivo',
		'planta_ja_ajudada', 'a mesma planta recebe no máximo 3 ajudas');

	-- Cinco por fazenda por dia
	perform teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_ana'), 'x', 4, 'y', 0));
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_ana'), 'x', 4, 'y', 0)) ->> 'ok', 'true',
		'a quinta ajuda na mesma fazenda vale');
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_ana'), 'x', 4, 'y', 0)) ->> 'motivo',
		'limite_da_fazenda', 'a sexta ajuda na mesma fazenda no dia é recusada');

	-- Vinte por dia
	foreach v_nome in array array['soc_bia', 'soc_caio', 'soc_davi'] loop
		for i in 1 .. 5 loop
			r := teste.op('ajudar', jsonb_build_object('dono', teste.id(v_nome), 'x', (i - 1) / 2 * 4, 'y', 0));
			perform teste.igual(r ->> 'ok', 'true', 'ajuda número ' || i || ' em ' || v_nome);
		end loop;
	end loop;
	perform teste.igual((select count(*) from public.ajudas where ajudante = teste.id('soc_eva'))::text, '20', 'soc_eva deu 20 ajudas');
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_davi'), 'x', 8, 'y', 0)) ->> 'motivo',
		'limite_diario', 'a 21ª ajuda do dia é recusada');
	perform teste.igual((select ajudas from public.casas where jogador_id = teste.id('soc_davi') and x = 8 and y = 0)::text, '1',
		'a ajuda recusada não conta na planta');

	-- No dia seguinte os limites voltam.
	update public.ajudas set dia = dia - 1 where ajudante = teste.id('soc_eva');
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_davi'), 'x', 8, 'y', 0)) ->> 'ok', 'true',
		'no dia seguinte volta a ajudar');
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_ana'), 'x', 4, 'y', 0)) ->> 'ok', 'true',
		'no dia seguinte volta a ajudar a mesma fazenda');
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_ana'), 'x', 0, 'y', 0)) ->> 'motivo',
		'planta_ja_ajudada', 'o limite por planta não volta com o dia');

	-- Planta madura não precisa de ajuda; replantar zera as ajudas.
	perform teste.passar_tempo('soc_ana', 15);
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_ana'), 'x', 4, 'y', 0)) ->> 'motivo',
		'ja_madura', 'não ajuda planta madura');
	perform teste.sou('soc_ana');
	perform teste.igual(teste.op('colher', '{"x": 0, "y": 0}') ->> 'ok', 'true', 'o dono colhe a planta ajudada');
	perform teste.op('arar', '{"x": 0, "y": 0}');
	perform teste.igual(teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}') ->> 'ok', 'true', 'o dono replanta');
	perform teste.igual((select ajudas from public.casas where jogador_id = teste.id('soc_ana') and x = 0 and y = 0)::text, '0',
		'replantar zera as ajudas do tile');
	perform teste.sou('soc_eva');
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', teste.id('soc_ana'), 'x', 0, 'y', 0)) ->> 'ok', 'true',
		'a planta nova pode ser ajudada de novo');
end;
$$;

-- Presentes
do $$
declare
	r jsonb;
	v_antes public.fazendas;
	v_presente uuid;
	v_milho int;
begin
	perform teste.sou('soc_eva');
	v_antes := teste.fazenda('soc_eva');
	r := teste.op('enviar_presente', jsonb_build_object('amigo', teste.id('soc_ana'), 'cultura', 'milho'));
	perform teste.igual(r ->> 'ok', 'true', 'envia presente para um amigo');
	perform teste.igual(r ->> 'quantidade', '2', 'o presente leva 2 sementes');
	v_presente := (r ->> 'presente')::uuid;
	perform teste.igual((teste.fazenda('soc_eva')).moedas::text || '/' || (teste.fazenda('soc_eva')).sementes::text,
		v_antes.moedas::text || '/' || v_antes.sementes::text, 'enviar presente não custa nada para quem envia');
	perform teste.igual(teste.op('enviar_presente', jsonb_build_object('amigo', teste.id('soc_ana'), 'cultura', 'alface')) ->> 'motivo',
		'presente_ja_enviado', 'um presente por amigo por dia');
	perform teste.igual(teste.op('enviar_presente', jsonb_build_object('amigo', teste.id('soc_bia'), 'cultura', 'alface')) ->> 'ok',
		'true', 'outro amigo no mesmo dia pode receber');
	perform teste.igual(teste.op('enviar_presente', jsonb_build_object('amigo', teste.id('soc_caio'), 'cultura', 'morango')) ->> 'motivo',
		'nivel_baixo', 'não presenteia semente acima do próprio nível');
	perform teste.igual(teste.op('enviar_presente', jsonb_build_object('amigo', teste.id('soc_caio'), 'cultura', 'jabuticaba')) ->> 'motivo',
		'cultura_desconhecida', 'não presenteia cultura que não existe');
	perform teste.igual(teste.op('enviar_presente', jsonb_build_object('amigo', teste.id('soc_fred'), 'cultura', 'milho')) ->> 'motivo',
		'nao_sao_amigos', 'não presenteia quem não é amigo');
	perform teste.igual(teste.op('enviar_presente', jsonb_build_object('amigo', teste.id('soc_eva'), 'cultura', 'milho')) ->> 'motivo',
		'voce_mesmo', 'não presenteia a si mesmo');

	-- Receber
	perform teste.sou('soc_bia');
	perform teste.igual(teste.op('receber_presente', jsonb_build_object('presente', v_presente)) ->> 'motivo',
		'presente_desconhecido', 'não recebe o presente de outra pessoa');
	perform teste.sou('soc_ana');
	v_milho := privado.quanto((teste.fazenda('soc_ana')).sementes, 'milho');
	r := teste.op('receber_presente', jsonb_build_object('presente', v_presente));
	perform teste.igual(r ->> 'ok', 'true', 'recebe o presente');
	perform teste.igual((teste.fazenda('soc_ana')).sementes ->> 'milho', (v_milho + 2)::text, 'o presente põe 2 sementes na fazenda');
	perform teste.igual(teste.op('receber_presente', jsonb_build_object('presente', v_presente)) ->> 'motivo',
		'presente_ja_recebido', 'o mesmo presente com outro id de operação não vale de novo');
	perform teste.igual((teste.fazenda('soc_ana')).sementes ->> 'milho', (v_milho + 2)::text, 'o presente entra uma vez só');
	perform teste.igual(teste.op('receber_presente', jsonb_build_object('presente', gen_random_uuid())) ->> 'motivo',
		'presente_desconhecido', 'presente que não existe');

	-- Caixa cheia: 20 presentes pendentes para soc_caio.
	insert into public.presentes (remetente, destinatario, cultura, quantidade, dia)
	select teste.id('soc_bia'), teste.id('soc_caio'), 'milho', 2, privado.dia_de_hoje() - n
	from generate_series(1, 20) n;
	perform teste.sou('soc_eva');
	perform teste.igual(teste.op('enviar_presente', jsonb_build_object('amigo', teste.id('soc_caio'), 'cultura', 'milho')) ->> 'motivo',
		'caixa_cheia', 'com 20 presentes na caixa o próximo é recusado');
	perform teste.sou('soc_caio');
	perform teste.op('receber_presente', jsonb_build_object('presente',
		(select id from public.presentes where destinatario = teste.id('soc_caio') and recebido_em is null limit 1)));
	perform teste.sou('soc_eva');
	perform teste.igual(teste.op('enviar_presente', jsonb_build_object('amigo', teste.id('soc_caio'), 'cultura', 'milho')) ->> 'ok',
		'true', 'com espaço na caixa o presente vai');
end;
$$;

-- Novidades
do $$
declare
	n jsonb;
	r jsonb;
begin
	perform teste.sou('soc_fred');
	perform public.pedir_amizade('Soc Ana');

	perform teste.sou('soc_bia');
	n := public.novidades();
	perform teste.igual((select string_agg(p #>> '{de,apelido}', ',') from jsonb_array_elements(n -> 'presentes') p), 'SocEva',
		'novidades lista o presente pendente com o apelido de quem mandou');
	perform teste.igual(n #>> '{presentes,0,cultura}', 'alface', 'o presente pendente diz a cultura');
	perform teste.igual(jsonb_array_length(n -> 'ajudas')::text, '5', 'novidades lista as ajudas recebidas');
	perform teste.confere(not exists (select 1 from jsonb_array_elements(n -> 'ajudas') a where a #>> '{de,apelido}' <> 'SocEva'),
		'cada ajuda traz o apelido de quem ajudou');
	r := teste.op('receber_presente', jsonb_build_object('presente', (n #>> '{presentes,0,id}')));
	perform teste.igual(r ->> 'ok', 'true', 'recebe o presente das novidades');
	perform teste.igual(jsonb_array_length(public.novidades() -> 'presentes')::text, '0', 'o presente recebido sai das novidades');

	perform teste.sou('soc_ana');
	n := public.novidades();
	perform teste.igual(n ->> 'pedidos_de_amizade', '1', 'novidades conta os pedidos de amizade');
	perform teste.igual(jsonb_array_length(n -> 'ajudas')::text, '7', 'novidades lista todas as ajudas ainda não vistas');
	perform teste.igual(jsonb_array_length(n -> 'presentes')::text, '0', 'o presente já recebido não aparece');
	r := public.marcar_ajudas_vistas();
	perform teste.igual(r ->> 'quantas', '7', 'marca as ajudas como vistas');
	perform teste.igual(jsonb_array_length(public.novidades() -> 'ajudas')::text, '0', 'as ajudas vistas saem das novidades');
	perform teste.igual(public.marcar_ajudas_vistas() ->> 'quantas', '0', 'marcar de novo não muda nada');
	perform teste.sou('soc_bia');
	perform teste.igual(jsonb_array_length(public.novidades() -> 'ajudas')::text, '5', 'marcar as ajudas vistas não mexe nas de outro dono');
end;
$$;
