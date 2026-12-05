-- Verba de teste: só quem está na lista de testadores ganha.

do $$
declare
	r jsonb;
	v_moedas bigint;
	v_gemas bigint;
	v_nivel int;
	v_revisao bigint;
begin
	perform teste.novo_jogador('vt_ana');
	perform teste.novo_jogador('vt_bia');
	update auth.users set email = 'Ana@Exemplo.com', is_anonymous = false where id = teste.id('vt_ana');

	-- Quem não é testador não ganha nada.
	perform teste.sou('vt_ana');
	set local role authenticated;
	perform public.entrar();
	r := public.sou_testador();
	perform teste.igual(r ->> 'testador', 'false', 'jogador comum não é testador');
	r := public.verba_de_teste('moedas');
	perform teste.igual(r ->> 'motivo', 'nao_e_testador', 'jogador comum é recusado');
	perform teste.barrado('select 1 from privado.testadores', 'o cliente não lê a lista de testadores');
	perform teste.barrado('insert into privado.testadores (jogador_id) values (auth.uid())', 'o cliente não se põe na lista');
	perform teste.barrado('select privado.liberar_testador(''ana@exemplo.com'')', 'o cliente não chama liberar_testador');
	reset role;

	-- Liberado pelo e-mail (sem diferença de maiúsculas).
	r := to_jsonb(privado.liberar_testador('ana@exemplo.com', 'teste'));
	perform teste.confere(r #>> '{}' like 'Liberado até%', 'liberar pelo e-mail funciona');
	perform teste.confere(privado.liberar_testador('ninguem@exemplo.com') like 'Ninguém encontrado%', 'e-mail desconhecido avisa');

	perform teste.sou('vt_ana');
	set local role authenticated;
	r := public.sou_testador();
	perform teste.igual(r ->> 'testador', 'true', 'testador liberado se vê como testador');
	select moedas, gemas, nivel, revisao into v_moedas, v_gemas, v_nivel, v_revisao from public.fazendas where jogador_id = teste.id('vt_ana');

	r := public.verba_de_teste('moedas');
	perform teste.igual(r ->> 'ok', 'true', 'o pacote de moedas é aceito');
	perform teste.igual((select moedas from public.fazendas where jogador_id = teste.id('vt_ana'))::text,
		(v_moedas + 1000000)::text, 'ganha 1 milhão de moedas');
	perform teste.confere((r ->> 'revisao')::bigint > v_revisao, 'a revisão sobe, para o jogo buscar o estado');

	r := public.verba_de_teste('gemas');
	perform teste.igual((select gemas from public.fazendas where jogador_id = teste.id('vt_ana'))::text,
		(v_gemas + 10000)::text, 'ganha 10 mil Gemas');
	perform teste.confere(exists (select 1 from public.gemas_movimentos
		where jogador_id = teste.id('vt_ana') and origem = 'teste' and quantidade = 10000), 'as Gemas de teste ficam no livro com origem teste');

	r := public.verba_de_teste('nivel');
	perform teste.igual((select nivel from public.fazendas where jogador_id = teste.id('vt_ana'))::text,
		(v_nivel + 1)::text, 'o pacote de nível sobe exatamente um nível');

	r := public.verba_de_teste('tudo');
	perform teste.igual(r ->> 'motivo', 'pacote_invalido', 'pacote desconhecido é recusado');
	reset role;

	-- Pelo código de amigo, e a liberação vence.
	perform privado.liberar_testador(lower((select codigo_de_amigo from public.jogadores where id = teste.id('vt_ana'))));
	perform teste.sou('vt_bia');
	set local role authenticated;
	perform public.entrar();
	reset role;
	perform teste.confere(privado.liberar_testador((select codigo_de_amigo from public.jogadores where id = teste.id('vt_bia'))) like 'Liberado%',
		'liberar pelo código de amigo funciona');
	update privado.testadores set ate = now() - interval '1 second' where jogador_id = teste.id('vt_bia');
	perform teste.sou('vt_bia');
	set local role authenticated;
	r := public.verba_de_teste('moedas');
	perform teste.igual(r ->> 'motivo', 'nao_e_testador', 'liberação vencida não dá mais nada');
	perform teste.igual(public.sou_testador() ->> 'testador', 'false', 'liberação vencida esconde o botão');
	reset role;

	perform teste.igual(privado.tirar_testador('ANA@exemplo.com'), 'Removido.', 'tirar pelo e-mail funciona');
	perform teste.sou('vt_ana');
	set local role authenticated;
	r := public.verba_de_teste('gemas');
	perform teste.igual(r ->> 'motivo', 'nao_e_testador', 'quem saiu da lista não ganha mais');
	reset role;

	-- Sem sessão não há chamada.
	perform teste.sou('');
	set local role anon;
	perform teste.barrado('select public.verba_de_teste(''moedas'')', 'anon não chama verba_de_teste');
	perform teste.barrado('select public.sou_testador()', 'anon não chama sou_testador');
	reset role;
end;
$$;
