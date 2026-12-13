-- Pedir material aos amigos (20261213030000_pedir_material): um pedido por
-- material por dia, cada amigo manda uma vez, de graça, e o material chega
-- como presente que só tem material.

select teste.config('social', '{pedidos}', '{"material_por_resposta": 1, "respostas_por_pedido": 10}');

do $$
declare
	r jsonb;
	v_pedido uuid;
	v_presente uuid;
	v_moedas bigint;
begin
	perform teste.novo_jogador('ped_ana');
	perform teste.novo_jogador('ped_bia');
	perform teste.novo_jogador('ped_caio');
	perform teste.sou('ped_ana'); perform public.entrar(teste.proto());
	perform teste.sou('ped_bia'); perform public.entrar(teste.proto());
	perform teste.sou('ped_caio'); perform public.entrar(teste.proto());
	insert into public.amizades (solicitante, destinatario, aceita) values (teste.id('ped_ana'), teste.id('ped_bia'), true);

	perform teste.sou('ped_ana');
	perform teste.igual(public.pedir_material('ouro') ->> 'motivo', 'material_desconhecido', 'não pede material que não existe');
	r := public.pedir_material('tabua');
	perform teste.igual(r ->> 'ok', 'true', 'pede tábua aos amigos');
	v_pedido := (r ->> 'pedido')::uuid;
	perform teste.igual(public.pedir_material('tabua') ->> 'motivo', 'pedido_ja_feito', 'só um pedido de tábua por dia');
	perform teste.igual(public.pedir_material('prego') ->> 'ok', 'true', 'outro material pode no mesmo dia');
	perform teste.igual((public.novidades() -> 'meus_pedidos_de_hoje')::text, '["prego", "tabua"]', 'as novidades dizem o que já pedi hoje');

	-- Quem não é amigo não vê nem manda.
	perform teste.sou('ped_caio');
	perform teste.igual(jsonb_array_length(public.novidades() -> 'pedidos_de_material')::text, '0', 'quem não é amigo não vê o pedido');
	perform teste.igual(public.mandar_material(v_pedido) ->> 'motivo', 'nao_sao_amigos', 'quem não é amigo não manda');

	perform teste.sou('ped_bia');
	perform teste.igual(jsonb_array_length(public.novidades() -> 'pedidos_de_material')::text, '2', 'a amiga vê os dois pedidos');
	v_moedas := (teste.fazenda('ped_bia')).moedas;
	r := public.mandar_material(v_pedido);
	perform teste.igual(r ->> 'ok', 'true', 'a amiga manda a tábua');
	perform teste.igual((teste.fazenda('ped_bia')).moedas::text, v_moedas::text, 'mandar é de graça');
	perform teste.igual(public.mandar_material(v_pedido) ->> 'motivo', 'pedido_ja_atendido', 'cada amigo manda uma vez por pedido');
	perform teste.igual(jsonb_array_length(public.novidades() -> 'pedidos_de_material')::text, '1', 'o pedido atendido some da lista dela');
	-- O presente comum de hoje ainda pode ser enviado.
	perform teste.igual(teste.op('enviar_presente', jsonb_build_object('amigo', teste.id('ped_ana'), 'cultura', 'milho')) ->> 'ok', 'true',
		'atender pedido não gasta o presente do dia');

	perform teste.sou('ped_ana');
	perform teste.igual(public.mandar_material(v_pedido) ->> 'motivo', 'voce_mesmo', 'não atende o próprio pedido');
	select (p ->> 'id')::uuid into v_presente from jsonb_array_elements(public.novidades() -> 'presentes') p where p ->> 'material' = 'tabua' and (p ->> 'quantidade')::int = 0;
	perform teste.confere(v_presente is not null, 'a tábua chega como presente só de material');
	r := teste.op('receber_presente', jsonb_build_object('presente', v_presente));
	perform teste.igual(r ->> 'ok', 'true', 'recebe a tábua');
	perform teste.igual((teste.fazenda('ped_ana')).materiais ->> 'tabua', '1', 'a tábua entra nos materiais');
	perform teste.igual(coalesce((teste.fazenda('ped_ana')).sementes ->> '', 'nada'), 'nada', 'nenhuma semente vazia entra');

	-- Pedido de ontem não aceita mais resposta.
	update public.pedidos_de_material set dia = dia - 1 where id = v_pedido;
	perform teste.sou('ped_bia');
	delete from public.presentes where pedido = v_pedido;
	perform teste.igual(public.mandar_material(v_pedido) ->> 'motivo', 'pedido_vencido', 'pedido de ontem venceu');
end;
$$;
