-- Molduras do perfil (20261211230000_molduras): a inicial de todos, equipar
-- só o que tem, a moldura do marco da conquista, a do evento e a do 1º lugar
-- quando a Season fecha.

select teste.config('jogo', '{molduras}', '{"catalogo": ["iniciante", "colheita", "natal", "lenda"],
	"inicial": "iniciante", "primeiro_no_ranking": "lenda", "eventos": []}');
select teste.config('missoes', '{conquistas,0,marcos,0,moldura}', '"colheita"');

do $$
declare
	r jsonb;
	e jsonb;
	v_season public.seasons;
begin
	perform teste.igual(privado.config('missoes') #>> '{conquistas,0,id}', 'colheitas', 'a primeira conquista é a de colher');

	perform teste.novo_jogador('mol_ana');
	perform teste.novo_jogador('mol_bia');
	perform teste.novo_jogador('mol_caio');
	perform teste.sou('mol_ana');
	e := public.entrar(teste.proto());
	perform teste.igual(e #>> '{jogador,molduras}', '["iniciante"]', 'o jogador começa só com a Iniciante');
	perform teste.igual(e #>> '{jogador,moldura}', 'iniciante', 'e com ela equipada');
	perform teste.igual(public.definir_moldura('lenda') ->> 'motivo', 'moldura_desconhecida', 'não equipa moldura que não tem');
	perform teste.igual(public.definir_moldura('rainha') ->> 'motivo', 'moldura_desconhecida', 'nem moldura que não existe');
	perform teste.igual(public.definir_moldura('iniciante') ->> 'ok', 'true', 'equipa a que tem');
	perform teste.igual(privado.cartao_do_jogador(teste.id('mol_ana')) ->> 'moldura', 'iniciante', 'o cartão do jogador leva a moldura');

	-- Conquista: o primeiro marco de colher traz a Colheita.
	update public.fazendas set estatisticas = '{"colheitas": 15}'::jsonb where jogador_id = teste.id('mol_ana');
	r := teste.op('resgatar_conquista', '{"conquista": "colheitas"}');
	perform teste.igual(r ->> 'marco', '1', 'resgata o primeiro marco de colher');
	perform teste.igual(r ->> 'moldura', 'colheita', 'e diz que ganhou a moldura Colheita');
	perform teste.igual(public.estado_da_fazenda(teste.proto()) #>> '{jogador,molduras}', '["iniciante", "colheita"]', 'a Colheita entra na coleção');
	perform teste.igual(public.definir_moldura('colheita') ->> 'ok', 'true', 'e pode ser equipada');
	perform teste.igual(public.estado_da_fazenda(teste.proto()) #>> '{jogador,moldura}', 'colheita', 'o estado mostra a equipada');
	perform teste.igual(privado.cartao_do_jogador(teste.id('mol_ana')) ->> 'moldura', 'colheita', 'e quem visita vê a Colheita');
	perform teste.igual((select count(*)::text from public.molduras_do_jogador where jogador_id = teste.id('mol_ana')), '1', 'ganha uma vez só');
	perform teste.igual((select origem from public.molduras_do_jogador where jogador_id = teste.id('mol_ana')), 'conquista:colheitas', 'e guarda de onde veio');

	-- Evento: quem entra durante a janela ganha a moldura do evento.
	perform teste.config('jogo', '{molduras,eventos}', jsonb_build_array(jsonb_build_object('moldura', 'natal',
		'de', to_char(now() - interval '1 day', 'YYYY-MM-DD"T"HH24:MI:SSOF'), 'ate', to_char(now() + interval '1 day', 'YYYY-MM-DD"T"HH24:MI:SSOF'))));
	perform teste.sou('mol_bia');
	e := public.entrar(teste.proto());
	perform teste.igual(e #>> '{jogador,molduras}', '["iniciante", "natal"]', 'entrar durante o evento de Natal dá a moldura Natal');
	perform teste.config('jogo', '{molduras,eventos}', '[{"moldura": "natal", "de": "2020-12-20T00:00:00-05:00", "ate": "2021-01-07T00:00:00-05:00"}]');
	perform teste.sou('mol_caio');
	e := public.entrar(teste.proto());
	perform teste.igual(e #>> '{jogador,molduras}', '["iniciante"]', 'fora da janela do evento não dá');
	perform teste.config('jogo', '{molduras,eventos}', '[{"moldura": "natal", "de": "data ruim", "ate": "outra"}]');
	perform teste.igual(public.estado_da_fazenda(teste.proto()) #>> '{jogador,moldura}', 'iniciante', 'data mal escrita no evento não derruba a entrada');

	-- Equipada que o jogador perdeu volta à inicial.
	update public.jogadores set moldura = 'lenda' where id = teste.id('mol_caio');
	perform teste.igual(public.estado_da_fazenda(teste.proto()) #>> '{jogador,moldura}', 'iniciante', 'moldura equipada que o jogador não tem vira a inicial');

	-- Itens entregues com "moldura".
	perform privado.entregar(teste.id('mol_caio'), '{"moedas": 1, "moldura": "natal"}', 'teste');
	perform teste.confere(privado.molduras_de(teste.id('mol_caio')) ? 'natal', 'uma entrega com "moldura" dá a moldura');
	perform privado.entregar(teste.id('mol_caio'), '{"moldura": "coroa"}', 'teste');
	perform teste.confere(not privado.molduras_de(teste.id('mol_caio')) ? 'coroa', 'moldura fora do catálogo não é entregue');

	-- Fim da Season: o 1º da Season e o 1º de cada ranking geral ganham a Lenda.
	-- O teste da Season apagou as Seasons e os temas: abre uma à mão.
	insert into public.seasons (numero, tema, nome, comeca_em, termina_em)
	values (90, 'teste', 'Season das Molduras', now() - interval '1 day', now() + interval '29 days');
	v_season := privado.season_atual();
	perform teste.igual(v_season.numero::text, '90', 'há uma Season valendo');
	perform privado.pontuar_season(teste.id('mol_ana'), 900000000);
	perform privado.pontuar_season(teste.id('mol_bia'), 10);
	perform privado.pontuar(teste.id('mol_caio'), 'tiles', 'geral', 900000000, false);
	update public.seasons set termina_em = now() - interval '1 second' where numero = v_season.numero;
	perform teste.confere(privado.encerrar_seasons() >= 1, 'a Season fecha');
	perform teste.confere(privado.molduras_de(teste.id('mol_ana')) ? 'lenda', 'o 1º da Season ganha a Lenda');
	perform teste.confere(privado.molduras_de(teste.id('mol_caio')) ? 'lenda', 'o 1º de um ranking geral também');
	perform teste.confere(not privado.molduras_de(teste.id('mol_bia')) ? 'lenda', 'quem não ficou em 1º não ganha');
	perform teste.sou('mol_ana');
	perform teste.igual(public.definir_moldura('lenda') ->> 'ok', 'true', 'a Lenda ganha pode ser equipada');
end;
$$;
