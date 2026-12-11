-- As regras da fazenda no servidor dão o mesmo resultado que core/farm.gd,
-- com os números de data/.

do $$
declare
	e jsonb;
	r jsonb;
	f public.fazendas;
begin
	perform teste.novo_jogador('ana');
	perform teste.sou('ana');

	-- Fazenda nova
	e := public.entrar(teste.proto());
	perform teste.igual(e #>> '{fazenda,moedas}', '40', 'fazenda nova começa com as moedas iniciais');
	perform teste.igual(e #>> '{fazenda,sementes,milho}', '4', 'fazenda nova começa com 4 sementes de milho');
	perform teste.igual(e #>> '{fazenda,nivel}', '1', 'fazenda nova começa no nível 1');
	perform teste.igual(e #>> '{fazenda,deposito}', '{"x": 16, "y": 0, "nivel": 1}', 'depósito nasce no canto inicial');
	perform teste.igual(e #>> '{fazenda,terrenos}', '["inicial"]', 'fazenda nova só tem o terreno inicial');
	perform teste.igual(e #>> '{fazenda,casas}', '[]', 'fazenda nova não tem tile');
	perform teste.igual(e #>> '{versao}', '2', 'o estado vem no formato de save versão 2 (grade fina)');
	perform teste.confere(e #>> '{jogador,codigo_de_amigo}' ~ '^[A-HJKMNP-Z2-9]{8}$', 'código de amigo tem 8 caracteres sem I, L, O, 0 e 1');

	-- Colocar terra
	r := teste.op('colocar_terra', '{"x": 0, "y": 0}');
	perform teste.igual(r ->> 'ok', 'true', 'coloca terra numa casa livre');
	perform teste.igual(teste.op('colocar_terra', '{"x": 0, "y": 0}') ->> 'motivo', 'casa_ocupada', 'não coloca terra em casa com tile');
	perform teste.igual(teste.op('colocar_terra', '{"x": 396, "y": 0}') ->> 'motivo', 'fora_da_area', 'não coloca terra fora da área');
	perform teste.igual(teste.op('colocar_terra', '{"x": -4, "y": 0}') ->> 'motivo', 'fora_da_area', 'terreno não comprado está fora da área');
	perform teste.igual(teste.op('colocar_terra', '{"x": 20, "y": 4}') ->> 'motivo', 'casa_ocupada', 'não coloca terra debaixo do depósito');
	perform teste.igual(teste.op('colocar_terra', '{"x": 4.0, "y": 0.0}') ->> 'ok', 'true', 'aceita inteiro escrito como 1.0 (Godot)');
	perform teste.igual(teste.op('colocar_terra', '{"x": 1.5, "y": 0}') ->> 'motivo', 'dados_invalidos', 'recusa casa com número quebrado');
	perform teste.igual(teste.op('colocar_terra', '{"x": "a"}') ->> 'motivo', 'dados_invalidos', 'recusa casa que não é número');
	perform teste.igual((teste.fazenda('ana')).tiles_colocados::text, '2', 'conta os tiles colocados');
	perform teste.igual((teste.fazenda('ana')).moedas::text, '40', 'colocar terra não custa moedas');

	-- Plantar
	perform teste.igual(teste.op('plantar', '{"x": 0, "y": 0, "cultura": "jabuticaba"}') ->> 'motivo', 'cultura_desconhecida', 'não planta cultura que não existe');
	perform teste.igual(teste.op('plantar', '{"x": 12, "y": 12, "cultura": "milho"}') ->> 'motivo', 'sem_terra', 'não planta sem tile');
	perform teste.igual(teste.op('plantar', '{"x": 0, "y": 0, "cultura": "cenoura"}') ->> 'motivo', 'nivel_baixo', 'sem semente guardada, não planta cultura acima do nível');
	perform teste.op('arar', '{"x": 0, "y": 0}');
	r := teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}');
	perform teste.igual(r ->> 'ok', 'true', 'planta milho');
	perform teste.igual((teste.fazenda('ana')).sementes ->> 'milho', '3', 'plantar gasta uma semente');
	perform teste.igual(teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}') ->> 'motivo', 'ja_plantado', 'não planta em tile plantado');

	-- Colher
	r := teste.op('colher', '{"x": 0, "y": 0}');
	perform teste.igual(r ->> 'motivo', 'ainda_crescendo', 'não colhe antes da hora');
	perform teste.confere((r ->> 'falta')::numeric between 14 and 15, 'a recusa diz quanto falta');
	perform teste.igual(teste.op('colher', '{"x": 4, "y": 0}') ->> 'motivo', 'nada_plantado', 'não colhe tile vazio');
	perform teste.passar_tempo('ana', 14);
	perform teste.igual(teste.op('colher', '{"x": 0, "y": 0}') ->> 'motivo', 'ainda_crescendo', 'com 14 s de 15 ainda não colhe');
	perform teste.passar_tempo('ana', 1);
	r := teste.op('colher', '{"x": 0, "y": 0}');
	perform teste.igual(r ->> 'ok', 'true', 'colhe quando amadurece');
	perform teste.igual(r ->> 'quantidade', '9', 'um tile de milho rende 9');
	perform teste.igual(r ->> 'xp', '2', 'colher milho rende 2 de XP');
	f := teste.fazenda('ana');
	perform teste.igual(f.colheita ->> 'milho', '9', 'a colheita vai para o depósito');
	perform teste.igual(f.xp::text, '2', 'o XP entra');
	perform teste.igual(teste.op('colher', '{"x": 0, "y": 0}') ->> 'motivo', 'nada_plantado', 'depois de colher o tile volta a ser terra vazia');

	-- Vender
	perform teste.igual(teste.op('vender', '{"cultura": "milho", "quantidade": 99}') ->> 'motivo', 'sem_colheita', 'não vende mais do que tem');
	perform teste.igual(teste.op('vender', '{"cultura": "milho", "quantidade": 0}') ->> 'motivo', 'quantidade_invalida', 'não vende quantidade zero');
	perform teste.igual(teste.op('vender', '{"cultura": "milho", "quantidade": -5}') ->> 'motivo', 'quantidade_invalida', 'não vende quantidade negativa');
	r := teste.op('vender', '{"cultura": "milho", "quantidade": 4}');
	perform teste.igual(r ->> 'valor', '4', 'vender 4 milhos rende 4 moedas');
	perform teste.igual((teste.fazenda('ana')).moedas::text, '44', 'as moedas da venda entram');
	r := teste.op('vender_tudo');
	perform teste.igual(r ->> 'valor', '5', 'vender tudo vende o que sobrou');
	perform teste.igual(r #>> '{itens,milho}', '5', 'vender tudo diz o que vendeu');
	perform teste.igual((teste.fazenda('ana')).moedas::text, '49', 'moedas depois de vender tudo');
	perform teste.igual(teste.op('vender_tudo') ->> 'motivo', 'sem_colheita', 'vender tudo com o depósito vazio é recusado');

	-- Comprar semente
	perform teste.igual(teste.op('comprar_semente', '{"cultura": "cenoura", "quantidade": 1}') ->> 'motivo', 'nivel_baixo', 'cenoura pede nível 3');
	perform teste.igual(teste.op('comprar_semente', '{"cultura": "milho", "quantidade": 0}') ->> 'motivo', 'quantidade_invalida', 'não compra zero sementes');
	r := teste.op('comprar_semente', '{"cultura": "milho", "quantidade": 1000}');
	perform teste.igual(r ->> 'motivo', 'sem_moedas', 'não compra sem moedas');
	perform teste.igual(r ->> 'falta', '4951', 'a recusa diz quantas moedas faltam');
	r := teste.op('comprar_semente', '{"cultura": "milho", "quantidade": 2}');
	perform teste.igual(r ->> 'preco', '10', 'duas sementes de milho custam 10');
	f := teste.fazenda('ana');
	perform teste.igual(f.moedas::text, '39', 'a compra gasta as moedas');
	perform teste.igual(f.sementes ->> 'milho', '5', 'as sementes compradas entram');

	-- Mover e excluir tile, mover o depósito
	perform teste.igual(teste.op('mover_tile', '{"x": 0, "y": 0, "para_x": 16, "para_y": 4}') ->> 'motivo', 'casa_ocupada', 'tile não vai para debaixo do depósito');
	perform teste.igual(teste.op('mover_tile', '{"x": 0, "y": 0, "para_x": 4, "para_y": 0}') ->> 'motivo', 'casa_ocupada', 'tile não vai para casa com tile');
	perform teste.igual(teste.op('mover_tile', '{"x": 12, "y": 12, "para_x": 8, "para_y": 8}') ->> 'motivo', 'sem_terra', 'não move tile que não existe');
	perform teste.igual(teste.op('mover_tile', '{"x": 0, "y": 0, "para_x": 0, "para_y": 36}') ->> 'motivo', 'fora_da_area', 'tile não sai da área');
	perform teste.op('arar', '{"x": 4, "y": 0}');
	perform teste.op('plantar', '{"x": 4, "y": 0, "cultura": "milho"}');
	r := teste.op('mover_tile', '{"x": 4, "y": 0, "para_x": 8, "para_y": 8}');
	perform teste.igual(r ->> 'cultura', 'milho', 'o tile muda de casa com a plantação');
	perform teste.confere(exists (select 1 from public.casas where jogador_id = teste.id('ana') and x = 8 and y = 8 and cultura = 'milho'), 'a plantação foi junto com o tile');
	perform teste.igual(teste.op('mover_deposito', '{"x": 8, "y": 8}') ->> 'motivo', 'casa_ocupada', 'depósito não vai para cima de tile');
	perform teste.igual(teste.op('mover_deposito', '{"x": 20, "y": 20}') ->> 'motivo', 'fora_da_area', 'depósito inteiro precisa caber na área');
	perform teste.igual(teste.op('mover_deposito', '{"x": 0, "y": 16}') ->> 'ok', 'true', 'depósito muda de lugar');
	perform teste.igual(teste.op('colocar_terra', '{"x": 20, "y": 4}') ->> 'ok', 'true', 'a casa antiga do depósito fica livre');
	perform teste.igual(teste.op('remover_tile', '{"x": 8, "y": 8}') ->> 'cultura', 'milho', 'excluir tile leva a plantação junto');
	perform teste.igual(teste.op('remover_tile', '{"x": 8, "y": 8}') ->> 'motivo', 'sem_terra', 'não exclui tile que não existe');
	perform teste.igual((teste.fazenda('ana')).moedas::text, '39', 'mover e excluir não mexem nas moedas');

	-- Curvas de XP e de território (as tabelas de docs/ECONOMIA.md)
	perform teste.igual(
		(select string_agg(privado.xp_para_subir(n)::text, ',' order by n) from generate_series(1, 5) n),
		'120,418,867,1455,2174', 'XP para subir dos níveis 1 a 5');
	perform teste.igual(
		(select string_agg(privado.preco_da_casa(n)::text, ',' order by n) from unnest(array[0, 10, 25, 50, 100]) n),
		'6,15,36,94,309', 'preço da casa com 0, 10, 25, 50 e 100 compradas');
	perform teste.igual(privado.custo_do_terreno(array['inicial'], 'leste')::text,
		'{"casas": 18, "nivel": 2, "moedas": 211}', 'custo do primeiro bloco');
	perform teste.igual(privado.custo_do_terreno(array['inicial', 'leste'], 'sul') ->> 'moedas', '597', 'o segundo bloco continua a curva');
	perform teste.igual(privado.custo_do_terreno(array['inicial', 'leste'], 'sitio_leste') ->> 'nivel', '6', 'bloco do sítio pede o nível do estágio');

	-- Subir de nível
	update public.fazendas set xp = 119 where jogador_id = teste.id('ana');
	perform teste.op('arar', '{"x": 0, "y": 0}');
	perform teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}');
	perform teste.passar_tempo('ana', 15);
	r := teste.op('colher', '{"x": 0, "y": 0}');
	perform teste.igual(r ->> 'niveis_ganhos', '1', 'a colheita que completa o XP sobe um nível');
	f := teste.fazenda('ana');
	perform teste.igual(f.nivel::text || '/' || f.xp::text, '2/1', 'o XP que sobra fica no nível novo');
	update public.fazendas set nivel = 40, xp = 0 where jogador_id = teste.id('ana');
	perform privado.ganhar_xp(teste.id('ana'), 999999);
	f := teste.fazenda('ana');
	perform teste.igual(f.nivel::text, '40', 'o nível não passa do máximo');
	perform teste.igual(f.xp::text, privado.xp_para_subir(40)::text, 'no nível máximo o XP para no teto');

	-- Expansão
	update public.fazendas set nivel = 1, xp = 0, moedas = 1000 where jogador_id = teste.id('ana');
	perform teste.igual(teste.op('comprar_terreno', '{"terreno": "leste"}') ->> 'motivo', 'nivel_baixo', 'a primeira expansão pede nível 2');
	perform teste.igual(teste.op('comprar_terreno', '{"terreno": "lua"}') ->> 'motivo', 'terreno_desconhecido', 'terreno que não existe');
	update public.fazendas set nivel = 2, moedas = 100 where jogador_id = teste.id('ana');
	perform teste.igual(teste.op('comprar_terreno', '{"terreno": "leste"}') ->> 'falta', '111', 'faltam 111 moedas para a primeira expansão');
	update public.fazendas set moedas = 1000 where jogador_id = teste.id('ana');
	r := teste.op('comprar_terreno', '{"terreno": "leste"}');
	perform teste.igual(r ->> 'moedas', '211', 'a primeira expansão custa 211');
	f := teste.fazenda('ana');
	perform teste.igual(f.moedas::text, '789', 'a expansão gasta as moedas');
	perform teste.igual(array_to_string(f.terrenos, ','), 'inicial,leste', 'o terreno entra na área');
	perform teste.igual(teste.op('comprar_terreno', '{"terreno": "leste"}') ->> 'motivo', 'terreno_ja_comprado', 'não compra o mesmo terreno duas vezes');
	perform teste.igual(teste.op('colocar_terra', '{"x": 32, "y": 20}') ->> 'ok', 'true', 'dá para colocar terra no terreno novo');
	perform teste.igual(teste.op('comprar_terreno', '{"terreno": "sitio_leste"}') ->> 'nivel', '6', 'bloco do sítio pede nível 6');
	perform teste.confere(not privado.terreno_encosta(array['leste'], 'oeste'), 'terreno que não divide um lado não encosta');
	perform teste.confere(privado.terreno_encosta(array['inicial'], 'norte'), 'terreno que divide um lado encosta');

	-- Depósito: capacidade e melhoria
	update public.fazendas set colheita = '{"alface": 55}', sementes = '{"abobora": 1, "milho": 5}' where jogador_id = teste.id('ana');
	perform teste.op('arar', '{"x": 0, "y": 0}');
	perform teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}');
	perform teste.passar_tempo('ana', 15);
	r := teste.op('colher', '{"x": 0, "y": 0}');
	perform teste.igual(r ->> 'motivo', 'deposito_cheio', 'colheita que não cabe é recusada inteira');
	perform teste.igual(r ->> 'espaco', '5', 'a recusa diz o espaço que sobra');
	perform teste.confere(exists (select 1 from public.casas where jogador_id = teste.id('ana') and x = 0 and y = 0 and cultura = 'milho'), 'a planta continua madura no tile');
	r := teste.op('melhorar_deposito');
	perform teste.igual(r ->> 'capacidade', '120', 'o nível 2 do depósito cabe 120');
	f := teste.fazenda('ana');
	perform teste.igual(f.moedas::text, '669', 'a melhoria custa 120');
	perform teste.igual(f.deposito_nivel::text, '2', 'o depósito sobe de nível');
	perform teste.igual(teste.op('colher', '{"x": 0, "y": 0}') ->> 'ok', 'true', 'com o depósito maior a colheita cabe');
	update public.fazendas set deposito_nivel = 10 where jogador_id = teste.id('ana');
	perform teste.igual(teste.op('melhorar_deposito') ->> 'motivo', 'deposito_no_maximo', 'depósito no último nível não melhora');
	update public.fazendas set deposito_nivel = 2, moedas = 0 where jogador_id = teste.id('ana');
	perform teste.igual(teste.op('melhorar_deposito') ->> 'falta', '320', 'sem moedas o depósito não melhora');

	-- Histórico e totais
	e := public.estado_da_fazenda(teste.proto());
	perform teste.confere(jsonb_array_length(e #> '{fazenda,historico}') > 10, 'as operações aplicadas entram no histórico');
	perform teste.igual(e #>> '{fazenda,historico,0,tipo}', 'tile', 'o histórico começa pela operação mais antiga');
	perform teste.confere((e #>> '{fazenda,estatisticas,colheitas}')::int = 3, 'os totais da vida da fazenda são contados');
	perform teste.confere(not exists (
		select 1 from jsonb_array_elements(e #> '{fazenda,historico}') h where h ->> 'tipo' is null),
		'toda transação do histórico tem tipo');
	perform teste.igual(teste.op('dancar') ->> 'motivo', 'operacao_desconhecida', 'operação que não existe é recusada');
end;
$$;
