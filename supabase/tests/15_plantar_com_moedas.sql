-- Plantar pagando direto com moedas (20261210180000_plantar_com_moedas):
-- semente guardada sai primeiro e de graça; sem ela, o plantio desconta o
-- preço da semente das moedas, com nível mínimo e saldo conferidos.

do $$
declare
	r jsonb;
	f public.fazendas;
begin
	perform teste.novo_jogador('plantio_bia');
	perform teste.sou('plantio_bia');
	perform public.entrar(teste.proto());
	-- Começa sem semente guardada e com 12 moedas (milho custa 5).
	update public.fazendas set sementes = '{}'::jsonb, moedas = 12 where jogador_id = teste.id('plantio_bia');
	perform teste.op('colocar_terra', '{"x": 0, "y": 0}');
	perform teste.op('colocar_terra', '{"x": 4, "y": 0}');
	perform teste.op('colocar_terra', '{"x": 8, "y": 0}');
	perform teste.op('colocar_terra', '{"x": 12, "y": 0}');

	r := teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}');
	perform teste.igual(r ->> 'ok', 'true', 'sem semente guardada, planta pagando com moedas');
	perform teste.igual(r ->> 'preco', '5', 'devolve o preço pago');
	perform teste.igual(r #>> '{transacao,moedas}', '-5', 'a transação do plantio registra as moedas');
	f := teste.fazenda('plantio_bia');
	perform teste.igual(f.moedas::text, '7', 'o plantio desconta o preço da semente');
	perform teste.igual(coalesce(f.sementes ->> 'milho', '0'), '0', 'nenhuma semente fica guardada');
	perform teste.igual(f.estatisticas ->> 'sementes_compradas', '1', 'plantio pago conta como semente comprada (missões)');
	perform teste.igual(f.estatisticas ->> 'plantios', '1', 'conta o plantio');

	perform teste.igual(teste.op('plantar', '{"x": 4, "y": 0, "cultura": "milho"}') ->> 'ok', 'true', 'segundo plantio pago');
	r := teste.op('plantar', '{"x": 8, "y": 0, "cultura": "milho"}');
	perform teste.igual(r ->> 'motivo', 'sem_moedas', 'sem moedas para a semente, não planta');
	perform teste.igual(r #>> '{falta}', '3', 'diz quanto falta');
	perform teste.igual((teste.fazenda('plantio_bia')).moedas::text, '2', 'o plantio recusado não gasta moedas');

	-- Semente guardada (presente, roleta, passe) é gasta primeiro e não custa.
	update public.fazendas set sementes = '{"milho": 1, "cenoura": 1}'::jsonb where jogador_id = teste.id('plantio_bia');
	r := teste.op('plantar', '{"x": 8, "y": 0, "cultura": "milho"}');
	perform teste.igual(r ->> 'ok', 'true', 'planta com a semente guardada mesmo sem moedas');
	perform teste.igual(r ->> 'preco', '0', 'semente guardada não custa');
	perform teste.confere(not (r -> 'transacao' ? 'moedas'), 'a transação com semente guardada não tem moedas');
	f := teste.fazenda('plantio_bia');
	perform teste.igual(f.moedas::text, '2', 'as moedas ficam intactas');
	perform teste.igual(f.sementes ->> 'milho', '0', 'gasta a semente guardada');
	perform teste.igual(f.estatisticas ->> 'sementes_compradas', '2', 'semente guardada não conta como comprada');
	perform teste.igual(teste.op('plantar', '{"x": 12, "y": 0, "cultura": "cenoura"}') ->> 'ok', 'true',
		'semente guardada planta mesmo acima do nível (veio de presente)');

	-- Cliente antigo: a compra de semente ainda é aceita.
	update public.fazendas set moedas = 100 where jogador_id = teste.id('plantio_bia');
	perform teste.igual(teste.op('comprar_semente', '{"cultura": "milho", "quantidade": 2}') ->> 'ok', 'true',
		'comprar_semente de cliente antigo continua aceito');
	perform teste.igual((teste.fazenda('plantio_bia')).sementes ->> 'milho', '2', 'e as sementes ficam guardadas');
end;
$$;
