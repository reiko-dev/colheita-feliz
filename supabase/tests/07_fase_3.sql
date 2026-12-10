-- Fase 3: Gemas com histórico, roleta de anúncio, pagamentos e direitos,
-- assinaturas com bônus, rankings e Seasons.

-- A Season dos testes começa agora, qualquer que seja o dia do calendário.
do $$
begin
	delete from public.seasons;
	delete from public.placares where metrica = 'season' or periodo like 'season:%';
	perform teste.config('season', '{ancora}', to_jsonb(extract(epoch from now() - interval '2 days')::bigint));
end;
$$;

-- Roleta de anúncio recompensado
do $$
declare
	r jsonb;
	r2 jsonb;
	a uuid;
	f public.fazendas;
	g public.fazendas;
	v_foto text;
	i int;
begin
	perform teste.novo_jogador('f3_ana');
	perform teste.novo_jogador('f3_bia');
	perform teste.sou('f3_bia');
	perform public.entrar(teste.proto());
	perform teste.sou('f3_ana');
	perform public.entrar(teste.proto());

	-- Este bloco confere o limite do dia e o intervalo: 5 giros, sem limite por
	-- hora e sem giro grátis. Os dois últimos têm o bloco deles no fim do arquivo.
	perform teste.config('monetizacao', '{anuncios,roleta,por_dia}', '5');
	perform teste.config('monetizacao', '{anuncios,roleta,por_hora}', '0');
	perform teste.config('monetizacao', '{anuncios,roleta,gratis_por_dia}', '0');
	perform teste.config('monetizacao', '{anuncios,roleta,intervalo_s}', '60');

	r := public.roleta();
	perform teste.igual(r ->> 'restantes', '5', 'a roleta começa com 5 giros no dia');
	perform teste.igual(jsonb_array_length(r -> 'premios')::text, '8', 'a roleta mostra os 8 prêmios');
	perform teste.igual(r ->> 'proximo_em', '0', 'o primeiro giro está liberado');
	perform teste.igual((select sum((p ->> 'chance_pct')::numeric)::text from jsonb_array_elements(r -> 'premios') p), '100.0', 'as chances mostradas ao jogador somam 100%');
	perform teste.igual(r #>> '{premios,0,chance_pct}',
		round(100.0 * privado.numero(privado.mon('{anuncios,roleta,premios,0}'), '{peso}', 0)
			/ (select sum((p ->> 'peso')::numeric) from jsonb_array_elements(privado.mon('{anuncios,roleta,premios}')) as t(p)), 1)::text,
		'e a do primeiro prêmio é a de data/');
	perform teste.igual(public.pedir_anuncio('bau') ->> 'motivo', 'ponto_desconhecido', 'ponto de oferta que não existe é recusado');

	r := public.pedir_anuncio('roleta');
	perform teste.igual(r ->> 'ok', 'true', 'pedir um anúncio dá certo');
	a := (r ->> 'anuncio')::uuid;
	perform teste.igual(public.receber_premio(a) ->> 'motivo', 'anuncio_nao_confirmado', 'sem confirmação não há prêmio');
	perform teste.igual((teste.fazenda('f3_ana')).gemas::text, '0', 'e nada entra na fazenda');
	perform teste.igual(public.concluir_anuncio(a) ->> 'motivo', 'cedo_demais', 'confirmar antes do tempo mínimo assistido é recusado');
	perform teste.sou('f3_bia');
	perform teste.igual(public.concluir_anuncio(a) ->> 'motivo', 'anuncio_desconhecido', 'outro jogador não confirma o meu anúncio');
	perform teste.igual(public.receber_premio(a) ->> 'motivo', 'anuncio_desconhecido', 'nem recebe o meu prêmio');
	perform teste.sou('f3_ana');

	perform teste.envelhecer_anuncios('f3_ana');
	perform teste.config('monetizacao', '{anuncios,aceita_confirmacao_do_cliente}', 'false');
	perform teste.igual(public.concluir_anuncio(a) ->> 'motivo', 'confirmacao_do_cliente_desligada', 'com a confirmação do cliente desligada, só o provedor confirma');
	perform teste.config('monetizacao', '{anuncios,aceita_confirmacao_do_cliente}', 'true');
	perform teste.igual(public.concluir_anuncio(a) ->> 'ok', 'true', 'depois do tempo mínimo, a confirmação vale');
	perform teste.igual(public.concluir_anuncio(a) ->> 'repetida', 'true', 'confirmar de novo não muda nada');
	perform teste.igual(public.roleta() ->> 'pendente', a::text, 'o giro confirmado e não entregue aparece como pendente');

	f := teste.fazenda('f3_ana');
	r := public.receber_premio(a);
	g := teste.fazenda('f3_ana');
	perform teste.igual(r ->> 'ok', 'true', 'o prêmio sai depois da confirmação');
	perform teste.confere((r #>> '{premio,indice}')::int between 0 and 7, 'o prêmio é um dos 8 da roleta');
	perform teste.igual((g.moedas - f.moedas)::text, r #>> '{premio,itens,moedas}', 'as moedas do prêmio entram');
	perform teste.igual((g.gemas - f.gemas)::text, r #>> '{premio,itens,gemas}', 'as Gemas do prêmio entram');
	perform teste.igual(r ->> 'restantes', '4', 'sobram 4 giros');
	perform teste.confere(exists (select 1 from public.operacoes where jogador_id = teste.id('f3_ana') and id_op = 'anuncio:' || a and tipo = 'recompensa'),
		'o prêmio entra no livro de operações');
	v_foto := teste.foto();
	r2 := public.receber_premio(a);
	perform teste.igual(r2 ->> 'repetida', 'true', 'pedir o prêmio de novo volta como repetida');
	perform teste.igual((r2 -> 'premio')::text, (r -> 'premio')::text, 'com o mesmo prêmio');
	perform teste.igual(teste.foto(), v_foto, 'e sem entregar outra vez');

	r := public.pedir_anuncio('roleta');
	perform teste.igual(r ->> 'motivo', 'cedo_demais', 'o giro seguinte espera o intervalo');
	perform teste.confere((r ->> 'falta')::numeric between 1 and 60, 'e diz quanto falta');

	for i in 1 .. 4 loop
		perform teste.envelhecer_anuncios('f3_ana');
		a := (public.pedir_anuncio('roleta') ->> 'anuncio')::uuid;
		perform teste.envelhecer_anuncios('f3_ana');
		perform public.concluir_anuncio(a);
		perform teste.igual(public.receber_premio(a) ->> 'ok', 'true', 'giro ' || (i + 1) || ' do dia');
	end loop;
	perform teste.envelhecer_anuncios('f3_ana');
	perform teste.igual(public.roleta() ->> 'restantes', '0', 'acabaram os giros do dia');
	perform teste.igual(public.pedir_anuncio('roleta') ->> 'motivo', 'limite_diario', 'o sexto giro do dia é recusado');
	perform teste.igual((select count(*) from public.anuncios where jogador_id = teste.id('f3_ana') and entregue_em is not null)::text, '5', 'cinco prêmios entregues');
	perform teste.igual((select coalesce(sum(quantidade), 0) from public.gemas_movimentos where jogador_id = teste.id('f3_ana'))::text,
		(teste.fazenda('f3_ana')).gemas::text, 'o histórico de Gemas soma o saldo');
	perform teste.confere(not exists (select 1 from public.gemas_movimentos where jogador_id = teste.id('f3_ana') and origem <> 'anuncio'),
		'e toda Gema até aqui veio de anúncio');

	-- No dia seguinte o limite volta. Confirmação que vem do provedor.
	update public.anuncios set dia = dia - 1 where jogador_id = teste.id('f3_ana');
	a := (public.pedir_anuncio('roleta') ->> 'anuncio')::uuid;
	perform teste.confere(a is not null, 'no dia seguinte há giro de novo');
	perform teste.envelhecer_anuncios('f3_ana');
	perform teste.igual(public.confirmar_anuncio(a, teste.id('f3_bia'), 'admob', 'tx-1') ->> 'motivo', 'anuncio_desconhecido', 'o provedor não confirma para o jogador errado');
	perform teste.igual(public.confirmar_anuncio(a, teste.id('f3_ana'), 'admob', '') ->> 'motivo', 'dados_invalidos', 'confirmação do provedor sem transação é recusada');
	perform teste.igual(public.confirmar_anuncio(a, teste.id('f3_ana'), 'admob', 'tx-1') ->> 'ok', 'true', 'o provedor confirma o anúncio');
	perform teste.igual(public.confirmar_anuncio(a, teste.id('f3_ana'), 'admob', 'tx-1') ->> 'repetida', 'true', 'o aviso repetido do provedor não muda nada');
	perform teste.igual(public.receber_premio(a) ->> 'ok', 'true', 'e o prêmio sai');
	perform teste.envelhecer_anuncios('f3_ana');
	a := (public.pedir_anuncio('roleta') ->> 'anuncio')::uuid;
	perform teste.envelhecer_anuncios('f3_ana');
	perform teste.igual(public.confirmar_anuncio(a, teste.id('f3_ana'), 'admob', 'tx-1') ->> 'motivo', 'transacao_repetida', 'a mesma confirmação do provedor não vale para outro pedido');
	perform teste.igual(public.receber_premio(a) ->> 'motivo', 'anuncio_nao_confirmado', 'e o pedido continua sem prêmio');

	-- Pedido velho demais.
	update public.anuncios set pedido_em = now() - interval '2 hours' where id = a;
	perform teste.igual(public.concluir_anuncio(a) ->> 'motivo', 'anuncio_vencido', 'pedido vencido não é confirmado');
	perform teste.igual(public.pedir_anuncio('roleta') ->> 'ok', 'true', 'um pedido novo toma o lugar do que não foi confirmado');
	perform teste.igual((select count(*) from public.anuncios where jogador_id = teste.id('f3_ana') and confirmado_em is null)::text, '1', 'fica um pedido aberto só');

	perform teste.sou('');
	begin
		perform public.roleta();
		perform teste.confere(false, 'sem sessão a roleta não responde (a chamada passou)');
	exception when others then
		perform teste.confere(true, 'sem sessão a roleta não responde');
	end;
end;
$$;

-- Gema ao vender: chance configurável, valor mínimo e teto por dia
do $$
declare
	r jsonb;
	i int;
	v_achadas int := 0;
begin
	perform teste.novo_jogador('f3_gil');
	perform teste.sou('f3_gil');
	perform public.entrar(teste.proto());
	update public.fazendas set colheita = '{"milho": 1000}'::jsonb, deposito_nivel = 10 where jogador_id = teste.id('f3_gil');
	perform teste.config('monetizacao', '{gemas,ao_vender,chance_pct}', '100');
	r := teste.op('vender', '{"cultura": "milho", "quantidade": 10}');
	perform teste.confere(not r ? 'gemas_achadas', 'venda abaixo do valor mínimo não sorteia Gema');
	r := teste.duas_vezes('f3-venda-com-gema', 'vender', '{"cultura": "milho", "quantidade": 60}', 'venda que achou Gema');
	perform teste.igual(r ->> 'gemas_achadas', '1', 'com a chance em 100%, a venda acha 1 Gema');
	for i in 1 .. 4 loop
		v_achadas := v_achadas + coalesce((teste.op('vender', '{"cultura": "milho", "quantidade": 60}') ->> 'gemas_achadas')::int, 0);
	end loop;
	perform teste.igual(v_achadas::text, '2', 'o teto de 3 Gemas por dia vale');
	perform teste.igual((teste.fazenda('f3_gil')).gemas::text, '3', 'três Gemas no saldo');
	perform teste.igual((select count(*) from public.gemas_movimentos where jogador_id = teste.id('f3_gil') and origem = 'venda')::text, '3', 'e três linhas de venda no histórico de Gemas');
	perform teste.config('monetizacao', '{gemas,ao_vender,chance_pct}', '0');
	perform teste.igual(jsonb_array_length(public.gemas() -> 'movimentos')::text, '3', 'o jogador lê o próprio histórico de Gemas');
	perform teste.igual(public.gemas() ->> 'saldo', '3', 'com o saldo');
end;
$$;

-- Pacotes de Gemas: crédito único, reembolso e oferta de uma vez
do $$
declare
	r jsonb;
	v_ana uuid := teste.id('f3_ana');
	v_antes bigint;
	v_foto text;
begin
	perform teste.sou('');
	v_antes := (teste.fazenda('f3_ana')).gemas;
	r := public.pagamento_de_pacote('stripe', 'evt_1', v_ana, 'gemas_p', 'pi_1');
	perform teste.igual(r ->> 'ok', 'true', 'o aviso de pagamento credita o pacote');
	perform teste.igual(r ->> 'gemas', '80', 'com as 80 Gemas do pacote');
	perform teste.igual(((teste.fazenda('f3_ana')).gemas - v_antes)::text, '80', 'as Gemas entram');
	v_foto := teste.foto();
	r := public.pagamento_de_pacote('stripe', 'evt_1', v_ana, 'gemas_p', 'pi_1');
	perform teste.igual(r ->> 'repetida', 'true', 'o mesmo aviso de novo volta como repetido');
	perform teste.igual(r ->> 'gemas', '80', 'com o resultado original');
	perform teste.igual(teste.foto(), v_foto, 'e não credita outra vez');
	r := public.pagamento_de_pacote('stripe', 'evt_2', v_ana, 'gemas_p', 'pi_1');
	perform teste.igual(r ->> 'repetida', 'true', 'outro aviso do mesmo pagamento também não credita');
	perform teste.igual(((teste.fazenda('f3_ana')).gemas - v_antes)::text, '80', 'o saldo continua com um crédito só');
	perform teste.igual((select count(*) from public.direitos where jogador_id = v_ana and tipo = 'pacote')::text, '1', 'um direito para um pagamento');
	perform teste.igual(public.pagamento_de_pacote('stripe', 'evt_3', v_ana, 'gemas_x', 'pi_3') ->> 'motivo', 'produto_desconhecido', 'pacote que não existe é recusado');
	perform teste.igual(public.pagamento_de_pacote('pix', 'evt_3', v_ana, 'gemas_p', 'pi_3') ->> 'motivo', 'canal_desconhecido', 'canal que não existe é recusado');
	perform teste.igual(public.pagamento_de_pacote('stripe', 'evt_3', gen_random_uuid(), 'gemas_p', 'pi_3') ->> 'motivo', 'sem_fazenda', 'jogador que não existe é recusado');
	perform teste.igual(public.pagamento_de_pacote('stripe', '', v_ana, 'gemas_p', 'pi_3') ->> 'motivo', 'evento_invalido', 'aviso sem id é recusado');
	perform teste.igual((select count(*) from public.eventos_de_pagamento where evento = 'evt_3')::text, '0', 'aviso recusado não fica guardado como tratado');
	perform teste.igual(public.pagamento_de_pacote('google_play', 'gp_1', v_ana, 'gemas_m', 'token-1') ->> 'gemas', '250', 'o Google Play credita pela mesma porta');
	perform teste.igual(((teste.fazenda('f3_ana')).gemas - v_antes)::text, '330', 'os dois canais somam no mesmo saldo');

	-- Reembolso
	r := public.pagamento_desfeito('stripe', 'evt_r1', 'pi_1');
	perform teste.igual(r ->> 'gemas_retiradas', '80', 'o reembolso tira as Gemas do pacote');
	perform teste.igual(((teste.fazenda('f3_ana')).gemas - v_antes)::text, '250', 'o saldo cai');
	perform teste.igual((select estado from public.direitos where canal = 'stripe' and referencia = 'pi_1'), 'reembolsado', 'o direito fica como reembolsado');
	perform teste.igual(public.pagamento_desfeito('stripe', 'evt_r1', 'pi_1') ->> 'repetida', 'true', 'o aviso de reembolso repetido não tira de novo');
	perform teste.igual(public.pagamento_desfeito('stripe', 'evt_r2', 'pi_1') ->> 'repetida', 'true', 'nem outro aviso do mesmo reembolso');
	perform teste.igual(((teste.fazenda('f3_ana')).gemas - v_antes)::text, '250', 'o saldo não muda mais');
	perform teste.igual(public.pagamento_desfeito('stripe', 'evt_r3', 'pi_nada') ->> 'motivo', 'direito_desconhecido', 'reembolso de pagamento desconhecido é recusado');
	-- Quem já gastou as Gemas: o saldo vai a zero, não fica negativo.
	update public.fazendas set gemas = 10 where jogador_id = v_ana;
	perform teste.igual(public.pagamento_desfeito('google_play', 'gp_r1', 'token-1') ->> 'gemas_retiradas', '10', 'o reembolso tira só o que ainda existe');
	perform teste.igual((teste.fazenda('f3_ana')).gemas::text, '0', 'e o saldo não fica negativo');
	perform teste.igual((select coalesce(sum(quantidade), 0) from public.gemas_movimentos where jogador_id = v_ana)::text, '0', 'o histórico de Gemas continua batendo com o saldo');
	perform teste.confere(exists (select 1 from public.gemas_movimentos where jogador_id = v_ana and origem = 'servidor'), 'mudança feita por fora das funções também fica no histórico');

	-- Oferta de uma vez só
	perform teste.igual(public.produto_a_venda(v_ana, 'boas_vindas') ->> 'preco_centavos', '490', 'a oferta de boas-vindas está à venda');
	perform public.pagamento_de_pacote('stripe', 'evt_4', v_ana, 'boas_vindas', 'pi_4');
	perform teste.igual(public.produto_a_venda(v_ana, 'boas_vindas') ->> 'motivo', 'oferta_encerrada', 'depois de comprada, a oferta sai');
	perform teste.sou('f3_ana');
	perform teste.confere(not exists (select 1 from jsonb_array_elements(public.loja_premium() -> 'pacotes') p where p ->> 'id' = 'boas_vindas'), 'e some da vitrine');
	perform teste.igual(jsonb_array_length(public.loja_premium() -> 'pacotes')::text, '3', 'a vitrine fica com os 3 pacotes');
	perform teste.sou('f3_bia');
	perform teste.igual(public.loja_premium() #>> '{pacotes,0,id}', 'boas_vindas', 'quem não comprou vê a oferta primeiro');
	perform teste.config('monetizacao', '{pagamentos,pacotes,boas_vindas,ate}', to_jsonb(extract(epoch from now() - interval '1 hour')::bigint));
	perform teste.igual(public.produto_a_venda(teste.id('f3_bia'), 'boas_vindas') ->> 'motivo', 'oferta_encerrada', 'oferta com o prazo vencido sai');
	perform teste.config('monetizacao', '{pagamentos,pacotes,boas_vindas,ate}', '0');
	perform teste.igual(public.produto_a_venda(teste.id('f3_bia'), 'gemas_z') ->> 'motivo', 'produto_desconhecido', 'produto que não existe não está à venda');
end;
$$;

-- Assinaturas: ativa, renova, cancela, expira, com os bônus de cada plano
do $$
declare
	r jsonb;
	e jsonb;
	v_bia uuid := teste.id('f3_bia');
	f public.fazendas;
	g public.fazendas;
begin
	perform teste.sou('f3_bia');
	perform teste.igual((public.estado_da_fazenda(teste.proto()) #> '{fazenda,bonus}')::text, '{}', 'sem assinatura não há bônus');
	perform teste.igual(teste.op('resgatar_diaria') ->> 'motivo', 'sem_assinatura', 'sem assinatura não há recompensa diária');
	perform teste.igual(public.definir_titulo('Agricultor de Platina') ->> 'motivo', 'titulo_desconhecido', 'título de plano não vale sem o plano');
	r := public.produto_a_venda(v_bia, 'assinatura:ouro:anual');
	perform teste.igual(r ->> 'preco_centavos', '17990', 'o plano Ouro anual está à venda pelo preço de data/');
	perform teste.igual(r ->> 'meses', '12', 'com 12 meses');
	perform teste.igual(public.produto_a_venda(v_bia, 'assinatura:ouro:diario') ->> 'motivo', 'produto_desconhecido', 'período que não existe é recusado');
	perform teste.igual(public.produto_a_venda(v_bia, 'assinatura:bronze:mensal') ->> 'motivo', 'produto_desconhecido', 'plano que não existe é recusado');

	r := public.pagamento_de_assinatura('stripe', 'evt_s1', v_bia, 'platina', 'mensal', 'sub_1', 'ativo', now() + interval '30 days');
	perform teste.igual(r ->> 'ok', 'true', 'o aviso ativa a assinatura');
	e := public.estado_da_fazenda(teste.proto());
	perform teste.igual(e #>> '{fazenda,bonus,colheita_pct}', '10', 'o estado traz os bônus da Platina');
	perform teste.igual(e #>> '{premium,assinatura,plano}', 'platina', 'e o plano');
	perform teste.igual(public.produto_a_venda(v_bia, 'assinatura:ouro:anual') ->> 'motivo', 'ja_assina', 'quem assina não compra outra assinatura por cima');
	perform teste.igual(public.pagamento_de_assinatura('stripe', 'evt_s1', v_bia, 'platina', 'mensal', 'sub_1', 'ativo', now() + interval '90 days') ->> 'repetida', 'true',
		'o aviso repetido não muda a assinatura');
	perform teste.confere((select vale_ate < now() + interval '31 days' from public.direitos where referencia = 'sub_1'), 'a validade fica a do primeiro aviso');

	-- Os bônus nas regras: celeiro, colheita e XP.
	perform teste.igual(privado.capacidade_com_bonus(1, privado.bonus(v_bia))::text, '81', 'o celeiro de 60 passa a 81 com 35%');
	update public.fazendas set nivel = 2 where jogador_id = v_bia;
	f := teste.fazenda('f3_bia');
	perform teste.plantar_e_colher('f3_bia', 'rabanete', 1);
	g := teste.fazenda('f3_bia');
	perform teste.igual(g.colheita ->> 'rabanete', '10', 'a Platina colhe 10 onde a tabela dá 9');
	perform teste.igual((g.xp - f.xp)::text, '9', 'e ganha 9 de XP onde a tabela dá 8');
	perform teste.igual(public.definir_titulo('Agricultor de Platina') ->> 'ok', 'true', 'o título do plano vale enquanto a assinatura vale');
	perform teste.igual(privado.titulo_de(v_bia), 'Agricultor de Platina', 'e aparece');

	-- Recompensa diária do assinante
	f := teste.fazenda('f3_bia');
	r := teste.duas_vezes('f3-diaria', 'resgatar_diaria', '{}', 'recompensa diária do assinante');
	g := teste.fazenda('f3_bia');
	perform teste.igual((g.moedas - f.moedas)::text, '100', 'a diária da Platina dá 100 moedas');
	perform teste.igual((g.gemas - f.gemas)::text, '3', 'e 3 Gemas');
	perform teste.igual(teste.op('resgatar_diaria') ->> 'motivo', 'ja_resgatada', 'uma vez por dia');
	update public.fazendas set diaria_do_assinante = diaria_do_assinante - 1 where jogador_id = v_bia;
	perform teste.igual(teste.op('resgatar_diaria') ->> 'ok', 'true', 'no dia seguinte há outra');
	perform teste.igual(public.loja_premium() #>> '{diaria,disponivel}', 'false', 'a vitrine mostra que a diária de hoje já saiu');

	-- Renova, cancela, expira
	perform teste.sou('');
	r := public.pagamento_de_assinatura('stripe', 'evt_s2', null, '', '', 'sub_1', 'ativo', now() + interval '60 days');
	perform teste.igual(r ->> 'ok', 'true', 'a renovação chega só com a referência');
	perform teste.confere((select vale_ate > now() + interval '59 days' from public.direitos where referencia = 'sub_1'), 'e estende a validade');
	perform public.pagamento_de_assinatura('stripe', 'evt_s3', null, '', '', 'sub_1', 'cancelado', null);
	perform teste.igual(privado.bonus(v_bia) ->> 'deposito_pct', '35', 'cancelada, a assinatura vale até o fim do período pago');
	perform teste.igual((privado.resumo_da_assinatura(v_bia)) ->> 'estado', 'cancelado', 'e o jogo sabe que não renova');
	perform public.pagamento_de_assinatura('stripe', 'evt_s4', null, '', '', 'sub_1', 'expirado', null);
	perform teste.igual(privado.bonus(v_bia)::text, '{}', 'expirada, os bônus saem');
	perform teste.confere((select vale_ate <= now() from public.direitos where referencia = 'sub_1'), 'e a validade acaba');
	perform teste.igual(privado.titulo_de(v_bia), '', 'o título do plano some junto');
	perform teste.sou('f3_bia');
	perform teste.igual((public.estado_da_fazenda(teste.proto()) #> '{premium,assinatura}')::text, 'null', 'o estado não mostra mais assinatura');
	perform teste.igual(teste.op('resgatar_diaria') ->> 'motivo', 'sem_assinatura', 'e a diária acaba');
	update public.fazendas set colheita = '{}'::jsonb where jogador_id = v_bia;
	perform teste.plantar_e_colher('f3_bia', 'rabanete', 1);
	perform teste.igual((teste.fazenda('f3_bia')).colheita ->> 'rabanete', '9', 'sem o plano, a colheita volta a 9');

	-- Falha de cobrança, tolerância do aviso e reembolso
	perform teste.sou('');
	perform public.pagamento_de_assinatura('google_play', 'gp_s1', v_bia, 'ouro', 'semestral', 'tok_s1', 'ativo', now() + interval '180 days');
	perform teste.igual(privado.bonus(v_bia) ->> 'producao_velocidade_pct', '10', 'o Ouro vem pelo Google Play com o bônus dele');
	perform public.pagamento_de_assinatura('google_play', 'gp_s2', null, '', '', 'tok_s1', 'inadimplente', null);
	perform teste.igual(privado.bonus(v_bia)::text, '{}', 'falha de cobrança tira o direito');
	perform public.pagamento_de_assinatura('google_play', 'gp_s3', null, '', '', 'tok_s1', 'ativo', now() - interval '10 minutes');
	perform teste.igual(privado.bonus(v_bia) ->> 'deposito_pct', '20', 'assinatura ativa vencida há minutos ainda vale (tolerância do aviso de renovação)');
	perform public.pagamento_de_assinatura('google_play', 'gp_s4', null, '', '', 'tok_s1', 'ativo', now() - interval '2 hours');
	perform teste.igual(privado.bonus(v_bia)::text, '{}', 'vencida há horas, não vale');
	perform public.pagamento_de_assinatura('google_play', 'gp_s5', null, '', '', 'tok_s1', 'ativo', now() + interval '30 days');
	perform teste.igual(public.pagamento_desfeito('google_play', 'gp_s6', 'tok_s1') ->> 'tipo', 'assinatura', 'o reembolso da assinatura');
	perform teste.igual(privado.bonus(v_bia)::text, '{}', 'tira o direito na hora');
	perform teste.igual(public.pagamento_de_assinatura('google_play', 'gp_s7', null, '', '', 'tok_s1', 'ativo', now() + interval '30 days') ->> 'ignorada', 'true',
		'aviso atrasado não reativa assinatura reembolsada');
	perform teste.igual(privado.bonus(v_bia)::text, '{}', 'e ela continua sem valer');
	perform teste.igual(public.pagamento_de_assinatura('stripe', 'evt_s9', null, '', '', 'sub_nada', 'ativo', now() + interval '1 day') ->> 'motivo', 'sem_fazenda',
		'atualização de assinatura desconhecida é recusada');
	perform teste.igual(public.pagamento_de_assinatura('stripe', 'evt_s9', v_bia, 'prata', 'mensal', 'sub_9', 'pago', now()) ->> 'motivo', 'estado_invalido',
		'estado que não existe é recusado');

	-- Compra simulada: só com o modo de teste ligado.
	perform teste.sou('f3_bia');
	f := teste.fazenda('f3_bia');
	r := public.compra_simulada('gemas_m');
	perform teste.igual(r ->> 'simulado', 'true', 'a compra simulada se identifica como simulada');
	perform teste.igual(((teste.fazenda('f3_bia')).gemas - f.gemas)::text, '250', 'e credita as Gemas do pacote');
	perform teste.igual(public.compra_simulada('assinatura:prata:mensal') ->> 'estado', 'ativo', 'assinatura simulada ativa');
	perform teste.igual(privado.bonus(v_bia) ->> 'xp_pct', '5', 'com o bônus da Prata');
	perform teste.igual(public.compra_simulada('assinatura', 'renovar') ->> 'ok', 'true', 'renova');
	perform teste.confere((select vale_ate > now() + interval '55 days' from public.direitos where jogador_id = v_bia and canal = 'simulado' and tipo = 'assinatura'), 'por mais um período');
	perform teste.igual(public.compra_simulada('assinatura', 'cancelar') ->> 'estado', 'cancelado', 'cancela');
	perform teste.igual(public.compra_simulada('assinatura', 'expirar') ->> 'estado', 'expirado', 'expira');
	perform teste.igual(privado.bonus(v_bia)::text, '{}', 'e os bônus saem');
	perform teste.igual(public.compra_simulada('gemas_m', 'reembolsar') ->> 'gemas_retiradas', '250', 'reembolso simulado tira as Gemas');
	perform teste.config('monetizacao', '{pagamentos,simulado}', 'false');
	perform teste.igual(public.compra_simulada('gemas_m') ->> 'motivo', 'simulado_desligado', 'com o modo de teste desligado, a compra simulada não existe');
	perform teste.igual(public.loja_premium() ->> 'simulado', 'false', 'e a vitrine avisa');
	perform teste.config('monetizacao', '{pagamentos,simulado}', 'true');
end;
$$;

-- Rankings: batem com o livro e não aceitam valor do cliente
do $$
declare
	r jsonb;
	v_nome text;
	v_valor int;
	v_foto text;
	v_save jsonb;
begin
	foreach v_nome in array array['f3_rui', 'f3_sol', 'f3_teo', 'f3_ufo'] loop
		perform teste.novo_jogador(v_nome);
		perform teste.sou(v_nome);
		perform public.entrar(teste.proto());
	end loop;
	-- f3_ufo chega com um save do aparelho que diz ter ganhado uma fortuna.
	perform teste.sou('f3_ufo');
	v_save := jsonb_build_object('versao', 2, 'fazenda', jsonb_build_object('moedas', 100, 'nivel', 9,
		'estatisticas', jsonb_build_object('moedas_ganhas', 999999999)));
	perform teste.igual(public.migrar_save_local(v_save, teste.proto()) ->> 'ok', 'true', 'preparo: save do aparelho migrado');
	perform teste.igual((teste.fazenda('f3_ufo')).estatisticas ->> 'moedas_ganhas', '999999999', 'a estatística do save entra na fazenda');
	perform teste.confere(not exists (select 1 from public.placares where jogador_id = teste.id('f3_ufo') and metrica = 'fortuna' and valor > 0),
		'mas não entra no placar de Fortuna');
	perform teste.igual((select valor from public.placares where jogador_id = teste.id('f3_ufo') and metrica = 'nivel')::text, '9', 'o nível aceito na migração vai para o placar');

	-- Vendas de verdade: 5.000.000, 3.000.000 e 2.000.000 de milho a 1 moeda.
	v_valor := 5000000;
	foreach v_nome in array array['f3_rui', 'f3_sol', 'f3_teo'] loop
		perform teste.sou(v_nome);
		update public.fazendas set colheita = jsonb_build_object('milho', v_valor / 5 * 5) where jogador_id = teste.id(v_nome);
		for i in 1 .. 5 loop
			perform teste.op('vender', jsonb_build_object('cultura', 'milho', 'quantidade', v_valor / 5));
		end loop;
		v_valor := case v_valor when 5000000 then 3000000 else 2000000 end;
	end loop;

	perform teste.sou('f3_sol');
	r := public.ranking('fortuna');
	perform teste.igual(r ->> 'ok', 'true', 'o ranking de Fortuna responde');
	perform teste.igual(r #>> '{linhas,0,id}', teste.id('f3_rui')::text, 'quem mais vendeu vem primeiro');
	perform teste.igual(r #>> '{linhas,0,valor}', '5000000', 'com o total das vendas');
	perform teste.igual(r #>> '{linhas,1,eu}', 'true', 'a minha linha vem marcada');
	perform teste.igual(r #>> '{eu,posicao}', '2', 'e a minha posição');
	perform teste.igual(r #>> '{linhas,2,id}', teste.id('f3_teo')::text, 'o terceiro em terceiro');
	perform teste.confere(not exists (select 1 from jsonb_array_elements(r -> 'linhas') l where l ->> 'id' = teste.id('f3_ufo')::text),
		'quem só declarou fortuna no save não aparece');
	perform teste.igual((select valor from public.placares where jogador_id = teste.id('f3_sol') and metrica = 'fortuna' and periodo = 'geral')::text,
		privado.fortuna_pelo_historico(teste.id('f3_sol'))::text, 'o placar bate com a soma do livro de operações');
	perform teste.igual(public.ranking('fortuna', 'global', 'semana') #>> '{linhas,0,valor}', '5000000', 'o ranking da semana soma as vendas da semana');
	perform teste.igual(public.ranking('fortuna', 'global', 'season') #>> '{linhas,0,valor}', '5000000', 'e o da Season as da Season');
	perform teste.igual(public.ranking('fortuna', 'global', 'semana:1') ->> 'total', '0', 'semana antiga sem ninguém vem vazia');
	perform teste.igual(public.ranking('fortuna', 'global', 'geral', 1) #>> '{eu,posicao}', '2', 'fora da página, a minha posição vem mesmo assim');
	perform teste.igual(jsonb_array_length(public.ranking('fortuna', 'global', 'geral', 1) -> 'linhas')::text, '1', 'e a página respeita o limite');

	-- Refazer tudo a partir do livro dá no mesmo.
	v_foto := (select md5(string_agg(metrica || periodo || jogador_id || valor, ',' order by metrica, periodo, jogador_id)) from public.placares where periodo = 'geral');
	perform privado.recalcular_placares();
	perform teste.igual((select md5(string_agg(metrica || periodo || jogador_id || valor, ',' order by metrica, periodo, jogador_id)) from public.placares where periodo = 'geral'),
		v_foto, 'recalcular os placares pelo livro não muda nenhum valor');

	-- Amigos
	perform teste.igual(public.ranking('fortuna', 'amigos') ->> 'total', '1', 'sem amigos, a visão de amigos só tem o jogador');
	perform public.pedir_amizade((select codigo_de_amigo from public.jogadores where id = teste.id('f3_teo')));
	perform teste.sou('f3_teo');
	perform public.responder_amizade((select id from public.amizades where destinatario = teste.id('f3_teo')), true);
	r := public.ranking('fortuna', 'amigos');
	perform teste.igual(r ->> 'total', '2', 'com um amigo, a visão de amigos tem dois');
	perform teste.igual(r #>> '{linhas,0,id}', teste.id('f3_sol')::text, 'o amigo que vendeu mais vem primeiro');
	perform teste.igual(r #>> '{eu,posicao}', '2', 'e eu em segundo');

	-- Nível e tiles acompanham a fazenda.
	perform teste.igual((select valor from public.placares where jogador_id = teste.id('f3_teo') and metrica = 'tiles')::text, '36', 'o quintal inicial tem 36 tiles');
	update public.fazendas set nivel = 2, moedas = 1000 where jogador_id = teste.id('f3_teo');
	perform teste.op('comprar_casa', '{"x": 6, "y": 0}');
	perform teste.igual((select valor from public.placares where jogador_id = teste.id('f3_teo') and metrica = 'tiles')::text, '37', 'comprar uma casa sobe o placar de tiles');
	perform teste.igual((select valor from public.placares where jogador_id = teste.id('f3_teo') and metrica = 'nivel')::text, '2', 'e o de nível acompanha o nível');
	perform teste.igual(public.ranking('tiles', 'amigos') #>> '{linhas,0,valor}', '37', 'o ranking de tiles mostra');
	perform teste.igual(public.ranking('nivel', 'amigos') #>> '{linhas,0,id}', teste.id('f3_teo')::text, 'e o de nível também');

	perform teste.igual(public.ranking('riqueza') ->> 'motivo', 'metrica_desconhecida', 'métrica que não existe é recusada');
	perform teste.igual(public.ranking('nivel', 'vizinhos') ->> 'motivo', 'visao_desconhecida', 'visão que não existe é recusada');
	perform teste.igual(public.ranking('nivel', 'global', 'semana') ->> 'motivo', 'periodo_desconhecido', 'nível não tem ranking semanal');
	perform teste.igual(public.ranking('nivel', 'global', 'ontem') ->> 'motivo', 'periodo_desconhecido', 'período mal escrito é recusado');

	set local role authenticated;
	perform teste.barrado('select * from public.placares', 'o cliente não lê a tabela de placares direto');
	perform teste.barrado('select * from public.eventos_de_pagamento', 'nem os avisos de pagamento');
	perform teste.igual(teste.linhas('select 1 from public.direitos')::text, '0', 'e não vê direitos de outro jogador');
	perform teste.igual(teste.linhas('select 1 from public.gemas_movimentos where jogador_id <> ' || quote_literal(teste.id('f3_teo')))::text, '0', 'nem as Gemas dos outros');
	reset role;
end;
$$;

-- Season: pontuação igual para quem paga e quem não paga, passe, missões e fim
do $$
declare
	r jsonb;
	e jsonb;
	v_ana uuid := teste.id('f3_ana');
	v_bia uuid := teste.id('f3_bia');
	f public.fazendas;
	g public.fazendas;
	v_foto text;
	i int;
	v_gemas bigint;
begin
	delete from public.seasons;
	delete from public.placares where metrica = 'season' or periodo like 'season:%';
	-- f3_bia volta a ser Platina; f3_ana nunca pagou nada que valha.
	perform teste.sou('');
	perform public.pagamento_de_assinatura('stripe', 'evt_se1', v_bia, 'platina', 'anual', 'sub_se1', 'ativo', now() + interval '365 days');
	update public.fazendas set colheita = '{}'::jsonb, xp = 0 where jogador_id in (v_ana, v_bia);
	update public.casas set cultura = null, plantado_em = null where jogador_id in (v_ana, v_bia);

	perform teste.sou('f3_ana');
	perform teste.plantar_e_colher('f3_ana', 'milho', 3);
	perform teste.sou('f3_bia');
	perform teste.plantar_e_colher('f3_bia', 'milho', 3);
	perform teste.igual((teste.fazenda('f3_ana')).colheita ->> 'milho', '27', 'sem plano, três canteiros de milho rendem 27');
	perform teste.igual((teste.fazenda('f3_bia')).colheita ->> 'milho', '30', 'a Platina rende 30');
	perform teste.igual((select pontos from public.season_jogadores where jogador_id = v_ana)::text, '90', 'três colheitas de milho na Festa do Milho valem 90 pontos');
	perform teste.igual((select pontos from public.season_jogadores where jogador_id = v_bia)::text,
		(select pontos from public.season_jogadores where jogador_id = v_ana)::text, 'a assinante faz exatamente os mesmos pontos');
	perform teste.plantar_e_colher('f3_bia', 'alface', 1);
	perform teste.igual((select pontos from public.season_jogadores where jogador_id = v_bia)::text, '130', 'cultura fora do tema vale o XP de tabela vezes 10');
	perform teste.igual(privado.pontos_da_operacao('resgatar_missao', '{"periodo": "diaria"}')::text, '300', 'missão diária resgatada vale 300 pontos');
	perform teste.igual(privado.pontos_da_operacao('vender', '{"valor": 999999}')::text, '0', 'vender não dá ponto de Season');

	perform teste.sou('f3_ana');
	e := public.season();
	perform teste.igual(e ->> 'ativa', 'true', 'há uma Season valendo');
	perform teste.igual(e ->> 'numero', '1', 'a primeira');
	perform teste.igual(e ->> 'nome', 'Festa do Milho', 'com o primeiro tema da lista');
	perform teste.confere(abs((e ->> 'termina_em')::numeric - (e ->> 'comeca_em')::numeric - 30 * 86400) < 1, 'de 30 dias');
	perform teste.igual(e ->> 'pontos', '90', 'a tela mostra os pontos');
	perform teste.igual(e ->> 'nivel', '0', 'nenhum nível do passe ainda');
	perform teste.igual(jsonb_array_length(e -> 'niveis')::text, '20', 'o passe tem 20 níveis');
	perform teste.igual(jsonb_array_length(e -> 'missoes')::text, '5', 'e a Season tem 5 missões próprias');
	perform teste.igual(e ->> 'posicao', '2', 'f3_ana está em segundo');
	perform teste.igual(public.ranking('season', 'global', 'season') #>> '{linhas,0,id}', v_bia::text, 'o ranking da Season é exclusivo e mostra quem tem mais pontos');

	-- Passe gratuito: quem não gasta nada conclui.
	perform teste.igual(teste.op('resgatar_passe', '{"nivel": 1, "trilha": "gratis"}') ->> 'motivo', 'nivel_bloqueado', 'nível do passe sem pontos é bloqueado');
	perform teste.igual(teste.op('resgatar_passe', '{"nivel": 21}') ->> 'motivo', 'nivel_desconhecido', 'nível que não existe é recusado');
	perform teste.igual(teste.op('resgatar_passe', '{"nivel": 1, "trilha": "ouro"}') ->> 'motivo', 'nivel_desconhecido', 'trilha que não existe é recusada');
	-- O resto dos pontos entra como se ela tivesse jogado o mês.
	perform privado.pontuar_season(v_ana, 400000 - 90);
	perform teste.igual(public.season() ->> 'nivel', '20', 'com 400.000 pontos, o passe está completo');
	f := teste.fazenda('f3_ana');
	r := teste.duas_vezes('f3-passe-1', 'resgatar_passe', '{"nivel": 1, "trilha": "gratis"}', 'nível 1 do passe gratuito');
	perform teste.igual(r #>> '{itens,moedas}', '50', 'o nível 1 dá 50 moedas');
	for i in 2 .. 20 loop
		perform teste.igual(teste.op('resgatar_passe', jsonb_build_object('nivel', i, 'trilha', 'gratis')) ->> 'ok', 'true', 'nível ' || i || ' do passe gratuito');
	end loop;
	g := teste.fazenda('f3_ana');
	perform teste.igual((g.moedas - f.moedas)::text, '1650', 'o passe gratuito inteiro dá 1.650 moedas');
	perform teste.igual((g.gemas - f.gemas)::text, '30', 'e 30 Gemas');
	perform teste.igual(g.guardados ->> 'lamparina', '1', 'a decoração do passe vai para os guardados');
	perform teste.confere((select titulos ? 'Veterano da Season' from public.jogadores where id = v_ana), 'e o título do nível 20 fica com o jogador');
	perform teste.igual(teste.op('resgatar_passe', '{"nivel": 5, "trilha": "gratis"}') ->> 'motivo', 'ja_resgatada', 'cada nível vale uma vez');
	perform teste.igual(public.definir_titulo('Veterano da Season') ->> 'ok', 'true', 'o título ganho pode ser escolhido');
	perform teste.igual(public.definir_titulo('Rei do Milho') ->> 'motivo', 'titulo_desconhecido', 'título que o jogador não tem é recusado');
	perform teste.igual(public.ranking('season', 'global', 'season') #>> '{linhas,0,titulo}', 'Veterano da Season', 'o título aparece no ranking');
	perform teste.igual(public.ranking('season', 'global', 'season') #>> '{linhas,0,id}', v_ana::text, 'e quem não paga lidera a Season');

	-- Passe premium: comprado com Gemas, sem ponto nenhum a mais.
	perform teste.igual(teste.op('resgatar_passe', '{"nivel": 1, "trilha": "premium"}') ->> 'motivo', 'sem_passe_premium', 'a trilha premium pede o passe');
	update public.fazendas set gemas = 100 where jogador_id = v_ana;
	r := teste.op('comprar_passe');
	perform teste.igual(r ->> 'motivo', 'sem_gemas', 'sem Gemas não compra o passe');
	perform teste.igual(r ->> 'falta', '50', 'e diz quanto falta');
	update public.fazendas set gemas = 200 where jogador_id = v_ana;
	r := teste.duas_vezes('f3-passe-premium', 'comprar_passe', '{}', 'compra do passe premium');
	perform teste.igual((teste.fazenda('f3_ana')).gemas::text, '50', 'o passe premium custa 150 Gemas');
	perform teste.igual(teste.op('comprar_passe') ->> 'motivo', 'ja_tem', 'não compra duas vezes');
	perform teste.igual((select pontos from public.season_jogadores where jogador_id = v_ana)::text, '400000', 'comprar o passe não dá ponto');
	perform teste.igual(teste.op('resgatar_passe', '{"nivel": 1, "trilha": "premium"}') #>> '{itens,gemas}', '10', 'o nível 1 premium dá 10 Gemas');
	perform teste.confere(exists (select 1 from public.gemas_movimentos where jogador_id = v_ana and origem = 'passe' and quantidade = -150), 'a compra do passe fica no histórico de Gemas');

	-- Missão da Season
	perform teste.igual(teste.op('resgatar_missao_da_season', '{"missao": "colher"}') ->> 'motivo', 'missao_incompleta', 'missão da Season sem progresso não resgata');
	perform teste.igual(teste.op('resgatar_missao_da_season', '{"missao": "nadar"}') ->> 'motivo', 'missao_desconhecida', 'missão que não existe é recusada');
	update public.fazendas set estatisticas = privado.somar(privado.somar(estatisticas, 'colheitas', 300), 'colhidas_milho', 500) where jogador_id = v_ana;
	perform teste.igual((select m ->> 'progresso' from jsonb_array_elements(public.season() -> 'missoes') m where m ->> 'id' = 'tematica'), '500', 'a missão da cultura do tema conta o milho');
	r := teste.duas_vezes('f3-missao-season', 'resgatar_missao_da_season', '{"missao": "colher"}', 'missão da Season');
	perform teste.igual(r ->> 'pontos', '15000', 'a missão dá 15.000 pontos');
	perform teste.igual((select pontos from public.season_jogadores where jogador_id = v_ana)::text, '415000', 'que entram na pontuação');
	perform teste.igual(teste.op('resgatar_missao_da_season', '{"missao": "colher"}') ->> 'motivo', 'ja_resgatada', 'uma vez só');

	-- Fim da Season. f3_gil participa com poucos pontos; só o primeiro tem faixa.
	perform privado.pontuar_season(teste.id('f3_gil'), 25000);
	perform privado.pontuar_season(teste.id('f3_rui'), 100);
	perform teste.config('season', '{fim,posicoes}', '[{"ate": 1, "itens": {"gemas": 200, "titulo": "Campeão de %s"}}]');
	f := teste.fazenda('f3_ana');
	v_gemas := f.gemas;
	update public.seasons set comeca_em = now() - interval '31 days', termina_em = now() - interval '1 second' where numero = 1;
	e := public.season();
	perform teste.igual(e ->> 'numero', '2', 'acabada a primeira, começa a segunda Season');
	perform teste.igual(e ->> 'nome', 'Feira das Hortaliças', 'com o tema seguinte');
	perform teste.igual(e ->> 'pontos', '0', 'a pontuação da Season recomeça');
	perform teste.igual(e ->> 'premium', 'false', 'e o passe premium é por Season');
	perform teste.igual(e #>> '{resultado_anterior,posicao}', '1', 'o jogador vê a posição final da Season que acabou');
	perform teste.confere((select encerrada_em is not null from public.seasons where numero = 1), 'a Season 1 foi encerrada');
	g := teste.fazenda('f3_ana');
	-- Campeã (200) + passe completo (10) + as Gemas dos 19 níveis premium que faltavam (150 da trilha menos as 10 do nível 1).
	perform teste.igual((g.gemas - v_gemas)::text, (200 + 10 + 140)::text, 'a campeã recebe o prêmio da posição, o do passe completo e os níveis premium sem resgatar');
	perform teste.confere((select titulos ?& array['Campeão de Festa do Milho', 'Passe completo: Festa do Milho', 'Lenda da Season'] from public.jogadores where id = v_ana),
		'com os títulos do fim da Season');
	perform teste.igual(g.nivel::text, f.nivel::text, 'o nível do agricultor continua');
	perform teste.confere(g.moedas >= f.moedas and g.terrenos = f.terrenos and g.estatisticas = f.estatisticas, 'e o progresso permanente não se perde');
	perform teste.igual((select premio_final ->> 'posicao' from public.season_jogadores where season = 1 and jogador_id = teste.id('f3_gil')), '2', 'f3_gil terminou em segundo');
	perform teste.igual((select premio_final #>> '{entregas,0,motivo}' from public.season_jogadores where season = 1 and jogador_id = teste.id('f3_gil')), 'participacao', 'e recebeu pela participação');
	perform teste.igual((select jsonb_array_length(premio_final -> 'entregas')::text from public.season_jogadores where season = 1 and jogador_id = teste.id('f3_rui')), '0',
		'quem não chegou ao mínimo não recebe pela participação');
	perform teste.igual((teste.fazenda('f3_gil')).gemas::text, (3 + 5)::text, 'f3_gil ganhou as 5 Gemas da participação');

	-- Fechar de novo não entrega nada.
	v_foto := teste.foto();
	perform teste.igual(privado.encerrar_seasons()::text, '0', 'não há mais Season para fechar');
	update public.seasons set encerrada_em = null where numero = 1;
	perform teste.igual(privado.encerrar_seasons()::text, '1', 'mesmo reaberta à força, a Season fecha');
	update public.seasons set encerrada_em = (select max(encerrada_em) from public.seasons) where numero = 1;
	perform teste.igual((teste.fazenda('f3_ana')).gemas::text, g.gemas::text, 'sem entregar o prêmio de novo a quem já recebeu');
	perform teste.sou('');
	perform teste.igual(public.encerrar_seasons() ->> 'fechadas', '0', 'a tarefa agendada não acha nada para fechar');

	-- Histórico e aviso do resultado
	perform teste.sou('f3_ana');
	perform teste.igual(public.ranking('season', 'global', 'season:1') #>> '{linhas,0,id}', v_ana::text, 'o ranking da Season encerrada continua guardado');
	perform teste.igual(public.ranking('season', 'global', 'season') ->> 'total', '0', 'e o da Season nova começa vazio');
	perform teste.igual(public.marcar_resultado_da_season_visto() ->> 'marcados', '1', 'o jogador marca o resultado como visto');
	perform teste.igual((public.season() -> 'resultado_anterior')::text, 'null', 'e ele não aparece de novo');
	perform teste.igual(teste.op('resgatar_passe', '{"nivel": 1, "trilha": "gratis"}') ->> 'motivo', 'nivel_bloqueado', 'o passe da Season nova começa do zero');

	-- Sem tema configurado não há Season, e o jogo segue.
	delete from public.seasons;
	perform teste.config('season', '{temas}', '[]');
	perform teste.igual(public.season() ->> 'ativa', 'false', 'sem tema configurado não há Season');
	perform teste.igual(teste.op('comprar_passe') ->> 'motivo', 'sem_season', 'nem passe');
	perform teste.plantar_e_colher('f3_ana', 'milho', 1);
	perform teste.confere(not exists (select 1 from public.season_jogadores), 'e colher continua funcionando, sem pontuar');
end;
$$;

-- Roleta de anúncio: giro grátis do dia e limite por hora. Roleta de Gemas.
do $$
declare
	r jsonb;
	r2 jsonb;
	a uuid;
	f public.fazendas;
	g public.fazendas;
	v_foto text;
	v_op text;
	v_custos int[] := array[5, 5, 5, 7, 10, 25, 50, 100, 200];
	i int;
begin
	perform teste.novo_jogador('f3_ivo');
	perform teste.sou('f3_ivo');
	perform public.entrar(teste.proto());
	perform teste.config('monetizacao', '{anuncios,roleta,por_dia}', '6');
	perform teste.config('monetizacao', '{anuncios,roleta,por_hora}', '3');
	perform teste.config('monetizacao', '{anuncios,roleta,gratis_por_dia}', '1');
	perform teste.config('monetizacao', '{anuncios,roleta,intervalo_s}', '60');

	-- O giro grátis do dia sai sem anúncio e não gasta os giros com anúncio.
	r := public.roleta();
	perform teste.igual(r ->> 'gratis_restantes', '1', 'a roleta de anúncio começa o dia com 1 giro grátis');
	perform teste.igual(r ->> 'restantes_na_hora', '3', 'e mostra os giros que cabem na hora');
	r := public.pedir_anuncio('roleta');
	perform teste.igual(r ->> 'gratis', 'true', 'o primeiro pedido do dia é o giro grátis');
	a := (r ->> 'anuncio')::uuid;
	perform teste.igual(public.roleta() ->> 'pendente', a::text, 'o giro grátis já nasce confirmado, esperando o prêmio');
	perform teste.igual(public.receber_premio(a) ->> 'ok', 'true', 'e entrega o prêmio sem anúncio');
	r := public.roleta();
	perform teste.igual(r ->> 'gratis_restantes', '0', 'o giro grátis é um por dia');
	perform teste.igual(r ->> 'restantes', '6', 'e não conta no limite do dia');
	perform teste.igual(r ->> 'restantes_na_hora', '3', 'nem no limite da hora');
	perform teste.igual(r ->> 'proximo_em', '0', 'nem faz esperar o intervalo');

	-- Limite por hora: 3 giros com anúncio em 60 minutos.
	for i in 1 .. 3 loop
		r := public.pedir_anuncio('roleta');
		perform teste.confere(r ->> 'gratis' is null and (r ->> 'ok')::boolean, 'giro ' || i || ' da hora pede anúncio');
		a := (r ->> 'anuncio')::uuid;
		perform teste.envelhecer_anuncios('f3_ivo');
		perform public.concluir_anuncio(a);
		perform teste.igual(public.receber_premio(a) ->> 'ok', 'true', 'giro ' || i || ' da hora entrega o prêmio');
		perform teste.envelhecer_anuncios('f3_ivo');
	end loop;
	r := public.roleta();
	perform teste.igual(r ->> 'restantes_na_hora', '0', 'acabaram os giros desta hora');
	perform teste.igual(r ->> 'restantes', '3', 'mas ainda sobram giros no dia');
	perform teste.confere((r ->> 'proximo_em')::numeric > (r ->> 'agora')::numeric + 60, 'a roleta diz quando a hora libera');
	r := public.pedir_anuncio('roleta');
	perform teste.igual(r ->> 'motivo', 'limite_por_hora', 'o quarto giro da hora é recusado');
	perform teste.confere((r ->> 'falta')::numeric between 60 and 3600, 'e diz quanto falta');
	-- Um pedido aberto antes de a hora encher também não é confirmado.
	insert into public.anuncios (jogador_id, ponto, dia, pedido_em)
	values (teste.id('f3_ivo'), 'roleta', privado.dia_de_hoje(), now() - interval '1 minute') returning id into a;
	perform teste.igual(public.concluir_anuncio(a) ->> 'motivo', 'limite_por_hora', 'nem a confirmação fura o limite da hora');
	delete from public.anuncios where id = a;
	-- Uma hora depois os giros voltam, até o limite do dia.
	update public.anuncios set confirmado_em = confirmado_em - interval '1 hour', entregue_em = entregue_em - interval '1 hour'
	where jogador_id = teste.id('f3_ivo');
	perform teste.igual(public.roleta() ->> 'restantes_na_hora', '3', 'passada a hora, os giros voltam');
	for i in 1 .. 3 loop
		a := (public.pedir_anuncio('roleta') ->> 'anuncio')::uuid;
		perform teste.envelhecer_anuncios('f3_ivo');
		perform public.concluir_anuncio(a);
		perform public.receber_premio(a);
		perform teste.envelhecer_anuncios('f3_ivo');
	end loop;
	update public.anuncios set confirmado_em = confirmado_em - interval '1 hour', entregue_em = entregue_em - interval '1 hour'
	where jogador_id = teste.id('f3_ivo');
	perform teste.igual(public.pedir_anuncio('roleta') ->> 'motivo', 'limite_diario', 'o limite do dia continua valendo acima do da hora');
	-- No dia seguinte volta o giro grátis.
	update public.anuncios set dia = dia - 1 where jogador_id = teste.id('f3_ivo');
	perform teste.igual(public.pedir_anuncio('roleta') ->> 'gratis', 'true', 'no dia seguinte o giro grátis volta');

	-- Roleta de Gemas: 1 giro grátis por dia, depois custo crescente.
	perform teste.novo_jogador('f3_lia');
	perform teste.sou('f3_lia');
	perform public.entrar(teste.proto());
	-- Nenhum prêmio devolve Gemas aqui, para a conta do saldo ser exata.
	perform teste.config('monetizacao', '{roleta_gemas,premios}', '[{"id": "a", "nome": "A", "peso": 1, "itens": {"moedas": 100}}, {"id": "b", "nome": "B", "peso": 0, "itens": {"gemas": 999}}, {"id": "c", "nome": "C", "peso": 1, "itens": {"xp": 1}}]');
	perform teste.config('monetizacao', '{roleta_gemas,custo_maximo}', '150');
	r := public.roleta() -> 'gemas';
	perform teste.igual(r ->> 'ligada', 'true', 'a roleta de Gemas está ligada');
	perform teste.igual(r ->> 'gratis_restantes', '1', 'e começa o dia com 1 giro grátis');
	perform teste.igual(r ->> 'custo', '0', 'que custa zero');
	perform teste.igual((r -> 'proximos_custos')::text, '[5, 5, 5, 7, 10, 25]', 'a escada de custos aparece antes de gastar');
	perform teste.igual(r #>> '{premios,1,chance_pct}', '0.0', 'prêmio sem peso aparece com chance zero');
	f := teste.fazenda('f3_lia');
	r := teste.op('girar_roleta', '{"custo": 0}');
	g := teste.fazenda('f3_lia');
	perform teste.igual(r ->> 'ok', 'true', 'o giro grátis da roleta de Gemas sai sem Gemas');
	perform teste.igual(r ->> 'gratis', 'true', 'e vem marcado como grátis');
	perform teste.confere((r #>> '{premio,indice}') in ('0', '2'), 'o prêmio nunca é o de peso zero');
	perform teste.igual((g.moedas - f.moedas)::text, r #>> '{premio,itens,moedas}', 'as moedas do prêmio entram');
	perform teste.igual(g.gemas::text, f.gemas::text, 'e o saldo de Gemas não muda');
	perform teste.igual(r #>> '{roleta,custo}', '5', 'o giro seguinte já é pago');

	perform teste.igual(teste.op('girar_roleta', '{"custo": 5}') ->> 'motivo', 'sem_gemas', 'sem Gemas não há giro pago');
	perform privado.mexer_gemas(teste.id('f3_lia'), 1000, 'servidor', 'teste');
	v_foto := teste.foto();
	r := teste.op('girar_roleta', '{"custo": 0}');
	perform teste.igual(r ->> 'motivo', 'preco_mudou', 'o preço que a tela mostrava tem de ser o de agora');
	perform teste.igual(r ->> 'custo', '5', 'e a recusa diz o preço certo');
	perform teste.igual(teste.foto(), v_foto, 'sem cobrar nada');

	for i in 1 .. array_length(v_custos, 1) loop
		f := teste.fazenda('f3_lia');
		r := teste.op('girar_roleta', jsonb_build_object('custo', least(150, v_custos[i])));
		g := teste.fazenda('f3_lia');
		perform teste.igual((f.gemas - g.gemas)::text, least(150, v_custos[i])::text, 'giro pago ' || i || ' do dia custa ' || least(150, v_custos[i]) || ' Gemas');
	end loop;
	perform teste.igual(public.roleta() #>> '{gemas,custo}', '150', 'o custo para de subir no teto');
	perform teste.igual((select count(*) from public.giros_da_roleta where jogador_id = teste.id('f3_lia'))::text, '10', 'cada giro fica registrado');
	perform teste.igual((select coalesce(sum(-quantidade), 0) from public.gemas_movimentos where jogador_id = teste.id('f3_lia') and origem = 'roleta')::text,
		(select sum(custo) from public.giros_da_roleta where jogador_id = teste.id('f3_lia'))::text, 'o histórico de Gemas mostra o gasto na roleta');

	-- O mesmo pedido repetido não cobra nem sorteia de novo.
	v_op := gen_random_uuid()::text;
	r := public.aplicar_operacao(v_op, 'girar_roleta', '{"custo": 150}', teste.proto());
	v_foto := teste.foto();
	r2 := public.aplicar_operacao(v_op, 'girar_roleta', '{"custo": 150}', teste.proto());
	perform teste.igual((r2 -> 'premio')::text, (r -> 'premio')::text, 'o giro repetido devolve o mesmo prêmio');
	perform teste.igual(teste.foto(), v_foto, 'sem cobrar outra vez');

	-- No dia seguinte a escada recomeça.
	update public.giros_da_roleta set dia = dia - 1 where jogador_id = teste.id('f3_lia');
	r := public.roleta() -> 'gemas';
	perform teste.igual(r ->> 'gratis_restantes', '1', 'no dia seguinte o giro grátis volta');
	perform teste.igual((r -> 'proximos_custos')::text, '[5, 5, 5, 7, 10, 25]', 'e o custo recomeça do início');

	-- Outro jogador não vê os meus giros, e ninguém escreve na tabela.
	perform teste.sou('f3_ivo');
	set local role authenticated;
	perform teste.igual((select count(*) from public.giros_da_roleta)::text, '0', 'os giros de outro jogador não aparecem');
	reset role;

	-- Desligada na configuração, a roleta de Gemas some e não cobra.
	perform teste.config('monetizacao', '{roleta_gemas,ligada}', 'false');
	perform teste.igual(public.roleta() #>> '{gemas,ligada}', 'false', 'desligada, a roleta de Gemas não aparece');
	perform teste.igual(teste.op('girar_roleta', '{"custo": 0}') ->> 'motivo', 'roleta_desligada', 'nem gira');
end;
$$;
