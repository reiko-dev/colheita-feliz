-- Verba de teste removida (20261209233900): as funções não existem mais e a
-- lista de testadores continua fechada para o cliente.

do $$
begin
	perform teste.confere(to_regprocedure('public.verba_de_teste(text)') is null, 'verba_de_teste foi removida');
	perform teste.confere(to_regprocedure('public.sou_testador()') is null, 'sou_testador foi removida');
	perform teste.confere(to_regprocedure('privado.pacote_de_teste(text,integer,integer)') is null, 'pacote_de_teste foi removida');

	perform teste.novo_jogador('vt_ana');
	perform teste.sou('vt_ana');
	set local role authenticated;
	perform public.entrar(teste.proto());
	perform teste.barrado('select 1 from privado.testadores', 'o cliente não lê a lista de testadores');
	perform teste.barrado('insert into privado.testadores (jogador_id) values (auth.uid())', 'o cliente não se põe na lista');
	perform teste.barrado('select privado.liberar_testador(''ana@exemplo.com'')', 'o cliente não chama liberar_testador');
	reset role;
end;
$$;
