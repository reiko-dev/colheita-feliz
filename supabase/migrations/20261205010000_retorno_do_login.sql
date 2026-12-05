-- Retorno do login com Google no celular.
--
-- No Android e no iOS o jogo não recebe o endereço para onde o Google devolve
-- o jogador. O caminho é outro: o navegador volta para uma página do site do
-- jogo (site/retorno.html), a página guarda aqui o código que o Google mandou,
-- e o jogo, que ficou esperando, vem buscar.
--
-- O que protege a entrada:
--   * O jogo sorteia um "estado" comprido (48 letras) e só ele o conhece. A
--     tabela guarda o resumo (SHA-256) do estado, nunca o estado.
--   * O código sozinho não abre sessão: a troca exige o segredo PKCE, que
--     nunca sai do aparelho. Quem ler um código daqui não entra em conta
--     nenhuma.
--   * Cada retorno é lido uma vez e apagado, e vence em 10 minutos.
--
-- As duas funções são as únicas de `public` que o papel `anon` executa: a
-- página do site não tem sessão, e o jogo, depois de "Sair", também não.

create table privado.retornos_do_login (
	estado_resumo text primary key,
	codigo text not null default '',
	erro text not null default '',
	criado_em timestamptz not null default now(),
	check (length(estado_resumo) = 64),
	check (length(codigo) <= 512),
	check (length(erro) <= 64)
);
alter table privado.retornos_do_login enable row level security;
create index retornos_do_login_criado_em on privado.retornos_do_login (criado_em);

-- Validade de um retorno e teto de linhas guardadas. O teto barra quem tentar
-- encher a tabela: como tudo vence em 10 minutos, ela se esvazia sozinha.
create function privado.validade_do_retorno() returns interval
language sql immutable set search_path = ''
as $$ select interval '10 minutes' $$;

create function privado.teto_de_retornos() returns int
language sql immutable set search_path = ''
as $$ select 5000 $$;

create function privado.resumo_do_estado(p_estado text) returns text
language sql immutable set search_path = ''
as $$ select encode(sha256(convert_to(p_estado, 'UTF8')), 'hex') $$;

-- O estado é sorteado pelo jogo: 32 a 128 letras e números.
create function privado.estado_valido(p_estado text) returns boolean
language sql immutable set search_path = ''
as $$ select p_estado is not null and p_estado ~ '^[A-Za-z0-9]{32,128}$' $$;

-- A página de retorno guarda o que o Google mandou: o código, ou o motivo de
-- não ter dado certo. O primeiro que chega vale; repetir não troca nada.
create function public.guardar_retorno_do_login(p_estado text, p_codigo text default '', p_erro text default '') returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_codigo text := coalesce(p_codigo, '');
	v_erro text := coalesce(p_erro, '');
begin
	if not privado.estado_valido(p_estado) then
		return jsonb_build_object('ok', false, 'motivo', 'estado_invalido');
	end if;
	if length(v_codigo) > 512 or v_codigo !~ '^[A-Za-z0-9._~-]*$'
		or length(v_erro) > 64 or v_erro !~ '^[a-z0-9_]*$'
		or (v_codigo = '') = (v_erro = '') then
		return jsonb_build_object('ok', false, 'motivo', 'retorno_invalido');
	end if;
	delete from privado.retornos_do_login where criado_em < now() - privado.validade_do_retorno();
	if (select count(*) from privado.retornos_do_login) >= privado.teto_de_retornos() then
		return jsonb_build_object('ok', false, 'motivo', 'cheio');
	end if;
	insert into privado.retornos_do_login (estado_resumo, codigo, erro)
	values (privado.resumo_do_estado(p_estado), v_codigo, v_erro)
	on conflict (estado_resumo) do nothing;
	return jsonb_build_object('ok', true);
end;
$$;

-- O jogo busca o retorno do estado que ele mesmo sorteou. Quem acha, leva e
-- apaga: um retorno só é entregue uma vez.
create function public.buscar_retorno_do_login(p_estado text) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
	v_retorno privado.retornos_do_login;
begin
	if not privado.estado_valido(p_estado) then
		return jsonb_build_object('ok', false, 'motivo', 'estado_invalido');
	end if;
	delete from privado.retornos_do_login
	where estado_resumo = privado.resumo_do_estado(p_estado)
	returning * into v_retorno;
	if not found or v_retorno.criado_em < now() - privado.validade_do_retorno() then
		return jsonb_build_object('ok', true, 'chegou', false);
	end if;
	return jsonb_build_object('ok', true, 'chegou', true, 'codigo', v_retorno.codigo, 'erro', v_retorno.erro);
end;
$$;

revoke execute on function privado.validade_do_retorno() from public, anon, authenticated;
revoke execute on function privado.teto_de_retornos() from public, anon, authenticated;
revoke execute on function privado.resumo_do_estado(text) from public, anon, authenticated;
revoke execute on function privado.estado_valido(text) from public, anon, authenticated;
revoke execute on function public.guardar_retorno_do_login(text, text, text) from public;
revoke execute on function public.buscar_retorno_do_login(text) from public;
grant execute on function public.guardar_retorno_do_login(text, text, text) to anon, authenticated;
grant execute on function public.buscar_retorno_do_login(text) to anon, authenticated;
