-- Estábulo (20261214010000_estabulo): o abrigo de animais. Guardar o cavalo
-- lá dentro, escovar todos de uma vez, o potrinho que nasce lá dentro, soltar,
-- subir de nível e o material que o cavalo larga. As mesmas contas de Farm
-- (tests/run_tests.gd, _testar_estabulo).

select teste.config('construcoes', '{materiais,ferradura_t}', '{"nome": "Ferradura", "nome_plural": "Ferraduras", "gemas": 2, "nivel_minimo": 1}');
select teste.config('construcoes', '{objetos,baia_t}', '{"nome": "Cavalo", "tipo": "animal", "tamanho": [2, 3],
	"moedas": 10, "nivel_minimo": 1, "limite": 6,
	"producao": {"intervalo_s": 100, "maximo": 1, "moedas": 7, "xp": 1, "material": {"id": "ferradura_t", "a_cada": 2}}}');
select teste.config('construcoes', '{objetos,baia_garanhao_t}', '{"nome": "Garanhão", "tipo": "animal", "tamanho": [2, 3],
	"moedas": 10, "nivel_minimo": 1, "limite": 1,
	"producao": {"intervalo_s": 100, "maximo": 1, "moedas": 9, "xp": 1, "filhote": {"tipo": "baia_potro_t", "a_cada": 1}}}');
select teste.config('construcoes', '{objetos,baia_potro_t}', '{"nome": "Potrinho", "tipo": "animal", "tamanho": [2, 3],
	"moedas": 0, "nivel_minimo": 1, "limite": 6, "so_nasce": true,
	"cresce": {"em_s": 500, "xp": 4, "vira": ["baia_t"]}}');
select teste.config('construcoes', '{objetos,estabulo_t}', '{"nome": "Estábulo", "tipo": "construcao", "tamanho": [2, 2],
	"moedas": 10, "nivel_minimo": 1, "limite": 1,
	"abrigo": {"aceita": "animal", "niveis": [{"vagas": 2}, {"vagas": 3, "moedas": 50, "materiais": {"ferradura_t": 2}}]}}');
select teste.config('construcoes', '{objetos,banco_t}', '{"nome": "Banco", "tipo": "decoracao", "tamanho": [1, 1], "moedas": 1, "nivel_minimo": 1}');

do $$
declare
	r jsonb;
	f public.fazendas;
	v_moedas bigint;
	v_i int;
begin
	perform teste.novo_jogador('est_ana');
	perform teste.sou('est_ana');
	perform public.entrar(teste.proto());
	update public.fazendas set moedas = 100000 where jogador_id = teste.id('est_ana');

	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "estabulo_t"}') ->> 'ok', 'true', 'compra o estábulo');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "estabulo_t", "x": 0, "y": 0}') ->> 'ok', 'true', 'põe o estábulo');
	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "banco_t"}') ->> 'ok', 'true', 'compra um banco');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "banco_t", "x": 3, "y": 0}') ->> 'ok', 'true', 'põe o banco');
	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "baia_t"}') ->> 'ok', 'true', 'compra um cavalo');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "baia_t", "x": 6, "y": 0}') ->> 'ok', 'true', 'põe o cavalo');
	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "baia_garanhao_t"}') ->> 'ok', 'true', 'compra o garanhão');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "baia_garanhao_t", "x": 9, "y": 0}') ->> 'ok', 'true', 'põe o garanhão');

	-- Guardar no estábulo.
	perform teste.igual(teste.op('guardar_no_abrigo', '{"x": 3, "y": 0, "abrigo_x": 0, "abrigo_y": 0}') ->> 'motivo', 'nao_e_animal', 'banco não entra no estábulo');
	perform teste.igual(teste.op('guardar_no_abrigo', '{"x": 6, "y": 0, "abrigo_x": 3, "abrigo_y": 0}') ->> 'motivo', 'nao_e_abrigo', 'o banco não é abrigo');
	-- O cavalo já tinha meio ciclo andado: continua contando lá dentro.
	f := teste.fazenda('est_ana');
	v_i := (select (o.ordem - 1)::int from jsonb_array_elements(f.objetos) with ordinality o(v, ordem) where o.v ->> 'tipo' = 'baia_t');
	update public.fazendas set objetos = jsonb_set(objetos, array[v_i::text, 'desde'], to_jsonb(extract(epoch from now()) - 60))
	where jogador_id = teste.id('est_ana');
	perform teste.igual(teste.op('guardar_no_abrigo', '{"x": 6, "y": 0, "abrigo_x": 0, "abrigo_y": 0}') ->> 'ok', 'true', 'guarda o cavalo');
	perform teste.igual(teste.op('guardar_no_abrigo', '{"x": 9, "y": 0, "abrigo_x": 0, "abrigo_y": 0}') ->> 'ok', 'true', 'guarda o garanhão');
	f := teste.fazenda('est_ana');
	perform teste.igual(jsonb_array_length(f.objetos)::text, '2', 'os cavalos saem do chão');
	perform teste.igual(jsonb_array_length(f.objetos #> '{0,animais}')::text, '2', 'e ficam dentro do estábulo');
	perform teste.confere((f.objetos #>> '{0,animais,0,desde}')::numeric < extract(epoch from now()) - 59, 'a produção continua de onde estava');
	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "baia_garanhao_t"}') ->> 'motivo', 'limite_atingido', 'o garanhão lá dentro conta no limite');
	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "baia_t"}') ->> 'ok', 'true', 'compra outro cavalo');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "baia_t", "x": 6, "y": 0}') ->> 'ok', 'true', 'põe o outro cavalo');
	perform teste.igual(teste.op('guardar_no_abrigo', '{"x": 6, "y": 0, "abrigo_x": 0, "abrigo_y": 0}') ->> 'motivo', 'abrigo_cheio', 'nível 1 tem 2 vagas');
	perform teste.igual(teste.op('guardar_objeto', '{"x": 0, "y": 0}') ->> 'motivo', 'abrigo_nao_guarda', 'o estábulo não vai para os guardados');

	-- Escovar todos.
	r := teste.op('escovar_abrigo', '{"x": 0, "y": 0}');
	perform teste.igual(r ->> 'motivo', 'nada_a_coletar', 'antes do ciclo não escova');
	perform teste.confere((r ->> 'falta')::numeric between 39 and 41, 'e diz quanto falta para o primeiro');
	update public.fazendas set objetos = jsonb_set(jsonb_set(objetos, '{0,animais,0,desde}', to_jsonb(extract(epoch from now()) - 150)),
		'{0,animais,1,desde}', to_jsonb(extract(epoch from now()) - 150))
	where jogador_id = teste.id('est_ana');
	v_moedas := (teste.fazenda('est_ana')).moedas;
	r := teste.op('escovar_abrigo', '{"x": 0, "y": 0}');
	perform teste.igual(r ->> 'animais', '2', 'escova os dois de uma vez');
	perform teste.igual(r ->> 'moedas', '16', 'soma o que cada um rende');
	perform teste.igual(((teste.fazenda('est_ana')).moedas - v_moedas)::text, '16', 'as moedas entram');
	perform teste.igual(r ->> 'filhote', 'baia_potro_t', 'o garanhão dá um potrinho');
	perform teste.igual(r ->> 'filhotes_nos_guardados', '1', 'sem vaga, o potrinho vai para os guardados');
	f := teste.fazenda('est_ana');
	perform teste.igual(f.guardados ->> 'baia_potro_t', '1', 'o potrinho está nos guardados');
	perform teste.igual(f.estatisticas ->> 'material_de_baia_t', '1', 'a escovada do cavalo é contada para a ferradura');
	perform teste.confere(r -> 'material' is null, 'na primeira escovada não larga ferradura');
	perform teste.igual(teste.op('escovar_abrigo', '{"x": 0, "y": 0}') ->> 'motivo', 'nada_a_coletar', 'os dois recomeçam o ciclo');

	-- Soltar: vai para os guardados.
	perform teste.igual(teste.op('soltar_do_abrigo', '{"x": 0, "y": 0, "indice": 5}') ->> 'motivo', 'sem_objeto', 'índice que não existe');
	r := teste.op('soltar_do_abrigo', '{"x": 0, "y": 0, "indice": 1}');
	perform teste.igual(r ->> 'objeto', 'baia_garanhao_t', 'solta o garanhão');
	f := teste.fazenda('est_ana');
	perform teste.igual(f.guardados ->> 'baia_garanhao_t', '1', 'o garanhão volta para os guardados');
	perform teste.igual(jsonb_array_length(f.objetos #> '{0,animais}')::text, '1', 'e sai do estábulo');

	-- Subir de nível.
	r := teste.op('melhorar_abrigo', '{"x": 0, "y": 0}');
	perform teste.igual(r ->> 'motivo', 'sem_material', 'sem ferraduras não sobe');
	perform teste.igual(r ->> 'falta', '2', 'diz quantas faltam');
	update public.fazendas set materiais = jsonb_build_object('ferradura_t', 3) where jogador_id = teste.id('est_ana');
	v_moedas := (teste.fazenda('est_ana')).moedas;
	r := teste.op('melhorar_abrigo', '{"x": 0, "y": 0}');
	perform teste.igual(r ->> 'nivel', '2', 'sobe para o nível 2');
	f := teste.fazenda('est_ana');
	perform teste.igual((v_moedas - f.moedas)::text, '50', 'cobra as moedas');
	perform teste.igual(f.materiais ->> 'ferradura_t', '1', 'e as ferraduras');
	perform teste.igual(f.objetos #>> '{0,nivel}', '2', 'o estábulo guarda o nível');
	perform teste.igual(teste.op('melhorar_abrigo', '{"x": 0, "y": 0}') ->> 'motivo', 'nivel_maximo', 'não passa do último nível');

	-- Com vaga, o potrinho nasce lá dentro e cresce lá dentro.
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "baia_garanhao_t", "x": 9, "y": 0}') ->> 'ok', 'true', 'solta o garanhão no terreno');
	perform teste.igual(teste.op('guardar_no_abrigo', '{"x": 9, "y": 0, "abrigo_x": 0, "abrigo_y": 0}') ->> 'ok', 'true', 'guarda de novo');
	update public.fazendas set objetos = jsonb_set(jsonb_set(objetos, '{0,animais,0,desde}', to_jsonb(extract(epoch from now()) - 150)),
		'{0,animais,1,desde}', to_jsonb(extract(epoch from now()) - 150))
	where jogador_id = teste.id('est_ana');
	r := teste.op('escovar_abrigo', '{"x": 0, "y": 0}');
	perform teste.igual(r ->> 'material', 'ferradura_t', 'na segunda escovada o cavalo larga uma ferradura');
	perform teste.igual(r ->> 'filhotes_nos_guardados', '0', 'com vaga, o potrinho fica no estábulo');
	f := teste.fazenda('est_ana');
	perform teste.igual(f.materiais ->> 'ferradura_t', '2', 'a ferradura entra nos materiais');
	perform teste.igual(f.objetos #>> '{0,animais,2,tipo}', 'baia_potro_t', 'o potrinho está lá dentro');
	update public.fazendas set objetos = jsonb_set(objetos, '{0,animais,2,desde}', to_jsonb(extract(epoch from now()) - 600))
	where jogador_id = teste.id('est_ana');
	r := teste.op('escovar_abrigo', '{"x": 0, "y": 0}');
	perform teste.igual(r #>> '{cresceram,0}', 'baia_t', 'o potrinho cresce lá dentro');
	perform teste.igual((teste.fazenda('est_ana')).objetos #>> '{0,animais,2,tipo}', 'baia_t', 'e vira cavalo');
	update public.fazendas set objetos = jsonb_set(objetos, '{0,animais,0,desde}', to_jsonb(extract(epoch from now()) - 150))
	where jogador_id = teste.id('est_ana');
	perform teste.duas_vezes('est-escova', 'escovar_abrigo', '{"x": 0, "y": 0}', 'escovar o estábulo');
end;
$$;

-- O modelo colonial usa a etapa da obra como nível.
select teste.config('construcoes', '{objetos,colonial_t}', '{"tipo":"construcao",
	"abrigo":{"aceita":"animal","por_etapa":true,"niveis":[{"vagas":0},{"vagas":5},{"vagas":10},{"vagas":15},{"vagas":20}]}}');
do $$
declare
	f public.fazendas;
begin
	perform teste.novo_jogador('colonial');
	perform teste.sou('colonial');
	perform public.entrar(teste.proto());
	update public.fazendas set objetos='[{"tipo":"colonial_t","x":0,"y":0,"obra":{"etapa":0}},{"tipo":"baia_t","x":8,"y":0}]'
	where jogador_id=teste.id('colonial');
	perform teste.igual(teste.op('guardar_no_abrigo','{"x":8,"y":0,"abrigo_x":0,"abrigo_y":0}')->>'motivo','em_obra','fundação sem vagas');
	update public.fazendas set objetos=jsonb_set(objetos,'{0,obra,etapa}','1') where jogador_id=teste.id('colonial');
	perform teste.igual(teste.op('guardar_no_abrigo','{"x":8,"y":0,"abrigo_x":0,"abrigo_y":0}')->>'ok','true','estrutura permite guardar');
	select * into f from public.fazendas where jogador_id=teste.id('colonial');
	perform teste.igual(privado.vagas_do_abrigo(f.objetos->0)::text,'5','estrutura com cinco vagas');
	perform teste.igual(privado.vagas_do_abrigo((f.objetos->0)-'obra')::text,'20','obra pronta com vinte vagas');
end;
$$;
