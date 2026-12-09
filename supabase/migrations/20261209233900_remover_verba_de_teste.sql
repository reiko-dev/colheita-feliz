-- Remove a verba de teste (botão de 1 milhão de moedas, 10 mil Gemas e +1
-- nível nas Opções), a pedido do Vitor em 2026-12-09. O cliente não chama
-- mais estas funções.
--
-- Fica a lista privado.testadores (com e_testador, liberar_testador e
-- tirar_testador), que só o SQL Editor usa, para algum recurso futuro só de
-- testadores. O que já foi entregue continua no histórico (origem 'teste').

drop function if exists public.verba_de_teste(text);
drop function if exists public.sou_testador();
drop function if exists privado.pacote_de_teste(text, int, int);
