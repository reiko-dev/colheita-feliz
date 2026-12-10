-- Toda operação vale uma vez só por id, a recusa não gasta o id e o relógio é
-- sempre o do servidor.

-- Cada tipo de operação, duas vezes com o mesmo id.
do $$
declare
	r jsonb;
	v_antes text;
	v_presente text;
begin
	perform teste.novo_jogador('idem_ana');
	perform teste.novo_jogador('idem_bia');
	perform teste.sou('idem_bia');
	perform public.entrar(teste.proto());
	perform teste.sou('idem_ana');
	perform public.entrar(teste.proto());

	perform teste.duas_vezes('idem-terra', 'colocar_terra', '{"x": 0, "y": 0}', 'colocar_terra');
	perform teste.igual((teste.fazenda('idem_ana')).tiles_colocados::text, '1', 'colocar_terra repetida conta o tile uma vez só');
	-- Mesmo id com outros dados: continua sendo a mesma operação.
	v_antes := teste.foto();
	r := public.aplicar_operacao('idem-terra', 'colocar_terra', '{"x": 12, "y": 12}', teste.proto());
	perform teste.igual(r ->> 'repetida', 'true', 'id repetido com dados diferentes volta como repetida');
	perform teste.igual(teste.foto(), v_antes, 'id repetido com dados diferentes não muda nada');

	perform teste.duas_vezes('idem-semente', 'comprar_semente', '{"cultura": "milho", "quantidade": 1}', 'comprar_semente');
	perform teste.igual((teste.fazenda('idem_ana')).moedas::text, '35', 'comprar_semente repetida cobra uma vez só');
	perform teste.igual((teste.fazenda('idem_ana')).sementes ->> 'milho', '5', 'comprar_semente repetida entrega uma vez só');

	perform teste.duas_vezes('idem-plantar', 'plantar', '{"x": 0, "y": 0, "cultura": "milho"}', 'plantar');
	perform teste.igual((teste.fazenda('idem_ana')).sementes ->> 'milho', '4', 'plantar repetido gasta uma semente só');

	perform teste.passar_tempo('idem_ana', 15);
	perform teste.duas_vezes('idem-colher', 'colher', '{"x": 0, "y": 0}', 'colher');
	perform teste.igual((teste.fazenda('idem_ana')).colheita ->> 'milho', '9', 'colher repetido guarda a colheita uma vez só');
	perform teste.igual((teste.fazenda('idem_ana')).xp::text, '2', 'colher repetido dá o XP uma vez só');

	perform teste.duas_vezes('idem-vender', 'vender', '{"cultura": "milho", "quantidade": 2}', 'vender');
	perform teste.igual((teste.fazenda('idem_ana')).moedas::text, '37', 'vender repetido paga uma vez só');

	perform teste.duas_vezes('idem-vender-tudo', 'vender_tudo', '{}', 'vender_tudo');
	perform teste.igual((teste.fazenda('idem_ana')).moedas::text, '44', 'vender_tudo repetido paga uma vez só');

	update public.fazendas set nivel = 2, moedas = 1000 where jogador_id = teste.id('idem_ana');
	perform teste.duas_vezes('idem-terreno', 'comprar_terreno', '{"terreno": "leste"}', 'comprar_terreno');
	perform teste.igual((teste.fazenda('idem_ana')).moedas::text, '789', 'comprar_terreno repetido cobra uma vez só');

	perform teste.duas_vezes('idem-deposito', 'melhorar_deposito', '{}', 'melhorar_deposito');
	perform teste.igual((teste.fazenda('idem_ana')).deposito_nivel::text || '/' || (teste.fazenda('idem_ana')).moedas::text,
		'2/669', 'melhorar_deposito repetido sobe um nível e cobra uma vez só');

	perform teste.duas_vezes('idem-mover', 'mover_tile', '{"x": 0, "y": 0, "para_x": 4, "para_y": 4}', 'mover_tile');
	perform teste.confere(exists (select 1 from public.casas where jogador_id = teste.id('idem_ana') and x = 4 and y = 4),
		'mover_tile repetido deixa o tile no destino');

	perform teste.duas_vezes('idem-remover', 'remover_tile', '{"x": 4, "y": 4}', 'remover_tile');
	perform teste.igual((select count(*) from public.casas where jogador_id = teste.id('idem_ana'))::text, '0',
		'remover_tile repetido não falha nem recria nada');

	perform teste.duas_vezes('idem-mover-deposito', 'mover_deposito', '{"x": 0, "y": 16}', 'mover_deposito');
	perform teste.igual((teste.fazenda('idem_ana')).deposito_x::text || ',' || (teste.fazenda('idem_ana')).deposito_y::text,
		'0,16', 'mover_deposito repetido deixa o depósito no destino');

	-- As operações sociais, entre dois amigos.
	perform public.pedir_amizade((select codigo_de_amigo from public.jogadores where id = teste.id('idem_bia')));
	perform teste.sou('idem_bia');
	perform public.responder_amizade(
		(select id from public.amizades where solicitante = teste.id('idem_ana') and destinatario = teste.id('idem_bia')), true);
	perform teste.op('colocar_terra', '{"x": 0, "y": 0}');
	perform teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}');

	perform teste.sou('idem_ana');
	perform teste.duas_vezes('idem-ajudar', 'ajudar',
		jsonb_build_object('dono', teste.id('idem_bia'), 'x', 0, 'y', 0), 'ajudar');
	perform teste.igual((select ajudas from public.casas where jogador_id = teste.id('idem_bia') and x = 0 and y = 0)::text, '1',
		'ajudar repetido conta uma ajuda só na planta');
	perform teste.igual((select count(*) from public.ajudas where ajudante = teste.id('idem_ana'))::text, '1',
		'ajudar repetido grava uma ajuda só');

	r := teste.duas_vezes('idem-presente', 'enviar_presente',
		jsonb_build_object('amigo', teste.id('idem_bia'), 'cultura', 'milho'), 'enviar_presente');
	v_presente := r ->> 'presente';
	perform teste.igual((select count(*) from public.presentes where remetente = teste.id('idem_ana'))::text, '1',
		'enviar_presente repetido manda um presente só');

	perform teste.sou('idem_bia');
	perform teste.duas_vezes('idem-receber', 'receber_presente', jsonb_build_object('presente', v_presente), 'receber_presente');
	perform teste.igual((teste.fazenda('idem_bia')).sementes ->> 'milho', '5', 'receber_presente repetido entrega as sementes uma vez só');
end;
$$;

-- Recusa não gasta o id; ids inválidos; operação antes de entrar.
do $$
declare
	r jsonb;
begin
	perform teste.sou('idem_ana');
	r := public.aplicar_operacao('idem-depois', 'plantar', '{"x": 8, "y": 8, "cultura": "milho"}', teste.proto());
	perform teste.igual(r ->> 'motivo', 'sem_terra', 'a operação é recusada enquanto o estado não deixa');
	perform teste.confere(not exists (select 1 from public.operacoes where jogador_id = teste.id('idem_ana') and id_op = 'idem-depois'),
		'a recusa não entra no livro de operações');
	perform teste.op('colocar_terra', '{"x": 8, "y": 8}');
	r := public.aplicar_operacao('idem-depois', 'plantar', '{"x": 8, "y": 8, "cultura": "milho"}', teste.proto());
	perform teste.igual(r ->> 'ok', 'true', 'o mesmo id vale depois que o estado deixa');
	perform teste.confere(r ->> 'repetida' is null, 'o id recusado antes não volta como repetida');
	r := public.aplicar_operacao('idem-depois', 'plantar', '{"x": 8, "y": 8, "cultura": "milho"}', teste.proto());
	perform teste.igual(r ->> 'repetida', 'true', 'depois de aplicado o id fica gasto');

	perform teste.igual(public.aplicar_operacao('', 'colocar_terra', '{"x": 12, "y": 12}', teste.proto()) ->> 'motivo', 'id_invalido', 'id vazio é recusado');
	perform teste.igual(public.aplicar_operacao(repeat('x', 65), 'colocar_terra', '{"x": 12, "y": 12}', teste.proto()) ->> 'motivo', 'id_invalido',
		'id com 65 caracteres é recusado');
	perform teste.igual(public.aplicar_operacao(null, 'colocar_terra', '{"x": 12, "y": 12}', teste.proto()) ->> 'motivo', 'id_invalido', 'id nulo é recusado');
	perform teste.igual(public.aplicar_operacao(repeat('x', 64), 'colocar_terra', '{"x": 20, "y": 12}', teste.proto()) ->> 'ok', 'true',
		'id com 64 caracteres vale');

	perform teste.novo_jogador('idem_caio');
	perform teste.sou('idem_caio');
	perform teste.igual(teste.op('colocar_terra', '{"x": 0, "y": 0}') ->> 'motivo', 'sem_fazenda', 'operação antes de entrar() é recusada');
	perform teste.confere(not exists (select 1 from public.fazendas where jogador_id = teste.id('idem_caio')),
		'operação antes de entrar() não cria fazenda');
end;
$$;

-- Lote de operações (fila juntada sem rede).
do $$
declare
	r jsonb;
	v_tiles int;
	v_ops int;
begin
	perform teste.sou('idem_ana');
	v_tiles := (teste.fazenda('idem_ana')).tiles_colocados;
	v_ops := (select count(*) from public.operacoes where jogador_id = teste.id('idem_ana'));
	r := public.aplicar_operacoes(jsonb_build_array(
		jsonb_build_object('id', 'lote-1', 'tipo', 'colocar_terra', 'dados', jsonb_build_object('x', 12, 'y', 12)),
		jsonb_build_object('id', 'lote-1', 'tipo', 'colocar_terra', 'dados', jsonb_build_object('x', 12, 'y', 12)),
		jsonb_build_object('id', 'lote-2', 'tipo', 'colocar_terra', 'dados', jsonb_build_object('x', 12, 'y', 12)),
		jsonb_build_object('id', 'lote-3', 'tipo', 'plantar', 'dados', jsonb_build_object('x', 12, 'y', 12, 'cultura', 'milho'))
	), teste.proto());
	perform teste.igual(r ->> 'ok', 'true', 'o lote é aceito');
	perform teste.igual(jsonb_array_length(r -> 'resultados')::text, '4', 'o lote devolve um resultado por operação');
	perform teste.igual((select string_agg(x ->> 'id', ',' order by o) from jsonb_array_elements(r -> 'resultados') with ordinality as t(x, o)),
		'lote-1,lote-1,lote-2,lote-3', 'cada resultado do lote traz o id, na ordem');
	perform teste.igual(r #>> '{resultados,0,ok}', 'true', 'a primeira operação do lote é aplicada');
	perform teste.igual(r #>> '{resultados,1,repetida}', 'true', 'o id repetido dentro do lote vale uma vez só');
	perform teste.igual(r #>> '{resultados,2,motivo}', 'casa_ocupada', 'a operação recusada no lote diz o motivo');
	perform teste.igual(r #>> '{resultados,3,ok}', 'true', 'a operação depois de uma recusa ainda é aplicada');
	perform teste.igual((teste.fazenda('idem_ana')).tiles_colocados::text, (v_tiles + 1)::text, 'o lote colocou um tile só');
	perform teste.igual((select count(*) from public.operacoes where jogador_id = teste.id('idem_ana'))::text, (v_ops + 2)::text,
		'o lote grava só as operações aplicadas');
	perform teste.confere(exists (select 1 from public.casas where jogador_id = teste.id('idem_ana') and x = 12 and y = 12 and cultura = 'milho'),
		'a recusa no meio do lote não desfaz as outras');
	perform teste.igual(r #>> '{estado,fazenda,tiles_colocados}', (v_tiles + 1)::text, 'o lote devolve o estado no fim');

	perform teste.igual(public.aplicar_operacoes(
		(select jsonb_agg(jsonb_build_object('id', 'grande-' || n, 'tipo', 'colocar_terra', 'dados', '{}'::jsonb)) from generate_series(1, 101) n)
	, teste.proto()) ->> 'motivo', 'lote_grande', 'lote com mais de 100 operações é recusado');
	perform teste.confere(not exists (select 1 from public.operacoes where id_op like 'grande-%'), 'o lote grande não aplica nada');
	perform teste.igual(public.aplicar_operacoes('{"id": "x"}', teste.proto()) ->> 'motivo', 'dados_invalidos', 'lote que não é lista é recusado');
	perform teste.igual(public.aplicar_operacoes(null, teste.proto()) ->> 'motivo', 'dados_invalidos', 'lote nulo é recusado');
end;
$$;

-- O relógio é o do servidor: instantes mandados pelo cliente não valem.
do $$
declare
	r jsonb;
begin
	perform teste.novo_jogador('idem_davi');
	perform teste.sou('idem_davi');
	perform public.entrar(teste.proto());
	perform teste.op('colocar_terra', '{"x": 0, "y": 0}');
	r := teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho", "plantado_em": 0, "agora": 0, "em": 0}');
	perform teste.igual(r ->> 'ok', 'true', 'planta mesmo com instantes do cliente nos dados');
	perform teste.igual((r ->> 'plantado_em')::numeric::text, extract(epoch from now())::text, 'o plantio fica no instante do servidor');
	perform teste.igual((select plantado_em from public.casas where jogador_id = teste.id('idem_davi') and x = 0 and y = 0)::text,
		now()::text, 'o plantio gravado é o do servidor');
	r := teste.op('colher', '{"x": 0, "y": 0, "agora": 9999999999, "em": 9999999999}');
	perform teste.igual(r ->> 'motivo', 'ainda_crescendo', '"agora" do cliente não faz a planta amadurecer');
	r := teste.op('colher', '{"x": 0, "y": 0, "plantado_em": 0}');
	perform teste.igual(r ->> 'motivo', 'ainda_crescendo', '"plantado_em" do cliente na colheita é ignorado');
	perform teste.passar_tempo('idem_davi', 15);
	perform teste.igual(teste.op('colher', '{"x": 0, "y": 0}') ->> 'ok', 'true', 'só o tempo do servidor faz a planta amadurecer');
end;
$$;

-- Sem sessão não há jogo.
do $$
declare
	v_erro text;
begin
	perform teste.sou('');
	v_erro := null;
	begin
		perform public.entrar(teste.proto());
	exception when others then
		v_erro := sqlerrm;
	end;
	perform teste.igual(v_erro, 'sem_sessao', 'entrar() sem sessão dá erro');
	v_erro := null;
	begin
		perform public.aplicar_operacao('sem-sessao', 'colocar_terra', '{"x": 0, "y": 0}', teste.proto());
	exception when others then
		v_erro := sqlerrm;
	end;
	perform teste.igual(v_erro, 'sem_sessao', 'aplicar_operacao() sem sessão dá erro');
	v_erro := null;
	begin
		perform public.aplicar_operacoes('[]', teste.proto());
	exception when others then
		v_erro := sqlerrm;
	end;
	perform teste.igual(v_erro, 'sem_sessao', 'aplicar_operacoes() sem sessão dá erro');
	perform teste.confere(not exists (select 1 from public.operacoes where id_op = 'sem-sessao'), 'nada é gravado sem sessão');
end;
$$;

-- Recompensa concedida pelo servidor.
do $$
declare
	r jsonb;
	v_antes text;
	f public.fazendas;
	e jsonb;
begin
	update public.fazendas set xp = 0, nivel = 1, moedas = 100, gemas = 0, sementes = '{"milho": 1}'
	where jogador_id = teste.id('idem_davi');
	r := public.conceder_recompensa(teste.id('idem_davi'), 'premio-1', 'anuncio',
		'{"moedas": 10, "gemas": 2, "xp": 5, "sementes": {"alface": 3, "milho": 2}}');
	perform teste.igual(r ->> 'ok', 'true', 'a recompensa é concedida');
	f := teste.fazenda('idem_davi');
	perform teste.igual(f.moedas::text, '110', 'a recompensa entrega as moedas');
	perform teste.igual(f.gemas::text, '2', 'a recompensa entrega as Gemas');
	perform teste.igual(f.xp::text, '5', 'a recompensa entrega o XP');
	perform teste.igual(f.sementes::text, '{"milho": 3, "alface": 3}', 'a recompensa entrega as sementes');

	v_antes := teste.foto();
	r := public.conceder_recompensa(teste.id('idem_davi'), 'premio-1', 'anuncio',
		'{"moedas": 10, "gemas": 2, "xp": 5, "sementes": {"alface": 3, "milho": 2}}');
	perform teste.igual(r ->> 'repetida', 'true', 'a mesma recompensa de novo volta como repetida');
	perform teste.igual(teste.foto(), v_antes, 'a recompensa repetida não entrega nada de novo');

	perform teste.igual(public.conceder_recompensa(teste.id('idem_davi'), 'premio-2', 'anuncio', '{"moedas": -10}') ->> 'motivo',
		'dados_invalidos', 'recompensa com moedas negativas é recusada');
	perform teste.igual(public.conceder_recompensa(teste.id('idem_davi'), 'premio-3', 'anuncio', '{"gemas": -1}') ->> 'motivo',
		'dados_invalidos', 'recompensa com Gemas negativas é recusada');
	perform teste.igual(public.conceder_recompensa(teste.id('idem_davi'), 'premio-4', 'anuncio', '{"xp": -1}') ->> 'motivo',
		'dados_invalidos', 'recompensa com XP negativo é recusada');
	perform teste.igual(public.conceder_recompensa(teste.id('idem_davi'), 'premio-5', 'anuncio', '{"sementes": {"milho": -2}}') ->> 'motivo',
		'dados_invalidos', 'recompensa com sementes negativas é recusada');
	perform teste.igual(public.conceder_recompensa(teste.id('idem_davi'), 'premio-6', 'anuncio', '{"sementes": {"jabuticaba": 2}}') ->> 'motivo',
		'dados_invalidos', 'recompensa com cultura desconhecida é recusada');
	perform teste.igual(public.conceder_recompensa(teste.id('idem_davi'), 'premio-7', 'anuncio', '[1, 2]') ->> 'motivo',
		'dados_invalidos', 'recompensa que não é objeto é recusada');
	perform teste.igual(public.conceder_recompensa(teste.id('idem_davi'), '', 'anuncio', '{"moedas": 1}') ->> 'motivo',
		'id_invalido', 'recompensa com id vazio é recusada');
	perform teste.igual(public.conceder_recompensa(teste.id('idem_caio'), 'premio-8', 'anuncio', '{"moedas": 1}') ->> 'motivo',
		'sem_fazenda', 'recompensa para quem não tem fazenda é recusada');
	f := teste.fazenda('idem_davi');
	perform teste.igual(f.moedas::text || '/' || f.gemas::text || '/' || f.xp::text, '110/2/5', 'as recompensas recusadas não entregam nada');

	perform teste.sou('idem_davi');
	e := public.estado_da_fazenda(teste.proto());
	perform teste.confere(exists (
		select 1 from jsonb_array_elements(e #> '{fazenda,historico}') h
		where h ->> 'id' = 'premio-1' and h ->> 'tipo' = 'recompensa' and h ->> 'origem' = 'anuncio'),
		'a recompensa aparece no histórico com tipo recompensa');
	perform teste.igual(public.aplicar_operacao('premio-1', 'colocar_terra', '{"x": 4, "y": 4}', teste.proto()) ->> 'repetida', 'true',
		'o id da recompensa fica gasto também para as operações do jogador');
end;
$$;
