-- Exclusão de conta (exigência da Google Play e da LGPD, art. 18, VI).
--
-- O jogador pede a exclusão pelo jogo ou pela página web. Os dados do jogo
-- saem todos de uma vez: tudo em `public` depende de `jogadores`, que depende
-- de `auth.users`, sempre com `on delete cascade`. Apagar a linha de
-- `auth.users` apaga fazenda, tiles, operações, amizades, presentes, ajudas e,
-- com a Fase 3, Gemas, anúncios, direitos e placares.
--
-- O que fica: só o registro de que uma exclusão aconteceu (data e origem, sem
-- id nem e-mail) e, com a Fase 3, `eventos_de_pagamento`, que guarda o id do
-- jogador sem chave estrangeira, como registro fiscal da compra.

create table privado.exclusoes_de_conta (
	id bigint generated always as identity primary key,
	origem text not null check (origem in ('jogo', 'web', 'inatividade')),
	anonima boolean not null,
	excluida_em timestamptz not null default now()
);
alter table privado.exclusoes_de_conta enable row level security;

-- Verdadeiro se o jogador tem assinatura que ainda renova. A tabela `direitos`
-- só existe a partir da Fase 3; antes disso, ninguém tem assinatura.
create function privado.tem_assinatura_que_renova(p_jogador uuid) returns boolean
language plpgsql stable security definer set search_path = ''
as $$
declare
	v_tem boolean := false;
begin
	if to_regclass('public.direitos') is null then
		return false;
	end if;
	execute 'select exists (select 1 from public.direitos
		where jogador_id = $1 and tipo = ''assinatura'' and estado = ''ativo''
		and canal <> ''simulado'')'
	into v_tem using p_jogador;
	return v_tem;
end;
$$;

-- Apaga a conta do jogador que está chamando. `p_confirmacao` precisa ser
-- "EXCLUIR", para um toque por engano não apagar nada. `p_origem` é "jogo" ou
-- "web". Recusa enquanto houver assinatura que renova: excluir a conta não
-- cancela a cobrança na Google Play nem no Stripe, então o jogador cancela
-- antes.
create function public.excluir_conta(p_confirmacao text, p_origem text default 'jogo') returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_eu uuid := auth.uid();
	v_anonima boolean;
begin
	if v_eu is null then
		return jsonb_build_object('ok', false, 'motivo', 'sem_sessao');
	end if;
	if p_confirmacao is distinct from 'EXCLUIR' then
		return jsonb_build_object('ok', false, 'motivo', 'confirmacao_invalida');
	end if;
	if privado.tem_assinatura_que_renova(v_eu) then
		return jsonb_build_object('ok', false, 'motivo', 'assinatura_ativa');
	end if;
	select coalesce(is_anonymous, false) into v_anonima from auth.users where id = v_eu;
	if not found then
		return jsonb_build_object('ok', false, 'motivo', 'conta_nao_encontrada');
	end if;
	delete from auth.users where id = v_eu;
	insert into privado.exclusoes_de_conta (origem, anonima)
	values (case when p_origem = 'web' then 'web' else 'jogo' end, v_anonima);
	return jsonb_build_object('ok', true);
end;
$$;

-- Apaga as contas anônimas sem atividade há `p_dias` dias (a política de
-- privacidade fala em 12 meses). Conta anônima sem o aparelho não tem como
-- entrar de novo, então ninguém mais pode pedir a exclusão dela. Só o
-- servidor chama; agendar com pg_cron no painel do Supabase. Devolve quantas
-- foram apagadas.
create function public.excluir_contas_anonimas_inativas(p_dias int default 365) returns int
language plpgsql security definer set search_path = ''
as $$
declare
	v_ids uuid[];
begin
	if p_dias is null or p_dias < 30 then
		raise exception 'prazo_curto_demais';
	end if;
	select coalesce(array_agg(u.id), '{}') into v_ids
	from auth.users u
	left join public.jogadores j on j.id = u.id
	where coalesce(u.is_anonymous, false)
		and coalesce(j.ultima_atividade, u.created_at) < now() - make_interval(days => p_dias)
		and not privado.tem_assinatura_que_renova(u.id);
	delete from auth.users where id = any (v_ids);
	insert into privado.exclusoes_de_conta (origem, anonima)
	select 'inatividade', true from unnest(v_ids);
	return coalesce(array_length(v_ids, 1), 0);
end;
$$;

revoke execute on function privado.tem_assinatura_que_renova(uuid) from public, anon, authenticated;
revoke execute on function public.excluir_conta(text, text) from public, anon;
revoke execute on function public.excluir_contas_anonimas_inativas(int) from public, anon, authenticated;
grant execute on function public.excluir_conta(text, text) to authenticated;
grant execute on function public.excluir_contas_anonimas_inativas(int) to service_role;
