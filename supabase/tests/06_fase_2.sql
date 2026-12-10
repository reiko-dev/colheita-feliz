-- Fase 2: território por casa e em bloco, construções, ferramentas, missões,
-- conquistas e a meta coletiva, com os números de data/.

-- Território
do $$
declare
	r jsonb;
	f public.fazendas;
begin
	perform teste.novo_jogador('f2_ana');
	perform teste.sou('f2_ana');
	perform public.entrar(teste.proto());
	update public.fazendas set moedas = 100000 where jogador_id = teste.id('f2_ana');

	perform teste.igual(teste.op('comprar_casa', '{"x": 2, "y": 2}') ->> 'motivo', 'terreno_ja_comprado', 'casa que já é do jogador não está à venda');
	perform teste.igual(teste.op('comprar_casa', '{"x": 8, "y": 0}') ->> 'motivo', 'terreno_distante', 'casa que não encosta na área é recusada');
	perform teste.igual(teste.op('comprar_casa', '{"x": 6, "y": 6}') ->> 'motivo', 'terreno_distante', 'encostar só no canto não basta');
	perform teste.igual(teste.op('comprar_casa', '{"x": 90, "y": 0}') ->> 'motivo', 'fora_do_mapa', 'casa fora do último estágio é fora do mapa');
	perform teste.igual(teste.op('comprar_casa', '{"x": "a"}') ->> 'motivo', 'dados_invalidos', 'casa sem número é recusada');
	r := teste.op('comprar_casa', '{"x": 6, "y": 0}');
	perform teste.igual(r ->> 'motivo', 'nivel_baixo', 'a casa pede o nível do estágio dela');
	perform teste.igual(r ->> 'nivel', '2', 'e diz qual');
	update public.fazendas set nivel = 2, moedas = 5 where jogador_id = teste.id('f2_ana');
	perform teste.igual(teste.op('comprar_casa', '{"x": 6, "y": 0}') ->> 'falta', '1', 'sem moedas, diz quanto falta');
	update public.fazendas set moedas = 100000 where jogador_id = teste.id('f2_ana');
	r := teste.op('comprar_casa', '{"x": 6, "y": 0}');
	perform teste.igual(r ->> 'moedas', '6', 'a primeira casa custa 6');
	f := teste.fazenda('f2_ana');
	perform teste.igual(array_to_string(f.terrenos, ','), 'inicial,casa:6:0', 'a casa avulsa entra na lista de terrenos');
	perform teste.igual(f.moedas::text, '99994', 'a casa gasta as moedas');
	perform teste.igual(teste.op('comprar_casa', '{"x": 6, "y": 0}') ->> 'motivo', 'terreno_ja_comprado', 'não compra a mesma casa duas vezes');
	perform teste.igual(teste.op('colocar_terra', '{"x": 24, "y": 0}') ->> 'ok', 'true', 'a casa comprada aceita tile');
	perform teste.igual(teste.op('comprar_casa', '{"x": 7, "y": 0}') ->> 'ok', 'true', 'a vizinha da comprada passa a estar à venda');
	perform teste.igual(privado.casas_compradas((teste.fazenda('f2_ana')).terrenos)::text, '2', 'duas casas compradas');
	perform teste.igual(teste.op('comprar_casa', '{"x": -1, "y": 3}') ->> 'ok', 'true', 'compra casa em coordenada negativa');

	-- O bloco cobra só o que falta e absorve as avulsas.
	perform teste.igual(privado.custo_do_terreno((teste.fazenda('f2_ana')).terrenos, 'leste') ->> 'casas', '16', 'o bloco desconta as casas que o jogador já tem');
	f := teste.fazenda('f2_ana');
	r := teste.op('comprar_terreno', '{"terreno": "leste"}');
	perform teste.igual(r ->> 'ok', 'true', 'compra o resto do bloco');
	perform teste.igual(r ->> 'moedas', ((privado.preco_de_casas(3, 16) * 85 + 50) / 100)::text, 'pelo preço das 16 casas que faltam, com desconto');
	perform teste.igual(array_to_string((teste.fazenda('f2_ana')).terrenos, ','), 'inicial,casa:-1:3,leste', 'as casas avulsas do bloco saem da lista');
	perform teste.confere(exists (select 1 from public.casas where jogador_id = teste.id('f2_ana') and x = 24 and y = 0), 'o tile da casa avulsa continua lá');
	perform teste.igual((teste.fazenda('f2_ana')).estatisticas ->> 'casas_compradas', '19', 'a estatística conta as casas');
	perform teste.igual(teste.op('comprar_terreno', '{"terreno": "leste"}') ->> 'motivo', 'terreno_ja_comprado', 'não compra o bloco duas vezes');
	perform teste.igual(teste.op('comprar_terreno', '{"terreno": "casa:9:0"}') ->> 'motivo', 'terreno_desconhecido', 'casa não é comprada como bloco');
	perform teste.igual(teste.op('comprar_terreno', '{"terreno": "inicial"}') ->> 'motivo', 'terreno_ja_comprado', 'o terreno inicial já é do jogador');
	perform teste.igual(teste.op('comprar_terreno', '{"terreno": "sitio_leste"}') ->> 'motivo', 'nivel_baixo', 'bloco do sítio pede nível 6');
	perform teste.igual(teste.op('comprar_terreno', '{"terreno": "fazenda_leste"}') ->> 'motivo', 'terreno_distante', 'bloco que não encosta é recusado');

	-- Todas as casas de um bloco compradas uma a uma: o bloco não está mais à venda.
	update public.fazendas set terrenos = terrenos || array(
		select 'casa:' || gx || ':' || gy from generate_series(0, 5) gx, generate_series(6, 8) gy)
	where jogador_id = teste.id('f2_ana');
	perform teste.igual(teste.op('comprar_terreno', '{"terreno": "sul"}') ->> 'motivo', 'terreno_ja_comprado', 'bloco com todas as casas compradas não está mais à venda');

	-- Lista de terrenos adulterada não vira área.
	perform teste.confere(not exists (select 1 from privado.retangulos(array['casa:500:500', 'casa:1:x', 'casa:1'])), 'casa fora do mapa ou mal escrita não vale');
end;
$$;

-- Construções, decorações e ferramentas
do $$
declare
	r jsonb;
	f public.fazendas;
	e jsonb;
begin
	perform teste.novo_jogador('f2_bia');
	perform teste.sou('f2_bia');
	perform public.entrar(teste.proto());
	update public.fazendas set moedas = 100000 where jogador_id = teste.id('f2_bia');

	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "castelo"}') ->> 'motivo', 'objeto_desconhecido', 'recusa objeto que não existe');
	perform teste.igual(teste.op('comprar_objeto', '{}') ->> 'motivo', 'objeto_desconhecido', 'recusa compra sem objeto');
	r := teste.op('comprar_objeto', '{"objeto": "poco"}');
	perform teste.igual(r ->> 'motivo', 'nivel_baixo', 'o poço pede nível');
	perform teste.igual(r ->> 'nivel', '5', 'nível 5');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "poco", "x": 0, "y": 0}') ->> 'motivo', 'sem_objeto', 'não coloca o que não foi comprado');
	update public.fazendas set nivel = 6 where jogador_id = teste.id('f2_bia');
	r := teste.op('comprar_objeto', '{"objeto": "poco"}');
	perform teste.igual(r ->> 'moedas', '900', 'o poço custa 900');
	f := teste.fazenda('f2_bia');
	perform teste.igual(f.guardados ->> 'poco', '1', 'o comprado vai para os guardados');
	perform teste.igual(f.moedas::text, '99100', 'a compra gasta as moedas');
	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "poco"}') ->> 'motivo', 'limite_atingido', 'o limite conta o guardado');

	perform teste.op('colocar_terra', '{"x": 4, "y": 0}');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "poco", "x": 4, "y": 0}') ->> 'motivo', 'casa_ocupada', 'não coloca em cima de tile');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "poco", "x": 24, "y": 0}') ->> 'motivo', 'fora_da_area', 'nem fora da área');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "poco", "x": 16, "y": 0}') ->> 'motivo', 'casa_ocupada', 'nem em cima do celeiro');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "poco", "x": 0, "y": 0, "rot": 5}') ->> 'ok', 'true', 'coloca o poço onde o jogador escolheu');
	f := teste.fazenda('f2_bia');
	perform teste.igual(f.guardados ->> 'poco', '0', 'sai dos guardados');
	perform teste.igual(f.objetos #>> '{0,tipo}', 'poco', 'e fica no terreno');
	perform teste.igual(f.objetos #>> '{0,rot}', '1', 'o giro fica entre 0 e 3');
	perform teste.igual(teste.op('colocar_terra', '{"x": 0, "y": 0}') ->> 'motivo', 'casa_ocupada', 'tile não entra na casa do objeto');
	perform teste.igual(teste.op('mover_tile', '{"x": 4, "y": 0, "para_x": 0, "para_y": 0}') ->> 'motivo', 'casa_ocupada', 'nem movendo');
	perform teste.igual(teste.op('mover_deposito', '{"x": 0, "y": 0}') ->> 'motivo', 'casa_ocupada', 'o celeiro não vai para cima de objeto');

	-- O poço adianta o plantio em 10%.
	r := teste.op('plantar', '{"x": 4, "y": 0, "cultura": "milho"}');
	perform teste.confere((r ->> 'plantado_em')::numeric between extract(epoch from now())::numeric - 1.6 and extract(epoch from now())::numeric - 1.4,
		'com o poço, o milho de 15 s nasce 1,5 s adiantado');
	perform teste.igual((teste.fazenda('f2_bia')).estatisticas ->> 'plantios', '1', 'o plantio é contado');

	-- Galinheiro: 2 x 2, produz, move, gira e guarda.
	perform teste.op('comprar_objeto', '{"objeto": "galinheiro"}');
	perform teste.op('comprar_objeto', '{"objeto": "galinheiro"}');
	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "galinheiro"}') ->> 'motivo', 'limite_atingido', 'o limite de dois galinheiros vale');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "galinheiro", "x": 0, "y": 0}') ->> 'motivo', 'casa_ocupada', 'não cabe em cima do poço');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "galinheiro", "x": 20, "y": 16}') ->> 'motivo', 'fora_da_area', 'nem saindo da área');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "galinheiro", "x": 8, "y": 8}') ->> 'ok', 'true', 'coloca o galinheiro');
	perform teste.igual(teste.op('colocar_terra', '{"x": 12, "y": 12}') ->> 'motivo', 'casa_ocupada', 'ele ocupa as quatro casas');
	r := teste.op('coletar_producao', '{"x": 8, "y": 8}');
	perform teste.igual(r ->> 'motivo', 'nada_a_coletar', 'antes do intervalo não há ovo');
	perform teste.confere((r ->> 'falta')::numeric between 599 and 600, 'a recusa diz quanto falta');
	perform teste.igual(teste.op('coletar_producao', '{"x": 0, "y": 0}') ->> 'motivo', 'nada_a_coletar', 'o poço não produz');
	perform teste.igual(teste.op('coletar_producao', '{"x": 20, "y": 20}') ->> 'motivo', 'sem_objeto', 'casa sem objeto não tem o que recolher');
	-- 21 minutos depois: dois ovos, e o minuto que sobrou continua valendo.
	update public.fazendas set objetos = jsonb_set(objetos, '{1,desde}', to_jsonb(extract(epoch from now()) - 1260))
	where jogador_id = teste.id('f2_bia');
	f := teste.fazenda('f2_bia');
	r := teste.op('coletar_producao', '{"x": 8, "y": 8}');
	perform teste.igual(r ->> 'quantidade', '2', 'dois intervalos, dois ovos');
	perform teste.igual(r ->> 'moedas', '12', 'cada ovo vale 6 moedas');
	perform teste.igual(((teste.fazenda('f2_bia')).moedas - f.moedas)::text, '12', 'as moedas entram');
	perform teste.igual((teste.fazenda('f2_bia')).estatisticas ->> 'producao_coletada', '2', 'a produção é contada');
	perform teste.confere(((teste.fazenda('f2_bia')).objetos #>> '{1,desde}')::numeric between extract(epoch from now())::numeric - 61 and extract(epoch from now())::numeric - 59,
		'o tempo que sobrou continua valendo');
	perform teste.igual(teste.op('coletar_producao', '{"x": 8, "y": 8}') ->> 'motivo', 'nada_a_coletar', 'não recolhe duas vezes');
	update public.fazendas set objetos = jsonb_set(objetos, '{1,desde}', to_jsonb(extract(epoch from now()) - 999999))
	where jogador_id = teste.id('f2_bia');
	perform teste.igual(teste.op('coletar_producao', '{"x": 8, "y": 8}') ->> 'quantidade', '8', 'a produção para no máximo');

	perform teste.igual(teste.op('mover_objeto', '{"x": 8, "y": 8, "para_x": 12, "para_y": 8, "rot": 1}') ->> 'ok', 'true', 'move e gira; as casas dele mesmo não atrapalham');
	perform teste.igual((teste.fazenda('f2_bia')).objetos #>> '{1,x}', '12', 'o objeto mudou de lugar');
	perform teste.igual(teste.op('mover_objeto', '{"x": 12, "y": 8, "para_x": 0, "para_y": 0}') ->> 'motivo', 'casa_ocupada', 'não move para cima de outro objeto');
	perform teste.igual(teste.op('mover_objeto', '{"x": 4, "y": 4, "para_x": 8, "para_y": 8}') ->> 'motivo', 'sem_objeto', 'não move o que não existe');
	perform teste.igual(teste.op('guardar_objeto', '{"x": 12, "y": 8}') ->> 'objeto', 'galinheiro', 'guarda o galinheiro');
	f := teste.fazenda('f2_bia');
	perform teste.igual(f.guardados ->> 'galinheiro', '2', 'ele volta para os guardados');
	perform teste.igual(jsonb_array_length(f.objetos)::text, '1', 'e sai do terreno');
	perform teste.igual(teste.op('guardar_objeto', '{"x": 12, "y": 8}') ->> 'motivo', 'sem_objeto', 'não guarda o que não está no terreno');

	-- A banca dá 10% a mais na venda. Girada, ocupa 1 x 2.
	perform teste.op('comprar_objeto', '{"objeto": "banca"}');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "banca", "x": 0, "y": 8, "rot": 1}') ->> 'ok', 'true', 'coloca a banca girada');
	perform teste.igual(teste.op('colocar_terra', '{"x": 0, "y": 12}') ->> 'motivo', 'casa_ocupada', 'girada, ela ocupa a casa de baixo');
	perform teste.igual(teste.op('colocar_terra', '{"x": 4, "y": 8}') ->> 'ok', 'true', 'e não a do lado');
	update public.fazendas set colheita = '{"milho": 20}' where jogador_id = teste.id('f2_bia');
	perform teste.igual(teste.op('vender', '{"cultura": "milho", "quantidade": 10}') ->> 'valor', '11', '10 milhos rendem 11 com a banca');
	perform teste.igual(teste.op('vender_tudo') ->> 'valor', '11', 'vender tudo também leva o bônus');
	perform teste.op('guardar_objeto', '{"x": 0, "y": 8}');
	update public.fazendas set colheita = '{"milho": 10}' where jogador_id = teste.id('f2_bia');
	perform teste.igual(teste.op('vender_tudo') ->> 'valor', '10', 'guardada, a banca não dá bônus');

	-- Ferramentas
	perform teste.igual(teste.op('comprar_ferramenta', '{"ferramenta": "laser"}') ->> 'motivo', 'ferramenta_desconhecida', 'recusa ferramenta que não existe');
	update public.fazendas set nivel = 2 where jogador_id = teste.id('f2_bia');
	perform teste.igual(teste.op('comprar_ferramenta', '{"ferramenta": "enxada_reforcada"}') ->> 'motivo', 'nivel_baixo', 'a enxada pede nível');
	update public.fazendas set nivel = 3, moedas = 10 where jogador_id = teste.id('f2_bia');
	perform teste.igual(teste.op('comprar_ferramenta', '{"ferramenta": "enxada_reforcada"}') ->> 'falta', '290', 'sem moedas não compra');
	update public.fazendas set moedas = 1000 where jogador_id = teste.id('f2_bia');
	perform teste.igual(teste.op('comprar_ferramenta', '{"ferramenta": "enxada_reforcada"}') ->> 'moedas', '300', 'compra a enxada');
	perform teste.igual(teste.op('comprar_ferramenta', '{"ferramenta": "enxada_reforcada"}') ->> 'motivo', 'ja_tem', 'não compra a mesma duas vezes');
	f := teste.fazenda('f2_bia');
	perform teste.igual(f.ferramentas::text, '["enxada_reforcada"]', 'a ferramenta fica com o jogador');
	perform teste.igual(f.moedas::text, '700', 'e custa uma vez só');

	-- O estado traz tudo no formato do save.
	e := public.estado_da_fazenda(teste.proto());
	perform teste.igual(e #>> '{fazenda,objetos,0,tipo}', 'poco', 'o estado traz os objetos');
	perform teste.igual(e #>> '{fazenda,guardados,galinheiro}', '2', 'os guardados');
	perform teste.igual(e #>> '{fazenda,ferramentas,0}', 'enxada_reforcada', 'as ferramentas');
	perform teste.confere(e #> '{fazenda,missoes,diaria,lista}' is not null and e #> '{fazenda,conquistas}' is not null, 'as missões e as conquistas');
	perform teste.confere(exists (
		select 1 from jsonb_array_elements(e #> '{fazenda,historico}') h where h ->> 'tipo' = 'compra_objeto' and h ->> 'objeto' = 'poco'),
		'a compra entra no histórico');

	-- Operação repetida não vale duas vezes.
	update public.fazendas set moedas = 1000, nivel = 6 where jogador_id = teste.id('f2_bia');
	perform public.aplicar_operacao('f2-rep-1', 'comprar_objeto', '{"objeto": "pedra"}', teste.proto());
	r := public.aplicar_operacao('f2-rep-1', 'comprar_objeto', '{"objeto": "pedra"}', teste.proto());
	perform teste.igual(r ->> 'repetida', 'true', 'a compra reenviada volta como repetida');
	perform teste.igual((teste.fazenda('f2_bia')).guardados ->> 'pedra', '1', 'e o objeto entra uma vez só');
	perform teste.igual((teste.fazenda('f2_bia')).moedas::text, '950', 'cobrado uma vez só');
end;
$$;

-- Períodos: iguais aos de core/missoes.gd
do $$
begin
	perform teste.igual(privado.periodo('diaria', to_timestamp(0)) ->> 'numero', '-1', '0h UTC ainda é o dia anterior no fuso do jogo');
	perform teste.igual(privado.periodo('diaria', to_timestamp(0)) ->> 'fim', '10800', 'e acaba às 3h UTC');
	perform teste.igual(privado.periodo('diaria', to_timestamp(10800)) ->> 'numero', '0', 'às 3h UTC o dia vira');
	perform teste.igual(
		((privado.periodo('semanal', to_timestamp(1796007600)) ->> 'numero')::int - (privado.periodo('semanal', to_timestamp(1796007599)) ->> 'numero')::int)::text,
		'1', 'a semana vira de domingo para segunda');
	perform teste.igual(privado.periodo('semanal', to_timestamp(1796007599)) ->> 'fim', '1796007600', 'o fim da semana é a virada');
	perform teste.igual(privado.periodo('semanal', to_timestamp(1796007600)) ->> 'fim', (1796007600 + 7 * 86400)::text, 'a semana dura sete dias');
	perform teste.igual(privado.periodo('mensal', to_timestamp(1796093999)) ->> 'numero', (2026 * 12 + 10)::text, 'antes da virada ainda é novembro');
	perform teste.igual(privado.periodo('mensal', to_timestamp(1796094000)) ->> 'numero', (2026 * 12 + 11)::text, 'o mês vira no dia 1 do fuso do jogo');
	perform teste.igual(privado.periodo('mensal', to_timestamp(1796093999)) ->> 'fim', '1796094000', 'o fim do mês é o começo do seguinte');
	perform teste.igual(privado.periodo('mensal', to_timestamp(1796094000)) ->> 'fim', (1796094000 + 31 * 86400)::text, 'inclusive em dezembro');
	perform teste.igual(privado.valor_do_par('[10, 2]', 4)::text, '16', 'o valor cresce com o nível');
	perform teste.igual(privado.valor_do_par('[5]', 9)::text, '5', 'par sem crescimento');
	perform teste.igual(privado.valor_do_par('null', 3)::text, '0', 'par que falta vale zero');
end;
$$;

-- Missões e conquistas
do $$
declare
	r jsonb;
	e jsonb;
	f public.fazendas;
	v_m jsonb;
	v_id text;
	v_estat text;
	v_numero bigint;
	v_esperados text;
	v_foto text;
begin
	perform teste.novo_jogador('f2_caio');
	perform teste.sou('f2_caio');
	e := public.entrar(teste.proto());
	perform teste.igual(jsonb_array_length(e #> '{fazenda,missoes,diaria,lista}')::text, '3', 'quem entra já recebe as três diárias');
	perform teste.igual(jsonb_array_length(e #> '{fazenda,missoes,semanal,lista}')::text, '3', 'as três semanais');
	perform teste.igual(jsonb_array_length(e #> '{fazenda,missoes,mensal,lista}')::text, '2', 'e as duas mensais');
	perform teste.igual((teste.fazenda('f2_caio')).revisao::text, '0', 'renovar as missões não gasta a revisão de uma fazenda nova');

	-- A escolha depende só do número do período: os modelos liberados para o
	-- nível 1, a partir da posição (numero x quantidade) mod total.
	v_numero := (e #>> '{fazenda,missoes,diaria,periodo}')::bigint;
	perform teste.igual(v_numero::text, privado.periodo('diaria', now()) ->> 'numero', 'o período é o do relógio do servidor');
	select string_agg(mod.m ->> 'id', ',' order by pos.i) into v_esperados
	from generate_series(0, 2) as pos(i),
		lateral (
			select t.m from (
				select m, row_number() over (order by ordem) - 1 as indice, count(*) over () as total
				from jsonb_array_elements(privado.config('missoes') #> '{periodos,diaria,modelos}') with ordinality as x(m, ordem)
				where privado.numero(m, '{nivel_minimo}', 1) <= 1
			) t where t.indice = (v_numero * 3 + pos.i) % t.total
		) as mod;
	perform teste.igual(
		(select string_agg(x ->> 'id', ',' order by ordem) from jsonb_array_elements(e #> '{fazenda,missoes,diaria,lista}') with ordinality as t(x, ordem)),
		v_esperados, 'as diárias são as que a regra escolhe para o período');
	perform teste.confere(not exists (
		select 1 from jsonb_array_elements(e #> '{fazenda,missoes,diaria,lista}') x where x ->> 'id' in ('rabanete', 'cenoura', 'tomate')),
		'missão de cultura ainda bloqueada não aparece');

	-- Resgate
	v_m := e #> '{fazenda,missoes,diaria,lista,0}';
	v_id := v_m ->> 'id';
	v_estat := v_m ->> 'estatistica';
	r := teste.op('resgatar_missao', jsonb_build_object('periodo', 'diaria', 'missao', v_id));
	perform teste.igual(r ->> 'motivo', 'missao_incompleta', 'não resgata missão incompleta');
	perform teste.igual(r ->> 'falta', v_m ->> 'alvo', 'e diz quanto falta');
	perform teste.igual(teste.op('resgatar_missao', '{"periodo": "diaria", "missao": "fantasma"}') ->> 'motivo', 'missao_desconhecida', 'recusa missão que não está no período');
	perform teste.igual(teste.op('resgatar_missao', '{"periodo": "anual", "missao": "colher"}') ->> 'motivo', 'missao_desconhecida', 'recusa período que não existe');
	-- O cliente não escreve o próprio progresso.
	set local role authenticated;
	perform teste.barrado('update public.fazendas set estatisticas = ''{"colheitas": 9999}''', 'cliente não escreve estatísticas');
	perform teste.barrado('update public.fazendas set missoes = ''{}''', 'cliente não escreve missões');
	reset role;
	update public.fazendas set estatisticas = privado.somar(estatisticas, v_estat, (v_m ->> 'alvo')::bigint + 5)
	where jogador_id = teste.id('f2_caio');
	f := teste.fazenda('f2_caio');
	r := public.aplicar_operacao('f2-missao-1', 'resgatar_missao', jsonb_build_object('periodo', 'diaria', 'missao', v_id), teste.proto());
	perform teste.igual(r ->> 'ok', 'true', 'resgata a missão completa');
	perform teste.igual(r ->> 'moedas', v_m ->> 'moedas', 'com as moedas da missão');
	perform teste.igual(((teste.fazenda('f2_caio')).moedas - f.moedas)::text, v_m ->> 'moedas', 'as moedas entram');
	perform teste.igual((teste.fazenda('f2_caio')).xp::text, v_m ->> 'xp', 'o XP entra');
	v_foto := teste.foto();
	r := public.aplicar_operacao('f2-missao-1', 'resgatar_missao', jsonb_build_object('periodo', 'diaria', 'missao', v_id), teste.proto());
	perform teste.igual(r ->> 'repetida', 'true', 'a mesma operação reenviada volta como repetida');
	perform teste.igual(teste.foto(), v_foto, 'e não muda nada');
	r := teste.op('resgatar_missao', jsonb_build_object('periodo', 'diaria', 'missao', v_id));
	perform teste.igual(r ->> 'motivo', 'ja_resgatada', 'uma operação nova também não resgata de novo');
	perform teste.igual(teste.foto(), v_foto, 'o resgate duplo não muda nada');
	f := teste.fazenda('f2_caio');
	perform teste.igual(f.estatisticas ->> 'missoes_diarias_resgatadas', '1', 'o resgate é contado');
	perform teste.igual(f.missoes #>> '{diaria,lista,0,resgatada}', 'true', 'a missão fica marcada');

	-- Virada do período pelo relógio do servidor: o cliente não escolhe a hora.
	update public.fazendas set
		missoes = jsonb_set(jsonb_set(missoes, '{diaria,periodo}', to_jsonb(v_numero - 1)), '{diaria,fim}', to_jsonb(extract(epoch from now())::bigint - 10)),
		estatisticas = privado.somar(privado.somar(privado.somar(estatisticas, 'colheitas', 500), 'plantios', 500), 'unidades_vendidas', 5000)
	where jogador_id = teste.id('f2_caio');
	r := teste.op('resgatar_missao', jsonb_build_object('periodo', 'diaria', 'missao', (teste.fazenda('f2_caio')).missoes #>> '{diaria,lista,1,id}'));
	perform teste.confere(r ->> 'motivo' in ('missao_incompleta', 'missao_desconhecida'), 'missão de um dia que já virou não é paga com o progresso antigo');
	f := teste.fazenda('f2_caio');
	perform teste.igual(f.missoes #>> '{diaria,periodo}', v_numero::text, 'a operação renovou as missões pelo relógio do servidor');
	perform teste.igual(f.missoes #>> '{diaria,lista,0,resgatada}', 'false', 'as missões novas chegam sem resgate');
	perform teste.igual(f.missoes #>> '{diaria,lista,0,inicio}',
		privado.valor_da_estatistica(f, f.missoes #>> '{diaria,lista,0,estatistica}')::text, 'o progresso recomeça do zero');
	-- Missão vencida não é paga mesmo sem passar pela renovação.
	update public.fazendas set missoes = jsonb_set(missoes, '{semanal,fim}', to_jsonb(extract(epoch from now())::bigint - 10))
	where jogador_id = teste.id('f2_caio');
	f := teste.fazenda('f2_caio');
	perform teste.igual(privado.op_resgatar_missao(f, jsonb_build_object('periodo', 'semanal', 'missao', f.missoes #>> '{semanal,lista,0,id}')) ->> 'motivo',
		'missao_desconhecida', 'período vencido não paga');
	update public.fazendas set missoes = jsonb_set(missoes, '{semanal,fim}', to_jsonb((privado.periodo('semanal', now()) ->> 'fim')::bigint))
	where jogador_id = teste.id('f2_caio');

	-- estado_da_fazenda também renova.
	update public.fazendas set missoes = jsonb_set(missoes, '{mensal,periodo}', '1'::jsonb) where jogador_id = teste.id('f2_caio');
	e := public.estado_da_fazenda(teste.proto());
	perform teste.igual(e #>> '{fazenda,missoes,mensal,periodo}', privado.periodo('mensal', now()) ->> 'numero', 'pedir o estado renova o período vencido');

	-- Missões crescem com o nível de quando o período começou.
	update public.fazendas set nivel = 4, missoes = '{}'::jsonb where jogador_id = teste.id('f2_caio');
	e := public.estado_da_fazenda(teste.proto());
	perform teste.confere((
		select bool_and((x ->> 'alvo')::int = privado.valor_do_par(mod.m -> 'alvo', 4))
		from jsonb_array_elements(e #> '{fazenda,missoes,diaria,lista}') x
		join lateral (select m from jsonb_array_elements(privado.config('missoes') #> '{periodos,diaria,modelos}') m where m ->> 'id' = x ->> 'id') mod on true),
		'o alvo usa o nível do jogador');

	-- Conquistas
	perform teste.igual(teste.op('resgatar_conquista', '{"conquista": "nada"}') ->> 'motivo', 'conquista_desconhecida', 'recusa conquista que não existe');
	update public.fazendas set estatisticas = '{}'::jsonb where jogador_id = teste.id('f2_caio');
	r := teste.op('resgatar_conquista', '{"conquista": "colheitas"}');
	perform teste.igual(r ->> 'motivo', 'missao_incompleta', 'não resgata antes de chegar no alvo');
	perform teste.igual(r ->> 'falta', '10', 'e diz quanto falta');
	update public.fazendas set estatisticas = '{"colheitas": 120}'::jsonb where jogador_id = teste.id('f2_caio');
	f := teste.fazenda('f2_caio');
	r := teste.op('resgatar_conquista', '{"conquista": "colheitas"}');
	perform teste.igual(r ->> 'marco', '1', 'resgata o primeiro marco');
	perform teste.igual(((teste.fazenda('f2_caio')).moedas - f.moedas)::text, '20', 'com as moedas do marco');
	perform teste.igual(teste.op('resgatar_conquista', '{"conquista": "colheitas"}') ->> 'marco', '2', 'o segundo marco já estava alcançado');
	perform teste.igual(teste.op('resgatar_conquista', '{"conquista": "colheitas"}') ->> 'motivo', 'missao_incompleta', 'o terceiro ainda não');
	perform teste.igual((teste.fazenda('f2_caio')).conquistas ->> 'colheitas', '2', 'os marcos resgatados ficam guardados');
	update public.fazendas set conquistas = '{"colheitas": 4}'::jsonb where jogador_id = teste.id('f2_caio');
	perform teste.igual(teste.op('resgatar_conquista', '{"conquista": "colheitas"}') ->> 'motivo', 'conquista_completa', 'conquista completa não paga mais');
	perform teste.igual(teste.op('resgatar_conquista', '{"conquista": "nivel"}') ->> 'motivo', 'missao_incompleta', 'nível 4 ainda não alcança a conquista de nível 5');
	update public.fazendas set nivel = 5 where jogador_id = teste.id('f2_caio');
	perform teste.igual(teste.op('resgatar_conquista', '{"conquista": "nivel"}') ->> 'ok', 'true', 'a conquista de nível olha o nível');
	perform teste.igual(teste.op('resgatar_conquista', '{"conquista": "terras"}') ->> 'falta', '18', 'a de terras olha o tamanho da área');
end;
$$;

-- Meta coletiva da semana
do $$
declare
	r jsonb;
	v_semana int := (privado.periodo('semanal', now()) ->> 'numero')::int;
	v_nome text;
	f public.fazendas;
begin
	foreach v_nome in array array['f2_dora', 'f2_enzo', 'f2_fabi', 'f2_gil'] loop
		perform teste.novo_jogador(v_nome);
		perform teste.sou(v_nome);
		perform public.entrar(teste.proto());
	end loop;

	-- Sozinha: o alvo é o de um participante.
	perform teste.sou('f2_dora');
	r := public.meta_coletiva();
	perform teste.igual(r ->> 'alvo', '600', 'sozinha, o alvo é o de um participante');
	perform teste.igual(r ->> 'total', '0', 'ninguém colheu ainda');
	perform teste.igual(r ->> 'pode_resgatar', 'false', 'sem colher não resgata');
	perform teste.igual(teste.op('resgatar_meta') ->> 'motivo', 'missao_incompleta', 'meta não batida não paga');

	-- A colheita conta para a semana.
	perform teste.op('colocar_terra', '{"x": 0, "y": 0}');
	perform teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}');
	perform teste.passar_tempo('f2_dora', 15);
	perform teste.op('colher', '{"x": 0, "y": 0}');
	perform teste.igual((select unidades::text from public.contribuicoes where jogador_id = teste.id('f2_dora') and semana = v_semana), '9', 'o que foi colhido entra na contribuição da semana');
	perform teste.igual(public.meta_coletiva() ->> 'minha', '9', 'e aparece na meta');

	-- Amigos: dora + enzo (amigo que colheu) + fabi (amiga que não colheu). gil é estranho.
	perform public.pedir_amizade((select codigo_de_amigo from public.jogadores where id = teste.id('f2_enzo')));
	perform public.pedir_amizade((select codigo_de_amigo from public.jogadores where id = teste.id('f2_fabi')));
	perform teste.sou('f2_enzo');
	perform public.responder_amizade((select id from public.amizades where destinatario = teste.id('f2_enzo')), true);
	perform public.definir_apelido('Enzo F2');
	perform teste.sou('f2_fabi');
	perform public.responder_amizade((select id from public.amizades where destinatario = teste.id('f2_fabi')), true);
	insert into public.contribuicoes (jogador_id, semana, unidades) values
		(teste.id('f2_enzo'), v_semana, 1000), (teste.id('f2_gil'), v_semana, 9000), (teste.id('f2_enzo'), v_semana - 1, 7000);

	perform teste.sou('f2_dora');
	r := public.meta_coletiva();
	perform teste.igual(r ->> 'participantes', '2', 'participa quem colheu: o jogador e o amigo ativo');
	perform teste.igual(r ->> 'alvo', '1200', 'o alvo cresce com os participantes');
	perform teste.igual(r ->> 'total', '1009', 'o total soma o jogador e os amigos, só desta semana, sem estranhos');
	perform teste.igual(r #>> '{amigos,0,apelido}', 'Enzo F2', 'a lista mostra o amigo');
	perform teste.igual(r ->> 'moedas', '330', 'a recompensa leva 10% por amigo que colheu junto');
	perform teste.igual(teste.op('resgatar_meta') ->> 'motivo', 'missao_incompleta', 'faltando para o alvo, não paga');

	-- Meta batida, mas quem não ajudou o bastante não leva.
	update public.contribuicoes set unidades = 2000 where jogador_id = teste.id('f2_enzo') and semana = v_semana;
	r := teste.op('resgatar_meta');
	perform teste.igual(r ->> 'motivo', 'contribuicao_baixa', 'quem colheu menos que o mínimo não resgata');
	perform teste.igual(r ->> 'falta', '91', 'e sabe quanto falta');
	update public.contribuicoes set unidades = 100 where jogador_id = teste.id('f2_dora') and semana = v_semana;
	perform teste.igual(public.meta_coletiva() ->> 'pode_resgatar', 'true', 'com o mínimo e a meta batida, pode resgatar');
	f := teste.fazenda('f2_dora');
	r := public.aplicar_operacao('f2-meta-1', 'resgatar_meta', '{}', teste.proto());
	perform teste.igual(r ->> 'ok', 'true', 'resgata a meta da semana');
	perform teste.igual(((teste.fazenda('f2_dora')).moedas - f.moedas)::text, '330', 'as moedas entram');
	perform teste.igual(public.aplicar_operacao('f2-meta-1', 'resgatar_meta', '{}', teste.proto()) ->> 'repetida', 'true', 'a mesma operação não paga de novo');
	perform teste.igual(teste.op('resgatar_meta') ->> 'motivo', 'ja_resgatada', 'nem uma operação nova: uma vez por semana');
	perform teste.igual(((teste.fazenda('f2_dora')).moedas - f.moedas)::text, '330', 'pago uma vez só');
	perform teste.igual(public.meta_coletiva() ->> 'resgatada', 'true', 'a meta aparece como resgatada');

	-- O amigo resgata a dele, com a conta dele.
	perform teste.sou('f2_enzo');
	perform teste.igual(teste.op('resgatar_meta') ->> 'ok', 'true', 'o amigo também resgata');

	-- RLS da tabela nova.
	perform teste.sou('f2_dora');
	set local role authenticated;
	perform teste.igual(teste.linhas('select 1 from public.contribuicoes where semana = ' || v_semana)::text, '2', 'vê a própria contribuição e a do amigo, não a do estranho');
	perform teste.barrado('insert into public.contribuicoes (jogador_id, semana, unidades) values (''' || teste.id('f2_dora') || ''', 1, 99999)', 'cliente não cria contribuição');
	perform teste.barrado('update public.contribuicoes set unidades = 99999', 'cliente não muda contribuição');
	perform teste.barrado('update public.contribuicoes set resgatada = false', 'cliente não desfaz o resgate');
	perform teste.barrado('delete from public.contribuicoes', 'cliente não apaga contribuição');
	reset role;

	-- Regar a planta do amigo conta para as missões.
	perform teste.sou('f2_enzo');
	perform teste.op('colocar_terra', '{"x": 0, "y": 0}');
	perform teste.op('plantar', '{"x": 0, "y": 0, "cultura": "milho"}');
	perform teste.sou('f2_dora');
	perform teste.igual(teste.op('ajudar', jsonb_build_object('dono', teste.id('f2_enzo'), 'x', 0, 'y', 0)) ->> 'ok', 'true', 'rega a planta do amigo');
	perform teste.igual((teste.fazenda('f2_dora')).estatisticas ->> 'ajudas_dadas', '1', 'a rega é contada para as missões');

	-- A visita mostra as construções do amigo.
	update public.fazendas set objetos = '[{"tipo": "poco", "x": 12, "y": 12, "rot": 0, "desde": 0}]' where jogador_id = teste.id('f2_enzo');
	perform teste.igual(public.visitar(teste.id('f2_enzo'), teste.proto()) #>> '{fazenda,objetos,0,tipo}', 'poco', 'a visita mostra as construções');
end;
$$;
