-- Cavalos (20261213010000_cavalos): escovar o cavalo, o garanhão que dá um
-- potrinho a cada `a_cada` escovadas e o potrinho que cresce em rodízio. As
-- mesmas contas de Farm (tests/run_tests.gd, _testar_cavalos).

select teste.config('construcoes', '{objetos,cavalo_t}', '{"nome": "Cavalo", "tipo": "animal", "tamanho": [2, 3],
	"moedas": 10, "nivel_minimo": 1, "limite": 6, "producao": {"intervalo_s": 100, "maximo": 1, "moedas": 7, "xp": 1}}');
select teste.config('construcoes', '{objetos,garanhao_t}', '{"nome": "Garanhão", "tipo": "animal", "tamanho": [2, 3],
	"moedas": 0, "gemas": 5, "nivel_minimo": 1, "limite": 1,
	"producao": {"intervalo_s": 100, "maximo": 1, "moedas": 9, "xp": 1, "filhote": {"tipo": "potro_t", "a_cada": 3}}}');
select teste.config('construcoes', '{objetos,potro_t}', '{"nome": "Potrinho", "tipo": "animal", "tamanho": [2, 3],
	"moedas": 0, "nivel_minimo": 1, "limite": 6, "so_nasce": true,
	"cresce": {"em_s": 500, "xp": 4, "vira": ["cavalo_t", "garanhao_t"]}}');

do $$
declare
	r jsonb;
	f public.fazendas;
	v_moedas bigint;
	v_xp int;
	v_nivel int;
	v_nascidos int := 0;
	i int;
	v_i int;
begin
	perform teste.novo_jogador('cav_lia');
	perform teste.sou('cav_lia');
	perform public.entrar(teste.proto());
	update public.fazendas set moedas = 100000 where jogador_id = teste.id('cav_lia');

	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "potro_t"}') ->> 'motivo', 'so_nasce', 'o potrinho não é vendido');
	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "cavalo_t"}') ->> 'ok', 'true', 'compra o cavalo');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "cavalo_t", "x": 0, "y": 0}') ->> 'ok', 'true', 'põe o cavalo');
	perform teste.igual(teste.op('coletar_producao', '{"x": 0, "y": 0}') ->> 'motivo', 'nada_a_coletar', 'antes do ciclo não escova');
	f := teste.fazenda('cav_lia');
	v_i := (select (o.ordem - 1)::int from jsonb_array_elements(f.objetos) with ordinality o(v, ordem) where o.v ->> 'tipo' = 'cavalo_t');
	update public.fazendas set objetos = jsonb_set(objetos, array[v_i::text, 'desde'], to_jsonb(extract(epoch from now()) - 99999))
	where jogador_id = teste.id('cav_lia');
	v_moedas := (teste.fazenda('cav_lia')).moedas;
	r := teste.op('coletar_producao', '{"x": 0, "y": 0}');
	perform teste.igual(r ->> 'quantidade', '1', 'não acumula: uma escovada por vez');
	perform teste.igual(((teste.fazenda('cav_lia')).moedas - v_moedas)::text, '7', 'escovar rende as moedas');

	-- Garanhão: pago em Gemas, só um, e a cada 3 escovadas nasce um potrinho.
	update public.fazendas set gemas = 3 where jogador_id = teste.id('cav_lia');
	r := teste.op('comprar_objeto', '{"objeto": "garanhao_t"}');
	perform teste.igual(r ->> 'motivo', 'sem_gemas', 'sem Gemas não compra o garanhão');
	perform teste.igual(r ->> 'falta', '2', 'diz quantas Gemas faltam');
	update public.fazendas set gemas = 7 where jogador_id = teste.id('cav_lia');
	v_moedas := (teste.fazenda('cav_lia')).moedas;
	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "garanhao_t"}') ->> 'ok', 'true', 'compra o garanhão com Gemas');
	perform teste.igual((teste.fazenda('cav_lia')).gemas::text, '2', 'desconta as Gemas');
	perform teste.igual(((teste.fazenda('cav_lia')).moedas - v_moedas)::text, '0', 'não mexe nas moedas');
	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "garanhao_t"}') ->> 'motivo', 'limite_atingido', 'só um garanhão');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "garanhao_t", "x": 4, "y": 0}') ->> 'ok', 'true', 'põe o garanhão');
	for i in 1..3 loop
		f := teste.fazenda('cav_lia');
		v_i := (select (o.ordem - 1)::int from jsonb_array_elements(f.objetos) with ordinality o(v, ordem) where o.v ->> 'tipo' = 'garanhao_t');
		update public.fazendas set objetos = jsonb_set(objetos, array[v_i::text, 'desde'], to_jsonb(extract(epoch from now()) - 200))
		where jogador_id = teste.id('cav_lia');
		r := teste.op('coletar_producao', '{"x": 4, "y": 0}');
		perform teste.igual(r ->> 'ok', 'true', 'escova o garanhão ' || i);
		v_nascidos := v_nascidos + coalesce((r ->> 'filhotes')::int, 0);
	end loop;
	perform teste.igual(v_nascidos::text, '1', 'na terceira escovada nasce um potrinho');
	perform teste.igual(r ->> 'filhote', 'potro_t', 'a resposta diz o que nasceu');
	f := teste.fazenda('cav_lia');
	perform teste.igual(f.guardados ->> 'potro_t', '1', 'o potrinho vai para os guardados');
	perform teste.igual(f.estatisticas ->> 'filhotes_de_garanhao_t', '3', 'as escovadas do garanhão são contadas');

	-- O potrinho cresce em rodízio pela lista "vira".
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "potro_t", "x": 8, "y": 0}') ->> 'ok', 'true', 'o potrinho vai para o terreno');
	r := teste.op('coletar_producao', '{"x": 8, "y": 0}');
	perform teste.igual(r ->> 'motivo', 'nada_a_coletar', 'antes de crescer, recusa');
	perform teste.confere((r ->> 'falta')::numeric between 499 and 500, 'e diz quanto falta');
	f := teste.fazenda('cav_lia');
	v_i := (select (o.ordem - 1)::int from jsonb_array_elements(f.objetos) with ordinality o(v, ordem) where o.v ->> 'tipo' = 'potro_t');
	update public.fazendas set objetos = jsonb_set(objetos, array[v_i::text, 'desde'], to_jsonb(extract(epoch from now()) - 600))
	where jogador_id = teste.id('cav_lia');
	v_xp := (teste.fazenda('cav_lia')).xp;
	v_nivel := (teste.fazenda('cav_lia')).nivel;
	r := teste.op('coletar_producao', '{"x": 8, "y": 0}');
	perform teste.igual(r ->> 'cresceu', 'cavalo_t', 'o primeiro potrinho vira o primeiro da lista');
	f := teste.fazenda('cav_lia');
	perform teste.igual(f.objetos #>> array[v_i::text, 'tipo'], 'cavalo_t', 'o objeto no terreno troca de tipo');
	perform teste.confere(f.xp = v_xp + 4 or f.nivel > v_nivel, 'crescer dá o XP');
	perform teste.igual(f.estatisticas ->> 'potros_crescidos', '1', 'o rodízio anda');
	perform teste.igual(teste.op('coletar_producao', '{"x": 8, "y": 0}') ->> 'motivo', 'nada_a_coletar', 'o cavalo novo começa o ciclo do zero');
end;
$$;
