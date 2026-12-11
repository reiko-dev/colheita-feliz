-- Cercas modulares (20261211080000_cercas): peças nas arestas da grade de
-- 0,5 m, as mesmas regras de Farm.motivo_da_cerca, XP na compra, limite,
-- estado e o save do aparelho.

select teste.config('construcoes', '{objetos,cerca_branca}', '{"nome": "Cerca branca", "tipo": "cerca",
	"cerca": {"modelo": "branca", "conexao": "branca", "comprimento": 4, "postes_a_cada": 1, "colisao": true},
	"moedas": 150, "xp": 5, "nivel_minimo": 1, "limite": 400}');
select teste.config('construcoes', '{objetos,cerca_azul}', '{"nome": "Cerca azul", "tipo": "cerca",
	"cerca": {"modelo": "azul", "conexao": "azul", "comprimento": 4},
	"moedas": 300, "xp": 5, "nivel_minimo": 1, "limite": 400}');

do $$
declare
	r jsonb;
	f public.fazendas;
	v_xp int;
	v_nivel int;
begin
	perform teste.novo_jogador('cerca_caio');
	perform teste.sou('cerca_caio');
	perform public.entrar(teste.proto());
	update public.fazendas set moedas = 100000 where jogador_id = teste.id('cerca_caio');
	f := teste.fazenda('cerca_caio');
	v_xp := f.xp;
	v_nivel := f.nivel;
	perform teste.igual(f.cercas::text, '[]', 'a fazenda nasce sem cercas');

	-- Compra: moedas, guardados e XP.
	r := teste.op('comprar_objeto', '{"objeto": "cerca_branca"}');
	perform teste.igual(r ->> 'ok', 'true', 'compra a cerca');
	perform teste.igual(r ->> 'xp', '5', 'a compra da cerca devolve o XP');
	f := teste.fazenda('cerca_caio');
	perform teste.igual(f.moedas::text, '99850', 'a cerca custa 150');
	perform teste.igual(f.guardados ->> 'cerca_branca', '1', 'a cerca comprada fica guardada');
	perform teste.confere(f.xp = v_xp + 5 or f.nivel > v_nivel, 'a compra da cerca dá 5 de XP');
	r := teste.op('comprar_objeto', '{"objeto": "pedra"}');
	perform teste.igual(coalesce(r ->> 'xp', '0'), '0', 'construção sem "xp" não dá XP na compra');

	-- Colocar.
	r := teste.op('colocar_cerca', '{"objeto": "cerca_branca", "x": 0, "y": 8, "eixo": 0}');
	perform teste.igual(r ->> 'ok', 'true', 'põe a cerca numa aresta livre');
	f := teste.fazenda('cerca_caio');
	perform teste.igual(jsonb_array_length(f.cercas)::text, '1', 'a cerca fica na fazenda');
	perform teste.igual(f.cercas #>> '{0,eixo}', '0', 'guarda o eixo');
	perform teste.igual(f.guardados ->> 'cerca_branca', '0', 'sai dos guardados');
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_branca", "x": 0, "y": 12, "eixo": 0}') ->> 'motivo',
		'sem_objeto', 'sem cerca guardada não põe');
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "pedra", "x": 0, "y": 12, "eixo": 0}') ->> 'motivo',
		'nao_e_cerca', 'só cerca vai pelo colocar_cerca');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "cerca_branca", "x": 0, "y": 12}') ->> 'motivo',
		'nao_e_cerca', 'cerca não vai pelo colocar_objeto');
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_branca", "x": 0, "y": 12}') ->> 'motivo',
		'dados_invalidos', 'sem eixo é inválido');

	for i in 1 .. 8 loop
		perform teste.op('comprar_objeto', '{"objeto": "cerca_branca"}');
	end loop;

	-- Arestas repetidas, inteiras ou em parte.
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_branca", "x": 0, "y": 8, "eixo": 0}') ->> 'motivo',
		'casa_ocupada', 'não repete a mesma peça');
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_branca", "x": 2, "y": 8, "eixo": 0}') ->> 'motivo',
		'casa_ocupada', 'não sobrepõe parte de outra peça');

	-- Encaixe do mesmo modelo: emenda na ponta e esquina no mesmo nó.
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_branca", "x": 4, "y": 8, "eixo": 0}') ->> 'ok',
		'true', 'emenda na ponta (o nó é dividido)');
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_branca", "x": 4, "y": 8, "eixo": 1}') ->> 'ok',
		'true', 'T no nó do meio');

	-- Modelos diferentes não dividem nó.
	perform teste.op('comprar_objeto', '{"objeto": "cerca_azul"}');
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_azul", "x": 8, "y": 8, "eixo": 1}') ->> 'motivo',
		'cerca_de_outro_modelo', 'cerca de outro modelo não encosta no nó');
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_azul", "x": 8, "y": 4, "eixo": 1}') ->> 'motivo',
		'cerca_de_outro_modelo', 'nem pela ponta de cima');
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_azul", "x": 9, "y": 9, "eixo": 1}') ->> 'ok',
		'true', 'cerca de outro modelo longe põe');

	-- Canteiro: na borda pode, por dentro não; e canteiro não nasce cortado.
	perform teste.igual(teste.op('colocar_terra', '{"x": 0, "y": 0}') ->> 'ok', 'true', 'canteiro no canto');
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_branca", "x": 0, "y": 2, "eixo": 0}') ->> 'motivo',
		'casa_ocupada', 'cerca não corta canteiro por dentro');
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_branca", "x": 2, "y": 0, "eixo": 1}') ->> 'motivo',
		'casa_ocupada', 'nem na vertical');
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_branca", "x": 0, "y": 4, "eixo": 0}') ->> 'ok',
		'true', 'cerca na borda do canteiro');
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_branca", "x": 4, "y": 0, "eixo": 1}') ->> 'ok',
		'true', 'cerca na lateral do canteiro');
	perform teste.igual(teste.op('colocar_terra', '{"x": 0, "y": 6}') ->> 'motivo', 'casa_ocupada',
		'canteiro não nasce com cerca passando por dentro');
	perform teste.igual(teste.op('mover_tile', '{"x": 0, "y": 0, "para_x": 0, "para_y": 6}') ->> 'motivo', 'casa_ocupada',
		'canteiro não vai para cima de uma cerca');

	-- Depósito (canto 16,0, 8×8): borda pode, dentro não.
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_branca", "x": 16, "y": 4, "eixo": 0}') ->> 'motivo',
		'casa_ocupada', 'cerca não corta o depósito');
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_branca", "x": 16, "y": 8, "eixo": 0}') ->> 'ok',
		'true', 'cerca na frente do depósito');

	-- Área: pelo menos um lado dentro.
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_branca", "x": -8, "y": 0, "eixo": 0}') ->> 'motivo',
		'fora_da_area', 'cerca fora da área');
	perform teste.igual(teste.op('colocar_cerca', '{"objeto": "cerca_branca", "x": 0, "y": 12, "eixo": 1}') ->> 'ok',
		'true', 'cerca no limite da área (um lado dentro)');

	-- Mover e girar.
	perform teste.igual(teste.op('mover_cerca', '{"x": 4, "y": 8, "eixo": 1, "para_x": 12, "para_y": 16, "para_eixo": 0}') ->> 'ok',
		'true', 'move e gira a cerca');
	perform teste.confere(privado.indice_da_cerca((teste.fazenda('cerca_caio')).cercas, 12, 16, 0) is not null, 'a cerca mudou de lugar');
	perform teste.igual(teste.op('mover_cerca', '{"x": 4, "y": 8, "eixo": 1, "para_x": 12, "para_y": 20, "para_eixo": 0}') ->> 'motivo',
		'sem_objeto', 'mover cerca que não existe');
	perform teste.igual(teste.op('mover_cerca', '{"x": 12, "y": 16, "eixo": 0, "para_x": 0, "para_y": 8, "para_eixo": 0}') ->> 'motivo',
		'casa_ocupada', 'não move para cima de outra');
	perform teste.igual(teste.op('mover_cerca', '{"x": 12, "y": 16, "eixo": 0, "para_x": 13, "para_y": 16, "para_eixo": 0}') ->> 'ok',
		'true', 'move por cima do próprio lugar');

	-- Guardar.
	f := teste.fazenda('cerca_caio');
	r := teste.op('guardar_cerca', '{"x": 13, "y": 16, "eixo": 0}');
	perform teste.igual(r ->> 'objeto', 'cerca_branca', 'guarda a cerca');
	perform teste.igual((jsonb_array_length((teste.fazenda('cerca_caio')).cercas))::text,
		(jsonb_array_length(f.cercas) - 1)::text, 'a cerca sai do terreno');
	perform teste.igual(((teste.fazenda('cerca_caio')).guardados ->> 'cerca_branca'),
		((f.guardados ->> 'cerca_branca')::int + 1)::text, 'e volta para os guardados');
	perform teste.igual(teste.op('guardar_cerca', '{"x": 13, "y": 16, "eixo": 0}') ->> 'motivo', 'sem_objeto',
		'guardar de novo não acha');

	-- Estado.
	r := public.estado_da_fazenda(teste.proto());
	perform teste.igual(jsonb_array_length(r #> '{fazenda,cercas}')::text,
		jsonb_array_length((teste.fazenda('cerca_caio')).cercas)::text, 'o estado leva as cercas');

	-- Limite conta as colocadas.
	f := teste.fazenda('cerca_caio');
	perform teste.config('construcoes', '{objetos,cerca_branca,limite}',
		to_jsonb(privado.quantos_tem(f, 'cerca_branca')));
	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "cerca_branca"}') ->> 'motivo', 'limite_atingido',
		'o limite conta as cercas colocadas e guardadas');
	perform teste.config('construcoes', '{objetos,cerca_branca,limite}', '400');

	-- Save do aparelho: as cercas voltam guardadas.
	f := teste.fazenda('cerca_caio');
	perform teste.confere(privado.guardar_cercas_do_save(teste.id('cerca_caio'),
		'[{"tipo": "cerca_branca", "x": 0, "y": 0, "eixo": 0}, {"tipo": "cerca_branca", "x": 4, "y": 0, "eixo": 0}, {"tipo": "pedra"}]'),
		'guarda as cercas do save');
	perform teste.igual(((teste.fazenda('cerca_caio')).guardados ->> 'cerca_branca'),
		((f.guardados ->> 'cerca_branca')::int + 2)::text, 'duas cercas do save viram guardadas');
	perform teste.igual(((teste.fazenda('cerca_caio')).guardados ->> 'pedra'), f.guardados ->> 'pedra',
		'o que não é cerca não entra');
end;
$$;
