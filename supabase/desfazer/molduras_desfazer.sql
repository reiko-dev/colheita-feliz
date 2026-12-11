-- Desfaz 20261211230000_molduras: volta as funções embrulhadas e apaga as
-- molduras ganhas. Rodar numa transação; perde quem ganhou cada moldura.
begin;
drop function public.definir_moldura(text);
drop function privado.cartao_do_jogador(uuid);
alter function privado.cartao_do_jogador_sem_moldura(uuid) rename to cartao_do_jogador;
drop function privado.estado(uuid);
alter function privado.estado_sem_molduras(uuid) rename to estado;
drop function privado.encerrar_seasons();
alter function privado.encerrar_seasons_sem_molduras() rename to encerrar_seasons;
drop function privado.op_resgatar_conquista(public.fazendas, jsonb);
alter function privado.op_resgatar_conquista_sem_moldura(public.fazendas, jsonb) rename to op_resgatar_conquista;
drop function privado.entregar(uuid, jsonb, text, text, text);
alter function privado.entregar_sem_moldura(uuid, jsonb, text, text, text) rename to entregar;
drop function privado.renovar_missoes(uuid);
alter function privado.renovar_missoes_sem_molduras(uuid) rename to renovar_missoes;
drop function privado.entregar_molduras_de_evento(uuid);
drop function privado.dar_moldura(uuid, text, text);
drop function privado.moldura_de(uuid);
drop function privado.molduras_de(uuid);
drop function privado.moldura_inicial();
drop function privado.catalogo_de_molduras();
alter table public.jogadores drop column moldura;
drop table public.molduras_do_jogador;
delete from supabase_migrations.schema_migrations where version = '20261211230000';
commit;
