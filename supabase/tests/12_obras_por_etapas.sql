-- Obras por etapas: início da obra, entregas parciais, avanço de uma etapa
-- por vez, benefício só depois de pronta, prédios antigos continuam prontos,
-- repetição de operação e material por achado e por presente.

-- A configuração congelada dos testes não tem obras: este arquivo põe as
-- receitas dele, com números próprios.
select teste.config('construcoes', '{materiais}', '{
	"tabua": {"nome": "Tábua", "moedas": 50, "nivel_minimo": 1},
	"prego": {"nome": "Prego", "moedas": 25, "nivel_minimo": 1},
	"lona": {"nome": "Lona", "moedas": 200, "nivel_minimo": 1},
	"pedra_bruta": {"nome": "Pedra bruta", "moedas": 60, "nivel_minimo": 1},
	"tela": {"nome": "Tela", "moedas": 150, "nivel_minimo": 3}
}'::jsonb);
select teste.config('construcoes', '{achados}', '{"a_cada_colheitas": 4, "materiais": ["tabua", "prego"]}'::jsonb);
select teste.config('social', '{presentes,materiais_por_presente}', '2'::jsonb);

-- Uma fazenda antiga: a banca foi comprada pronta, antes de existirem as obras.
do $$
begin
	perform teste.novo_jogador('obra_velha');
	perform teste.sou('obra_velha');
	perform public.entrar(teste.proto());
	update public.fazendas set moedas = 100000, nivel = 6 where jogador_id = teste.id('obra_velha');
	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "banca"}') ->> 'ok', 'true', 'antes das obras, a banca é comprada pronta');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "banca", "x": 0, "y": 0}') ->> 'ok', 'true', 'e colocada');
	perform teste.op('comprar_objeto', '{"objeto": "galinheiro"}');
end;
$$;

select teste.config('construcoes', '{objetos,banca,obra}', '{"etapas": [
	{"nome": "Armação", "materiais": {"tabua": 10, "prego": 2}},
	{"nome": "Toldo", "materiais": {"lona": 1}}
]}'::jsonb);
select teste.config('construcoes', '{objetos,poco,obra}', '{"etapas": [
	{"nome": "Escavação", "materiais": {"tabua": 2}},
	{"nome": "Pedra", "materiais": {"pedra_bruta": 3}}
]}'::jsonb);
select teste.config('construcoes', '{objetos,galinheiro,obra}', '{"etapas": [
	{"nome": "Estrutura", "materiais": {"tabua": 4}},
	{"nome": "Tela", "materiais": {"tela": 2}}
]}'::jsonb);

-- Partida antiga depois da mudança
do $$
declare
	r jsonb;
	f public.fazendas;
begin
	perform teste.sou('obra_velha');
	f := teste.fazenda('obra_velha');
	perform teste.confere(not (f.objetos -> 0 ? 'obra'), 'a banca antiga continua sem obra: está pronta');
	update public.fazendas set colheita = '{"milho": 100}'::jsonb where jogador_id = teste.id('obra_velha');
	r := teste.op('vender', '{"cultura": "milho", "quantidade": 100}');
	perform teste.igual(r ->> 'valor', (100 * privado.numero(privado.cultura('milho'), '{preco_venda}', 0)::int * 110 / 100)::text,
		'a banca antiga continua dando os 10% na venda');
	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "banca"}') ->> 'motivo', 'precisa_de_obra', 'banca nova não é mais comprada pronta');
	perform teste.igual(teste.op('iniciar_obra', '{"objeto": "banca", "x": 8, "y": 8}') ->> 'motivo', 'limite_atingido', 'a banca antiga conta para o limite');
	-- Guardar e pôr de novo: continua pronta.
	perform teste.igual(teste.op('guardar_objeto', '{"x": 0, "y": 0}') ->> 'ok', 'true', 'prédio pronto pode ser guardado');
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "banca", "x": 4, "y": 4}') ->> 'ok', 'true', 'e posto de volta');
	perform teste.confere(not ((teste.fazenda('obra_velha')).objetos -> 0 ? 'obra'), 'prédio que saiu dos guardados volta pronto');
	-- O galinheiro que já estava guardado é posto pronto e produz.
	perform teste.igual(teste.op('colocar_objeto', '{"objeto": "galinheiro", "x": 8, "y": 12}') ->> 'ok', 'true', 'galinheiro comprado antes das obras é posto pronto');
	update public.fazendas set objetos = jsonb_set(objetos, '{1,desde}', to_jsonb(extract(epoch from now()) - 700))
	where jogador_id = teste.id('obra_velha');
	perform teste.igual(teste.op('coletar_producao', '{"x": 8, "y": 12}') ->> 'quantidade', '1', 'e continua dando ovo');
	perform teste.igual(teste.op('comprar_objeto', '{"objeto": "canteiro"}') ->> 'ok', 'true', 'decoração continua sendo comprada pronta');
	perform teste.igual(teste.op('iniciar_obra', '{"objeto": "canteiro", "x": 20, "y": 20}') ->> 'motivo', 'sem_obra', 'decoração não tem obra');
end;
$$;

-- Obra nova, do início ao fim
do $$
declare
	r jsonb;
	f public.fazendas;
	e jsonb;
	v_preco_do_milho int := privado.numero(privado.cultura('milho'), '{preco_venda}', 0)::int;
begin
	perform teste.novo_jogador('obra_ana');
	perform teste.sou('obra_ana');
	perform public.entrar(teste.proto());
	update public.fazendas set moedas = 500, nivel = 3 where jogador_id = teste.id('obra_ana');

	-- Início da obra
	perform teste.igual(teste.op('iniciar_obra', '{"objeto": "castelo", "x": 0, "y": 0}') ->> 'motivo', 'objeto_desconhecido', 'recusa obra de prédio que não existe');
	perform teste.igual(teste.op('iniciar_obra', '{"objeto": "banca"}') ->> 'motivo', 'dados_invalidos', 'recusa obra sem lugar');
	r := teste.op('iniciar_obra', '{"objeto": "banca", "x": 0, "y": 0}');
	perform teste.igual(r ->> 'motivo', 'nivel_baixo', 'a obra pede o nível do prédio');
	perform teste.igual(r ->> 'nivel', '4', 'e diz qual');
	update public.fazendas set nivel = 6 where jogador_id = teste.id('obra_ana');
	r := teste.op('iniciar_obra', '{"objeto": "banca", "x": 0, "y": 0}');
	perform teste.igual(r ->> 'motivo', 'sem_moedas', 'sem o custo inicial a obra não começa');
	perform teste.igual(r ->> 'falta', '100', 'e diz quanto falta');
	update public.fazendas set moedas = 10000 where jogador_id = teste.id('obra_ana');
	perform teste.igual(teste.op('iniciar_obra', '{"objeto": "banca", "x": 16, "y": 0}') ->> 'motivo', 'casa_ocupada', 'não começa obra em cima do celeiro');
	perform teste.igual(teste.op('iniciar_obra', '{"objeto": "banca", "x": 20, "y": 20}') ->> 'motivo', 'fora_da_area', 'nem saindo da área');
	f := teste.fazenda('obra_ana');
	perform teste.igual(f.moedas::text, '10000', 'lugar recusado não cobra nada');
	perform teste.igual(jsonb_array_length(f.objetos)::text, '0', 'nem reserva espaço');

	r := teste.duas_vezes('obra-inicio-1', 'iniciar_obra', '{"objeto": "banca", "x": 0, "y": 0}', 'iniciar a obra');
	perform teste.igual(r ->> 'moedas', '600', 'o início custa o custo inicial');
	f := teste.fazenda('obra_ana');
	perform teste.igual(f.moedas::text, '9400', 'repetir o início não cobra duas vezes');
	perform teste.igual(jsonb_array_length(f.objetos)::text, '1', 'nem põe dois canteiros de obra');
	perform teste.igual(f.objetos #>> '{0,obra,etapa}', '0', 'a obra começa na primeira etapa');
	perform teste.igual(f.guardados::text, '{}', 'a obra não passa pelos guardados');
	perform teste.igual(teste.op('iniciar_obra', '{"objeto": "banca", "x": 8, "y": 8}') ->> 'motivo', 'limite_atingido', 'a obra em andamento conta para o limite');
	perform teste.igual(teste.op('colocar_terra', '{"x": 4, "y": 0}') ->> 'motivo', 'casa_ocupada', 'a obra reserva as casas dela');

	-- Sem benefício enquanto está em obra
	update public.fazendas set colheita = '{"milho": 300}'::jsonb where jogador_id = teste.id('obra_ana');
	perform teste.igual(teste.op('vender', '{"cultura": "milho", "quantidade": 100}') ->> 'valor', (100 * v_preco_do_milho)::text,
		'banca em obra não dá bônus de venda');
	perform teste.igual(teste.op('guardar_objeto', '{"x": 0, "y": 0}') ->> 'motivo', 'em_obra', 'obra não vai para os guardados');
	perform teste.igual(teste.op('coletar_producao', '{"x": 0, "y": 0}') ->> 'motivo', 'em_obra', 'obra não produz');

	-- Materiais: comprar e entregar em partes
	perform teste.igual(teste.op('entregar_material', '{"x": 0, "y": 0}') ->> 'motivo', 'sem_material', 'sem material não há o que entregar');
	perform teste.igual(teste.op('entregar_material', '{"x": 12, "y": 12}') ->> 'motivo', 'sem_objeto', 'nem onde não há obra');
	perform teste.igual(teste.op('comprar_material', '{"material": "ouro", "quantidade": 1}') ->> 'motivo', 'material_desconhecido', 'recusa material que não existe');
	perform teste.igual(teste.op('comprar_material', '{"material": "tabua", "quantidade": 0}') ->> 'motivo', 'quantidade_invalida', 'recusa quantidade zero');
	perform teste.igual(teste.op('comprar_material', '{"material": "tabua", "quantidade": 100000}') ->> 'motivo', 'quantidade_invalida', 'e quantidade absurda');
	r := teste.duas_vezes('obra-compra-1', 'comprar_material', '{"material": "tabua", "quantidade": 4}', 'comprar material');
	perform teste.igual(r ->> 'moedas', '200', 'quatro tábuas a 50');
	f := teste.fazenda('obra_ana');
	perform teste.igual(f.materiais ->> 'tabua', '4', 'repetir a compra não duplica o material');
	perform teste.igual(f.moedas::text, (9400 + 100 * v_preco_do_milho - 200)::text, 'nem cobra duas vezes');

	r := teste.duas_vezes('obra-entrega-1', 'entregar_material', '{"x": 0, "y": 0, "etapa": 0}', 'entrega parcial');
	perform teste.igual(r #>> '{entregues,tabua}', '4', 'entrega as 4 tábuas que tem');
	perform teste.igual(r ->> 'avancou', 'false', 'a etapa ainda não fecha');
	f := teste.fazenda('obra_ana');
	perform teste.igual(f.objetos #>> '{0,obra,entregue,tabua}', '4', 'a obra guarda o que recebeu, uma vez só');
	perform teste.igual(f.objetos #>> '{0,obra,etapa}', '0', 'e continua na mesma etapa');
	perform teste.igual(privado.quanto(f.materiais, 'tabua')::text, '0', 'as tábuas saíram do jogador uma vez só');
	perform teste.igual(teste.op('entregar_material', '{"x": 0, "y": 0}') ->> 'motivo', 'sem_material', 'sem mais material, nada a entregar');

	-- Sair e voltar: o estado traz a etapa e a entrega parcial.
	e := public.estado_da_fazenda(teste.proto());
	perform teste.igual(e #>> '{fazenda,objetos,0,obra,entregue,tabua}', '4', 'ao voltar, a entrega parcial está lá');
	perform teste.igual(e #>> '{fazenda,objetos,0,obra,etapa}', '0', 'e a etapa também');
	perform teste.confere(e #> '{fazenda}' ? 'materiais', 'o estado traz os materiais do jogador');

	-- Mover a obra não perde nada.
	perform teste.igual(teste.op('mover_objeto', '{"x": 0, "y": 0, "para_x": 0, "para_y": 8, "rot": 0}') ->> 'ok', 'true', 'a obra pode mudar de lugar');
	perform teste.igual((teste.fazenda('obra_ana')).objetos #>> '{0,obra,entregue,tabua}', '4', 'e leva junto o que já recebeu');

	-- O resto da etapa: sobra material, e a obra avança UMA etapa.
	perform teste.op('comprar_material', '{"material": "tabua", "quantidade": 9}');
	perform teste.op('comprar_material', '{"material": "prego", "quantidade": 2}');
	perform teste.op('comprar_material', '{"material": "lona", "quantidade": 1}');
	r := teste.duas_vezes('obra-entrega-2', 'entregar_material', '{"x": 0, "y": 8, "etapa": 0}', 'entrega que fecha a etapa');
	perform teste.igual(r #>> '{entregues,tabua}', '6', 'só entrega as 6 tábuas que faltavam');
	perform teste.igual(r ->> 'avancou', 'true', 'a etapa fecha');
	perform teste.igual(r ->> 'concluida', 'false', 'mas a obra ainda não acabou');
	f := teste.fazenda('obra_ana');
	perform teste.igual(f.objetos #>> '{0,obra,etapa}', '1', 'repetir a entrega não avança duas etapas');
	perform teste.igual(f.objetos #>> '{0,obra,entregue}', '{}', 'a etapa nova começa sem nada entregue');
	perform teste.igual(f.materiais ->> 'tabua', '3', 'as tábuas que sobraram ficam com o jogador');
	perform teste.igual(f.materiais ->> 'lona', '1', 'a lona da etapa seguinte não foi gasta junto');
	-- Uma entrega antiga, da etapa anterior, que ficou na fila do aparelho.
	r := teste.op('entregar_material', '{"x": 0, "y": 8, "etapa": 0}');
	perform teste.igual(r ->> 'motivo', 'etapa_errada', 'entrega pensada para a etapa anterior é recusada');
	perform teste.igual((teste.fazenda('obra_ana')).objetos #>> '{0,obra,etapa}', '1', 'e a obra não anda');
	perform teste.igual(teste.op('vender', '{"cultura": "milho", "quantidade": 100}') ->> 'valor', (100 * v_preco_do_milho)::text,
		'na segunda etapa a banca ainda não dá bônus');

	-- Última etapa: pronta, e o bônus começa.
	r := teste.duas_vezes('obra-entrega-3', 'entregar_material', '{"x": 0, "y": 8, "etapa": 1}', 'entrega que conclui a obra');
	perform teste.igual(r ->> 'concluida', 'true', 'a última etapa conclui a obra');
	f := teste.fazenda('obra_ana');
	perform teste.confere(not (f.objetos -> 0 ? 'obra'), 'o prédio pronto não tem mais obra');
	perform teste.igual(f.estatisticas ->> 'obras_concluidas', '1', 'a obra concluída é contada uma vez');
	perform teste.igual(teste.op('entregar_material', '{"x": 0, "y": 8}') ->> 'motivo', 'obra_concluida', 'prédio pronto não recebe material');
	perform teste.igual(teste.op('vender', '{"cultura": "milho", "quantidade": 100}') ->> 'valor', (100 * v_preco_do_milho * 110 / 100)::text,
		'pronta, a banca dá os 10% na venda');
	perform teste.igual(teste.op('guardar_objeto', '{"x": 0, "y": 8}') ->> 'ok', 'true', 'e pode ser guardada como qualquer prédio');
end;
$$;

-- Poço e galinheiro: quando o benefício começa
do $$
declare
	r jsonb;
	f public.fazendas;
begin
	perform teste.sou('obra_ana');
	update public.fazendas set moedas = 100000, sementes = '{"milho": 10}'::jsonb,
		materiais = '{"tabua": 20, "pedra_bruta": 10, "tela": 5}'::jsonb
	where jogador_id = teste.id('obra_ana');
	perform teste.op('colocar_terra', '{"x": 0, "y": 20}');
	perform teste.op('colocar_terra', '{"x": 4, "y": 20}');

	perform teste.igual(teste.op('iniciar_obra', '{"objeto": "poco", "x": 20, "y": 20}') ->> 'ok', 'true', 'começa a obra do poço');
	r := teste.op('plantar', '{"x": 0, "y": 20, "cultura": "milho"}');
	perform teste.confere((r ->> 'plantado_em')::numeric > extract(epoch from now())::numeric - 0.5, 'poço em obra não adianta o plantio');
	perform teste.igual(teste.op('entregar_material', '{"x": 20, "y": 20}') ->> 'avancou', 'true', 'primeira etapa do poço');
	r := teste.op('entregar_material', '{"x": 20, "y": 20}');
	perform teste.igual(r ->> 'concluida', 'true', 'segunda etapa conclui o poço');
	r := teste.op('plantar', '{"x": 4, "y": 20, "cultura": "milho"}');
	perform teste.confere((r ->> 'plantado_em')::numeric between extract(epoch from now())::numeric - 1.6 and extract(epoch from now())::numeric - 1.4,
		'com o poço pronto, o plantio novo nasce 10% adiantado');
	perform teste.confere((select extract(epoch from plantado_em) from public.casas where jogador_id = teste.id('obra_ana') and x = 0 and y = 20)
		> extract(epoch from now()) - 0.5, 'o que foi plantado antes não é adiantado');

	-- Galinheiro: o tempo do primeiro ovo conta da conclusão.
	perform teste.igual(teste.op('iniciar_obra', '{"objeto": "galinheiro", "x": 8, "y": 0}') ->> 'ok', 'true', 'começa a obra do galinheiro');
	perform teste.op('entregar_material', '{"x": 8, "y": 0}');
	-- Dois dias de obra parada.
	update public.fazendas set objetos = (
		select jsonb_agg(case when o ->> 'tipo' = 'galinheiro' then jsonb_set(o, '{desde}', to_jsonb(extract(epoch from now()) - 172800)) else o end)
		from jsonb_array_elements(objetos) as t(o))
	where jogador_id = teste.id('obra_ana');
	perform teste.igual(teste.op('coletar_producao', '{"x": 8, "y": 0}') ->> 'motivo', 'em_obra', 'galinheiro em obra não dá ovo, por mais que demore');
	r := teste.op('entregar_material', '{"x": 8, "y": 0}');
	perform teste.igual(r ->> 'concluida', 'true', 'o galinheiro fica pronto');
	r := teste.op('coletar_producao', '{"x": 8, "y": 0}');
	perform teste.igual(r ->> 'motivo', 'nada_a_coletar', 'pronto agora, ainda não tem ovo');
	perform teste.confere((r ->> 'falta')::numeric between 599 and 600, 'o primeiro ovo conta da conclusão da obra');
	perform teste.igual(teste.op('iniciar_obra', '{"objeto": "galinheiro", "x": 0, "y": 0}') ->> 'ok', 'true', 'o limite de dois galinheiros deixa começar o segundo');
	perform teste.igual(teste.op('iniciar_obra', '{"objeto": "galinheiro", "x": 0, "y": 8}') ->> 'motivo', 'limite_atingido', 'e recusa o terceiro');
end;
$$;

-- Achado da colheita e presente com material
do $$
declare
	r jsonb;
	n jsonb;
	i int;
begin
	perform teste.novo_jogador('obra_bia');
	perform teste.sou('obra_bia');
	perform public.entrar(teste.proto());
	update public.fazendas set sementes = '{"milho": 20}'::jsonb where jogador_id = teste.id('obra_bia');
	for i in 0 .. 3 loop
		perform teste.op('colocar_terra', jsonb_build_object('x', i * 4, 'y', 20));
		perform teste.op('plantar', jsonb_build_object('x', i * 4, 'y', 20, 'cultura', 'milho'));
	end loop;
	perform teste.passar_tempo('obra_bia', 100000);
	for i in 0 .. 2 loop
		r := teste.op('colher', jsonb_build_object('x', i * 4, 'y', 20));
		perform teste.confere(not (r ? 'achado'), 'colheita ' || (i + 1) || ' não acha material');
	end loop;
	r := teste.duas_vezes('obra-colheita-4', 'colher', '{"x": 12, "y": 20}', 'a colheita do achado');
	perform teste.igual(r ->> 'achado', 'tabua', 'a quarta colheita acha uma tábua');
	perform teste.igual((teste.fazenda('obra_bia')).materiais ->> 'tabua', '1', 'o achado entra uma vez só');

	-- Presente com material junto das sementes.
	perform teste.novo_jogador('obra_caio');
	perform teste.sou('obra_caio');
	perform public.entrar(teste.proto());
	perform public.pedir_amizade((select codigo_de_amigo from public.jogadores where id = teste.id('obra_bia')));
	perform teste.sou('obra_bia');
	perform public.responder_amizade((select id from public.amizades where destinatario = teste.id('obra_bia') limit 1), true);
	perform teste.igual(teste.op('enviar_presente', jsonb_build_object('amigo', teste.id('obra_caio'), 'cultura', 'milho', 'material', 'ouro')) ->> 'motivo',
		'material_desconhecido', 'não presenteia material que não existe');
	perform teste.igual(teste.op('enviar_presente', jsonb_build_object('amigo', teste.id('obra_caio'), 'cultura', 'milho', 'material', 'tela')) ->> 'motivo',
		'nivel_baixo', 'nem material acima do próprio nível');
	r := teste.op('enviar_presente', jsonb_build_object('amigo', teste.id('obra_caio'), 'cultura', 'milho', 'material', 'prego'));
	perform teste.igual(r ->> 'material_quantidade', '2', 'o presente leva 2 unidades do material');
	perform teste.igual((teste.fazenda('obra_bia')).materiais ->> 'tabua', '1', 'presentear não custa material a quem envia');
	perform teste.sou('obra_caio');
	n := public.novidades();
	perform teste.igual(n #>> '{presentes,0,material}', 'prego', 'a caixa mostra o material do presente');
	r := teste.duas_vezes('obra-presente-1', 'receber_presente', jsonb_build_object('presente', n #>> '{presentes,0,id}'), 'receber o presente');
	perform teste.igual((teste.fazenda('obra_caio')).materiais ->> 'prego', '2', 'o material do presente entra uma vez só');
	perform teste.igual(teste.op('receber_presente', jsonb_build_object('presente', n #>> '{presentes,0,id}')) ->> 'motivo', 'presente_ja_recebido',
		'e o mesmo presente não é recebido de novo');

	-- As funções novas ficam fechadas para o cliente.
	set local role authenticated;
	perform teste.barrado('select privado.op_iniciar_obra((select f from public.fazendas f limit 1), ''{}''::jsonb)', 'cliente não chama a regra da obra por fora');
	perform teste.barrado('select privado.achado_da_colheita(auth.uid())', 'nem o achado da colheita');
	perform teste.barrado('update public.fazendas set materiais = ''{"tabua": 999}''::jsonb', 'nem escreve os próprios materiais');
end;
$$;

-- Tira as obras da configuração: os arquivos de teste rodam em ordem e os
-- anteriores não contam com elas.
select teste.config('construcoes', '{objetos,banca}', (select dados #> '{objetos,banca}' from public.config_jogo where chave = 'construcoes') - 'obra');
select teste.config('construcoes', '{objetos,poco}', (select dados #> '{objetos,poco}' from public.config_jogo where chave = 'construcoes') - 'obra');
select teste.config('construcoes', '{objetos,galinheiro}', (select dados #> '{objetos,galinheiro}' from public.config_jogo where chave = 'construcoes') - 'obra');
