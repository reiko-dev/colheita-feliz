-- Migração completa (prévia): com social.migracao.completa, o save do
-- aparelho vale inteiro numa conta vazia, sem os tetos da Fase 1B.

do $$
declare
	v_save jsonb;
	r jsonb;
	f public.fazendas;
begin
	update public.config_jogo set dados = jsonb_set(dados, '{migracao,completa}', 'true') where chave = 'social';

	perform teste.novo_jogador('mc_ana');
	perform teste.sou('mc_ana');
	perform public.entrar(teste.proto());
	f := teste.fazenda('mc_ana');
	v_save := jsonb_build_object(
		'versao', 2,
		'salvo_em', 123,
		'fazenda', jsonb_build_object(
			'moedas', 123456, 'gemas', 999, 'nivel', 8, 'xp', 5,
			'sementes', jsonb_build_object('milho', 300, 'inventada', 9),
			'materiais', jsonb_build_object('tabua', 4, 'inventado', 3),
			'objetos', f.objetos,
			'ferramentas', f.ferramentas,
			'terrenos', jsonb_build_array('inicial'),
			'casas', '[]'::jsonb));

	r := public.migrar_save_local(v_save, teste.proto());
	perform teste.igual(r ->> 'ok', 'true', 'o save migra por inteiro');
	perform teste.igual(r ->> 'completa', 'true', 'e diz que foi a migração completa');
	f := teste.fazenda('mc_ana');
	perform teste.igual(f.moedas::text, '123456', 'as moedas sobem sem o teto de 5.000');
	perform teste.igual(f.nivel::text || '/' || f.xp::text, '8/5', 'o nível sobe');
	perform teste.igual(f.gemas::text, '0', 'as Gemas continuam as do servidor');
	perform teste.igual(f.sementes::text, '{"milho": 300}', 'sementes sem teto, só culturas que existem');
	perform teste.igual(f.materiais::text, '{"tabua": 4}', 'os materiais sobem');
	perform teste.igual(f.save_local_migrado::text, 'true', 'a conta fica migrada');
	perform teste.confere((r #>> '{estado,fazenda,moedas}') = '123456', 'o estado devolvido já tem o save');

	r := public.migrar_save_local(v_save, teste.proto());
	perform teste.igual(r ->> 'repetida', 'true', 'não migra duas vezes');

	-- Conta com progresso não recebe o save, nem completo.
	perform teste.novo_jogador('mc_bia');
	perform teste.sou('mc_bia');
	perform public.entrar(teste.proto());
	update public.fazendas set revisao = 3 where jogador_id = teste.id('mc_bia');
	r := public.migrar_save_local(v_save, teste.proto());
	perform teste.igual(r ->> 'motivo', 'fazenda_em_uso', 'conta com progresso recusa o save');
	perform teste.confere((teste.fazenda('mc_bia')).moedas <> 123456, 'e as moedas não mudam');

	update public.config_jogo set dados = dados #- '{migracao,completa}' where chave = 'social';
end;
$$;
