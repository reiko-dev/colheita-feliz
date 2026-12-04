-- O mínimo do Supabase para os testes rodarem num Postgres comum: os papéis
-- anon, authenticated e service_role, o esquema auth, a tabela auth.users e a
-- função auth.uid(), que lê o JWT da requisição como no Supabase de verdade.
-- Num projeto Supabase isto já existe; este arquivo só é usado nos testes.

do $$
begin
	if not exists (select 1 from pg_roles where rolname = 'anon') then
		create role anon nologin;
	end if;
	if not exists (select 1 from pg_roles where rolname = 'authenticated') then
		create role authenticated nologin;
	end if;
	if not exists (select 1 from pg_roles where rolname = 'service_role') then
		create role service_role nologin bypassrls;
	end if;
end;
$$;

create schema auth;
grant usage on schema auth to anon, authenticated, service_role;
grant usage on schema public to anon, authenticated, service_role;

create table auth.users (
	id uuid primary key default gen_random_uuid(),
	email text,
	is_anonymous boolean not null default true,
	created_at timestamptz not null default now()
);

create function auth.uid() returns uuid
language sql stable
as $$
	select coalesce(
		nullif(current_setting('request.jwt.claim.sub', true), ''),
		(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')
	)::uuid;
$$;
grant execute on function auth.uid() to anon, authenticated, service_role;

-- Como no Supabase: tabela e função novas do esquema public nascem liberadas
-- para os papéis da API. As migrações precisam fechar o que não é para abrir.
alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
alter default privileges in schema public grant all on functions to anon, authenticated, service_role;
alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;
