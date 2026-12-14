-- Materiais por Gemas (20261213020000_materiais_por_gemas): material com
-- "gemas" na config cobra Gemas e não mexe nas moedas.

select teste.config('construcoes', '{materiais,tabua_g}', '{"nome": "Tábua", "nome_plural": "Tábuas", "gemas": 2, "nivel_minimo": 1}');

do $$
declare
	r jsonb;
	v_moedas bigint;
begin
	perform teste.novo_jogador('mat_gil');
	perform teste.sou('mat_gil');
	perform public.entrar(teste.proto());
	update public.fazendas set moedas = 1000, gemas = 5 where jogador_id = teste.id('mat_gil');

	r := teste.op('comprar_material', '{"material": "tabua_g", "quantidade": 3}');
	perform teste.igual(r ->> 'motivo', 'sem_gemas', 'sem Gemas não compra material');
	perform teste.igual(r ->> 'falta', '1', 'diz quantas Gemas faltam');
	r := teste.op('comprar_material', '{"material": "tabua_g", "quantidade": 2}');
	perform teste.igual(r ->> 'ok', 'true', 'compra material com Gemas');
	perform teste.igual((teste.fazenda('mat_gil')).gemas::text, '1', 'desconta 2 Gemas por tábua');
	perform teste.igual((teste.fazenda('mat_gil')).moedas::text, '1000', 'não mexe nas moedas');
	perform teste.igual((teste.fazenda('mat_gil')).materiais ->> 'tabua_g', '2', 'a tábua vai para os materiais');
end;
$$;
